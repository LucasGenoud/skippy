//! Audio transcription: recorded clips are sent to a self-hosted speech
//! service. Optional: a workspace uses the service its owner set in their
//! account, else the server's own from the environment, else none (see
//! [`crate::services`]).
//!
//! Two request shapes are spoken:
//!
//! - [`WhisperService`]: `onerahmet/openai-whisper-asr-webservice` and its
//!   `POST /asr`, enabled by `WHISPER_URL`. It decodes with ffmpeg, so browser
//!   `audio/webm;opus` clips work as-is.
//! - [`OpenAiTranscriber`]: `POST {base}/audio/transcriptions`, the
//!   OpenAI-compatible shape served by vLLM (Cohere Transcribe) and hosted
//!   APIs, enabled by `TRANSCRIBE_URL`. With `TRANSCRIBE_IDLE_SLEEP` it
//!   also drives vLLM's sleep mode, so an idle model leaves the GPU.

use std::sync::Arc;
use std::time::Duration;

use async_trait::async_trait;
use serde::Deserialize;

use crate::outbound::HttpAccess;

mod vllm_sleep;

use vllm_sleep::IdleSleep;

/// A long clip can take a while to transcribe; keep the ceiling high.
const TRANSCRIBE_TIMEOUT: Duration = Duration::from_secs(600);

/// How long the startup probe waits before only warning.
const PROBE_TIMEOUT: Duration = Duration::from_secs(5);

/// A transcript is small text; cap so a hostile service cannot stream
/// gigabytes into memory.
const MAX_TRANSCRIPT_BYTES: usize = 1_000_000;

/// Audio bytes -> transcript text. A trait so tests can inject a deterministic
/// fake instead of standing up a Whisper container.
#[async_trait]
pub trait Transcriber: Send + Sync {
    async fn transcribe(&self, audio: Vec<u8>, filename: &str) -> anyhow::Result<String>;
}

/// Talks to a Whisper ASR web service over HTTP.
pub struct WhisperService {
    base_url: String,
    access: HttpAccess,
}

impl WhisperService {
    /// Build the client and probe the service. An unreachable Whisper only
    /// warns: a large model takes minutes to load, and disabling the feature
    /// for the life of the process would outlast that. A clip sent while it
    /// is down fails and can be retried.
    pub async fn connect(url: &str) -> anyhow::Result<Self> {
        let base_url = url.trim_end_matches('/').to_string();
        let client = transcription_client()?;
        probe(&client, &base_url).await;
        Ok(Self {
            base_url,
            access: HttpAccess::Operator(client),
        })
    }

    /// The service an account entered in its settings.
    pub fn for_account(url: &str) -> Self {
        Self {
            base_url: url.trim_end_matches('/').to_string(),
            access: HttpAccess::Account,
        }
    }
}

#[async_trait]
impl Transcriber for WhisperService {
    async fn transcribe(&self, audio: Vec<u8>, filename: &str) -> anyhow::Result<String> {
        let part = reqwest::multipart::Part::bytes(audio)
            .file_name(filename.to_string())
            .mime_str("application/octet-stream")?;
        let form = reqwest::multipart::Form::new().part("audio_file", part);
        // output=txt returns just the transcript as plain text.
        let url = format!(
            "{}/asr?encode=true&task=transcribe&output=txt",
            self.base_url
        );
        let response = self
            .access
            .post(&url)
            .await?
            .timeout(TRANSCRIBE_TIMEOUT)
            .multipart(form)
            .send()
            .await?;
        if !response.status().is_success() {
            return Err(crate::outbound::status_error("transcription", response).await);
        }
        let body = crate::outbound::read_body_capped(response, MAX_TRANSCRIPT_BYTES).await?;
        Ok(String::from_utf8_lossy(&body).trim().to_string())
    }
}

/// Talks to an OpenAI-compatible `audio/transcriptions` endpoint.
pub struct OpenAiTranscriber {
    endpoint: String,
    model: String,
    api_key: Option<String>,
    access: HttpAccess,
    idle_sleep: Option<Arc<IdleSleep>>,
}

/// The `json` response format: just the text.
#[derive(Deserialize)]
struct TranscriptionReply {
    text: String,
}

impl OpenAiTranscriber {
    /// `base_url` includes the API version, like `EMBED_URL`:
    /// `http://cohere:8000/v1`. Unreachable only warns, as for Whisper.
    /// `idle_sleep` puts a vLLM server to sleep after that long without a
    /// clip; `None` leaves the model loaded.
    pub async fn connect(
        base_url: &str,
        model: &str,
        api_key: Option<&str>,
        idle_sleep: Option<Duration>,
    ) -> anyhow::Result<Self> {
        let base_url = base_url.trim_end_matches('/');
        let client = transcription_client()?;
        probe(&client, base_url).await;

        let idle_sleep = match idle_sleep {
            Some(idle) => Some(IdleSleep::start(base_url, idle, client.clone())?),
            None => None,
        };
        Ok(Self {
            endpoint: format!("{base_url}/audio/transcriptions"),
            model: model.to_string(),
            api_key: api_key.map(str::to_string),
            access: HttpAccess::Operator(client),
            idle_sleep,
        })
    }

    /// The service an account entered in its settings. It never drives
    /// vLLM's sleep mode, which belongs to whoever runs the model.
    pub fn for_account(base_url: &str, model: &str, api_key: Option<&str>) -> Self {
        let base_url = base_url.trim_end_matches('/');
        Self {
            endpoint: format!("{base_url}/audio/transcriptions"),
            model: model.to_string(),
            api_key: api_key.map(str::to_string),
            access: HttpAccess::Account,
            idle_sleep: None,
        }
    }

    async fn send(&self, audio: Vec<u8>, filename: &str) -> anyhow::Result<String> {
        let part = reqwest::multipart::Part::bytes(audio)
            .file_name(filename.to_string())
            .mime_str("application/octet-stream")?;
        let form = reqwest::multipart::Form::new()
            .text("model", self.model.clone())
            .text("response_format", "json")
            .part("file", part);

        let mut request = self
            .access
            .post(&self.endpoint)
            .await?
            .timeout(TRANSCRIBE_TIMEOUT)
            .multipart(form);
        if let Some(key) = &self.api_key {
            request = request.bearer_auth(key);
        }
        let response = request.send().await?;
        if !response.status().is_success() {
            return Err(crate::outbound::status_error("transcription", response).await);
        }

        let body = crate::outbound::read_body_capped(response, MAX_TRANSCRIPT_BYTES).await?;
        let reply: TranscriptionReply = serde_json::from_slice(&body)?;
        Ok(reply.text.trim().to_string())
    }
}

#[async_trait]
impl Transcriber for OpenAiTranscriber {
    async fn transcribe(&self, audio: Vec<u8>, filename: &str) -> anyhow::Result<String> {
        let Some(idle_sleep) = &self.idle_sleep else {
            return self.send(audio, filename).await;
        };

        // Counts the clip out when dropped, even if this call is cancelled.
        let _clip = idle_sleep.begin().await;
        self.send(audio, filename).await
    }
}

fn transcription_client() -> anyhow::Result<reqwest::Client> {
    Ok(reqwest::Client::builder()
        .timeout(TRANSCRIBE_TIMEOUT)
        .build()?)
}

/// Warns only; see [`WhisperService::connect`].
async fn probe(client: &reqwest::Client, base_url: &str) {
    let result = client.get(base_url).timeout(PROBE_TIMEOUT).send().await;
    if let Err(e) = result {
        eprintln!("transcription service not reachable yet at {base_url}: {e}");
    }
}
