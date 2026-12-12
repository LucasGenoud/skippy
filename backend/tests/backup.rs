//! Nightly backups and the restore command, over real files.

use std::path::{Path, PathBuf};

use chrono::{DateTime, Utc};
use sqlx::sqlite::{SqliteConnectOptions, SqlitePool};
use sticky_notes_server::backup::{self, BackupConfig};
use sticky_notes_server::files::{DiskStore, FileStore};
use sticky_notes_server::search::SqliteVectorIndex;
use sticky_notes_server::store::sqlite::SqliteRepository;

struct Server {
    root: PathBuf,
    db: PathBuf,
    files: DiskStore,
    config: BackupConfig,
}

impl Server {
    fn new() -> Self {
        let root = std::env::temp_dir().join(format!("skippy-backup-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir_all(root.join("backups")).unwrap();
        let dir = root.join("backups");
        let config = BackupConfig::from_lookup(|key| {
            (key == "BACKUP_DIR").then(|| dir.to_str().unwrap().to_string())
        });
        Self {
            db: root.join("notes.db"),
            files: DiskStore::new(root.join("uploads")),
            config: config.unwrap().unwrap(),
            root,
        }
    }

    async fn repo(&self) -> SqliteRepository {
        SqliteRepository::connect(self.db.to_str().unwrap())
            .await
            .unwrap()
    }

    async fn sql(&self, sql: &'static str) {
        let pool = open(&self.db).await;
        sqlx::raw_sql(sql).execute(&pool).await.unwrap();
        pool.close().await;
    }

    async fn titles(&self) -> Vec<String> {
        let pool = open(&self.db).await;
        let titles = sqlx::query_scalar("SELECT title FROM notes ORDER BY title")
            .fetch_all(&pool)
            .await
            .unwrap();
        pool.close().await;
        titles
    }

    /// A note holding one attachment.
    async fn seed(&self) {
        drop(self.repo().await);
        self.sql(
            "INSERT INTO users VALUES ('u','User','u@test','hash','now');
             INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
             INSERT INTO notes(id,workspace_id,title,created_at,updated_at) VALUES('n','w','Kept','now','now');
             INSERT INTO attachments(id,note_id,mime,created_at) VALUES('pic','n','image/png','now');",
        )
        .await;
        self.files.save("pic", b"picture").await.unwrap();
    }

    async fn back_up(&self, at: &str) -> anyhow::Result<backup::BackupReport> {
        let repo = self.repo().await;
        backup::run(&repo, &self.files, &self.db, &self.config, time(at)).await
    }

    fn backup_file(&self, name: &str) -> PathBuf {
        self.config.dir.join(name)
    }

    fn listed(&self, dir: &str) -> Vec<String> {
        let mut names: Vec<String> = std::fs::read_dir(self.root.join(dir))
            .unwrap()
            .map(|entry| entry.unwrap().file_name().into_string().unwrap())
            .collect();
        names.sort();
        names
    }
}

impl Drop for Server {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.root);
    }
}

async fn open(path: &Path) -> SqlitePool {
    SqlitePool::connect_with(SqliteConnectOptions::new().filename(path))
        .await
        .unwrap()
}

fn time(at: &str) -> DateTime<Utc> {
    at.parse().unwrap()
}

const FIRST: &str = "2026-12-10T03:00:00Z";
const FIRST_FILE: &str = "skippy-20261210-030000Z.db";

#[tokio::test]
async fn a_backup_restores_notes_and_attachments() {
    let server = Server::new();
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    assert_eq!(server.listed("backups"), ["attachments", FIRST_FILE]);

    server.sql("UPDATE notes SET title = 'Ruined'").await;
    server.files.delete("pic").await.unwrap();

    let restored = backup::restore(&server.db, &server.files, &server.config.dir, "latest")
        .await
        .unwrap();

    assert_eq!(server.titles().await, ["Kept"]);
    assert_eq!(server.files.read("pic").await.unwrap(), b"picture");
    // What was replaced is still there.
    let aside = restored.previous.expect("the old database is kept");
    let pool = open(&aside).await;
    let title: String = sqlx::query_scalar("SELECT title FROM notes")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(title, "Ruined");
    // And the server opens the restored database.
    drop(server.repo().await);
}

#[tokio::test]
async fn a_backup_restores_onto_a_new_machine() {
    let server = Server::new();
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    std::fs::remove_file(&server.db).unwrap();
    std::fs::remove_dir_all(server.root.join("uploads")).unwrap();

    let restored = backup::restore(&server.db, &server.files, &server.config.dir, FIRST_FILE)
        .await
        .unwrap();

    assert!(restored.previous.is_none());
    assert_eq!(server.titles().await, ["Kept"]);
    assert_eq!(server.files.read("pic").await.unwrap(), b"picture");
}

#[tokio::test]
async fn the_search_index_survives_a_backup() {
    let server = Server::new();
    server.seed().await;
    let path = server.db.to_str().unwrap();
    drop(SqliteVectorIndex::connect(path, 4, "fake:4").await.unwrap());
    server
        .sql("CREATE VIRTUAL TABLE note_vec_x USING vec0(embedding float[4])")
        .await;
    server.back_up(FIRST).await.unwrap();
    backup::restore(&server.db, &server.files, &server.config.dir, "latest")
        .await
        .unwrap();
    assert_eq!(server.titles().await, ["Kept"]);
}

#[tokio::test]
async fn a_damaged_backup_is_refused_and_changes_nothing() {
    let server = Server::new();
    server.seed().await;
    for (name, bytes) in [
        ("skippy-20261209-030000Z.db", &b"not a database, at all"[..]),
        ("skippy-20261208-030000Z.db", &b""[..]),
    ] {
        std::fs::write(server.backup_file(name), bytes).unwrap();
        let result = backup::restore(&server.db, &server.files, &server.config.dir, name).await;
        assert!(result.is_err(), "{name}");
    }
    assert_eq!(server.titles().await, ["Kept"]);
    assert_eq!(
        server.listed(""),
        ["backups", "notes.db", "notes.db.lock", "uploads"]
    );
}

#[tokio::test]
async fn restore_only_reads_files_in_the_backup_folder() {
    let server = Server::new();
    server.seed().await;
    for name in [
        "../notes.db",
        "notes.db",
        "/etc/passwd",
        "skippy-missing.db",
    ] {
        let result = backup::restore(&server.db, &server.files, &server.config.dir, name).await;
        assert!(result.is_err(), "{name}");
    }
}

#[tokio::test]
async fn restore_waits_for_the_server_to_stop() {
    let server = Server::new();
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    let running = backup::lock_database(&server.db).unwrap();

    let refused = backup::restore(&server.db, &server.files, &server.config.dir, "latest").await;
    assert!(refused.unwrap_err().to_string().contains("running"));

    drop(running);
    backup::restore(&server.db, &server.files, &server.config.dir, "latest")
        .await
        .unwrap();
}

#[tokio::test]
async fn a_failed_backup_leaves_the_good_ones_alone() {
    let server = Server::new();
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    // The attachment folder cannot be written.
    std::fs::remove_dir_all(server.backup_file("attachments")).unwrap();
    std::fs::write(server.backup_file("attachments"), b"in the way").unwrap();

    assert!(server.back_up("2026-12-11T03:00:00Z").await.is_err());

    assert_eq!(server.listed("backups"), ["attachments", FIRST_FILE]);
    assert_eq!(
        server.listed(""),
        ["backups", "notes.db", "uploads"],
        "no leftovers beside the database"
    );
}

#[tokio::test]
async fn a_missing_attachment_is_reported_but_the_notes_are_saved() {
    let server = Server::new();
    server.seed().await;
    server.files.delete("pic").await.unwrap();
    let report = server.back_up(FIRST).await.unwrap();
    assert_eq!(report.missing, 1);
    assert_eq!(server.listed("backups"), ["attachments", FIRST_FILE]);
}

#[tokio::test]
async fn old_backups_go_with_the_attachments_only_they_used() {
    let mut server = Server::new();
    server.config.keep_daily = 1;
    server.config.keep_weekly = 0;
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    std::fs::write(server.backup_file("my-own-file.txt"), b"mine").unwrap();

    server
        .sql(
            "DELETE FROM attachments;
             INSERT INTO attachments(id,note_id,mime,created_at) VALUES('new','n','image/png','now');",
        )
        .await;
    server.files.save("new", b"newer").await.unwrap();
    server.back_up("2026-12-11T03:00:00Z").await.unwrap();

    assert_eq!(
        server.listed("backups"),
        [
            "attachments",
            "my-own-file.txt",
            "skippy-20261211-030000Z.db"
        ]
    );
    assert_eq!(server.listed("backups/attachments"), ["new"]);
}

#[tokio::test]
async fn attachments_stay_while_a_kept_backup_cannot_be_read() {
    let server = Server::new();
    server.seed().await;
    server.back_up(FIRST).await.unwrap();
    std::fs::write(server.backup_file("skippy-20261209-030000Z.db"), b"damaged").unwrap();
    server.sql("DELETE FROM attachments").await;
    server.back_up("2026-12-11T03:00:00Z").await.unwrap();
    assert_eq!(server.listed("backups/attachments"), ["pic"]);
}
