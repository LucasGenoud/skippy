//! The email connector: reminders and account mail over SMTP.

use std::time::Duration;

use async_trait::async_trait;
use lettre::address::Address;
use lettre::message::Mailbox;
use lettre::message::header::ContentType;
use lettre::transport::smtp::authentication::Credentials;
use lettre::{AsyncSmtpTransport, AsyncTransport, Message, Tokio1Executor};
use serde_json::Value;

use super::{Connector, Notification, text};

/// How the connection to the mail server is protected. The wire values are
/// shared with the client's channel registry.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SmtpSecurity {
    /// Implicit TLS, the whole session encrypted from the first byte (465).
    Tls,
    /// Plain connection upgraded with STARTTLS (587).
    StartTls,
    /// No encryption. For a relay reached over a trusted network only.
    None,
}

impl SmtpSecurity {
    /// Anything unrecognized reads as TLS: an unknown value must never
    /// downgrade a connection that was meant to be encrypted.
    pub fn from_setting(value: &str) -> Self {
        match value.trim().to_ascii_lowercase().as_str() {
            "starttls" => Self::StartTls,
            "none" => Self::None,
            _ => Self::Tls,
        }
    }

    pub fn default_port(self) -> u16 {
        match self {
            Self::Tls => 465,
            Self::StartTls => 587,
            Self::None => 25,
        }
    }
}

/// An SMTP configuration resolved out of a settings document.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SmtpConfig {
    pub host: String,
    pub port: u16,
    pub security: SmtpSecurity,
    pub username: String,
    pub password: String,
    /// Envelope sender. Defaults to the username when that is an address,
    /// which is what most providers expect anyway.
    pub from: String,
    pub to: String,
}

/// Read the SMTP keys out of a settings document, or `None` when the channel
/// is not fully configured. Pure, so the defaulting rules (port from the
/// security mode, sender from the username) are testable on their own.
pub fn parse_smtp_settings(settings: &Value) -> Option<SmtpConfig> {
    let host = text(settings, "smtp_host");
    let to = text(settings, "smtp_to");
    let username = text(settings, "smtp_username");
    let from = match text(settings, "smtp_from") {
        empty if empty.is_empty() => username.clone(),
        from => from,
    };
    if host.is_empty() || to.is_empty() || from.is_empty() {
        return None;
    }
    let security = SmtpSecurity::from_setting(&text(settings, "smtp_security"));
    // A blank or nonsense port falls back to the mode's standard one rather
    // than failing: the field is optional in the UI for exactly that reason.
    let port = text(settings, "smtp_port")
        .parse::<u16>()
        .ok()
        .filter(|port| *port > 0)
        .unwrap_or_else(|| security.default_port());
    Some(SmtpConfig {
        host,
        port,
        security,
        username,
        password: text(settings, "smtp_password"),
        from,
        to,
    })
}

/// Stand-in recipient used only to ask whether the deployment's own mail
/// settings are complete. [`parse_smtp_settings`] insists on a recipient, and
/// the real one is an account's address, known only per request.
const MAIL_PROBE_RECIPIENT: &str = "probe@example.invalid";

/// A settings document for mail the *deployment* sends on its own behalf (the
/// password reset link), addressed to `to`.
///
/// Everything except the recipient comes from the env-pinned keys in
/// [`crate::config::MANAGED_KEYS`]. A signed-out request has no settings
/// document to read, and reading the one belonging to the address being asked
/// about would let a stranger point the server's mail at a relay of their
/// choosing. `None` when the operator has not pinned enough for the server to
/// send anything at all.
pub fn server_mail(managed: &crate::config::ManagedSettings, to: &str) -> Option<Value> {
    let mut settings = serde_json::json!({ "smtp_to": to });
    managed.overlay_onto(&mut settings);
    parse_smtp_settings(&settings).is_some().then_some(settings)
}

/// Whether this deployment can send mail of its own. The recipient is the one
/// part [`server_mail`] cannot answer for, so a placeholder stands in for it.
pub fn server_mail_configured(managed: &crate::config::ManagedSettings) -> bool {
    server_mail(managed, MAIL_PROBE_RECIPIENT).is_some()
}

/// Emails a reminder through the user's (or the operator's) SMTP server.
///
/// Keys: `smtp_host`, `smtp_port`, `smtp_security` (`tls`/`starttls`/`none`),
/// `smtp_username`, `smtp_password`, `smtp_from`, `smtp_to`. Every one of them
/// can be pinned by the operator through [`crate::config::MANAGED_KEYS`], so a
/// deployment with a house mail server leaves each user only their own address
/// to fill in, while a user on a server that pins nothing can bring their own.
pub struct SmtpConnector {
    /// Whether a mail server on a private address is allowed. Passed in rather
    /// than read from the environment on each send so tests can point the
    /// connector at a loopback fixture without touching process-wide state.
    allow_private: bool,
    /// The operator's `SMTP_HOST`, if pinned. No user chose it, so it may be
    /// private whatever `allow_private` says.
    operator_host: Option<String>,
}

impl SmtpConnector {
    pub fn new(allow_private: bool) -> Self {
        Self {
            allow_private,
            operator_host: None,
        }
    }

    pub fn with_operator_host(mut self, managed: &crate::config::ManagedSettings) -> Self {
        self.operator_host = managed.text("smtp_host").map(str::to_string);
        self
    }

    fn allow_private_host(&self, host: &str) -> bool {
        self.allow_private || self.operator_host.as_deref() == Some(host)
    }
}

/// Parse one configured address, naming the field so a typo is actionable.
fn mailbox(field: &str, address: &str, name: Option<&str>) -> anyhow::Result<Mailbox> {
    let parsed: Address = address
        .parse()
        .map_err(|_| anyhow::anyhow!("{field} is not a valid email address: {address}"))?;
    Ok(Mailbox::new(name.map(str::to_string), parsed))
}

#[async_trait]
impl Connector for SmtpConnector {
    fn name(&self) -> &'static str {
        "email"
    }

    fn configured(&self, settings: &Value) -> bool {
        parse_smtp_settings(settings).is_some()
    }

    async fn send(&self, settings: &Value, notification: &Notification) -> anyhow::Result<()> {
        let config = parse_smtp_settings(settings)
            .ok_or_else(|| anyhow::anyhow!("email needs a server, a sender, and a recipient"))?;
        let allow_private = self.allow_private_host(&config.host);
        crate::outbound::ensure_allowed_host(&config.host, config.port, allow_private).await?;

        let subject = match notification.title.trim() {
            "" => "Reminder".to_string(),
            title => title.to_string(),
        };
        // An empty body would arrive as a blank email; the subject is the
        // reminder, so it becomes the text too.
        let body = match notification.body.trim() {
            "" => subject.clone(),
            body => body.to_string(),
        };
        let message = Message::builder()
            .from(mailbox("smtp_from", &config.from, Some("Skippy"))?)
            .to(mailbox("smtp_to", &config.to, None)?)
            .subject(subject)
            .header(ContentType::TEXT_PLAIN)
            .body(body)?;

        let mut builder = match config.security {
            SmtpSecurity::Tls => AsyncSmtpTransport::<Tokio1Executor>::relay(&config.host)?,
            SmtpSecurity::StartTls => {
                AsyncSmtpTransport::<Tokio1Executor>::starttls_relay(&config.host)?
            }
            // Unencrypted, so only reachable at all on a deployment that has
            // opted into private endpoints or is talking to a public relay on
            // port 25 by choice.
            SmtpSecurity::None => {
                AsyncSmtpTransport::<Tokio1Executor>::builder_dangerous(&config.host)
            }
        }
        .port(config.port)
        .timeout(Some(Duration::from_secs(20)));
        if !config.username.is_empty() {
            builder = builder.credentials(Credentials::new(
                config.username.clone(),
                config.password.clone(),
            ));
        }
        // Built per send: the configuration belongs to the user whose reminder
        // this is, so there is no one transport to keep around.
        builder.build().send(message).await?;
        Ok(())
    }
}
