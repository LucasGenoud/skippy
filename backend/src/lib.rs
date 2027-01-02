pub mod assist;
pub mod auth;
pub mod backup;
pub mod cleanup;
pub mod config;
pub mod error;
pub mod files;
pub mod handlers;
pub mod inline_images;
pub mod llm;
pub mod mail_codes;
pub mod models;
pub mod note_links;
pub mod notify;
pub mod ocr;
pub mod oidc;
mod outbound;
pub mod rate_limit;
pub mod repeat;
pub mod search;
pub mod services;
pub mod store;
pub mod telemetry;
pub mod text_color;
pub mod transcribe;
pub mod unfurl;
pub mod ws;

use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, AtomicU64};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use axum::Router;
use axum::extract::DefaultBodyLimit;
use axum::http::HeaderValue;
use axum::middleware;
use axum::routing::{get, post, put};
use tower_http::cors::{Any, CorsLayer};

use crate::files::FileStore;
use crate::store::sqlite::SqliteRepository;
use crate::ws::Hub;

/// Server build identifier shown by the client's Settings page. Docker builds
/// stamp this with `SERVER_VERSION`; local and test builds use an
/// explicit SemVer development version without extra environment setup.
pub const SERVER_VERSION: &str = match option_env!("SERVER_VERSION") {
    Some(version) if !version.is_empty() => version,
    _ => concat!(env!("CARGO_PKG_VERSION"), "-dev+local"),
};

/// How many images of one workspace may be at its OCR service at once (see
/// [`AppState::ocr_slots`]).
const MAX_CONCURRENT_OCR: usize = 2;

/// How many unread images one pass hands to OCR. This bounds how long a
/// backlog keeps a service busy, not how much memory it costs.
pub const OCR_BACKLOG_LIMIT: u32 = 500;

/// Progress of a per-user "re-run embeddings" job. `done` counts notes
/// embedded so far out of `total`; the job is finished once they are equal.
#[derive(Clone, Copy, Default)]
pub struct ReindexProgress {
    pub done: usize,
    pub total: usize,
}

/// Automatic link summaries running for one note, and the switch that stops
/// them all at once.
pub struct LinkSummaryJobs {
    pub running: usize,
    pub cancel: tokio::sync::watch::Sender<bool>,
}

#[derive(Clone)]
pub struct AppState {
    pub repo: Arc<SqliteRepository>,
    pub hub: Hub,
    /// Attachment blob storage, local disk or S3, chosen in `main` from
    /// `STORAGE`.
    pub files: Arc<dyn FileStore>,
    /// The vector index and the models behind it. Whether a workspace is
    /// searched by meaning is its owner's configuration, see
    /// `handlers::workspace_services`.
    pub search: Option<Arc<search::SearchService>>,
    /// The server's own speech service, for workspaces whose owner has none.
    pub transcribe: Option<Arc<dyn transcribe::Transcriber>>,
    /// The server's own OCR service, for workspaces whose owner has none.
    pub ocr: Option<Arc<dyn ocr::ImageOcr>>,
    /// Builds clients for the services accounts set up themselves.
    pub connector: Arc<dyn services::ServiceConnector>,
    /// workspace_id -> ceiling on its OCR jobs in flight. Recognition is
    /// fire-and-forget, one task per image, so a backfill would otherwise hand
    /// a small container every picture at once. Kept apart so one owner's slow
    /// service never holds up another's.
    pub ocr_slots: Arc<Mutex<HashMap<String, Arc<tokio::sync::Semaphore>>>>,
    /// Always present, LLM availability is per-user configuration (endpoint,
    /// key, model in the user's settings document), not server wiring.
    pub llm: Arc<dyn llm::Llm>,
    /// Notification connectors (ntfy, Telegram, …). Always present, like
    /// `llm`: reminder channels are per-user configuration in the settings
    /// document, and each connector reads its own keys there. Tests swap in
    /// recording fakes via [`AppState::with_notifiers`].
    pub notifiers: Arc<Vec<Arc<dyn notify::Connector>>>,
    /// note_id -> generation counter, coalescing auto-labeling triggers so a
    /// burst of debounced autosaves costs one LLM call.
    pub label_generations: Arc<Mutex<HashMap<String, u64>>>,
    /// note_id -> running automatic link summaries. Ephemeral by design: a
    /// restart aborts those jobs, so no stale progress can survive it.
    pub link_summary_jobs: Arc<Mutex<HashMap<String, LinkSummaryJobs>>>,
    /// user_id -> progress of a running "re-run embeddings" job, so the
    /// settings UI can show a progress bar. `done == total` means finished;
    /// the entry lingers (at most one per user) until the next reindex.
    pub reindex_progress: Arc<Mutex<HashMap<String, ReindexProgress>>>,
    /// How long a labeling task waits for further edits before it fires.
    /// Tests shrink this.
    pub label_delay: Duration,
    /// HMAC key for signing time-limited file-access URLs. Random per process
    /// by default; `main` loads a persisted secret from the store via
    /// [`AppState::with_file_secret`] so URLs survive restarts.
    pub file_secret: Arc<Vec<u8>>,
    /// Settings the self-hoster pinned via env vars, these override the
    /// per-user copy in the settings document and lock the field in the app.
    /// Empty by default (nothing managed); `main` fills it from the env.
    pub managed: Arc<config::ManagedSettings>,
    /// Where this deployment answers on the public internet (`PUBLIC_URL`,
    /// trailing slash trimmed), for the one thing the server has to write a
    /// link into rather than serve one: the password reset email. Deliberately
    /// not derived from a request's `Host` header, which a stranger controls.
    /// `None` leaves password reset switched off.
    pub public_url: Option<Arc<str>>,
    /// Prevent overlapping cleanup drains while keeping the durable queue in
    /// SQLite as the source of truth across process restarts.
    pub cleanup_running: Arc<AtomicBool>,
    /// Single sign-on through `OIDC_*`. `None` leaves it off.
    pub oidc: Option<Arc<oidc::OidcProvider>>,
    /// Whether password sign-in, registration and reset are offered.
    /// `PASSWORD_LOGIN=false` turns them off where SSO is the only way in.
    pub password_login: bool,
    /// Whether a password account can be created. `REGISTRATION=false` turns
    /// it off; single sign-on still makes accounts, since its provider decides
    /// who signs in.
    pub registration: bool,
    /// Codes sent to addresses that are to receive the server's mail.
    pub mail_codes: Arc<mail_codes::MailCodes>,
    /// Bounded unauthenticated login/registration attempts.
    pub auth_attempts: Arc<rate_limit::AttemptLimiter>,
    /// Total failures observed in detached jobs since this process started.
    pub background_failures: Arc<AtomicU64>,
}

impl AppState {
    pub fn new(repo: Arc<SqliteRepository>, files: Arc<dyn FileStore>) -> Self {
        // Random per-process fallback so file URLs are signed even before a
        // persisted secret is loaded (and in tests, which never persist one).
        let mut secret = vec![0u8; 32];
        getrandom::fill(&mut secret).expect("the OS random source is available");
        Self {
            repo,
            hub: Hub::default(),
            files,
            search: None,
            transcribe: None,
            ocr: None,
            connector: Arc::new(services::HttpServices),
            ocr_slots: Arc::default(),
            llm: Arc::new(llm::OpenAiCompatLlm::default()),
            notifiers: Arc::new(notify::default_connectors(
                &config::ManagedSettings::default(),
            )),
            label_generations: Arc::default(),
            link_summary_jobs: Arc::default(),
            reindex_progress: Arc::default(),
            label_delay: Duration::from_secs(20),
            file_secret: Arc::new(secret),
            managed: Arc::new(config::ManagedSettings::default()),
            public_url: None,
            cleanup_running: Arc::default(),
            oidc: None,
            password_login: true,
            registration: true,
            mail_codes: Arc::default(),
            auth_attempts: Arc::default(),
            background_failures: Arc::default(),
        }
    }

    /// Use a persistent signing key so file URLs stay valid across restarts.
    pub fn with_file_secret(mut self, secret: Vec<u8>) -> Self {
        self.file_secret = Arc::new(secret);
        self
    }

    pub fn with_search(mut self, service: Arc<search::SearchService>) -> Self {
        self.search = Some(service);
        self
    }

    pub fn with_transcription(mut self, service: Arc<dyn transcribe::Transcriber>) -> Self {
        self.transcribe = Some(service);
        self
    }

    pub fn with_ocr(mut self, service: Arc<dyn ocr::ImageOcr>) -> Self {
        self.ocr = Some(service);
        self
    }

    pub fn with_connector(mut self, connector: Arc<dyn services::ServiceConnector>) -> Self {
        self.connector = connector;
        self
    }

    pub fn with_llm(mut self, service: Arc<dyn llm::Llm>) -> Self {
        self.llm = service;
        self
    }

    pub fn with_notifiers(mut self, connectors: Vec<Arc<dyn notify::Connector>>) -> Self {
        self.notifiers = Arc::new(connectors);
        self
    }

    pub fn with_label_delay(mut self, delay: Duration) -> Self {
        self.label_delay = delay;
        self
    }

    pub fn with_managed(mut self, managed: config::ManagedSettings) -> Self {
        self.managed = Arc::new(managed);
        self
    }

    pub fn with_oidc(mut self, provider: Arc<oidc::OidcProvider>) -> Self {
        self.oidc = Some(provider);
        self
    }

    pub fn with_password_login(mut self, enabled: bool) -> Self {
        self.password_login = enabled;
        self
    }

    pub fn with_registration(mut self, enabled: bool) -> Self {
        self.registration = enabled;
        self
    }

    /// Pin the deployment's public address. A blank value leaves it unset,
    /// which is the same as never having configured one.
    pub fn with_public_url(mut self, url: &str) -> Self {
        let url = url.trim().trim_end_matches('/');
        self.public_url = (!url.is_empty()).then(|| Arc::from(url));
        self
    }
}

/// Largest body a signed-out request may send: a name, an address, a password.
const SIGNED_OUT_BODY_BYTES: usize = 16 * 1024;

/// The full API router. Tests build this against an in-memory repository.
pub fn build_app(state: AppState) -> Router {
    build_app_with_cors_origin(state, None)
}

/// Build the API router with an optional browser-origin allow-list. The
/// production binary supplies the origin derived from `PUBLIC_URL`.
/// Tests and local development without that setting retain permissive CORS.
pub fn build_app_with_cors_origin(state: AppState, allowed_origin: Option<HeaderValue>) -> Router {
    let signed_out_limit = DefaultBodyLimit::max(SIGNED_OUT_BODY_BYTES);
    let api = Router::new()
        .route("/health", get(handlers::health))
        .route("/capabilities", get(handlers::capabilities))
        .route("/managed-settings", get(handlers::managed_settings))
        .route(
            "/auth/register",
            post(handlers::register).layer(signed_out_limit),
        )
        .route(
            "/auth/login",
            post(handlers::login).layer(signed_out_limit),
        )
        // Both deliberately unauthenticated: the point of a reset is that the
        // account holder cannot sign in. See `handlers::forgot_password`.
        .route(
            "/auth/forgot-password",
            post(handlers::forgot_password).layer(signed_out_limit),
        )
        .route(
            "/auth/reset-password",
            post(handlers::reset_password).layer(signed_out_limit),
        )
        // Unauthenticated: they are how a session is made. See `crate::oidc`.
        .route("/auth/sso/start", get(handlers::sso_start))
        .route("/auth/sso/callback", get(handlers::sso_callback))
        .route(
            "/auth/sso/exchange",
            post(handlers::sso_exchange).layer(signed_out_limit),
        )
        .route("/auth/logout", post(handlers::logout))
        .route(
            "/auth/me",
            get(handlers::me)
                .patch(handlers::update_account)
                .delete(handlers::delete_account),
        )
        .route(
            "/auth/me/avatar",
            put(handlers::put_avatar).delete(handlers::delete_avatar),
        )
        .route("/users/{id}/avatar", get(handlers::get_avatar))
        .route(
            "/workspaces/{id}/duplicate",
            post(handlers::duplicate_workspace),
        )
        .route(
            "/workspaces/{id}/collections/{collection_id}",
            put(handlers::put_collection).delete(handlers::delete_collection),
        )
        .route(
            "/workspaces",
            get(handlers::list_workspaces).post(handlers::create_workspace),
        )
        .route(
            "/workspaces/{id}",
            axum::routing::patch(handlers::update_workspace).delete(handlers::delete_workspace),
        )
        .route(
            "/workspaces/{id}/smart-views/{view_id}",
            put(handlers::put_smart_view).delete(handlers::delete_smart_view),
        )
        .route(
            "/workspaces/{id}/members",
            post(handlers::add_workspace_member),
        )
        .route(
            "/workspaces/{id}/members/{user_id}",
            axum::routing::delete(handlers::remove_workspace_member),
        )
        .route(
            "/notes",
            get(handlers::list_notes).post(handlers::create_note),
        )
        .route("/notes/reorder", post(handlers::reorder_notes))
        .route(
            "/notes/{id}",
            get(handlers::get_note)
                .patch(handlers::update_note)
                .delete(handlers::delete_note),
        )
        .route(
            "/notes/{id}/item-reminders/{item_id}",
            put(handlers::set_item_reminder),
        )
        .route("/notes/{id}/versions", get(handlers::list_note_versions))
        .route(
            "/notes/{id}/versions/{version_id}/restore",
            post(handlers::restore_note_version),
        )
        .route(
            "/notes/{id}/collaborators",
            post(handlers::add_collaborator),
        )
        .route(
            "/notes/{id}/collaborators/{user_id}",
            axum::routing::delete(handlers::remove_collaborator),
        )
        .route("/notes/{id}/attachments", post(handlers::upload_attachment))
        .route("/notes/{id}/transcribe", post(handlers::transcribe_note))
        .route("/notes/{id}/rewrite", post(handlers::rewrite_note))
        .route(
            "/notes/{id}/link-summaries",
            axum::routing::delete(handlers::cancel_link_summaries),
        )
        .route(
            "/attachments/{id}",
            axum::routing::delete(handlers::delete_attachment),
        )
        .route("/files/{id}", get(handlers::serve_file))
        .route("/checklist-history", get(handlers::checklist_history))
        .route(
            "/share-links",
            get(handlers::list_share_links).post(handlers::create_share_link),
        )
        .route(
            "/share-links/{token}",
            axum::routing::delete(handlers::delete_share_link),
        )
        // Deliberately unauthenticated: the token in the path is the
        // credential. See `handlers::public_share`.
        .route("/public/{token}", get(handlers::public_share))
        .route(
            "/settings",
            get(handlers::get_settings).put(handlers::put_settings),
        )
        .route("/search", get(handlers::semantic_search))
        .route("/search/stats", get(handlers::search_stats))
        .route("/search/reindex", post(handlers::reindex_search))
        .route("/search/reindex/status", get(handlers::reindex_status))
        .route("/unfurl", get(handlers::unfurl))
        .route("/unfurl/summary", post(handlers::summarize_url))
        .route(
            "/labels",
            get(handlers::list_labels).post(handlers::create_label),
        )
        .route(
            "/labels/{id}",
            axum::routing::patch(handlers::update_label).delete(handlers::delete_label),
        )
        .route(
            "/stages",
            get(handlers::list_stages).post(handlers::create_stage),
        )
        .route(
            "/stages/{id}",
            axum::routing::patch(handlers::update_stage).delete(handlers::delete_stage),
        )
        .route("/llm/test", post(handlers::llm_test))
        .route("/services/test", post(handlers::service_test))
        .route("/notify/test", post(handlers::notify_test))
        .route("/notify/email", get(handlers::confirmed_emails))
        .route("/notify/email/code", post(handlers::send_email_code))
        .route("/notify/email/confirm", post(handlers::confirm_email))
        .route(
            "/tokens",
            get(handlers::list_api_tokens).post(handlers::create_api_token),
        )
        .route(
            "/tokens/{id}",
            axum::routing::delete(handlers::delete_api_token).patch(handlers::update_api_token),
        )
        // Authenticated by a personal access token rather than a session.
        // See `handlers::mcp`.
        .route("/mcp", post(handlers::mcp_post).get(handlers::mcp_get))
        .route("/chat", get(handlers::chat_ws))
        .route("/ws", get(handlers::ws_handler))
        .with_state(state);

    let app = Router::new()
        .nest("/api", api)
        .layer(DefaultBodyLimit::max(30 * 1024 * 1024));

    let app = match allowed_origin {
        Some(origin) => app.layer(
            CorsLayer::new()
                // A one-item list mirrors the origin only when it matches.
                // Passing a lone HeaderValue would send that value for every
                // request, which browsers reject but is needlessly confusing.
                .allow_origin([origin])
                .allow_methods(Any)
                .allow_headers(Any)
                .expose_headers([telemetry::REQUEST_ID_HEADER.clone()]),
        ),
        None => app.layer(
            CorsLayer::very_permissive().expose_headers([telemetry::REQUEST_ID_HEADER.clone()]),
        ),
    };
    app.layer(middleware::from_fn(telemetry::request_context))
}

/// Turn a configured public URL into the exact value browsers send in their
/// `Origin` header. Paths and trailing slashes are deliberately discarded.
pub fn cors_origin_from_public_url(raw: &str) -> anyhow::Result<HeaderValue> {
    let url = reqwest::Url::parse(raw.trim())?;
    if !matches!(url.scheme(), "http" | "https") || url.host().is_none() {
        anyhow::bail!("PUBLIC_URL must be an absolute http(s) URL");
    }
    HeaderValue::try_from(url.origin().ascii_serialization())
        .map_err(|_| anyhow::anyhow!("PUBLIC_URL contains an invalid origin"))
}

#[cfg(test)]
mod tests {
    use super::cors_origin_from_public_url;

    #[test]
    fn cors_origin_uses_only_scheme_host_and_port() {
        assert_eq!(
            cors_origin_from_public_url("https://notes.example.com/app/")
                .unwrap()
                .to_str()
                .unwrap(),
            "https://notes.example.com",
        );
        assert!(cors_origin_from_public_url("notes.example.com").is_err());
    }
}
