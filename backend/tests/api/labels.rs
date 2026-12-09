//! Label CRUD and workspace scoping.

use crate::helpers::*;

/// Labels belong to a workspace, so a direct collaborator, who is a
/// participant on the note but not a member of the workspace holding it,
/// neither sees the workspace's labels nor can change them.
#[tokio::test]
async fn labels_stay_inside_their_workspace_on_directly_shared_notes() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;

    // Create labels; duplicates conflict within a workspace but not across
    // two people's separate default workspaces.
    let (status, ada_label) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name": "work"})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let (status, _) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name": "Work"})),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    let (status, bob_label) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&bob),
        Some(json!({"name": "work"})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);

    // Shared note: each participant tags with their own label and sees only theirs.
    let note = create_note(&app, &ada, json!({"title": "tagged"})).await;
    let id = note["id"].as_str().unwrap();
    send(
        &app,
        "POST",
        &format!("/api/notes/{id}/collaborators"),
        Some(&ada),
        Some(json!({"email": "bob@example.test"})),
    )
    .await;
    let ada_label_id = ada_label["id"].as_str().unwrap();
    let bob_label_id = bob_label["id"].as_str().unwrap();
    let (status, view) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&ada),
        Some(json!({"label_ids": [ada_label_id]})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(view["label_ids"], json!([ada_label_id]));
    // Bob's own label is in his workspace, not the note's, so tagging with it
    // is silently a no-op, and it must not clear what Ada attached.
    let (status, view) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&bob),
        Some(json!({"label_ids": [bob_label_id]})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    // The workspace's labels are not Bob's to see.
    assert_eq!(view["label_ids"], json!([]));
    let (_, view) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(view["label_ids"], json!([ada_label_id]));

    // Nor can he reach for Ada's label id directly.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{id}"),
        Some(&bob),
        Some(json!({"label_ids": [ada_label_id]})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let (_, view) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(view["label_ids"], json!([ada_label_id]));
}

#[tokio::test]
async fn label_color_and_icon_round_trip() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;

    // Create carrying colour + icon.
    let (status, created) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name": "work", "color": "#1A73E8", "icon": "work"})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(created["color"], "#1A73E8");
    assert_eq!(created["icon"], "work");
    let label_id = created["id"].as_str().unwrap();

    // They survive a list fetch.
    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    assert_eq!(labels[0]["color"], "#1A73E8");
    assert_eq!(labels[0]["icon"], "work");

    // Update recolours + clears the icon (empty string resets to default).
    let (status, updated) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{label_id}"),
        Some(&ada),
        Some(json!({"name": "work", "color": "#188038", "icon": ""})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(updated["color"], "#188038");
    // Cleared icon is omitted from the response (serde skips None).
    assert!(updated.get("icon").is_none());

    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    assert_eq!(labels[0]["color"], "#188038");
    assert!(labels[0].get("icon").is_none());
}

#[tokio::test]
async fn label_rename_delete_scoped_to_owner() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let (_, label) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name": "todo"})),
    )
    .await;
    let label_id = label["id"].as_str().unwrap();

    // Bob can't touch Ada's label.
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{label_id}"),
        Some(&bob),
        Some(json!({"name": "mine now"})),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = send(
        &app,
        "DELETE",
        &format!("/api/labels/{label_id}"),
        Some(&bob),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    // Ada renames then deletes; the label disappears from her notes.
    let note = create_note(&app, &ada, json!({"title": "n"})).await;
    let note_id = note["id"].as_str().unwrap();
    send(
        &app,
        "PATCH",
        &format!("/api/notes/{note_id}"),
        Some(&ada),
        Some(json!({"label_ids": [label_id]})),
    )
    .await;
    let (status, renamed) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{label_id}"),
        Some(&ada),
        Some(json!({"name": "renamed"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(renamed["name"], "renamed");
    let (status, _) = send(
        &app,
        "DELETE",
        &format!("/api/labels/{label_id}"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, view) = send(
        &app,
        "GET",
        &format!("/api/notes/{note_id}"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(view["label_ids"], json!([]));
}

/// New labels append to the sidebar, and an explicit position reorders them,
/// mirrors `stages_are_ordered_left_to_right`.
#[tokio::test]
async fn labels_are_ordered_by_custom_position() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let groceries = make_label(&app, &ada, "Groceries").await;
    make_label(&app, &ada, "Errands").await;
    make_label(&app, &ada, "Chores").await;

    // Creation order, not alphabetical, position beats name now.
    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    let names: Vec<&str> = labels
        .as_array()
        .unwrap()
        .iter()
        .map(|l| l["name"].as_str().unwrap())
        .collect();
    assert_eq!(names, vec!["Groceries", "Errands", "Chores"]);

    // Send Groceries to the end.
    send(
        &app,
        "PATCH",
        &format!("/api/labels/{groceries}"),
        Some(&ada),
        Some(json!({"name": "Groceries", "position": 9999.0})),
    )
    .await;
    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    let names: Vec<&str> = labels
        .as_array()
        .unwrap()
        .iter()
        .map(|l| l["name"].as_str().unwrap())
        .collect();
    assert_eq!(names, vec!["Errands", "Chores", "Groceries"]);
}

// ---------------------------------------------------------------------------
// Collection scope: a label may be offered in one collection only.

async fn default_workspace(app: &Router, token: &str) -> String {
    let (_, v) = send(app, "GET", "/api/workspaces", Some(token), None).await;
    v[0]["id"].as_str().unwrap().to_string()
}

async fn add_collection(app: &Router, token: &str, workspace: &str, id: &str) {
    let (status, v) = send(
        app,
        "PUT",
        &format!("/api/workspaces/{workspace}/collections/{id}"),
        Some(token),
        Some(json!({
            "id": id, "workspace_id": workspace, "name": id,
            "layout": "masonry", "sort": "custom", "position": 2.0,
        })),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{v}");
}

async fn new_label(app: &Router, token: &str, body: Value) -> Value {
    let (status, label) = send(app, "POST", "/api/labels", Some(token), Some(body)).await;
    assert_eq!(status, StatusCode::CREATED, "{label}");
    label
}

async fn label_ids_of(app: &Router, token: &str, note: &str) -> Vec<String> {
    let (_, view) = send(app, "GET", &format!("/api/notes/{note}"), Some(token), None).await;
    let mut ids: Vec<String> = serde_json::from_value(view["label_ids"].clone()).unwrap();
    ids.sort();
    ids
}

#[tokio::test]
async fn scoped_label_attaches_only_inside_its_collection() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let w = default_workspace(&app, &ada).await;
    add_collection(&app, &ada, &w, "scope-reading").await;
    let everywhere = new_label(&app, &ada, json!({"name": "Urgent", "workspace_id": w})).await;
    let reading = new_label(
        &app,
        &ada,
        json!({"name": "Fiction", "workspace_id": w, "collection_id": "scope-reading"}),
    )
    .await;
    assert!(everywhere.get("collection_id").is_none());
    assert_eq!(reading["collection_id"], "scope-reading");
    let both = json!([everywhere["id"], reading["id"]]);

    // Filed elsewhere, the scoped label is skipped and the other one sticks.
    let general = create_note(&app, &ada, json!({"workspace_id": w, "label_ids": both})).await;
    let general = general["id"].as_str().unwrap();
    assert_eq!(
        label_ids_of(&app, &ada, general).await,
        vec![everywhere["id"].as_str().unwrap().to_string()]
    );

    // Inside its collection it attaches; moving out takes it off.
    let book = create_note(
        &app,
        &ada,
        json!({"workspace_id": w, "collection_id": "scope-reading", "label_ids": both}),
    )
    .await;
    let book = book["id"].as_str().unwrap();
    assert_eq!(label_ids_of(&app, &ada, book).await.len(), 2);
    let (status, moved) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{book}"),
        Some(&ada),
        Some(json!({"collection_id": format!("{w}-general")})),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{moved}");
    assert_eq!(moved["label_ids"], json!([everywhere["id"]]));
}

#[tokio::test]
async fn narrowing_a_label_takes_it_off_notes_elsewhere() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let w = default_workspace(&app, &ada).await;
    add_collection(&app, &ada, &w, "narrow-reading").await;
    let label = new_label(&app, &ada, json!({"name": "Later", "workspace_id": w})).await;
    let id = label["id"].as_str().unwrap();
    let general = create_note(&app, &ada, json!({"workspace_id": w, "label_ids": [id]})).await;
    let general = general["id"].as_str().unwrap();
    let book = create_note(
        &app,
        &ada,
        json!({"workspace_id": w, "collection_id": "narrow-reading", "label_ids": [id]}),
    )
    .await;
    let book = book["id"].as_str().unwrap();

    let (status, narrowed) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{id}"),
        Some(&ada),
        Some(json!({"name": "Later", "collection_id": "narrow-reading"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{narrowed}");
    assert_eq!(narrowed["collection_id"], "narrow-reading");
    assert!(label_ids_of(&app, &ada, general).await.is_empty());
    assert_eq!(label_ids_of(&app, &ada, book).await, vec![id.to_string()]);

    // A client that predates scopes sends none, which keeps the scope.
    let (_, renamed) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{id}"),
        Some(&ada),
        Some(json!({"name": "Someday"})),
    )
    .await;
    assert_eq!(renamed["collection_id"], "narrow-reading");

    // An explicit null widens it back to the whole workspace.
    let (_, widened) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{id}"),
        Some(&ada),
        Some(json!({"name": "Someday", "collection_id": null})),
    )
    .await;
    assert!(widened.get("collection_id").is_none(), "{widened}");
}

#[tokio::test]
async fn a_label_cannot_be_scoped_to_a_foreign_collection() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let ada_w = default_workspace(&app, &ada).await;
    let bob_w = default_workspace(&app, &bob).await;
    add_collection(&app, &bob, &bob_w, "foreign-bob").await;

    let (status, _) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name": "Mine", "workspace_id": ada_w, "collection_id": "foreign-bob"})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let label = new_label(&app, &ada, json!({"name": "Mine", "workspace_id": ada_w})).await;
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/labels/{}", label["id"].as_str().unwrap()),
        Some(&ada),
        Some(json!({"name": "Mine", "collection_id": "foreign-bob"})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn deleting_a_collection_deletes_its_labels() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let w = default_workspace(&app, &ada).await;
    add_collection(&app, &ada, &w, "gone-reading").await;
    new_label(&app, &ada, json!({"name": "Kept", "workspace_id": w})).await;
    new_label(
        &app,
        &ada,
        json!({"name": "Gone", "workspace_id": w, "collection_id": "gone-reading"}),
    )
    .await;

    let (status, _) = send(
        &app,
        "DELETE",
        &format!("/api/workspaces/{w}/collections/gone-reading"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    let names: Vec<&str> = labels
        .as_array()
        .unwrap()
        .iter()
        .map(|l| l["name"].as_str().unwrap())
        .collect();
    assert_eq!(names, vec!["Kept"]);
}

#[tokio::test]
async fn a_workspace_copy_keeps_label_scopes() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let w = default_workspace(&app, &ada).await;
    add_collection(&app, &ada, &w, "copy-reading").await;
    new_label(
        &app,
        &ada,
        json!({"name": "Fiction", "workspace_id": w, "collection_id": "copy-reading"}),
    )
    .await;

    let (status, copy) = send(
        &app,
        "POST",
        &format!("/api/workspaces/{w}/duplicate"),
        Some(&ada),
        Some(json!({"name": "Copy", "content": "structure", "reminders": false})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{copy}");
    let collection = copy["collections"]
        .as_array()
        .unwrap()
        .iter()
        .find(|c| c["name"] == "copy-reading")
        .unwrap();
    let (_, labels) = send(&app, "GET", "/api/labels", Some(&ada), None).await;
    let copied = labels
        .as_array()
        .unwrap()
        .iter()
        .find(|l| l["workspace_id"] == copy["id"])
        .unwrap();
    assert_eq!(copied["collection_id"], collection["id"]);
}
