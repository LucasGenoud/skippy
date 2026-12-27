//! Templates: notes under a flag, there to start other notes from.

use crate::helpers::*;

async fn template(app: &Router, token: &str, mut payload: Value) -> Value {
    payload["is_template"] = json!(true);
    create_note(app, token, payload).await
}

async fn find(app: &Router, token: &str, id: &Value) -> Value {
    let notes = list_notes(app, token).await;
    notes.into_iter().find(|n| &n["id"] == id).unwrap()
}

#[tokio::test]
async fn a_template_keeps_its_flag_through_edits() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let plain = create_note(&app, &ada, json!({"title": "Note"})).await;
    assert_eq!(plain["is_template"], false);

    let made = template(&app, &ada, json!({"title": "Packing", "kind": "checklist"})).await;
    assert_eq!(made["is_template"], true);
    let (status, edited) = send(
        &app,
        "PATCH",
        &format!("/api/notes/{}", made["id"].as_str().unwrap()),
        Some(&ada),
        Some(json!({"title": "Packing list"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(edited["is_template"], true);
    assert_eq!(edited["title"], "Packing list");
}

#[tokio::test]
async fn a_template_takes_no_reminder_or_assignee() {
    let app = app().await;
    let (ada, ada_id) = register(&app, "ada").await;
    let when = "2099-01-01T09:00:00Z";
    let (status, _) = send(
        &app,
        "POST",
        "/api/notes",
        Some(&ada),
        Some(json!({"is_template": true, "title": "T", "reminder_at": when})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let made = template(
        &app,
        &ada,
        json!({"kind": "checklist", "assignee_id": ada_id,
               "items": [{"id": "a", "text": "socks", "done": false}]}),
    )
    .await;
    assert_eq!(made["assignee"], Value::Null);
    let path = format!("/api/notes/{}", made["id"].as_str().unwrap());
    let (status, _) = send(
        &app,
        "PATCH",
        &path,
        Some(&ada),
        Some(json!({"reminder_at": when})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = send(
        &app,
        "PUT",
        &format!("{path}/item-reminders/a"),
        Some(&ada),
        Some(json!({"reminder_at": when})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, patched) = send(
        &app,
        "PATCH",
        &path,
        Some(&ada),
        Some(json!({"assignee_id": ada_id})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(patched["assignee"], Value::Null);
}

#[tokio::test]
async fn templates_stay_out_of_search() {
    let app = build_app(state_with_search().await);
    let (ada, _) = register(&app, "ada").await;
    template(&app, &ada, json!({"content": "buy milk and bread"})).await;
    let note = create_note(&app, &ada, json!({"content": "buy milk and eggs"})).await;
    settle_index().await;

    let (_, hits) = send(&app, "GET", "/api/search?q=milk%20bread", Some(&ada), None).await;
    let hits = hits.as_array().unwrap();
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0]["note_id"], note["id"]);
    let (_, stats) = send(&app, "GET", "/api/search/stats", Some(&ada), None).await;
    assert_eq!(stats["total_notes"], 1);
    assert_eq!(stats["indexed_notes"], 1);
}

#[tokio::test]
async fn assistants_cannot_see_templates() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let made = template(&app, &ada, json!({"title": "Meeting"})).await;
    let (_, token) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&ada),
        Some(json!({"name": "Claude", "scope": "manage"})),
    )
    .await;
    let secret = token["secret"].as_str().unwrap();
    for (tool, arguments) in [
        ("list_notes", json!({})),
        ("search_notes", json!({"query": "Meeting"})),
        ("get_note", json!({"id": made["id"]})),
        ("append_to_note", json!({"id": made["id"], "text": "more"})),
        ("update_note", json!({"id": made["id"], "title": "Changed"})),
        ("archive_note", json!({"id": made["id"]})),
        ("trash_note", json!({"id": made["id"]})),
    ] {
        let (_, reply) = send(
            &app,
            "POST",
            "/api/mcp",
            Some(secret),
            Some(json!({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                        "params": {"name": tool, "arguments": arguments}})),
        )
        .await;
        let found = reply["result"]["structuredContent"].to_string();
        assert!(!found.contains("\"Meeting\""), "{tool}: {reply}");
    }
    assert_eq!(find(&app, &ada, &made["id"]).await, made);
}

#[tokio::test]
async fn templates_are_never_public() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let made = template(&app, &ada, json!({"title": "Meeting"})).await;
    create_note(&app, &ada, json!({"title": "Notes"})).await;
    let (status, _) = send(
        &app,
        "POST",
        "/api/share-links",
        Some(&ada),
        Some(json!({"target": "note", "note_id": made["id"]})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);

    let (status, link) = send(
        &app,
        "POST",
        "/api/share-links",
        Some(&ada),
        Some(json!({"target": "notes", "workspace_id": made["workspace_id"]})),
    )
    .await;
    assert!(status.is_success(), "{link}");
    let path = format!("/api/public/{}", link["token"].as_str().unwrap());
    let (_, page) = send(&app, "GET", &path, None, None).await;
    let notes = page["notes"].as_array().unwrap();
    assert_eq!(notes.len(), 1, "{page}");
    assert_eq!(notes[0]["title"], "Notes");
}

#[tokio::test]
async fn deleting_a_collection_keeps_its_templates() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let general = create_note(&app, &ada, json!({"title": "Elsewhere"})).await;
    let workspace = general["workspace_id"].as_str().unwrap();
    let path = format!("/api/workspaces/{workspace}/collections/trips");
    let (status, _) = send(
        &app,
        "PUT",
        &path,
        Some(&ada),
        Some(json!({"id": "trips", "workspace_id": workspace, "name": "Trips",
                    "layout": "masonry", "sort": "custom", "position": 1.0})),
    )
    .await;
    assert!(status.is_success());
    let made = template(
        &app,
        &ada,
        json!({"title": "Packing", "collection_id": "trips"}),
    )
    .await;
    let note = create_note(
        &app,
        &ada,
        json!({"title": "Rome", "collection_id": "trips"}),
    )
    .await;

    let (status, _) = send(&app, "DELETE", &path, Some(&ada), None).await;
    assert!(status.is_success());
    assert_eq!(find(&app, &ada, &note["id"]).await["trashed"], true);
    let kept = find(&app, &ada, &made["id"]).await;
    assert_eq!(kept["trashed"], false);
    assert_eq!(kept["collection_id"], general["collection_id"]);
}

#[tokio::test]
async fn a_structure_copy_brings_templates() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let made = template(&app, &ada, json!({"title": "Packing"})).await;
    create_note(&app, &ada, json!({"title": "Rome"})).await;
    let (status, copy) = send(
        &app,
        "POST",
        &format!(
            "/api/workspaces/{}/duplicate",
            made["workspace_id"].as_str().unwrap()
        ),
        Some(&ada),
        Some(json!({"name": "Copy", "content": "structure"})),
    )
    .await;
    assert!(status.is_success(), "{copy}");
    let copied: Vec<_> = list_notes(&app, &ada)
        .await
        .into_iter()
        .filter(|n| n["workspace_id"] == copy["id"])
        .collect();
    assert_eq!(copied.len(), 1);
    assert_eq!(copied[0]["title"], "Packing");
    assert_eq!(copied[0]["is_template"], true);
}
