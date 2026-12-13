use sqlx::Row;

use super::RepoResult;
use super::sqlite::SqliteRepository;

/// A link preview as stored: its JSON and when it was fetched (unix seconds).
pub struct StoredPreview {
    pub preview: String,
    pub fetched_at: i64,
}

impl SqliteRepository {
    pub async fn link_preview(&self, url: &str) -> RepoResult<Option<StoredPreview>> {
        let row = sqlx::query("SELECT preview, fetched_at FROM link_previews WHERE url = ?")
            .bind(url)
            .fetch_optional(&self.pool)
            .await?;
        Ok(row.map(|row| StoredPreview {
            preview: row.get("preview"),
            fetched_at: row.get("fetched_at"),
        }))
    }

    /// Store a preview, and drop those nobody asked for since `forget_before`,
    /// so the table holds only links still being looked at.
    pub async fn put_link_preview(
        &self,
        url: &str,
        preview: &str,
        fetched_at: i64,
        forget_before: i64,
    ) -> RepoResult<()> {
        let mut tx = self.pool.begin().await?;
        sqlx::query(
            "INSERT INTO link_previews (url, preview, fetched_at) VALUES (?, ?, ?)
             ON CONFLICT (url) DO UPDATE
             SET preview = excluded.preview, fetched_at = excluded.fetched_at",
        )
        .bind(url)
        .bind(preview)
        .bind(fetched_at)
        .execute(&mut *tx)
        .await?;
        sqlx::query("DELETE FROM link_previews WHERE fetched_at < ?")
            .bind(forget_before)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        Ok(())
    }
}
