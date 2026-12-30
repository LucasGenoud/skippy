//! Fire-and-forget work hung off [`AppState`]: change notifications, signed
//! attachment URLs, and the background indexing / transcription / labeling
//! tasks that must never sit in a request's latency path.

use std::sync::Arc;

use tokio::sync::{Semaphore, watch};

use crate::models::*;
use crate::ocr::ImageOcr;
use crate::transcribe::Transcriber;
use crate::{AppState, LinkSummaryJobs};

use super::CHANGED_MSG;
use super::workspace_ai::{AiFeature, WorkspaceAi, workspace_ai};

/// What [`AppState::note_linking_to`] found.
enum LinkedNote {
    Ready(Box<NoteRecord>),
    /// The note no longer takes a summary of this link; others may still do.
    Skip,
    /// The note is gone or unreadable, so no link of it can be summarized.
    Stop,
}

impl AppState {
    /// Push a change event to everyone who can see the note.
    pub(crate) async fn notify_note(&self, note_id: &str) {
        match self.repo.participant_ids(note_id).await {
            Ok(ids) => self.hub.notify(&ids, CHANGED_MSG),
            Err(error) => {
                self.report_background_failure("participant_notification", &format!("{error:?}"));
            }
        }
    }

    /// Push a change event to everyone in the workspace, for workspace state
    /// such as labels, stages, and collections.
    pub(super) async fn notify_workspace(&self, workspace_id: &str) {
        match self.repo.workspace_member_ids(workspace_id).await {
            Ok(ids) => self.hub.notify(&ids, CHANGED_MSG),
            Err(error) => {
                self.report_background_failure("workspace_notification", &format!("{error:?}"));
            }
        }
    }

    pub(super) fn notify_user(&self, user_id: &str) {
        self.hub
            .notify(std::slice::from_ref(&user_id.to_string()), CHANGED_MSG);
    }

    /// Tell a note's assignee, through their own channels, that `actor_id`
    /// just gave it to them. Assigning yourself sends nothing.
    pub(super) fn announce_assignee_later(&self, view: &NoteView, actor_id: &str) {
        let Some(assignee) = view.assignee.as_ref().filter(|person| person.id != actor_id) else {
            return;
        };
        let state = self.clone();
        let assignee_id = assignee.id.clone();
        let actor_id = actor_id.to_string();
        let note_title = view.note.title.clone();
        tokio::spawn(async move {
            let actor = match state.repo.user_by_id(&actor_id).await {
                Ok(Some(actor)) => actor,
                Ok(None) => return,
                Err(error) => {
                    state.report_background_failure("assignee_lookup", &format!("{error:?}"));
                    return;
                }
            };
            let notification = crate::notify::assigned_notification(&actor.name, &note_title);
            crate::notify::deliver_to_user(&state, &assignee_id, &notification).await;
        });
    }

    /// Stamp each attachment with a signed, time-limited fetch URL. Applied to
    /// every note view and upload response we serve, so clients load images and
    /// audio with a plain URL while [`serve_file`] stays behind the signature.
    ///
    /// [`serve_file`]: super::serve_file
    pub(super) fn sign_attachment(&self, attachment: &mut Attachment) {
        attachment.url = Some(crate::files::signed_file_path(
            &self.file_secret,
            &attachment.id,
        ));
    }

    pub(super) fn sign_view(&self, view: &mut NoteView) {
        view.summarizing_links = self
            .link_summary_jobs
            .lock()
            .unwrap()
            .contains_key(&view.note.id);
        for attachment in &mut view.attachments {
            self.sign_attachment(attachment);
        }
    }

    pub(super) fn sign_views(&self, views: &mut [NoteView]) {
        for view in views.iter_mut() {
            self.sign_view(view);
        }
    }

    /// Re-embed and index a note in the background (fire and forget); request
    /// latency never waits on the embedder.
    pub fn index_note_later(&self, note_id: &str) {
        if self.search.is_none() {
            return;
        }
        let state = self.clone();
        let note_id = note_id.to_string();
        tokio::spawn(async move {
            if let Err(e) = state.index_note(&note_id).await {
                state.report_background_failure("semantic_index", &e);
            }
        });
    }

    /// Text read out of a note's images, or nothing at all if the lookup
    /// fails: a note is still worth indexing on its own words when the OCR
    /// cache is unavailable.
    pub(crate) async fn note_ocr_text(&self, note_id: &str) -> Vec<String> {
        match self.repo.note_ocr_text(note_id).await {
            Ok(texts) => texts,
            Err(error) => {
                self.report_background_failure("ocr_text_load", &format!("{error:?}"));
                Vec::new()
            }
        }
    }

    /// Read an image attachment for text in the background (fire and forget),
    /// then re-index its note so the words inside the picture are searchable.
    /// No-op when its workspace has no OCR or the format holds no raster to read.
    ///
    /// A failure deliberately stores nothing: the attachment stays in the
    /// backlog [`ocr_backlog`](Self::ocr_backlog) works through at startup, so
    /// an OCR service that was down or restarting gets another chance.
    /// `labeled_for` is the user whose LLM may re-label the note once the text
    /// lands, absent for backlog work so a restart cannot fire a burst of
    /// labeling calls.
    pub fn ocr_later(
        &self,
        attachment_id: &str,
        note_id: &str,
        mime: &str,
        filename: &str,
        labeled_for: Option<&str>,
    ) {
        if !crate::ocr::is_ocr_candidate(mime) {
            return;
        }
        let state = self.clone();
        let attachment_id = attachment_id.to_string();
        let note_id = note_id.to_string();
        let filename = filename.to_string();
        let labeled_for = labeled_for.map(str::to_string);
        tokio::spawn(async move {
            let Some((engine, slots)) = state.note_ocr(&note_id).await else {
                return;
            };
            // Bounded concurrency: a backlog pass must not hand a small
            // self-hosted container every picture at once.
            let Ok(_slot) = slots.acquire().await else {
                return;
            };
            let Some(bytes) = state.files.read(&attachment_id).await else {
                state.report_background_failure("ocr_blob_read", &"attachment blob unavailable");
                return;
            };
            let text = match engine.recognize(bytes, &filename).await {
                Ok(text) => text,
                Err(e) => {
                    state.report_background_failure("ocr", &e);
                    return;
                }
            };
            if let Err(error) = state.repo.set_attachment_ocr(&attachment_id, &text).await {
                state.report_background_failure("ocr_persist", &format!("{error:?}"));
                return;
            }
            // A picture with no words in it is recorded (so it leaves the
            // backlog) but changes nothing anyone can see or search.
            if text.is_empty() {
                return;
            }
            state.index_note_later(&note_id);
            if let Some(user_id) = labeled_for {
                state.label_note_later(&note_id, &user_id);
            }
            state.notify_note(&note_id).await;
        });
    }

    /// The OCR service of the note's workspace, and its ceiling on jobs.
    async fn note_ocr(&self, note_id: &str) -> Option<(Arc<dyn ImageOcr>, Arc<Semaphore>)> {
        let record = match self.repo.note_record(note_id).await {
            Ok(record) => record?,
            Err(error) => {
                self.report_background_failure("ocr_note_load", &format!("{error:?}"));
                return None;
            }
        };
        let engine = match self.ocr_for(&record.workspace_id).await {
            Ok(engine) => engine?,
            Err(error) => {
                self.report_background_failure("ocr_service", &format!("{error:?}"));
                return None;
            }
        };
        let slots = self
            .ocr_slots
            .lock()
            .unwrap()
            .entry(record.workspace_id)
            .or_insert_with(|| Arc::new(Semaphore::new(crate::MAX_CONCURRENT_OCR)))
            .clone();
        Some((engine, slots))
    }

    /// Queue recognition for images that carry no recognized text yet, so
    /// turning OCR on makes an existing library searchable and an interrupted
    /// or failed reading is retried. Bounded per call; a large library catches
    /// up over successive starts rather than in one burst.
    pub async fn ocr_backlog(&self, limit: u32) -> usize {
        let ids = match self.repo.workspace_ids().await {
            Ok(ids) => ids,
            Err(error) => {
                self.report_background_failure("ocr_backlog", &format!("{error:?}"));
                return 0;
            }
        };
        let mut queued = 0;
        for id in ids {
            queued += self
                .workspace_ocr_backlog(&id, limit.saturating_sub(queued as u32))
                .await;
        }
        queued
    }

    pub(super) async fn workspace_ocr_backlog(&self, workspace_id: &str, limit: u32) -> usize {
        if limit == 0 {
            return 0;
        }
        match self.ocr_for(workspace_id).await {
            Ok(Some(_)) => {}
            Ok(None) => return 0,
            Err(error) => {
                self.report_background_failure("ocr_service", &format!("{error:?}"));
                return 0;
            }
        }
        let jobs = match self
            .repo
            .attachments_awaiting_ocr(workspace_id, limit)
            .await
        {
            Ok(jobs) => jobs,
            Err(error) => {
                self.report_background_failure("ocr_backlog", &format!("{error:?}"));
                return 0;
            }
        };
        let mut queued = 0;
        for job in jobs {
            if !crate::ocr::is_ocr_candidate(&job.mime) {
                continue;
            }
            self.ocr_later(
                &job.attachment_id,
                &job.note_id,
                &job.mime,
                &job.filename,
                None,
            );
            queued += 1;
        }
        queued
    }

    /// Transcribe an audio attachment in the background (fire and forget).
    /// The caller is expected to have already marked the note `pending`; this
    /// only runs `transcriber`, the one of the note's workspace, then stores
    /// the transcript (`done`) or marks `failed`, re-indexing for search on
    /// success.
    pub(super) fn transcribe_later(
        &self,
        transcriber: Arc<dyn Transcriber>,
        note_id: &str,
        attachment_id: &str,
        filename: &str,
        user_id: &str,
    ) {
        let state = self.clone();
        let note_id = note_id.to_string();
        let attachment_id = attachment_id.to_string();
        let filename = filename.to_string();
        let user_id = user_id.to_string();
        tokio::spawn(async move {
            let status_and_content = match state.files.read(&attachment_id).await {
                Some(bytes) => match transcriber.transcribe(bytes, &filename).await {
                    Ok(text) => (
                        TRANSCRIPT_DONE,
                        Some(super::writing::format_transcript(&state, &note_id, text).await),
                    ),
                    Err(e) => {
                        state.report_background_failure("transcription", &e);
                        (TRANSCRIPT_FAILED, None)
                    }
                },
                None => {
                    state.report_background_failure(
                        "transcription_blob_read",
                        &"attachment blob unavailable",
                    );
                    (TRANSCRIPT_FAILED, None)
                }
            };
            let (status, content) = status_and_content;
            if let Err(error) = state
                .repo
                .set_transcript(&note_id, status, content.as_deref())
                .await
            {
                state.report_background_failure("transcription_persist", &format!("{error:?}"));
                return;
            }
            if status == TRANSCRIPT_DONE {
                state.index_note_later(&note_id);
                state.label_note_later(&note_id, &user_id);
            }
            state.notify_note(&note_id).await;
        });
    }

    /// Auto-label a note in the background (fire and forget): ask the user's
    /// configured LLM which of their EXISTING labels apply and add those,
    /// add-only, never removes, never creates labels. No-op unless the user
    /// has an LLM configured with labeling enabled.
    ///
    /// Debounced per note via a generation counter: each trigger bumps the
    /// note's generation and the spawned task sleeps `label_delay` before
    /// checking it's still the latest, so a burst of debounced autosaves
    /// costs one LLM call. Keyed by note id alone: if two collaborators edit
    /// within one window, only the last editor's task runs (with their own
    /// labels), which is fine, the next edit re-triggers.
    pub fn label_note_later(&self, note_id: &str, user_id: &str) {
        let state = self.clone();
        let note_id = note_id.to_string();
        let user_id = user_id.to_string();
        let generation = {
            let mut map = state.label_generations.lock().unwrap();
            let entry = map.entry(note_id.clone()).or_insert(0);
            *entry += 1;
            *entry
        };
        tokio::spawn(async move {
            tokio::time::sleep(state.label_delay).await;
            // Superseded by a newer edit: that trigger's task takes over.
            if state.label_generations.lock().unwrap().get(&note_id) != Some(&generation) {
                return;
            }
            state.run_auto_labeling(&note_id, &user_id).await;
            // Bound map growth: clear the entry unless a newer trigger owns it.
            let mut map = state.label_generations.lock().unwrap();
            if map.get(&note_id) == Some(&generation) {
                map.remove(&note_id);
            }
        });
    }

    /// `note_id`, if it can still take a summary of `url`.
    async fn note_linking_to(&self, note_id: &str, url: &String) -> LinkedNote {
        let record = match self.repo.note_record(note_id).await {
            Ok(Some(record)) => record,
            Ok(None) => return LinkedNote::Stop,
            Err(error) => {
                self.report_background_failure("auto_summary_note", &format!("{error:?}"));
                return LinkedNote::Stop;
            }
        };
        let takes_summary = record.is_live()
            && matches!(record.kind.as_str(), KIND_TEXT | KIND_MARKDOWN)
            && crate::unfurl::urls_in(&format!("{}\n{}", record.title, record.content))
                .contains(url);
        if !takes_summary {
            return LinkedNote::Skip;
        }
        LinkedNote::Ready(Box::new(record))
    }

    /// Append summaries for links introduced by a note write. This is attached
    /// to the shared create/update path, so share intake, chat, and offline
    /// sync all get the same opt-in behaviour.
    pub fn summarize_links_later(
        &self,
        note_id: &str,
        user_id: &str,
        urls: impl IntoIterator<Item = String>,
    ) {
        let urls = urls.into_iter().collect::<Vec<_>>();
        if urls.is_empty() {
            return;
        }
        let state = self.clone();
        let note_id = note_id.to_string();
        let user_id = user_id.to_string();
        tokio::spawn(async move {
            let ai = match state.note_workspace_ai(&note_id).await {
                Ok(Some(ai)) => ai,
                Ok(None) => return,
                Err(error) => {
                    state.report_background_failure("auto_summary_settings", &format!("{error:?}"));
                    return;
                }
            };
            let Some(cfg) = ai.config(AiFeature::Writing) else {
                return;
            };
            let llm_settings = ai.settings();
            if !llm_settings.auto_summarize_links {
                return;
            }
            let mut cancelled = state.start_link_summary(&note_id);
            state.notify_note(&note_id).await;
            for url in urls {
                if *cancelled.borrow() {
                    break;
                }
                match state.note_linking_to(&note_id, &url).await {
                    LinkedNote::Ready(_) => {}
                    LinkedNote::Skip => continue,
                    LinkedNote::Stop => break,
                }
                // A cancel drops the fetch or model call in flight rather than
                // letting it run to a result nobody wants.
                let summary = tokio::select! {
                    result = super::unfurl::summarize_with_settings(
                        &state,
                        cfg,
                        llm_settings,
                        &url,
                        Some(llm_settings.link_summary_length),
                    ) => result,
                    _ = cancelled.wait_for(|stop| *stop) => break,
                };
                let summary = match summary {
                    Ok(summary) => summary,
                    Err(error) => {
                        state.report_background_failure(
                            "auto_summary_completion",
                            &format!("{error:?}"),
                        );
                        continue;
                    }
                };
                // The fetch and model call can take seconds. Re-read before
                // writing so a link deleted meanwhile is never resurrected.
                let record = match state.note_linking_to(&note_id, &url).await {
                    LinkedNote::Ready(record) => record,
                    LinkedNote::Skip => continue,
                    LinkedNote::Stop => break,
                };
                if *cancelled.borrow() {
                    break;
                }
                let content = record.content.trim_end();
                let content = if content.is_empty() {
                    summary
                } else {
                    format!("{content}\n\n{summary}")
                };
                if let Err(error) = super::notes::apply_auto_summary_update(
                    &state,
                    &user_id,
                    &note_id,
                    UpdateNote {
                        content: Some(content),
                        ..Default::default()
                    },
                )
                .await
                {
                    state.report_background_failure("auto_summary_persist", &format!("{error:?}"));
                }
            }
            // A cancel already cleared the entry and told everyone.
            if *cancelled.borrow() {
                return;
            }
            state.finish_link_summary(&note_id);
            state.notify_note(&note_id).await;
        });
    }

    /// Register a running summary for `note_id`. The receiver turns true once
    /// someone cancels the note's summaries.
    pub fn start_link_summary(&self, note_id: &str) -> watch::Receiver<bool> {
        let mut jobs = self.link_summary_jobs.lock().unwrap();
        let job = jobs
            .entry(note_id.to_string())
            .or_insert_with(|| LinkSummaryJobs {
                running: 0,
                cancel: watch::channel(false).0,
            });
        job.running += 1;
        job.cancel.subscribe()
    }

    fn finish_link_summary(&self, note_id: &str) {
        let mut jobs = self.link_summary_jobs.lock().unwrap();
        let Some(job) = jobs.get_mut(note_id) else {
            return;
        };
        job.running -= 1;
        if job.running == 0 {
            jobs.remove(note_id);
        }
    }

    /// Stop every summary running for `note_id`. False when none was.
    pub(super) fn cancel_link_summaries(&self, note_id: &str) -> bool {
        let Some(job) = self.link_summary_jobs.lock().unwrap().remove(note_id) else {
            return false;
        };
        job.cancel.send_replace(true);
        true
    }

    /// The AI of the workspace holding `note_id`, None once the note is gone.
    async fn note_workspace_ai(
        &self,
        note_id: &str,
    ) -> crate::error::ApiResult<Option<WorkspaceAi>> {
        let Some(record) = self.repo.note_record(note_id).await? else {
            return Ok(None);
        };
        workspace_ai(self, &record.workspace_id).await
    }

    async fn run_auto_labeling(&self, note_id: &str, user_id: &str) {
        let ai = match self.note_workspace_ai(note_id).await {
            Ok(Some(ai)) => ai,
            Ok(None) => return,
            Err(error) => {
                self.report_background_failure("auto_label_settings", &format!("{error:?}"));
                return;
            }
        };
        let Some(cfg) = ai.config(AiFeature::Labeling) else {
            return;
        };
        let record = match self.repo.note_record(note_id).await {
            Ok(Some(record)) => record,
            Ok(None) => return,
            Err(error) => {
                self.report_background_failure("auto_label_note", &format!("{error:?}"));
                return;
            }
        };
        if record.trashed {
            return;
        }
        // The same text the embedder sees, so a note whose only content is a
        // photograph can still be labeled from the words in it.
        let ocr_texts = self.note_ocr_text(note_id).await;
        let text = crate::search::SearchService::note_text_with_ocr(&record, &ocr_texts);
        if text.is_empty() {
            return;
        }
        let labels = match self.repo.labels_for_user(user_id).await {
            Ok(labels) => labels,
            Err(error) => {
                self.report_background_failure("auto_label_taxonomy", &format!("{error:?}"));
                return;
            }
        };
        // Only the labels offered where the note is filed are on offer, any
        // other could not be attached anyway.
        let labels: Vec<Label> = labels
            .into_iter()
            .filter(|l| {
                l.workspace_id == record.workspace_id && l.fits(record.collection_id.as_deref())
            })
            .collect();
        if labels.is_empty() {
            return;
        }
        let current = match self.repo.note_view(note_id, user_id).await {
            Ok(Some(view)) => view.label_ids,
            Ok(None) => return,
            Err(error) => {
                self.report_background_failure("auto_label_view", &format!("{error:?}"));
                return;
            }
        };
        let names: Vec<String> = labels.iter().map(|l| l.name.clone()).collect();
        let messages = crate::assist::labeling_messages(&names, &text, &ai.settings().prompt);
        let reply = match self.llm.complete(cfg, messages).await {
            Ok(reply) => reply,
            Err(e) => {
                self.report_background_failure("auto_label_completion", &e);
                return;
            }
        };
        let chosen =
            crate::assist::map_label_names(&crate::assist::parse_label_reply(&reply), &labels);
        // Add-only union; skip the write (and the change nudge) when nothing new.
        let mut union = current.clone();
        for id in chosen {
            if !union.contains(&id) {
                union.push(id);
            }
        }
        if union.len() == current.len() {
            return;
        }
        match self.repo.set_note_labels(note_id, &union).await {
            Ok(()) => self.notify_note(note_id).await,
            Err(error) => {
                self.report_background_failure("auto_label_persist", &format!("{error:?}"));
            }
        }
    }
}
