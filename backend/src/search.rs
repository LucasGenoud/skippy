//! Semantic search: notes are embedded by an external OpenAI-compatible
//! embeddings API (Ollama, OpenAI, LM Studio, ...) and indexed in a vector
//! store. Nothing about the model runs in this process, the server holds no
//! weights, so its memory footprint stays flat regardless of model size.
//!
//! The SQLite backend keeps one sqlite-vec collection per workspace and one
//! vector per note. Workspace ownership is therefore the physical index
//! boundary as well as the relational boundary. Authorization is still
//! rechecked against the repository before any result is returned.
//!
//! Each workspace is embedded by one model, its owner's or else the server's,
//! so collections of different models and widths sit side by side.

use std::collections::{HashMap, HashSet};
use std::sync::{Arc, Mutex, Once};
use std::time::{Duration, Instant};

use async_trait::async_trait;
use sha2::{Digest, Sha256};
use sqlx::Row;
use sqlx::sqlite::{SqliteConnectOptions, SqlitePoolOptions};

use crate::models::NoteRecord;
use crate::outbound::HttpAccess;
use crate::services::ServiceConnector;

// ---------------------------------------------------------------------------
// Embeddings

/// Text -> vector. A trait so tests can inject a deterministic fake instead of
/// standing up an embeddings server.
#[async_trait]
pub trait TextEmbedder: Send + Sync {
    async fn embed(&self, texts: Vec<String>) -> anyhow::Result<Vec<Vec<f32>>>;
    /// Human-readable model identifier, shown in the search-index diagnostics.
    fn model_name(&self) -> &str;
    /// Output vector dimensionality.
    fn dims(&self) -> usize;
}

/// How long a single embeddings request may take. Generous: a cold Ollama
/// loads the model on the first call, which can take a while.
const EMBED_TIMEOUT: Duration = Duration::from_secs(60);

/// Who chose the embeddings address, which decides what it may reach.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum EmbedOrigin {
    Server,
    Account,
}

/// The model used when none is named: `ollama pull bge-m3` fits a
/// self-hosted Ollama.
pub const DEFAULT_EMBED_MODEL: &str = "bge-m3";

/// Where to reach an embeddings API.
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub struct EmbedConfig {
    /// Base URL including the version prefix, e.g. `http://ollama:11434/v1`.
    pub base_url: String,
    /// May be empty (Ollama); the Authorization header is omitted then.
    pub api_key: String,
    pub model: String,
    pub origin: EmbedOrigin,
}

impl EmbedConfig {
    /// The server's own, from `EMBED_*`. `None` (no URL set) leaves search to
    /// the accounts that bring their own.
    pub fn from_env() -> Option<Self> {
        let base_url = non_empty_env("EMBED_URL")?;
        Some(Self {
            base_url,
            api_key: non_empty_env("EMBED_API_KEY").unwrap_or_default(),
            model: non_empty_env("EMBED_MODEL").unwrap_or_else(|| DEFAULT_EMBED_MODEL.to_string()),
            origin: EmbedOrigin::Server,
        })
    }
}

fn non_empty_env(key: &str) -> Option<String> {
    std::env::var(key)
        .ok()
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty())
}

/// Embeddings over `POST {base}/embeddings`, the OpenAI-compatible shape that
/// Ollama, OpenAI, LM Studio and vLLM all speak.
///
/// The vector width is discovered once by embedding a probe string rather
/// than hardcoded, because it is a property of whichever model is named. That
/// probe doubles as the reachability check.
pub struct ApiEmbedder {
    access: HttpAccess,
    config: EmbedConfig,
    dims: usize,
}

impl ApiEmbedder {
    /// Probe the endpoint and capture the model's vector width. Any failure
    /// here (unreachable, bad key, unknown model) is the caller's to retry.
    pub async fn connect(config: EmbedConfig) -> anyhow::Result<Self> {
        let access = match config.origin {
            EmbedOrigin::Server => HttpAccess::Operator(
                reqwest::Client::builder()
                    .connect_timeout(crate::outbound::CONNECT_TIMEOUT)
                    .build()?,
            ),
            EmbedOrigin::Account => HttpAccess::Account,
        };
        // dims is unknown until the probe answers; it is only read after.
        let mut embedder = Self {
            access,
            config,
            dims: 0,
        };
        let probe = embedder.embed(vec!["probe".to_string()]).await?;
        embedder.dims = probe
            .first()
            .map(Vec::len)
            .filter(|d| *d > 0)
            .ok_or_else(|| anyhow::anyhow!("embeddings endpoint returned no vector"))?;
        Ok(embedder)
    }
}

#[async_trait]
impl TextEmbedder for ApiEmbedder {
    async fn embed(&self, texts: Vec<String>) -> anyhow::Result<Vec<Vec<f32>>> {
        let url = format!("{}/embeddings", self.config.base_url.trim_end_matches('/'));
        let mut req = self
            .access
            .post(&url)
            .await?
            .timeout(EMBED_TIMEOUT)
            .json(&serde_json::json!({ "model": self.config.model, "input": texts }));
        if !self.config.api_key.is_empty() {
            req = req.bearer_auth(&self.config.api_key);
        }
        let response = req.send().await?;
        if !response.status().is_success() {
            return Err(crate::outbound::status_error("embeddings endpoint", response).await);
        }
        // A batch of vectors is small; the cap stops a hostile service
        // streaming unbounded JSON into memory.
        let body = crate::outbound::read_body_capped(response, 8_000_000).await?;
        parse_embeddings(&serde_json::from_slice(&body)?)
    }

    fn model_name(&self) -> &str {
        &self.config.model
    }

    fn dims(&self) -> usize {
        self.dims
    }
}

/// Pull the vectors out of an OpenAI-shaped embeddings response:
/// `{"data": [{"embedding": [...]}, ...]}`, ordered as the inputs were.
fn parse_embeddings(body: &serde_json::Value) -> anyhow::Result<Vec<Vec<f32>>> {
    let data = body["data"]
        .as_array()
        .ok_or_else(|| anyhow::anyhow!("embeddings response has no 'data' array"))?;
    data.iter()
        .map(|entry| {
            entry["embedding"]
                .as_array()
                .map(|v| {
                    v.iter()
                        .filter_map(|n| n.as_f64().map(|f| f as f32))
                        .collect::<Vec<_>>()
                })
                .filter(|v: &Vec<f32>| !v.is_empty())
                .ok_or_else(|| anyhow::anyhow!("embeddings response entry has no 'embedding'"))
        })
        .collect()
}

/// Register sqlite-vec for every SQLite connection opened by this process.
/// Idempotent (guarded by `Once`); must run before the pool below is created.
pub fn register_sqlite_vec() {
    static REGISTER: Once = Once::new();
    REGISTER.call_once(|| unsafe {
        libsqlite3_sys::sqlite3_auto_extension(Some(std::mem::transmute::<
            *const (),
            unsafe extern "C" fn(
                *mut libsqlite3_sys::sqlite3,
                *mut *mut std::os::raw::c_char,
                *const libsqlite3_sys::sqlite3_api_routines,
            ) -> std::os::raw::c_int,
        >(
            sqlite_vec::sqlite3_vec_init as *const ()
        )));
    });
}

pub struct SqliteVectorIndex {
    pool: sqlx::SqlitePool,
    write_lock: tokio::sync::Mutex<()>,
}

impl SqliteVectorIndex {
    pub async fn connect(path: &str) -> anyhow::Result<Self> {
        register_sqlite_vec();
        let options = SqliteConnectOptions::new()
            .filename(path)
            .create_if_missing(true);
        let pool = SqlitePoolOptions::new()
            .max_connections(if path == ":memory:" { 1 } else { 3 })
            .connect_with(options)
            .await?;
        sqlx::raw_sql(
            "CREATE TABLE IF NOT EXISTS workspace_vec_collections (
                 workspace_id TEXT PRIMARY KEY,
                 table_name TEXT NOT NULL UNIQUE,
                 signature TEXT NOT NULL DEFAULT ''
             ) STRICT;
             CREATE TABLE IF NOT EXISTS note_vec_locations (
                 note_id TEXT PRIMARY KEY,
                 workspace_id TEXT NOT NULL
             ) STRICT",
        )
        .execute(&pool)
        .await?;
        Self::adopt_shared_signature(&pool).await?;
        Ok(Self {
            pool,
            write_lock: tokio::sync::Mutex::new(()),
        })
    }

    /// One model used to embed the whole server, its signature in `vec_meta`.
    /// Hand that signature to each collection, so an upgrade re-embeds nothing.
    async fn adopt_shared_signature(pool: &sqlx::SqlitePool) -> anyhow::Result<()> {
        let mut tx = pool.begin().await?;
        let has_signature: i64 = sqlx::query_scalar(
            "SELECT COUNT(*) FROM pragma_table_info('workspace_vec_collections')
             WHERE name = 'signature'",
        )
        .fetch_one(&mut *tx)
        .await?;
        if has_signature == 0 {
            sqlx::query(
                "ALTER TABLE workspace_vec_collections
                 ADD COLUMN signature TEXT NOT NULL DEFAULT ''",
            )
            .execute(&mut *tx)
            .await?;
        }

        let shared: i64 = sqlx::query_scalar(
            "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name = 'vec_meta'",
        )
        .fetch_one(&mut *tx)
        .await?;
        if shared > 0 {
            sqlx::raw_sql(
                "UPDATE workspace_vec_collections
                 SET signature = COALESCE((SELECT signature FROM vec_meta WHERE id = 0), '')
                 WHERE signature = '';
                 DROP TABLE vec_meta",
            )
            .execute(&mut *tx)
            .await?;
        }
        tx.commit().await?;
        Ok(())
    }

    fn table_name(workspace_id: &str) -> String {
        format!(
            "note_vec_{}",
            hex::encode(Sha256::digest(workspace_id.as_bytes()))
        )
    }

    /// The workspace's collection for vectors of `model`, created when it has
    /// none; `None` when the one it has belongs to another model.
    async fn ensure_collection(
        &self,
        workspace_id: &str,
        model: &EmbedModel,
    ) -> anyhow::Result<Option<String>> {
        if let Some(table_name) = self.collection(workspace_id).await? {
            let current = self.signature(workspace_id).await?;
            return Ok((current.as_deref() == Some(&model.signature)).then_some(table_name));
        }
        let table_name = Self::table_name(workspace_id);
        let dims = model.embedder.dims();
        sqlx::raw_sql(sqlx::AssertSqlSafe(format!(
            "CREATE VIRTUAL TABLE IF NOT EXISTS {table_name} USING vec0(
                 note_id TEXT,
                 embedding FLOAT[{dims}] distance_metric=cosine
             )"
        )))
        .execute(&self.pool)
        .await?;
        sqlx::query(
            "INSERT INTO workspace_vec_collections (workspace_id, table_name, signature)
             VALUES (?, ?, ?)",
        )
        .bind(workspace_id)
        .bind(&table_name)
        .bind(&model.signature)
        .execute(&self.pool)
        .await?;
        Ok(Some(table_name))
    }

    async fn signature(&self, workspace_id: &str) -> anyhow::Result<Option<String>> {
        Ok(sqlx::query_scalar(
            "SELECT signature FROM workspace_vec_collections WHERE workspace_id = ?",
        )
        .bind(workspace_id)
        .fetch_optional(&self.pool)
        .await?)
    }

    async fn collection(&self, workspace_id: &str) -> anyhow::Result<Option<String>> {
        let stored: Option<String> = sqlx::query_scalar(
            "SELECT table_name FROM workspace_vec_collections WHERE workspace_id = ?",
        )
        .bind(workspace_id)
        .fetch_optional(&self.pool)
        .await?;
        match stored {
            Some(table_name) if table_name == Self::table_name(workspace_id) => {
                Ok(Some(table_name))
            }
            Some(_) => anyhow::bail!("invalid vector collection metadata for workspace"),
            None => Ok(None),
        }
    }
}

/// sqlite-vec's compact vector format: little-endian f32s.
fn vector_to_blob(vector: &[f32]) -> Vec<u8> {
    vector.iter().flat_map(|v| v.to_le_bytes()).collect()
}

impl SqliteVectorIndex {
    async fn upsert(
        &self,
        note_id: &str,
        workspace_id: &str,
        vector: Vec<f32>,
        model: &EmbedModel,
    ) -> anyhow::Result<Indexed> {
        let _write = self.write_lock.lock().await;
        let Some(table_name) = self.ensure_collection(workspace_id, model).await? else {
            return Ok(Indexed::OtherModel);
        };
        let previous_workspace: Option<String> =
            sqlx::query_scalar("SELECT workspace_id FROM note_vec_locations WHERE note_id = ?")
                .bind(note_id)
                .fetch_optional(&self.pool)
                .await?;
        let previous_table = match previous_workspace.as_deref() {
            Some(previous) if previous != workspace_id => self.collection(previous).await?,
            _ => None,
        };
        let mut tx = self.pool.begin().await?;
        if let Some(previous_table) = previous_table {
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "DELETE FROM {previous_table} WHERE note_id = ?"
            )))
            .bind(note_id)
            .execute(&mut *tx)
            .await?;
        }
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM {table_name} WHERE note_id = ?"
        )))
        .bind(note_id)
        .execute(&mut *tx)
        .await?;
        let blob = vector_to_blob(&vector);
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "INSERT INTO {table_name} (note_id, embedding) VALUES (?, ?)"
        )))
        .bind(note_id)
        .bind(&blob)
        .execute(&mut *tx)
        .await?;
        sqlx::query(
            "INSERT INTO note_vec_locations (note_id, workspace_id) VALUES (?, ?)
             ON CONFLICT(note_id) DO UPDATE SET workspace_id = excluded.workspace_id",
        )
        .bind(note_id)
        .bind(workspace_id)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(Indexed::Done)
    }

    async fn remove(&self, note_id: &str) -> anyhow::Result<()> {
        let _write = self.write_lock.lock().await;
        let workspace_id: Option<String> =
            sqlx::query_scalar("SELECT workspace_id FROM note_vec_locations WHERE note_id = ?")
                .bind(note_id)
                .fetch_optional(&self.pool)
                .await?;
        if let Some(workspace_id) = workspace_id
            && let Some(table_name) = self.collection(&workspace_id).await?
        {
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "DELETE FROM {table_name} WHERE note_id = ?"
            )))
            .bind(note_id)
            .execute(&self.pool)
            .await?;
        }
        sqlx::query("DELETE FROM note_vec_locations WHERE note_id = ?")
            .bind(note_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    async fn remove_workspace(&self, workspace_id: &str) -> anyhow::Result<()> {
        let _write = self.write_lock.lock().await;
        self.drop_collection(workspace_id).await
    }

    /// Empty the workspace's collection if another model filled it.
    async fn prepare(&self, workspace_id: &str, model: &EmbedModel) -> anyhow::Result<()> {
        let _write = self.write_lock.lock().await;
        match self.signature(workspace_id).await? {
            Some(current) if current != model.signature => self.drop_collection(workspace_id).await,
            _ => Ok(()),
        }
    }

    /// Callers hold `write_lock`.
    async fn drop_collection(&self, workspace_id: &str) -> anyhow::Result<()> {
        if let Some(table_name) = self.collection(workspace_id).await? {
            sqlx::raw_sql(sqlx::AssertSqlSafe(format!(
                "DROP TABLE IF EXISTS {table_name}"
            )))
            .execute(&self.pool)
            .await?;
        }
        sqlx::query("DELETE FROM note_vec_locations WHERE workspace_id = ?")
            .bind(workspace_id)
            .execute(&self.pool)
            .await?;
        sqlx::query("DELETE FROM workspace_vec_collections WHERE workspace_id = ?")
            .bind(workspace_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    async fn indexed_note_ids(&self) -> anyhow::Result<HashSet<String>> {
        let rows = sqlx::query("SELECT note_id FROM note_vec_locations")
            .fetch_all(&self.pool)
            .await?;
        Ok(rows
            .iter()
            .map(|row| row.get::<String, _>("note_id"))
            .collect())
    }

    async fn search(
        &self,
        workspace_ids: &[String],
        vector: Vec<f32>,
        signature: &str,
        limit: usize,
    ) -> anyhow::Result<Vec<(String, f32)>> {
        let blob = vector_to_blob(&vector);
        let mut hits = Vec::new();
        for workspace_id in workspace_ids {
            let Some(table_name) = self.collection(workspace_id).await? else {
                continue;
            };
            // Still holding another model's vectors until it is re-embedded.
            if self.signature(workspace_id).await?.as_deref() != Some(signature) {
                continue;
            }
            let rows = sqlx::query(sqlx::AssertSqlSafe(format!(
                "SELECT note_id, distance FROM {table_name}
                 WHERE embedding MATCH ? AND k = ? ORDER BY distance"
            )))
            .bind(&blob)
            .bind(limit as i64)
            .fetch_all(&self.pool)
            .await?;
            hits.extend(rows.iter().map(|row| {
                (
                    row.get::<String, _>("note_id"),
                    1.0 - row.get::<f64, _>("distance") as f32,
                )
            }));
        }
        hits.sort_by(|a, b| b.1.total_cmp(&a.1));
        hits.truncate(limit);
        Ok(hits)
    }
}

// ---------------------------------------------------------------------------
// Embedded text

/// Bumped when the text notes are embedded from changes shape, so startup
/// re-embeds every note rather than ranking old vectors against new ones.
const EMBED_TEXT_VERSION: u32 = 2;

/// Identifies what produced the stored vectors; see
/// [`SqliteVectorIndex::connect`].
pub fn index_signature(embedder: &dyn TextEmbedder) -> String {
    format!(
        "{}:{}:text-v{EMBED_TEXT_VERSION}",
        embedder.model_name(),
        embedder.dims()
    )
}

/// `text` with each link replaced by the words in it. A raw URL embeds as
/// subword noise ("dQw4w9WgXcQ", "utm_source"), and a vector built from noise
/// sits close to every query, so a note holding a link ranked high for
/// anything.
fn readable_links(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let mut copied = 0;
    for (span, url) in crate::unfurl::url_spans(text) {
        // The "www." candidate inside an "https://www." link.
        if span.start < copied {
            continue;
        }

        out.push_str(&text[copied..span.start]);
        out.push_str(&readable_url(&url));
        copied = span.end;
    }
    out.push_str(&text[copied..]);
    out
}

/// "https://www.github.com/rust-lang/rust/issues/1?ref=x" reads as
/// "github.com rust lang rust issues". The query, the fragment, file
/// extensions and any word holding a digit (ids, dates, hashes) are dropped.
fn readable_url(url: &reqwest::Url) -> String {
    let host = url.host_str().unwrap_or_default();
    let mut words = vec![host.strip_prefix("www.").unwrap_or(host)];
    for segment in url.path_segments().into_iter().flatten() {
        let stem = segment.rsplit_once('.').map_or(segment, |(stem, _)| stem);
        words.extend(
            stem.split(['-', '_', '+', '~', '.'])
                .filter(|word| !word.is_empty() && word.chars().all(char::is_alphabetic)),
        );
    }
    words.join(" ")
}

// ---------------------------------------------------------------------------
// Service

/// Ceiling on embeds in flight at once. Indexing is fire-and-forget, one task
/// per edited note, so a bulk reindex would otherwise open a request per note
/// simultaneously and bury a small self-hosted endpoint.
const MAX_CONCURRENT_EMBEDS: usize = 4;

/// How long a failed connection is remembered, so a burst of edits does not
/// probe a dead endpoint once per note.
const CONNECT_RETRY: Duration = Duration::from_secs(30);

/// How long one provider may hold up a search that spans several.
const SHARED_QUERY_TIMEOUT: Duration = Duration::from_secs(15);

/// An embedding model that answered, with its own ceiling on parallel calls:
/// one owner's slow endpoint never holds up another's.
pub struct EmbedModel {
    embedder: Arc<dyn TextEmbedder>,
    signature: String,
    slots: tokio::sync::Semaphore,
}

impl EmbedModel {
    fn new(embedder: Arc<dyn TextEmbedder>) -> Self {
        Self {
            signature: index_signature(embedder.as_ref()),
            embedder,
            slots: tokio::sync::Semaphore::new(MAX_CONCURRENT_EMBEDS),
        }
    }

    pub fn name(&self) -> &str {
        self.embedder.model_name()
    }

    pub fn dims(&self) -> usize {
        self.embedder.dims()
    }

    async fn embed_one(&self, text: String) -> anyhow::Result<Vec<f32>> {
        let _slot = self.slots.acquire().await?;
        let mut vectors = self.embedder.embed(vec![text]).await?;
        vectors
            .pop()
            .ok_or_else(|| anyhow::anyhow!("embedder returned nothing"))
    }
}

/// What became of a note handed to the index.
#[derive(Debug, PartialEq)]
pub enum Indexed {
    Done,
    /// Its workspace still holds another model's vectors and has to be
    /// re-embedded first (see [`SearchService::prepare`]).
    OtherModel,
}

/// The server's own model, for workspaces whose owner brings none.
enum ServerModel {
    None,
    Ready(Arc<EmbedModel>),
    /// Connected on first use, so a service that starts late is not lost.
    Configured(EmbedConfig),
}

enum Connection {
    Up(Arc<EmbedModel>),
    Down(Instant, String),
}

pub struct SearchService {
    index: Arc<SqliteVectorIndex>,
    server: ServerModel,
    connections: Mutex<HashMap<EmbedConfig, Connection>>,
}

impl SearchService {
    /// Search over one ready embedder, the server's.
    pub fn new(embedder: Arc<dyn TextEmbedder>, index: Arc<SqliteVectorIndex>) -> Self {
        Self::with_server(
            ServerModel::Ready(Arc::new(EmbedModel::new(embedder))),
            index,
        )
    }

    /// Search over each owner's own model, and `server` for the others.
    pub fn from_config(server: Option<EmbedConfig>, index: Arc<SqliteVectorIndex>) -> Self {
        Self::with_server(
            server.map_or(ServerModel::None, ServerModel::Configured),
            index,
        )
    }

    fn with_server(server: ServerModel, index: Arc<SqliteVectorIndex>) -> Self {
        Self {
            index,
            server,
            connections: Mutex::default(),
        }
    }

    /// Whether workspaces have a model without their owner bringing one.
    pub fn has_server_model(&self) -> bool {
        !matches!(self.server, ServerModel::None)
    }

    /// The model an owner's notes are embedded with: `own`, else the
    /// server's. `None` when there is neither; an error when it is down.
    pub async fn model(
        &self,
        own: Option<&EmbedConfig>,
        connector: &dyn ServiceConnector,
    ) -> anyhow::Result<Option<Arc<EmbedModel>>> {
        let config = match (own, &self.server) {
            (Some(config), _) | (None, ServerModel::Configured(config)) => config,
            (None, ServerModel::Ready(model)) => return Ok(Some(model.clone())),
            (None, ServerModel::None) => return Ok(None),
        };
        match self.connections.lock().unwrap().get(config) {
            Some(Connection::Up(model)) => return Ok(Some(model.clone())),
            Some(Connection::Down(at, error)) if at.elapsed() < CONNECT_RETRY => {
                anyhow::bail!("{error}");
            }
            _ => {}
        }

        let connected = connector.embedder(config).await;
        let mut connections = self.connections.lock().unwrap();
        match connected {
            Ok(embedder) => {
                let model = Arc::new(EmbedModel::new(embedder));
                connections.insert(config.clone(), Connection::Up(model.clone()));
                Ok(Some(model))
            }
            Err(error) => {
                let message = format!("{error:#}");
                connections.insert(config.clone(), Connection::Down(Instant::now(), message));
                Err(error)
            }
        }
    }

    /// Drop what is remembered about `config` once no setting names it.
    pub fn forget(&self, config: &EmbedConfig) {
        self.connections.lock().unwrap().remove(config);
    }

    /// The searchable/embeddable plain text of a note: title, content, and
    /// checklist item texts. Also reused as the note text shown to the LLM
    /// for auto-labeling and chat context. Note links read as their titles.
    pub fn note_text(record: &NoteRecord) -> String {
        let items = record
            .items
            .iter()
            .map(|i| i.text.as_str())
            .collect::<Vec<_>>()
            .join("\n");
        let content = crate::text_color::plain_text(&crate::inline_images::plain_text(
            &crate::note_links::plain_text(crate::models::prose(&record.kind, &record.content)),
        ));
        format!("{}\n{}\n{}", record.title, content, items)
            .trim()
            .to_string()
    }

    /// [`note_text`](Self::note_text) plus whatever an OCR service read out of
    /// the note's images (see [`crate::ocr`]), so a photo of a receipt is
    /// findable by the words printed on it. A note holding nothing but such a
    /// picture is text as far as the embedder is concerned.
    ///
    /// A template has no text here, which keeps it out of the index and away
    /// from automatic labeling.
    pub fn note_text_with_ocr(record: &NoteRecord, ocr_texts: &[String]) -> String {
        if record.is_template {
            return String::new();
        }
        let own = Self::note_text(record);
        let recognized = ocr_texts
            .iter()
            .map(String::as_str)
            .filter(|text| !text.trim().is_empty())
            .collect::<Vec<_>>()
            .join("\n");
        if recognized.is_empty() {
            return own;
        }
        format!("{own}\n{recognized}").trim().to_string()
    }

    /// What the embedder sees for a note: its text with links read as words.
    fn embed_text(record: &NoteRecord, ocr_texts: &[String]) -> String {
        readable_links(&Self::note_text_with_ocr(record, ocr_texts))
    }

    /// Embed and index a note. `ocr_texts` carries the text recognized in its
    /// image attachments (empty when OCR is off or the note has no pictures).
    pub async fn index_note(
        &self,
        record: &NoteRecord,
        ocr_texts: &[String],
        model: &EmbedModel,
    ) -> anyhow::Result<Indexed> {
        let text = Self::embed_text(record, ocr_texts);
        if text.is_empty() {
            self.index.remove(&record.id).await?;
            return Ok(Indexed::Done);
        }
        let vector = model.embed_one(text).await?;
        self.index
            .upsert(&record.id, &record.workspace_id, vector, model)
            .await
    }

    /// Make the workspace ready for `model`'s vectors, dropping another
    /// model's. The caller then indexes whatever is missing.
    pub async fn prepare(&self, workspace_id: &str, model: &EmbedModel) -> anyhow::Result<()> {
        self.index.prepare(workspace_id, model).await
    }

    pub async fn remove_note(&self, note_id: &str) -> anyhow::Result<()> {
        self.index.remove(note_id).await
    }

    /// Note ids already present in the vector index (see
    /// [`SqliteVectorIndex::indexed_note_ids`]).
    pub async fn indexed_note_ids(&self) -> anyhow::Result<HashSet<String>> {
        self.index.indexed_note_ids().await
    }

    pub async fn remove_workspace(&self, workspace_id: &str) -> anyhow::Result<()> {
        self.index.remove_workspace(workspace_id).await
    }

    /// Notes closest to `query` across workspaces, each searched with its own
    /// model. A provider that is down only loses its own workspaces' notes.
    pub async fn search(
        &self,
        targets: &[(String, Arc<EmbedModel>)],
        query: &str,
        limit: usize,
    ) -> anyhow::Result<Vec<(String, f32)>> {
        // Workspaces on the same connection share one query embedding.
        let mut groups: Vec<(Arc<EmbedModel>, Vec<String>)> = Vec::new();
        for (workspace_id, model) in targets {
            match groups.iter_mut().find(|(m, _)| Arc::ptr_eq(m, model)) {
                Some((_, ids)) => ids.push(workspace_id.clone()),
                None => groups.push((model.clone(), vec![workspace_id.clone()])),
            }
        }
        let timeout = if groups.len() > 1 {
            SHARED_QUERY_TIMEOUT
        } else {
            EMBED_TIMEOUT
        };
        let searches = groups.iter().map(|(model, ids)| async move {
            let vector = tokio::time::timeout(timeout, model.embed_one(query.to_string()))
                .await
                .map_err(|_| anyhow::anyhow!("{} did not answer in time", model.name()))??;
            self.index.search(ids, vector, &model.signature, limit).await
        });

        // Scores compare only within one model.
        let mut by_model: Vec<(&str, Vec<(String, f32)>)> = Vec::new();
        let mut failure = None;
        for ((model, _), found) in groups
            .iter()
            .zip(futures::future::join_all(searches).await)
        {
            match found {
                Ok(hits) => match by_model.iter_mut().find(|(s, _)| *s == model.signature) {
                    Some((_, all)) => all.extend(hits),
                    None => by_model.push((&model.signature, hits)),
                },
                Err(error) => failure = Some(error),
            }
        }
        match failure {
            Some(error) if by_model.is_empty() => Err(error),
            _ => Ok(interleave(
                by_model.into_iter().map(|(_, hits)| hits).collect(),
                limit,
            )),
        }
    }
}

/// Merge each model's hits by rank: every model's best, then every second
/// best. One model alone keeps its order by score.
fn interleave(mut lists: Vec<Vec<(String, f32)>>, limit: usize) -> Vec<(String, f32)> {
    for hits in &mut lists {
        hits.sort_by(|a, b| b.1.total_cmp(&a.1));
    }
    let longest = lists.iter().map(Vec::len).max().unwrap_or(0);
    (0..longest)
        .flat_map(|rank| lists.iter().filter_map(move |hits| hits.get(rank)))
        .take(limit)
        .cloned()
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn links_embed_as_their_readable_words() {
        assert_eq!(
            readable_links("later https://www.youtube.com/watch?v=dQw4w9WgXcQ&si=Xy12 ok"),
            "later youtube.com watch ok"
        );
        assert_eq!(
            readable_links("[bug](https://github.com/rust-lang/rust/issues/12345#top)"),
            "[bug](github.com rust lang rust issues)"
        );
        assert_eq!(
            readable_links("www.example.com/2024/05/best-pasta_recipe-3f9a8b.html"),
            "example.com best pasta recipe"
        );
        assert_eq!(readable_links("no links here"), "no links here");
    }

    #[test]
    fn embeddings_are_read_back_in_input_order() {
        let body = serde_json::json!({
            "data": [
                {"embedding": [1.0, 2.0, 3.0]},
                {"embedding": [4.0, 5.0, 6.0]},
            ]
        });
        assert_eq!(
            parse_embeddings(&body).unwrap(),
            vec![vec![1.0, 2.0, 3.0], vec![4.0, 5.0, 6.0]]
        );
    }

    #[test]
    fn a_malformed_embeddings_response_is_an_error_not_an_empty_vector() {
        // Silently accepting these would index zero/short vectors and quietly
        // poison ranking, so each shape must fail loudly instead.
        assert!(parse_embeddings(&serde_json::json!({"error": "no such model"})).is_err());
        assert!(parse_embeddings(&serde_json::json!({"data": [{"embedding": []}]})).is_err());
        assert!(parse_embeddings(&serde_json::json!({"data": [{"object": "embedding"}]})).is_err());
    }

    struct FixedEmbedder(&'static str);

    #[async_trait]
    impl TextEmbedder for FixedEmbedder {
        async fn embed(&self, texts: Vec<String>) -> anyhow::Result<Vec<Vec<f32>>> {
            Ok(texts.iter().map(|_| vec![1.0, 0.0, 0.0]).collect())
        }
        fn model_name(&self) -> &str {
            self.0
        }
        fn dims(&self) -> usize {
            3
        }
    }

    fn fixed_model(name: &'static str) -> EmbedModel {
        EmbedModel::new(Arc::new(FixedEmbedder(name)))
    }

    #[test]
    fn hits_of_different_models_merge_by_rank_not_score() {
        let hit = |id: &str, score| (id.to_string(), score);
        let merged = interleave(
            vec![
                vec![hit("a2", 0.8), hit("a1", 0.9)],
                vec![hit("b1", 0.3), hit("b2", 0.2)],
            ],
            3,
        );
        let ids: Vec<&str> = merged.iter().map(|(id, _)| id.as_str()).collect();
        assert_eq!(ids, ["a1", "b1", "a2"]);
    }

    /// Records the high-water mark of concurrent `embed` calls.
    struct ConcurrencyProbe {
        in_flight: std::sync::Mutex<usize>,
        peak: std::sync::Mutex<usize>,
    }

    #[async_trait]
    impl TextEmbedder for ConcurrencyProbe {
        async fn embed(&self, texts: Vec<String>) -> anyhow::Result<Vec<Vec<f32>>> {
            {
                let mut n = self.in_flight.lock().unwrap();
                *n += 1;
                let mut peak = self.peak.lock().unwrap();
                *peak = (*peak).max(*n);
            }
            // Long enough that every permitted caller overlaps here.
            tokio::time::sleep(Duration::from_millis(50)).await;
            *self.in_flight.lock().unwrap() -= 1;
            Ok(texts.iter().map(|_| vec![1.0, 0.0, 0.0]).collect())
        }
        fn model_name(&self) -> &str {
            "probe"
        }
        fn dims(&self) -> usize {
            3
        }
    }

    #[tokio::test]
    async fn a_burst_of_indexing_does_not_flood_the_embeddings_endpoint() {
        // Indexing is one spawned task per note, so without the semaphore a
        // bulk reindex would hit the endpoint with every note at once.
        let probe = Arc::new(ConcurrencyProbe {
            in_flight: std::sync::Mutex::new(0),
            peak: std::sync::Mutex::new(0),
        });
        let index = SqliteVectorIndex::connect(":memory:").await.unwrap();
        let service = Arc::new(SearchService::from_config(None, Arc::new(index)));
        let model = Arc::new(EmbedModel::new(probe.clone()));

        let mut tasks = Vec::new();
        for i in 0..20 {
            let service = service.clone();
            let targets = [("w1".to_string(), model.clone())];
            tasks.push(tokio::spawn(async move {
                service.search(&targets, &format!("query {i}"), 5).await
            }));
        }
        for task in tasks {
            task.await.unwrap().unwrap();
        }

        let peak = *probe.peak.lock().unwrap();
        assert!(
            peak <= MAX_CONCURRENT_EMBEDS,
            "{peak} concurrent embeds exceeded the {MAX_CONCURRENT_EMBEDS} limit"
        );
    }

    #[tokio::test]
    async fn indexed_note_ids_lists_notes_once_and_tracks_removal() {
        let index = SqliteVectorIndex::connect(":memory:").await.unwrap();
        let model = fixed_model("test");
        assert!(index.indexed_note_ids().await.unwrap().is_empty());

        index.upsert("a", "w1", vec![1.0, 0.0, 0.0], &model).await.unwrap();
        index.upsert("b", "w2", vec![0.0, 1.0, 0.0], &model).await.unwrap();
        assert_eq!(
            index.indexed_note_ids().await.unwrap(),
            HashSet::from(["a".to_string(), "b".to_string()])
        );

        // Removing a note drops it from the reported set.
        index.remove("a").await.unwrap();
        assert_eq!(
            index.indexed_note_ids().await.unwrap(),
            HashSet::from(["b".to_string()])
        );
    }

    #[tokio::test]
    async fn workspace_collections_are_isolated_and_drop_as_a_unit() {
        let index = SqliteVectorIndex::connect(":memory:").await.unwrap();
        let model = fixed_model("test");
        index.upsert("n1", "w1", vec![1.0, 0.0, 0.0], &model).await.unwrap();
        index.upsert("n2", "w2", vec![1.0, 0.0, 0.0], &model).await.unwrap();

        let w1 = index
            .search(&["w1".into()], vec![1.0, 0.0, 0.0], &model.signature, 10)
            .await
            .unwrap();
        assert_eq!(
            w1.iter().map(|hit| hit.0.as_str()).collect::<Vec<_>>(),
            vec!["n1"]
        );

        index.remove_workspace("w1").await.unwrap();
        assert_eq!(
            index.indexed_note_ids().await.unwrap(),
            HashSet::from(["n2".to_string()])
        );
        assert!(
            index
                .search(&["w1".into()], vec![1.0, 0.0, 0.0], &model.signature, 10)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn a_new_model_empties_only_the_workspace_that_changed() {
        let index = SqliteVectorIndex::connect(":memory:").await.unwrap();
        let (old, new) = (fixed_model("a"), fixed_model("b"));
        let vector = || vec![1.0, 0.0, 0.0];
        index.upsert("n1", "w1", vector(), &old).await.unwrap();
        index.upsert("n2", "w2", vector(), &old).await.unwrap();

        // Until it is prepared, the new model neither writes nor reads there.
        let early = index.upsert("n1", "w1", vector(), &new).await.unwrap();
        assert_eq!(early, Indexed::OtherModel);
        let w1 = ["w1".to_string()];
        let read = index.search(&w1, vector(), &new.signature, 5).await;
        assert!(read.unwrap().is_empty());

        index.prepare("w1", &new).await.unwrap();
        index.prepare("w2", &old).await.unwrap();
        assert_eq!(
            index.indexed_note_ids().await.unwrap(),
            HashSet::from(["n2".to_string()])
        );
        let done = index.upsert("n1", "w1", vector(), &new).await.unwrap();
        assert_eq!(done, Indexed::Done);
    }

    #[tokio::test]
    async fn an_upgraded_index_keeps_the_vectors_of_the_shared_model() {
        let path = std::env::temp_dir().join(format!("vecsig-{}.db", uuid::Uuid::new_v4()));
        let path = path.to_str().unwrap();
        let model = fixed_model("a");
        {
            let index = SqliteVectorIndex::connect(path).await.unwrap();
            let vector = vec![1.0, 0.0, 0.0];
            index.upsert("n1", "w1", vector, &model).await.unwrap();
            // The tables as they were when one model served everyone.
            sqlx::raw_sql(
                "ALTER TABLE workspace_vec_collections DROP COLUMN signature;
                 CREATE TABLE vec_meta (id INTEGER PRIMARY KEY, signature TEXT NOT NULL) STRICT",
            )
            .execute(&index.pool)
            .await
            .unwrap();
            sqlx::query("INSERT INTO vec_meta VALUES (0, ?)")
                .bind(&model.signature)
                .execute(&index.pool)
                .await
                .unwrap();
        }
        let index = SqliteVectorIndex::connect(path).await.unwrap();
        index.prepare("w1", &model).await.unwrap();
        assert_eq!(index.indexed_note_ids().await.unwrap().len(), 1);
        let _ = std::fs::remove_file(path);
    }
}
