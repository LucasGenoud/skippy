//! Speech, image text and embedding services an account brings itself: whose
//! service a workspace uses, and what happens when it changes.

use std::sync::Mutex;

use async_trait::async_trait;

use crate::helpers::*;
use sticky_notes_server::ocr::ImageOcr;
use sticky_notes_server::search::{EmbedConfig, TextEmbedder};
use sticky_notes_server::services::{OcrConfig, ServiceConnector, TranscribeConfig};
use sticky_notes_server::transcribe::Transcriber;

/// A service that names itself in its output, and is down when its address
/// says so.
struct Named(String);

#[async_trait]
impl Transcriber for Named {
    async fn transcribe(&self, _audio: Vec<u8>, _filename: &str) -> anyhow::Result<String> {
        if self.0.contains("down") {
            anyhow::bail!("connection refused");
        }
        Ok(format!("heard by {}", self.0))
    }
}

#[async_trait]
impl ImageOcr for Named {
    async fn recognize(&self, _image: Vec<u8>, _filename: &str) -> anyhow::Result<String> {
        Ok(format!("read by {}", self.0))
    }
}

#[async_trait]
impl TextEmbedder for Named {
    async fn embed(&self, texts: Vec<String>) -> anyhow::Result<Vec<Vec<f32>>> {
        HashEmbedder.embed(texts).await
    }
    fn model_name(&self) -> &str {
        &self.0
    }
    fn dims(&self) -> usize {
        HASH_EMBED_DIMS
    }
}

#[derive(Default)]
struct FakeConnector {
    /// The addresses that were handed text to embed.
    embedders: Mutex<Vec<String>>,
}

#[async_trait]
impl ServiceConnector for FakeConnector {
    fn transcriber(&self, config: &TranscribeConfig) -> Arc<dyn Transcriber> {
        let (TranscribeConfig::OpenAi { base_url, .. } | TranscribeConfig::Whisper { base_url }) =
            config;
        Arc::new(Named(base_url.clone()))
    }

    fn ocr(&self, config: &OcrConfig) -> Arc<dyn ImageOcr> {
        Arc::new(Named(config.base_url.clone()))
    }

    async fn embedder(&self, config: &EmbedConfig) -> anyhow::Result<Arc<dyn TextEmbedder>> {
        if config.base_url.contains("down") {
            anyhow::bail!("connection refused");
        }
        self.embedders.lock().unwrap().push(config.base_url.clone());
        Ok(Arc::new(Named(config.model.clone())))
    }
}

/// A server that provides no service of its own.
async fn bare_state() -> (AppState, Arc<FakeConnector>) {
    let connector = Arc::new(FakeConnector::default());
    let index = Arc::new(SqliteVectorIndex::connect(":memory:").await.unwrap());
    let state = state()
        .await
        .with_search(Arc::new(SearchService::from_config(None, index)))
        .with_connector(connector.clone());
    (state, connector)
}

async fn save_settings(app: &Router, token: &str, settings: Value) {
    let (status, body) = send(app, "PUT", "/api/settings", Some(token), Some(settings)).await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");
}

async fn team_of(app: &Router, owner: &str, member: &str) -> String {
    let (_, body) = send(
        app,
        "POST",
        "/api/workspaces",
        Some(owner),
        Some(json!({"name": "Team"})),
    )
    .await;
    let id = body["id"].as_str().unwrap().to_string();
    let (status, _) = send(
        app,
        "POST",
        &format!("/api/workspaces/{id}/members"),
        Some(owner),
        Some(json!({"email": test_email(member)})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    id
}

async fn set_switches(app: &Router, owner: &str, workspace: &str, switches: Value) -> Value {
    let (status, body) = send(
        app,
        "PATCH",
        &format!("/api/workspaces/{workspace}"),
        Some(owner),
        Some(json!({ "ai": switches })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{body}");
    body
}

async fn found(app: &Router, token: &str, query: &str) -> Vec<String> {
    let path = format!("/api/search?q={query}");
    let (status, hits) = send(app, "GET", &path, Some(token), None).await;
    assert_eq!(status, StatusCode::OK, "{hits}");
    hits.as_array()
        .unwrap()
        .iter()
        .map(|hit| hit["note_id"].as_str().unwrap().to_string())
        .collect()
}

async fn note_id(app: &Router, token: &str, payload: Value) -> String {
    let note = create_note(app, token, payload).await;
    note["id"].as_str().unwrap().to_string()
}

async fn record_clip(app: &Router, token: &str, workspace: Option<&str>) -> Value {
    let id = note_id(
        app,
        token,
        json!({"kind": "audio", "workspace_id": workspace}),
    )
    .await;
    let (status, _) = upload(app, token, &id, "audio/webm", b"clip").await;
    assert_eq!(status, StatusCode::CREATED);
    settle_index().await;
    let (_, note) = send(app, "GET", &format!("/api/notes/{id}"), Some(token), None).await;
    note
}

#[tokio::test]
async fn members_clips_go_to_the_owners_speech_service() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let team = team_of(&app, &ada, "bob").await;
    let settings = json!({"transcribe_url": "http://adas/v1", "transcribe_model": "m"});
    save_settings(&app, &ada, settings).await;

    let shared = record_clip(&app, &bob, Some(&team)).await;
    assert_eq!(shared["content"], "heard by http://adas/v1");
    let own = record_clip(&app, &bob, None).await;
    assert_eq!(own["transcript_status"], "none", "bob set up nothing");

    set_switches(&app, &ada, &team, json!({"transcription": false})).await;
    let off = record_clip(&app, &bob, Some(&team)).await;
    assert_eq!(off["transcript_status"], "none");
}

#[tokio::test]
async fn an_accounts_own_service_wins_over_the_servers() {
    let (state, _) = bare_state().await;
    let app = build_app(state.with_transcription(Arc::new(FakeTranscriber)));
    let (ada, _) = register(&app, "ada").await;

    let before = record_clip(&app, &ada, None).await;
    assert_eq!(before["content"], "transcript of 4 bytes");
    let settings = json!({"transcribe_url": "http://adas", "transcribe_type": "whisper"});
    save_settings(&app, &ada, settings).await;
    let after = record_clip(&app, &ada, None).await;
    assert_eq!(after["content"], "heard by http://adas");
}

#[tokio::test]
async fn setting_up_image_text_reads_the_pictures_already_there() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let id = note_id(&app, &ada, json!({"title": "receipt"})).await;
    upload(&app, &ada, &id, "image/png", b"\x89PNG\r\nfake").await;
    settle_ocr().await;

    save_settings(&app, &ada, json!({"ocr_url": "http://ocr"})).await;
    settle_ocr().await;
    let (_, note) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(note["attachments"][0]["ocr_text"], "read by http://ocr");
}

#[tokio::test]
async fn search_follows_the_model_each_owner_sets() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let team = team_of(&app, &ada, "bob").await;
    let adas = note_id(
        &app,
        &ada,
        json!({"title": "milk run", "workspace_id": team}),
    )
    .await;
    let bobs = note_id(&app, &bob, json!({"title": "milk shake"})).await;
    let (status, _) = send(&app, "GET", "/api/search?q=milk", Some(&bob), None).await;
    assert_eq!(status, StatusCode::SERVICE_UNAVAILABLE);

    // Setting a model embeds the notes already there, for everyone in Team.
    let settings = json!({"embed_url": "http://adas", "embed_model": "a"});
    save_settings(&app, &ada, settings).await;
    settle_index().await;
    assert_eq!(found(&app, &bob, "milk").await, [adas.as_str()]);

    // Two models side by side answer one search.
    let settings = json!({"embed_url": "http://bobs", "embed_model": "b"});
    save_settings(&app, &bob, settings).await;
    settle_index().await;
    let mut both = found(&app, &bob, "milk").await;
    both.sort();
    let mut expected = vec![adas.clone(), bobs.clone()];
    expected.sort();
    assert_eq!(both, expected);

    // One of them going down costs only its own notes.
    save_settings(&app, &ada, json!({"embed_url": "http://down"})).await;
    settle_index().await;
    assert_eq!(found(&app, &bob, "milk").await, [bobs]);

    // A new model re-embeds, and a new note joins it.
    let settings = json!({"embed_url": "http://adas", "embed_model": "c"});
    save_settings(&app, &ada, settings).await;
    settle_index().await;
    assert_eq!(found(&app, &ada, "milk").await, [adas]);
}

#[tokio::test]
async fn turning_search_off_empties_the_index_and_on_refills_it() {
    let (state, _) = bare_state().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    save_settings(&app, &ada, json!({"embed_url": "http://adas"})).await;
    let id = note_id(&app, &ada, json!({"title": "milk"})).await;
    settle_index().await;
    let index = state.search.as_ref().unwrap();
    assert!(index.indexed_note_ids().await.unwrap().contains(&id));

    set_default_workspace_ai(&app, &ada, json!({"search": false})).await;
    settle_index().await;
    assert!(index.indexed_note_ids().await.unwrap().is_empty());

    set_default_workspace_ai(&app, &ada, json!({"search": true})).await;
    settle_index().await;
    assert!(index.indexed_note_ids().await.unwrap().contains(&id));
}

#[tokio::test]
async fn a_client_that_does_not_know_services_leaves_them_alone() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    save_settings(&app, &ada, json!({"ocr_url": "http://ocr", "theme": "dark"})).await;

    save_settings(&app, &ada, json!({"accent": "#ff0000"})).await;
    let (_, saved) = send(&app, "GET", "/api/settings", Some(&ada), None).await;
    assert_eq!(saved, json!({"ocr_url": "http://ocr", "accent": "#ff0000"}));

    save_settings(&app, &ada, json!({"ocr_url": ""})).await;
    let (_, saved) = send(&app, "GET", "/api/settings", Some(&ada), None).await;
    assert_eq!(saved["ocr_url"], "");
}

#[tokio::test]
async fn an_outage_keeps_the_index() {
    let (state, _) = bare_state().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    save_settings(&app, &ada, json!({"embed_url": "http://adas"})).await;
    let id = note_id(&app, &ada, json!({"title": "milk"})).await;
    settle_index().await;

    save_settings(&app, &ada, json!({"embed_url": "http://down"})).await;
    settle_index().await;
    let index = state.search.as_ref().unwrap();
    assert!(index.indexed_note_ids().await.unwrap().contains(&id));
    let (_, stats) = send(&app, "GET", "/api/search/stats", Some(&ada), None).await;
    assert_eq!(stats["enabled"], true);
    assert_eq!(stats["error"], "the embedding service did not answer");
}

#[tokio::test]
async fn a_stranger_naming_a_workspace_never_reaches_its_service() {
    let (state, connector) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let (eve, _) = register(&app, "eve").await;
    let (_, body) = send(&app, "GET", "/api/workspaces", Some(&ada), None).await;
    let home = body[0]["id"].as_str().unwrap();
    // Set after the catch-up of an empty workspace, which connects by itself.
    save_settings(&app, &ada, json!({"embed_url": "http://adas"})).await;
    settle_index().await;
    connector.embedders.lock().unwrap().clear();

    let path = format!("/api/search?q=milk&workspace_id={home}");
    let (status, hits) = send(&app, "GET", &path, Some(&eve), None).await;
    assert_eq!((status, hits), (StatusCode::OK, json!([])));
    assert!(connector.embedders.lock().unwrap().is_empty());
}

#[tokio::test]
async fn members_see_what_is_ready_but_never_where_it_runs() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let team = team_of(&app, &ada, "bob").await;
    let settings = json!({"embed_url": "http://adas", "embed_api_key": "sk-secret"});
    save_settings(&app, &ada, settings).await;

    let (_, body) = send(&app, "GET", "/api/workspaces", Some(&bob), None).await;
    let shared = body.as_array().unwrap().iter().find(|w| w["id"] == team);
    let ai = &shared.unwrap()["ai"];
    assert_eq!(ai["search_ready"], true);
    assert_eq!(ai["transcription_ready"], false);
    assert_eq!(ai["image_text_ready"], false);
    assert_eq!(ai["search"], true);
    let text = body.to_string();
    assert!(!text.contains("sk-secret") && !text.contains("http://adas"));
}

#[tokio::test]
async fn a_service_is_tested_before_it_is_saved() {
    let (state, _) = bare_state().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let test = |service: &'static str, settings: Value| {
        let (app, ada) = (app.clone(), ada.clone());
        async move {
            let body = json!({"service": service, "settings": settings});
            send(&app, "POST", "/api/services/test", Some(&ada), Some(body)).await
        }
    };

    let (_, ok) = test("image_text", json!({"ocr_url": "http://ocr"})).await;
    assert_eq!(ok, json!({"ok": true}));
    let (_, ok) = test("search", json!({"embed_url": "http://e"})).await;
    assert_eq!(ok, json!({"ok": true}));
    let down = json!({"transcribe_url": "http://down", "transcribe_type": "whisper"});
    let (status, failed) = test("transcription", down).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(failed["error"], "connection refused");
    let (status, _) = test("transcription", json!({"transcribe_url": "http://x"})).await;
    assert_eq!(status, StatusCode::BAD_REQUEST, "no model named");
}

/// The real client refuses the private network to an address a user typed.
#[tokio::test]
async fn a_typed_private_address_is_refused() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    for (service, settings) in [
        ("search", json!({"embed_url": "http://127.0.0.1:9"})),
        ("image_text", json!({"ocr_url": "http://127.0.0.1:9"})),
        (
            "transcription",
            json!({"transcribe_url": "http://127.0.0.1:9", "transcribe_type": "whisper"}),
        ),
    ] {
        let body = json!({"service": service, "settings": settings});
        let (_, result) = send(&app, "POST", "/api/services/test", Some(&ada), Some(body)).await;
        let error = result["error"].as_str().unwrap();
        assert!(error.contains("private"), "{service}: {error}");
    }
}
