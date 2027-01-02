//! HTTP and WebSocket handlers, grouped by API area. Route wiring lives in
//! [`crate::build_app`]; every handler is re-exported here so routes and tests
//! keep addressing them as `handlers::name` regardless of submodule.

mod workspace_copy;
pub use workspace_copy::duplicate_workspace;
mod collections;
pub use collections::{delete_collection, put_collection};
mod attachments;
mod auth;
mod avatars;
mod background;
mod chat;
mod events;
mod labels;
mod mail_recipients;
mod mcp;
mod mcp_tools;
mod notes;
mod probes;
mod search;
mod settings;
mod share_links;
mod sharing;
mod stages;
mod tokens;
mod unfurl;
mod versions;
mod workspace_ai;
mod workspace_services;
mod workspaces;
pub use workspaces::{delete_smart_view, put_smart_view};
mod writing;

pub use attachments::{delete_attachment, serve_file, transcribe_note, upload_attachment};
pub use auth::{
    delete_account, forgot_password, login, logout, me, password_reset_available, register,
    reset_password, sso_callback, sso_exchange, sso_start, update_account,
};
pub use avatars::{delete_avatar, get_avatar, put_avatar};
pub use chat::chat_ws;
pub use events::ws_handler;
pub use labels::{create_label, delete_label, list_labels, update_label};
pub use mail_recipients::{confirm_email, confirmed_emails, send_email_code};
pub use mcp::{mcp_get, mcp_post};
pub use notes::{
    apply_note_update, create_note, create_note_for_user, delete_note, get_note, list_notes,
    purge_old_trash, purge_trash, reorder_notes, set_item_reminder, update_note,
};
pub use probes::{llm_test, notify_test, service_test};
pub use search::{reindex_search, reindex_status, search_stats, semantic_search};
pub use settings::{get_settings, put_settings};
pub use share_links::{create_share_link, delete_share_link, list_share_links, public_share};
pub use sharing::{add_collaborator, checklist_history, remove_collaborator};
pub use stages::{create_stage, delete_stage, list_stages, update_stage};
pub use tokens::{create_api_token, delete_api_token, list_api_tokens, update_api_token};
pub use unfurl::{cancel_link_summaries, summarize_url, unfurl};
pub use versions::{list_note_versions, restore_note_version};
pub use workspaces::{
    add_workspace_member, create_default_workspace, create_workspace, delete_workspace,
    list_workspaces, remove_workspace_member, update_workspace,
};
pub use writing::rewrite_note;

use axum::Json;
use axum::extract::State;
use chrono::Utc;
use std::sync::atomic::Ordering;
use uuid::Uuid;

use crate::AppState;
use crate::auth::AuthUser;
use crate::error::{ApiError, ApiResult};
use crate::models::NoteRecord;

/// The change-event frame pushed to clients; they respond with a refetch.
const CHANGED_MSG: &str = r#"{"type":"notes_changed"}"#;

fn now() -> String {
    Utc::now().to_rfc3339()
}

fn new_id() -> String {
    Uuid::new_v4().to_string()
}

/// Bytes of randomness in a bearer token that travels in a URL (a share link,
/// a password reset link). The token carries the whole security of the page,
/// so 192 bits is far past guessing and still something people can paste.
const TOKEN_BYTES: usize = 24;

fn new_token() -> String {
    let mut bytes = [0u8; TOKEN_BYTES];
    getrandom::fill(&mut bytes).expect("the OS random source is available");
    hex::encode(bytes)
}

/// The account behind an address the owner is inviting, refusing their own.
async fn invited_user(
    state: &AppState,
    email: &str,
    owner_id: &str,
) -> ApiResult<crate::models::User> {
    let email = email.trim();
    let target = state
        .repo
        .user_by_email(email)
        .await?
        .ok_or_else(|| ApiError::BadRequest(format!("no account for '{email}'")))?;
    if target.id == owner_id {
        return Err(ApiError::Conflict(
            "that's you, the owner already has access".to_string(),
        ));
    }
    Ok(target)
}

/// Load a note, requiring workspace membership or a direct share. Strangers
/// get 404 rather than 403 so note ids leak nothing.
async fn require_participant(
    state: &AppState,
    note_id: &str,
    user_id: &str,
) -> ApiResult<NoteRecord> {
    let record = state
        .repo
        .note_record(note_id)
        .await?
        .ok_or(ApiError::NotFound)?;
    if !state.repo.is_participant(note_id, user_id).await? {
        return Err(ApiError::NotFound);
    }
    Ok(record)
}

/// Check the authority that follows note ownership: the owner of the
/// workspace that owns the note controls its lifecycle and sharing.
async fn is_note_workspace_owner(
    state: &AppState,
    record: &NoteRecord,
    user_id: &str,
) -> ApiResult<bool> {
    Ok(state
        .repo
        .workspace(&record.workspace_id)
        .await?
        .is_some_and(|workspace| workspace.owner_id == user_id))
}

/// Ids of the notes a user can see in one workspace. Used to narrow retrieval
/// (search, chat) to the workspace the client has open.
pub(super) async fn workspace_note_ids(
    state: &AppState,
    user_id: &str,
    workspace_id: &str,
) -> ApiResult<std::collections::HashSet<String>> {
    Ok(state.repo.visible_note_ids_in(user_id, workspace_id).await?)
}

/// Resolve the workspace a request targets: the one it names, which the
/// caller must belong to, or, when it names none, their default workspace.
/// Absent is a deliberate default rather than an error, so callers with no
/// workspace in hand (the chat write path, scripted creates) still work.
async fn resolve_workspace(
    state: &AppState,
    user_id: &str,
    requested: Option<&str>,
) -> ApiResult<String> {
    match requested.map(str::trim).filter(|id| !id.is_empty()) {
        Some(id) => {
            if !state.repo.is_workspace_member(id, user_id).await? {
                return Err(ApiError::NotFound);
            }
            Ok(id.to_string())
        }
        // `ensure_workspaces` repairs an account that somehow has none, so a
        // note always has somewhere to live.
        None => Ok(workspaces::ensure_workspaces(state, user_id)
            .await?
            .into_iter()
            .find(|w| w.is_default)
            .ok_or(ApiError::NotFound)?
            .id),
    }
}

pub async fn health(State(state): State<AppState>) -> Json<serde_json::Value> {
    match state.repo.cleanup_stats().await {
        Ok(stats) => Json(serde_json::json!({
            "ok": true,
            "cleanup": {
                "pending": stats.pending,
                "failed": stats.failed,
            },
            "background": {
                "failed_total": state.background_failures.load(Ordering::Relaxed),
            },
        })),
        Err(_) => Json(serde_json::json!({
            "ok": false,
            "cleanup": { "error": "queue unavailable" },
            "background": {
                "failed_total": state.background_failures.load(Ordering::Relaxed),
            },
        })),
    }
}

/// Which optional services this server provides to accounts that set up none
/// of their own. What a workspace really has is on its `WorkspaceView.ai`.
/// Recording and playing audio notes does not require an optional service.
/// Unauthenticated, like [`health`]: it leaks nothing user-specific.
pub async fn capabilities(State(state): State<AppState>) -> Json<serde_json::Value> {
    Json(serde_json::json!({
        "semantic_search": state.search.as_ref().is_some_and(|s| s.has_server_model()),
        "audio_transcription": state.transcribe.is_some(),
        "image_ocr": state.ocr.is_some(),
        // Whether the login screen should offer "Forgot password?": the server
        // needs both its own mail server and a public address to send a
        // working link. See [`password_reset_available`].
        "password_reset": password_reset_available(&state),
        // What the login screen offers: a "Continue with {name}" button when
        // single sign-on is configured, and the password form unless the
        // deployment turned it off.
        "sso": state.oidc.as_ref().map(|oidc| serde_json::json!({ "name": oidc.display_name() })),
        "password_login": state.password_login,
        // Whether the login screen should offer to create an account.
        "registration": state.password_login && state.registration,
        "server_version": crate::SERVER_VERSION,
    }))
}

/// Which settings keys the self-hoster has pinned via env vars. The client
/// locks these fields and reflects their values, except secrets, whose values
/// are redacted (`{"secret": true, "value": null}`) so an env-set API key never
/// reaches the frontend. Auth-gated: base URLs are server infrastructure, not
/// for anonymous callers.
pub async fn managed_settings(
    State(state): State<AppState>,
    AuthUser(_user_id): AuthUser,
) -> Json<serde_json::Value> {
    Json(state.managed.public_view())
}
