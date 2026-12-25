use chrono::{Duration, Utc};
use sqlx::sqlite::SqliteRow;
use sqlx::{Row, Sqlite, Transaction};

use super::RepoResult;
use super::sqlite::{SqliteRepository, now, session_token_digest};
use crate::models::{ApiTokenView, TokenScope};

/// How stale `last_used_at` may get before a request rewrites it, so a busy
/// client does not turn every read into a write.
const LAST_USED_RESOLUTION_SECONDS: i64 = 60;

/// A token's columns, with its reach as a JSON array, null for every
/// workspace. A limited token with no rows left reads as reaching none.
const TOKEN_COLUMNS: &str = "id, user_id, name, scope, created_at, last_used_at,
    CASE WHEN limited = 1 THEN (
        SELECT json_group_array(workspace_id) FROM (
            SELECT workspace_id FROM api_token_workspaces
            WHERE token_id = api_tokens.id ORDER BY workspace_id)
    ) END AS reach";

fn reach_from_row(row: &SqliteRow) -> Option<Vec<String>> {
    let reach: Option<String> = row.get("reach");
    reach.map(|json| serde_json::from_str(&json).unwrap_or_default())
}

fn token_from_row(row: &SqliteRow) -> ApiTokenView {
    let workspace_ids = reach_from_row(row);
    ApiTokenView {
        id: row.get("id"),
        name: row.get("name"),
        // The schema only admits known scopes; an unknown one reads as the
        // narrowest.
        scope: TokenScope::from_wire(row.get("scope")).unwrap_or(TokenScope::Read),
        created_at: row.get("created_at"),
        last_used_at: row.get("last_used_at"),
        workspace_id: workspace_ids.as_ref().and_then(|ids| ids.first().cloned()),
        workspace_ids,
    }
}

async fn add_reach(
    tx: &mut Transaction<'_, Sqlite>,
    token_id: &str,
    workspace_id: &str,
) -> RepoResult<()> {
    sqlx::query(
        "INSERT OR IGNORE INTO api_token_workspaces (token_id, workspace_id) VALUES (?, ?)",
    )
    .bind(token_id)
    .bind(workspace_id)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

async fn fetch_token(tx: &mut Transaction<'_, Sqlite>, id: &str) -> RepoResult<ApiTokenView> {
    let row = sqlx::query(sqlx::AssertSqlSafe(format!(
        "SELECT {TOKEN_COLUMNS} FROM api_tokens WHERE id = ?"
    )))
    .bind(id)
    .fetch_one(&mut **tx)
    .await?;
    Ok(token_from_row(&row))
}

/// Who a token acts for, and how far it reaches.
pub struct TokenGrant {
    pub user_id: String,
    pub scope: TokenScope,
    /// None for every workspace.
    pub workspace_ids: Option<Vec<String>>,
}

impl SqliteRepository {
    pub async fn create_api_token(
        &self,
        id: &str,
        user_id: &str,
        name: &str,
        scope: TokenScope,
        workspace_ids: Option<&[String]>,
        secret: &str,
    ) -> RepoResult<ApiTokenView> {
        let mut tx = self.pool.begin().await?;
        sqlx::query(
            "INSERT INTO api_tokens (id, user_id, name, digest, scope, created_at, limited)
             VALUES (?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(id)
        .bind(user_id)
        .bind(name)
        .bind(session_token_digest(secret))
        .bind(scope.wire())
        .bind(now())
        .bind(workspace_ids.is_some())
        .execute(&mut *tx)
        .await?;
        for workspace_id in workspace_ids.unwrap_or_default() {
            add_reach(&mut tx, id, workspace_id).await?;
        }
        let token = fetch_token(&mut tx, id).await?;
        tx.commit().await?;
        Ok(token)
    }

    pub async fn api_tokens_for_user(&self, user_id: &str) -> RepoResult<Vec<ApiTokenView>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT {TOKEN_COLUMNS} FROM api_tokens WHERE user_id = ? ORDER BY created_at, id"
        )))
        .bind(user_id)
        .fetch_all(&self.pool)
        .await?;
        Ok(rows.iter().map(token_from_row).collect())
    }

    /// Change what one of `user_id`'s tokens may do (`scope`) and where
    /// (`reach`, whose inner None is every workspace). An outer None leaves
    /// that half alone. None when they have no token by that id.
    pub async fn update_api_token(
        &self,
        id: &str,
        user_id: &str,
        scope: Option<TokenScope>,
        reach: Option<Option<&[String]>>,
    ) -> RepoResult<Option<ApiTokenView>> {
        let mut tx = self.pool.begin().await?;
        let updated = sqlx::query(
            "UPDATE api_tokens SET scope = COALESCE(?, scope), limited = COALESCE(?, limited)
             WHERE id = ? AND user_id = ?",
        )
        .bind(scope.map(TokenScope::wire))
        .bind(reach.map(|ids| ids.is_some()))
        .bind(id)
        .bind(user_id)
        .execute(&mut *tx)
        .await?;
        if updated.rows_affected() == 0 {
            return Ok(None);
        }

        if let Some(ids) = reach {
            // New rows go in before old ones leave: a limited token whose last
            // row goes is revoked.
            let ids = ids.unwrap_or_default();
            for workspace_id in ids {
                add_reach(&mut tx, id, workspace_id).await?;
            }
            sqlx::query(
                "DELETE FROM api_token_workspaces WHERE token_id = ?
                 AND workspace_id NOT IN (SELECT value FROM json_each(?))",
            )
            .bind(id)
            .bind(serde_json::json!(ids).to_string())
            .execute(&mut *tx)
            .await?;
        }
        let token = fetch_token(&mut tx, id).await?;
        tx.commit().await?;
        Ok(Some(token))
    }

    /// Revoke one of `user_id`'s tokens. False when they have none by that id.
    pub async fn delete_api_token(&self, id: &str, user_id: &str) -> RepoResult<bool> {
        let deleted = sqlx::query("DELETE FROM api_tokens WHERE id = ? AND user_id = ?")
            .bind(id)
            .bind(user_id)
            .execute(&self.pool)
            .await?;
        Ok(deleted.rows_affected() > 0)
    }

    pub async fn delete_api_tokens_for_user(&self, user_id: &str) -> RepoResult<()> {
        sqlx::query("DELETE FROM api_tokens WHERE user_id = ?")
            .bind(user_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    /// What a token secret grants, noting that it was used.
    pub async fn api_token_owner(&self, secret: &str) -> RepoResult<Option<TokenGrant>> {
        let digest = session_token_digest(secret);
        let Some(row) = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT {TOKEN_COLUMNS} FROM api_tokens WHERE digest = ?"
        )))
        .bind(&digest)
        .fetch_optional(&self.pool)
        .await?
        else {
            return Ok(None);
        };

        let stale = (Utc::now() - Duration::seconds(LAST_USED_RESOLUTION_SECONDS)).to_rfc3339();
        sqlx::query(
            "UPDATE api_tokens SET last_used_at = ?
             WHERE id = ? AND (last_used_at IS NULL OR last_used_at < ?)",
        )
        .bind(now())
        .bind(row.get::<String, _>("id"))
        .bind(stale)
        .execute(&self.pool)
        .await?;

        let scope = TokenScope::from_wire(row.get("scope")).unwrap_or(TokenScope::Read);
        Ok(Some(TokenGrant {
            user_id: row.get("user_id"),
            scope,
            workspace_ids: reach_from_row(&row),
        }))
    }
}
