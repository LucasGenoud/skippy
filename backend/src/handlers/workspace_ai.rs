//! The AI a workspace runs on. Every AI feature acting on a workspace's notes
//! resolves through here, whoever triggered it, so all its members get the
//! same AI there:
//!
//! ```text
//! note / chat turn / token call
//!            │ workspace_id
//!            ▼
//! workspaces row ─── switches ◄── a server-pinned toggle wins
//!            │ owner_id
//!            ▼
//! owner's settings ── provider, instructions, rewrite tasks
//! ```

use std::collections::HashMap;

use serde_json::Value;

use crate::AppState;
use crate::assist::{
    LlmSettings, RewriteTask, parse_llm_settings_value, rewrite_tasks, transcript_task,
};
use crate::config::ManagedSettings;
use crate::error::ApiResult;
use crate::llm::LlmConfig;
use crate::models::{AiSwitches, OwnerAiView, RewriteTaskName, WorkspaceAiView, WorkspaceView};
use crate::services::AccountServices;

#[derive(Clone, Copy)]
pub(super) enum AiFeature {
    Labeling,
    Chat,
    Writing,
    Search,
    Transcription,
    ImageText,
}

pub(super) struct WorkspaceAi {
    switches: AiSwitches,
    settings: LlmSettings,
    tasks: Vec<RewriteTask>,
    transcript_task: Option<String>,
    services: AccountServices,
}

impl WorkspaceAi {
    /// The provider `feature` runs on, when the workspace allows it and its
    /// owner has one.
    pub(super) fn config(&self, feature: AiFeature) -> Option<&LlmConfig> {
        self.settings
            .config
            .as_ref()
            .filter(|_| self.allows(feature))
    }

    /// Whether the workspace's switches let `feature` near its notes, whoever
    /// provides the model.
    pub(super) fn allows(&self, feature: AiFeature) -> bool {
        let AiSwitches { enabled, .. } = self.switches;
        match feature {
            AiFeature::Labeling => enabled && self.switches.labeling,
            AiFeature::Chat => enabled && self.switches.chat,
            AiFeature::Writing => enabled && self.switches.writing,
            AiFeature::Search => self.switches.search,
            AiFeature::Transcription => self.switches.transcription,
            AiFeature::ImageText => self.switches.image_text,
        }
    }

    /// The services the owner set up; the server's fill the gaps (see
    /// `workspace_services`).
    pub(super) fn services(&self) -> &AccountServices {
        &self.services
    }

    /// The owner's instructions and behavior choices.
    pub(super) fn settings(&self) -> &LlmSettings {
        &self.settings
    }

    /// The owner's instruction for rewrite task `id`.
    pub(super) fn task_prompt(&self, id: &str) -> Option<&str> {
        self.tasks
            .iter()
            .find(|task| task.id == id)
            .map(|task| task.prompt.as_str())
    }

    /// The owner's instruction for laying out new audio transcripts.
    pub(super) fn transcript_prompt(&self) -> Option<&str> {
        self.task_prompt(self.transcript_task.as_deref()?)
    }
}

/// The AI of `workspace_id`, or None when there is no such workspace.
pub(super) async fn workspace_ai(
    state: &AppState,
    workspace_id: &str,
) -> ApiResult<Option<WorkspaceAi>> {
    let Some(workspace) = state.repo.workspace(workspace_id).await? else {
        return Ok(None);
    };
    let owner = owner_settings(state, &workspace.owner_id).await?;
    Ok(Some(WorkspaceAi {
        switches: effective(&state.managed, workspace.ai),
        settings: parse_llm_settings_value(&owner),
        tasks: rewrite_tasks(&owner),
        transcript_task: transcript_task(&owner),
        services: AccountServices::parse(&owner),
    }))
}

/// Fill in what each view's members need to know about its AI, reading each
/// owner's settings once.
pub(super) async fn resolve_views(
    state: &AppState,
    mut views: Vec<WorkspaceView>,
) -> ApiResult<Vec<WorkspaceView>> {
    let mut owners: HashMap<String, OwnerAiView> = HashMap::new();
    for view in &mut views {
        if !owners.contains_key(&view.owner.id) {
            owners.insert(
                view.owner.id.clone(),
                owner_view(state, &view.owner.id).await?,
            );
        }
        view.ai = WorkspaceAiView {
            switches: effective(&state.managed, view.ai.switches),
            owner: owners[&view.owner.id].clone(),
        };
    }
    Ok(views)
}

/// Which services the owner has, and their task names: everything about an
/// owner's AI that a member's client is shown.
pub(super) async fn owner_view(
    state: &AppState,
    owner_id: &str,
) -> ApiResult<OwnerAiView> {
    let owner = owner_settings(state, owner_id).await?;
    let services = AccountServices::parse(&owner);
    let server_search = state.search.as_ref().is_some_and(|s| s.has_server_model());
    let rewrite_tasks = rewrite_tasks(&owner)
        .into_iter()
        .map(|task| RewriteTaskName {
            id: task.id,
            name: task.name,
        })
        .collect();
    Ok(OwnerAiView {
        provider_ready: parse_llm_settings_value(&owner).config.is_some(),
        search_ready: services.embed.is_some() || server_search,
        transcription_ready: services.transcribe.is_some() || state.transcribe.is_some(),
        image_text_ready: services.ocr.is_some() || state.ocr.is_some(),
        rewrite_tasks,
    })
}

pub(super) async fn owner_settings(state: &AppState, owner_id: &str) -> ApiResult<Value> {
    let doc = state.repo.settings_for_user(owner_id).await?;
    Ok(state.managed.overlay(doc.as_deref()))
}

/// A feature toggle the server pins overrides the owner's switch.
fn effective(managed: &ManagedSettings, stored: AiSwitches) -> AiSwitches {
    let pinned = |key: &str, own: bool| managed.get(key).and_then(Value::as_bool).unwrap_or(own);
    AiSwitches {
        labeling: pinned("llm_labeling", stored.labeling),
        chat: pinned("llm_chat", stored.chat),
        writing: pinned("llm_writing", stored.writing),
        ..stored
    }
}
