//! Workspace labels and note-label membership.
//!
//! A label is offered in its whole workspace or, with a `collection_id`, in
//! one collection. A note only ever carries labels offered where it is filed:
//! `set_note_labels` skips the others and `prune_foreign_labels` drops them
//! when the note moves.

use sqlx::Row;

use super::sqlite::{MY_WORKSPACES, SqliteRepository};
use super::{LabelEdit, RepoError, RepoResult};
use crate::models::*;

/// Matches a label `l` the note `n` may carry.
const LABEL_FITS_NOTE: &str = "l.workspace_id = n.workspace_id AND (l.collection_id IS NULL OR l.collection_id = n.collection_id)";

impl SqliteRepository {
    pub async fn labels_for_user(&self, user_id: &str) -> RepoResult<Vec<Label>> {
        let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
            "SELECT id, workspace_id, name, color, icon, position, collection_id FROM labels
             WHERE workspace_id IN ({MY_WORKSPACES}) AND workspace_id NOT IN (SELECT workspace_id FROM workspace_copies)
             ORDER BY position, name COLLATE NOCASE"
        )))
        .bind(user_id)
        .bind(user_id)
        .fetch_all(&self.pool)
        .await?;
        Ok(rows
            .iter()
            .map(|r| Label {
                id: r.get("id"),
                workspace_id: r.get("workspace_id"),
                name: r.get("name"),
                color: r.get("color"),
                icon: r.get("icon"),
                position: r.get("position"),
                collection_id: r.get("collection_id"),
            })
            .collect())
    }

    pub async fn insert_label(&self, label: &Label) -> RepoResult<()> {
        let result = sqlx::query(
            "INSERT OR IGNORE INTO labels (id, workspace_id, name, color, icon, position, collection_id)
             VALUES (?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(&label.id)
        .bind(&label.workspace_id)
        .bind(&label.name)
        .bind(&label.color)
        .bind(&label.icon)
        .bind(label.position)
        .bind(&label.collection_id)
        .execute(&self.pool)
        .await?;
        if result.rows_affected() == 0 {
            return Err(RepoError::Conflict("label already exists".to_string()));
        }
        Ok(())
    }

    pub async fn update_label(
        &self,
        user_id: &str,
        label_id: &str,
        edit: &LabelEdit<'_>,
    ) -> RepoResult<bool> {
        // Membership, not authorship: a workspace's labels belong to everyone
        // in it. An absent position leaves the label where it is, so renaming
        // one never reshuffles the sidebar (mirrors update_stage); an absent
        // collection leaves its scope alone the same way.
        let mut tx = self.pool.begin().await?;
        let result = sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE labels SET name = ?, color = ?, icon = ?, position = COALESCE(?, position),
                 collection_id = CASE WHEN ? THEN ? ELSE collection_id END
             WHERE id = ? AND workspace_id IN ({MY_WORKSPACES})"
        )))
        .bind(edit.name)
        .bind(edit.color)
        .bind(edit.icon)
        .bind(edit.position)
        .bind(edit.collection_id.is_some())
        .bind(edit.collection_id.flatten())
        .bind(label_id)
        .bind(user_id)
        .bind(user_id)
        .execute(&mut *tx)
        .await?;
        if result.rows_affected() == 0 {
            return Ok(false);
        }

        // Narrowing a label takes it off the notes filed elsewhere.
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM note_labels WHERE label_id = ? AND note_id NOT IN (
                 SELECT n.id FROM notes n JOIN labels l ON l.id = note_labels.label_id
                 WHERE {LABEL_FITS_NOTE}
             )"
        )))
        .bind(label_id)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(true)
    }

    pub async fn max_label_position(&self, workspace_id: &str) -> RepoResult<f64> {
        // 0.0, not 0: an integer literal makes the empty-sidebar case decode as
        // INTEGER and the f64 read fails (mirrors max_stage_position).
        let row = sqlx::query(
            "SELECT COALESCE(MAX(position), 0.0) AS m FROM labels WHERE workspace_id = ?",
        )
        .bind(workspace_id)
        .fetch_one(&self.pool)
        .await?;
        Ok(row.get("m"))
    }

    pub async fn delete_label(&self, user_id: &str, label_id: &str) -> RepoResult<bool> {
        let result = sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM labels WHERE id = ? AND workspace_id IN ({MY_WORKSPACES})"
        )))
        .bind(label_id)
        .bind(user_id)
        .bind(user_id)
        .execute(&self.pool)
        .await?;
        Ok(result.rows_affected() > 0)
    }

    pub async fn set_note_labels(&self, note_id: &str, label_ids: &[String]) -> RepoResult<()> {
        let mut tx = self.pool.begin().await?;
        sqlx::query("DELETE FROM note_labels WHERE note_id = ?")
            .bind(note_id)
            .execute(&mut *tx)
            .await?;
        for label_id in label_ids {
            // The join keeps a stray id from attaching a label from another
            // workspace, or one limited to another collection.
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "INSERT OR IGNORE INTO note_labels (workspace_id, note_id, label_id)
                 SELECT n.workspace_id, n.id, l.id FROM notes n
                 JOIN labels l ON {LABEL_FITS_NOTE}
                 WHERE n.id = ? AND l.id = ?"
            )))
            .bind(note_id)
            .bind(label_id)
            .execute(&mut *tx)
            .await?;
        }
        tx.commit().await?;
        Ok(())
    }

    /// Drops the labels `note_id` may no longer carry where it is filed now.
    /// Another workspace's labels cannot be attached at all (the composite
    /// foreign keys on note_labels), so what is left to drop is a label
    /// limited to the collection the note just left.
    pub async fn prune_foreign_labels(&self, note_id: &str) -> RepoResult<()> {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM note_labels WHERE note_id = ? AND label_id NOT IN (
                 SELECT l.id FROM labels l JOIN notes n ON n.id = note_labels.note_id
                 WHERE {LABEL_FITS_NOTE}
             )"
        )))
        .bind(note_id)
        .execute(&self.pool)
        .await?;
        Ok(())
    }
}
