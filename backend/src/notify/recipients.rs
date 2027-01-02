//! Who the operator's mail server may write to.

use serde_json::Value;

use super::text;
use crate::AppState;
use crate::store::RepoResult;

const HOST_KEY: &str = "smtp_host";
const RECIPIENT_KEY: &str = "smtp_to";

/// Blank the email recipient when the operator's mail server would carry the
/// message to an address `user_id` has not confirmed, and return that address.
/// Otherwise an account could send its own words to anyone, in the operator's
/// name. Someone's own mail server is theirs to answer for.
pub async fn hold_unconfirmed(
    state: &AppState,
    user_id: &str,
    settings: &mut Value,
) -> RepoResult<Option<String>> {
    if state.managed.text(HOST_KEY).is_none() {
        return Ok(None);
    }
    let address = text(settings, RECIPIENT_KEY);
    if address.is_empty() || state.repo.is_mail_recipient(user_id, &address).await? {
        return Ok(None);
    }

    settings[RECIPIENT_KEY] = Value::String(String::new());
    Ok(Some(address))
}
