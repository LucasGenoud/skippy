//! Personal access tokens: the credential an MCP client uses in place of a
//! signed-in session. Managed only from a session, so a token cannot mint or
//! revoke tokens.

use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;

use crate::AppState;
use crate::auth::AuthUser;
use crate::error::{ApiError, ApiResult};
use crate::models::{ApiTokenView, CreateApiToken, CreatedApiToken, TokenScope, UpdateApiToken};

use super::{new_id, new_token};

/// Marks a secret as a Skippy token wherever it ends up pasted.
const SECRET_PREFIX: &str = "skp_";
const MAX_NAME_CHARS: usize = 80;
const MAX_TOKENS_PER_USER: usize = 50;

pub async fn list_api_tokens(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
) -> ApiResult<Json<Vec<ApiTokenView>>> {
    Ok(Json(state.repo.api_tokens_for_user(&user_id).await?))
}

pub async fn create_api_token(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Json(body): Json<CreateApiToken>,
) -> ApiResult<(StatusCode, Json<CreatedApiToken>)> {
    let name = body.name.trim();
    if name.is_empty() || name.chars().count() > MAX_NAME_CHARS {
        return Err(ApiError::BadRequest(format!(
            "token name must be 1 to {MAX_NAME_CHARS} characters"
        )));
    }
    let scope = parse_scope(&body.scope)?;
    let single = body.workspace_id.filter(|id| !id.trim().is_empty());
    let workspace_ids = body.workspace_ids.or_else(|| single.map(|id| vec![id]));
    if let Some(ids) = &workspace_ids {
        check_reach(&state, &user_id, ids).await?;
    }
    if state.repo.api_tokens_for_user(&user_id).await?.len() >= MAX_TOKENS_PER_USER {
        return Err(ApiError::BadRequest(format!(
            "an account can hold at most {MAX_TOKENS_PER_USER} tokens"
        )));
    }

    let secret = format!("{SECRET_PREFIX}{}", new_token());
    let token = state
        .repo
        .create_api_token(&new_id(), &user_id, name, scope, workspace_ids.as_deref(), &secret)
        .await?;
    Ok((StatusCode::CREATED, Json(CreatedApiToken { token, secret })))
}

pub async fn update_api_token(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Path(id): Path<String>,
    Json(body): Json<UpdateApiToken>,
) -> ApiResult<Json<ApiTokenView>> {
    let scope = body.scope.as_deref().map(parse_scope).transpose()?;
    if let Some(Some(ids)) = &body.workspace_ids {
        check_reach(&state, &user_id, ids).await?;
    }
    let reach = body.workspace_ids.as_ref().map(Option::as_deref);
    state
        .repo
        .update_api_token(&id, &user_id, scope, reach)
        .await?
        .map(Json)
        .ok_or(ApiError::NotFound)
}

pub async fn delete_api_token(
    State(state): State<AppState>,
    AuthUser(user_id): AuthUser,
    Path(id): Path<String>,
) -> ApiResult<StatusCode> {
    if !state.repo.delete_api_token(&id, &user_id).await? {
        return Err(ApiError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// A limited token names at least one workspace, each one the account is in.
async fn check_reach(state: &AppState, user_id: &str, ids: &[String]) -> ApiResult<()> {
    if ids.is_empty() {
        return Err(ApiError::BadRequest(
            "choose at least one workspace".to_string(),
        ));
    }
    for id in ids {
        if !state.repo.is_workspace_member(id, user_id).await? {
            return Err(ApiError::NotFound);
        }
    }
    Ok(())
}

fn parse_scope(wire: &str) -> Result<TokenScope, ApiError> {
    TokenScope::from_wire(wire)
        .ok_or_else(|| ApiError::BadRequest("scope must be read, write or manage".to_string()))
}
