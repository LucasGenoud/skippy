//! Explicit, opt-in AI edits for a single note.
//!
//! Unlike automatic labeling, these requests synchronously return the edited
//! note because the user deliberately asked to replace its content. The final
//! update still runs through [`super::apply_note_update`] so versions, search,
//! labeling, notifications, and shared-note permissions remain consistent.

use std::fmt;
use std::time::Duration;

use axum::Json;
use axum::body::{Body, Bytes, to_bytes};
use axum::extract::{Path, State};
use axum::http::{StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures::StreamExt;
use futures::future::BoxFuture;
use serde::Deserialize;
use serde_json::{Map, Value};

use crate::AppState;
use crate::assist;
use crate::auth::AuthUser;
use crate::error::{ApiError, ApiResult};
use crate::llm::{ChatMessage, LlmConfig};
use crate::models::{
    ChecklistItem, KIND_AUDIO, KIND_CHECKLIST, KIND_MARKDOWN, NoteRecord, NoteView, UpdateNote,
    holds_data,
};

use super::workspace_ai::{AiFeature, workspace_ai};
use super::{apply_note_update, require_participant};

/// The most text a rewrite takes in or hands back.
const MAX_REWRITE_CHARS: usize = 60_000;

/// A first reply that cannot be used gets one correction round.
const REWRITE_ATTEMPTS: usize = 2;

/// The whole rewrite, correction included, finishes inside this or gives up.
/// A home server writes a long note at a few dozen words a second.
const REWRITE_BUDGET: Duration = Duration::from_secs(10 * 60);

/// The budget for a client that cannot be kept waiting (see
/// [`RewriteRequest::keep_alive`]): it ends before a proxy's usual 60 second
/// read timeout and before that client gives up.
const SHORT_REWRITE_BUDGET: Duration = Duration::from_secs(50);

/// How long a rewrite may stay silent, before its first byte and between
/// later ones. Well inside a proxy's usual 60 second read timeout.
const KEEP_ALIVE_INTERVAL: Duration = Duration::from_secs(15);

/// The largest error body [`keep_alive`] carries inside a started response.
const MAX_ERROR_BODY_BYTES: usize = 64 * 1024;

/// The longest free-text instruction, the same limit a saved task's prompt has.
const MAX_INSTRUCTION_CHARS: usize = 4_000;

/// One of the owner's saved tasks by id, or an instruction written for this
/// one rewrite. `instruction` wins when both are sent.
#[derive(Deserialize)]
pub struct RewriteRequest {
    #[serde(alias = "mode", default)]
    pub task_id: String,
    #[serde(default)]
    pub instruction: Option<String>,
    /// The client reads a response that starts before the outcome is known:
    /// blanks while the model writes, then the note, or `{"error", "status"}`
    /// under a 200.
    #[serde(default)]
    pub keep_alive: bool,
}

/// Where the instruction came from. A saved task edits in the note's own
/// language; free text may ask for another one.
#[derive(Clone, Copy, PartialEq)]
enum Instruction {
    Task,
    FreeText,
}

/// The text fields a rewrite replaces. Kind, ticks, nesting, labels and
/// attachments are never the model's to change.
struct NoteEdit {
    title: String,
    content: Option<String>,
    items: Option<Vec<ChecklistItem>>,
}

/// Why a reply could not be used, worded for the model's correction round.
enum EditProblem {
    NotJson,
    NoContent,
    Emptied,
    NoItems,
    ItemCount { expected: usize, got: usize },
    EmptiedItem,
    TooLong,
}

impl fmt::Display for EditProblem {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotJson => write!(f, "it was not a JSON object"),
            Self::NoContent => write!(f, "it had no \"content\""),
            Self::Emptied => write!(f, "it left the note empty"),
            Self::NoItems => write!(f, "it had no \"items\" list of strings"),
            Self::ItemCount { expected, got } => write!(
                f,
                "it listed {got} of the {expected} items; return exactly one item for each original item, in order"
            ),
            Self::EmptiedItem => write!(f, "it emptied an item that had text"),
            Self::TooLong => write!(f, "it was longer than {MAX_REWRITE_CHARS} characters"),
        }
    }
}

/// Clean up a note or correct its grammar with the provider of the workspace
/// holding it. The model's response is deliberately constrained to the editable text
/// fields; note kind, checklist completion state, labels, and attachments are
/// never model-controlled.
pub async fn rewrite_note(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Path(id): Path<String>,
    Json(request): Json<RewriteRequest>,
) -> Response {
    if !request.keep_alive {
        return rewrite(state, user_id, id, request, SHORT_REWRITE_BUDGET)
            .await
            .into_response();
    }
    keep_alive(Box::pin(async move {
        rewrite(state, user_id, id, request, REWRITE_BUDGET)
            .await
            .into_response()
    }))
    .await
}

/// Answers with `work`'s own response when it is quick. Otherwise the response
/// starts early and a blank goes out every interval, so no proxy takes the
/// silence for a dead server:
///
/// ```text
/// 200  " " … " " … {"id": …}                       the note
/// 200  " " … " " … {"error": …, "status": 502}     it failed after all
/// ```
///
/// Dropping the response drops `work`: a client that leaves cancels it.
async fn keep_alive(mut work: BoxFuture<'static, Response>) -> Response {
    if let Ok(response) = tokio::time::timeout(KEEP_ALIVE_INTERVAL, &mut work).await {
        return response;
    }

    let blank = || Ok::<_, std::io::Error>(Bytes::from_static(b" "));
    let rest = futures::stream::unfold(Some(work), move |work| async move {
        let mut work = work?;
        match tokio::time::timeout(KEEP_ALIVE_INTERVAL, &mut work).await {
            Ok(response) => Some((Ok(late_body(response).await), None)),
            Err(_) => Some((blank(), Some(work))),
        }
    });
    let body = futures::stream::iter([blank()]).chain(rest);
    (
        [
            (header::CONTENT_TYPE, "application/json"),
            // nginx would otherwise hold the blanks back.
            (header::HeaderName::from_static("x-accel-buffering"), "no"),
        ],
        Body::from_stream(body),
    )
        .into_response()
}

/// The body of a response whose 200 has already been sent, with the status it
/// would have had written into it when that was a failure.
async fn late_body(response: Response) -> Bytes {
    let status = response.status();
    if status.is_success() {
        return to_bytes(response.into_body(), usize::MAX)
            .await
            .unwrap_or_default();
    }

    let body = to_bytes(response.into_body(), MAX_ERROR_BODY_BYTES)
        .await
        .unwrap_or_default();
    let mut error = serde_json::from_slice::<Map<String, Value>>(&body).unwrap_or_default();
    error
        .entry("error")
        .or_insert_with(|| Value::from(StatusCode::as_str(&status)));
    error.insert("status".to_string(), Value::from(status.as_u16()));
    Value::Object(error).to_string().into()
}

async fn rewrite(
    state: AppState,
    user_id: String,
    id: String,
    request: RewriteRequest,
    budget: Duration,
) -> ApiResult<Json<NoteView>> {
    let record = require_participant(&state, &id, &user_id).await?;
    if record.trashed {
        return Err(ApiError::BadRequest(
            "cannot edit a trashed note".to_string(),
        ));
    }
    if holds_data(&record.kind) {
        return Err(ApiError::BadRequest(format!(
            "AI editing is unavailable for {} notes",
            record.kind
        )));
    }
    if note_chars(&record) > MAX_REWRITE_CHARS {
        return Err(ApiError::BadRequest(
            "this note is too long for AI editing".to_string(),
        ));
    }

    let ai = workspace_ai(&state, &record.workspace_id)
        .await?
        .ok_or(ApiError::NotFound)?;
    let Some(cfg) = ai.config(AiFeature::Writing) else {
        return Err(ApiError::Unavailable("AI note editing is not enabled"));
    };
    let (instruction, source) = match request.instruction.as_deref().map(str::trim) {
        Some(text) => (free_text(text)?, Instruction::FreeText),
        None => {
            let prompt = ai
                .task_prompt(&request.task_id)
                .ok_or_else(|| ApiError::BadRequest("unknown AI rewrite task".to_string()))?;
            (prompt, Instruction::Task)
        }
    };

    let messages = rewrite_messages(&record, instruction, source, &ai.settings().prompt);
    let edit = tokio::time::timeout(budget, request_edit(&state, cfg, &record, messages))
        .await
        .map_err(|_| ApiError::Upstream("the AI took too long to answer"))??;
    let body = UpdateNote {
        // Someone may have written in the note while the model worked; their
        // words win over a rewrite of what was there before.
        if_unmodified_since: Some(record.updated_at.clone()),
        title: Some(edit.title),
        content: edit.content,
        items: edit.items,
        ..Default::default()
    };
    match apply_note_update(&state, &user_id, &id, body).await {
        Ok(view) => Ok(Json(view)),
        Err(ApiError::Conflict(_)) => Err(ApiError::Conflict(
            "the note changed while the AI was editing it".to_string(),
        )),
        Err(error) => Err(error),
    }
}

/// A new clip's transcript, laid out by the transcript task of the workspace
/// holding `note_id`. The words come back as heard when no task is chosen,
/// the workspace's AI is off, or the model fails: a transcript is never lost
/// to its formatting.
pub(super) async fn format_transcript(state: &AppState, note_id: &str, text: String) -> String {
    match formatted_transcript(state, note_id, &text).await {
        Ok(Some(formatted)) => formatted,
        Ok(None) => text,
        Err(error) => {
            state.report_background_failure("transcript_format", &format!("{error:?}"));
            text
        }
    }
}

async fn formatted_transcript(
    state: &AppState,
    note_id: &str,
    text: &str,
) -> ApiResult<Option<String>> {
    if text.trim().is_empty() || text.chars().count() > MAX_REWRITE_CHARS {
        return Ok(None);
    }
    let Some(mut record) = state.repo.note_record(note_id).await? else {
        return Ok(None);
    };
    let Some(ai) = workspace_ai(state, &record.workspace_id).await? else {
        return Ok(None);
    };
    let (Some(cfg), Some(prompt)) = (ai.config(AiFeature::Writing), ai.transcript_prompt()) else {
        return Ok(None);
    };

    // Only the clip's own words: typed text and earlier clips stay as they are.
    record.content = text.to_string();
    let messages = rewrite_messages(&record, prompt, Instruction::Task, &ai.settings().prompt);
    let edit = tokio::time::timeout(REWRITE_BUDGET, request_edit(state, cfg, &record, messages))
        .await
        .map_err(|_| ApiError::Upstream("the AI took too long to answer"))??;
    Ok(edit.content.filter(|content| !content.trim().is_empty()))
}

/// Asks for the edit, showing the model its own reply and what was wrong with
/// it when that reply cannot be used.
async fn request_edit(
    state: &AppState,
    cfg: &LlmConfig,
    record: &NoteRecord,
    mut messages: Vec<ChatMessage>,
) -> ApiResult<NoteEdit> {
    for attempt in 1..=REWRITE_ATTEMPTS {
        let reply = state
            .llm
            .complete_long(cfg, messages.clone())
            .await
            .map_err(|error| {
                crate::telemetry::event(
                    "error",
                    "ai_rewrite_provider_failed",
                    serde_json::json!({
                        "request_id": crate::telemetry::current_request_id(),
                        "error": format!("{error:#}"),
                    }),
                );
                ApiError::Upstream("the AI provider did not answer")
            })?;
        let problem = match read_edit(&reply, record) {
            Ok(edit) => return Ok(edit),
            Err(problem) => problem,
        };
        if attempt == REWRITE_ATTEMPTS {
            break;
        }
        messages.push(ChatMessage::assistant(reply));
        messages.push(ChatMessage::user(format!(
            "That reply could not be used: {problem}. Reply again with ONLY the JSON object, in the same shape."
        )));
    }
    Err(ApiError::Upstream(
        "the AI returned an edit that could not be used",
    ))
}

/// The edit in a reply, held to what a rewrite may do: change the words, and
/// never leave text where there was some before.
fn read_edit(reply: &str, record: &NoteRecord) -> Result<NoteEdit, EditProblem> {
    let object = assist::json_object(reply).ok_or(EditProblem::NotJson)?;
    // A model that leaves the title out has nothing to change in it.
    let title = text_field(&object, "title").unwrap_or_else(|| record.title.clone());
    let edit = if record.kind == KIND_CHECKLIST {
        NoteEdit {
            title,
            content: None,
            items: Some(edited_items(&object, record)?),
        }
    } else {
        let content = match text_field(&object, "content") {
            Some(content) => content,
            None if record.content.trim().is_empty() => record.content.clone(),
            None => return Err(EditProblem::NoContent),
        };
        if content.trim().is_empty() && !record.content.trim().is_empty() {
            return Err(EditProblem::Emptied);
        }
        NoteEdit {
            title,
            content: Some(content),
            items: None,
        }
    };
    if edit_chars(&edit) > MAX_REWRITE_CHARS {
        return Err(EditProblem::TooLong);
    }
    Ok(edit)
}

fn text_field(object: &Map<String, Value>, key: &str) -> Option<String> {
    object.get(key)?.as_str().map(str::to_owned)
}

/// The rewritten rows, matched to the originals by position so each keeps its
/// id, tick and nesting. Items may come back as strings or as objects with a
/// "text", which some models echo from the checklist they were shown.
fn edited_items(
    object: &Map<String, Value>,
    record: &NoteRecord,
) -> Result<Vec<ChecklistItem>, EditProblem> {
    let texts: Vec<String> = object
        .get("items")
        .and_then(Value::as_array)
        .and_then(|items| {
            items
                .iter()
                .map(|item| match item {
                    Value::String(text) => Some(text.clone()),
                    Value::Object(row) => text_field(row, "text"),
                    _ => None,
                })
                .collect()
        })
        .ok_or(EditProblem::NoItems)?;
    if texts.len() != record.items.len() {
        return Err(EditProblem::ItemCount {
            expected: record.items.len(),
            got: texts.len(),
        });
    }
    if record
        .items
        .iter()
        .zip(&texts)
        .any(|(item, text)| !item.text.trim().is_empty() && text.trim().is_empty())
    {
        return Err(EditProblem::EmptiedItem);
    }
    Ok(record
        .items
        .iter()
        .zip(texts)
        .map(|(original, text)| ChecklistItem {
            id: original.id.clone(),
            text,
            done: original.done,
            // A rewrite changes wording, never structure.
            depth: original.depth,
        })
        .collect())
}

fn note_chars(record: &NoteRecord) -> usize {
    record.title.chars().count()
        + record.content.chars().count()
        + record
            .items
            .iter()
            .map(|item| item.text.chars().count())
            .sum::<usize>()
}

fn edit_chars(edit: &NoteEdit) -> usize {
    edit.title.chars().count()
        + edit.content.as_deref().map_or(0, |c| c.chars().count())
        + edit
            .items
            .iter()
            .flatten()
            .map(|item| item.text.chars().count())
            .sum::<usize>()
}

/// A free-text instruction, refused when blank or longer than a saved task's.
fn free_text(text: &str) -> ApiResult<&str> {
    if text.is_empty() {
        return Err(ApiError::BadRequest(
            "write what the AI should do".to_string(),
        ));
    }
    if text.chars().count() > MAX_INSTRUCTION_CHARS {
        return Err(ApiError::BadRequest(format!(
            "the instruction is longer than {MAX_INSTRUCTION_CHARS} characters"
        )));
    }
    Ok(text)
}

fn rewrite_messages(
    record: &NoteRecord,
    instruction: &str,
    source: Instruction,
    custom_prompt: &str,
) -> Vec<ChatMessage> {
    let format_instruction = match record.kind.as_str() {
        KIND_MARKDOWN => {
            "This is a Markdown note: preserve meaningful Markdown syntax and structure."
        }
        KIND_CHECKLIST => {
            "This is a checklist: return the title and every item as plain text only, without Markdown syntax or formatting."
        }
        KIND_AUDIO => {
            "The content is the transcript of a voice recording, shown as plain text: lay it out with paragraphs and simple \"- \" lists where they help, but use no other Markdown syntax."
        }
        _ => {
            "This is a plain-text note: return the title and content as plain text only, without Markdown syntax or formatting."
        }
    };
    let language_instruction = match source {
        Instruction::Task => {
            "Keep every part of the note in its original language. Never translate it or switch languages; for mixed-language notes, preserve the language of each title, paragraph, and checklist item."
        }
        Instruction::FreeText => {
            "Keep the note in its original language unless the instruction asks for another."
        }
    };
    let note = if record.kind == KIND_CHECKLIST {
        format!(
            "Title: {}\nChecklist items (keep their order):\n{}",
            record.title,
            record
                .items
                .iter()
                .map(|item| format!("- {}", item.text))
                .collect::<Vec<_>>()
                .join("\n"),
        )
    } else {
        format!("Title: {}\nContent:\n{}", record.title, record.content)
    };
    let shape = if record.kind == KIND_CHECKLIST {
        "Reply ONLY with JSON in this exact shape: {\"title\":\"...\",\"items\":[\"...\"]}. Return exactly one item for every original checklist item."
    } else {
        "Reply ONLY with JSON in this exact shape: {\"title\":\"...\",\"content\":\"...\"}."
    };
    vec![
        ChatMessage::system(format!(
            "You edit one personal note. {instruction} {format_instruction} {language_instruction} {shape}{}",
            if custom_prompt.trim().is_empty() {
                String::new()
            } else {
                format!(" User's custom AI instructions: {}", custom_prompt.trim())
            }
        )),
        ChatMessage::user(note),
    ]
}

#[cfg(test)]
mod tests {
    use super::*;

    fn answer_after(wait: Duration, answer: ApiResult<Json<Value>>) -> BoxFuture<'static, Response> {
        Box::pin(async move {
            tokio::time::sleep(wait).await;
            answer.into_response()
        })
    }

    async fn text_of(response: Response) -> String {
        let body = to_bytes(response.into_body(), usize::MAX).await.unwrap();
        String::from_utf8(body.to_vec()).unwrap()
    }

    #[tokio::test(start_paused = true)]
    async fn a_quick_answer_keeps_its_own_status() {
        let failed = Err(ApiError::Upstream("no answer"));
        let response = keep_alive(answer_after(Duration::from_secs(2), failed)).await;

        assert_eq!(response.status(), StatusCode::BAD_GATEWAY);
        assert_eq!(text_of(response).await, r#"{"error":"no answer"}"#);
    }

    #[tokio::test(start_paused = true)]
    async fn a_slow_answer_is_preceded_by_blanks() {
        let note = Ok(Json(serde_json::json!({"id": "n1"})));
        let response = keep_alive(answer_after(Duration::from_secs(100), note)).await;

        assert_eq!(response.status(), StatusCode::OK);
        let text = text_of(response).await;
        assert_eq!(text.trim_start(), r#"{"id":"n1"}"#);
        assert!(text.starts_with("     "), "{text:?}");
    }

    #[tokio::test(start_paused = true)]
    async fn a_slow_failure_carries_its_status_in_the_body() {
        let failed = Err(ApiError::Upstream("no answer"));
        let response = keep_alive(answer_after(Duration::from_secs(100), failed)).await;

        let body: Value = serde_json::from_str(&text_of(response).await).unwrap();
        assert_eq!(body, serde_json::json!({"error": "no answer", "status": 502}));
    }
}
