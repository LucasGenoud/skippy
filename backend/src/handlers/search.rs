//! Semantic (meaning-based) note search.

use std::collections::HashSet;

use axum::Json;
use axum::extract::{Query, State};
use serde::Deserialize;

use crate::AppState;
use crate::auth::AuthUser;
use crate::error::{ApiError, ApiResult};
use crate::models::{NoteView, prose};

const EMBED_UNREACHABLE: &str = "the embedding service did not answer";
const NOT_SET_UP: &str = "semantic search is not set up for these notes";

/// Whether a note has any text the embedder would index: its title, content, a
/// checklist item, or words an OCR service read out of one of its pictures.
/// Mirrors the emptiness check in
/// [`crate::search::SearchService::note_text_with_ocr`]: a note with only
/// whitespace (or only wordless attachments) is never embedded.
fn has_embeddable_text(view: &NoteView) -> bool {
    let note = &view.note;
    if note.is_template {
        return false;
    }
    !note.title.trim().is_empty()
        || !prose(&note.kind, &note.content).trim().is_empty()
        || note.items.iter().any(|i| !i.text.trim().is_empty())
        || view
            .attachments
            .iter()
            .any(|a| a.ocr_text.as_deref().is_some_and(|t| !t.trim().is_empty()))
}

#[derive(Deserialize)]
pub struct SearchParams {
    q: String,
    #[serde(default)]
    limit: Option<usize>,
    /// Restrict results to one workspace, so search matches what the open
    /// workspace shows. Absent searches everything the caller can see.
    #[serde(default)]
    workspace_id: Option<String>,
}

/// Meaning-based note search. Returns ranked note ids with scores; the
/// client maps them onto notes it already has.
pub async fn semantic_search(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Query(params): Query<SearchParams>,
) -> ApiResult<Json<serde_json::Value>> {
    let query = params.q.trim();
    if query.is_empty() {
        return Ok(Json(serde_json::json!([])));
    }
    let limit = params.limit.unwrap_or(20).min(50);
    let workspace = params
        .workspace_id
        .as_deref()
        .map(str::trim)
        .filter(|w| !w.is_empty());
    // The vector index is an eventually-consistent candidate source, never an
    // authorization boundary. Over-fetch because workspace filtering and live
    // access checks can discard stale rows after sharing or membership changes.
    let fetch = (limit * 4).min(200);
    let allowed = match workspace {
        Some(workspace_id) => {
            Some(crate::handlers::workspace_note_ids(&state, &user_id, workspace_id).await?)
        }
        None => None,
    };
    let workspace_ids: Vec<String> = match workspace {
        Some(workspace_id) => vec![workspace_id.to_string()],
        None => state.repo.visible_note_workspaces(&user_id).await?,
    };
    // Someone who can read nothing in a workspace never reaches its owner's
    // embedding service either.
    if allowed.as_ref().is_some_and(HashSet::is_empty) {
        return Ok(Json(serde_json::json!([])));
    }
    if !state.any_searchable(&user_id, &workspace_ids).await? {
        return Err(ApiError::Unavailable(NOT_SET_UP));
    }
    let found = state
        .search_notes(&workspace_ids, query, fetch)
        .await?
        .unwrap_or_default();
    let mut hits = Vec::with_capacity(limit);
    for (note_id, score) in found {
        if hits.len() >= limit {
            break;
        }
        if allowed.as_ref().is_some_and(|ids| !ids.contains(&note_id)) {
            continue;
        }
        let Some(record) = state.repo.note_record_for_user(&note_id, &user_id).await? else {
            continue;
        };
        if !record.is_live() {
            continue;
        }
        hits.push(serde_json::json!({"note_id": note_id, "score": score}));
    }
    Ok(Json(serde_json::json!(hits)))
}

/// The caller's own workspaces that are searched by meaning. Their notes are
/// embedded on the caller's service, so these are the ones to report and redo.
async fn own_searchable(state: &AppState, user_id: &str) -> ApiResult<Vec<String>> {
    let mut ids = Vec::new();
    for id in state.repo.owned_workspace_ids(user_id).await? {
        if state.is_searchable(&id).await? {
            ids.push(id);
        }
    }
    Ok(ids)
}

/// Diagnostics for the caller's index: which model embeds their workspaces'
/// notes, its vector width, and how many are indexed. Returns
/// `{"enabled": false}` when none is searched by meaning, and `error` when the
/// model cannot be reached.
pub async fn search_stats(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
) -> ApiResult<Json<serde_json::Value>> {
    let workspaces = own_searchable(&state, &user_id).await?;
    let (Some(search), Some(first)) = (&state.search, workspaces.first()) else {
        return Ok(Json(serde_json::json!({ "enabled": false })));
    };
    // Notes with no embeddable text (e.g. audio- or image-only notes) are never
    // indexed, see `index_note`, so counting them in the total would leave the
    // "X / Y embedded" stat permanently short of complete. Only count notes that
    // actually have text to embed.
    let notes: Vec<NoteView> = state
        .repo
        .notes_for_user(&user_id)
        .await?
        .into_iter()
        .filter(|v| workspaces.contains(&v.note.workspace_id) && has_embeddable_text(v))
        .collect();
    let indexed_ids = search.indexed_note_ids().await?;
    let indexed_notes = notes
        .iter()
        .filter(|view| indexed_ids.contains(&view.note.id))
        .count();
    let (model, dimensions, error) = match state.embed_model_for(first).await {
        Ok(Some(model)) => (model.name().to_string(), model.dims(), None),
        Ok(None) => (String::new(), 0, None),
        Err(error) => {
            // The service may be the operator's, whose address stays private.
            state.report_background_failure("search_stats", &format!("{error:#}"));
            (String::new(), 0, Some(EMBED_UNREACHABLE))
        }
    };
    Ok(Json(serde_json::json!({
        "enabled": true,
        "model": model,
        "dimensions": dimensions,
        "total_notes": notes.len(),
        "indexed_notes": indexed_notes,
        "error": error,
    })))
}

/// Re-embed the notes of all the caller's own workspaces in the background
/// (e.g. to fill coverage gaps). Returns the number of notes to embed; the
/// client polls [`reindex_status`] to drive a progress bar. Embedding runs one
/// note at a time so progress can be counted.
pub async fn reindex_search(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
) -> ApiResult<Json<serde_json::Value>> {
    let workspaces = own_searchable(&state, &user_id).await?;
    if workspaces.is_empty() {
        return Err(ApiError::Unavailable(NOT_SET_UP));
    }

    // Don't start a second job while one is still running for this user.
    {
        let progress = state.reindex_progress.lock().unwrap();
        if let Some(p) = progress.get(&user_id)
            && p.done < p.total
        {
            return Ok(Json(
                serde_json::json!({ "total": p.total, "running": true }),
            ));
        }
    }

    let mut ids = Vec::new();
    for workspace_id in &workspaces {
        ids.extend(state.repo.note_ids_in_workspace(workspace_id).await?);
    }
    let total = ids.len();
    state
        .reindex_progress
        .lock()
        .unwrap()
        .insert(user_id.clone(), crate::ReindexProgress { done: 0, total });

    let worker = state.clone();
    tokio::spawn(async move {
        for id in ids {
            if let Err(e) = worker.index_note(&id).await {
                worker.report_background_failure("semantic_reindex", &e);
            }
            // Count the note as processed even if it errored, so a single bad
            // note can't stall the bar; the next reindex retries it.
            if let Some(p) = worker.reindex_progress.lock().unwrap().get_mut(&user_id) {
                p.done += 1;
            }
        }
    });

    Ok(Json(
        serde_json::json!({ "total": total, "running": total > 0 }),
    ))
}

/// Progress of the caller's running reindex job (see [`reindex_search`]).
/// `running` is false when no job exists or the last one finished.
pub async fn reindex_status(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
) -> Json<serde_json::Value> {
    let progress = state
        .reindex_progress
        .lock()
        .unwrap()
        .get(&user_id)
        .copied();
    match progress {
        Some(p) => Json(serde_json::json!({
            "running": p.done < p.total,
            "done": p.done,
            "total": p.total,
        })),
        None => Json(serde_json::json!({ "running": false, "done": 0, "total": 0 })),
    }
}
