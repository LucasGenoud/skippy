//! Audio transcription: recorded clips are sent to a self-hosted speech
//! service. Optional and enabled the same way as [`crate::search`]: set a URL
//! and the feature turns on; leave it unset and it stays off, gracefully,
//! without affecting the rest of the app.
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
    client: reqwest::Client,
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
        Ok(Self { base_url, client })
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
            .client
            .post(&url)
            .multipart(form)
            .send()
            .await?
            .error_for_status()?;
        let body = crate::outbound::read_body_capped(response, MAX_TRANSCRIPT_BYTES).await?;
        Ok(String::from_utf8_lossy(&body).trim().to_string())
    }
}

/// Talks to an OpenAI-compatible `audio/transcriptions` endpoint.
pub struct OpenAiTranscriber {
    endpoint: String,
    model: String,
    api_key: Option<String>,
    client: reqwest::Client,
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
            client,
            idle_sleep,
        })
    }

    async fn send(&self, audio: Vec<u8>, filename: &str) -> anyhow::Result<String> {
        let part = reqwest::multipart::Part::bytes(audio)
            .file_name(filename.to_string())
            .mime_str("application/octet-stream")?;
        let form = reqwest::multipart::Form::new()
            .text("model", self.model.clone())
            .text("response_format", "json")
            .part("file", part);

        let mut request = self.client.post(&self.endpoint).multipart(form);
        if let Some(key) = &self.api_key {
            request = request.bearer_auth(key);
        }
        let response = request.send().await?.error_for_status()?;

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

        idle_sleep.begin().await;
        let result = self.send(audio, filename).await;
        idle_sleep.end().await;
        result
    }
}

/// vLLM sleep mode, driven from here because vLLM has no idle timeout.
///
/// ```text
///  clip ──> wake_up (if asleep) ──> transcribe ──> idle timer
///                                                     │ no clip for `idle`
///                                                     v
///                                              sleep?level=1
/// ```
///
/// Level 1 moves the weights to CPU memory and drops the cache, so waking
/// is a copy back rather than a reload. The endpoints sit at the server
/// root, beside `/v1`, and need vLLM's `--enable-sleep-mode` and
/// `VLLM_SERVER_DEV_MODE=1`.
struct IdleSleep {
    idle: Duration,
    sleep_url: reqwest::Url,
    wake_url: reqwest::Url,
    client: reqwest::Client,
    // Held across the wake and sleep calls, so a clip arriving mid-sleep
    // waits and then wakes the server rather than racing it.
    state: tokio::sync::Mutex<SleepState>,
}

#[derive(Default)]
struct SleepState {
    in_flight: usize,
    // Bumped by every clip, so a timer armed before it knows it is stale.
    generation: u64,
    asleep: bool,
}

impl IdleSleep {
    /// Arms the first timer at once, so a model nobody uses leaves the GPU
    /// too.
    fn start(base_url: &str, idle: Duration, client: reqwest::Client) -> anyhow::Result<Arc<Self>> {
        let base = reqwest::Url::parse(base_url)?;
        let this = Arc::new(Self {
            idle,
            sleep_url: base.join("/sleep?level=1")?,
            wake_url: base.join("/wake_up")?,
            client,
            state: tokio::sync::Mutex::default(),
        });
        this.arm(0);
        Ok(this)
    }

    /// A failed wake only warns: the clip then fails on its own and can be
    /// retried, and the next one tries to wake the server again.
    async fn begin(&self) {
        let mut state = self.state.lock().await;
        state.in_flight += 1;
        state.generation += 1;
        if !state.asleep {
            return;
        }

        match self.post(&self.wake_url).await {
            Ok(()) => state.asleep = false,
            Err(e) => eprintln!("transcription: could not wake the model: {e:#}"),
        }
    }

    async fn end(self: &Arc<Self>) {
        let mut state = self.state.lock().await;
        state.in_flight -= 1;
        if state.in_flight == 0 {
            self.arm(state.generation);
        }
    }

    fn arm(self: &Arc<Self>, generation: u64) {
        let this = self.clone();
        tokio::spawn(async move {
            tokio::time::sleep(this.idle).await;
            this.sleep_if_idle(generation).await;
        });
    }

    /// A failed sleep re-arms: at startup vLLM may still be loading.
    async fn sleep_if_idle(self: &Arc<Self>, generation: u64) {
        let mut state = self.state.lock().await;
        let stale = state.generation != generation;
        if stale || state.asleep || state.in_flight > 0 {
            return;
        }

        match self.post(&self.sleep_url).await {
            Ok(()) => state.asleep = true,
            Err(e) => {
                eprintln!("transcription: could not put the model to sleep: {e:#}");
                self.arm(generation);
            }
        }
    }

    async fn post(&self, url: &reqwest::Url) -> anyhow::Result<()> {
        self.client
            .post(url.clone())
            .send()
            .await?
            .error_for_status()?;
        Ok(())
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
