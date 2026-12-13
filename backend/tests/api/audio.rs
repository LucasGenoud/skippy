//! Capabilities endpoint and audio transcription.

use crate::helpers::*;
use sticky_notes_server::transcribe::Transcriber;

#[tokio::test]
async fn capabilities_reflect_wired_services() {
    // Nothing wired: both optional features report off (unauthenticated).
    let app = app().await;
    let (status, caps) = send(&app, "GET", "/api/capabilities", None, None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(caps["semantic_search"], json!(false));
    assert_eq!(caps["audio_transcription"], json!(false));
    assert_eq!(caps["image_ocr"], json!(false));
    assert_eq!(
        caps["server_version"],
        json!(sticky_notes_server::SERVER_VERSION)
    );

    let app = build_app(state_with_search().await);
    let (_, caps) = send(&app, "GET", "/api/capabilities", None, None).await;
    assert_eq!(caps["semantic_search"], json!(true));
    assert_eq!(caps["audio_transcription"], json!(false));
    assert_eq!(caps["image_ocr"], json!(false));

    let app = build_app(state_with_transcription().await);
    let (_, caps) = send(&app, "GET", "/api/capabilities", None, None).await;
    assert_eq!(caps["semantic_search"], json!(false));
    assert_eq!(caps["audio_transcription"], json!(true));
    assert_eq!(caps["image_ocr"], json!(false));

    let (state, _) = state_with_ocr("text in a picture").await;
    let app = build_app(state);
    let (_, caps) = send(&app, "GET", "/api/capabilities", None, None).await;
    assert_eq!(caps["image_ocr"], json!(true));
}

#[tokio::test]
async fn audio_note_upload_triggers_transcription() {
    let app = build_app(state_with_transcription().await);
    let (token, _) = register(&app, "ada").await;

    // A fresh audio note carries no transcript yet.
    let note = create_note(&app, &token, json!({"kind": "audio"})).await;
    let id = note["id"].as_str().unwrap().to_string();
    assert_eq!(note["kind"], json!("audio"));
    assert_eq!(note["transcript_status"], json!("none"));

    // Uploading the clip runs Whisper and stores the transcript as content.
    let (status, _) = upload(&app, &token, &id, "audio/webm", b"fake-audio-bytes").await;
    assert_eq!(status, StatusCode::CREATED);
    settle_index().await;

    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("done"));
    assert_eq!(refreshed["content"], json!("transcript of 16 bytes"));
}

#[tokio::test]
async fn audio_note_upload_remains_usable_without_transcription() {
    let app = app().await; // no transcription service wired
    let (token, _) = register(&app, "ada").await;
    let note = create_note(&app, &token, json!({"kind": "audio"})).await;
    let id = note["id"].as_str().unwrap().to_string();

    let (status, _) = upload(&app, &token, &id, "audio/webm", b"audio-only").await;
    assert_eq!(status, StatusCode::CREATED);

    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("none"));
    assert_eq!(refreshed["content"], json!(""));
    assert_eq!(refreshed["attachments"].as_array().unwrap().len(), 1);
}

#[tokio::test]
async fn retry_transcription_validates_and_reruns() {
    let app = build_app(state_with_transcription().await);
    let (token, _) = register(&app, "ada").await;
    let note = create_note(&app, &token, json!({"kind": "audio"})).await;
    let id = note["id"].as_str().unwrap().to_string();

    // Nothing to transcribe yet.
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/transcribe"),
        Some(&token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // With a clip attached, an explicit retry re-runs and lands the transcript.
    upload(&app, &token, &id, "audio/webm", b"hello").await;
    settle_index().await;
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/transcribe"),
        Some(&token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::ACCEPTED);
    settle_index().await;
    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("done"));
    assert_eq!(refreshed["content"], json!("transcript of 5 bytes"));
}

#[tokio::test]
async fn non_audio_upload_leaves_transcript_untouched() {
    let app = build_app(state_with_transcription().await);
    let (token, _) = register(&app, "ada").await;
    // A text note with an image attachment is never transcribed.
    let note = create_note(&app, &token, json!({"title": "hi"})).await;
    let id = note["id"].as_str().unwrap().to_string();
    upload(&app, &token, &id, "image/png", b"\x89PNG\r\n").await;
    settle_index().await;
    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("none"));
    assert_eq!(refreshed["content"], json!(""));
}

#[tokio::test]
async fn transcribe_reports_unavailable_when_disabled() {
    let app = app().await; // no transcription service wired
    let (token, _) = register(&app, "ada").await;
    let note = create_note(&app, &token, json!({"kind": "audio"})).await;
    let id = note["id"].as_str().unwrap().to_string();
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/transcribe"),
        Some(&token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::SERVICE_UNAVAILABLE);
}

#[tokio::test]
async fn audio_upload_skips_transcription_when_turned_off() {
    let app = build_app(state_with_transcription().await);
    let (token, _) = register(&app, "ada").await;
    let (status, _) = send(
        &app,
        "PUT",
        "/api/settings",
        Some(&token),
        Some(json!({"transcribe_audio": false})),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let note = create_note(&app, &token, json!({"kind": "audio"})).await;
    let id = note["id"].as_str().unwrap().to_string();

    // The clip is stored but nobody asked for a transcript.
    let (status, _) = upload(&app, &token, &id, "audio/webm", b"fake-audio-bytes").await;
    assert_eq!(status, StatusCode::CREATED);
    settle_index().await;
    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("none"));
    assert_eq!(refreshed["content"], json!(""));

    // Retry stays available as the way to transcribe one clip on demand.
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/transcribe"),
        Some(&token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::ACCEPTED);
    settle_index().await;
    let refreshed = &list_notes(&app, &token).await[0];
    assert_eq!(refreshed["transcript_status"], json!("done"));
}

#[tokio::test]
async fn whisper_still_starting_keeps_transcription_wired() {
    // Whisper loading a large model is not up when the server starts; the
    // service must still be wired so recordings transcribe once it is.
    let closed = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let url = format!("http://{}", closed.local_addr().unwrap());
    drop(closed);
    let service = sticky_notes_server::transcribe::WhisperService::connect(&url).await;
    assert!(service.is_ok());
}

/// What the fake OpenAI-compatible server received.
#[derive(Default)]
struct SeenTranscription {
    model: String,
    filename: String,
    audio: Vec<u8>,
    authorization: Option<String>,
}

type SeenState = Arc<tokio::sync::Mutex<SeenTranscription>>;

async fn fake_transcription(
    axum::extract::State(seen): axum::extract::State<SeenState>,
    headers: axum::http::HeaderMap,
    mut form: axum::extract::Multipart,
) -> axum::Json<Value> {
    let mut seen = seen.lock().await;
    seen.authorization = headers
        .get("authorization")
        .map(|v| v.to_str().unwrap().to_string());
    while let Some(field) = form.next_field().await.unwrap() {
        match field.name().unwrap() {
            "model" => seen.model = field.text().await.unwrap(),
            "file" => {
                seen.filename = field.file_name().unwrap().to_string();
                seen.audio = field.bytes().await.unwrap().to_vec();
            }
            _ => {}
        }
    }
    axum::Json(json!({ "text": "  bonjour  " }))
}

#[tokio::test]
async fn openai_transcriber_posts_clip_and_reads_text() {
    // Cohere Transcribe on vLLM, or any server speaking the OpenAI shape.
    let seen = SeenState::default();
    let router = Router::new()
        .route(
            "/v1/audio/transcriptions",
            axum::routing::post(fake_transcription),
        )
        .with_state(seen.clone());
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let base = format!("http://{}/v1", listener.local_addr().unwrap());
    tokio::spawn(async move { axum::serve(listener, router).await.unwrap() });

    let service = sticky_notes_server::transcribe::OpenAiTranscriber::connect(
        &base,
        "cohere",
        Some("secret"),
        None,
    )
    .await
    .unwrap();
    let text = service
        .transcribe(b"clip".to_vec(), "memo.webm")
        .await
        .unwrap();

    assert_eq!(text, "bonjour");
    let seen = seen.lock().await;
    assert_eq!(seen.model, "cohere");
    assert_eq!(seen.filename, "memo.webm");
    assert_eq!(seen.audio, b"clip");
    assert_eq!(seen.authorization.as_deref(), Some("Bearer secret"));
}

type SleepLog = Arc<std::sync::Mutex<Vec<String>>>;

const IDLE: std::time::Duration = std::time::Duration::from_millis(100);
const SETTLE: std::time::Duration = std::time::Duration::from_millis(400);

async fn log_call(axum::extract::State(log): axum::extract::State<SleepLog>, uri: axum::http::Uri) {
    let call = uri.path_and_query().unwrap().as_str().to_string();
    log.lock().unwrap().push(call);
}

/// A vLLM without sleep mode: the route is missing.
async fn log_not_found(
    axum::extract::State(log): axum::extract::State<SleepLog>,
    uri: axum::http::Uri,
) -> StatusCode {
    log_call(axum::extract::State(log), uri).await;
    StatusCode::NOT_FOUND
}

/// Answers slower than the idle delay, to show a clip in flight is never
/// put to sleep under.
async fn slow_transcription(
    axum::extract::State(log): axum::extract::State<SleepLog>,
) -> axum::Json<Value> {
    tokio::time::sleep(std::time::Duration::from_millis(300)).await;
    log.lock().unwrap().push("transcribe".to_string());
    axum::Json(json!({ "text": "bonjour" }))
}

/// Serves `router` with the transcription route and returns a transcriber
/// that sleeps after [`IDLE`], plus the calls the server saw.
async fn sleepy_transcriber(
    router: Router<SleepLog>,
) -> (sticky_notes_server::transcribe::OpenAiTranscriber, SleepLog) {
    let log = SleepLog::default();
    let router = router
        .route(
            "/v1/audio/transcriptions",
            axum::routing::post(slow_transcription),
        )
        .with_state(log.clone());
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let base = format!("http://{}/v1", listener.local_addr().unwrap());
    tokio::spawn(async move { axum::serve(listener, router).await.unwrap() });

    let service = sticky_notes_server::transcribe::OpenAiTranscriber::connect(
        &base,
        "cohere",
        None,
        Some(IDLE),
    )
    .await
    .unwrap();
    (service, log)
}

fn sleep_mode_routes() -> Router<SleepLog> {
    Router::new()
        .route("/sleep", axum::routing::post(log_call))
        .route("/wake_up", axum::routing::post(log_call))
}

#[tokio::test]
async fn idle_transcriber_sleeps_and_wakes_vllm() {
    // vLLM sleep mode: idle frees the GPU, a clip wakes it first.
    let (service, log) = sleepy_transcriber(sleep_mode_routes()).await;
    tokio::time::sleep(SETTLE).await;
    assert_eq!(*log.lock().unwrap(), ["/sleep?level=1"]);

    let text = service.transcribe(b"clip".to_vec(), "memo.webm").await;
    assert_eq!(text.unwrap(), "bonjour");
    tokio::time::sleep(SETTLE).await;
    assert_eq!(
        *log.lock().unwrap(),
        ["/sleep?level=1", "/wake_up", "transcribe", "/sleep?level=1"]
    );
}

#[tokio::test]
async fn cancelled_clip_still_lets_vllm_sleep() {
    // A clip dropped mid-request must not count as in flight forever.
    let (service, log) = sleepy_transcriber(sleep_mode_routes()).await;
    tokio::time::sleep(SETTLE).await;

    let clip = service.transcribe(b"clip".to_vec(), "memo.webm");
    let cut_short = std::time::Duration::from_millis(50);
    assert!(tokio::time::timeout(cut_short, clip).await.is_err());
    tokio::time::sleep(SETTLE).await;

    assert_eq!(
        *log.lock().unwrap(),
        ["/sleep?level=1", "/wake_up", "/sleep?level=1"]
    );
}

#[tokio::test]
async fn vllm_without_sleep_mode_is_asked_once() {
    // Without --enable-sleep-mode, /sleep is 404: stop asking.
    let routes = Router::new().route("/sleep", axum::routing::post(log_not_found));
    let (service, log) = sleepy_transcriber(routes).await;
    tokio::time::sleep(SETTLE).await;
    assert_eq!(*log.lock().unwrap(), ["/sleep?level=1"]);

    let text = service.transcribe(b"clip".to_vec(), "memo.webm").await;
    assert_eq!(text.unwrap(), "bonjour");
    tokio::time::sleep(SETTLE).await;
    assert_eq!(*log.lock().unwrap(), ["/sleep?level=1", "transcribe"]);
}

#[tokio::test]
async fn a_transcript_never_replaces_text_already_there() {
    let app = build_app(state_with_transcription().await);
    let (token, _) = register(&app, "ada").await;
    let note = create_note(
        &app,
        &token,
        json!({"kind": "audio", "content": "typed by hand"}),
    )
    .await;
    let id = note["id"].as_str().unwrap().to_string();

    upload(&app, &token, &id, "audio/webm", b"first").await;
    settle_index().await;
    let after_first = "typed by hand\n\ntranscript of 5 bytes";
    assert_eq!(
        list_notes(&app, &token).await[0]["content"],
        json!(after_first)
    );

    // A second clip adds its words below the first one's.
    upload(&app, &token, &id, "audio/webm", b"second clip").await;
    settle_index().await;
    assert_eq!(
        list_notes(&app, &token).await[0]["content"],
        json!(format!("{after_first}\n\ntranscript of 11 bytes"))
    );
}

/// An audio app whose owner set `task` to lay out new transcripts.
async fn formatting_app(
    llm: Arc<dyn sticky_notes_server::llm::Llm>,
    task: &str,
) -> (Router, String) {
    let app = build_app(state_with_transcription().await.with_llm(llm));
    let (token, _) = register(&app, "ada").await;
    let (status, _) = send(
        &app,
        "PUT",
        "/api/settings",
        Some(&token),
        Some(json!({
            "llm_base_url": "http://fake/v1",
            "llm_model": "test-model",
            "llm_transcript_task": task,
        })),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    (app, token)
}

async fn record_clip(app: &Router, token: &str, content: &str) -> Value {
    let note = create_note(app, token, json!({"kind": "audio", "content": content})).await;
    let id = note["id"].as_str().unwrap().to_string();
    upload(app, token, &id, "audio/webm", b"clip").await;
    settle_index().await;
    list_notes(app, token).await[0].clone()
}

#[tokio::test]
async fn a_transcript_task_formats_each_new_transcript() {
    let (llm, calls) = FakeLlm::new(r#"{"title": "Ignored", "content": "Laid out."}"#);
    let (app, token) = formatting_app(llm, "grammar").await;

    let note = record_clip(&app, &token, "typed by hand").await;

    assert_eq!(note["transcript_status"], json!("done"));
    // Only the clip's words go to the model, and typed text stays as written.
    assert_eq!(note["content"], json!("typed by hand\n\nLaid out."));
    assert_eq!(note["title"], json!(""));
    let note_sent = &calls.lock().unwrap()[0][1].content;
    assert!(note_sent.contains("transcript of 4 bytes"), "{note_sent}");
    assert!(!note_sent.contains("typed by hand"), "{note_sent}");
}

#[tokio::test]
async fn a_failing_transcript_task_keeps_the_words_as_heard() {
    let (app, token) = formatting_app(Arc::new(FailLlm), "grammar").await;

    let note = record_clip(&app, &token, "").await;

    assert_eq!(note["transcript_status"], json!("done"));
    assert_eq!(note["content"], json!("transcript of 4 bytes"));
}

#[tokio::test]
async fn an_unknown_transcript_task_asks_no_model() {
    let (llm, calls) = FakeLlm::new(r#"{"title": "", "content": "Laid out."}"#);
    let (app, token) = formatting_app(llm, "deleted-task").await;

    let note = record_clip(&app, &token, "").await;

    assert_eq!(note["content"], json!("transcript of 4 bytes"));
    // Labeling may still ask; formatting never did.
    assert!(
        calls
            .lock()
            .unwrap()
            .iter()
            .all(|call| !call[0].content.contains("You edit one personal note"))
    );
}
