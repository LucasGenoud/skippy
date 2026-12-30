//! LLM access over any OpenAI-compatible chat-completions API (OpenAI itself,
//! Ollama's `/v1` endpoints, LM Studio, vLLM, ...). Unlike [`crate::search`]
//! and [`crate::transcribe`] this is not a server-wide optional service:
//! every user brings their own endpoint/key/model, stored in their settings
//! document and parsed per call by [`crate::assist::parse_llm_settings`].
//!
//! The HTTP client itself is always present on `AppState`; a user without a
//! configured endpoint simply never reaches it.

use std::collections::VecDeque;
use std::time::Duration;

use async_trait::async_trait;
use futures::StreamExt;
use futures::stream::BoxStream;
use serde::Serialize;

/// Per-call connection details, parsed from the requesting user's settings.
#[derive(Debug, Clone, PartialEq)]
pub struct LlmConfig {
    /// Base URL including the version prefix, e.g. `https://api.openai.com/v1`
    /// or `http://localhost:11434/v1`.
    pub base_url: String,
    /// May be empty (Ollama); the Authorization header is omitted then.
    pub api_key: String,
    pub model: String,
}

/// One message in an OpenAI-style conversation.
#[derive(Debug, Clone, Serialize)]
pub struct ChatMessage {
    pub role: &'static str,
    pub content: String,
}

impl ChatMessage {
    pub fn system(content: impl Into<String>) -> Self {
        Self {
            role: "system",
            content: content.into(),
        }
    }
    pub fn user(content: impl Into<String>) -> Self {
        Self {
            role: "user",
            content: content.into(),
        }
    }
    pub fn assistant(content: impl Into<String>) -> Self {
        Self {
            role: "assistant",
            content: content.into(),
        }
    }
}

/// Streamed completion: each item is a content delta.
pub type TokenStream = BoxStream<'static, anyhow::Result<String>>;

/// Chat-completions access. A trait so tests can inject a deterministic fake
/// instead of standing up a model server.
#[async_trait]
pub trait Llm: Send + Sync {
    /// One-shot completion (auto-labeling, connection test).
    async fn complete(&self, cfg: &LlmConfig, messages: Vec<ChatMessage>)
    -> anyhow::Result<String>;
    /// Streaming completion; yields content deltas (notes chat).
    async fn stream(
        &self,
        cfg: &LlmConfig,
        messages: Vec<ChatMessage>,
    ) -> anyhow::Result<TokenStream>;
    /// A whole reply however long the model writes, for callers that bound the
    /// time themselves. It is streamed, so neither the one-shot limit nor an
    /// idle proxy in front of the provider cuts it off.
    async fn complete_long(
        &self,
        cfg: &LlmConfig,
        messages: Vec<ChatMessage>,
    ) -> anyhow::Result<String> {
        let mut deltas = self.stream(cfg, messages).await?;
        let mut reply = String::new();
        while let Some(delta) = deltas.next().await {
            reply.push_str(&delta?);
            if reply.len() > MAX_COMPLETION_RESPONSE_BYTES {
                anyhow::bail!("llm reply exceeded {MAX_COMPLETION_RESPONSE_BYTES} bytes");
            }
        }
        Ok(reply)
    }
}

/// Talks to an OpenAI-compatible `POST {base}/chat/completions`.
#[derive(Default)]
pub struct OpenAiCompatLlm {
    /// The operator's `LLM_BASE_URL`, if pinned. No user chose it, so it may
    /// be on the private network without `ALLOW_PRIVATE_USER_ENDPOINTS`.
    operator_base_url: Option<String>,
}

impl OpenAiCompatLlm {
    pub fn new(managed: &crate::config::ManagedSettings) -> Self {
        Self {
            operator_base_url: managed.text("llm_base_url").map(trim_base_url),
        }
    }

    /// A user's endpoint may be private only with the opt-in; the operator's
    /// own always may.
    fn allow_private(&self, cfg: &LlmConfig) -> bool {
        if crate::outbound::allow_private_user_endpoints() {
            return true;
        }
        self.operator_base_url.as_deref() == Some(trim_base_url(&cfg.base_url).as_str())
    }

    async fn request(
        &self,
        cfg: &LlmConfig,
        messages: &[ChatMessage],
        stream: bool,
    ) -> anyhow::Result<reqwest::RequestBuilder> {
        let url = format!("{}/chat/completions", cfg.base_url.trim_end_matches('/'));
        let target = crate::outbound::resolve_http_url(&url, self.allow_private(cfg)).await?;
        // A fresh, DNS-pinned client prevents rebinding between validation and
        // connect. There is no global timeout because streaming chats can be
        // long-lived; callers bound non-streaming or idle time separately.
        let client = target
            .client_builder()
            .connect_timeout(crate::outbound::CONNECT_TIMEOUT)
            .build()?;
        let mut req = client.post(target.url).json(&serde_json::json!({
            "model": cfg.model,
            "messages": messages,
            "stream": stream,
        }));
        if !cfg.api_key.is_empty() {
            req = req.bearer_auth(&cfg.api_key);
        }
        Ok(req)
    }
}

/// `http://x/v1/` and `http://x/v1` name the same endpoint.
fn trim_base_url(url: &str) -> String {
    url.trim().trim_end_matches('/').to_string()
}

const MAX_COMPLETION_RESPONSE_BYTES: usize = 4 * 1024 * 1024;
const MAX_SSE_BUFFER_BYTES: usize = 1024 * 1024;

#[async_trait]
impl Llm for OpenAiCompatLlm {
    async fn complete(
        &self,
        cfg: &LlmConfig,
        messages: Vec<ChatMessage>,
    ) -> anyhow::Result<String> {
        let response = self
            .request(cfg, &messages, false)
            .await?
            .timeout(Duration::from_secs(30))
            .send()
            .await?;
        if !response.status().is_success() {
            return Err(crate::outbound::status_error("llm", response).await);
        }
        let body =
            crate::outbound::read_body_capped(response, MAX_COMPLETION_RESPONSE_BYTES).await?;
        let value: serde_json::Value = serde_json::from_slice(&body)?;
        value["choices"][0]["message"]["content"]
            .as_str()
            .map(ToString::to_string)
            .ok_or_else(|| anyhow::anyhow!("llm response had no message content"))
    }

    async fn stream(
        &self,
        cfg: &LlmConfig,
        messages: Vec<ChatMessage>,
    ) -> anyhow::Result<TokenStream> {
        let response = self.request(cfg, &messages, true).await?.send().await?;
        if !response.status().is_success() {
            return Err(crate::outbound::status_error("llm", response).await);
        }
        // State: (byte stream, line buffer, deltas not yet yielded, saw [DONE]).
        let state = (
            response.bytes_stream(),
            String::new(),
            VecDeque::new(),
            false,
        );
        let stream = futures::stream::try_unfold(
            state,
            |(mut bytes, mut buf, mut pending, mut done)| async move {
                loop {
                    if let Some(delta) = pending.pop_front() {
                        return Ok(Some((delta, (bytes, buf, pending, done))));
                    }
                    if done {
                        return Ok(None);
                    }
                    match bytes.next().await {
                        Some(chunk) => {
                            buf.push_str(&String::from_utf8_lossy(&chunk?));
                            if buf.len() > MAX_SSE_BUFFER_BYTES {
                                return Err(anyhow::anyhow!(
                                    "llm stream frame exceeded {MAX_SSE_BUFFER_BYTES} bytes"
                                ));
                            }
                            let (deltas, finished) = drain_sse_deltas(&mut buf);
                            pending.extend(deltas);
                            done = finished;
                        }
                        // Stream ended without [DONE]; treat as complete.
                        None => return Ok(None),
                    }
                }
            },
        );
        Ok(stream.boxed())
    }
}

/// Drain complete SSE lines from the front of `buf` (a trailing partial line
/// stays buffered), returning the extracted content deltas and whether the
/// `[DONE]` sentinel was seen. Comment/`event:` lines, role-only first deltas,
/// finish chunks, and unparseable keep-alive lines are all skipped rather than
/// treated as errors, providers differ in what they pepper into the stream.
pub fn drain_sse_deltas(buf: &mut String) -> (Vec<String>, bool) {
    let mut deltas = Vec::new();
    let mut done = false;
    while let Some(newline) = buf.find('\n') {
        let line: String = buf.drain(..=newline).collect();
        let line = line.trim_end_matches(['\n', '\r']);
        let Some(payload) = line.strip_prefix("data:") else {
            continue;
        };
        let payload = payload.trim_start();
        if payload == "[DONE]" {
            done = true;
            continue;
        }
        let Ok(value) = serde_json::from_str::<serde_json::Value>(payload) else {
            continue;
        };
        if let Some(content) = value["choices"][0]["delta"]["content"].as_str()
            && !content.is_empty()
        {
            deltas.push(content.to_string());
        }
    }
    (deltas, done)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::ManagedSettings;
    use tokio::io::{AsyncReadExt, AsyncWriteExt};

    /// Whether `request` holds its headers and the body they announce.
    fn request_complete(request: &[u8]) -> bool {
        let text = String::from_utf8_lossy(request);
        let Some((head, body)) = text.split_once("\r\n\r\n") else {
            return false;
        };
        let length = head
            .lines()
            .filter_map(|line| line.split_once(':'))
            .find(|(name, _)| name.eq_ignore_ascii_case("content-length"))
            .and_then(|(_, value)| value.trim().parse::<usize>().ok())
            .unwrap_or(0);
        body.len() >= length
    }

    /// A one-request completion API on loopback, a private address.
    async fn fake_completion_api() -> String {
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let base = format!("http://{}/v1", listener.local_addr().unwrap());
        tokio::spawn(async move {
            let (mut socket, _) = listener.accept().await.unwrap();
            let mut request = Vec::new();
            let mut chunk = [0u8; 4096];
            while !request_complete(&request) {
                let read = socket.read(&mut chunk).await.unwrap();
                if read == 0 {
                    return;
                }
                request.extend_from_slice(&chunk[..read]);
            }
            let body = r#"{"choices":[{"message":{"content":"OK"}}]}"#;
            let reply = format!(
                "HTTP/1.1 200 OK\r\ncontent-type: application/json\r\n\
                 content-length: {}\r\nconnection: close\r\n\r\n{body}",
                body.len()
            );
            socket.write_all(reply.as_bytes()).await.unwrap();
        });
        base
    }

    fn config(base_url: &str) -> LlmConfig {
        LlmConfig {
            base_url: base_url.to_string(),
            api_key: String::new(),
            model: "m".to_string(),
        }
    }

    #[tokio::test]
    async fn reaches_the_operators_private_endpoint() {
        let base = fake_completion_api().await;
        let managed =
            ManagedSettings::from_lookup(|key| (key == "LLM_BASE_URL").then(|| base.clone()));

        let reply = OpenAiCompatLlm::new(&managed)
            .complete(&config(&base), vec![ChatMessage::user("hi")])
            .await
            .expect("the operator chose this endpoint");
        assert_eq!(reply, "OK");
    }

    #[tokio::test]
    async fn refuses_a_users_private_endpoint() {
        let managed = ManagedSettings::from_lookup(|key| {
            (key == "LLM_BASE_URL").then(|| "https://api.example.test/v1".to_string())
        });

        let error = OpenAiCompatLlm::new(&managed)
            .complete(
                &config("http://127.0.0.1:9/v1"),
                vec![ChatMessage::user("hi")],
            )
            .await
            .expect_err("a private address the operator did not choose");
        assert!(
            format!("{error:#}").contains("does not allow private addresses"),
            "{error:#}"
        );
    }

    fn delta_line(text: &str) -> String {
        format!(
            "data: {}\n",
            serde_json::json!({"choices": [{"delta": {"content": text}}]})
        )
    }

    #[test]
    fn extracts_deltas_and_done() {
        let mut buf = format!("{}{}data: [DONE]\n", delta_line("Hel"), delta_line("lo"));
        let (deltas, done) = drain_sse_deltas(&mut buf);
        assert_eq!(deltas, vec!["Hel", "lo"]);
        assert!(done);
        assert!(buf.is_empty());
    }

    #[test]
    fn keeps_partial_line_buffered() {
        let full = delta_line("split");
        let (head, tail) = full.split_at(20);
        let mut buf = head.to_string();
        let (deltas, done) = drain_sse_deltas(&mut buf);
        assert!(deltas.is_empty());
        assert!(!done);
        buf.push_str(tail);
        let (deltas, _) = drain_sse_deltas(&mut buf);
        assert_eq!(deltas, vec!["split"]);
    }

    #[test]
    fn skips_role_only_and_finish_chunks() {
        let mut buf = concat!(
            "data: {\"choices\":[{\"delta\":{\"role\":\"assistant\"}}]}\n",
            "data: {\"choices\":[{\"delta\":{\"content\":\"hi\"}}]}\n",
            "data: {\"choices\":[{\"delta\":{},\"finish_reason\":\"stop\"}]}\n",
        )
        .to_string();
        let (deltas, done) = drain_sse_deltas(&mut buf);
        assert_eq!(deltas, vec!["hi"]);
        assert!(!done);
    }

    #[test]
    fn skips_comments_events_and_garbage() {
        let mut buf = concat!(
            ": keep-alive\n",
            "event: message\n",
            "data: not json at all\n",
            "\r\n",
            "data: {\"choices\":[{\"delta\":{\"content\":\"ok\"}}]}\r\n",
        )
        .to_string();
        let (deltas, done) = drain_sse_deltas(&mut buf);
        assert_eq!(deltas, vec!["ok"]);
        assert!(!done);
    }
}
