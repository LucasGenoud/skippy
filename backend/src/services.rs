//! The outside services an account brings in its settings: speech to text,
//! image text, and embeddings. A workspace uses its owner's, else the one the
//! server has from its environment, else none:
//!
//! ```text
//! workspace ── owner's settings ──► their own service
//!                    │ nothing set
//!                    ▼
//!              server's service (WHISPER_URL, OCR_URL, EMBED_URL)
//! ```
//!
//! The settings keys below are shared with the clients' settings stores.

use std::sync::Arc;

use async_trait::async_trait;
use serde_json::Value;

use crate::ocr::{ImageOcr, TesseractService};
use crate::search::{ApiEmbedder, DEFAULT_EMBED_MODEL, EmbedConfig, EmbedOrigin, TextEmbedder};
use crate::transcribe::{OpenAiTranscriber, Transcriber, WhisperService};

/// A blank picture for testing an image text service.
pub const PROBE_IMAGE: &[u8] = include_bytes!("services/probe.png");

const DEFAULT_OCR_LANGUAGES: &str = "eng";

/// Which speech API an address speaks (see [`crate::transcribe`]).
#[derive(Debug, Clone, PartialEq)]
pub enum TranscribeConfig {
    OpenAi {
        base_url: String,
        api_key: String,
        model: String,
    },
    Whisper {
        base_url: String,
    },
}

#[derive(Debug, Clone, PartialEq)]
pub struct OcrConfig {
    pub base_url: String,
    pub languages: String,
}

/// The services one settings document names.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct AccountServices {
    pub transcribe: Option<TranscribeConfig>,
    pub ocr: Option<OcrConfig>,
    pub embed: Option<EmbedConfig>,
}

/// Every key [`AccountServices::parse`] reads.
const SETTINGS_KEYS: &[&str] = &[
    "transcribe_url",
    "transcribe_type",
    "transcribe_model",
    "transcribe_api_key",
    "ocr_url",
    "ocr_languages",
    "embed_url",
    "embed_model",
    "embed_api_key",
];

/// Copy the service keys `incoming` leaves out from `stored`. A client older
/// than these settings rebuilds the whole document without them; one that
/// knows them clears a service with an empty value.
pub fn keep_unsent(incoming: &mut Value, stored: &Value) {
    let Some(document) = incoming.as_object_mut() else {
        return;
    };
    for key in SETTINGS_KEYS {
        if let Some(value) = stored.get(key)
            && !document.contains_key(*key)
        {
            document.insert((*key).to_string(), value.clone());
        }
    }
}

impl AccountServices {
    pub fn parse(settings: &Value) -> Self {
        let text = |key: &str| {
            settings[key]
                .as_str()
                .map(str::trim)
                .filter(|value| !value.is_empty())
                .map(str::to_owned)
        };
        let transcribe = text("transcribe_url").and_then(|base_url| {
            if settings["transcribe_type"] == "whisper" {
                return Some(TranscribeConfig::Whisper { base_url });
            }
            Some(TranscribeConfig::OpenAi {
                base_url,
                api_key: text("transcribe_api_key").unwrap_or_default(),
                model: text("transcribe_model")?,
            })
        });
        let ocr = text("ocr_url").map(|base_url| OcrConfig {
            base_url,
            languages: text("ocr_languages").unwrap_or_else(|| DEFAULT_OCR_LANGUAGES.to_string()),
        });
        let embed = text("embed_url").map(|base_url| EmbedConfig {
            base_url,
            api_key: text("embed_api_key").unwrap_or_default(),
            model: text("embed_model").unwrap_or_else(|| DEFAULT_EMBED_MODEL.to_string()),
            origin: EmbedOrigin::Account,
        });
        Self {
            transcribe,
            ocr,
            embed,
        }
    }
}

/// Turns a configuration into a client for it. A trait so tests can hand out
/// fakes and see which configuration was used.
#[async_trait]
pub trait ServiceConnector: Send + Sync {
    fn transcriber(&self, config: &TranscribeConfig) -> Arc<dyn Transcriber>;
    fn ocr(&self, config: &OcrConfig) -> Arc<dyn ImageOcr>;
    /// Asks the service for its vector width, so this one can fail.
    async fn embedder(&self, config: &EmbedConfig) -> anyhow::Result<Arc<dyn TextEmbedder>>;
}

pub struct HttpServices;

#[async_trait]
impl ServiceConnector for HttpServices {
    fn transcriber(&self, config: &TranscribeConfig) -> Arc<dyn Transcriber> {
        match config {
            TranscribeConfig::OpenAi {
                base_url,
                api_key,
                model,
            } => {
                let key = Some(api_key.as_str()).filter(|key| !key.is_empty());
                Arc::new(OpenAiTranscriber::for_account(base_url, model, key))
            }
            TranscribeConfig::Whisper { base_url } => {
                Arc::new(WhisperService::for_account(base_url))
            }
        }
    }

    fn ocr(&self, config: &OcrConfig) -> Arc<dyn ImageOcr> {
        Arc::new(TesseractService::for_account(
            &config.base_url,
            &config.languages,
        ))
    }

    async fn embedder(&self, config: &EmbedConfig) -> anyhow::Result<Arc<dyn TextEmbedder>> {
        Ok(Arc::new(ApiEmbedder::connect(config.clone()).await?))
    }
}

/// One second of silence as a WAV file, for testing a speech service.
pub fn probe_clip() -> Vec<u8> {
    const SAMPLE_RATE: u32 = 16_000;
    const BYTES_PER_SAMPLE: u32 = 2;
    const FORMAT_CHUNK_BYTES: u32 = 16;
    const HEADER_BYTES: u32 = 36;
    let data_bytes = SAMPLE_RATE * BYTES_PER_SAMPLE;

    let mut wav = Vec::new();
    wav.extend_from_slice(b"RIFF");
    wav.extend_from_slice(&(HEADER_BYTES + data_bytes).to_le_bytes());
    wav.extend_from_slice(b"WAVEfmt ");
    wav.extend_from_slice(&FORMAT_CHUNK_BYTES.to_le_bytes());
    // PCM, one channel.
    wav.extend_from_slice(&1u16.to_le_bytes());
    wav.extend_from_slice(&1u16.to_le_bytes());
    wav.extend_from_slice(&SAMPLE_RATE.to_le_bytes());
    wav.extend_from_slice(&data_bytes.to_le_bytes());
    wav.extend_from_slice(&(BYTES_PER_SAMPLE as u16).to_le_bytes());
    wav.extend_from_slice(&(BYTES_PER_SAMPLE as u16 * 8).to_le_bytes());
    wav.extend_from_slice(b"data");
    wav.extend_from_slice(&data_bytes.to_le_bytes());
    wav.resize(wav.len() + data_bytes as usize, 0);
    wav
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn a_service_needs_its_address_and_openai_speech_its_model() {
        assert_eq!(
            AccountServices::parse(&json!({})),
            AccountServices::default()
        );
        let parsed = AccountServices::parse(&json!({
            "transcribe_url": "https://x/v1",
            "ocr_url": " http://ocr ",
            "embed_url": "http://e/v1",
        }));
        assert_eq!(parsed.transcribe, None, "no model named");
        assert_eq!(parsed.ocr.unwrap().languages, "eng");
        assert_eq!(parsed.embed.unwrap().model, DEFAULT_EMBED_MODEL);

        let whisper = AccountServices::parse(&json!({
            "transcribe_url": "http://w", "transcribe_type": "whisper",
        }));
        assert_eq!(
            whisper.transcribe,
            Some(TranscribeConfig::Whisper {
                base_url: "http://w".to_string()
            })
        );
    }
}
