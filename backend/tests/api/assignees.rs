//! Assigning a note to one of the people who can open it.

use crate::helpers::*;

async fn patch(app: &Router, token: &str, id: &str, body: Value) -> Value {
    let (status, note) = send(
        app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(token),
        Some(body),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "patch: {note}");
    note
}

async fn assign(app: &Router, token: &str, id: &str, user_id: &str) -> Value {
    patch(app, token, id, json!({"assignee_id": user_id})).await
}

async fn share(app: &Router, token: &str, id: &str, name: &str) {
    let (status, _) = send(
        app,
        "POST",
        &format!("/api/notes/{id}/collaborators"),
        Some(token),
        Some(json!({"email": test_email(name)})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
}

/// A workspace of `token`'s with `name` as a member.
async fn team_with(app: &Router, token: &str, name: &str) -> String {
    let (status, workspace) = send(
        app,
        "POST",
        "/api/workspaces",
        Some(token),
        Some(json!({"name": "Team"})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let id = workspace["id"].as_str().unwrap().to_string();
    let (status, _) = send(
        app,
        "POST",
        &format!("/api/workspaces/{id}/members"),
        Some(token),
        Some(json!({"email": test_email(name)})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    id
}

async fn assignee_seen_by(app: &Router, token: &str, id: &str) -> Value {
    let notes = list_notes(app, token).await;
    notes.iter().find(|n| n["id"] == id).unwrap()["assignee"].clone()
}

#[tokio::test]
async fn a_note_is_assigned_kept_and_unassigned() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (_, bob_id) = register(&app, "bob").await;
    let team = team_with(&app, &ada, "bob").await;
    let note = create_note(
        &app,
        &ada,
        json!({"title": "Groceries", "workspace_id": team, "assignee_id": bob_id}),
    )
    .await;
    let id = note["id"].as_str().unwrap();
    assert_eq!(note["assignee"]["id"], bob_id.as_str());
    assert_eq!(note["assignee"]["name"], "bob");

    // An unrelated patch keeps the assignee, and assigning is not an edit
    // worth a version.
    let note = patch(&app, &ada, id, json!({"color": "teal"})).await;
    assert_eq!(note["assignee"]["id"], bob_id.as_str());
    let (_, versions) = send(
        &app,
        "GET",
        &format!("/api/notes/{id}/versions"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(versions.as_array().unwrap().len(), 0);

    let note = patch(&app, &ada, id, json!({"assignee_id": null})).await;
    assert_eq!(note["assignee"], Value::Null);
}

#[tokio::test]
async fn only_people_who_can_open_the_note_are_assigned() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (_, eve_id) = register(&app, "eve").await;
    let note = create_note(&app, &ada, json!({"title": "mine"})).await;
    let id = note["id"].as_str().unwrap();

    assert_eq!(assign(&app, &ada, id, &eve_id).await["assignee"], Value::Null);
    assert_eq!(assign(&app, &ada, id, "nobody").await["assignee"], Value::Null);
}

#[tokio::test]
async fn a_direct_collaborator_can_assign_and_sees_who_is_assigned() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, bob_id) = register(&app, "bob").await;
    let (_, eve_id) = register(&app, "eve").await;
    let team = team_with(&app, &ada, "eve").await;
    let note = create_note(&app, &ada, json!({"title": "x", "workspace_id": team})).await;
    let id = note["id"].as_str().unwrap();
    share(&app, &ada, id, "bob").await;

    assign(&app, &bob, id, &bob_id).await;
    assert_eq!(assignee_seen_by(&app, &ada, id).await["id"], bob_id.as_str());

    // Bob is not in the workspace, yet learns the name of who acts on it.
    assign(&app, &ada, id, &eve_id).await;
    assert_eq!(assignee_seen_by(&app, &bob, id).await["name"], "eve");
}

#[tokio::test]
async fn losing_access_clears_the_assignee() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, bob_id) = register(&app, "bob").await;
    let team = team_with(&app, &ada, "bob").await;
    let new_note = || json!({"title": "x", "workspace_id": team, "assignee_id": bob_id});

    // Moved to a workspace bob is not in.
    let moved = create_note(&app, &ada, new_note()).await;
    let (_, workspaces) = send(&app, "GET", "/api/workspaces", Some(&ada), None).await;
    let home = workspaces
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["is_default"] == true)
        .unwrap()["id"]
        .clone();
    let moved = patch(
        &app,
        &ada,
        moved["id"].as_str().unwrap(),
        json!({"workspace_id": home}),
    )
    .await;
    assert_eq!(moved["assignee"], Value::Null);

    // Removed from a direct share.
    let shared = create_note(&app, &ada, json!({"title": "y"})).await;
    let shared_id = shared["id"].as_str().unwrap();
    share(&app, &ada, shared_id, "bob").await;
    assign(&app, &ada, shared_id, &bob_id).await;
    let path = format!("/api/notes/{shared_id}/collaborators/{bob_id}");
    let (status, _) = send(&app, "DELETE", &path, Some(&ada), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    assert_eq!(assignee_seen_by(&app, &ada, shared_id).await, Value::Null);

    // Leaves the workspace, but keeps the note shared with him directly.
    let left = create_note(&app, &ada, new_note()).await;
    let kept = create_note(&app, &ada, new_note()).await;
    let (left_id, kept_id) = (left["id"].as_str().unwrap(), kept["id"].as_str().unwrap());
    share(&app, &ada, kept_id, "bob").await;
    let path = format!("/api/workspaces/{team}/members/{bob_id}");
    let (status, _) = send(&app, "DELETE", &path, Some(&bob), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    assert_eq!(assignee_seen_by(&app, &ada, left_id).await, Value::Null);
    assert_eq!(assignee_seen_by(&app, &ada, kept_id).await["id"], bob_id.as_str());

    // Deletes their account.
    let (status, reply) = send(
        &app,
        "DELETE",
        "/api/auth/me",
        Some(&bob),
        Some(json!({"current_password": "hunter22"})),
    )
    .await;
    assert!(status.is_success(), "delete account: {status} {reply}");
    assert_eq!(assignee_seen_by(&app, &ada, kept_id).await, Value::Null);
}
