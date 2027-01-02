//! Reminder push notifications through the connector registry.

use crate::helpers::*;

use async_trait::async_trait;
use sticky_notes_server::config::ManagedSettings;
use sticky_notes_server::notify::{self, Connector, Notification, SmtpConnector};

/// Everything the fake connectors delivered: (channel, destination, title, body).
type SentLog = Arc<std::sync::Mutex<Vec<(String, String, String, String)>>>;

/// A recording connector configured by a single settings key (the same keys
/// the real ntfy/Telegram connectors use, so tests exercise the real
/// settings-document contract with only the HTTP transport faked).
struct FakeChannel {
    name: &'static str,
    key: &'static str,
    log: SentLog,
    fail: bool,
}

#[async_trait]
impl Connector for FakeChannel {
    fn name(&self) -> &'static str {
        self.name
    }

    fn configured(&self, settings: &Value) -> bool {
        settings[self.key]
            .as_str()
            .map(str::trim)
            .is_some_and(|s| !s.is_empty())
    }

    async fn send(&self, settings: &Value, notification: &Notification) -> anyhow::Result<()> {
        if self.fail {
            anyhow::bail!("boom");
        }
        self.log.lock().unwrap().push((
            self.name.to_string(),
            settings[self.key].as_str().unwrap_or_default().to_string(),
            notification.title.clone(),
            notification.body.clone(),
        ));
        Ok(())
    }
}

async fn state_with_notifiers() -> (AppState, SentLog) {
    let log: SentLog = Arc::default();
    let connectors: Vec<Arc<dyn Connector>> = vec![
        Arc::new(FakeChannel {
            name: "ntfy",
            key: "ntfy_url",
            log: log.clone(),
            fail: false,
        }),
        Arc::new(FakeChannel {
            name: "telegram",
            key: "telegram_chat_id",
            log: log.clone(),
            fail: false,
        }),
    ];
    (state().await.with_notifiers(connectors), log)
}

async fn put_settings(app: &Router, token: &str, doc: Value) {
    let (status, _) = send(app, "PUT", "/api/settings", Some(token), Some(doc)).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
}

#[tokio::test]
async fn due_reminders_fire_once_per_configured_participant() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/ada-notes"})).await;
    put_settings(&app, &bob, json!({"telegram_chat_id": "4242"})).await;

    let note = create_note(
        &app,
        &ada,
        json!({
            "title": "Water plants",
            "content": "the ficus too",
            "reminder_at": "2020-01-05T10:00:00Z",
        }),
    )
    .await;
    let id = note["id"].as_str().unwrap();
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/collaborators"),
        Some(&ada),
        Some(json!({"email": "bob@example.test"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    notify::sweep_due_reminders(&state).await;
    {
        let mut sent = log.lock().unwrap();
        sent.sort(); // participant order is not specified
        assert_eq!(
            *sent,
            vec![
                (
                    "ntfy".to_string(),
                    "https://ntfy.sh/ada-notes".to_string(),
                    "Water plants".to_string(),
                    "the ficus too".to_string()
                ),
                (
                    "telegram".to_string(),
                    "4242".to_string(),
                    "Water plants".to_string(),
                    "the ficus too".to_string()
                ),
            ]
        );
    }

    // Fired means fired: the next sweep is quiet.
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);
}

#[tokio::test]
async fn recurring_reminders_deliver_once_then_advance_to_a_future_occurrence() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;

    let note = create_note(
        &app,
        &ada,
        json!({
            "title": "Water plants",
            "reminder_at": "2020-01-05T10:00:00Z",
            "reminder_repeat": "weekly",
        }),
    )
    .await;
    let id = note["id"].as_str().unwrap();

    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);

    let (status, updated) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["reminder_repeat"], "weekly");
    assert_ne!(updated["reminder_at"], "2020-01-05T10:00:00Z");
    let next =
        chrono::DateTime::parse_from_rfc3339(updated["reminder_at"].as_str().unwrap()).unwrap();
    assert!(next > chrono::Utc::now());

    // The advance itself is the delivery claim, so a second sweep cannot
    // re-send the occurrence that was just delivered.
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);
}

#[tokio::test]
async fn a_repeat_after_done_fires_once_and_waits() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;
    let note = create_note(
        &app,
        &ada,
        json!({
            "title": "Water plants",
            "reminder_at": "2020-01-05T10:00:00Z",
            "reminder_repeat": "daily:3:done",
        }),
    )
    .await;
    let path = format!("/api/notes/{}", note["id"].as_str().unwrap());

    notify::sweep_due_reminders(&state).await;
    notify::sweep_due_reminders(&state).await;

    assert_eq!(log.lock().unwrap().len(), 1);
    let (_, waiting) = send(&app, "GET", &path, Some(&ada), None).await;
    assert_eq!(waiting["reminder_at"], "2020-01-05T10:00:00Z");

    // Marking it done moves it on, and the new turn fires in its time.
    let done = json!({"reminder_at": "2020-01-08T10:00:00Z", "reminder_repeat": "daily:3:done"});
    let (status, _) = send(&app, "PATCH", &path, Some(&ada), Some(done)).await;
    assert_eq!(status, StatusCode::OK);
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);
}

#[tokio::test]
async fn a_checklist_item_repeats_by_interval_but_not_after_done() {
    let (state, _) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    let note = create_note(
        &app,
        &ada,
        json!({"kind": "checklist", "items": [{"id": "bins", "text": "Bins", "done": false}]}),
    )
    .await;
    let path = format!("/api/notes/{}/item-reminders/bins", note["id"].as_str().unwrap());
    for (repeat, expected) in [
        ("weekly:2", StatusCode::OK),
        ("weekdays", StatusCode::OK),
        ("weekly:done", StatusCode::BAD_REQUEST),
    ] {
        let body = json!({"reminder_at": "2999-01-01T10:00:00Z", "reminder_repeat": repeat});
        let (status, _) = send(&app, "PUT", &path, Some(&ada), Some(body)).await;
        assert_eq!(status, expected, "{repeat}");
    }
}

#[tokio::test]
async fn rescheduling_a_reminder_fires_again_but_content_edits_do_not() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;

    let note = create_note(
        &app,
        &ada,
        json!({"title": "Call mom", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;
    let id = note["id"].as_str().unwrap();
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);

    // A content edit leaves the fired mark alone.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&ada),
        Some(json!({"content": "and dad"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);

    // Rescheduling (to another due time) clears it -> fires again.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&ada),
        Some(json!({"reminder_at": "2020-02-01T08:00:00Z"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);

    // Clearing the reminder stops everything.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&ada),
        Some(json!({"reminder_at": null})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);
}

#[tokio::test]
async fn reminders_skip_future_trashed_disabled_and_unconfigured() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(
        &app,
        &ada,
        json!({"ntfy_url": "https://ntfy.sh/a", "reminder_notifications": false}),
    )
    .await;

    // Future reminders wait; offsets compare as instants, not strings
    // ("+10:00" sorts before "Z" as text but names a future moment here).
    create_note(
        &app,
        &ada,
        json!({"title": "Future", "reminder_at": "2999-01-01T00:00:00+10:00"}),
    )
    .await;
    // Trashed notes never fire.
    let trashed = create_note(
        &app,
        &ada,
        json!({"title": "Trashed", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;
    let trashed_id = trashed["id"].as_str().unwrap();
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{trashed_id}"),
        Some(&ada),
        Some(json!({"trashed": true})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    // Due, but the user turned notifications off: consumed silently (a
    // later opt-in must not replay old alarms).
    create_note(
        &app,
        &ada,
        json!({"title": "Muted", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;

    notify::sweep_due_reminders(&state).await;
    assert!(log.lock().unwrap().is_empty());

    // Turning notifications back on doesn't resurrect the consumed reminder.
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;
    notify::sweep_due_reminders(&state).await;
    assert!(log.lock().unwrap().is_empty());

    // An offset timestamp that IS past (as an instant) fires despite sorting
    // after "2020-..." UTC strings would suggest nothing; belt and braces for
    // the julianday comparison.
    create_note(
        &app,
        &ada,
        json!({"title": "Offset", "reminder_at": "2020-01-05T10:00:00+10:00"}),
    )
    .await;
    notify::sweep_due_reminders(&state).await;
    let sent = log.lock().unwrap();
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].2, "Offset");
}

#[tokio::test]
async fn checklist_reminders_list_only_pending_items() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;

    create_note(
        &app,
        &ada,
        json!({
            "kind": "checklist",
            "title": "Groceries",
            "items": [
                {"id": "1", "text": "milk", "done": false},
                {"id": "2", "text": "bread", "done": true},
                {"id": "3", "text": "eggs", "done": false},
            ],
            "reminder_at": "2020-01-05T10:00:00Z",
        }),
    )
    .await;
    notify::sweep_due_reminders(&state).await;
    let sent = log.lock().unwrap();
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].3, "milk\neggs");
}

#[tokio::test]
async fn notify_test_endpoint_sends_and_validates() {
    let (ok_state, log) = state_with_notifiers().await;
    let app = build_app(ok_state);
    let (ada, _) = register(&app, "ada").await;

    // Needs auth.
    let (status, _) = send(&app, "POST", "/api/notify/test", None, Some(json!({}))).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);

    // Nothing configured in the probe body -> 400.
    let (status, _) = send(
        &app,
        "POST",
        "/api/notify/test",
        Some(&ada),
        Some(json!({})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    // A configured channel gets a real test message; the body config is used
    // as-is (nothing needs to be saved in settings first).
    let (status, body) = send(
        &app,
        "POST",
        "/api/notify/test",
        Some(&ada),
        Some(json!({"ntfy_url": "https://ntfy.sh/probe"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["ok"], json!(true));
    {
        let sent = log.lock().unwrap();
        assert_eq!(sent.len(), 1);
        assert_eq!(sent[0].0, "ntfy");
        assert_eq!(sent[0].1, "https://ntfy.sh/probe");
    }

    // Failures are a result, not an HTTP error, and name the channel.
    let log: SentLog = Arc::default();
    let failing: Vec<Arc<dyn Connector>> = vec![Arc::new(FakeChannel {
        name: "ntfy",
        key: "ntfy_url",
        log: log.clone(),
        fail: true,
    })];
    let app = build_app(state().await.with_notifiers(failing));
    let (ada, _) = register(&app, "ada").await;
    let (status, body) = send(
        &app,
        "POST",
        "/api/notify/test",
        Some(&ada),
        Some(json!({"ntfy_url": "https://ntfy.sh/probe"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["ok"], json!(false));
    assert!(
        body["error"].as_str().unwrap().contains("ntfy: boom"),
        "{body}"
    );
}

/// A checklist note whose first item is due, so the item sweep has something
/// to find. Returns the note id.
async fn note_with_due_item(app: &Router, token: &str, due: &str) -> String {
    let note = create_note(
        app,
        token,
        json!({
            "kind": "checklist",
            "title": "Groceries",
            "items": [
                {"id": "item-milk", "text": "Milk", "done": false},
                {"id": "item-bread", "text": "Bread", "done": false},
            ],
        }),
    )
    .await;
    let id = note["id"].as_str().unwrap().to_string();
    let (status, _) = send(
        app,
        "PUT",
        &format!("/api/notes/{id}/item-reminders/item-milk"),
        Some(token),
        Some(json!({"reminder_at": due})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    id
}

#[tokio::test]
async fn due_item_reminders_name_the_item_and_fire_once() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/ada"})).await;
    put_settings(&app, &bob, json!({"telegram_chat_id": "4242"})).await;
    let id = note_with_due_item(&app, &ada, "2020-01-05T10:00:00Z").await;
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{id}/collaborators"),
        Some(&ada),
        Some(json!({"email": "bob@example.test"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    notify::sweep_due_item_reminders(&state).await;
    {
        let mut sent = log.lock().unwrap();
        sent.sort();
        // The item leads, the note is context: "Milk" / "Groceries".
        assert_eq!(
            *sent,
            vec![
                (
                    "ntfy".to_string(),
                    "https://ntfy.sh/ada".to_string(),
                    "Milk".to_string(),
                    "Groceries".to_string()
                ),
                (
                    "telegram".to_string(),
                    "4242".to_string(),
                    "Milk".to_string(),
                    "Groceries".to_string()
                ),
            ]
        );
    }

    // Claimed means claimed.
    notify::sweep_due_item_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);
    // And the note's own sweep has nothing to say about it.
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 2);
}

#[tokio::test]
async fn recurring_item_reminders_advance_instead_of_firing_twice() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;
    let note = create_note(
        &app,
        &ada,
        json!({
            "kind": "checklist",
            "title": "Chores",
            "items": [{"id": "bins", "text": "Take the bins out", "done": false}],
        }),
    )
    .await;
    let id = note["id"].as_str().unwrap();
    let (status, _) = send(
        &app,
        "PUT",
        &format!("/api/notes/{id}/item-reminders/bins"),
        Some(&ada),
        Some(json!({"reminder_at": "2020-01-05T10:00:00Z", "reminder_repeat": "weekly"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    notify::sweep_due_item_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);

    let (status, view) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(status, StatusCode::OK);
    let reminder = &view["item_reminders"][0];
    assert_eq!(reminder["reminder_repeat"], "weekly");
    let next =
        chrono::DateTime::parse_from_rfc3339(reminder["reminder_at"].as_str().unwrap()).unwrap();
    assert!(next > chrono::Utc::now(), "{reminder}");

    notify::sweep_due_item_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);
}

#[tokio::test]
async fn item_reminders_skip_future_trashed_and_finished_items() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/a"})).await;

    // Not due yet.
    note_with_due_item(&app, &ada, "2999-01-01T10:00:00Z").await;
    // Due, but in the trash.
    let trashed = note_with_due_item(&app, &ada, "2020-01-05T10:00:00Z").await;
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{trashed}"),
        Some(&ada),
        Some(json!({"trashed": true})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    // Due, but the item was ticked off before it came round.
    let done = note_with_due_item(&app, &ada, "2020-01-05T10:00:00Z").await;
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{done}"),
        Some(&ada),
        Some(json!({"items": [{"id": "item-milk", "text": "Milk", "done": true}]})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    notify::sweep_due_item_reminders(&state).await;
    assert_eq!(*log.lock().unwrap(), vec![]);

    // Restoring the trashed note lets its item reminder come due again: it was
    // never claimed, only skipped.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{trashed}"),
        Some(&ada),
        Some(json!({"trashed": false})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    notify::sweep_due_item_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);
}

// ---------------------------------------------------------------------------
// Email

/// A one-shot SMTP server that speaks just enough of the protocol to accept a
/// single message. Deterministic and local, the same shape as the unfurl and
/// S3 fixtures: the connector is exercised over a real socket instead of being
/// mocked out at the trait.
///
/// Returns the port it is listening on and a handle yielding the transcript
/// (every command line, plus the message body between DATA and its ".").
async fn fake_smtp_server() -> (u16, tokio::task::JoinHandle<Vec<String>>) {
    use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};

    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let port = listener.local_addr().unwrap().port();
    let handle = tokio::spawn(async move {
        let (stream, _) = listener.accept().await.unwrap();
        let (read, mut write) = stream.into_split();
        let mut lines = BufReader::new(read).lines();
        let mut transcript = Vec::new();
        write.write_all(b"220 fake ESMTP\r\n").await.unwrap();
        let mut in_data = false;
        while let Ok(Some(line)) = lines.next_line().await {
            if in_data {
                if line == "." {
                    in_data = false;
                    write.write_all(b"250 queued\r\n").await.unwrap();
                    continue;
                }
                transcript.push(line);
                continue;
            }
            transcript.push(line.clone());
            let upper = line.to_ascii_uppercase();
            let reply: &[u8] = if upper.starts_with("EHLO") {
                // AUTH is advertised so the credentialed path is exercised too.
                b"250-fake greets you\r\n250 AUTH PLAIN LOGIN\r\n"
            } else if upper.starts_with("AUTH") {
                b"235 authenticated\r\n"
            } else if upper.starts_with("DATA") {
                in_data = true;
                b"354 go ahead\r\n"
            } else if upper.starts_with("QUIT") {
                write.write_all(b"221 bye\r\n").await.unwrap();
                break;
            } else {
                b"250 ok\r\n"
            };
            write.write_all(reply).await.unwrap();
        }
        transcript
    });
    (port, handle)
}

/// State whose only connector is a real [`SmtpConnector`] pointed at a
/// loopback fixture (which the private-endpoint policy would otherwise
/// refuse).
async fn state_with_email() -> AppState {
    state()
        .await
        .with_notifiers(vec![Arc::new(SmtpConnector::new(true))])
}

/// Skip the emailed code, for tests about what happens after it.
async fn confirm_address(state: &AppState, user_id: &str) {
    state
        .repo
        .add_mail_recipient(user_id, "ada@example.test")
        .await
        .unwrap();
}

fn smtp_settings(port: u16) -> Value {
    json!({
        "smtp_host": "127.0.0.1",
        "smtp_port": port.to_string(),
        "smtp_security": "none",
        "smtp_username": "skippy@example.test",
        "smtp_password": "hunter22",
        "smtp_to": "ada@example.test",
    })
}

#[tokio::test]
async fn a_due_reminder_arrives_as_email() {
    let (port, server) = fake_smtp_server().await;
    let state = state_with_email().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, smtp_settings(port)).await;

    create_note(
        &app,
        &ada,
        json!({
            "title": "Water plants",
            "content": "the ficus too",
            "reminder_at": "2020-01-05T10:00:00Z",
        }),
    )
    .await;

    notify::sweep_due_reminders(&state).await;
    let transcript = server.await.unwrap().join("\n");

    // The envelope: authenticated as the configured account, addressed to the
    // one the user asked for. No explicit sender was set, so the username is
    // who it comes from.
    assert!(transcript.contains("AUTH "), "{transcript}");
    assert!(
        transcript.contains("MAIL FROM:<skippy@example.test>"),
        "{transcript}"
    );
    assert!(
        transcript.contains("RCPT TO:<ada@example.test>"),
        "{transcript}"
    );
    // The reminder itself: the note's title as the subject, its content as the
    // body, exactly what the other channels send.
    assert!(transcript.contains("Subject: Water plants"), "{transcript}");
    assert!(transcript.contains("the ficus too"), "{transcript}");
    assert!(
        transcript.contains("From: Skippy <skippy@example.test>"),
        "{transcript}"
    );
}

#[tokio::test]
async fn an_item_reminder_emails_the_item_over_its_note() {
    let (port, server) = fake_smtp_server().await;
    let state = state_with_email().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, smtp_settings(port)).await;
    note_with_due_item(&app, &ada, "2020-01-05T10:00:00Z").await;

    notify::sweep_due_item_reminders(&state).await;
    let transcript = server.await.unwrap().join("\n");

    assert!(transcript.contains("Subject: Milk"), "{transcript}");
    assert!(transcript.contains("Groceries"), "{transcript}");
}

#[tokio::test]
async fn a_server_managed_mail_server_reaches_the_sweep() {
    // The gap this closes: the sweep used to read the stored settings document
    // straight, so an operator-pinned channel would apply everywhere in the
    // app except where reminders are actually delivered.
    let (port, server) = fake_smtp_server().await;
    let managed = ManagedSettings::from_lookup(|key| match key {
        "SMTP_HOST" => Some("127.0.0.1".to_string()),
        "SMTP_PORT" => Some(port.to_string()),
        "SMTP_SECURITY" => Some("none".to_string()),
        "SMTP_FROM" => Some("skippy@example.test".to_string()),
        _ => None,
    });
    let state = state_with_email().await.with_managed(managed);
    let app = build_app(state.clone());
    let (ada, ada_id) = register(&app, "ada").await;
    confirm_address(&state, &ada_id).await;
    // The user configures nothing but their own address; everything else is
    // the deployment's.
    put_settings(&app, &ada, json!({"smtp_to": "ada@example.test"})).await;

    create_note(
        &app,
        &ada,
        json!({"title": "Renew passport", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;

    notify::sweep_due_reminders(&state).await;
    let transcript = server.await.unwrap().join("\n");
    assert!(
        transcript.contains("RCPT TO:<ada@example.test>"),
        "{transcript}"
    );
    assert!(
        transcript.contains("Subject: Renew passport"),
        "{transcript}"
    );
    // Nothing was authenticated: the pinned server names no credentials.
    assert!(!transcript.contains("AUTH "), "{transcript}");
}

#[tokio::test]
async fn a_server_managed_private_mail_server_needs_no_opt_in() {
    // A mail server the operator pinned on a private address is theirs, not
    // a user's, so it needs no ALLOW_PRIVATE_USER_ENDPOINTS.
    let (port, server) = fake_smtp_server().await;
    let managed = || {
        ManagedSettings::from_lookup(|key| match key {
            "SMTP_HOST" => Some("127.0.0.1".to_string()),
            "SMTP_PORT" => Some(port.to_string()),
            "SMTP_SECURITY" => Some("none".to_string()),
            "SMTP_FROM" => Some("skippy@example.test".to_string()),
            _ => None,
        })
    };
    let state = state()
        .await
        .with_notifiers(notify::default_connectors(&managed()))
        .with_managed(managed());
    let app = build_app(state.clone());
    let (ada, ada_id) = register(&app, "ada").await;
    confirm_address(&state, &ada_id).await;
    put_settings(&app, &ada, json!({"smtp_to": "ada@example.test"})).await;

    create_note(
        &app,
        &ada,
        json!({"title": "Renew passport", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;

    notify::sweep_due_reminders(&state).await;
    // A refused send never reaches the fixture, which would then wait forever.
    let transcript = tokio::time::timeout(std::time::Duration::from_secs(5), server)
        .await
        .expect("the reminder reached the mail server")
        .unwrap()
        .join("\n");
    assert!(
        transcript.contains("Subject: Renew passport"),
        "{transcript}"
    );
}

#[tokio::test]
async fn the_probe_sends_through_the_managed_mail_server() {
    let (port, server) = fake_smtp_server().await;
    let managed = ManagedSettings::from_lookup(|key| match key {
        "SMTP_HOST" => Some("127.0.0.1".to_string()),
        "SMTP_PORT" => Some(port.to_string()),
        "SMTP_SECURITY" => Some("none".to_string()),
        "SMTP_FROM" => Some("skippy@example.test".to_string()),
        _ => None,
    });
    let state = state_with_email().await.with_managed(managed);
    let app = build_app(state.clone());
    let (ada, ada_id) = register(&app, "ada").await;
    confirm_address(&state, &ada_id).await;

    // The client sends only what it holds: the locked fields are blank on its
    // side, so without the overlay this would be "configure a channel first".
    let (status, body) = send(
        &app,
        "POST",
        "/api/notify/test",
        Some(&ada),
        Some(json!({"smtp_to": "ada@example.test"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{body}");
    assert_eq!(body["ok"], json!(true), "{body}");
    let transcript = server.await.unwrap().join("\n");
    assert!(
        transcript.contains("RCPT TO:<ada@example.test>"),
        "{transcript}"
    );
}

#[tokio::test]
async fn an_assignee_is_told_once_and_only_by_someone_else() {
    let (state, log) = state_with_notifiers().await;
    let app = build_app(state);
    let (ada, ada_id) = register(&app, "ada").await;
    let (bob, bob_id) = register(&app, "bob").await;
    put_settings(&app, &ada, json!({"ntfy_url": "https://ntfy.sh/ada"})).await;
    put_settings(&app, &bob, json!({"ntfy_url": "https://ntfy.sh/bob"})).await;
    let note = create_note(&app, &ada, json!({"title": "Groceries"})).await;
    let path = format!("/api/notes/{}", note["id"].as_str().unwrap());
    let (status, _) = send(
        &app,
        "POST",
        &format!("{path}/collaborators"),
        Some(&ada),
        Some(json!({"email": test_email("bob")})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // To herself, to bob, to bob again, and an edit that leaves him there.
    for body in [
        json!({"assignee_id": ada_id}),
        json!({"assignee_id": bob_id}),
        json!({"assignee_id": bob_id}),
        json!({"color": "teal"}),
    ] {
        let (status, _) = send(&app, "PATCH", &path, Some(&ada), Some(body)).await;
        assert_eq!(status, StatusCode::OK);
    }

    settle_labeling().await;
    assert_eq!(
        *log.lock().unwrap(),
        vec![(
            "ntfy".to_string(),
            "https://ntfy.sh/bob".to_string(),
            "ada assigned you a note".to_string(),
            "Groceries".to_string()
        )]
    );
}

/// RUSTSEC-2026-0650: serde_json's own marker key used to slip past its depth
/// limit and overflow the stack, which takes the whole server down.
#[tokio::test]
async fn deeply_nested_json_is_refused() {
    const LAYERS: usize = 400;
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let mut nested = "1".to_string();
    for _ in 0..LAYERS {
        let text = format!("{}{nested}{}", "[".repeat(120), "]".repeat(120))
            .replace('\\', "\\u005c")
            .replace('"', "\\u0022");
        nested = format!(r#"{{"$serde_json::private::RawValue":"{text}"}}"#);
    }
    let request = Request::builder()
        .method("POST")
        .uri("/api/notify/test")
        .header(header::AUTHORIZATION, format!("Bearer {ada}"))
        .header(header::CONTENT_TYPE, "application/json")
        .body(Body::from(nested))
        .unwrap();
    let response = app.clone().oneshot(request).await.unwrap();
    assert!(response.status().is_client_error());
}

/// What an operator pins to lend everyone a mail server.
fn lent_mail_server() -> ManagedSettings {
    ManagedSettings::from_lookup(|key| match key {
        "SMTP_HOST" => Some("mail.example.test".to_string()),
        "SMTP_FROM" => Some("skippy@example.test".to_string()),
        _ => None,
    })
}

async fn state_with_lent_mail() -> (AppState, SentLog) {
    let log: SentLog = Arc::default();
    let email: Arc<dyn Connector> = Arc::new(FakeChannel {
        name: "email",
        key: "smtp_to",
        log: log.clone(),
        fail: false,
    });
    let state = state()
        .await
        .with_notifiers(vec![email])
        .with_managed(lent_mail_server());
    (state, log)
}

/// The operator's mail server must not carry a user's words to an address that
/// never agreed to them.
#[tokio::test]
async fn the_servers_mail_goes_only_to_confirmed_addresses() {
    let (state, log) = state_with_lent_mail().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    put_settings(&app, &ada, json!({"smtp_to": "stranger@example.test"})).await;
    create_note(
        &app,
        &ada,
        json!({"title": "Buy my pills", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;

    notify::sweep_due_reminders(&state).await;
    let (_, body) = send(
        &app,
        "POST",
        "/api/notify/test",
        Some(&ada),
        Some(json!({"smtp_to": "stranger@example.test"})),
    )
    .await;

    assert_eq!(body["ok"], json!(false), "{body}");
    assert!(log.lock().unwrap().is_empty(), "{:?}", log.lock().unwrap());
}

async fn post(app: &Router, token: &str, path: &str, body: Value) -> StatusCode {
    send(app, "POST", path, Some(token), Some(body)).await.0
}

/// The six digits out of the last message sent.
fn emailed_code(log: &SentLog) -> String {
    let sent = log.lock().unwrap();
    let (_, _, _, body) = sent.last().expect("a code was sent");
    body.split_whitespace()
        .find(|word| word.len() == 6 && word.bytes().all(|b| b.is_ascii_digit()))
        .expect("the message carries a code")
        .to_string()
}

#[tokio::test]
async fn a_code_from_the_message_confirms_the_address() {
    let (state, log) = state_with_lent_mail().await;
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let address = "Ada@Example.test";

    let asked = post(&app, &ada, "/api/notify/email/code", json!({"email": address})).await;
    assert_eq!(asked, StatusCode::NO_CONTENT);
    let code = emailed_code(&log);

    // Only for the account that asked, and only for the address it went to.
    let confirm = "/api/notify/email/confirm";
    let by_bob = post(&app, &bob, confirm, json!({"email": address, "code": code})).await;
    assert_eq!(by_bob, StatusCode::FORBIDDEN);
    let other = json!({"email": "stranger@example.test", "code": code});
    assert_eq!(post(&app, &ada, confirm, other).await, StatusCode::FORBIDDEN);

    let right = json!({"email": address, "code": code});
    assert_eq!(post(&app, &ada, confirm, right.clone()).await, StatusCode::NO_CONTENT);
    assert_eq!(post(&app, &ada, confirm, right).await, StatusCode::FORBIDDEN);
    let (_, body) = send(&app, "GET", "/api/notify/email", Some(&ada), None).await;
    assert_eq!(body, json!({"confirmed": ["ada@example.test"]}));

    log.lock().unwrap().clear();
    put_settings(&app, &ada, json!({"smtp_to": address})).await;
    create_note(
        &app,
        &ada,
        json!({"title": "Water plants", "reminder_at": "2020-01-05T10:00:00Z"}),
    )
    .await;
    notify::sweep_due_reminders(&state).await;
    assert_eq!(log.lock().unwrap().len(), 1);
}

#[tokio::test]
async fn confirmation_codes_are_limited() {
    let (state, _) = state_with_lent_mail().await;
    let app = build_app(state);
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let code = "/api/notify/email/code";
    let to_victim = json!({"email": "victim@example.test"});

    // Three to one address, whoever asks.
    for token in [&ada, &ada, &bob] {
        assert_eq!(post(&app, token, code, to_victim.clone()).await, StatusCode::NO_CONTENT);
    }
    assert_eq!(post(&app, &bob, code, to_victim).await, StatusCode::TOO_MANY_REQUESTS);

    // And five guesses at a code.
    let guess = json!({"email": "victim@example.test", "code": "nope"});
    for _ in 0..5 {
        let status = post(&app, &ada, "/api/notify/email/confirm", guess.clone()).await;
        assert_eq!(status, StatusCode::FORBIDDEN);
    }
    let status = post(&app, &ada, "/api/notify/email/confirm", guess).await;
    assert_eq!(status, StatusCode::TOO_MANY_REQUESTS);
}

/// Someone's own mail server is theirs to answer for.
#[tokio::test]
async fn codes_need_a_mail_server_of_the_operators() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let body = json!({"email": "ada@example.test"});
    let status = post(&app, &ada, "/api/notify/email/code", body).await;
    assert_eq!(status, StatusCode::SERVICE_UNAVAILABLE);
}
