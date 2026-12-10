use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use axum::{
    Router,
    extract::OriginalUri,
    http::HeaderValue,
    middleware,
    response::{Redirect, Response},
    routing::get,
};
use sticky_notes_server::backup::{self, BackupConfig};
use sticky_notes_server::config::ManagedSettings;
use sticky_notes_server::files::{DiskStore, FileStore, S3Config, S3Store};
use sticky_notes_server::llm::OpenAiCompatLlm;
use sticky_notes_server::ocr::{ImageOcr, TesseractService};
use sticky_notes_server::search::{
    ApiEmbedder, EmbedConfig, SearchService, SqliteVectorIndex, TextEmbedder, index_signature,
};
use sticky_notes_server::store::sqlite::SqliteRepository;
use sticky_notes_server::transcribe::{OpenAiTranscriber, Transcriber, WhisperService};
use sticky_notes_server::{
    AppState, build_app_with_cors_origin, cors_origin_from_public_url, handlers, notify,
};
use tower_http::services::{ServeDir, ServeFile};

fn web_service(web_dir: &str, index: PathBuf) -> Router {
    Router::new()
        .fallback_service(
            ServeDir::new(web_dir)
                .append_index_html_on_directories(false)
                .fallback(ServeFile::new(index)),
        )
        .layer(middleware::map_response(
            |mut response: Response| async move {
                // Flutter's Wasm renderer needs an isolated page to use worker threads.
                response.headers_mut().insert(
                    "cross-origin-opener-policy",
                    HeaderValue::from_static("same-origin"),
                );
                response.headers_mut().insert(
                    "cross-origin-embedder-policy",
                    HeaderValue::from_static("credentialless"),
                );
                response
            },
        ))
}

/// How many unread images one start hands to the OCR service. The jobs run
/// two at a time behind `AppState::ocr_slots`, so this bounds how long a
/// backlog pass keeps the container busy, not how much memory it costs.
const OCR_BACKLOG_PER_START: u32 = 500;

fn web_client_dir<'a>(flutter: &'a str, next: &'a str, force_flutter: bool) -> Option<&'a str> {
    let has_index = |dir: &str| Path::new(dir).join("index.html").is_file();
    if !force_flutter && has_index(next) {
        Some(next)
    } else if has_index(flutter) {
        Some(flutter)
    } else {
        None
    }
}

async fn redirect_legacy_web(OriginalUri(uri): OriginalUri) -> Redirect {
    let path = uri.path().strip_prefix("/web").unwrap_or("");
    let mut destination = format!("/{}", path.trim_start_matches(['/', '\\']));
    if let Some(query) = uri.query() {
        destination.push('?');
        destination.push_str(query);
    }
    Redirect::temporary(&destination)
}

fn mount_web_client(app: Router, directory: &str, index: PathBuf) -> Router {
    app.route("/web", get(redirect_legacy_web))
        .route("/web/", get(redirect_legacy_web))
        .route("/web/{*path}", get(redirect_legacy_web))
        .fallback_service(web_service(directory, index))
}

/// Load the persistent HMAC key used to sign file-access URLs, creating and
/// storing one on first run. Persisting it means signed URLs stay valid across
/// restarts (a per-process key would invalidate every outstanding URL on
/// reboot).
async fn load_file_secret(repo: &SqliteRepository) -> anyhow::Result<Vec<u8>> {
    if let Some(stored) = repo
        .meta_get("file_secret")
        .await
        .map_err(|e| anyhow::anyhow!("{e:?}"))?
        && let Ok(bytes) = hex::decode(stored.trim())
        && bytes.len() >= 32
    {
        return Ok(bytes);
    }
    let mut bytes = vec![0u8; 32];
    getrandom::fill(&mut bytes).expect("the OS random source is available");
    repo.meta_set("file_secret", &hex::encode(&bytes))
        .await
        .map_err(|e| anyhow::anyhow!("{e:?}"))?;
    Ok(bytes)
}

/// Resolve the index.html to serve as the SPA fallback. `PUBLIC_URL`, when
/// set, is also injected as the web app's API base.
fn serve_index_path(web_dir: &str) -> PathBuf {
    let index = Path::new(web_dir).join("index.html");
    let url = std::env::var("PUBLIC_URL")
        .ok()
        .map(|url| url.trim().trim_end_matches('/').to_string())
        .filter(|url| !url.is_empty());
    if url.is_none() {
        return index;
    }
    let html = match std::fs::read_to_string(&index) {
        Ok(h) => h,
        Err(_) => return index,
    };
    let injected = inject_api_base(&html, url.as_deref().unwrap_or_default());
    // Namespace the temp copy by its public URL so two instances on one host
    // cannot clobber each other's generated index.
    let tag = {
        use std::hash::{Hash, Hasher};
        let mut h = std::collections::hash_map::DefaultHasher::new();
        injected.hash(&mut h);
        h.finish()
    };
    let out = std::env::temp_dir().join(format!("sticky-notes-index-{tag:x}.html"));
    match std::fs::write(&out, injected) {
        Ok(()) => {
            if let Some(url) = url {
                println!("web app default backend URL pinned to {url}");
            }
            out
        }
        Err(_) => index,
    }
}

/// Insert `window.stickyNotesApiBase = "<url>"` into an index.html, just before
/// the first `</head>`. The URL is JSON-encoded so an operator-supplied value
/// can't break out of the `<script>`. If there's no `</head>` (unexpected), the
/// snippet is prepended so the global is still defined before the app boots.
fn inject_api_base(html: &str, url: &str) -> String {
    let literal = serde_json::to_string(url)
        .unwrap_or_else(|_| "\"\"".to_string())
        // Inside a <script>, the HTML parser still scans for `</script>` etc.
        // regardless of JS string context; escape the HTML-significant chars to
        // their \uXXXX forms (valid JS, invisible to the HTML tokenizer).
        .replace('<', "\\u003c")
        .replace('>', "\\u003e")
        .replace('&', "\\u0026");
    let snippet = format!("<script>window.stickyNotesApiBase={literal};</script>");
    if html.contains("</head>") {
        html.replacen("</head>", &format!("{snippet}\n</head>"), 1)
    } else {
        format!("{snippet}\n{html}")
    }
}

/// Semantic search wiring: an external OpenAI-compatible embeddings API plus
/// the built-in sqlite-vec index. Enabled by EMBED_URL; unset or
/// unreachable disables search gracefully, leaving the rest of the app
/// unaffected.
async fn init_search(db_path: &str) -> Option<Arc<SearchService>> {
    let Some(config) = EmbedConfig::from_env() else {
        println!("semantic search disabled (set EMBED_URL to enable)");
        return None;
    };
    let url = config.base_url.clone();
    // Probes the endpoint, which is also how the model's vector width is
    // discovered, see ApiEmbedder::connect.
    let embedder = match ApiEmbedder::connect(config).await {
        Ok(embedder) => Arc::new(embedder),
        Err(e) => {
            eprintln!("semantic search disabled (embeddings API at {url} unavailable): {e:#}");
            return None;
        }
    };
    // Identifies the model, dimension and text shape behind the stored vectors;
    // a change here triggers a rebuild of the index (see SqliteVectorIndex::connect).
    let signature = index_signature(embedder.as_ref());
    let index = match SqliteVectorIndex::connect(db_path, embedder.dims(), &signature).await {
        Ok(index) => index,
        Err(e) => {
            eprintln!("semantic search disabled (vector index unavailable): {e:#}");
            return None;
        }
    };
    println!(
        "semantic search: {} ({} dims) at {url}, sqlite-vec index in {db_path}",
        embedder.model_name(),
        embedder.dims()
    );
    Some(Arc::new(SearchService::new(embedder, Arc::new(index))))
}

/// Attachment blob storage wiring, from STORAGE:
/// - "disk" (default): flat files under UPLOADS.
/// - "s3": one installation-wide bucket in any S3-compatible store (the bundled
///   docker-compose runs Garage). Unlike the optional services this is a hard
///   requirement once selected, so missing config fails startup instead of
///   degrading.
fn init_file_store(uploads: &str) -> anyhow::Result<Arc<dyn FileStore>> {
    let storage = std::env::var("STORAGE").unwrap_or_default();
    match storage.as_str() {
        "" | "disk" => {
            println!("file storage: local disk at {uploads}");
            Ok(Arc::new(DiskStore::new(uploads)))
        }
        "s3" => {
            let require = |key: &str| {
                std::env::var(key)
                    .map_err(|_| anyhow::anyhow!("STORAGE=s3 requires {key} to be set"))
            };
            let cfg = S3Config {
                url: require("S3_URL")?,
                region: std::env::var("S3_REGION").unwrap_or_else(|_| "garage".to_string()),
                access_key: require("S3_ACCESS_KEY")?,
                secret_key: require("S3_SECRET_KEY")?,
                bucket_prefix: std::env::var("S3_BUCKET_PREFIX")
                    .unwrap_or_else(|_| "sticky-notes-".to_string()),
            };
            println!(
                "file storage: s3 at {} (attachment bucket prefix {})",
                cfg.url, cfg.bucket_prefix
            );
            Ok(Arc::new(S3Store::new(cfg)?))
        }
        other => anyhow::bail!("unknown STORAGE '{other}' (expected 'disk' or 's3')"),
    }
}

/// Audio transcription wiring. TRANSCRIBE_URL picks an OpenAI-compatible
/// server (Cohere Transcribe on vLLM, a hosted API) and wins over
/// WHISPER_URL, the Whisper ASR web service. Neither set -> feature stays off;
/// unreachable only warns. TRANSCRIBE_IDLE_SLEEP puts a vLLM server to sleep
/// after that many seconds without a clip.
async fn init_transcription() -> Option<Arc<dyn Transcriber>> {
    let env = |key: &str| {
        std::env::var(key)
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
    };

    if let Some(url) = env("TRANSCRIBE_URL") {
        let Some(model) = env("TRANSCRIBE_MODEL") else {
            eprintln!("audio transcription disabled (TRANSCRIBE_URL needs TRANSCRIBE_MODEL)");
            return None;
        };
        let key = env("TRANSCRIBE_API_KEY");
        let idle_sleep = match env("TRANSCRIBE_IDLE_SLEEP").map(|v| v.parse::<u64>()) {
            None => None,
            Some(Ok(secs)) => Some(Duration::from_secs(secs)),
            Some(Err(_)) => {
                eprintln!("audio transcription disabled (TRANSCRIBE_IDLE_SLEEP must be seconds)");
                return None;
            }
        };
        let service = OpenAiTranscriber::connect(&url, &model, key.as_deref(), idle_sleep).await;
        return wired(service, &format!("{model} at {url}"));
    }

    let url = env("WHISPER_URL")?;
    wired(
        WhisperService::connect(&url).await,
        &format!("whisper at {url}"),
    )
}

fn wired<T: Transcriber + 'static>(
    service: anyhow::Result<T>,
    what: &str,
) -> Option<Arc<dyn Transcriber>> {
    match service {
        Ok(service) => {
            println!("audio transcription: {what}");
            Some(Arc::new(service))
        }
        Err(e) => {
            eprintln!("audio transcription disabled ({e:#})");
            None
        }
    }
}

/// Image text recognition wiring: a self-hosted Tesseract service, enabled by
/// OCR_URL. Unset or unreachable -> feature stays off. OCR_LANGUAGES picks the
/// language packs (e.g. `fra+eng`); which ones exist is a property of that
/// container, not of a user's settings.
async fn init_ocr() -> Option<Arc<dyn ImageOcr>> {
    let url = std::env::var("OCR_URL").ok()?;
    let languages = std::env::var("OCR_LANGUAGES")
        .ok()
        .map(|l| l.trim().to_string())
        .filter(|l| !l.is_empty())
        .unwrap_or_else(|| "eng".to_string());
    match TesseractService::connect(&url, &languages).await {
        Ok(service) => {
            println!("image text recognition: tesseract at {url} ({languages})");
            Some(Arc::new(service))
        }
        Err(e) => {
            eprintln!("image text recognition disabled ({e:#})");
            None
        }
    }
}

/// Single sign-on and the password switch. Refuses to start a server nobody
/// could sign in to, or an SSO setup with no address to come back to.
fn init_sign_in(mut state: AppState) -> anyhow::Result<AppState> {
    let password_login = sticky_notes_server::config::password_login_from_env()?;
    state = state.with_password_login(password_login);
    if let Some(config) = sticky_notes_server::oidc::OidcConfig::from_env()? {
        let Some(public_url) = state.public_url.clone() else {
            anyhow::bail!("single sign-on needs PUBLIC_URL to build its redirect URI");
        };
        let provider = sticky_notes_server::oidc::OidcProvider::new(config, &public_url)?;
        state = state.with_oidc(Arc::new(provider));
    }
    if !password_login && state.oidc.is_none() {
        anyhow::bail!("PASSWORD_LOGIN=false needs single sign-on (OIDC_*) configured");
    }
    Ok(state)
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let arguments: Vec<String> = std::env::args().skip(1).collect();
    match arguments.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        [] => serve().await,
        ["restore"] => list_backups().await,
        ["restore", name] => restore_backup(name).await,
        _ => anyhow::bail!("usage: sticky-notes-server [restore [latest | <backup>]]"),
    }
}

fn backup_config() -> anyhow::Result<Option<BackupConfig>> {
    BackupConfig::from_lookup(|key| std::env::var(key).ok())
}

/// The backup folder, for the `restore` command: needed even with scheduled
/// backups turned off.
fn backup_dir() -> anyhow::Result<PathBuf> {
    std::env::var("BACKUP_DIR")
        .ok()
        .filter(|dir| !dir.trim().is_empty())
        .map(|dir| dir.trim().into())
        .ok_or_else(|| anyhow::anyhow!("BACKUP_DIR is not set"))
}

async fn list_backups() -> anyhow::Result<()> {
    let dir = backup_dir()?;
    let backups = backup::list(&dir).await?;
    if backups.is_empty() {
        println!("no backups in {}", dir.display());
        return Ok(());
    }
    println!("backups in {}, oldest first:", dir.display());
    for backup in backups {
        println!("  {}", backup.name());
    }
    Ok(())
}

async fn restore_backup(name: &str) -> anyhow::Result<()> {
    let dir = backup_dir()?;
    let files = init_file_store(&uploads_path())?;
    let report = backup::restore(Path::new(&db_path()), files.as_ref(), &dir, name).await?;
    println!("restored {}", report.file.display());
    println!("attachments put back: {}", report.restored);
    if report.missing > 0 {
        println!("attachments not found: {}", report.missing);
    }
    if let Some(previous) = report.previous {
        println!("the database it replaced is now {}", previous.display());
    }
    Ok(())
}

fn db_path() -> String {
    std::env::var("DB").unwrap_or_else(|_| "sticky_notes.db".to_string())
}

fn uploads_path() -> String {
    std::env::var("UPLOADS").unwrap_or_else(|_| "uploads".to_string())
}

/// Starts nightly backups when they are configured.
fn start_backups(state: &AppState, db: &str) -> anyhow::Result<()> {
    let Some(config) = backup_config()? else {
        println!("backups: off");
        return Ok(());
    };
    // Never created here: in Docker, a folder that is not mounted would be
    // lost with the container.
    if !config.dir.is_dir() {
        eprintln!(
            "backups: OFF, the folder {} does not exist. Mount or create it to turn them on.",
            config.dir.display()
        );
        return Ok(());
    }
    println!("backups: daily at {} in {}", config.time.format("%H:%M"), config.dir.display());
    backup::spawn_backups(state.clone(), db.into(), config);
    Ok(())
}

async fn serve() -> anyhow::Result<()> {
    let db_path = db_path();
    let uploads = uploads_path();
    let _in_use = backup::lock_database(Path::new(&db_path))?;
    let repo = Arc::new(SqliteRepository::connect(&db_path).await?);
    let file_secret = load_file_secret(repo.as_ref()).await?;
    let files = init_file_store(&uploads)?;
    let managed = ManagedSettings::from_env();
    let mut state = AppState::new(repo, files)
        .with_file_secret(file_secret)
        // The operator's own AI and mail addresses may be private.
        .with_llm(Arc::new(OpenAiCompatLlm::new(&managed)))
        .with_notifiers(notify::default_connectors(&managed))
        .with_managed(managed)
        // The password reset email is the one place the server writes a link
        // to itself, so it needs to be told where it answers.
        .with_public_url(&std::env::var("PUBLIC_URL").unwrap_or_default());
    state = init_sign_in(state)?;
    if let Some(service) = init_transcription().await {
        state = state.with_transcription(service);
    }
    if let Some(service) = init_ocr().await {
        state = state.with_ocr(service);
        // Read whatever is still unread: pictures uploaded while OCR was off
        // or unreachable, and any recognition a restart interrupted. Bounded
        // per start so a large library catches up over several of them
        // instead of flooding the container in one go.
        let state_for_ocr = state.clone();
        tokio::spawn(async move {
            let queued = state_for_ocr.ocr_backlog(OCR_BACKLOG_PER_START).await;
            if queued > 0 {
                sticky_notes_server::telemetry::event(
                    "info",
                    "ocr_backlog_queued",
                    serde_json::json!({ "queued": queued }),
                );
            }
        });
    }
    if let Some(service) = init_search(&db_path).await {
        state = state.with_search(service);
        // Bring the index up to date with existing notes in the background.
        // Only embed notes missing from the index: a normal restart finds them
        // all present (near-zero work), while a fresh/rebuilt index (new DB or
        // an embedding-model switch that dropped the table) embeds everything,
        // and notes skipped while the embedder was down get caught up.
        let state_for_reindex = state.clone();
        tokio::spawn(async move {
            let Some(search) = state_for_reindex.search.clone() else {
                return;
            };
            let already = match search.indexed_note_ids().await {
                Ok(already) => already,
                Err(error) => {
                    state_for_reindex.report_background_failure("startup_index_inventory", &error);
                    Default::default()
                }
            };
            let ids = match state_for_reindex.repo.all_note_ids().await {
                Ok(ids) => ids,
                Err(error) => {
                    state_for_reindex
                        .report_background_failure("startup_note_inventory", &format!("{error:?}"));
                    return;
                }
            };
            let mut queued = 0usize;
            for id in ids {
                if !already.contains(&id) {
                    state_for_reindex.index_note_later(&id);
                    queued += 1;
                }
            }
            sticky_notes_server::telemetry::event(
                "info",
                "semantic_reindex_queued",
                serde_json::json!({ "queued": queued, "already_indexed": already.len() }),
            );
        });
    }
    if let Err(error) = handlers::purge_old_trash(&state).await {
        state.report_background_failure("startup_trash_purge", &format!("status: {error:?}"));
    }
    sticky_notes_server::cleanup::spawn_cleanup_worker(state.clone());
    start_backups(&state, &db_path)?;
    // Due reminders push to each user's configured channels (ntfy, Telegram).
    sticky_notes_server::notify::spawn_reminder_scheduler(state.clone());

    let cors_origin = std::env::var("PUBLIC_URL")
        .ok()
        .filter(|url| !url.trim().is_empty())
        .map(|url| cors_origin_from_public_url(&url))
        .transpose()?;
    let mut app = build_app_with_cors_origin(state, cors_origin);

    let flutter_dir = std::env::var("WEB").unwrap_or_else(|_| "../app/build/web".to_string());
    let next_dir = std::env::var("WEB_NEXT").unwrap_or_else(|_| "../web/out".to_string());
    let force_flutter = std::env::var("FORCE_FLUTTER_WEB")
        .is_ok_and(|value| value == "1" || value.eq_ignore_ascii_case("true"));
    if let Some(directory) = web_client_dir(&flutter_dir, &next_dir, force_flutter) {
        app = mount_web_client(app, directory, serve_index_path(directory));
        println!("serving web client from {directory}");
    }

    let addr = std::env::var("ADDR").unwrap_or_else(|_| "0.0.0.0:8787".to_string());
    let listener = tokio::net::TcpListener::bind(&addr).await?;
    println!("sticky-notes-server listening on http://{addr} (db: {db_path})");
    axum::serve(listener, app).await?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::{inject_api_base, mount_web_client, web_client_dir, web_service};
    use axum::{Router, body::Body, http::Request};
    use tower::ServiceExt;

    #[tokio::test]
    async fn web_client_defaults_to_next_and_can_switch_to_flutter() {
        let root = std::env::temp_dir().join(format!("skippy-web-{}", uuid::Uuid::new_v4()));
        let flutter = root.join("flutter");
        let next = root.join("next");
        std::fs::create_dir_all(&flutter).unwrap();
        std::fs::create_dir_all(&next).unwrap();
        std::fs::write(flutter.join("index.html"), "flutter").unwrap();
        let flutter_dir = flutter.to_str().unwrap();
        let next_dir = next.to_str().unwrap();
        assert_eq!(
            web_client_dir(flutter_dir, next_dir, false),
            Some(flutter_dir)
        );
        std::fs::write(next.join("index.html"), "next").unwrap();

        for (force_flutter, expected) in [(false, "next"), (true, "flutter")] {
            let directory = web_client_dir(flutter_dir, next_dir, force_flutter).unwrap();
            let app = mount_web_client(
                Router::new(),
                directory,
                std::path::Path::new(directory).join("index.html"),
            );
            for path in ["/", "/sso?sso_code=example"] {
                let response = app
                    .clone()
                    .oneshot(Request::builder().uri(path).body(Body::empty()).unwrap())
                    .await
                    .unwrap();
                let body = axum::body::to_bytes(response.into_body(), 32)
                    .await
                    .unwrap();
                assert_eq!(body.as_ref(), expected.as_bytes());
            }
            let response = app
                .oneshot(
                    Request::builder()
                        .uri("/web/sso?sso_code=example")
                        .body(Body::empty())
                        .unwrap(),
                )
                .await
                .unwrap();
            assert_eq!(
                response.status(),
                axum::http::StatusCode::TEMPORARY_REDIRECT
            );
            assert_eq!(response.headers()["location"], "/sso?sso_code=example");
        }
        std::fs::remove_dir_all(root).unwrap();
    }

    #[tokio::test]
    async fn web_responses_enable_wasm_threads() {
        let dir = std::env::temp_dir().join(format!("skippy-web-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir(&dir).unwrap();
        let index = dir.join("index.html");
        std::fs::write(&index, "<html></html>").unwrap();
        let response = web_service(dir.to_str().unwrap(), index)
            .oneshot(Request::builder().uri("/").body(Body::empty()).unwrap())
            .await
            .unwrap();
        assert_eq!(
            response.headers()["cross-origin-opener-policy"],
            "same-origin"
        );
        assert_eq!(
            response.headers()["cross-origin-embedder-policy"],
            "credentialless"
        );
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn injects_before_head_close() {
        let out = inject_api_base(
            "<html><head><title>x</title></head><body></body></html>",
            "https://notes.example.com",
        );
        assert!(out.contains(r#"window.stickyNotesApiBase="https://notes.example.com";"#));
        // Placed inside <head>, before the app's own scripts run.
        let script = out.find("stickyNotesApiBase").unwrap();
        assert!(script < out.find("</head>").unwrap());
    }

    #[test]
    fn escapes_url_so_it_cannot_break_out_of_the_script() {
        let out = inject_api_base("<head></head>", r#"https://x/"</script><script>alert(1)"#);
        // No literal </script> can appear in the injected value, it's \u-escaped.
        let value_end = out.find(";</script>").unwrap();
        assert!(!out[..value_end].contains("</script>"));
        assert!(out.contains("\\u003c"));
    }

    #[test]
    fn falls_back_when_no_head() {
        let out = inject_api_base("<body>app</body>", "http://localhost:8787");
        assert!(out.starts_with("<script>window.stickyNotesApiBase="));
        assert!(out.contains("<body>app</body>"));
    }
}
