//! Which speech, image text and embedding service a workspace's notes go to:
//! its owner's, else the server's, and only while the workspace's switches
//! allow it (see [`crate::services`] and [`super::workspace_ai`]).

use std::sync::Arc;

use crate::AppState;
use crate::error::{ApiError, ApiResult};
use crate::ocr::ImageOcr;
use crate::search::{EmbedModel, Indexed};
use crate::services::AccountServices;
use crate::transcribe::Transcriber;

use super::workspace_ai::{AiFeature, WorkspaceAi, workspace_ai};

impl AppState {
    pub(super) async fn transcriber_for(
        &self,
        workspace_id: &str,
    ) -> ApiResult<Option<Arc<dyn Transcriber>>> {
        let Some(ai) = self.allowed(workspace_id, AiFeature::Transcription).await? else {
            return Ok(None);
        };
        Ok(match &ai.services().transcribe {
            Some(config) => Some(self.connector.transcriber(config)),
            None => self.transcribe.clone(),
        })
    }

    pub(super) async fn ocr_for(&self, workspace_id: &str) -> ApiResult<Option<Arc<dyn ImageOcr>>> {
        let Some(ai) = self.allowed(workspace_id, AiFeature::ImageText).await? else {
            return Ok(None);
        };
        Ok(match &ai.services().ocr {
            Some(config) => Some(self.connector.ocr(config)),
            None => self.ocr.clone(),
        })
    }

    /// `None` when the workspace is not searched by meaning; an error when it
    /// is, but its model cannot be reached.
    pub(super) async fn embed_model_for(
        &self,
        workspace_id: &str,
    ) -> anyhow::Result<Option<Arc<EmbedModel>>> {
        let Some(search) = &self.search else {
            return Ok(None);
        };
        let ai = self
            .allowed(workspace_id, AiFeature::Search)
            .await
            .map_err(internal)?;
        let Some(ai) = ai else {
            return Ok(None);
        };
        let own = ai.services().embed.as_ref();
        search.model(own, self.connector.as_ref()).await
    }

    /// Whether the workspace is searched by meaning, reachable or not.
    pub(super) async fn is_searchable(&self, workspace_id: &str) -> ApiResult<bool> {
        let Some(search) = &self.search else {
            return Ok(false);
        };
        let ai = self.allowed(workspace_id, AiFeature::Search).await?;
        Ok(ai.is_some_and(|ai| ai.services().embed.is_some() || search.has_server_model()))
    }

    /// Whether any of these workspaces is. A caller with no notes yet, so no
    /// workspaces here, is judged by their default one.
    pub(super) async fn any_searchable(
        &self,
        user_id: &str,
        workspace_ids: &[String],
    ) -> ApiResult<bool> {
        if workspace_ids.is_empty() {
            let home = super::resolve_workspace(self, user_id, None).await?;
            return self.is_searchable(&home).await;
        }
        for id in workspace_ids {
            if self.is_searchable(id).await? {
                return Ok(true);
            }
        }
        Ok(false)
    }

    async fn allowed(
        &self,
        workspace_id: &str,
        feature: AiFeature,
    ) -> ApiResult<Option<WorkspaceAi>> {
        let ai = workspace_ai(self, workspace_id).await?;
        Ok(ai.filter(|ai| ai.allows(feature)))
    }

    /// Note ids closest to `query` in these workspaces. `None` when none of
    /// them is searched by meaning. Callers recheck access to every hit.
    pub async fn search_notes(
        &self,
        workspace_ids: &[String],
        query: &str,
        limit: usize,
    ) -> anyhow::Result<Option<Vec<(String, f32)>>> {
        let Some(search) = &self.search else {
            return Ok(None);
        };
        let mut targets = Vec::new();
        let mut failure = None;
        for id in workspace_ids {
            match self.embed_model_for(id).await {
                Ok(Some(model)) => targets.push((id.clone(), model)),
                Ok(None) => {}
                Err(error) => failure = Some(error),
            }
        }
        if targets.is_empty() {
            return failure.map_or(Ok(None), Err);
        }
        Ok(Some(search.search(&targets, query, limit).await?))
    }

    /// Embed one note with its workspace's model, or take it out of the index
    /// when the workspace has none.
    pub(super) async fn index_note(&self, note_id: &str) -> anyhow::Result<()> {
        let Some(search) = &self.search else {
            return Ok(());
        };
        let Some(record) = self.repo.note_record(note_id).await.map_err(internal)? else {
            return Ok(());
        };
        let Some(model) = self.embed_model_for(&record.workspace_id).await? else {
            return search.remove_note(note_id).await;
        };
        let ocr_texts = self.note_ocr_text(note_id).await;
        match search.index_note(&record, &ocr_texts, &model).await? {
            Indexed::Done => Ok(()),
            Indexed::OtherModel => self.catch_up_search(&record.workspace_id).await.map(|_| ()),
        }
    }

    /// Bring one workspace's index in line with its settings: empty when it is
    /// not searched by meaning, else holding every note under the current
    /// model. Returns how many notes were queued.
    pub async fn catch_up_search(&self, workspace_id: &str) -> anyhow::Result<usize> {
        let Some(search) = &self.search else {
            return Ok(0);
        };
        let Some(model) = self.embed_model_for(workspace_id).await? else {
            search.remove_workspace(workspace_id).await?;
            return Ok(0);
        };
        search.prepare(workspace_id, &model).await?;
        let indexed = search.indexed_note_ids().await?;
        let ids = self
            .repo
            .note_ids_in_workspace(workspace_id)
            .await
            .map_err(internal)?;
        let mut queued = 0;
        for id in ids.iter().filter(|id| !indexed.contains(*id)) {
            self.index_note_later(id);
            queued += 1;
        }
        Ok(queued)
    }

    /// [`catch_up_search`](Self::catch_up_search) for every workspace, once at
    /// startup. Returns how many notes were queued.
    pub async fn catch_up_all_search(&self) -> usize {
        let ids = match self.repo.workspace_ids().await {
            Ok(ids) => ids,
            Err(error) => {
                self.report_background_failure("search_catch_up", &format!("{error:?}"));
                return 0;
            }
        };
        let mut queued = 0;
        for id in ids {
            match self.catch_up_search(&id).await {
                Ok(count) => queued += count,
                Err(error) => self.report_background_failure("search_catch_up", &error),
            }
        }
        queued
    }

    pub(super) fn catch_up_search_later(&self, workspace_ids: Vec<String>) {
        let state = self.clone();
        tokio::spawn(async move {
            for id in workspace_ids {
                if let Err(error) = state.catch_up_search(&id).await {
                    state.report_background_failure("search_catch_up", &error);
                }
            }
        });
    }

    pub(super) fn ocr_backlog_later(&self, workspace_ids: Vec<String>) {
        let state = self.clone();
        tokio::spawn(async move {
            let mut left = crate::OCR_BACKLOG_LIMIT;
            for id in workspace_ids {
                let queued = state.workspace_ocr_backlog(&id, left).await;
                left = left.saturating_sub(queued as u32);
            }
        });
    }

    /// An account's services changed from `before` to `after`: put its
    /// workspaces' notes and pictures through the new ones.
    pub(super) async fn services_changed(
        &self,
        owner_id: &str,
        before: &AccountServices,
        after: &AccountServices,
    ) -> ApiResult<()> {
        if before.embed == after.embed && before.ocr == after.ocr {
            return Ok(());
        }
        let owned = self.repo.owned_workspace_ids(owner_id).await?;
        if before.embed != after.embed {
            if let (Some(search), Some(old)) = (&self.search, &before.embed) {
                search.forget(old);
            }
            self.catch_up_search_later(owned.clone());
        }
        if before.ocr != after.ocr {
            self.ocr_backlog_later(owned);
        }
        Ok(())
    }
}

fn internal(error: impl Into<ApiError>) -> anyhow::Error {
    anyhow::anyhow!("{:?}", error.into())
}
