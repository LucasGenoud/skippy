use sqlx::SqlitePool;

mod migrations;
#[cfg(test)]
mod tests;

const SCHEMA: &str = r"
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL CHECK (trim(name) <> ''),
    email TEXT NOT NULL UNIQUE COLLATE NOCASE,
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL
) STRICT;

-- A profile picture, small enough to keep inline. `updated_at` (unix
-- milliseconds) is the version clients key their copy by.
CREATE TABLE IF NOT EXISTS user_avatars (
    user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    mime TEXT NOT NULL,
    bytes BLOB NOT NULL,
    updated_at INTEGER NOT NULL
) STRICT;

-- Single sign-on identities. `(issuer, subject)` is what the provider
-- promises stays the same for one person, unlike their email.
CREATE TABLE IF NOT EXISTS user_identities (
    issuer TEXT NOT NULL,
    subject TEXT NOT NULL,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TEXT NOT NULL,
    PRIMARY KEY (issuer, subject)
) STRICT;
CREATE INDEX IF NOT EXISTS user_identities_user ON user_identities(user_id);

CREATE TABLE IF NOT EXISTS sessions (
    token TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TEXT NOT NULL,
    last_used_at TEXT NOT NULL DEFAULT ''
) STRICT;

-- Addresses whose reader agreed to get reminders through the operator's mail
-- server, per account that asked.
CREATE TABLE IF NOT EXISTS mail_recipients (
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    address TEXT NOT NULL COLLATE NOCASE,
    confirmed_at TEXT NOT NULL,
    PRIMARY KEY (user_id, address)
) STRICT;

-- Personal access tokens for the MCP endpoint. Like a session, a row holds a
-- SHA-256 digest of the token, never the token itself; its owner sees the
-- secret once, when it is created.
CREATE TABLE IF NOT EXISTS api_tokens (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (trim(name) <> ''),
    digest TEXT NOT NULL UNIQUE,
    scope TEXT NOT NULL CHECK (scope IN ('read', 'write', 'manage')),
    created_at TEXT NOT NULL,
    last_used_at TEXT,
    -- 1 limits the token to its rows in api_token_workspaces. A flag rather
    -- than the absence of rows, so losing the last row can never widen it.
    limited INTEGER NOT NULL DEFAULT 0 CHECK (limited IN (0, 1))
) STRICT;
CREATE INDEX IF NOT EXISTS api_tokens_user ON api_tokens(user_id);

-- The workspaces a limited token reaches. Deleting one takes it out of the
-- token's reach; a token left with none is revoked by the trigger
-- `migrate_token_workspaces` creates.
CREATE TABLE IF NOT EXISTS api_token_workspaces (
    token_id TEXT NOT NULL REFERENCES api_tokens(id) ON DELETE CASCADE,
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    PRIMARY KEY (token_id, workspace_id)
) WITHOUT ROWID, STRICT;
CREATE INDEX IF NOT EXISTS api_token_workspaces_workspace
    ON api_token_workspaces(workspace_id);

-- One-shot password reset grants. The row holds a SHA-256 digest of the
-- token, never the token itself, so a database copy cannot be used to reset
-- anyone's password. A row is deleted the moment it is redeemed, and a new
-- request for the same account replaces any outstanding one.
CREATE TABLE IF NOT EXISTS password_resets (
    token TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expires_at TEXT NOT NULL,
    created_at TEXT NOT NULL
) STRICT;

CREATE TABLE IF NOT EXISTS workspaces (
    id TEXT PRIMARY KEY,
    owner_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (trim(name) <> ''),
    notes_enabled INTEGER NOT NULL DEFAULT 1 CHECK (notes_enabled IN (0, 1)),
    board_enabled INTEGER NOT NULL DEFAULT 1 CHECK (board_enabled IN (0, 1)),
    is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    created_at TEXT NOT NULL,
    ai_enabled INTEGER NOT NULL DEFAULT 1 CHECK (ai_enabled IN (0, 1)),
    ai_labeling INTEGER NOT NULL DEFAULT 1 CHECK (ai_labeling IN (0, 1)),
    ai_chat INTEGER NOT NULL DEFAULT 1 CHECK (ai_chat IN (0, 1)),
    ai_writing INTEGER NOT NULL DEFAULT 1 CHECK (ai_writing IN (0, 1)),
    assistant_access INTEGER NOT NULL DEFAULT 1 CHECK (assistant_access IN (0, 1)),
    ai_search INTEGER NOT NULL DEFAULT 1 CHECK (ai_search IN (0, 1)),
    ai_transcription INTEGER NOT NULL DEFAULT 1 CHECK (ai_transcription IN (0, 1)),
    ai_image_text INTEGER NOT NULL DEFAULT 1 CHECK (ai_image_text IN (0, 1)),
    CHECK (notes_enabled = 1 OR board_enabled = 1)
) STRICT;

CREATE TABLE IF NOT EXISTS workspace_members (
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    PRIMARY KEY (workspace_id, user_id)
) WITHOUT ROWID, STRICT;

CREATE TABLE IF NOT EXISTS smart_views (
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    id TEXT NOT NULL,
    data TEXT NOT NULL CHECK (json_valid(data)),
    PRIMARY KEY (workspace_id, id)
) STRICT;

CREATE TABLE IF NOT EXISTS stages (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (trim(name) <> ''),
    color TEXT,
    position REAL NOT NULL DEFAULT 0,
    UNIQUE (workspace_id, name COLLATE NOCASE),
    UNIQUE (id, workspace_id)
) STRICT;

CREATE TABLE IF NOT EXISTS labels (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (trim(name) <> ''),
    color TEXT,
    icon TEXT,
    position REAL NOT NULL DEFAULT 0,
    UNIQUE (workspace_id, name COLLATE NOCASE),
    UNIQUE (id, workspace_id)
) STRICT;

CREATE TABLE IF NOT EXISTS notes (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
    created_by TEXT REFERENCES users(id) ON DELETE SET NULL,
    kind TEXT NOT NULL DEFAULT 'text'
        CHECK (kind IN ('text', 'markdown', 'checklist', 'audio', 'drawing', 'tracker')),
    title TEXT NOT NULL DEFAULT '',
    content TEXT NOT NULL DEFAULT '',
    items TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(items)),
    color TEXT NOT NULL DEFAULT 'default',
    pattern TEXT NOT NULL DEFAULT 'none',
    pinned INTEGER NOT NULL DEFAULT 0 CHECK (pinned IN (0, 1)),
    archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
    trashed INTEGER NOT NULL DEFAULT 0 CHECK (trashed IN (0, 1)),
    position REAL NOT NULL DEFAULT 0,
    grid_span INTEGER NOT NULL DEFAULT 1 CHECK (grid_span BETWEEN 1 AND 3),
    reminder_at TEXT,
    -- The syntax is checked by `crate::repeat`.
    reminder_repeat TEXT CHECK (
        reminder_repeat IS NULL OR
        reminder_repeat <> ''
    ),
    reminder_fired_at TEXT,
    transcript_status TEXT NOT NULL DEFAULT 'none'
        CHECK (transcript_status IN ('none', 'pending', 'done', 'failed')),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    trashed_at TEXT,
    last_editor_id TEXT REFERENCES users(id) ON DELETE SET NULL,
    stage_id TEXT,
    stage_position REAL NOT NULL DEFAULT 0,
    UNIQUE (id, workspace_id),
    FOREIGN KEY (stage_id, workspace_id)
        REFERENCES stages(id, workspace_id),
    CHECK (reminder_repeat IS NULL OR reminder_at IS NOT NULL),
    CHECK (
        (trashed = 0 AND trashed_at IS NULL) OR
        (trashed = 1 AND trashed_at IS NOT NULL)
    )
) STRICT;

-- A reminder on one checklist item, kept out of the note's `items` blob on
-- purpose. `items` is opaque, client-written content: a reminder living in it
-- would count as a content edit, would put the server-owned `fired_at` within
-- reach of any client, would be wiped wholesale by an offline client patching
-- a stale items array, and could not be swept by an indexed query. The row
-- exists only while its item exists and is unchecked; `update_note` prunes it
-- in the same transaction that writes the items.
CREATE TABLE IF NOT EXISTS note_item_reminders (
    note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    item_id TEXT NOT NULL CHECK (trim(item_id) <> ''),
    reminder_at TEXT NOT NULL,
    -- The syntax is checked by `crate::repeat`.
    reminder_repeat TEXT CHECK (
        reminder_repeat IS NULL OR
        reminder_repeat <> ''
    ),
    fired_at TEXT,
    PRIMARY KEY (note_id, item_id)
) WITHOUT ROWID, STRICT;

CREATE TABLE IF NOT EXISTS note_versions (
    id TEXT PRIMARY KEY,
    note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    kind TEXT NOT NULL CHECK (kind IN ('text', 'markdown', 'checklist', 'audio', 'drawing', 'tracker')),
    title TEXT NOT NULL DEFAULT '',
    content TEXT NOT NULL DEFAULT '',
    items TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(items)),
    edited_by TEXT REFERENCES users(id) ON DELETE SET NULL,
    created_at TEXT NOT NULL
) STRICT;

CREATE TABLE IF NOT EXISTS note_shares (
    note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    PRIMARY KEY (note_id, user_id)
) WITHOUT ROWID, STRICT;

-- workspace_id is repeated deliberately: the composite foreign keys make it
-- impossible for a note to carry a label from another workspace.
CREATE TABLE IF NOT EXISTS note_labels (
    workspace_id TEXT NOT NULL,
    note_id TEXT NOT NULL,
    label_id TEXT NOT NULL,
    PRIMARY KEY (note_id, label_id),
    FOREIGN KEY (note_id, workspace_id)
        REFERENCES notes(id, workspace_id) ON DELETE CASCADE,
    FOREIGN KEY (label_id, workspace_id)
        REFERENCES labels(id, workspace_id) ON DELETE CASCADE
) WITHOUT ROWID, STRICT;

CREATE TABLE IF NOT EXISTS checklist_history (
    note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    text TEXT NOT NULL COLLATE NOCASE CHECK (trim(text) <> ''),
    uses INTEGER NOT NULL DEFAULT 1 CHECK (uses > 0),
    last_used_at TEXT NOT NULL,
    PRIMARY KEY (note_id, text)
) WITHOUT ROWID, STRICT;

CREATE TABLE IF NOT EXISTS attachments (
    id TEXT PRIMARY KEY,
    note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    mime TEXT NOT NULL,
    filename TEXT NOT NULL DEFAULT '',
    size INTEGER NOT NULL DEFAULT 0 CHECK (size >= 0),
    created_at TEXT NOT NULL
) STRICT;

-- Text an OCR service read out of an image attachment. Derived, regenerable
-- data, so it is cached beside the attachment rather than stored on it: a row
-- exists only once recognition has succeeded (an empty `text` records a
-- picture with no words in it), and its absence is exactly the backlog the
-- startup pass works through. Keeping it out of `attachments` also means an
-- existing database picks the feature up on the next start, since a new table
-- is created where a new column would not be.
CREATE TABLE IF NOT EXISTS attachment_ocr (
    attachment_id TEXT PRIMARY KEY REFERENCES attachments(id) ON DELETE CASCADE,
    text TEXT NOT NULL,
    created_at TEXT NOT NULL
) WITHOUT ROWID, STRICT;

-- Link previews the server fetched, so a restart does not send every card
-- back to the site. `preview` is the endpoint's JSON reply and `fetched_at`
-- unix seconds. Derived data: any row can be dropped and refetched.
CREATE TABLE IF NOT EXISTS link_previews (
    url TEXT PRIMARY KEY,
    preview TEXT NOT NULL,
    fetched_at INTEGER NOT NULL
) WITHOUT ROWID, STRICT;

CREATE TABLE IF NOT EXISTS share_links (
    token TEXT PRIMARY KEY,
    created_by TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    target TEXT NOT NULL CHECK (target IN ('note', 'notes', 'board', 'label')),
    note_id TEXT REFERENCES notes(id) ON DELETE CASCADE,
    workspace_id TEXT REFERENCES workspaces(id) ON DELETE CASCADE,
    label_id TEXT REFERENCES labels(id) ON DELETE CASCADE,
    created_at TEXT NOT NULL,
    expires_at TEXT,
    CHECK (
        (target = 'note' AND note_id IS NOT NULL AND workspace_id IS NULL AND label_id IS NULL) OR
        (target IN ('notes', 'board') AND note_id IS NULL AND workspace_id IS NOT NULL AND label_id IS NULL) OR
        (target = 'label' AND note_id IS NULL AND workspace_id IS NULL AND label_id IS NOT NULL)
    )
) STRICT;

CREATE TABLE IF NOT EXISTS user_settings (
    user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    data TEXT NOT NULL CHECK (json_valid(data))
) STRICT;

-- Relational deletes enqueue their external side effects here in the same
-- transaction. A worker retries object-store and vector-index cleanup until
-- it succeeds, making process crashes and transient provider failures safe.
CREATE TABLE IF NOT EXISTS cleanup_jobs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    kind TEXT NOT NULL CHECK (
        kind IN ('attachment_blob', 'note_vector', 'workspace_vectors')
    ),
    target_id TEXT NOT NULL CHECK (trim(target_id) <> ''),
    attempts INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    next_attempt_at INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TEXT NOT NULL,
    UNIQUE (kind, target_id)
) STRICT;

CREATE TABLE IF NOT EXISTS app_meta (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
) WITHOUT ROWID, STRICT;

CREATE INDEX IF NOT EXISTS idx_notes_workspace_position
    ON notes(workspace_id, position);
CREATE INDEX IF NOT EXISTS idx_notes_trash_purge
    ON notes(trashed_at) WHERE trashed = 1;
CREATE INDEX IF NOT EXISTS idx_notes_reminders
    ON notes(reminder_at) WHERE trashed = 0 AND reminder_fired_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_item_reminders_due
    ON note_item_reminders(reminder_at) WHERE fired_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_notes_stage
    ON notes(stage_id) WHERE stage_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_shares_user ON note_shares(user_id);
CREATE INDEX IF NOT EXISTS idx_note_labels_label ON note_labels(label_id);
CREATE INDEX IF NOT EXISTS idx_attachments_note ON attachments(note_id);
CREATE INDEX IF NOT EXISTS idx_share_links_creator ON share_links(created_by);
CREATE INDEX IF NOT EXISTS idx_share_links_note
    ON share_links(note_id) WHERE note_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_share_links_workspace
    ON share_links(workspace_id) WHERE workspace_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_share_links_label
    ON share_links(label_id) WHERE label_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_share_links_note_target
    ON share_links(created_by, note_id) WHERE target = 'note';
CREATE UNIQUE INDEX IF NOT EXISTS uq_share_links_workspace_target
    ON share_links(created_by, target, workspace_id)
    WHERE target IN ('notes', 'board');
CREATE UNIQUE INDEX IF NOT EXISTS uq_share_links_label_target
    ON share_links(created_by, label_id) WHERE target = 'label';
CREATE INDEX IF NOT EXISTS idx_versions_note ON note_versions(note_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_workspace_members_user ON workspace_members(user_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_workspaces_default
    ON workspaces(owner_id) WHERE is_default = 1;
CREATE INDEX IF NOT EXISTS idx_cleanup_jobs_due
    ON cleanup_jobs(next_attempt_at, id);
CREATE INDEX IF NOT EXISTS idx_password_resets_user ON password_resets(user_id);
";

pub(super) async fn initialize(pool: &SqlitePool) -> anyhow::Result<()> {
    sqlx::raw_sql(SCHEMA).execute(pool).await?;
    migrations::migrate_collections(pool).await?;
    migrations::migrate_grid_span(pool).await?;
    migrations::migrate_note_pattern(pool).await?;
    migrations::migrate_workspace_ai(pool).await?;
    migrations::migrate_workspace_services(pool).await?;
    migrations::migrate_token_workspaces(pool).await?;
    migrations::migrate_token_scopes(pool).await?;
    migrations::migrate_note_kinds(pool).await?;
    migrations::migrate_collection_layouts(pool).await?;
    migrations::migrate_collection_sorts(pool).await?;
    migrations::migrate_reminder_repeats(pool).await?;
    migrations::migrate_label_collections(pool).await?;
    migrations::migrate_note_assignee(pool).await?;
    migrations::migrate_note_templates(pool).await?;
    migrations::migrate_session_use(pool).await?;
    migrations::keep_mail_recipients(pool).await?;
    sqlx::query("CREATE TABLE IF NOT EXISTS workspace_copies (workspace_id TEXT PRIMARY KEY REFERENCES workspaces(id) ON DELETE CASCADE) STRICT").execute(pool).await?;
    migrations::import_personal_views(pool).await?;
    Ok(())
}
