//! The upgrades that bring an older database up to the current schema. Each is
//! idempotent and runs at every start.

use sqlx::{Row, Sqlite, SqlitePool, Transaction};

/// Labels gained an optional collection. NULL offers a label in every
/// collection of its workspace, so existing labels keep working unchanged.
/// The triggers mirror the ones on stages: a label's collection is a live one
/// in its own workspace.
pub(super) async fn migrate_label_collections(pool: &SqlitePool) -> anyhow::Result<()> {
    const LABEL_COLLECTIONS: &str = r"
        ALTER TABLE labels ADD COLUMN collection_id TEXT REFERENCES collections(id);
        CREATE INDEX idx_labels_collection ON labels(collection_id) WHERE collection_id IS NOT NULL;
        CREATE TRIGGER label_collection_create BEFORE INSERT ON labels WHEN NEW.collection_id IS NOT NULL BEGIN
            SELECT RAISE(ABORT,'invalid collection') WHERE NOT EXISTS (
                SELECT 1 FROM collections WHERE id=NEW.collection_id AND workspace_id=NEW.workspace_id AND deleted=0);
        END;
        CREATE TRIGGER label_collection_check BEFORE UPDATE OF collection_id ON labels WHEN NEW.collection_id IS NOT NULL BEGIN
            SELECT RAISE(ABORT,'invalid collection') WHERE NOT EXISTS (
                SELECT 1 FROM collections WHERE id=NEW.collection_id AND workspace_id=NEW.workspace_id AND deleted=0);
        END;
    ";
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "labels", "collection_id").await? {
        sqlx::raw_sql(LABEL_COLLECTIONS).execute(&mut *tx).await?;
    }
    tx.commit().await?;
    Ok(())
}

pub(super) async fn migrate_grid_span(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "notes", "grid_span").await? {
        sqlx::query(
            "ALTER TABLE notes ADD COLUMN grid_span INTEGER NOT NULL DEFAULT 1 CHECK (grid_span BETWEEN 1 AND 3)",
        )
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Tokens went from one optional workspace to any number of them. A token
/// limited through the old `workspace_id` column keeps exactly that reach; the
/// column is then cleared, since its cascade would still revoke the token.
pub(super) async fn migrate_token_workspaces(pool: &SqlitePool) -> anyhow::Result<()> {
    const MOVE_REACH: &str = r"
        INSERT OR IGNORE INTO api_token_workspaces (token_id, workspace_id)
            SELECT id, workspace_id FROM api_tokens WHERE workspace_id IS NOT NULL;
        UPDATE api_tokens SET limited = 1, workspace_id = NULL WHERE workspace_id IS NOT NULL;
    ";
    // Created here rather than in SCHEMA because an older `api_tokens` has no
    // `limited` column until this runs.
    const REVOKE_UNREACHABLE: &str = r"
        CREATE TRIGGER IF NOT EXISTS api_token_unreachable
        AFTER DELETE ON api_token_workspaces
        WHEN NOT EXISTS (SELECT 1 FROM api_token_workspaces WHERE token_id = OLD.token_id) BEGIN
            DELETE FROM api_tokens WHERE id = OLD.token_id AND limited = 1;
        END;
    ";
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "api_tokens", "limited").await? {
        sqlx::query(
            "ALTER TABLE api_tokens ADD COLUMN limited INTEGER NOT NULL DEFAULT 0 CHECK (limited IN (0, 1))",
        )
        .execute(&mut *tx)
        .await?;
    }
    if table_has_column(&mut tx, "api_tokens", "workspace_id").await? {
        sqlx::raw_sql(MOVE_REACH).execute(&mut *tx).await?;
    }
    sqlx::raw_sql(REVOKE_UNREACHABLE).execute(&mut *tx).await?;
    tx.commit().await?;
    Ok(())
}

pub(super) async fn migrate_note_pattern(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "notes", "pattern").await? {
        sqlx::query("ALTER TABLE notes ADD COLUMN pattern TEXT NOT NULL DEFAULT 'none'")
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Notes gained one person to act on them.
pub(super) async fn migrate_note_assignee(pool: &SqlitePool) -> anyhow::Result<()> {
    const ADD_ASSIGNEE: &str = r"
        ALTER TABLE notes ADD COLUMN assignee_id TEXT REFERENCES users(id) ON DELETE SET NULL;
        CREATE INDEX idx_notes_assignee ON notes(assignee_id) WHERE assignee_id IS NOT NULL;
    ";
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "notes", "assignee_id").await? {
        sqlx::raw_sql(ADD_ASSIGNEE).execute(&mut *tx).await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Notes gained templates, which are notes under a flag.
pub(super) async fn migrate_note_templates(pool: &SqlitePool) -> anyhow::Result<()> {
    const ADD_TEMPLATE: &str = r"
        ALTER TABLE notes ADD COLUMN is_template INTEGER NOT NULL DEFAULT 0
            CHECK (is_template IN (0, 1))
    ";
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "notes", "is_template").await? {
        sqlx::query(ADD_TEMPLATE).execute(&mut *tx).await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Sessions gained a last use, which ends the ones nobody uses. Those already
/// open count from the upgrade.
pub(super) async fn migrate_session_use(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    if !table_has_column(&mut tx, "sessions", "last_used_at").await? {
        sqlx::query("ALTER TABLE sessions ADD COLUMN last_used_at TEXT NOT NULL DEFAULT ''")
            .execute(&mut *tx)
            .await?;
        sqlx::query("UPDATE sessions SET last_used_at = ?")
            .bind(super::super::sqlite_rows::now())
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Addresses in use before they had to be confirmed stay in use, once, so an
/// upgrade does not silence anyone's reminders.
pub(super) async fn keep_mail_recipients(pool: &SqlitePool) -> anyhow::Result<()> {
    const DONE: &str = "mail_recipients_kept";
    let mut tx = pool.begin().await?;
    let marked = sqlx::query("INSERT OR IGNORE INTO app_meta (key, value) VALUES (?, '1')")
        .bind(DONE)
        .execute(&mut *tx)
        .await?;
    if marked.rows_affected() > 0 {
        sqlx::query(
            "INSERT OR IGNORE INTO mail_recipients (user_id, address, confirmed_at)
             SELECT user_id, trim(json_extract(data, '$.smtp_to')), ? FROM user_settings
             WHERE json_type(data, '$.smtp_to') = 'text'
               AND trim(json_extract(data, '$.smtp_to')) <> ''",
        )
        .bind(super::super::sqlite_rows::now())
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// AI switches moved from each user's settings onto their workspaces. An
/// upgraded workspace starts from its owner's old choices: a feature they had
/// turned off stays off, and everything else starts on.
pub(super) async fn migrate_workspace_ai(pool: &SqlitePool) -> anyhow::Result<()> {
    const SWITCHES: [(&str, &str); 5] = [
        ("ai_enabled", ""),
        ("ai_labeling", "llm_labeling"),
        ("ai_chat", "llm_chat"),
        ("ai_writing", "llm_writing"),
        ("assistant_access", ""),
    ];
    let mut tx = pool.begin().await?;
    if table_has_column(&mut tx, "workspaces", "ai_enabled").await? {
        return Ok(());
    }
    for (column, _) in SWITCHES {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "ALTER TABLE workspaces ADD COLUMN {column} INTEGER NOT NULL DEFAULT 1 CHECK ({column} IN (0, 1))"
        )))
        .execute(&mut *tx)
        .await?;
    }
    for (column, setting) in SWITCHES.into_iter().filter(|(_, s)| !s.is_empty()) {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE workspaces SET {column} = 0 WHERE owner_id IN (
                 SELECT user_id FROM user_settings WHERE json_type(data, '$.{setting}') = 'false'
             )"
        )))
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Workspaces gained a switch for each outside service, all starting on.
pub(super) async fn migrate_workspace_services(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    for column in ["ai_search", "ai_transcription", "ai_image_text"] {
        if table_has_column(&mut tx, "workspaces", column).await? {
            continue;
        }
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "ALTER TABLE workspaces ADD COLUMN {column} INTEGER NOT NULL DEFAULT 1 CHECK ({column} IN (0, 1))"
        )))
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// The note kinds the `kind` checks on `notes` and `note_versions` allow.
/// `SCHEMA` spells the same list; [`migrate_note_kinds`] brings an older
/// database's checks up to it.
pub(super) const NOTE_KINDS: &str = "'text', 'markdown', 'checklist', 'audio', 'drawing', 'tracker'";

/// The layouts the `layout` check on `collections` allows.
/// `migrate_collections` spells the same list; [`migrate_collection_layouts`]
/// brings an older database's check up to it.
const COLLECTION_LAYOUTS: &str = "'masonry','list','board','calendar'";

/// The default orders the `sort` check on `collections` allows, kept in step
/// the same way by [`migrate_collection_sorts`].
const COLLECTION_SORTS: &str = "'custom','edited','newest','oldest','reminder'";

/// The scopes the `scope` check on `api_tokens` allows, kept in step with
/// `SCHEMA` by [`migrate_token_scopes`].
const TOKEN_SCOPES: &str = "'read', 'write', 'manage'";

/// Widens the `scope` check of a database created before a scope existed.
pub(super) async fn migrate_token_scopes(pool: &SqlitePool) -> anyhow::Result<()> {
    widen_checks(pool, &["api_tokens"], "scope IN (", TOKEN_SCOPES).await
}

/// Widens the `kind` check of a database created before a kind existed.
pub(super) async fn migrate_note_kinds(pool: &SqlitePool) -> anyhow::Result<()> {
    widen_checks(pool, &["notes", "note_versions"], "kind IN (", NOTE_KINDS).await
}

/// Widens the `layout` check of a database created before a layout existed.
pub(super) async fn migrate_collection_layouts(pool: &SqlitePool) -> anyhow::Result<()> {
    // The short-lived task-list layout falls back to the grid before the
    // check drops it.
    sqlx::query("UPDATE collections SET layout = 'masonry' WHERE layout = 'tasks'")
        .execute(pool)
        .await?;
    widen_checks(pool, &["collections"], "layout IN (", COLLECTION_LAYOUTS).await
}

/// Widens the `sort` check of a database created before a sort existed.
pub(super) async fn migrate_collection_sorts(pool: &SqlitePool) -> anyhow::Result<()> {
    widen_checks(pool, &["collections"], "sort IN (", COLLECTION_SORTS).await
}

/// Repeats outgrew a fixed list: `weekly:2` and `weekly:done` are cadences too.
pub(super) async fn migrate_reminder_repeats(pool: &SqlitePool) -> anyhow::Result<()> {
    const OPEN: &str = "reminder_repeat IN (";
    rewrite_checks(pool, &["notes", "note_item_reminders"], |sql| {
        let start = sql.find(OPEN)?;
        let end = start + sql[start..].find(')')? + 1;
        Some(format!("{}reminder_repeat <> ''{}", &sql[..start], &sql[end..]))
    })
    .await
}

/// Replaces the `{open}...)` list in each of `tables` with `allowed`.
pub(super) async fn widen_checks(
    pool: &SqlitePool,
    tables: &[&str],
    open: &str,
    allowed: &str,
) -> anyhow::Result<()> {
    rewrite_checks(pool, tables, |sql| widen_in_list(sql, open, allowed)).await
}

/// Loosens a CHECK in each of `tables`; `rewrite` answers the new definition,
/// or `None` for a table that needs none.
///
/// SQLite cannot alter a CHECK, so this rewrites the stored table definition,
/// the procedure SQLite documents for loosening a constraint: every existing
/// row already satisfies the wider check, so nothing on disk changes, and the
/// table's triggers, indexes and foreign keys stay as they are.
async fn rewrite_checks(
    pool: &SqlitePool,
    tables: &[&str],
    rewrite: impl Fn(&str) -> Option<String>,
) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    let mut widened = Vec::new();
    for &table in tables {
        let sql: String =
            sqlx::query_scalar("SELECT sql FROM sqlite_master WHERE type='table' AND name=?")
                .bind(table)
                .fetch_one(&mut *tx)
                .await?;
        if let Some(sql) = rewrite(&sql) {
            widened.push((table, sql));
        }
    }
    if widened.is_empty() {
        return Ok(());
    }

    let version: i64 = sqlx::query_scalar("PRAGMA schema_version")
        .fetch_one(&mut *tx)
        .await?;
    sqlx::query("PRAGMA writable_schema = ON")
        .execute(&mut *tx)
        .await?;
    for (table, sql) in widened {
        sqlx::query("UPDATE sqlite_master SET sql=? WHERE type='table' AND name=?")
            .bind(sql)
            .bind(table)
            .execute(&mut *tx)
            .await?;
    }
    // Other connections re-read the schema once its version moves.
    sqlx::query(sqlx::AssertSqlSafe(format!(
        "PRAGMA schema_version = {}",
        version + 1
    )))
    .execute(&mut *tx)
    .await?;
    sqlx::query("PRAGMA writable_schema = OFF")
        .execute(&mut *tx)
        .await?;
    let check: String = sqlx::query_scalar("PRAGMA quick_check")
        .fetch_one(&mut *tx)
        .await?;
    anyhow::ensure!(check == "ok", "widening checks on {tables:?} left {check}");
    tx.commit().await?;
    Ok(())
}

/// `sql` with its `{open}...)` list replaced by `allowed`, or `None` when it
/// already allows exactly those.
fn widen_in_list(sql: &str, open: &str, allowed: &str) -> Option<String> {
    let start = sql.find(open)? + open.len();
    let end = start + sql[start..].find(')')?;
    if &sql[start..end] == allowed {
        return None;
    }
    Some(format!("{}{allowed}{}", &sql[..start], &sql[end..]))
}

async fn table_exists(tx: &mut Transaction<'_, Sqlite>, table: &str) -> anyhow::Result<bool> {
    Ok(sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM sqlite_master WHERE type='table' AND name=?)",
    )
    .bind(table)
    .fetch_one(&mut **tx)
    .await?)
}

async fn table_has_column(
    tx: &mut Transaction<'_, Sqlite>,
    table: &str,
    column: &str,
) -> anyhow::Result<bool> {
    Ok(
        sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM pragma_table_info(?) WHERE name=?)")
            .bind(table)
            .bind(column)
            .fetch_one(&mut **tx)
            .await?,
    )
}

// Run once, atomically, on both fresh and existing workspace schemas.
pub(super) async fn migrate_collections(pool: &SqlitePool) -> anyhow::Result<()> {
    const CREATE_COLLECTIONS: &str = r"
        CREATE TABLE collections (
            id TEXT PRIMARY KEY,
            workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
            name TEXT NOT NULL CHECK (trim(name) <> ''),
            icon TEXT, color TEXT,
            layout TEXT NOT NULL DEFAULT 'masonry' CHECK (layout IN ('masonry','list','board','calendar')),
            sort TEXT NOT NULL DEFAULT 'custom' CHECK (sort IN ('custom','edited','newest','oldest','reminder')),
            position REAL NOT NULL DEFAULT 0,
            deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0,1)),
            UNIQUE(id, workspace_id)
        ) STRICT;
    ";
    const FINISH_COLLECTIONS: &str = r"
        CREATE INDEX IF NOT EXISTS idx_notes_workspace_position ON notes(workspace_id, position);
        CREATE INDEX IF NOT EXISTS idx_notes_trash_purge ON notes(trashed_at) WHERE trashed = 1;
        CREATE INDEX IF NOT EXISTS idx_notes_reminders ON notes(reminder_at) WHERE trashed = 0 AND reminder_fired_at IS NULL;
        CREATE INDEX IF NOT EXISTS idx_notes_stage ON notes(stage_id) WHERE stage_id IS NOT NULL;
        CREATE INDEX idx_notes_collection ON notes(collection_id,position);
        CREATE TRIGGER workspace_general AFTER INSERT ON workspaces BEGIN
            INSERT INTO collections(id,workspace_id,name) VALUES(NEW.id || '-general',NEW.id,'General');
        END;
        CREATE TRIGGER note_collection_insert AFTER INSERT ON notes WHEN NEW.collection_id IS NULL BEGIN
            UPDATE notes SET collection_id = (SELECT id FROM collections WHERE workspace_id=NEW.workspace_id AND deleted=0 ORDER BY position,id LIMIT 1) WHERE id=NEW.id;
        END;
        CREATE TRIGGER stage_collection_insert AFTER INSERT ON stages WHEN NEW.collection_id IS NULL BEGIN
            UPDATE stages SET collection_id = (SELECT id FROM collections WHERE workspace_id=NEW.workspace_id AND deleted=0 ORDER BY position,id LIMIT 1) WHERE id=NEW.id;
        END;
        CREATE TRIGGER note_collection_check BEFORE UPDATE OF collection_id,workspace_id,trashed ON notes BEGIN
            SELECT RAISE(ABORT,'invalid collection') WHERE NEW.collection_id IS NOT NULL AND NOT EXISTS (
                SELECT 1 FROM collections WHERE id=NEW.collection_id AND workspace_id=NEW.workspace_id AND (deleted=0 OR NEW.trashed=1));
        END;
        CREATE TRIGGER note_collection_create BEFORE INSERT ON notes WHEN NEW.collection_id IS NOT NULL BEGIN
            SELECT RAISE(ABORT,'invalid collection') WHERE NOT EXISTS (
                SELECT 1 FROM collections WHERE id=NEW.collection_id AND workspace_id=NEW.workspace_id AND (deleted=0 OR NEW.trashed=1));
        END;
        CREATE TRIGGER stage_collection_check BEFORE INSERT ON stages WHEN NEW.collection_id IS NOT NULL BEGIN
            SELECT RAISE(ABORT,'invalid collection') WHERE NOT EXISTS (
                SELECT 1 FROM collections WHERE id=NEW.collection_id AND workspace_id=NEW.workspace_id AND deleted=0);
        END;
        ALTER TABLE share_links ADD COLUMN collection_id TEXT REFERENCES collections(id);
        DROP INDEX uq_share_links_workspace_target;
        DROP INDEX uq_share_links_label_target;
        CREATE UNIQUE INDEX uq_share_links_workspace_target ON share_links(created_by,target,workspace_id,COALESCE(collection_id,'')) WHERE target IN ('notes','board');
        CREATE UNIQUE INDEX uq_share_links_label_target ON share_links(created_by,label_id,COALESCE(collection_id,'')) WHERE target='label';
        INSERT INTO app_meta VALUES('collections_v1','1');
    ";
    let mut conn = pool.acquire().await?;
    sqlx::query("PRAGMA foreign_keys = OFF")
        .execute(&mut *conn)
        .await?;
    let result = async {
        use sqlx::Acquire;
        let mut tx = conn.begin().await?;
        let done: i64 = sqlx::query_scalar("SELECT count(*) FROM app_meta WHERE key = 'collections_v1'")
            .fetch_one(&mut *tx).await?;
        if done == 0 {
            let old_collections = table_exists(&mut tx, "collections").await?;
            let notes_have_collection =
                table_has_column(&mut tx, "notes", "collection_id").await?;
            let stages_have_collection =
                table_has_column(&mut tx, "stages", "collection_id").await?;

            if !old_collections {
                sqlx::raw_sql(CREATE_COLLECTIONS).execute(&mut *tx).await?;
                sqlx::raw_sql(r"
                INSERT INTO collections (id,workspace_id,name,layout)
                    SELECT id || '-general',id,'General',CASE WHEN notes_enabled = 0 THEN 'board' ELSE 'masonry' END FROM workspaces;
                ALTER TABLE notes ADD COLUMN collection_id TEXT REFERENCES collections(id);
                UPDATE notes SET collection_id = workspace_id || '-general';
                CREATE TABLE stages_new (
                    id TEXT PRIMARY KEY,
                    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                    collection_id TEXT REFERENCES collections(id),
                    name TEXT NOT NULL CHECK (trim(name) <> ''),
                    color TEXT, position REAL NOT NULL DEFAULT 0,
                    UNIQUE(collection_id,name COLLATE NOCASE), UNIQUE(id,workspace_id)
                ) STRICT;
                INSERT INTO stages_new SELECT id,workspace_id,workspace_id || '-general',name,color,position FROM stages;
                DROP TABLE stages;
                ALTER TABLE stages_new RENAME TO stages;
                ").execute(&mut *tx).await?;
            } else {
                anyhow::ensure!(
                    !table_has_column(&mut tx, "collections", "deleted").await?,
                    "collections migration marker is missing"
                );
                anyhow::ensure!(
                    notes_have_collection == stages_have_collection,
                    "cancelled collections migration has inconsistent note and stage tables"
                );

                sqlx::raw_sql(
                    "DROP TRIGGER IF EXISTS workspace_inbox;
                     ALTER TABLE collections RENAME TO collections_legacy;",
                )
                .execute(&mut *tx)
                .await?;
                sqlx::raw_sql(CREATE_COLLECTIONS).execute(&mut *tx).await?;
                sqlx::raw_sql(r"
                    INSERT INTO collections(id,workspace_id,name,layout,position)
                        SELECT workspace_id || '-' || id,workspace_id,
                            CASE WHEN id='inbox' AND name='Inbox' THEN 'General' ELSE name END,
                            layout,position FROM collections_legacy;
                    INSERT INTO collections(id,workspace_id,name,layout)
                        SELECT w.id || '-general',w.id,'General',
                            CASE WHEN w.notes_enabled=0 THEN 'board' ELSE 'masonry' END
                        FROM workspaces w WHERE NOT EXISTS (
                            SELECT 1 FROM collections c WHERE c.workspace_id=w.id);
                ").execute(&mut *tx).await?;

                if !notes_have_collection {
                    sqlx::raw_sql(r"
                        ALTER TABLE notes ADD COLUMN collection_id TEXT REFERENCES collections(id);
                        UPDATE notes SET collection_id=(SELECT id FROM collections
                            WHERE workspace_id=notes.workspace_id ORDER BY position,id LIMIT 1);
                        CREATE TABLE stages_new (
                            id TEXT PRIMARY KEY,
                            workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                            collection_id TEXT REFERENCES collections(id),
                            name TEXT NOT NULL CHECK (trim(name) <> ''),
                            color TEXT, position REAL NOT NULL DEFAULT 0,
                            UNIQUE(collection_id,name COLLATE NOCASE), UNIQUE(id,workspace_id)
                        ) STRICT;
                        INSERT INTO stages_new SELECT id,workspace_id,
                            (SELECT id FROM collections WHERE workspace_id=stages.workspace_id ORDER BY position,id LIMIT 1),
                            name,color,position FROM stages;
                        DROP TABLE stages;
                        ALTER TABLE stages_new RENAME TO stages;
                    ").execute(&mut *tx).await?;
                } else {
                    sqlx::raw_sql(r"
                        CREATE TABLE stages_new (
                            id TEXT PRIMARY KEY,
                            workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                            collection_id TEXT REFERENCES collections(id),
                            name TEXT NOT NULL CHECK (trim(name) <> ''),
                            color TEXT, position REAL NOT NULL DEFAULT 0,
                            UNIQUE(collection_id,name COLLATE NOCASE), UNIQUE(id,workspace_id)
                        ) STRICT;
                        INSERT INTO stages_new SELECT id,workspace_id,
                            CASE WHEN EXISTS(SELECT 1 FROM collections WHERE id=stages.workspace_id || '-' || stages.collection_id)
                                THEN stages.workspace_id || '-' || stages.collection_id
                                ELSE (SELECT id FROM collections WHERE workspace_id=stages.workspace_id ORDER BY position,id LIMIT 1) END,
                            name,color,position FROM stages;
                        DROP TABLE stages;
                        ALTER TABLE stages_new RENAME TO stages;

                        CREATE TABLE notes_new (
                            id TEXT PRIMARY KEY,
                            workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
                            collection_id TEXT REFERENCES collections(id),
                            created_by TEXT REFERENCES users(id) ON DELETE SET NULL,
                            kind TEXT NOT NULL DEFAULT 'text' CHECK (kind IN ('text','markdown','checklist','audio')),
                            title TEXT NOT NULL DEFAULT '', content TEXT NOT NULL DEFAULT '',
                            items TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(items)),
                            color TEXT NOT NULL DEFAULT 'default',
                            pinned INTEGER NOT NULL DEFAULT 0 CHECK (pinned IN (0,1)),
                            archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0,1)),
                            trashed INTEGER NOT NULL DEFAULT 0 CHECK (trashed IN (0,1)),
                            position REAL NOT NULL DEFAULT 0,
                            reminder_at TEXT,
                            reminder_repeat TEXT CHECK (reminder_repeat IS NULL OR reminder_repeat IN ('daily','weekly','monthly','yearly')),
                            reminder_fired_at TEXT,
                            transcript_status TEXT NOT NULL DEFAULT 'none' CHECK (transcript_status IN ('none','pending','done','failed')),
                            created_at TEXT NOT NULL, updated_at TEXT NOT NULL, trashed_at TEXT,
                            last_editor_id TEXT REFERENCES users(id) ON DELETE SET NULL,
                            stage_id TEXT, stage_position REAL NOT NULL DEFAULT 0,
                            UNIQUE(id,workspace_id),
                            FOREIGN KEY(stage_id,workspace_id) REFERENCES stages(id,workspace_id),
                            CHECK(reminder_repeat IS NULL OR reminder_at IS NOT NULL),
                            CHECK((trashed=0 AND trashed_at IS NULL) OR (trashed=1 AND trashed_at IS NOT NULL))
                        ) STRICT;
                        INSERT INTO notes_new(id,workspace_id,collection_id,created_by,kind,title,content,items,color,
                            pinned,archived,trashed,position,reminder_at,reminder_repeat,reminder_fired_at,
                            transcript_status,created_at,updated_at,trashed_at,last_editor_id,stage_id,stage_position)
                        SELECT id,workspace_id,
                            CASE WHEN EXISTS(SELECT 1 FROM collections WHERE id=notes.workspace_id || '-' || notes.collection_id)
                                THEN notes.workspace_id || '-' || notes.collection_id
                                ELSE (SELECT id FROM collections WHERE workspace_id=notes.workspace_id ORDER BY position,id LIMIT 1) END,
                            created_by,kind,title,content,items,color,pinned,archived,trashed,position,reminder_at,
                            reminder_repeat,reminder_fired_at,transcript_status,created_at,updated_at,trashed_at,
                            last_editor_id,stage_id,stage_position FROM notes;
                        DROP TABLE notes;
                        ALTER TABLE notes_new RENAME TO notes;
                    ").execute(&mut *tx).await?;
                }
                sqlx::query("DROP TABLE collections_legacy")
                    .execute(&mut *tx)
                    .await?;
            }
            sqlx::raw_sql(FINISH_COLLECTIONS).execute(&mut *tx).await?;
        }
        tx.commit().await?;
        Ok::<_, anyhow::Error>(())
    }.await;
    sqlx::query("PRAGMA foreign_keys = ON")
        .execute(&mut *conn)
        .await?;
    result
}

/// Claim old personal definitions only once, in their owner's default
/// workspace. Clearing the old key atomically prevents deleted views from
/// reappearing after a restart; unrelated preferences stay intact.
pub(super) async fn import_personal_views(pool: &SqlitePool) -> anyhow::Result<()> {
    let mut tx = pool.begin().await?;
    let rows = sqlx::query(
        "SELECT s.user_id, s.data, w.id AS workspace_id FROM user_settings s
         JOIN workspaces w ON w.owner_id = s.user_id AND w.is_default = 1
         WHERE json_type(s.data, '$.saved_views') IS NOT NULL",
    )
    .fetch_all(&mut *tx)
    .await?;
    for row in rows {
        let mut settings: serde_json::Value = serde_json::from_str(row.get("data"))?;
        if let Some(entries) = settings["saved_views"].as_array() {
            for (index, entry) in entries.iter().enumerate() {
                let Ok(mut view) =
                    serde_json::from_value::<crate::models::SavedView>(entry.clone())
                else {
                    continue;
                };
                if view.id.trim().is_empty()
                    || view.name.trim().is_empty()
                    || view.query.trim().is_empty()
                {
                    continue;
                }
                view.position = (index + 1) as f64 * 1024.0;
                sqlx::query(
                    "INSERT OR IGNORE INTO smart_views (workspace_id, id, data) VALUES (?, ?, ?)",
                )
                .bind(row.get::<&str, _>("workspace_id"))
                .bind(&view.id)
                .bind(serde_json::to_string(&view)?)
                .execute(&mut *tx)
                .await?;
            }
        }
        if let Some(object) = settings.as_object_mut() {
            object.remove("saved_views");
        }
        sqlx::query("UPDATE user_settings SET data = ? WHERE user_id = ?")
            .bind(serde_json::to_string(&settings)?)
            .bind(row.get::<&str, _>("user_id"))
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    Ok(())
}
