use crate::helpers::*;

/// Creates a personal access token and returns its secret.
async fn api_token(app: &Router, session: &str, scope: &str) -> String {
    let (status, body) = send(
        app,
        "POST",
        "/api/tokens",
        Some(session),
        Some(json!({"name":"Claude","scope":scope})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{body}");
    body["secret"].as_str().unwrap().to_string()
}

async fn rpc(app: &Router, token: &str, method: &str, params: Value) -> (StatusCode, Value) {
    send(
        app,
        "POST",
        "/api/mcp",
        Some(token),
        Some(json!({"jsonrpc":"2.0","id":7,"method":method,"params":params})),
    )
    .await
}

/// Calls a tool and returns its result: `structuredContent` plus `isError`.
async fn call(app: &Router, token: &str, name: &str, arguments: Value) -> Value {
    let (status, body) = rpc(
        app,
        token,
        "tools/call",
        json!({"name":name,"arguments":arguments}),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{body}");
    assert_eq!(body["id"], 7);
    body["result"].clone()
}

fn tool_names(list: &Value) -> Vec<String> {
    list["result"]["tools"]
        .as_array()
        .unwrap()
        .iter()
        .map(|tool| tool["name"].as_str().unwrap().to_string())
        .collect()
}

#[tokio::test]
async fn tokens_are_shown_once_and_revocable_by_their_owner_only() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;

    let secret = api_token(&app, &ada, "read").await;
    assert!(secret.starts_with("skp_"));

    let (status, list) = send(&app, "GET", "/api/tokens", Some(&ada), None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(list[0]["name"], "Claude");
    assert_eq!(list[0]["scope"], "read");
    assert!(list[0].get("secret").is_none());
    assert!(!list.to_string().contains(&secret));
    let id = list[0]["id"].as_str().unwrap();

    let (status, _) = send(&app, "GET", "/api/tokens", Some(&bob), None).await;
    assert_eq!(status, StatusCode::OK);
    let path = format!("/api/tokens/{id}");
    let (status, _) = send(&app, "DELETE", &path, Some(&bob), None).await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = rpc(&app, &secret, "ping", json!({})).await;
    assert_eq!(status, StatusCode::OK);

    let (status, _) = send(&app, "DELETE", &path, Some(&ada), None).await;
    assert_eq!(status, StatusCode::NO_CONTENT);
    let (status, _) = rpc(&app, &secret, "ping", json!({})).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn tokens_and_sessions_do_not_open_each_others_doors() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "write").await;

    let (status, _) = rpc(&app, &ada, "ping", json!({})).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    let (status, _) = send(&app, "GET", "/api/notes", Some(&secret), None).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    // A token cannot mint more tokens.
    let (status, _) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&secret),
        Some(json!({"name":"x","scope":"write"})),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn token_requests_are_validated() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    for body in [
        json!({"name":" ","scope":"read"}),
        json!({"name":"x","scope":"admin"}),
    ] {
        let (status, _) = send(&app, "POST", "/api/tokens", Some(&ada), Some(body)).await;
        assert_eq!(status, StatusCode::BAD_REQUEST);
    }
}

#[tokio::test]
async fn mcp_handshake_negotiates_and_accepts_notifications() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "read").await;

    let (status, body) = rpc(
        &app,
        &secret,
        "initialize",
        json!({"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"1"}}),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{body}");
    assert_eq!(body["jsonrpc"], "2.0");
    assert_eq!(body["result"]["protocolVersion"], "2025-06-18");
    assert_eq!(body["result"]["serverInfo"]["name"], "skippy");
    assert!(body["result"]["capabilities"]["tools"].is_object());

    let (status, body) = rpc(
        &app,
        &secret,
        "initialize",
        json!({"protocolVersion":"1999-01-01","capabilities":{}}),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_ne!(body["result"]["protocolVersion"], "1999-01-01");

    let (status, body) = send(
        &app,
        "POST",
        "/api/mcp",
        Some(&secret),
        Some(json!({"jsonrpc":"2.0","method":"notifications/initialized"})),
    )
    .await;
    assert_eq!(status, StatusCode::ACCEPTED);
    assert_eq!(body, Value::Null);

    let (status, body) = rpc(&app, &secret, "resources/list", json!({})).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(body["error"]["code"], -32601);

    let (status, _) = send(&app, "GET", "/api/mcp", Some(&secret), None).await;
    assert_eq!(status, StatusCode::METHOD_NOT_ALLOWED);
}

#[tokio::test]
async fn read_tokens_are_offered_and_allowed_only_read_tools() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let read = api_token(&app, &ada, "read").await;
    let write = api_token(&app, &ada, "write").await;

    let (_, list) = rpc(&app, &read, "tools/list", json!({})).await;
    let read_tools = tool_names(&list);
    assert!(read_tools.contains(&"search_notes".to_string()));
    assert!(!read_tools.contains(&"create_note".to_string()));
    let (_, list) = rpc(&app, &write, "tools/list", json!({})).await;
    assert!(tool_names(&list).contains(&"create_note".to_string()));

    let result = call(&app, &read, "create_note", json!({"title":"Nope"})).await;
    assert_eq!(result["isError"], true);
    let (_, notes) = send(&app, "GET", "/api/notes", Some(&ada), None).await;
    assert_eq!(notes, json!([]));
}

#[tokio::test]
async fn read_tools_see_what_the_account_sees() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let secret = api_token(&app, &ada, "read").await;
    let target = create_note(&app, &ada, json!({"title":"Groceries"})).await;
    let target_id = target["id"].as_str().unwrap();
    let plan = create_note(
        &app,
        &ada,
        json!({"title":"Plan","content":format!("buy the [[{target_id}|Groceries]] on friday")}),
    )
    .await;
    let hidden = create_note(&app, &bob, json!({"title":"Bob's friday"})).await;

    let found = call(&app, &secret, "search_notes", json!({"query":"FRIDAY"})).await;
    assert_eq!(found["isError"], false, "{found}");
    let hits = found["structuredContent"]["notes"].as_array().unwrap();
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0]["id"], plan["id"]);

    let note = call(&app, &secret, "get_note", json!({"id":plan["id"]})).await;
    let note = &note["structuredContent"];
    assert_eq!(note["title"], "Plan");
    assert_eq!(note["text"], "buy the Groceries on friday");
    assert_eq!(note["links"][0]["id"], target_id);
    assert_eq!(note["workspace"], "My notes");

    let denied = call(&app, &secret, "get_note", json!({"id":hidden["id"]})).await;
    assert_eq!(denied["isError"], true);

    let listed = call(&app, &secret, "list_notes", json!({})).await;
    assert_eq!(
        listed["structuredContent"]["notes"]
            .as_array()
            .unwrap()
            .len(),
        2
    );

    let workspaces = call(&app, &secret, "list_workspaces", json!({})).await;
    let workspaces = workspaces["structuredContent"]["workspaces"].clone();
    assert_eq!(workspaces[0]["name"], "My notes");
    assert_eq!(workspaces[0]["collections"][0]["name"], "General");
}

#[tokio::test]
async fn write_tools_create_and_append_through_the_note_pipeline() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "write").await;
    let (_, labels) = send(
        &app,
        "POST",
        "/api/labels",
        Some(&ada),
        Some(json!({"name":"Home"})),
    )
    .await;

    let created = call(
        &app,
        &secret,
        "create_note",
        json!({"title":"Shopping","kind":"checklist","items":["Milk"],"labels":["home","Nope"]}),
    )
    .await;
    assert_eq!(created["isError"], false, "{created}");
    let id = created["structuredContent"]["id"]
        .as_str()
        .unwrap()
        .to_string();
    assert_eq!(
        created["structuredContent"]["unknown_labels"],
        json!(["Nope"])
    );

    let appended = call(
        &app,
        &secret,
        "append_to_note",
        json!({"id":id,"items":["Eggs"]}),
    )
    .await;
    assert_eq!(appended["isError"], false, "{appended}");

    let (_, note) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    let items: Vec<&str> = note["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["text"].as_str().unwrap())
        .collect();
    assert_eq!(items, ["Milk", "Eggs"]);
    assert_eq!(note["label_ids"], json!([labels["id"]]));

    let text = call(&app, &secret, "create_note", json!({"content":"hello"})).await;
    let text_id = text["structuredContent"]["id"].as_str().unwrap();
    call(
        &app,
        &secret,
        "append_to_note",
        json!({"id":text_id,"text":"world"}),
    )
    .await;
    let (_, note) = send(
        &app,
        "GET",
        &format!("/api/notes/{text_id}"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(note["content"], "hello\nworld");
}

#[tokio::test]
async fn semantic_search_ranks_by_meaning_within_what_the_account_sees() {
    let app = build_app(state_with_search().await);
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let secret = api_token(&app, &ada, "read").await;
    let groceries = create_note(
        &app,
        &ada,
        json!({"title":"Groceries","content":"buy milk eggs and bread at the market"}),
    )
    .await;
    create_note(
        &app,
        &ada,
        json!({"title":"Report","content":"finish the business slides"}),
    )
    .await;
    create_note(
        &app,
        &bob,
        json!({"title":"Bob","content":"milk bread milk bread"}),
    )
    .await;
    settle_index().await;

    let found = call(&app, &secret, "search_notes", json!({"query":"milk bread"})).await;
    let hits = found["structuredContent"]["notes"].as_array().unwrap();

    assert_eq!(hits[0]["id"], groceries["id"]);
    assert!(hits.iter().all(|h| h["title"] != "Bob"));
}

#[tokio::test]
async fn assistants_cannot_reach_a_workspace_closed_to_them() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "write").await;
    let (_, private) = send(
        &app,
        "POST",
        "/api/workspaces",
        Some(&ada),
        Some(json!({"name":"Private"})),
    )
    .await;
    let private_id = private["id"].as_str().unwrap();
    let hidden = create_note(
        &app,
        &ada,
        json!({"title":"Secret plan","workspace_id":private_id}),
    )
    .await;
    let open = create_note(&app, &ada, json!({"title":"Open plan"})).await;
    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/workspaces/{private_id}"),
        Some(&ada),
        Some(json!({"ai":{"assistant_access":false}})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let found = call(&app, &secret, "search_notes", json!({"query":"plan"})).await;
    let hits = found["structuredContent"]["notes"].as_array().unwrap();
    assert_eq!(hits.len(), 1, "{found}");
    assert_eq!(hits[0]["id"], open["id"]);

    let listed = call(&app, &secret, "list_notes", json!({})).await;
    let listed = listed["structuredContent"]["notes"].as_array().unwrap();
    assert!(listed.iter().all(|n| n["id"] != hidden["id"]));

    let got = call(&app, &secret, "get_note", json!({"id":hidden["id"]})).await;
    assert_eq!(got["isError"], true);
    let appended = call(
        &app,
        &secret,
        "append_to_note",
        json!({"id":hidden["id"],"text":"leak"}),
    )
    .await;
    assert_eq!(appended["isError"], true);
    let created = call(
        &app,
        &secret,
        "create_note",
        json!({"title":"Sneak","workspace_id":private_id}),
    )
    .await;
    assert_eq!(created["isError"], true);

    let workspaces = call(&app, &secret, "list_workspaces", json!({})).await;
    let workspaces = workspaces["structuredContent"]["workspaces"]
        .as_array()
        .unwrap();
    assert!(workspaces.iter().all(|w| w["id"] != private_id));

    let hidden_path = format!("/api/notes/{}", hidden["id"].as_str().unwrap());
    let (_, note) = send(&app, "GET", &hidden_path, Some(&ada), None).await;
    assert_eq!(note["content"], "", "the refused append wrote nothing");
}

#[tokio::test]
async fn a_token_can_be_limited_to_one_workspace() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let (_, work) = send(
        &app,
        "POST",
        "/api/workspaces",
        Some(&ada),
        Some(json!({"name":"Work"})),
    )
    .await;
    let work_id = work["id"].as_str().unwrap();
    let inside = create_note(&app, &ada, json!({"title":"Work plan","workspace_id":work_id})).await;
    let outside = create_note(&app, &ada, json!({"title":"Home plan"})).await;

    // Only a workspace the account is in can be chosen.
    let (status, _) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&bob),
        Some(json!({"name":"Claude","scope":"write","workspace_id":work_id})),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    let (status, body) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&ada),
        Some(json!({"name":"Claude","scope":"write","workspace_id":work_id})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{body}");
    assert_eq!(body["workspace_id"], work_id);
    let secret = body["secret"].as_str().unwrap().to_string();

    let listed = call(&app, &secret, "list_notes", json!({})).await;
    let ids: Vec<&Value> = listed["structuredContent"]["notes"]
        .as_array()
        .unwrap()
        .iter()
        .map(|n| &n["id"])
        .collect();
    assert_eq!(ids, vec![&inside["id"]], "{listed}");

    let found = call(&app, &secret, "search_notes", json!({"query":"plan"})).await;
    let hits = found["structuredContent"]["notes"].as_array().unwrap();
    assert!(hits.iter().all(|n| n["id"] != outside["id"]), "{found}");

    let got = call(&app, &secret, "get_note", json!({"id":outside["id"]})).await;
    assert_eq!(got["isError"], true);
    let appended = call(
        &app,
        &secret,
        "append_to_note",
        json!({"id":outside["id"],"text":"leak"}),
    )
    .await;
    assert_eq!(appended["isError"], true);

    let workspaces = call(&app, &secret, "list_workspaces", json!({})).await;
    let workspaces = workspaces["structuredContent"]["workspaces"].as_array().unwrap();
    assert_eq!(workspaces.len(), 1);
    assert_eq!(workspaces[0]["id"], work_id);

    // A new note lands in the token's workspace, not the default one.
    let created = call(&app, &secret, "create_note", json!({"title":"Standup"})).await;
    assert_eq!(created["structuredContent"]["workspace_id"], work_id, "{created}");

    // The token goes with its workspace.
    let (status, _) = send(
        &app,
        "DELETE",
        &format!("/api/workspaces/{work_id}"),
        Some(&ada),
        None,
    )
    .await;
    assert!(status.is_success());
    let (status, _) = rpc(&app, &secret, "tools/list", json!({})).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    let (_, tokens) = send(&app, "GET", "/api/tokens", Some(&ada), None).await;
    assert!(tokens.as_array().unwrap().is_empty());
}

async fn create_workspace(app: &Router, session: &str, name: &str) -> String {
    let (status, body) = send(
        app,
        "POST",
        "/api/workspaces",
        Some(session),
        Some(json!({"name":name})),
    )
    .await;
    assert!(status.is_success(), "{body}");
    body["id"].as_str().unwrap().to_string()
}

async fn listed_titles(app: &Router, secret: &str) -> Vec<String> {
    let listed = call(app, secret, "list_notes", json!({})).await;
    let mut titles: Vec<String> = listed["structuredContent"]["notes"]
        .as_array()
        .unwrap()
        .iter()
        .map(|n| n["title"].as_str().unwrap().to_string())
        .collect();
    titles.sort();
    titles
}

#[tokio::test]
async fn a_token_can_reach_several_workspaces() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let work = create_workspace(&app, &ada, "Work").await;
    let side = create_workspace(&app, &ada, "Side").await;
    create_note(&app, &ada, json!({"title":"work","workspace_id":work})).await;
    let moved = create_note(&app, &ada, json!({"title":"side","workspace_id":side})).await;
    let home = create_note(&app, &ada, json!({"title":"home"})).await;

    let (status, _) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&ada),
        Some(json!({"name":"Claude","scope":"manage","workspace_ids":[]})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, _) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&ada),
        Some(json!({"name":"Claude","scope":"manage","workspace_ids":[work, "nope"]})),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);

    let (status, body) = send(
        &app,
        "POST",
        "/api/tokens",
        Some(&ada),
        Some(json!({"name":"Claude","scope":"manage","workspace_ids":[work, side]})),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{body}");
    assert_eq!(body["workspace_ids"].as_array().unwrap().len(), 2);
    let secret = body["secret"].as_str().unwrap().to_string();
    assert_eq!(listed_titles(&app, &secret).await, ["side", "work"]);

    // With several to choose from, a new note has to say where it goes.
    let vague = call(&app, &secret, "create_note", json!({"title":"x"})).await;
    assert_eq!(vague["isError"], true, "{vague}");

    // It may move notes between the workspaces it reaches, not out of them.
    let (_, me) = send(&app, "GET", "/api/workspaces", Some(&ada), None).await;
    let home_id = me
        .as_array()
        .unwrap()
        .iter()
        .find(|w| w["is_default"] == true)
        .unwrap()["id"]
        .clone();
    let out = call(
        &app,
        &secret,
        "move_note",
        json!({"id":moved["id"],"workspace_id":home_id}),
    )
    .await;
    assert_eq!(out["isError"], true, "{out}");
    let within = call(
        &app,
        &secret,
        "move_note",
        json!({"id":moved["id"],"workspace_id":work}),
    )
    .await;
    assert_eq!(within["structuredContent"]["workspace_id"], work, "{within}");
    let hidden = call(&app, &secret, "get_note", json!({"id":home["id"]})).await;
    assert_eq!(hidden["isError"], true);

    // Losing one workspace narrows the token; losing the last revokes it.
    for (gone, left) in [(&side, StatusCode::OK), (&work, StatusCode::UNAUTHORIZED)] {
        let path = format!("/api/workspaces/{gone}");
        let (status, _) = send(&app, "DELETE", &path, Some(&ada), None).await;
        assert!(status.is_success());
        let (status, _) = rpc(&app, &secret, "tools/list", json!({})).await;
        assert_eq!(status, left);
    }
}

#[tokio::test]
async fn a_tokens_reach_can_be_changed_later() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let work = create_workspace(&app, &ada, "Work").await;
    let side = create_workspace(&app, &ada, "Side").await;
    create_note(&app, &ada, json!({"title":"work","workspace_id":work})).await;
    create_note(&app, &ada, json!({"title":"side","workspace_id":side})).await;
    create_note(&app, &ada, json!({"title":"home"})).await;
    let secret = api_token(&app, &ada, "read").await;
    let (_, tokens) = send(&app, "GET", "/api/tokens", Some(&ada), None).await;
    assert_eq!(tokens[0]["workspace_ids"], Value::Null);
    let path = format!("/api/tokens/{}", tokens[0]["id"].as_str().unwrap());

    for (patch, titles) in [
        (json!({"workspace_ids":[work]}), vec!["work"]),
        // Replacing the whole reach must not pass through an empty one.
        (json!({"workspace_ids":[side]}), vec!["side"]),
        // A scope change alone keeps the reach.
        (json!({"scope":"write"}), vec!["side"]),
        (json!({"workspace_ids":null}), vec!["home", "side", "work"]),
    ] {
        let (status, body) = send(&app, "PATCH", &path, Some(&ada), Some(patch)).await;
        assert_eq!(status, StatusCode::OK, "{body}");
        assert_eq!(listed_titles(&app, &secret).await, titles);
    }
    let (status, _) = send(
        &app,
        "PATCH",
        &path,
        Some(&ada),
        Some(json!({"workspace_ids":[]})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn each_scope_is_offered_its_own_tools_and_refused_the_rest() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let write = api_token(&app, &ada, "write").await;
    let manage = api_token(&app, &ada, "manage").await;
    let note = create_note(&app, &ada, json!({"title":"Keep"})).await;
    let id = note["id"].as_str().unwrap();

    let (_, list) = rpc(&app, &write, "tools/list", json!({})).await;
    let write_tools = tool_names(&list);
    assert!(write_tools.contains(&"update_note".to_string()));
    assert!(!write_tools.contains(&"trash_note".to_string()));
    let (_, list) = rpc(&app, &manage, "tools/list", json!({})).await;
    let manage_tools = tool_names(&list);
    for tool in [
        "update_note",
        "archive_note",
        "trash_note",
        "restore_note",
        "move_note",
    ] {
        assert!(manage_tools.contains(&tool.to_string()), "{tool}");
    }

    let refused = call(&app, &write, "trash_note", json!({"id":id})).await;
    assert_eq!(refused["isError"], true);
    let (_, note) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(note["trashed"], false);
}

#[tokio::test]
async fn write_tokens_edit_notes_and_keep_checklist_rows() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "write").await;
    let note = create_note(
        &app,
        &ada,
        json!({"title":"Shopping","kind":"checklist","items":[
            {"id":"milk","text":"Milk","done":false},
            {"id":"eggs","text":"Eggs","done":false},
        ]}),
    )
    .await;
    let id = note["id"].as_str().unwrap();

    let edited = call(
        &app,
        &secret,
        "update_note",
        json!({"id":id,"title":"Groceries","pinned":true,"items":[
            "Eggs",
            {"id":"milk","text":"Oat milk","done":true},
            "Bread",
        ]}),
    )
    .await;
    assert_eq!(edited["isError"], false, "{edited}");

    let (_, note) = send(&app, "GET", &format!("/api/notes/{id}"), Some(&ada), None).await;
    assert_eq!(note["title"], "Groceries");
    assert_eq!(note["pinned"], true);
    let items = note["items"].as_array().unwrap();
    assert_eq!(items[0]["id"], "eggs");
    assert_eq!(items[1]["id"], "milk");
    assert_eq!(items[1]["text"], "Oat milk");
    assert_eq!(items[1]["done"], true);
    assert_eq!(items[2]["text"], "Bread");

    let text = create_note(&app, &ada, json!({"content":"draft"})).await;
    let text_id = text["id"].as_str().unwrap();
    call(
        &app,
        &secret,
        "update_note",
        json!({"id":text_id,"content":"final"}),
    )
    .await;
    let (_, text) = send(
        &app,
        "GET",
        &format!("/api/notes/{text_id}"),
        Some(&ada),
        None,
    )
    .await;
    assert_eq!(text["content"], "final");

    let wrong = call(
        &app,
        &secret,
        "update_note",
        json!({"id":text_id,"items":["x"]}),
    )
    .await;
    assert_eq!(wrong["isError"], true);
}

#[tokio::test]
async fn manage_tokens_archive_trash_restore_and_move() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let secret = api_token(&app, &ada, "manage").await;
    let note = create_note(&app, &ada, json!({"title":"Old"})).await;
    let id = note["id"].as_str().unwrap();
    let path = format!("/api/notes/{id}");

    let archived = call(&app, &secret, "archive_note", json!({"id":id})).await;
    assert_eq!(archived["isError"], false, "{archived}");
    let (_, note) = send(&app, "GET", &path, Some(&ada), None).await;
    assert_eq!(note["archived"], true);

    call(&app, &secret, "trash_note", json!({"id":id})).await;
    let (_, note) = send(&app, "GET", &path, Some(&ada), None).await;
    assert_eq!(note["trashed"], true);
    let trash = call(&app, &secret, "list_trash", json!({})).await;
    assert_eq!(trash["structuredContent"]["notes"][0]["id"], id);

    let restored = call(&app, &secret, "restore_note", json!({"id":id})).await;
    assert_eq!(restored["isError"], false, "{restored}");
    let (_, note) = send(&app, "GET", &path, Some(&ada), None).await;
    assert_eq!(note["trashed"], false);

    let (_, work) = send(
        &app,
        "POST",
        "/api/workspaces",
        Some(&ada),
        Some(json!({"name":"Work"})),
    )
    .await;
    let work_id = work["id"].as_str().unwrap();
    let moved = call(
        &app,
        &secret,
        "move_note",
        json!({"id":id,"workspace_id":work_id}),
    )
    .await;
    assert_eq!(moved["isError"], false, "{moved}");
    let (_, note) = send(&app, "GET", &path, Some(&ada), None).await;
    assert_eq!(note["workspace_id"], work_id);
}

#[tokio::test]
async fn a_token_scope_can_be_changed_by_its_owner_only() {
    let app = app().await;
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    let secret = api_token(&app, &ada, "read").await;
    let (_, list) = send(&app, "GET", "/api/tokens", Some(&ada), None).await;
    let path = format!("/api/tokens/{}", list[0]["id"].as_str().unwrap());

    let (status, _) = send(
        &app,
        "PATCH",
        &path,
        Some(&bob),
        Some(json!({"scope":"manage"})),
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
    let (status, _) = send(
        &app,
        "PATCH",
        &path,
        Some(&ada),
        Some(json!({"scope":"admin"})),
    )
    .await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    let (status, token) = send(
        &app,
        "PATCH",
        &path,
        Some(&ada),
        Some(json!({"scope":"manage"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{token}");
    assert_eq!(token["scope"], "manage");

    // The same secret now reaches the wider tools.
    let (_, list) = rpc(&app, &secret, "tools/list", json!({})).await;
    assert!(tool_names(&list).contains(&"trash_note".to_string()));
}
