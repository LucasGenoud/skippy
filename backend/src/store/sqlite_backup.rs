//! Copies of the live database, and reading one back before trusting it.

use std::path::Path;

use sqlx::sqlite::{SqliteConnectOptions, SqlitePool, SqlitePoolOptions};

use super::sqlite::SqliteRepository;

impl SqliteRepository {
    /// Writes a consistent copy of the database to `path`, which must not
    /// exist, while the server keeps running.
    pub async fn copy_database(&self, path: &Path) -> anyhow::Result<()> {
        sqlx::query("VACUUM INTO ?")
            .bind(utf8(path)?)
            .execute(&self.pool)
            .await?;
        Ok(())
    }
}

/// Checks that the database at `path` is sound and is Skippy's, and lists the
/// attachments it refers to.
pub async fn verify_database(path: &Path) -> anyhow::Result<Vec<String>> {
    // The search index's tables cannot be checked without its extension.
    crate::search::register_sqlite_vec();
    let pool = open_read_only(path).await?;
    let result = read_verified(&pool).await;
    pool.close().await;
    result
}

/// The attachments the database at `path` refers to.
pub async fn attachment_ids(path: &Path) -> anyhow::Result<Vec<String>> {
    let pool = open_read_only(path).await?;
    let result = read_attachment_ids(&pool).await;
    pool.close().await;
    result
}

async fn open_read_only(path: &Path) -> anyhow::Result<SqlitePool> {
    let options = SqliteConnectOptions::new().filename(path).read_only(true);
    let pool = SqlitePoolOptions::new()
        .max_connections(1)
        .connect_with(options)
        .await?;
    Ok(pool)
}

async fn read_verified(pool: &SqlitePool) -> anyhow::Result<Vec<String>> {
    let problems: Vec<String> = sqlx::query_scalar("PRAGMA integrity_check")
        .fetch_all(pool)
        .await?;
    if problems != ["ok"] {
        anyhow::bail!("the database is damaged: {}", problems.join("; "));
    }
    read_attachment_ids(pool).await
}

async fn read_attachment_ids(pool: &SqlitePool) -> anyhow::Result<Vec<String>> {
    let ids = sqlx::query_scalar("SELECT id FROM attachments")
        .fetch_all(pool)
        .await?;
    Ok(ids)
}

fn utf8(path: &Path) -> anyhow::Result<&str> {
    path.to_str()
        .ok_or_else(|| anyhow::anyhow!("{} is not valid UTF-8", path.display()))
}
