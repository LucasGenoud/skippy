//! Confirming that an address agrees to receive the operator's mail. See
//! [`crate::notify::hold_unconfirmed`] for what it unlocks.

use std::time::Duration;

use axum::Json;
use axum::extract::State;
use axum::http::StatusCode;
use serde::Deserialize;

use crate::AppState;
use crate::auth::AuthUser;
use crate::error::{ApiError, ApiResult};
use crate::notify::{Notification, send_configured, server_mail};

use super::auth::validate_email;

/// Codes one account may ask for.
const USER_CODES: usize = 5;
const USER_CODES_WINDOW: Duration = Duration::from_secs(60 * 60);
/// Codes one address may be sent, whoever asks.
const ADDRESS_CODES: usize = 3;
const ADDRESS_CODES_WINDOW: Duration = Duration::from_secs(60 * 60);
/// Codes the whole server sends, so many accounts cannot do what one may not.
const SERVER_CODES: usize = 60;
const SERVER_CODES_WINDOW: Duration = Duration::from_secs(60 * 60);
/// Guesses at a six-digit code.
const CODE_GUESSES: usize = 5;
const CODE_GUESSES_WINDOW: Duration = Duration::from_secs(15 * 60);

#[derive(Deserialize)]
pub struct EmailCodeRequest {
    email: String,
}

#[derive(Deserialize)]
pub struct ConfirmEmailRequest {
    email: String,
    code: String,
}

/// The addresses the caller has confirmed.
pub async fn confirmed_emails(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
) -> ApiResult<Json<serde_json::Value>> {
    let confirmed = state.repo.mail_recipients(&user_id).await?;
    Ok(Json(serde_json::json!({ "confirmed": confirmed })))
}

/// Mail a code to an address. The message holds nothing the caller wrote.
pub async fn send_email_code(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Json(request): Json<EmailCodeRequest>,
) -> ApiResult<StatusCode> {
    let email = validate_email(&request.email)?;
    let settings = server_mail(&state.managed, &email).ok_or(ApiError::Unavailable(
        "this server has no mail server of its own",
    ))?;
    for (key, maximum, window) in [
        (format!("mail-code-user:{user_id}"), USER_CODES, USER_CODES_WINDOW),
        (format!("mail-code-to:{email}"), ADDRESS_CODES, ADDRESS_CODES_WINDOW),
        ("mail-code".to_string(), SERVER_CODES, SERVER_CODES_WINDOW),
    ] {
        state
            .auth_attempts
            .check(&key, maximum, window)
            .map_err(ApiError::RateLimited)?;
    }

    let code = state.mail_codes.issue(&user_id, &email);
    let errors = send_configured(&state.notifiers, &settings, &code_notification(&code)).await;
    if !errors.is_empty() {
        state.report_background_failure("confirmation_email", &errors.join("; "));
        return Err(ApiError::Upstream("the mail server did not accept the message"));
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn confirm_email(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Json(request): Json<ConfirmEmailRequest>,
) -> ApiResult<StatusCode> {
    let email = validate_email(&request.email)?;
    state
        .auth_attempts
        .check(
            &format!("mail-code-guess:{user_id}"),
            CODE_GUESSES,
            CODE_GUESSES_WINDOW,
        )
        .map_err(ApiError::RateLimited)?;
    if !state.mail_codes.redeem(&user_id, &email, request.code.trim()) {
        return Err(ApiError::Forbidden("this code is wrong or has expired"));
    }
    state.repo.add_mail_recipient(&user_id, &email).await?;
    Ok(StatusCode::NO_CONTENT)
}

fn code_notification(code: &str) -> Notification {
    Notification {
        title: "Your Skippy confirmation code".to_string(),
        body: format!(
            "Enter this code in Skippy to receive reminders at this address:\n\n\
             {code}\n\n\
             It expires in 15 minutes. If you did not ask for it, ignore this message.",
        ),
    }
}
