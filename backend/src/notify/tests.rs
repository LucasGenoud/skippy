    use chrono::{DateTime, Utc};

use super::reminders::next_recurring_reminder;
use super::*;
    use crate::models::ChecklistItem;

    fn connectors() -> Vec<Arc<dyn Connector>> {
        default_connectors(&crate::config::ManagedSettings::default())
    }

    #[test]
    fn connector_configured_checks() {
        let ntfy = &connectors()[0];
        let telegram = &connectors()[1];

        let empty = settings_value(None);
        assert!(!ntfy.configured(&empty));
        assert!(!telegram.configured(&empty));
        assert!(notifications_enabled(&empty));

        let s = settings_value(Some(r#"{"ntfy_url":" https://ntfy.sh/t "}"#));
        assert!(ntfy.configured(&s));
        assert!(!telegram.configured(&s));

        // Telegram needs BOTH token and chat id.
        let s = settings_value(Some(r#"{"telegram_bot_token":"123:abc"}"#));
        assert!(!telegram.configured(&s));
        let s = settings_value(Some(
            r#"{"telegram_bot_token":"123:abc","telegram_chat_id":"42",
                "reminder_notifications":false}"#,
        ));
        assert!(telegram.configured(&s));
        assert!(!notifications_enabled(&s));

        // Garbage documents read as unconfigured, not as errors.
        let s = settings_value(Some("not json"));
        assert!(!ntfy.configured(&s));
    }

    #[test]
    fn email_is_configured_by_a_server_a_sender_and_a_recipient() {
        let email = &connectors()[2];
        assert_eq!(email.name(), "email");

        // A server alone delivers to nobody.
        let s = settings_value(Some(r#"{"smtp_host":"mail.example.test"}"#));
        assert!(!email.configured(&s));

        // A recipient still needs someone to send as; the username counts.
        let s = settings_value(Some(
            r#"{"smtp_host":"mail.example.test","smtp_to":"ada@example.test"}"#,
        ));
        assert!(!email.configured(&s));
        let s = settings_value(Some(
            r#"{"smtp_host":"mail.example.test","smtp_to":"ada@example.test",
                "smtp_username":"skippy@example.test"}"#,
        ));
        assert!(email.configured(&s));
    }

    #[test]
    fn smtp_settings_fill_in_the_port_and_the_sender() {
        let parse = |json: &str| parse_smtp_settings(&settings_value(Some(json))).unwrap();

        // Implicit TLS is the default, and so is its port.
        let c = parse(
            r#"{"smtp_host":" mail.example.test ","smtp_to":"ada@example.test",
                "smtp_username":"skippy@example.test","smtp_password":"pw"}"#,
        );
        assert_eq!(c.host, "mail.example.test");
        assert_eq!(c.security, SmtpSecurity::Tls);
        assert_eq!(c.port, 465);
        // No explicit sender: the account being authenticated as is the one
        // the provider will accept mail from anyway.
        assert_eq!(c.from, "skippy@example.test");
        assert_eq!(c.password, "pw");

        // Each mode brings its own standard port, and an explicit one wins.
        let with = |security: &str, port: &str| {
            parse(&format!(
                r#"{{"smtp_host":"h","smtp_to":"a@b.test","smtp_from":"c@d.test",
                     "smtp_security":"{security}","smtp_port":"{port}"}}"#
            ))
        };
        assert_eq!(with("starttls", "").port, 587);
        assert_eq!(with("none", "").port, 25);
        assert_eq!(with("starttls", "2525").port, 2525);
        assert_eq!(with("STARTTLS", "").security, SmtpSecurity::StartTls);
        // An explicit sender wins over the username, and a port that is not a
        // port falls back rather than failing a delivery later.
        let c = with("tls", "not-a-port");
        assert_eq!(c.from, "c@d.test");
        assert_eq!(c.port, 465);
        // An unrecognized mode must never quietly drop encryption.
        assert_eq!(with("plaintext-please", "").security, SmtpSecurity::Tls);
    }

    #[tokio::test]
    async fn email_reports_a_bad_address_instead_of_sending() {
        let email = SmtpConnector::new(true);
        let settings = settings_value(Some(
            r#"{"smtp_host":"mail.example.test","smtp_to":"not-an-address",
                "smtp_from":"skippy@example.test"}"#,
        ));
        let error = email
            .send(
                &settings,
                &Notification {
                    title: "t".into(),
                    body: "b".into(),
                },
            )
            .await
            .expect_err("invalid recipient");
        let message = format!("{error:#}");
        assert!(message.contains("smtp_to"), "{message}");
    }

    #[tokio::test]
    async fn email_over_tls_builds_a_client_and_fails_by_returning() {
        // Guards the branch the fixture-backed tests cannot reach: building
        // the TLS transport. rustls panics rather than erroring when its
        // crypto provider is ambiguous (two providers enabled in one
        // dependency graph), which would surface at 3am inside a sweep. A
        // closed port gets us through construction and no further.
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let port = listener.local_addr().unwrap().port();
        drop(listener);
        for security in ["tls", "starttls"] {
            let settings = settings_value(Some(&format!(
                r#"{{"smtp_host":"127.0.0.1","smtp_port":"{port}","smtp_security":"{security}",
                     "smtp_to":"ada@example.test","smtp_from":"skippy@example.test"}}"#
            )));
            let result = SmtpConnector::new(true)
                .send(
                    &settings,
                    &Notification {
                        title: "t".into(),
                        body: "b".into(),
                    },
                )
                .await;
            assert!(result.is_err(), "{security} reached a closed port");
        }
    }

    #[tokio::test]
    async fn email_refuses_a_private_mail_server_unless_allowed() {
        let settings = settings_value(Some(
            r#"{"smtp_host":"localhost","smtp_security":"none","smtp_to":"ada@example.test",
                "smtp_from":"skippy@example.test"}"#,
        ));
        let notification = Notification {
            title: "t".into(),
            body: "b".into(),
        };
        let error = SmtpConnector::new(false)
            .send(&settings, &notification)
            .await
            .expect_err("private host");
        assert!(
            format!("{error:#}").contains("private service endpoints"),
            "{error:#}"
        );
    }

    #[test]
    fn ntfy_url_splitting() {
        assert_eq!(
            split_ntfy_url("https://ntfy.sh/mytopic"),
            Some(("https://ntfy.sh".into(), "mytopic".into()))
        );
        assert_eq!(
            split_ntfy_url("http://my.host:8080/alerts/"),
            Some(("http://my.host:8080".into(), "alerts".into()))
        );
        // Scheme defaults to https.
        assert_eq!(
            split_ntfy_url("ntfy.sh/mytopic"),
            Some(("https://ntfy.sh".into(), "mytopic".into()))
        );
        // No topic path -> unusable.
        assert_eq!(split_ntfy_url("https://ntfy.sh"), None);
        assert_eq!(split_ntfy_url("https://ntfy.sh/"), None);
        assert_eq!(split_ntfy_url(""), None);
    }

    fn record(title: &str, content: &str, items: Vec<ChecklistItem>) -> NoteRecord {
        NoteRecord {
            collection_id: None,
            workspace_id: "w1".to_string(),
            id: "n1".into(),
            created_by: Some("u1".into()),
            kind: "text".into(),
            title: title.into(),
            content: content.into(),
            items,
            color: "default".into(),
            pattern: crate::models::NO_PATTERN.into(),
            pinned: false,
            archived: false,
            trashed: false,
            position: 0.0,
            grid_span: 1,
            reminder_at: Some("2026-07-17T10:00:00+00:00".into()),
            reminder_repeat: None,
            reminder_fired_at: None,
            transcript_status: "none".into(),
            created_at: String::new(),
            updated_at: String::new(),
            last_editor_id: None,
            stage_id: None,
            stage_position: 0.0,
        }
    }

    #[test]
    fn reminder_rendering() {
        let n = reminder_notification(&record("Water plants", "the ficus too", vec![]));
        assert_eq!(n.title, "Water plants");
        assert_eq!(n.body, "the ficus too");

        // Untitled note falls back; checklist body lists only pending items.
        let items = vec![
            ChecklistItem {
                id: "1".into(),
                text: "milk".into(),
                done: false,
                depth: 0,
            },
            ChecklistItem {
                id: "2".into(),
                text: "bread".into(),
                done: true,
                depth: 0,
            },
            ChecklistItem {
                id: "3".into(),
                text: "eggs".into(),
                done: false,
                depth: 0,
            },
        ];
        let n = reminder_notification(&record("", "", items));
        assert_eq!(n.title, "Reminder");
        assert_eq!(n.body, "milk\neggs");

        // Long content is capped with an ellipsis.
        let long = "x".repeat(2_000);
        let n = reminder_notification(&record("t", &long, vec![]));
        assert_eq!(n.body.chars().count(), 501);
        assert!(n.body.ends_with('…'));
    }

    #[test]
    fn recurrence_advances_past_missed_occurrences() {
        let now = "2026-08-01T12:00:00Z".parse::<DateTime<Utc>>().unwrap();
        assert_eq!(
            next_recurring_reminder("2026-07-29T09:00:00Z", "daily", now).as_deref(),
            Some("2026-08-02T09:00:00+00:00"),
        );
        assert_eq!(
            next_recurring_reminder("2026-01-31T09:00:00Z", "monthly", now).as_deref(),
            Some("2026-08-31T09:00:00+00:00"),
        );
    }
