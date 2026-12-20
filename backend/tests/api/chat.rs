//! Notes chat over WebSocket: routing, retrieval, and write actions.

use crate::helpers::*;

/// Drive one real /api/chat turn: spawn the app on a TCP port, connect with a
/// WS client, send a request frame, and collect frames until done/error.
async fn chat_turn(state: AppState, token: &str, message: &str, history: Value) -> Vec<Value> {
    chat_turn_in(state, token, message, history, None).await
}

/// [`chat_turn`] with the workspace the client has open.
async fn chat_turn_in(
    state: AppState,
    token: &str,
    message: &str,
    history: Value,
    workspace_id: Option<&str>,
) -> Vec<Value> {
    let request = json!({
        "token": token,
        "message": message,
        "history": history,
        "workspace_id": workspace_id,
    });
    chat_request(state, request).await
}

/// One turn from a whole request frame, for fields the shorthands omit.
async fn chat_request(state: AppState, request: Value) -> Vec<Value> {
    use futures::{SinkExt, StreamExt};
    use tokio_tungstenite::tungstenite::Message as WsMessage;

    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        axum::serve(listener, build_app(state)).await.unwrap();
    });

    let url = format!("ws://{addr}/api/chat");
    let (mut ws, _) = tokio_tungstenite::connect_async(url)
        .await
        .expect("ws connect");
    ws.send(WsMessage::text(request.to_string())).await.unwrap();

    let mut frames = Vec::new();
    while let Ok(Some(Ok(frame))) =
        tokio::time::timeout(std::time::Duration::from_secs(5), ws.next()).await
    {
        let WsMessage::Text(text) = frame else {
            continue;
        };
        let value: Value = serde_json::from_str(&text).unwrap();
        let kind = value["type"].as_str().unwrap_or_default().to_string();
        frames.push(value);
        if kind == "done" || kind == "error" {
            break;
        }
    }
    frames
}

/// The model routes each turn first: `{"search": "<its own query>"}` looks
/// notes up by what the conversation is ABOUT, regardless of how little the
/// literal message says.
#[tokio::test]
async fn chat_route_model_query_drives_retrieval() {
    let (llm, calls) = FakeLlm::new_seq(&[r#"{"search": "buy groceries bread"}"#, "Bread it is."]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;

    // Tokens shared with the MESSAGE point at junk; only the model-written
    // query points at the groceries note (HashEmbedder: whitespace tokens).
    // Half-checked checklist: the prompt must carry the per-item state.
    create_note(
        &app,
        &token,
        json!({
            "kind": "checklist",
            "title": "Groceries",
            "content": "buy groceries",
            "items": [
                {"id": "i1", "text": "bread", "done": true},
                {"id": "i2", "text": "milk", "done": false},
                {"id": "i3", "text": "potatoes", "done": false},
            ],
        }),
    )
    .await;
    for i in 0..7 {
        create_note(
            &app,
            &token,
            json!({"title": format!("junk {i}"), "content": format!("ok thing {i}")}),
        )
        .await;
    }
    settle_index().await;

    let frames = chat_turn(state, &token, "ok", json!([])).await;

    assert_eq!(frames.first().unwrap()["type"], "sources", "{frames:?}");
    let sources = frames[0]["notes"].as_array().unwrap();
    assert!(
        sources.iter().any(|s| s["title"] == "Groceries"),
        "the routed query must drive retrieval: {sources:?}"
    );
    assert_eq!(frames.last().unwrap()["type"], "done");
    // Two model calls: the route, then the answer over the retrieved notes,
    // with checklist state intact (checked bread vs pending milk).
    let calls = calls.lock().unwrap();
    assert_eq!(calls.len(), 2);
    assert!(
        calls[0][0].content.contains(r#"{"search":"#),
        "route prompt first"
    );
    let answer_prompt = &calls[1][0].content;
    assert!(answer_prompt.contains("- [x] bread"), "{answer_prompt}");
    assert!(answer_prompt.contains("- [ ] milk"), "{answer_prompt}");
    assert!(answer_prompt.contains("- [ ] potatoes"), "{answer_prompt}");
}

/// Vector ACLs update asynchronously. Revoking access in the primary store
/// must take effect immediately even while a stale vector row still names the
/// former collaborator.
#[tokio::test]
async fn chat_live_authorizes_stale_index_hits_after_revocation() {
    let (llm, calls) = FakeLlm::new_seq(&[r#"{"search": "classified zephyr"}"#, "Nothing found."]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada_stale_chat").await;
    let (bob, bob_id) = register(&app, "bob_stale_chat").await;
    configure_llm(&app, &bob).await;

    let note = create_note(
        &app,
        &ada,
        json!({
            "title": "Classified zephyr",
            "content": "vault combination is 1234"
        }),
    )
    .await;
    let note_id = note["id"].as_str().unwrap();
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/notes/{note_id}/collaborators"),
        Some(&ada),
        Some(json!({"email": test_email("bob_stale_chat")})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    settle_index().await;

    assert!(
        state
            .repo
            .remove_collaborator(note_id, &bob_id)
            .await
            .unwrap()
    );
    let stale = state
        .search
        .as_ref()
        .unwrap()
        .search(
            &[state
                .repo
                .note_record(note_id)
                .await
                .unwrap()
                .unwrap()
                .workspace_id],
            "classified zephyr",
            8,
        )
        .await
        .unwrap();
    assert!(stale.iter().any(|(id, _)| id == note_id));

    let frames = chat_turn(state, &bob, "what is in the vault?", json!([])).await;
    assert_eq!(frames.first().unwrap()["type"], "sources", "{frames:?}");
    assert_eq!(
        frames[0]["notes"],
        json!([]),
        "a stale vector row must not become a chat source"
    );
    let calls = calls.lock().unwrap();
    let answer_prompt = &calls.last().unwrap()[0].content;
    assert!(
        !answer_prompt.contains("vault combination is 1234"),
        "revoked note content reached the LLM: {answer_prompt}"
    );
}

/// A turn routed to `{"search": null}` (thanks, chit-chat) answers from the
/// conversation alone: no notes in the prompt and an empty sources frame, so
/// the client shows no chips, and the model can't trip over irrelevant
/// notes and disavow its previous answer.
#[tokio::test]
async fn chat_route_direct_skips_retrieval_and_sources() {
    let (llm, calls) = FakeLlm::new_seq(&[r#"{"search": null}"#, "You're welcome!"]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;
    create_note(
        &app,
        &token,
        json!({"title": "Groceries", "content": "bread"}),
    )
    .await;
    settle_index().await;

    let frames = chat_turn(
        state,
        &token,
        "nice thank you",
        json!([
            {"role": "user", "content": "what should I buy"},
            {"role": "assistant", "content": "Bread."},
        ]),
    )
    .await;

    // Empty sources frame -> no chips; then the streamed answer.
    assert_eq!(frames.first().unwrap()["type"], "sources", "{frames:?}");
    assert_eq!(
        frames[0]["notes"].as_array().unwrap().len(),
        0,
        "{frames:?}"
    );
    let text: String = frames
        .iter()
        .filter(|f| f["type"] == "delta")
        .map(|f| f["text"].as_str().unwrap_or_default())
        .collect();
    assert_eq!(text, "You're welcome!");
    assert_eq!(frames.last().unwrap()["type"], "done");
    // The answer prompt is the no-lookup variant, with the history intact.
    let calls = calls.lock().unwrap();
    let answer = calls.last().unwrap();
    assert!(
        answer[0].content.contains("no note lookup"),
        "{}",
        answer[0].content
    );
    assert!(!answer[0].content.contains("Notes:"));
    assert!(
        answer.iter().any(|m| m.content == "Bread."),
        "history preserved"
    );
}

/// A route reply the parser can't read (prose, wrong shape) must fall back
/// to plain retrieval, blending recent user turns so a low-content
/// follow-up ("nice") still surfaces the note the conversation is about.
#[tokio::test]
async fn chat_retrieval_follows_the_conversation_not_just_the_last_message() {
    let (llm, calls) = FakeLlm::new("Bread it is.");
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;

    // NOTE: the HashEmbedder tokenizes on whitespace only, so these strings
    // deliberately avoid punctuation to share exact tokens with the queries.
    create_note(
        &app,
        &token,
        json!({"title": "Groceries", "content": "buy groceries bread milk potatoes"}),
    )
    .await;
    // More decoys than the context window (6), every one sharing the
    // follow-up's only token, embedding "nice" alone would rank all of them
    // above the groceries note.
    for i in 0..7 {
        create_note(
            &app,
            &token,
            json!({"title": format!("junk {i}"), "content": format!("nice thing {i}")}),
        )
        .await;
    }
    settle_index().await;

    let frames = chat_turn(
        state,
        &token,
        "nice",
        json!([
            {"role": "user", "content": "what groceries should I buy"},
            {"role": "assistant", "content": "Bread, milk and potatoes."},
        ]),
    )
    .await;

    assert_eq!(frames.first().unwrap()["type"], "sources", "{frames:?}");
    let sources = frames[0]["notes"].as_array().unwrap();
    assert!(
        sources.iter().any(|s| s["title"] == "Groceries"),
        "groceries note must stay in the sources of a follow-up turn: {sources:?}"
    );
    // Streamed deltas concatenate to the model reply, then the turn closes.
    let text: String = frames
        .iter()
        .filter(|f| f["type"] == "delta")
        .map(|f| f["text"].as_str().unwrap_or_default())
        .collect();
    assert_eq!(text, "Bread it is.");
    assert_eq!(frames.last().unwrap()["type"], "done");
    // And the note text made it into the model's prompt.
    let calls = calls.lock().unwrap();
    let system = &calls.last().unwrap().first().unwrap().content;
    assert!(system.contains("bread milk potatoes"), "{system}");
}

/// A turn routed to `{"write": …}` runs the planner, which returns a note to
/// create, the server persists it and announces it with a `created` frame.
/// A successful write makes exactly two model calls (route + plan) and no
/// answer stream.
#[tokio::test]
async fn chat_write_creates_a_new_note() {
    let (llm, calls) = FakeLlm::new_seq(&[
        r#"{"write": "grocery list"}"#,
        r#"{"action":"create","kind":"checklist","title":"Groceries","items":["bread","milk"]}"#,
    ]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;

    let frames = chat_turn(
        state,
        &token,
        "make me a grocery list with bread and milk",
        json!([]),
    )
    .await;

    // The `created` frame carries the new note; a confirmation streams after.
    let created = frames
        .iter()
        .find(|f| f["type"] == "created")
        .expect("created frame");
    assert_eq!(created["action"], "create");
    assert_eq!(created["note"]["title"], "Groceries");
    assert_eq!(created["undo"]["trashed"], true);
    let confirmation: String = frames
        .iter()
        .filter(|f| f["type"] == "delta")
        .map(|f| f["text"].as_str().unwrap_or_default())
        .collect();
    assert!(
        confirmation.contains("Groceries") && confirmation.contains("2 items"),
        "{confirmation}"
    );
    assert_eq!(frames.last().unwrap()["type"], "done");

    // The note was actually persisted, with its items.
    let notes = list_notes(&app, &token).await;
    let note = notes
        .iter()
        .find(|n| n["title"] == "Groceries")
        .expect("note persisted");
    assert_eq!(note["kind"], "checklist");
    let items: Vec<&str> = note["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["text"].as_str().unwrap())
        .collect();
    assert_eq!(items, ["bread", "milk"]);

    // Route + plan only; no answer stream on a successful write.
    assert_eq!(calls.lock().unwrap().len(), 2);
}

/// A write turn can add to an existing note: the planner picks a retrieved
/// candidate by id and returns items to append, which the server merges onto
/// the note's current items (the target id is validated against what was
/// actually retrieved).
#[tokio::test]
async fn chat_write_appends_to_an_existing_note() {
    let (llm, _calls) = FakeLlm::new_seq(&[
        r#"{"write": "groceries"}"#,
        r#"{"action":"append","note_id":"g1","items":["potatoes"]}"#,
    ]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;

    // Known id so the planner can target it; the shared token "groceries" lets
    // retrieval surface it as a candidate (HashEmbedder: whitespace tokens).
    create_note(
        &app,
        &token,
        json!({
            "id": "g1",
            "kind": "checklist",
            "title": "Groceries",
            "content": "buy groceries bread milk",
            "items": [{"id": "i1", "text": "bread", "done": false}],
        }),
    )
    .await;
    settle_index().await;

    let frames = chat_turn(state, &token, "add potatoes to my groceries", json!([])).await;

    let created = frames
        .iter()
        .find(|f| f["type"] == "created")
        .expect("created frame");
    assert_eq!(created["action"], "append");
    assert_eq!(created["note"]["id"], "g1");
    assert_eq!(frames.last().unwrap()["type"], "done");

    // The item was appended to the existing list, not replacing it.
    let notes = list_notes(&app, &token).await;
    let note = notes
        .iter()
        .find(|n| n["id"] == "g1")
        .expect("note still there");
    let items: Vec<&str> = note["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["text"].as_str().unwrap())
        .collect();
    assert_eq!(items, ["bread", "potatoes"]);
}

#[tokio::test]
async fn chat_updates_note_properties_and_returns_an_undo_patch() {
    let (llm, _calls) = FakeLlm::new_seq(&[
        r#"{"write":"project plan"}"#,
        r##"{"action":"update","note_id":"plan","title":"Launch plan","color":"#ff0000","archived":true}"##,
    ]);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (token, _) = register(&app, "chat_update").await;
    configure_llm(&app, &token).await;
    create_note(
        &app,
        &token,
        json!({"id":"plan","title":"Project plan","content":"project plan steps"}),
    )
    .await;
    settle_index().await;

    let frames = chat_turn(state, &token, "archive and pin the project plan", json!([])).await;
    let changed = frames
        .iter()
        .find(|frame| frame["type"] == "created")
        .expect("change frame");
    assert_eq!(changed["action"], "update");
    assert_eq!(changed["undo"]["title"], "Project plan");
    assert_eq!(changed["undo"]["color"], "default");
    assert_eq!(changed["undo"]["archived"], false);

    let note = list_notes(&app, &token)
        .await
        .into_iter()
        .find(|note| note["id"] == "plan")
        .unwrap();
    assert_eq!(note["title"], "Launch plan");
    assert_eq!(note["color"], "#ff0000");
    assert_eq!(note["archived"], true);
}

/// A member chatting in someone else's workspace is answered by its owner's
/// provider, and only while the owner leaves chat on there.
#[tokio::test]
async fn chat_in_a_workspace_runs_on_its_owners_provider() {
    let (llm, _) = FakeLlm::new_seq(&[r#"{"search": null}"#, "Hello."]);
    let configs = llm.configs();
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    let app = build_app(state.clone());
    let (ada, _) = register(&app, "ada").await;
    let (bob, _) = register(&app, "bob").await;
    configure_llm(&app, &ada).await;
    let (_, team) = send(
        &app,
        "POST",
        "/api/workspaces",
        Some(&ada),
        Some(json!({"name": "Team"})),
    )
    .await;
    let team = team["id"].as_str().unwrap().to_string();
    let (status, _) = send(
        &app,
        "POST",
        &format!("/api/workspaces/{team}/members"),
        Some(&ada),
        Some(json!({"email": test_email("bob")})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let frames = chat_turn_in(state.clone(), &bob, "hi", json!([]), Some(&team)).await;
    assert_eq!(frames.last().unwrap()["type"], "done", "{frames:?}");
    assert_eq!(configs.lock().unwrap()[0].base_url, "http://fake/v1");

    // Without a provider of his own, his own workspace has no chat.
    let frames = chat_turn_in(state.clone(), &bob, "hi", json!([]), None).await;
    assert_eq!(frames.last().unwrap()["type"], "error", "{frames:?}");

    let (status, _) = send(
        &app,
        "PATCH",
        &format!("/api/workspaces/{team}"),
        Some(&ada),
        Some(json!({"ai": {"chat": false}})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let calls_before = configs.lock().unwrap().len();
    let frames = chat_turn_in(state, &bob, "hi", json!([]), Some(&team)).await;
    assert_eq!(frames.last().unwrap()["type"], "error", "{frames:?}");
    assert_eq!(configs.lock().unwrap().len(), calls_before);
}

/// A search-backed chat state on a fake model that replies in turn.
async fn chat_state(replies: &[&str]) -> (AppState, LlmCalls) {
    let (llm, calls) = FakeLlm::new_seq(replies);
    let index = Arc::new(
        SqliteVectorIndex::connect(":memory:", HASH_EMBED_DIMS, "hash-test:64")
            .await
            .unwrap(),
    );
    let state = state()
        .await
        .with_search(Arc::new(SearchService::new(Arc::new(HashEmbedder), index)))
        .with_llm(llm);
    (state, calls)
}

/// The default workspace's id, after adding a "Work" collection to it.
async fn workspace_with_work(app: &Router, token: &str) -> String {
    let (_, workspaces) = send(app, "GET", "/api/workspaces", Some(token), None).await;
    let id = workspaces[0]["id"].as_str().unwrap().to_string();
    let (status, body) = send(
        app,
        "PUT",
        &format!("/api/workspaces/{id}/collections/work"),
        Some(token),
        Some(json!({"id":"work","workspace_id":id,"name":"Work","layout":"masonry","sort":"custom","position":1.0})),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");
    id
}

/// The prompts name the open collection, the others, and the labels, and a
/// created note is filed in the open collection with the labels it named.
#[tokio::test]
async fn chat_knows_the_collection_and_labels_it_writes_with() {
    let (state, calls) = chat_state(&[
        r#"{"write": "standup"}"#,
        r#"{"action":"create","kind":"text","title":"Standup","content":"notes","labels":["URGENT","nope"]}"#,
    ])
    .await;
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;
    let workspace = workspace_with_work(&app, &token).await;
    let urgent = make_label(&app, &token, "urgent").await;

    let frames = chat_request(
        state,
        json!({"token": token, "message": "note the standup, it's urgent",
               "workspace_id": workspace, "collection_id": "work"}),
    )
    .await;
    assert!(frames.iter().any(|f| f["type"] == "created"), "{frames:?}");

    for prompt in calls.lock().unwrap().iter() {
        let system = &prompt[0].content;
        assert!(system.contains("Open collection: Work"), "{system}");
        assert!(system.contains("General"), "{system}");
        assert!(system.contains("urgent"), "{system}");
    }
    let note = list_notes(&app, &token)
        .await
        .into_iter()
        .find(|n| n["title"] == "Standup")
        .unwrap();
    assert_eq!(note["collection_id"], "work");
    assert_eq!(note["label_ids"], json!([urgent]));
}

/// An update can move a note to another collection and change its labels,
/// and the undo patch restores both.
#[tokio::test]
async fn chat_moves_and_relabels_a_note() {
    let (state, _calls) = chat_state(&[
        r#"{"write": "taxes"}"#,
        r#"{"action":"update","note_id":"tax","collection":"work","add_labels":["urgent"],"remove_labels":["home"]}"#,
    ])
    .await;
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;
    let workspace = workspace_with_work(&app, &token).await;
    let urgent = make_label(&app, &token, "urgent").await;
    let home = make_label(&app, &token, "home").await;
    let note = create_note(
        &app,
        &token,
        json!({"id":"tax","title":"Taxes","content":"taxes due","label_ids":[home]}),
    )
    .await;
    let general = note["collection_id"].as_str().unwrap().to_string();
    settle_index().await;

    let frames = chat_turn_in(
        state,
        &token,
        "file my taxes under work and mark them urgent",
        json!([]),
        Some(&workspace),
    )
    .await;
    let changed = frames
        .iter()
        .find(|f| f["type"] == "created")
        .expect("change frame");
    assert_eq!(changed["undo"]["collection_id"], general);
    assert_eq!(changed["undo"]["label_ids"], json!([home]));

    let note = list_notes(&app, &token)
        .await
        .into_iter()
        .find(|n| n["id"] == "tax")
        .unwrap();
    assert_eq!(note["collection_id"], "work");
    assert_eq!(note["label_ids"], json!([urgent]));
}

/// A read-only turn answers a change request instead of planning it.
#[tokio::test]
async fn chat_read_only_turn_never_writes() {
    let (state, calls) =
        chat_state(&[r#"{"write": "groceries"}"#, "I can't change notes now."]).await;
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;

    let frames = chat_request(
        state,
        json!({"token": token, "message": "make a grocery list", "read_only": true}),
    )
    .await;
    assert!(!frames.iter().any(|f| f["type"] == "created"), "{frames:?}");
    assert_eq!(frames.last().unwrap()["type"], "done");
    assert!(list_notes(&app, &token).await.is_empty());

    // Route, then answer: no planner call.
    let calls = calls.lock().unwrap();
    assert_eq!(calls.len(), 2);
    assert!(
        calls[1][0].content.contains("read-only"),
        "{}",
        calls[1][0].content
    );
}

/// A turn kept to the open collection never reads the rest of the workspace,
/// and is refused rather than widened when that collection is gone.
#[tokio::test]
async fn chat_can_be_kept_to_one_collection() {
    let (state, _calls) = chat_state(&[r#"{"search": "budget plan"}"#, "Here."]).await;
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;
    let workspace = workspace_with_work(&app, &token).await;
    for (id, collection) in [("in", Some("work")), ("out", None)] {
        create_note(
            &app,
            &token,
            json!({"id":id,"title":"Budget plan","content":"budget plan",
                   "workspace_id":workspace,"collection_id":collection}),
        )
        .await;
    }
    settle_index().await;

    let turn = |collection: &str, only: bool| {
        json!({"token": token, "message": "what is the budget plan?",
               "workspace_id": workspace, "collection_id": collection,
               "collection_only": only})
    };
    let sources = |frames: &[Value]| {
        let frame = frames.iter().find(|f| f["type"] == "sources").cloned();
        let notes = frame.unwrap()["notes"].as_array().unwrap().clone();
        let mut ids: Vec<String> = notes
            .iter()
            .map(|n| n["id"].as_str().unwrap().to_string())
            .collect();
        ids.sort();
        ids
    };
    let kept = chat_request(state.clone(), turn("work", true)).await;
    assert_eq!(sources(&kept), ["in"]);

    let gone = chat_request(state, turn("missing", true)).await;
    assert_eq!(gone.last().unwrap()["type"], "error", "{gone:?}");
}

/// With no workspace named, a turn reads all of them, less those whose owner
/// turned chat off.
#[tokio::test]
async fn chat_over_every_workspace_skips_the_closed_ones() {
    let (state, _calls) = chat_state(&[r#"{"search": "budget plan"}"#, "Here."]).await;
    let app = build_app(state.clone());
    let (token, _) = register(&app, "ada").await;
    configure_llm(&app, &token).await;
    create_note(&app, &token, json!({"id":"home","title":"Budget plan"})).await;
    for (id, chat) in [("open", true), ("closed", false)] {
        let (_, made) = send(
            &app,
            "POST",
            "/api/workspaces",
            Some(&token),
            Some(json!({"name":id})),
        )
        .await;
        let workspace = made["id"].as_str().unwrap();
        create_note(
            &app,
            &token,
            json!({"id":id,"title":"Budget plan","workspace_id":workspace}),
        )
        .await;
        let (status, body) = send(
            &app,
            "PATCH",
            &format!("/api/workspaces/{workspace}"),
            Some(&token),
            Some(json!({"ai":{"chat":chat}})),
        )
        .await;
        assert!(status.is_success(), "{body}");
    }
    settle_index().await;

    let frames = chat_request(state, json!({"token": token, "message": "budget plan?"})).await;
    let frame = frames.iter().find(|f| f["type"] == "sources").unwrap();
    let mut ids: Vec<&str> = frame["notes"]
        .as_array()
        .unwrap()
        .iter()
        .map(|n| n["id"].as_str().unwrap())
        .collect();
    ids.sort_unstable();
    assert_eq!(ids, ["home", "open"]);
}
