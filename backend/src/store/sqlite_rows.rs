use sqlx::{Row, sqlite::SqliteRow};

use crate::models::{
    AiSwitches, ItemReminder, NoteRecord, NoteVersion, ShareLink, User, Workspace,
};

pub(super) fn note_from_row(row: &SqliteRow) -> NoteRecord {
    let items_json: String = row.get("items");
    let position: f64 = row.get("position");
    NoteRecord {
        id: row.get("id"),
        workspace_id: row.get("workspace_id"),
        collection_id: row.get("collection_id"),
        created_by: row.get("created_by"),
        kind: row.get("kind"),
        title: row.get("title"),
        content: row.get("content"),
        items: serde_json::from_str(&items_json).unwrap_or_default(),
        color: row.get("color"),
        pattern: row.get("pattern"),
        pinned: row.get::<i64, _>("pinned") != 0,
        archived: row.get::<i64, _>("archived") != 0,
        trashed: row.get::<i64, _>("trashed") != 0,
        position,
        grid_span: row.get("grid_span"),
        reminder_at: row.get("reminder_at"),
        reminder_repeat: row.get("reminder_repeat"),
        reminder_fired_at: row.get("reminder_fired_at"),
        transcript_status: row.get("transcript_status"),
        created_at: row.get("created_at"),
        updated_at: row.get("updated_at"),
        last_editor_id: row.get("last_editor_id"),
        stage_id: row.get("stage_id"),
        // The startup backfill fills this in for rows written before boards
        // existed; falling back to the grid position keeps the model non-null
        // for anything that slips past it (a row inserted by an older build
        // still running against the same file).
        stage_position: row
            .get::<Option<f64>, _>("stage_position")
            .unwrap_or(position),
        assignee_id: row.get("assignee_id"),
        is_template: row.get::<i64, _>("is_template") != 0,
    }
}

pub(super) fn version_from_row(row: &SqliteRow) -> NoteVersion {
    let items_json: String = row.get("items");
    NoteVersion {
        id: row.get("id"),
        note_id: row.get("note_id"),
        kind: row.get("kind"),
        title: row.get("title"),
        content: row.get("content"),
        items: serde_json::from_str(&items_json).unwrap_or_default(),
        edited_by: row.get("edited_by"),
        created_at: row.get("created_at"),
    }
}

pub(super) fn workspace_from_row(row: &SqliteRow) -> Workspace {
    Workspace {
        id: row.get("id"),
        owner_id: row.get("owner_id"),
        name: row.get("name"),
        notes_enabled: row.get::<i64, _>("notes_enabled") != 0,
        board_enabled: row.get::<i64, _>("board_enabled") != 0,
        is_default: row.get::<i64, _>("is_default") != 0,
        created_at: row.get("created_at"),
        ai: AiSwitches {
            enabled: row.get::<i64, _>("ai_enabled") != 0,
            labeling: row.get::<i64, _>("ai_labeling") != 0,
            chat: row.get::<i64, _>("ai_chat") != 0,
            writing: row.get::<i64, _>("ai_writing") != 0,
            assistant_access: row.get::<i64, _>("assistant_access") != 0,
            search: row.get::<i64, _>("ai_search") != 0,
            transcription: row.get::<i64, _>("ai_transcription") != 0,
            image_text: row.get::<i64, _>("ai_image_text") != 0,
        },
    }
}

/// Decodes an item-reminder row. Callers that join it onto `notes` alias the
/// columns, since `notes` carries `reminder_at`/`reminder_repeat` of its own.
pub(super) fn item_reminder_from_row(row: &SqliteRow) -> ItemReminder {
    ItemReminder {
        item_id: row.get("item_id"),
        reminder_at: row.get("reminder_at"),
        reminder_repeat: row.get("reminder_repeat"),
    }
}

pub(super) fn user_from_row(row: &SqliteRow) -> User {
    User {
        id: row.get("id"),
        name: row.get("name"),
        email: row.get("email"),
        password_hash: row.get("password_hash"),
        avatar: row.get("avatar"),
    }
}

pub(super) fn now() -> String {
    chrono::Utc::now().to_rfc3339()
}

pub(super) fn share_link_from_row(row: &SqliteRow) -> ShareLink {
    ShareLink {
        token: row.get("token"),
        created_by: row.get("created_by"),
        target: row.get("target"),
        note_id: row.get("note_id"),
        workspace_id: row.get("workspace_id"),
        collection_id: row.get("collection_id"),
        label_id: row.get("label_id"),
        created_at: row.get("created_at"),
        expires_at: row.get("expires_at"),
    }
}
