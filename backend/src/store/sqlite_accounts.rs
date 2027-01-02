//! Users, sessions and password resets.

use chrono::{TimeDelta, Utc};
use sqlx::Row;

use super::sqlite::{
    SqliteRepository, USER_COLUMNS, enqueue_cleanup_tx, now, session_token_digest,
};
use super::sqlite_rows::user_from_row;
use super::{CleanupKind, DeletedAccount, PasswordReset, PurgedNote, RepoError, RepoResult};
use crate::models::*;

/// A session unused for this long is over, so a token that leaks from an old
/// backup or a lost device does not work forever.
const SESSION_IDLE: TimeDelta = TimeDelta::days(90);
/// How stale a session's last use may get before it is written again, which
/// spares a write on every request.
const SESSION_TOUCH: TimeDelta = TimeDelta::days(1);

fn ago(age: TimeDelta) -> String {
    (Utc::now() - age).to_rfc3339()
}

impl SqliteRepository {
    pub async fn create_user(&self, user: &User) -> RepoResult<()> {
        let result = sqlx::query(
            "INSERT OR IGNORE INTO users
             (id, name, email, password_hash, created_at)
             VALUES (?, ?, ?, ?, ?)",
        )
        .bind(&user.id)
        .bind(&user.name)
        .bind(&user.email)
        .bind(&user.password_hash)
        .bind(now())
        .execute(&self.pool)
        .await?;
        if result.rows_affected() == 0 {
            return Err(RepoError::Conflict(
                "email is already registered".to_string(),
            ));
        }
        Ok(())
    }

    pub async fn user_by_email(&self, email: &str) -> RepoResult<Option<User>> {
        let row = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT {USER_COLUMNS} FROM users WHERE email = ? COLLATE NOCASE"
        )))
        .bind(email)
        .fetch_optional(&self.pool)
        .await?;
        Ok(row.map(|r| user_from_row(&r)))
    }

    /// The account a single sign-on identity is tied to.
    pub async fn user_by_identity(&self, issuer: &str, subject: &str) -> RepoResult<Option<User>> {
        let row = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT {USER_COLUMNS} FROM user_identities
             JOIN users ON users.id = user_identities.user_id
             WHERE issuer = ? AND subject = ?"
        )))
        .bind(issuer)
        .bind(subject)
        .fetch_optional(&self.pool)
        .await?;
        Ok(row.map(|r| user_from_row(&r)))
    }

    /// Tie a single sign-on identity to an account. A no-op when the identity
    /// is already tied to one.
    pub async fn link_identity(
        &self,
        user_id: &str,
        issuer: &str,
        subject: &str,
    ) -> RepoResult<()> {
        sqlx::query(
            "INSERT OR IGNORE INTO user_identities (issuer, subject, user_id, created_at)
             VALUES (?, ?, ?, ?)",
        )
        .bind(issuer)
        .bind(subject)
        .bind(user_id)
        .bind(now())
        .execute(&self.pool)
        .await?;
        Ok(())
    }

    /// Hand an existing account to the person the provider says owns its
    /// email. Registration never verified that address, so every other way in
    /// (password, sessions, access tokens, identities) goes with the link.
    pub async fn claim_by_identity(
        &self,
        user_id: &str,
        issuer: &str,
        subject: &str,
    ) -> RepoResult<()> {
        let mut tx = self.pool.begin().await?;
        for revoke in [
            "DELETE FROM sessions WHERE user_id = ?",
            "DELETE FROM api_tokens WHERE user_id = ?",
            "DELETE FROM user_identities WHERE user_id = ?",
        ] {
            sqlx::query(revoke).bind(user_id).execute(&mut *tx).await?;
        }
        sqlx::query("UPDATE users SET password_hash = ? WHERE id = ?")
            .bind(NO_PASSWORD)
            .bind(user_id)
            .execute(&mut *tx)
            .await?;
        sqlx::query(
            "INSERT INTO user_identities (issuer, subject, user_id, created_at)
             VALUES (?, ?, ?, ?)",
        )
        .bind(issuer)
        .bind(subject)
        .bind(user_id)
        .bind(now())
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(())
    }

    pub async fn user_by_id(&self, id: &str) -> RepoResult<Option<User>> {
        let row = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT {USER_COLUMNS} FROM users WHERE id = ?"
        )))
        .bind(id)
        .fetch_optional(&self.pool)
        .await?;
        Ok(row.map(|r| user_from_row(&r)))
    }

    pub async fn update_user(
        &self,
        id: &str,
        name: &str,
        email: &str,
        password_hash: &str,
    ) -> RepoResult<()> {
        let result = sqlx::query(
            "UPDATE OR IGNORE users
             SET name = ?, email = ?, password_hash = ?
             WHERE id = ?",
        )
        .bind(name)
        .bind(email)
        .bind(password_hash)
        .bind(id)
        .execute(&self.pool)
        .await?;
        if result.rows_affected() == 0 {
            return Err(RepoError::Conflict(
                "email is already registered".to_string(),
            ));
        }
        Ok(())
    }

    pub async fn account_audience(&self, user_id: &str) -> RepoResult<Vec<String>> {
        let rows = sqlx::query(
            "WITH my_workspaces(workspace_id) AS (
                 SELECT id FROM workspaces WHERE owner_id = ?
                 UNION
                 SELECT workspace_id FROM workspace_members WHERE user_id = ?
             ), affected_notes(note_id, workspace_id) AS (
                 SELECT id, workspace_id FROM notes
                 WHERE workspace_id IN (SELECT workspace_id FROM my_workspaces)
                 UNION
                 SELECT n.id, n.workspace_id FROM notes n
                 JOIN note_shares ns ON ns.note_id = n.id
                 WHERE ns.user_id = ?
             ), participants(user_id) AS (
                 SELECT ?
                 UNION
                 SELECT ns.user_id FROM note_shares ns
                 JOIN affected_notes n ON n.note_id = ns.note_id
                 UNION
                 SELECT w.owner_id FROM workspaces w
                 JOIN affected_notes n ON n.workspace_id = w.id
                 UNION
                 SELECT m.user_id FROM workspace_members m
                 JOIN affected_notes n ON n.workspace_id = m.workspace_id
             )
             SELECT user_id FROM participants",
        )
        .bind(user_id)
        .bind(user_id)
        .bind(user_id)
        .bind(user_id)
        .fetch_all(&self.pool)
        .await?;
        Ok(rows.into_iter().map(|row| row.get("user_id")).collect())
    }

    pub async fn delete_account(&self, user_id: &str) -> RepoResult<Option<DeletedAccount>> {
        let mut tx = self.pool.begin().await?;
        let exists = sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM users WHERE id = ?")
            .bind(user_id)
            .fetch_one(&mut *tx)
            .await?;
        if exists == 0 {
            return Ok(None);
        }

        // Capture everyone whose workspace roster or directly shared notes
        // will change before cascades remove those relationships.
        let audience_rows = sqlx::query(
            "WITH affected_workspaces(id) AS (
                 SELECT id FROM workspaces WHERE owner_id = ?
                 UNION SELECT workspace_id FROM workspace_members WHERE user_id = ?
             ), audience(user_id) AS (
                 SELECT w.owner_id FROM workspaces w
                 JOIN affected_workspaces a ON a.id = w.id
                 UNION SELECT wm.user_id FROM workspace_members wm
                 JOIN affected_workspaces a ON a.id = wm.workspace_id
                 UNION SELECT ns2.user_id FROM note_shares ns2
                 WHERE ns2.note_id IN (
                     SELECT note_id FROM note_shares WHERE user_id = ?
                 )
             )
             SELECT user_id FROM audience WHERE user_id <> ?",
        )
        .bind(user_id)
        .bind(user_id)
        .bind(user_id)
        .bind(user_id)
        .fetch_all(&mut *tx)
        .await?;
        let audience = audience_rows.iter().map(|row| row.get("user_id")).collect();

        // Account deletion owns the whole workspace lifecycle: every note in
        // one of this account's workspaces is deleted even when another user
        // created it. Notes created in other workspaces are intentionally not
        // selected and survive with created_by cleared by the foreign key.
        let owned_rows = sqlx::query(
            "SELECT id FROM notes
             WHERE workspace_id IN (SELECT id FROM workspaces WHERE owner_id = ?)",
        )
        .bind(user_id)
        .fetch_all(&mut *tx)
        .await?;
        let purged_notes: Vec<PurgedNote> = owned_rows
            .iter()
            .map(|row| PurgedNote {
                note_id: row.get("id"),
            })
            .collect();
        for note in &purged_notes {
            let rows = sqlx::query("SELECT id FROM attachments WHERE note_id = ?")
                .bind(&note.note_id)
                .fetch_all(&mut *tx)
                .await?;
            for row in rows {
                let attachment_id: String = row.get("id");
                enqueue_cleanup_tx(&mut tx, CleanupKind::AttachmentBlob, &attachment_id).await?;
            }
        }
        let deleted_workspace_ids: Vec<String> =
            sqlx::query("SELECT id FROM workspaces WHERE owner_id = ?")
                .bind(user_id)
                .fetch_all(&mut *tx)
                .await?
                .into_iter()
                .map(|row| row.get("id"))
                .collect();
        for workspace_id in &deleted_workspace_ids {
            enqueue_cleanup_tx(&mut tx, CleanupKind::WorkspaceVectors, workspace_id).await?;
        }
        // Cascades owned workspaces (and their notes) while SET NULL preserves
        // notes and history attributed to this user in other workspaces.
        sqlx::query("DELETE FROM users WHERE id = ?")
            .bind(user_id)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;

        Ok(Some(DeletedAccount { audience }))
    }

    pub async fn create_session(&self, token: &str, user_id: &str) -> RepoResult<()> {
        sqlx::query("DELETE FROM sessions WHERE last_used_at < ?")
            .bind(ago(SESSION_IDLE))
            .execute(&self.pool)
            .await?;
        let started = now();
        sqlx::query(
            "INSERT INTO sessions (token, user_id, created_at, last_used_at) VALUES (?, ?, ?, ?)",
        )
        .bind(session_token_digest(token))
        .bind(user_id)
        .bind(&started)
        .bind(&started)
        .execute(&self.pool)
        .await?;
        Ok(())
    }

    pub async fn user_id_for_token(&self, token: &str) -> RepoResult<Option<String>> {
        let digest = session_token_digest(token);
        let row = sqlx::query(
            "SELECT token, user_id, last_used_at FROM sessions
             WHERE (token = ? OR token = ?) AND last_used_at >= ?",
        )
        .bind(&digest)
        // Legacy clean-break development databases may still contain the
        // bearer value. Accept it once and replace it with the digest.
        .bind(token)
        .bind(ago(SESSION_IDLE))
        .fetch_optional(&self.pool)
        .await?;
        let Some(row) = row else {
            return Ok(None);
        };
        let stored: String = row.get("token");
        if stored == token {
            sqlx::query("UPDATE OR IGNORE sessions SET token = ? WHERE token = ?")
                .bind(&digest)
                .bind(token)
                .execute(&self.pool)
                .await?;
        }
        if row.get::<String, _>("last_used_at") < ago(SESSION_TOUCH) {
            sqlx::query("UPDATE sessions SET last_used_at = ? WHERE token = ?")
                .bind(now())
                .bind(&digest)
                .execute(&self.pool)
                .await?;
        }
        Ok(Some(row.get("user_id")))
    }

    pub async fn delete_session(&self, token: &str) -> RepoResult<()> {
        sqlx::query("DELETE FROM sessions WHERE token = ? OR token = ?")
            .bind(session_token_digest(token))
            .bind(token)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    pub async fn delete_sessions_for_user(&self, user_id: &str) -> RepoResult<()> {
        sqlx::query("DELETE FROM sessions WHERE user_id = ?")
            .bind(user_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    /// Every session of `user_id` except the one presenting `keep`.
    pub async fn delete_other_sessions(&self, user_id: &str, keep: &str) -> RepoResult<()> {
        sqlx::query("DELETE FROM sessions WHERE user_id = ? AND token != ? AND token != ?")
            .bind(user_id)
            .bind(session_token_digest(keep))
            .bind(keep)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    // -- password resets ----------------------------------------------------

    pub async fn create_password_reset(
        &self,
        token: &str,
        user_id: &str,
        expires_at: &str,
    ) -> RepoResult<()> {
        let mut tx = self.pool.begin().await?;
        // Requesting a new link retires the previous one, and expired rows for
        // other accounts leave with it, so the table stays the size of the
        // resets actually in flight.
        sqlx::query("DELETE FROM password_resets WHERE user_id = ? OR expires_at < ?")
            .bind(user_id)
            .bind(now())
            .execute(&mut *tx)
            .await?;
        sqlx::query(
            "INSERT INTO password_resets (token, user_id, expires_at, created_at)
             VALUES (?, ?, ?, ?)",
        )
        .bind(session_token_digest(token))
        .bind(user_id)
        .bind(expires_at)
        .bind(now())
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(())
    }

    pub async fn consume_password_reset(&self, token: &str) -> RepoResult<Option<PasswordReset>> {
        let row = sqlx::query(
            "DELETE FROM password_resets WHERE token = ?
             RETURNING user_id, expires_at",
        )
        .bind(session_token_digest(token))
        .fetch_optional(&self.pool)
        .await?;
        Ok(row.map(|row| PasswordReset {
            user_id: row.get("user_id"),
            expires_at: row.get("expires_at"),
        }))
    }

    // -- mail recipients ----------------------------------------------------

    /// The addresses `user_id` confirmed they read.
    pub async fn mail_recipients(&self, user_id: &str) -> RepoResult<Vec<String>> {
        let addresses =
            sqlx::query_scalar("SELECT address FROM mail_recipients WHERE user_id = ?")
                .bind(user_id)
                .fetch_all(&self.pool)
                .await?;
        Ok(addresses)
    }

    pub async fn is_mail_recipient(&self, user_id: &str, address: &str) -> RepoResult<bool> {
        let found: Option<i64> = sqlx::query_scalar(
            "SELECT 1 FROM mail_recipients WHERE user_id = ? AND address = ?",
        )
        .bind(user_id)
        .bind(address)
        .fetch_optional(&self.pool)
        .await?;
        Ok(found.is_some())
    }

    pub async fn add_mail_recipient(&self, user_id: &str, address: &str) -> RepoResult<()> {
        sqlx::query(
            "INSERT OR IGNORE INTO mail_recipients (user_id, address, confirmed_at)
             VALUES (?, ?, ?)",
        )
        .bind(user_id)
        .bind(address)
        .bind(now())
        .execute(&self.pool)
        .await?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    async fn repo_with_session(last_used: TimeDelta) -> SqliteRepository {
        let repo = SqliteRepository::connect(":memory:").await.unwrap();
        repo.create_user(&User {
            id: "u1".to_string(),
            name: "One".to_string(),
            email: "one@example.test".to_string(),
            password_hash: "hash".to_string(),
            avatar: None,
        })
        .await
        .unwrap();
        repo.create_session("secret", "u1").await.unwrap();
        sqlx::query("UPDATE sessions SET last_used_at = ?")
            .bind(ago(last_used))
            .execute(&repo.pool)
            .await
            .unwrap();
        repo
    }

    #[tokio::test]
    async fn an_unused_session_ends() {
        let repo = repo_with_session(SESSION_IDLE + TimeDelta::hours(1)).await;
        assert_eq!(repo.user_id_for_token("secret").await.unwrap(), None);

        // The next sign-in clears it away.
        repo.create_session("other", "u1").await.unwrap();
        let left: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM sessions")
            .fetch_one(&repo.pool)
            .await
            .unwrap();
        assert_eq!(left, 1);
    }

    #[tokio::test]
    async fn using_a_session_keeps_it() {
        let repo = repo_with_session(SESSION_IDLE - TimeDelta::hours(1)).await;
        let user = repo.user_id_for_token("secret").await.unwrap();
        assert_eq!(user.as_deref(), Some("u1"));
        let last_used: String = sqlx::query_scalar("SELECT last_used_at FROM sessions")
            .fetch_one(&repo.pool)
            .await
            .unwrap();
        assert!(last_used > ago(SESSION_TOUCH));
    }
}
