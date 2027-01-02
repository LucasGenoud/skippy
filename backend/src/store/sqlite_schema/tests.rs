    use sqlx::sqlite::{SqliteConnectOptions, SqlitePoolOptions};
    use uuid::Uuid;

    use crate::models::User;
    use crate::store::sqlite::SqliteRepository;

    #[tokio::test]
    async fn incomplete_copies_are_reclaimed() {
        use crate::models::Workspace;
        let path = std::env::temp_dir().join(format!("skippy-copy-{}.db", Uuid::new_v4()));
        let repo = SqliteRepository::connect(path.to_str().unwrap())
            .await
            .unwrap();
        repo.create_user(&User {
            id: "u".into(),
            name: "User".into(),
            email: "u@test".into(),
            password_hash: "hash".into(),
            avatar: None,
        })
        .await
        .unwrap();
        let original = Workspace {
            id: "original".into(),
            owner_id: "u".into(),
            name: "Original".into(),
            notes_enabled: true,
            board_enabled: true,
            is_default: true,
            created_at: "now".into(),
            ai: Default::default(),
        };
        repo.insert_workspace(&original).await.unwrap();
        let copy = Workspace {
            id: "copy".into(),
            is_default: false,
            ..original
        };
        repo.insert_workspace_copy(&copy).await.unwrap();
        sqlx::raw_sql("INSERT INTO notes(id,workspace_id,created_at,updated_at) VALUES('n','copy','now','now');
            INSERT INTO attachments(id,note_id,mime,created_at) VALUES('blob','n','image/png','now');")
            .execute(&repo.pool).await.unwrap();
        assert_eq!(repo.workspaces_for_user("u").await.unwrap().len(), 1);
        repo.pool.close().await;
        let repo = SqliteRepository::connect(path.to_str().unwrap())
            .await
            .unwrap();
        assert!(repo.workspace("copy").await.unwrap().is_none());
        assert!(repo.workspace("original").await.unwrap().is_some());
        assert!(repo.cleanup_stats().await.unwrap().pending > 0);
        repo.pool.close().await;
        std::fs::remove_file(path).unwrap();
    }

    #[tokio::test]
    async fn workspace_ai_switches_start_from_the_owners_settings() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        // The table as it was before the switches existed.
        for column in [
            "ai_enabled",
            "ai_labeling",
            "ai_chat",
            "ai_writing",
            "assistant_access",
            "ai_search",
            "ai_transcription",
            "ai_image_text",
        ] {
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "ALTER TABLE workspaces DROP COLUMN {column}"
            )))
            .execute(&pool)
            .await
            .unwrap();
        }
        sqlx::raw_sql(
            r#"INSERT INTO users VALUES ('u','User','u@test','hash','now'), ('v','Other','v@test','hash','now');
            INSERT INTO user_settings VALUES ('u', '{"llm_labeling": false, "llm_chat": true}');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now'), ('x','v','Other','now');"#,
        )
        .execute(&pool)
        .await
        .unwrap();
        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();

        let switches = |id: &'static str| {
            let pool = pool.clone();
            async move {
                sqlx::query_as::<_, (i64, i64, i64, i64, i64)>(
                    "SELECT ai_enabled, ai_labeling, ai_chat, ai_writing, assistant_access
                     FROM workspaces WHERE id = ?",
                )
                .bind(id)
                .fetch_one(&pool)
                .await
                .unwrap()
            }
        };
        assert_eq!(switches("w").await, (1, 0, 1, 1, 1));
        assert_eq!(switches("x").await, (1, 1, 1, 1, 1));
        let services: (i64, i64, i64) = sqlx::query_as(
            "SELECT ai_search, ai_transcription, ai_image_text FROM workspaces WHERE id = 'w'",
        )
        .fetch_one(&pool)
        .await
        .unwrap();
        assert_eq!(services, (1, 1, 1), "services start on");
    }

    #[tokio::test]
    async fn existing_tokens_keep_reaching_every_workspace() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        // The table as it was before tokens could be limited to a workspace.
        sqlx::raw_sql(
            "CREATE TABLE api_tokens (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                name TEXT NOT NULL CHECK (trim(name) <> ''),
                digest TEXT NOT NULL UNIQUE,
                scope TEXT NOT NULL CHECK (scope IN ('read', 'write')),
                created_at TEXT NOT NULL,
                last_used_at TEXT
            ) STRICT;",
        )
        .execute(&pool)
        .await
        .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        sqlx::raw_sql(
            "INSERT INTO users VALUES ('u','User','u@test','hash','now');
             INSERT INTO api_tokens VALUES ('t','u','Claude','d','read','now',NULL);",
        )
        .execute(&pool)
        .await
        .unwrap();
        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();

        let limited: i64 = sqlx::query_scalar("SELECT limited FROM api_tokens WHERE id = 't'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(limited, 0);
    }

    #[tokio::test]
    async fn a_token_limited_to_one_workspace_keeps_its_reach() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        // The table as it was when a token held a single workspace.
        sqlx::raw_sql(
            "CREATE TABLE api_tokens (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                name TEXT NOT NULL CHECK (trim(name) <> ''),
                digest TEXT NOT NULL UNIQUE,
                scope TEXT NOT NULL CHECK (scope IN ('read', 'write', 'manage')),
                created_at TEXT NOT NULL,
                last_used_at TEXT,
                workspace_id TEXT REFERENCES workspaces(id) ON DELETE CASCADE
            ) STRICT;",
        )
        .execute(&pool)
        .await
        .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        sqlx::raw_sql(
            "INSERT INTO users VALUES ('u','User','u@test','hash','now');
             INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
             INSERT INTO api_tokens VALUES ('t','u','Claude','d','read','now',NULL,'w');",
        )
        .execute(&pool)
        .await
        .unwrap();
        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();

        let limited: i64 = sqlx::query_scalar("SELECT limited FROM api_tokens WHERE id = 't'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(limited, 1);
        let reach: Vec<String> = sqlx::query_scalar(
            "SELECT workspace_id FROM api_token_workspaces WHERE token_id = 't'",
        )
        .fetch_all(&pool)
        .await
        .unwrap();
        assert_eq!(reach, ["w"]);
    }

    #[tokio::test]
    async fn older_kind_checks_widen_without_touching_notes() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        // A database from before drawings, in both spellings the check has had.
        let old = super::SCHEMA
            .replacen(
                super::migrations::NOTE_KINDS,
                "'text', 'markdown', 'checklist', 'audio'",
                1,
            )
            .replacen(
                super::migrations::NOTE_KINDS,
                "'text','markdown','checklist','audio'",
                1,
            );
        assert!(!old.contains("'drawing'"));
        assert!(!old.contains("'tracker'"));
        sqlx::raw_sql(sqlx::AssertSqlSafe(old.as_str()))
            .execute(&pool)
            .await
            .unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
            INSERT INTO notes(id,workspace_id,title,created_at,updated_at) VALUES('n','w','Keep me','now','now');")
            .execute(&pool).await.unwrap();

        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();

        sqlx::raw_sql("INSERT INTO notes(id,workspace_id,kind,created_at,updated_at) VALUES('d','w','drawing','now','now');
            INSERT INTO note_versions(id,note_id,kind,created_at) VALUES('v','d','drawing','now');")
            .execute(&pool).await.unwrap();
        let kept: String = sqlx::query_scalar("SELECT title FROM notes WHERE id='n'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(kept, "Keep me");
        let refused = sqlx::raw_sql("INSERT INTO notes(id,workspace_id,kind,created_at,updated_at) VALUES('x','w','sketch','now','now')")
            .execute(&pool)
            .await;
        assert!(refused.is_err());
        let check: String = sqlx::query_scalar("PRAGMA integrity_check")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(check, "ok");
    }

    #[tokio::test]
    async fn older_repeat_check_accepts_intervals() {
        const OLD: &str = "reminder_repeat IN ('daily', 'weekly', 'monthly', 'yearly')";
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        // The tables as a database from before intervals has them.
        let old = super::SCHEMA.replace("reminder_repeat <> ''", OLD);
        assert!(old.contains(OLD));
        sqlx::raw_sql(sqlx::AssertSqlSafe(old)).execute(&pool).await.unwrap();

        super::initialize(&pool).await.unwrap();

        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
            INSERT INTO collections(id,workspace_id,name) VALUES('c','w','General');
            INSERT INTO notes(id,workspace_id,collection_id,reminder_at,reminder_repeat,created_at,updated_at)
                VALUES('n','w','c','now','weekly:2','now','now');
            INSERT INTO note_item_reminders VALUES('n','i','now','weekdays',NULL);")
            .execute(&pool).await.unwrap();
    }

    #[tokio::test]
    async fn older_sort_check_widens_to_reminder() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        // Put back the check a database from before the reminder sort has.
        super::migrations::widen_checks(
            &pool,
            &["collections"],
            "sort IN (",
            "'custom','edited','newest','oldest'",
        )
        .await
        .unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');")
            .execute(&pool).await.unwrap();
        let due = "INSERT INTO collections(id,workspace_id,name,sort) VALUES('c','w','Due','reminder')";
        assert!(sqlx::raw_sql(due).execute(&pool).await.is_err());

        super::initialize(&pool).await.unwrap();

        sqlx::raw_sql(due).execute(&pool).await.unwrap();
    }

    #[tokio::test]
    async fn older_token_scope_check_widens_to_manage() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        // Put back the check a database from before the manage scope has.
        super::migrations::widen_checks(&pool, &["api_tokens"], "scope IN (", "'read', 'write'")
            .await
            .unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');")
            .execute(&pool)
            .await
            .unwrap();
        let manage = "INSERT INTO api_tokens(id,user_id,name,digest,scope,created_at)
            VALUES('t','u','Claude','d','manage','now')";
        assert!(sqlx::raw_sql(manage).execute(&pool).await.is_err());

        super::initialize(&pool).await.unwrap();

        sqlx::raw_sql(manage).execute(&pool).await.unwrap();
    }

    #[tokio::test]
    async fn retired_tasks_layout_falls_back_to_masonry() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        // A database that ran the short-lived task-list layout.
        super::migrations::widen_checks(
            &pool,
            &["collections"],
            "layout IN (",
            "'masonry','list','board','calendar','tasks'",
        )
        .await
        .unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
            INSERT INTO collections(id,workspace_id,name,layout) VALUES('c','w','To do','tasks');")
            .execute(&pool).await.unwrap();

        super::initialize(&pool).await.unwrap();

        let layout: String = sqlx::query_scalar("SELECT layout FROM collections WHERE id='c'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(layout, "masonry");
        let check: String = sqlx::query_scalar("PRAGMA integrity_check")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(check, "ok");
    }

    #[tokio::test]
    async fn older_layout_check_widens_to_calendar() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        // Put back the check a database from before calendars has.
        super::migrations::widen_checks(
            &pool,
            &["collections"],
            "layout IN (",
            "'masonry','list','board'",
        )
        .await
        .unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');")
            .execute(&pool).await.unwrap();
        let calendar = "INSERT INTO collections(id,workspace_id,name,layout) VALUES('c','w','Journal','calendar')";
        assert!(sqlx::raw_sql(calendar).execute(&pool).await.is_err());

        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();

        sqlx::raw_sql(calendar).execute(&pool).await.unwrap();
        let kept: String = sqlx::query_scalar("SELECT name FROM collections WHERE id='w-general'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(kept, "General");
        let refused = sqlx::raw_sql("UPDATE collections SET layout='timeline' WHERE id='c'")
            .execute(&pool)
            .await;
        assert!(refused.is_err());
    }

    #[tokio::test]
    async fn collections_migrate_without_loss() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        sqlx::raw_sql("INSERT INTO users VALUES ('u','User','u@test','hash','now');
            INSERT INTO workspaces(id,owner_id,name,notes_enabled,board_enabled,created_at) VALUES('w','u','Work',0,1,'now');
            INSERT INTO stages(id,workspace_id,name) VALUES('s','w','Doing');
            INSERT INTO notes(id,workspace_id,title,stage_id,created_at,updated_at) VALUES('n','w','Keep me','s','now','now');")
            .execute(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();
        let name: String = sqlx::query_scalar(
            "SELECT title FROM notes WHERE id='n' AND stage_id='s' AND collection_id='w-general'",
        )
        .fetch_one(&pool)
        .await
        .unwrap();
        assert_eq!(name, "Keep me");
        let layout: String =
            sqlx::query_scalar("SELECT layout FROM collections WHERE id='w-general'")
                .fetch_one(&pool)
                .await
                .unwrap();
        assert_eq!(layout, "board");
        let count: i64 = sqlx::query_scalar("SELECT count(*) FROM collections")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(count, 1);
        assert!(
            sqlx::query("PRAGMA foreign_key_check")
                .fetch_all(&pool)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn cancelled_collection_schema_is_upgraded_without_deleting_notes() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        sqlx::raw_sql(
            "CREATE TABLE collections (
                workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                id TEXT NOT NULL, name TEXT NOT NULL,
                layout TEXT NOT NULL DEFAULT 'masonry', position REAL NOT NULL DEFAULT 0,
                PRIMARY KEY(workspace_id,id)
             ) STRICT;
             CREATE TRIGGER workspace_inbox AFTER INSERT ON workspaces BEGIN
                INSERT INTO collections(workspace_id,id,name) VALUES(NEW.id,'inbox','Inbox');
             END;
             INSERT INTO users VALUES('u','User','u@test','hash','now');
             INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
             INSERT INTO stages(id,workspace_id,name) VALUES('s','w','Doing');
             INSERT INTO notes(id,workspace_id,title,stage_id,created_at,updated_at)
                VALUES('n','w','Keep me','s','now','now');",
        )
        .execute(&pool)
        .await
        .unwrap();

        super::initialize(&pool).await.unwrap();

        let collection: String = sqlx::query_scalar("SELECT collection_id FROM notes WHERE id='n'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(collection, "w-inbox");
        let name: String = sqlx::query_scalar("SELECT name FROM collections WHERE id='w-inbox'")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(name, "General");
        assert!(
            sqlx::query("PRAGMA foreign_key_check")
                .fetch_all(&pool)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn previous_collection_assignments_survive_the_new_schema() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::raw_sql(super::SCHEMA).execute(&pool).await.unwrap();
        sqlx::raw_sql(
            "CREATE TABLE collections (
                workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                id TEXT NOT NULL, name TEXT NOT NULL,
                layout TEXT NOT NULL DEFAULT 'masonry', position REAL NOT NULL DEFAULT 0,
                PRIMARY KEY(workspace_id,id)
             ) STRICT;
             ALTER TABLE notes ADD COLUMN collection_id TEXT NOT NULL DEFAULT 'inbox';
             ALTER TABLE stages ADD COLUMN collection_id TEXT NOT NULL DEFAULT 'inbox';
             INSERT INTO users VALUES('u','User','u@test','hash','now');
             INSERT INTO workspaces(id,owner_id,name,created_at) VALUES('w','u','Work','now');
             INSERT INTO collections VALUES('w','inbox','Inbox','masonry',0);
             INSERT INTO collections VALUES('w','projects','Projects','board',1);
             INSERT INTO stages(id,workspace_id,name,collection_id) VALUES('s','w','Doing','projects');
             INSERT INTO notes(id,workspace_id,title,stage_id,created_at,updated_at,collection_id)
                VALUES('n','w','Keep me','s','now','now','projects');",
        )
        .execute(&pool)
        .await
        .unwrap();

        super::initialize(&pool).await.unwrap();

        let assignment: (String, String) = sqlx::query_as(
            "SELECT n.collection_id,s.collection_id FROM notes n JOIN stages s ON s.id=n.stage_id WHERE n.id='n'",
        )
        .fetch_one(&pool)
        .await
        .unwrap();
        assert_eq!(assignment, ("w-projects".into(), "w-projects".into()));
        assert_eq!(
            sqlx::query_scalar::<_, i64>("SELECT count(*) FROM collections")
                .fetch_one(&pool)
                .await
                .unwrap(),
            2
        );
        assert!(
            sqlx::query("PRAGMA foreign_key_check")
                .fetch_all(&pool)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn legacy_views_move_once() {
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        sqlx::raw_sql(r#"
            INSERT INTO users VALUES ('u', 'User', 'u@example.test', 'hash', 'now');
            INSERT INTO workspaces (id, owner_id, name, is_default, created_at) VALUES ('w', 'u', 'My notes', 1, 'now');
            INSERT INTO user_settings VALUES ('u', '{"theme":"dark","saved_views":[{"id":"v","name":"Pinned","query":"is:pinned"}]}');
        "#).execute(&pool).await.unwrap();
        super::initialize(&pool).await.unwrap();
        let count: i64 =
            sqlx::query_scalar("SELECT count(*) FROM smart_views WHERE workspace_id = 'w'")
                .fetch_one(&pool)
                .await
                .unwrap();
        assert_eq!(count, 1);
        sqlx::query("DELETE FROM smart_views")
            .execute(&pool)
            .await
            .unwrap();
        super::initialize(&pool).await.unwrap();
        let count: i64 = sqlx::query_scalar("SELECT count(*) FROM smart_views")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(count, 0);
        let data: String = sqlx::query_scalar("SELECT data FROM user_settings")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_eq!(
            serde_json::from_str::<serde_json::Value>(&data).unwrap(),
            serde_json::json!({"theme":"dark"})
        );
    }

    #[tokio::test]
    async fn workspace_integrity_is_enforced_by_foreign_keys_and_checks() {
        let path = std::env::temp_dir().join(format!("skippy-schema-{}.db", Uuid::new_v4()));
        let path_text = path.to_str().unwrap();
        let repo = SqliteRepository::connect(path_text).await.unwrap();
        drop(repo);
        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect_with(
                SqliteConnectOptions::new()
                    .filename(&path)
                    .foreign_keys(true),
            )
            .await
            .unwrap();

        sqlx::raw_sql(
            "INSERT INTO users (id, name, email, password_hash, created_at) VALUES
                 ('u1', 'One', 'one@example.test', 'hash', '2026-01-01T00:00:00Z'),
                 ('u2', 'Two', 'two@example.test', 'hash', '2026-01-01T00:00:00Z');
             INSERT INTO workspaces (id, owner_id, name, is_default, created_at) VALUES
                 ('w1', 'u1', 'One', 1, '2026-01-01T00:00:00Z'),
                 ('w2', 'u2', 'Two', 1, '2026-01-01T00:00:00Z');
             INSERT INTO stages (id, workspace_id, name) VALUES ('s2', 'w2', 'Other');
             INSERT INTO labels (id, workspace_id, name) VALUES ('l2', 'w2', 'Other');
             INSERT INTO notes
                 (id, workspace_id, created_by, created_at, updated_at)
             VALUES ('n1', 'w1', 'u1', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z')",
        )
        .execute(&pool)
        .await
        .unwrap();

        assert!(
            sqlx::query("UPDATE notes SET stage_id = 's2' WHERE id = 'n1'")
                .execute(&pool)
                .await
                .is_err()
        );
        assert!(
            sqlx::query(
                "INSERT INTO note_labels (workspace_id, note_id, label_id)
                 VALUES ('w1', 'n1', 'l2')",
            )
            .execute(&pool)
            .await
            .is_err()
        );
        assert!(
            sqlx::query("UPDATE notes SET pinned = 2 WHERE id = 'n1'")
                .execute(&pool)
                .await
                .is_err()
        );
        assert!(
            sqlx::query("UPDATE notes SET trashed = 1 WHERE id = 'n1'")
                .execute(&pool)
                .await
                .is_err()
        );
        sqlx::query(
            "UPDATE notes SET trashed = 1, trashed_at = '2026-01-02T00:00:00Z'
             WHERE id = 'n1'",
        )
        .execute(&pool)
        .await
        .unwrap();
        assert!(
            sqlx::query("UPDATE notes SET trashed = 0 WHERE id = 'n1'")
                .execute(&pool)
                .await
                .is_err()
        );
        sqlx::query("UPDATE notes SET trashed = 0, trashed_at = NULL WHERE id = 'n1'")
            .execute(&pool)
            .await
            .unwrap();

        pool.close().await;
        let _ = std::fs::remove_file(path);
    }

    /// An upgrade signs nobody out and silences nobody's reminders, and only
    /// the addresses in use at that moment are taken as confirmed.
    #[tokio::test]
    async fn an_upgrade_keeps_sessions_and_mail_recipients() {
        let path = std::env::temp_dir().join(format!("skippy-upgrade-{}.db", Uuid::new_v4()));
        let path_text = path.to_str().unwrap();
        let repo = SqliteRepository::connect(path_text).await.unwrap();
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
        drop(repo);

        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect_with(SqliteConnectOptions::new().filename(&path))
            .await
            .unwrap();
        sqlx::raw_sql(
            r#"ALTER TABLE sessions DROP COLUMN last_used_at;
               DROP TABLE mail_recipients;
               DELETE FROM app_meta WHERE key = 'mail_recipients_kept';
               INSERT INTO user_settings (user_id, data) VALUES ('u1', '{"smtp_to":" a@b.test "}');"#,
        )
        .execute(&pool)
        .await
        .unwrap();

        let repo = SqliteRepository::connect(path_text).await.unwrap();
        let user = repo.user_id_for_token("secret").await.unwrap();
        assert_eq!(user.as_deref(), Some("u1"));
        assert!(repo.is_mail_recipient("u1", "a@b.test").await.unwrap());
        drop(repo);

        sqlx::query(r#"UPDATE user_settings SET data = '{"smtp_to":"new@b.test"}'"#)
            .execute(&pool)
            .await
            .unwrap();
        let repo = SqliteRepository::connect(path_text).await.unwrap();
        assert!(!repo.is_mail_recipient("u1", "new@b.test").await.unwrap());
        pool.close().await;
        drop(repo);
        let _ = std::fs::remove_file(path);
    }

    #[tokio::test]
    async fn session_bearer_tokens_are_hashed_at_rest() {
        let path = std::env::temp_dir().join(format!("skippy-session-{}.db", Uuid::new_v4()));
        let path_text = path.to_str().unwrap();
        let repo = SqliteRepository::connect(path_text).await.unwrap();
        repo.create_user(&User {
            id: "u1".to_string(),
            name: "One".to_string(),
            email: "one@example.test".to_string(),
            password_hash: "hash".to_string(),
            avatar: None,
        })
        .await
        .unwrap();
        repo.create_session("bearer-secret", "u1").await.unwrap();

        let pool = SqlitePoolOptions::new()
            .max_connections(1)
            .connect_with(SqliteConnectOptions::new().filename(&path))
            .await
            .unwrap();
        let stored: String = sqlx::query_scalar("SELECT token FROM sessions")
            .fetch_one(&pool)
            .await
            .unwrap();
        assert_ne!(stored, "bearer-secret");
        assert_eq!(stored.len(), 64);
        assert_eq!(
            repo.user_id_for_token("bearer-secret").await.unwrap(),
            Some("u1".to_string())
        );
        pool.close().await;
        drop(repo);
        let _ = std::fs::remove_file(path);
    }
