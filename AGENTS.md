# AGENTS.md

## Instruction source

`AGENTS.md` is the canonical repository guidance for all coding agents. Keep Claude-specific repository instructions here too, rather than adding a separate `CLAUDE.md` or `agent.md`.

## Purpose and scope

This file is the working map for agents modifying this repository. It applies to the whole tree unless a more specific `AGENTS.md` is added below it.

The product is named Skippy in the UI and packages; the repository is named `sticky_notes`. It is a Flutter web/iOS/Android/macOS/Windows client backed by a Rust axum API with SQLite persistence. The defining implementation constraints are optimistic client interactions, offline-capable writes, participant-scoped data access, and optional self-hosted AI services.

Flutter (`app/`) and Next.js (`web/`) are both supported clients. For every
shared product feature, UI adjustment, or behavior fix, implement and verify
the equivalent change in both clients in the same task. Trace both entry points
and use the same translations for shared strings. When a request explicitly
targets one platform or the change is platform-specific, check the counterpart
and keep the implementation in the applicable client.

Before changing code:

1. Read the root `README.md` for supported behavior and setup.
2. Run `git status --short`; the worktree may contain user or another agent's changes. Preserve unrelated edits.
3. Trace the relevant contract across both client and server when changing API data or behavior.

## Git and release flow

Work from `dev` by default. Pushing `dev` runs CI and publishes the rolling
`ghcr.io/lucasgenoud/skippy:dev` image (and matching docs image).
Only merge to `main` and change the app/server versions for an explicitly
requested release; `main` publishes the stable `:latest` images.

## Quick verification

Run commands from the indicated package directory:

```sh
cd backend
cargo test
cargo clippy --all-targets -- -D warnings

cd ../app
flutter analyze
flutter test
```

For a focused iteration, pass a Rust test filter or a Flutter test file, for example:

```sh
cd backend && cargo test --test api versions
cd app && flutter test test/notes_store_test.dart
```

Some backend integration tests start local HTTP listeners for unfurl, S3, or service fakes. A restricted execution environment must permit loopback sockets for those tests.

Format touched Dart files with `dart format`. Format touched Rust files with `cargo fmt -- <files>` or an equivalent focused command. A whole-tree `cargo fmt --check` may expose pre-existing formatting drift; do not mix unrelated formatting churn into a focused change.

## Runtime architecture

### Client startup and state

`app/lib/main.dart` creates the long-lived `ApiClient`, `AuthStore`, `LinkPreviewCache`, and platform share intake. Once authenticated, it creates user-scoped `NotesStore` and `SettingsStore` instances.

`AuthStore` restores a token and cached user at startup. If the server is unavailable, a previously authenticated user can enter the app from the local cache. Do not turn initial connectivity into a hard startup dependency.

`NotesStore` is the central client domain store. Mutations are optimistic and are represented by serializable pending operations. The store persists note metadata and its operation queue through `PrefsLocalCache`, retries transient failures, drops permanent client failures, and refetches after WebSocket change notifications. Pure note transformations are split into:

- `state/note_collection.dart`: sorting, filtering, searching, and view selection.
- `state/board_layout.dart`: grouping notes into board columns.
- `state/note_conversion.dart`: conversion between text, markdown, and checklist content.
- `state/checklist_suggestions.dart`: ranking of checklist typing suggestions, including near matches a letter or two off.
- `state/checklist_tree.dart`: the pure rules for nested checklists (which rows form a subtree, what a check cascades to, what may be indented).
- `state/inline_images.dart`: the `![alt](attachment:id)` syntax that places a markdown note's own pictures in its text, and which pictures stay in the mosaic.
- `state/text_color.dart`: the `[text](color:red)` syntax that colours text in a markdown note (web: `lib/state/text-color.ts`).
- `state/note_links.dart`: the `[[id|Title]]` note-link syntax, backlinks, link candidates, and the rules that make a link move and delete as one unit in the editor.
- `state/pending_operation.dart`: persisted optimistic operation types and JSON encoding.
- `state/sparse_position.dart`: the sparse `position` arithmetic every drag-reorder shares (cards, columns, labels, collections, smart views).
- `state/collection_edit.dart`: lands a collection editor's changed fields on the collection as it is at save time (web: `lib/state/collection-edit.ts`).
- `state/starter_notes.dart`: the notes a just-created account opens on; `NotesStore` adds them after its first successful load.
- `state/bulk_import.dart`: the awaited server writes behind backup restore and Keep import; `NotesStore` only decides when one may run.
- `models/reminder_repeat.dart`: a reminder's repeat rule and its wire text (web: `lib/models/reminder-repeat.ts`; server: `repeat.rs`).
- `state/drawing.dart`, `state/tracker.dart`, `state/bookmark.dart`: drawing strokes, the counter/habit log, and when a note reads as a bookmark. Their widgets live in `widgets/drawing/` and `widgets/tracker/`; the bookmark card is in `widgets/link_preview.dart`.
- `state/snapshot_reuse.dart`: keeps the previous instance of each record a refetch returned unchanged, so identity-based selectors skip what did not change.
- `state/version_diff.dart`: what changed between two versions of a note, by line and then by word (web: `lib/state/version-diff.ts`). Drawings and trackers are never diffed.
- `state/chat_reach.dart`: which notes a chat turn may read, and where it files new ones.
- `state/notes_cache_doc.dart`: encoding of the offline snapshot (notes, taxonomy, queue, sync issues); `state/sync_issue.dart`: a write the server refused for good.

The WebSocket is a change nudge, not a stream of note patches. Multiple notifications are debounced and lead to a refetch. Last-write-wins remains the collaboration model.

### Server startup and requests

`backend/src/main.rs` reads configuration and wires the SQLite repository, disk or S3 file store, WebSocket hub, managed settings, reminder scheduler, optional embedding service, optional Whisper client, optional OCR client, and static Flutter web serving.

`backend/src/lib.rs` defines `AppState` and `build_app`. Integration tests reuse this router with in-memory SQLite and deterministic fakes.

Normal request flow is:

```text
axum route -> feature handler -> SqliteRepository/FileStore/service -> response
                                      |
                                      +-> background indexing, labeling,
                                          notification, transcription, or WS nudge
```

Keep slow or optional work off the response latency path when the existing behavior does so. Content-changing note operations can schedule versioning, semantic indexing, automatic labeling, and collaborator notifications. Pure organization changes should not accidentally invoke all content pipelines.

Notes chat uses one WebSocket connection per turn. The assistant router can answer directly, search notes, or plan a write. Create/append actions should reuse the same post-write pipelines as ordinary note edits instead of implementing a second consistency path.

A turn reads one of three places, picked on the chat screen (`state/chat_reach.dart`, web `features/chat/chat-reach.ts`): the open collection (`collection_only`), the open workspace (the default), or every workspace (no `workspace_id`). Reading every workspace runs on the AI of the asker's own default workspace, files new notes there, and skips workspaces whose owner turned chat off. A collection the server cannot use is refused, never widened to its workspace.

## Repository map

### Root and deployment

- `README.md`: what Skippy is, its features and the smallest install; everything else is a link to the documentation.
- `Dockerfile`: builds Flutter web and Next.js, compiles the Rust binary, and produces the full-stack runtime image. Next.js is the default web client. `FORCE_FLUTTER_WEB=true` selects Flutter.
- `docker-compose.yml`, `docker-compose.simple.yml`, `docker-compose.all.yml`: three self-contained stacks, each run alone with `-f`: the app on disk storage; plus Whisper and Tesseract; plus Garage (its config inlined) for S3 storage. A change to the server service belongs in all three. None defines Watchtower.
- `.github/workflows/test.yml`: clippy and every test suite, on pushes to `dev` and `main` and on pull requests. It does not hold back the image build.
- `SECURITY.md`: how to report a vulnerability in private.
- `.forgejo/workflows/build.yml`: full-stack image build and registry push on the `homeserver-runner` label.
- `mkdocs-material/docs/`: documentation for people who use or host Skippy, in short sentences (Simplified Technical English); nothing about the code. `setup.md` stays short: the one Compose file most people need. Its menu follows the task: Use Skippy (`notes.md`, `organize.md`, `reminders.md`, `sharing.md`, `import-export.md`), Install (`setup.md`, `domain.md`, `devices.md`), AI (`services.md` for the services set up in the app, `assistants.md`, `whisper.md`, `cohere.md`), Manage (`maintenance.md`, `backups.md`, `sso.md`, `storage.md`, and `configuration.md`, the reference for every environment variable).

### Backend

- `backend/src/main.rs`: process composition and environment-dependent service construction.
- `backend/src/web_client.rs`: which web client the binary serves, and how its files are found and cached.
- `backend/src/lib.rs`: shared state, middleware, route registration, static web fallback.
- `backend/src/config.rs`: managed setting descriptors and environment parsing.
- `backend/src/models.rs`: domain structures plus HTTP request/response payloads.
- `backend/src/auth.rs`: password hashing, token authentication, and authenticated-user extraction.
- `backend/src/error.rs`: API error shape and HTTP status conversion.
- `backend/src/handlers/mod.rs`: feature exports and shared handler helpers.
- `backend/src/handlers/auth.rs`: registration, login, logout, current user, the signed-out password reset (mail-gated, one-shot links), and the single sign-on endpoints.
- `backend/src/oidc.rs`: the OpenID Connect client behind single sign-on: discovery, the code flow with PKCE, ID token claim checks, and the in-memory pending sign-ins and handoff codes.
- `backend/src/handlers/notes.rs`: note CRUD, reorder, trash purge, checklist history, and note mutation orchestration.
- `backend/src/handlers/versions.rs`: version timeline and restores.
- `backend/src/handlers/attachments.rs`: multipart upload, signed serving, ranges, transcription trigger, deletion.
- `backend/src/handlers/sharing.rs`: collaborator lookup, add/remove, and permission rules.
- `backend/src/handlers/workspaces.rs`: workspace CRUD, membership, and the default workspace every account starts with.
- `backend/src/handlers/collections.rs`: member-managed collection settings and deletion to trash.
- `backend/src/handlers/workspace_copy.rs`: structure/full workspace copies with independent attachments and durable rollback.
- `backend/src/handlers/labels.rs`: workspace labels and note-label membership.
- `backend/src/handlers/stages.rs`: workspace board columns. A near-copy of `labels.rs` on purpose; see the stages/labels contract below before merging the two.
- `backend/src/handlers/settings.rs`: opaque per-user settings document and managed descriptors.
- `backend/src/handlers/search.rs`: semantic query, stats, and background reindex endpoints.
- `backend/src/handlers/chat.rs`: streaming note-chat WebSocket: routing, retrieval and the answer. Its child module `chat/writes.rs` applies a planned create, append or update and confirms it.
- `backend/src/handlers/events.rs`: ordinary change-event WebSocket.
- `backend/src/handlers/unfurl.rs`: authenticated link-preview endpoint and cache integration.
- `backend/src/handlers/mail_recipients.rs`: confirming an email address with a code; `mail_codes.rs` keeps the codes and `notify/recipients.rs` holds back mail to anyone unconfirmed.
- `backend/src/handlers/probes.rs`: tests for unsaved LLM and notification configurations.
- `backend/src/handlers/tokens.rs`: personal access tokens (list, create, revoke), managed only from a session.
- `backend/src/handlers/avatars.rs`: profile pictures: upload, removal, and serving to people who share a workspace or note with their owner.
- `backend/src/handlers/mcp.rs`: the stateless Streamable HTTP MCP endpoint (JSON-RPC framing, version negotiation); `mcp_tools.rs` holds its tools.
- `backend/src/handlers/background.rs`: shared post-write jobs for versions, search, auto-labeling, and notifications.
- `backend/src/services.rs`: the speech, image text and embedding services an account brings in its settings, and how they are built. `handlers/workspace_services.rs` picks the one a workspace uses and catches its notes up after a change.
- `backend/src/outbound.rs`: what an address a user entered may reach, with `TRUSTED_SERVICE_HOSTS` as the operator's list of exceptions.
- `backend/src/handlers/workspace_ai.rs`: the AI a workspace runs on, its owner's provider behind its own switches. Every AI read site resolves through it.
- `backend/src/store/mod.rs`: shared SQLite result and cleanup types.
- `backend/src/store/sqlite.rs`: SQLite account, workspace, note, and taxonomy implementation plus shared helpers.
- `backend/src/store/sqlite_accounts.rs` (users, sessions, password resets), `sqlite_reminders.rs`, `sqlite_labels.rs`, `sqlite_link_previews.rs`, `sqlite_stages.rs`, `sqlite_attachments.rs`, `sqlite_avatars.rs`, `sqlite_history.rs`, `sqlite_sharing.rs`, `sqlite_infrastructure.rs`, `sqlite_tokens.rs`, `sqlite_views.rs`: focused SQLite repository implementations. `sqlite.rs` keeps the pool, shared query fragments, workspaces, collections and notes.
- `backend/src/store/sqlite_schema.rs`: current schema creation; `sqlite_schema/migrations.rs` brings older databases up to it.
- `backend/src/store/sqlite_rows.rs`: SQL row structs and conversion into domain models.
- `backend/src/cleanup.rs`: durable retry worker for attachment and vector cleanup enqueued by relational deletes.
- `backend/src/backup.rs`: nightly backups (database copy, shared attachments, retention) and the `restore` command; `store/sqlite_backup.rs` copies and verifies the database, `tests/backup.rs` covers both.
- `backend/src/telemetry.rs`: structured request/background events, request IDs, and background failure accounting.
- `backend/src/rate_limit.rs`: bounded in-process limiter for unauthenticated authentication attempts.
- `backend/src/files.rs`: independent `FileStore` seam, disk and S3 implementations, signing helpers.
- `backend/src/search.rs`: embeddings API client, sqlite-vec tables, indexing and search implementation.
- `backend/src/transcribe.rs`: the transcription interface and its two HTTP clients, the Whisper web service and any OpenAI-compatible API. Its child module `transcribe/vllm_sleep.rs` puts an idle vLLM to sleep and wakes it for the next clip.
- `backend/src/ocr.rs`: image text recognition interface, HTTP implementation, reply parsing, and which image types are worth reading.
- `backend/src/assist/`: the pure LLM helpers, one file per feature: `settings.rs` (effective LLM settings, rewrite tasks), `labeling.rs`, `chat.rs` (routing, retrieval query, answer prompts) and `write_plan.rs` (chat write planning and its structured-output parsing). `mod.rs` re-exports them, so callers keep writing `assist::name`.
- `backend/src/llm.rs`: OpenAI-compatible completion and streaming client.
- `backend/src/notify.rs`: reminder scheduler (notes and checklist items) and
  the ntfy/Telegram connectors; SMTP is in `notify/email.rs`, the due-reminder sweeps in `notify/reminders.rs`.
- `backend/src/unfurl.rs`: outbound URL validation, SSRF protections and fetching; `unfurl/html.rs` parses the metadata, `unfurl/images.rs` handles preview pictures.
- `backend/src/repeat.rs`: parses a reminder's repeat rule and works out its next date.
- `backend/src/inline_images.rs`: reads `![alt](attachment:id)`, to keep it out of search and the LLM and to remap ids in workspace copies.
- `backend/src/text_color.rs`: reads coloured text, to keep its syntax out of search, the LLM and assistants.
- `backend/src/note_links.rs`: reads `[[id|Title]]` links, to show them as titles to search and the LLM and to remap them in workspace copies.
- `backend/src/ws.rs`: per-user event fan-out hub.
- `backend/tests/api/main.rs`: modular API integration test entry point.
- `backend/tests/api/helpers.rs`: real-router harness and deterministic fake services.
- `backend/tests/api/*.rs`: behavior grouped by API feature.
- `backend/tests/api/stages.rs`: board columns, including the rules that keep them independent of labels.
- `backend/tests/api/templates.rs`: where templates stay out of, and what they refuse.
- `backend/tests/api/mcp.rs`: token lifecycle, the MCP handshake, scope enforcement, and that tools see only what the account sees.
- `backend/tests/api/sso.rs`: single sign-on against a fake OpenID Connect provider on loopback.
- `backend/tests/api/services.rs`: owners' own services, the server's as default, and what members learn about them.
- `backend/tests/api/workspace_ai.rs`: owner-provider AI for members, per-workspace switches, and what members learn about the owner's setup.
- `backend/tests/s3.rs`: S3 file-store behavior against a local fake server.

### Offline web

- `web/service-worker/worker.js`, `app/web/sw.js`: the service worker of each web client, both served as `/sw.js`. `npm run build` fills in the first one's file list (`web/scripts/build-service-worker.mjs`); neither touches `/api`.

### Flutter client

- `app/lib/main.dart`: dependency wiring, authentication gate, user-scoped stores, theme binding.
- `app/lib/l10n/`: the interface's languages. `app_en.arb` is the template and `app_fr.arb` must carry every key (`test/l10n_test.dart` checks); `flutter gen-l10n` writes `app_localizations*.dart`, which are committed. Widgets read strings through `context.l10n`; stores, formatters and enum labels, which have no context, through `L10n.current`, which the app's builder keeps on the shown language. The language is the per-user `language` setting, the device's by default.
- `app/lib/theme.dart`: the whole colour system. Surfaces follow one depth model: the canvas (`surfaceDim`) is the ground, surfaces (`surface`) rise off it for cards, chrome, dialogs, menus and toasts, and troughs (`boardColumnColor`) recess into it. Neutrals are the accent's hue at a fixed low saturation, so changing the accent retints the app. The accent has two roles: `primary` for text and icons that need contrast on a surface, `primaryContainer` for the accent as a fill, at full strength, with `onPrimaryContainer` chosen for legibility on it. Change colours here, not in individual widgets.
- `app/lib/api/api_client.dart`: feature-level HTTP implementation of the `Api` abstraction in its `api_interface.dart` part. `api_transport.dart` owns shared URL, auth, timeout, decode, and WebSocket transport. UI/state code should depend on `Api`, not directly on HTTP.
- `app/lib/models/note.dart`: notes, checklist items, labels, collaborators, versions, attachments, settings-related value types.
- `app/lib/models/workspace.dart`: workspace and its roster.
- `app/lib/models/chat.dart`: chat frames, citations, tool/write states.
- `app/lib/models/link_preview.dart`: unfurl response and cache model.
- `app/lib/models/notify_channels.dart`: frontend notification connector registry.
- `app/lib/models/search_stats.dart`: semantic index diagnostics.
- `app/lib/state/auth_store.dart`: session restoration, login/register/logout, offline authentication fallback.
- `app/lib/state/notes_store.dart`: optimistic note domain, sync queue, retry, WebSocket refresh, local persistence. Its `part` files add the rest of its API as extensions: `notes_store_workspaces.dart` (workspaces and collections), `notes_store_labels.dart`, `notes_store_stages.dart`, `notes_store_attachments.dart` (files and audio notes), `notes_store_organizing.dart` (color, reminders, archive, trash, order), `notes_store_sharing.dart` (sharing, history, semantic search), and `notes_store_sync.dart` (the write queue). Fields, overrides and anything calling `super` stay in the class.
- `app/lib/state/sync_retry_policy.dart`, `workspace_reconciliation.dart`: focused retry and workspace-state rules extracted from `NotesStore`.
- `app/lib/state/settings_store.dart`: defaults, JSON persistence, managed settings, capabilities, and setting mutations.
- `app/lib/state/local_cache.dart`: per-user cached notes and persisted pending operations.
- `app/lib/state/picture_shapes.dart`: each note picture's width over height, kept on the device so an opened note lays out at its final height (web: `features/notes/card/note-image.tsx`).
- `app/lib/state/link_preview_cache.dart`: in-memory/client preview cache and fetch coalescing.
- `app/lib/state/avatar_cache.dart`, `widgets/user_avatar.dart`, `util/avatar_image.dart`: profile pictures, fetched once per version, drawn over the initial, and cropped to a small square before upload.
- `app/lib/state/share_intake*.dart`: Android/iOS share-sheet payload intake with platform stubs.
- `app/lib/state/editor_history.dart`: editor undo/redo grouping.
- `app/lib/screens/login_screen.dart`: authentication and the "Forgot password?" request dialog. The server row above the form and the "Where are your notes?" step that replaces it are in `login_screen_server.dart`; how a typed or pasted address becomes candidates to probe is `util/server_address.dart` (web: `features/auth/server-url.ts`). In a browser, a server with a `PUBLIC_URL` answers only its own page, so the web's `features/auth/server-probe.ts` tells such a server from one that is down and links to it.
- `app/lib/screens/reset_password_screen.dart`: the form behind an emailed reset link; runs outside the signed-in app like the public share page.
- `app/lib/screens/home_screen.dart`: main coordinator for views, selection, search, reorder, navigation, keyboard shortcuts, and share intake. Bulk selection actions are in `home_screen_selection.dart`, the shortcut bindings and intents in `home_screen_shortcuts.dart`, searching in `home_screen_search.dart`, and the page under the top bar in `home_screen_body.dart`.
- `app/lib/screens/editor_screen.dart`: note-kind editing, drafts, attachments, recording, find-in-note, and save lifecycle. Its `part` files add the rest as extensions on the state: `editor_screen_actions.dart` (pin, archive, move, duplicate, AI rewrite, convert), `_checklist`, `_content` (the fields), `_uploads`, `_links`, and `_edge_swipe`. Fields, overrides and `setState` (reached through `_rebuild`) stay in the class.
- `app/lib/screens/history_screen.dart`: version display and restore; `widgets/version_changes.dart` draws what each version added and removed, in `diffColors` from `theme.dart`.
- `app/lib/screens/settings_screen.dart`: the account settings index. A phone opens one page at a time; a wide window keeps the index beside the open page.
- `app/lib/widgets/settings/settings_pages.dart`: the `SettingsPage` groups (account, appearance, reminders, AI & search, sharing & access, backup & import, about) and each page's rows. A page may hold a few of its own, one level down and no further: they name it as `parent` and stay out of the index (web: `settingsParent` in `lib/router.ts`). AI & search has one per feature, whose row shows its current state. The index also lists every workspace, so each setting is reachable from it.
- `app/lib/screens/chat_screen.dart`: streamed notes chat, citations, and write confirmation/result UI. `widgets/chat_reach_button.dart` shows and changes which notes it reads.
- `app/lib/widgets/masonry.dart`: custom animated masonry layout and drag reorder; each tile's motion is in `masonry_tiles.dart`.
- `app/lib/widgets/board/`: the board view (side-by-side columns on wide screens, paged on phones), the column picker, and the stage editor.
- `app/lib/widgets/journal/`: the calendar layout, with notes grouped by creation date in a month browser or an all-dates timeline. Its rules live in `state/journal.dart`; the month grid it shares with Reminders is `widgets/month_calendar.dart`.
- `app/lib/widgets/reminders/`: the Reminders view (agenda by day, month calendar, place reminders; calendar beside the agenda on wide screens, a tab on phones) and the shared reminder editing helpers the editor also uses. Its rules live in `state/reminder_agenda.dart`.
- `app/lib/widgets/glyph_picker.dart`: the inline icon picker and the searchable icon browser; the icon set itself (`kGlyphs`, keys never renamed) is in `util/label_style.dart`.
- `app/lib/widgets/note_card.dart`: the card shell (open, hover, select, swipe); its `note_card/` parts draw the content, the labels, and the hover actions.
- `app/lib/widgets/image_mosaic.dart`: the animated grid a note's pictures sit in, on the card (up to four, the last counting the rest) and in the editor (all of them). `widgets/editor/image_viewer.dart` steps through them full size.
- `app/lib/widgets/note_actions.dart`: archive, trash, copy, share, AI rewrite and the upload limit, shared by the card, the editor and the home screen. `state/note_availability.dart` decides which of them a note offers.
- `app/lib/widgets/assignee.dart`: the face of the person a note is assigned to, and the sheet that picks them (web: `features/notes/assignee.tsx`).
- `app/lib/widgets/template_picker.dart`: the sheet of templates a note is started from (web: `features/notes/template-picker.tsx`).
- `app/lib/widgets/page_header.dart`: the title block a destination opens with (Reminders, Archive, Trash). Small-caps group labels use `sectionLabelStyle` in `theme.dart`.
- `app/lib/widgets/row_aligned_field.dart`: puts a text field or an avatar row among list rows on the rows' icon and title columns (`rowAlignedFieldDecoration`, `avatarTitleGap`).
- `app/lib/widgets/animated_swap.dart`: a slot whose content changes size (`AnimatedReveal` for one that comes and goes). Never put an `AnimatedSwitcher` in an `AnimatedSize`: it stalls, then jumps. `design_tokens_test.dart` checks, and `test/smooth.dart` tests a tap frame by frame.
- Two things swapping in one spot never show at once: every `AnimatedSwitcher` takes a `Motion.swapIn*` curve with `Motion.swapOut`, or says why not in a `// May overlap:` comment above it. `design_tokens_test.dart` checks, and `swap_overlap_test.dart` measures the shared widgets.
- `app/lib/widgets/small_spinner.dart`, `confirm_dialog.dart`, `chip_row.dart`, `opens_note.dart`, `auth_page.dart`, `calendar_panes.dart`: small shared pieces (busy spinner, yes/no dialog, chip row, morph-to-editor wrapper, signed-out page frame, calendar-beside-list layout). Reuse them before writing another.
- `app/lib/widgets/repeat_field.dart`: the repeat choice in the reminder picker (web: `components/common/repeat-field.tsx`).
- `app/lib/widgets/elsewhere.dart`: search matches in the workspace's other collections (web: `features/notes/elsewhere.tsx`).
- `app/lib/widgets/conflict_dialog.dart`: compares two colliding edits and keeps one or both (web: `features/shell/conflict-dialog.tsx`).
- `app/lib/widgets/reminder_chip.dart`: the shared "when" pill, used by the card
  for a note's reminder and by the checklist editor for a row's.
- `app/lib/widgets/swipe_to_archive.dart`: the touch-only swipe that archives a card from the grid.
- `app/lib/widgets/checklist/animated_checklist.dart`: checklist editing, reordering, checked-section animation, and suggestions. Its `part` files are `checklist_row_input.dart` (the row text-input workarounds: empty-row marker, iOS space repair), `checklist_drag.dart` (nesting and reorder drags) and `checklist_suggestion_popup.dart`.
- `app/lib/widgets/quick_add_bar.dart`: inline text, checklist, and markdown drafts plus image-note creation.
- `app/lib/widgets/editor/`: extracted editor attachment, text-field, and bottom-bar pieces, the desktop open/close morph, and the home-screen widget help.
- `app/lib/widgets/settings/`: extracted settings sections and shared managed/probe UI.
- `app/lib/widgets/workspace_menu.dart`: workspace switcher, create/rename, roster management, and the move-a-note picker.
- `app/lib/models/account_service.dart`, `app/lib/widgets/settings/service_section.dart`: the three services an account can bring, their fields, and the row and dialog that edit them (web: `lib/models/account-service.ts`, `features/settings/ai/service-row.tsx`).
- `app/lib/widgets/workspace_ai_section.dart`: a workspace's AI switches, editable by its owner and read-only for members, on the page `screens/workspace_ai_screen.dart` opens from the workspace's settings (web: `/workspaces/<id>/ai`).
- `app/lib/widgets/file_drop*.dart`, `audio_player*.dart`, `audio_recorder*.dart`: conditional web/native implementations. Both audio players draw `audio_player_view.dart`, so they look the same by construction.
- `app/lib/util/sso_browser*.dart`: the browser half of single sign-on, an auth session on native, a page redirect to `/sso` on the web.
- `app/lib/util/launch_action.dart`: the `skippy://` deep links every outside entry point opens (widget taps, Siri and Shortcuts, Control Center, the Android tile and launcher shortcuts). `app_intent_launches.dart` carries iOS App Intents across, which run before Dart is listening; the intents live in `ios/Skippy Widget/NewNoteIntent.swift`, built into both the app and the widget extension.
- `app/lib/util/app_menu.dart`: Preferences in the Mac's menu bar, sent by `MainFlutterWindow.swift`.
- `app/lib/util/runtime_config*.dart`, `connectivity*.dart`, `download*.dart`: platform-conditional infrastructure. Keep `dart:html` and `dart:io` out of shared files.
- `app/lib/util/note_export.dart`: JSON, Markdown, and plain-text export.
- `app/lib/util/keep_import.dart`: pure parsing of a Google Takeout Keep zip; `NotesStore.importKeep` adds the result without replacing anything.
- `app/lib/util/linkify.dart`, `highlight.dart`, `mime.dart`, `note_image.dart`: pure display/content helpers.
- `app/lib/util/network_error.dart`: plain-language wording for requests that never reached the server. Paired with `ApiException.serverMessage`/`statusSummary`, these guarantee every failure the UI shows carries text, including empty bodies and proxy error pages.
- `app/lib/util/motion.dart`, `snack.dart`, `label_style.dart`: shared UI conventions.
- `app/lib/util/skippy_icons.dart`: icons Material lacks (the Markdown mark), from `assets/icons/SkippyIcons.ttf`, which `scripts/build-icon-font.py` builds. The web client draws the same outlines in `web/src/lib/theme/material-icons.ts`; change both together. The web's Material Icons font is a subset: a new icon also needs its codepoint in `material-codepoints.ts` and its glyph in `web/public/fonts/MaterialIcons/MaterialIcons.woff`, or it draws nothing.
- `app/lib/util/app_fonts.dart`: the selectable typefaces and their on-demand loader. The fonts are plain assets, not pubspec `fonts:`, because the web engine downloads every declared font before its first frame.
- `app/test/fake_api.dart`: in-memory implementation of the full `Api` seam.
- `app/test/notes_store_test.dart`, `settings_store_test.dart`: state and synchronization coverage.
- `app/test/widget_test.dart` and feature test files: widget and integration-style client behavior.

## Cross-layer contracts and invariants

### Wire models

Rust payloads in `backend/src/models.rs`, Dart models in `app/lib/models`, methods in `ApiClient`, and `FakeApi` form one contract. When a field or endpoint changes, update every affected side and both test suites. Confirm null semantics: omission and explicit `null` are intentionally different for some PATCH fields such as reminders.

Supported note kinds are `text`, `markdown`, `checklist`, `audio`, `drawing`, and `tracker`. A drawing's `content` is its strokes and a tracker's is its day-by-day log, both client-encoded JSON (`state/drawing.dart`, `state/tracker.dart`). Such content is data, not words: `holds_data`/`prose` on the server and `NoteKind.holdsData`/`Note.prose` on the client keep it out of search, the LLM, assistants, exports, AI rewrites, appends and kind conversion. Allowing a new kind widens the `kind` CHECK on `notes` and `note_versions`, which `migrate_note_kinds` brings existing databases up to. A bookmark is not a kind: `state/bookmark.dart` shows a text or markdown note whose first line is its only link as one. Audio transcript state is separately represented as none, pending, done, or failed. Do not infer transcription state only from whether transcript text is empty.

`workspace_id` is optional on note and label creation and resolves to the caller's default workspace; that is a deliberate API default, not a compatibility shim. On the client, a note filed in a workspace the user does not belong to, reached through a per-note share, surfaces in their default workspace; `WorkspaceScope` in `state/note_collection.dart` is the single place that rule lives.

### Permissions and ownership

Every note and label belongs to exactly one workspace. The workspace is the note's sole owner; `notes.created_by` is nullable attribution and grants no lifecycle authority. A participant is a direct collaborator or a member (including the owner) of the workspace holding it, so new note-related queries should go through `participant_ids`/`is_participant` rather than reading `note_shares` directly.

SQLite repository queries are participant-scoped. A non-participant should normally receive not found rather than learning that a note exists. The owning workspace's owner controls destructive sharing and note lifecycle actions, including moving a note between workspaces; members and direct collaborators can edit. Workspaces have an owner plus flat members: only the owner renames, deletes, or changes the roster, and members may leave. Deleting a workspace permanently deletes every note and attachment it contains, regardless of creator; leaving or being removed never moves or deletes workspace-owned notes. Deleting an account deletes its owned workspaces but preserves notes it created in other users' workspaces, clearing creator attribution. A user's default workspace can never be deleted or left while the account exists.

Labels are a workspace's shared taxonomy, not personal state: every member sees and applies the same set. Someone who reached a note through a direct share is not in its workspace, so they see none of its labels and their `label_ids` patch is ignored rather than clearing what members attached. Pin, archive, reminder, color, and custom ordering are shared note state.

A label is offered in its whole workspace (`labels.collection_id` NULL) or limited to one collection. A note only carries labels offered where it is filed: `set_note_labels` skips the others, `prune_foreign_labels` drops them when the note changes collection or workspace, narrowing a label strips it from notes elsewhere in the same transaction, and deleting a collection deletes its labels. Names stay unique across the workspace. A label PATCH without `collection_id` keeps the scope, so a client predating scopes cannot widen one; `null` widens it. On the client, `NotesStore.labels` is what the open collection offers and `labelsForNote` what a note may carry; `labelById` still resolves any label for display.

Stages (board columns) belong to collections and inherit workspace membership, and are deliberately a separate system from labels: a note carries any number of labels via `note_labels` and at most one stage via `notes.stage_id`, so the exclusivity a board needs is a schema fact rather than a rule the client maintains. The two must stay independent. Do not merge `handlers/stages.rs` into `handlers/labels.rs` or introduce a shared "workspace taxonomy" abstraction, they read alike, and the duplication is the cheaper side of that trade. A patch carrying `stage_id` must never write `note_labels`, and one carrying `label_ids` must never write `stage_id`; `backend/tests/api/stages.rs` pins both directions. Shared code between the two is allowed only over primitives (both resolve a hex colour through `PaletteEntry.hexToColor`), never over each other's types.

A note's stage must belong to the note's collection (and workspace). `prune_foreign_stage` is the single-stage counterpart of `prune_foreign_labels` and is what stops a stray or foreign stage id from sticking; a workspace move clears the stage for the same reason it drops the old labels. `stage_position` orders cards within a column and is separate from `position` on purpose, so arranging the board never reshuffles the grid. A move is one patch carrying both `stage_id` and `stage_position`, not a stage change chased by a reorder.

Recheck the entire permission matrix when adding a note-related endpoint. Do not fetch a raw row first and bolt on an inconsistent permission check if an existing participant-scoped repository method can express the operation.

### Collections

Every note is filed in one collection inside its owning workspace. Collections
share membership permissions; all members can change settings, move notes
between collections, delete collections and duplicate workspaces. A collection
move preserves workspace labels, drops labels limited to the old collection,
and clears the stage. Deleting a collection tombstones
it and sends its notes to workspace trash; restore requires a live destination.
Workspace deletion and permanent note deletion retain their owner-only rules.
General is an ordinary, renameable and deletable base collection. The upgrade
files existing workspace notes and stages into General without rewriting IDs.

Collection layout, icon, color and default sort are shared settings. Active
collection and temporary sort choices are local navigation state. Labels are
workspace definitions, each offered everywhere or in one collection; smart
views remain workspace-wide definitions, applied within the collection.
Archive, reminders and trash retain workspace scope. Queued note creates keep
their original filing fields so later moves cannot overtake collection creation.

Workspace duplication copies structure or structure plus non-trashed notes,
including attachments, without memberships, shares, links or history. Reminders
are opt-in. `workspace_copies` marks hidden incomplete destinations; errors and
startup recovery delete them through durable cleanup. It is not a job scheduler.

### Assignee

A note has at most one assignee (`notes.assignee_id`), always someone who can already open it: assigning never grants access. Anyone who can edit the note may change it. It clears in the same transaction that takes the person's access away (`prune_assignees_tx` on a roster change, an unshare, a move to another workspace), and account deletion sets it to NULL. It is organization, not content: no version, reindex or labeling. The new assignee is told through their own notification channels, except when they assigned themselves. `NoteView.assignee` carries the person, so a direct collaborator outside the workspace sees the name too. `assignee:me` in a search means whoever is looking, which is what lets a shared smart view use it. Workspace copies and backups drop assignees, as they carry no memberships. The clients work out who can be offered in `NotesStore.peopleOn` and `web/src/lib/state/assignees.ts`; the picker is `widgets/assignee.dart` and `features/notes/assignee.tsx`.

### Templates

A template is a note with `notes.is_template` set, so it keeps its kind, checklist, color and labels, is shared with its workspace, and is edited in the ordinary editor. The flag is fixed at creation: saving a note as a template and starting a note from one are both client-side copies (`NotesStore._addCopy`, web `addCopy`), which work offline, untick every row and empty a tracker's log. The new note lands in the open collection and drops labels not offered there.

A template appears on the Templates page and in Trash, nowhere else. `is_live()` on the server and `Note.isLive`/`isLiveNote` on the clients mean "neither trashed nor a template"; use them, not `!trashed`, wherever only real notes belong (search, chat, assistants, public links, stats, exports, widgets, note links). Templates take no reminder, assignee, files, share, archive or column (`NoteAvailability.canUseAsNote`); the server refuses reminders and ignores an assignee. Deleting a collection moves its templates to another one, and only trashes them when it was the last. Structure-only workspace copies and backups carry them.

### Smart views and ownership boundaries

Smart views belong to a workspace, like labels and stages. `smart_views` stores
one definition per `(workspace_id, id)`; every workspace member may edit it,
and direct note sharing grants no access. `WorkspaceView.smart_views` carries
them to the client. `NotesStore` filters them by the active workspace and uses
its durable queue for per-view PUT/DELETE operations. They belong in workspace
backups, never in `SettingsStore`. Startup atomically imports legacy personal
`saved_views` into the owner's default workspace and removes the old key.

Theme, palette, display preferences, notification destinations, credentials,
saved places and location reminders remain personal. Workspace ownership does
not imply sharing a person's secrets or device preferences. A user-scoped
cache is an isolation boundary, not ownership of the records it holds.

Initial load, live sync and manual refresh share the same snapshot path. Fetch
independent resources concurrently and reject snapshots if the generation or
local write revision changed, including writes that finished during the fetch.

### Mutation side effects

Note content edits drive version capture, semantic reindexing, automatic labeling, collaborator notification, and WebSocket fan-out. Organization-only edits should retain their deliberately smaller side-effect set.

Each note has one embedding in the collection owned by its workspace. Sharing and roster changes do not rewrite embeddings; authorization is rechecked against the relational repository over vector candidates. A note move re-embeds the note in the workspace it joins, whose model may differ, and must notify the workspace it left, not only the one it joined. Workspace deletion drops its collection and deletes attachment blobs. Version grouping uses an edit-session window, so tests should control timestamps rather than assume every keystroke becomes a version.

Relational deletion and external cleanup are one logical operation but cannot be one storage transaction. The SQLite transaction must enqueue idempotent `cleanup_jobs` for attachment blobs and note/workspace vectors before it commits; request-triggered and periodic drains may then retry safely across crashes. Do not return to fire-and-forget deletion that can permanently orphan external state.

A checklist is a flat list whose rows carry a `depth` (0-2, so three levels). It is deliberately not a nested structure: rows are ordered, reordered, dragged, versioned, and given reminders as one sequence, and every one of those would have to be rewritten for a tree. The shape is an invariant rather than a convention: `normalize_item_depths` runs on create, update, and version restore, so no row is ever deeper than one level below the row above it, and a row that loses its parent comes up a level rather than being dropped. `depth` is omitted from the wire when it is 0, so a flat checklist serializes exactly as it did before subtasks existed. The client mirrors the same rules in `state/checklist_tree.dart`, plus the ones the server has no opinion about: checking a task cascades to its subtasks, removing a row promotes them, and only a finished *task* moves to the checked section. Indenting is judged against `maxDepthInView`, not `maxDepthAt`: a finished task is drawn down in the checked section, so it is not something the row below it can nest under, and `shiftDepth` lifts the row over any filed-away rows first so it lands under the task it actually appears to follow. `isFinished` requires the row itself to be done as well as its task, so nothing still to do can end up hidden in the checked section.

Checklist history is recorded on a transition to checked, shared with participants in that note, and capped at 500 records per note.

A checklist item can carry a reminder of its own, stored in `note_item_reminders` rather than inside the note's `items` JSON. That separation is load-bearing: `items` is opaque client-written content, so a reminder living in it would be classified as a content edit (versioning, reindexing, auto-labeling, collaborator notification), would put the server-owned `fired_at` within a client's reach, would be wiped wholesale by an offline client patching a stale items array, and could not be swept by an indexed query. The invariant is that a row exists only for an item that is present and unchecked; `SqliteRepository::update_note` prunes in the same transaction that writes `items`, which is what keeps version restores and chat writes honest without each remembering to. The endpoint refuses a reminder on a missing or checked item, and `sweep_due_item_reminders` deletes rather than delivers a row that got past both. Item reminders are written one at a time through `PUT /api/notes/{id}/item-reminders/{item_id}` and are read-only on `NoteView`; a note PATCH must never write them. `POST /api/notes` accepts them so offline creation and backup restore arrive in one request. Setting one deliberately does not bump `updated_at` or run any content pipeline, but does notify participants so their devices re-arm.

On the client, item reminders live on `Note.itemReminders`, never on `ChecklistItem`, for the same reason: items travel in content patches, version snapshots, and the editor's undo stack, and a reminder belongs in none of those. `plannedReminders` arms one alarm per note reminder and per item reminder, competing for the same 64 slots; a note alarm's notification id is unchanged, and an item's payload carries `noteId#itemId` so an alarm armed by an older build still parses.

Client-generated UUIDs allow offline creation. Empty drafts remain local until meaningful text or a file exists. The server rejects reused note ids with 409 Conflict, so preserve the serial queue's create-before-update ordering.

### Repeats and notification buttons

A repeat is `weekdays` or `<daily|weekly|monthly|yearly>[:<2..99>][:done]`. `done` counts from completion, so the server never advances it; it is allowed on a note's reminder, not on a checklist item's.

Done and Snooze on a device notification (`util/reminder_actions.dart` holds the rules) run in a background isolate, `util/reminder_action_handler.dart`, usually with the app closed. It saves the press in `state/reminder_action_queue.dart`, arms the new alarm, then tries the server. Only the app removes a saved press, in `ReminderScheduler`, and applying one twice changes nothing. Snoozing a reminder that repeats on schedule adds an alarm on that device alone (`skippy-snooze:` payload), which a reconcile keeps. The handler reads the note from the offline cache, so arming alarms also saves the snapshot. Settings that were never read from the server must not cancel alarms (`SettingsStore.fetched`).

### Note links

A note links to another by writing `[[id|Title]]` into its text or markdown body. The id is what the link follows; the title is only what shows where the live title is unknown (the editor source, exports, a note the reader cannot reach). The syntax belongs to the client (`state/note_links.dart`); the server only reads it (`note_links.rs`). Backlinks are computed on the client from notes it already holds, so they are participant-scoped for free and need no table. Anything that gives notes new ids must remap links between them: workspace duplication does it on the server, backup restore on the client. Readable exports drop the ids; JSON and backups keep them.

### Inline images

A markdown note places one of its own image attachments in its text as `![alt](attachment:id)`; the picture then renders there and leaves the mosaic. The attachment stays an ordinary attachment, so upload, signing, OCR and cleanup are unchanged. The syntax belongs to the client (`state/inline_images.dart`); the server only reads it (`inline_images.rs`). Like note links, anything that gives attachments new ids must remap the references: workspace duplication on the server, backup restore on the client (backups carry each attachment's old id for this). A note converted away from markdown shows every picture in the mosaic again.

### Coloured text

A markdown note colours text as a link whose target names the colours: `[text](color:red)`, `[text](highlight:yellow)`, or both, comma separated. The tint names are stored in notes and never renamed; what each looks like is `tintedTextColor`/`tintedFillColor` in `theme.dart` and `--tint-*` in the web's `globals.css`, kept in step. Readable exports drop the syntax.

### The operator's mail server

Where `SMTP_HOST` is set, accounts write the message and the operator's server signs it, so it only goes to an address in `mail_recipients`: one this account proved it reads by entering a mailed code. An account's own email is not proof, since registration never checks it. `notify::hold_unconfirmed` enforces this; every path that sends a user's notification goes through it after the managed overlay. The code message and the password reset carry nothing a user wrote, and go out directly. A user's own SMTP server is not limited.

### Sessions

A session ends after 90 days without use (`sessions.last_used_at`, written at most once a day). `REGISTRATION=false` refuses password registration only; `/api/capabilities` carries it as `registration`. Signed-out routes take small bodies, because the rate limiter keeps what they send as keys.

### Web page headers

`web_client.rs` sends the content security policy for both web clients. Inline scripts run only by the hash it takes of the served page at startup, so restart the server after rebuilding a client. A new outside script, font or frame needs a source there.

### Single sign-on

One OpenID Connect provider (`OIDC_*`), with the server as the confidential client; the client secret never reaches an app. The app opens `/api/auth/sso/start` with its own PKCE challenge, the provider returns to `/api/auth/sso/callback`, and the server sends the browser to the app's `return_to` with a short-lived, single-use `sso_code` that only the matching verifier can trade for a session at `/api/auth/sso/exchange`. `return_to` is limited to `PUBLIC_URL`'s origin, the `skippy-auth` scheme, and loopback. The ID token comes straight from the token endpoint over TLS, so its claims are checked but not its signature (OIDC Core 3.1.3.7).

Accounts are tied to `(issuer, subject)` in `user_identities`, not to email. A first sign-in links to an existing account with the same email only when the provider sets `email_verified`; otherwise it creates one. Registration never proves an email, so linking (`claim_by_identity`) also removes the password, sessions, tokens and earlier identities. An account made this way stores `NO_PASSWORD`, which no password verifies against; `AccountPublic.has_password` tells the client to drop password confirmation from email changes (refused) and account deletion (session alone). `PASSWORD_LOGIN=false` refuses register, login and reset, and the server will not start with it off and no provider.

### MCP and personal access tokens

`/api/mcp` accepts only personal access tokens, and every other route accepts only sessions; `TokenUser` and `AuthUser` are the two extractors that keep it that way. A token is `read`, `write` or `manage`, each adding to the one before (`TokenScope::allows`): write adds `create_note`, `append_to_note` and `update_note`; manage adds `archive_note`, `trash_note`, `restore_note`, `list_trash` and `move_note`. Every write goes through `create_note_for_user` or `apply_note_update`, so it gets the same versioning, indexing, labeling, notification and owner-only lifecycle rules as any other edit. The owner can change a token's scope and its workspaces later (`PATCH /api/tokens/{id}`) without a new secret. Reads go through participant-scoped repository queries, and the vector index only nominates candidates. A token belongs to a person, but a workspace's owner decides whether any token reaches its notes: `assistant_access` off hides the workspace from every tool, reads and writes alike. A token may also be limited to chosen workspaces (`api_tokens.limited` plus rows in `api_token_workspaces`). The flag keeps a limited token from widening when its rows go: losing the last workspace revokes it, through the `api_token_unreachable` trigger. The wire field is `workspace_ids`, null for all of them; `workspace_id` repeats the first for older clients. `mcp_tools::Reach` carries the limit, and every tool goes through `visible_notes` or `open_to_assistants` so none can step outside it. There is one endpoint rather than one per workspace: the token, not the URL, is the boundary. Tokens are stored as SHA-256 digests like sessions, shown once, and revoked by a password reset. Add a tool by extending `mcp_tools::definitions`, `needed_scope` and `call` and covering it in `tests/api/mcp.rs`. Deleting means the trash; permanent deletion, emptying the trash and sharing stay out.

### Workspace AI

Every AI feature acting on a workspace's notes (labeling, link summaries, rewrites, chat) runs on the workspace owner's provider, whoever triggered it, and only while the workspace's switches allow it. `handlers::workspace_ai` is the single place that resolves this; a new AI feature goes through it rather than reading the acting user's settings. The provider, key, custom instructions, behavior choices and rewrite task prompts stay in the owner's settings document. Members' clients see only `WorkspaceView.ai`: the switches in effect, `provider_ready`, and rewrite task ids and names. Saving settings that change either nudges the members of the owner's workspaces.

The switches (`ai_enabled`, `ai_labeling`, `ai_chat`, `ai_writing`, `assistant_access` on `workspaces`) default on, only the owner changes them, and `enabled` gates the three features without overwriting them. A server-pinned `LLM_LABELING`/`LLM_CHAT`/`LLM_WRITING` overrides the matching switch in every workspace. The one-time upgrade seeded each existing workspace from its owner's old personal `llm_*` toggles: a feature the owner had turned off stays off. On the client, `NotesStore.aiIn(workspaceId)` answers for a note or the open workspace; a note reached through a direct share, from a workspace the user is not in, gets no AI. Backups carry the switches.

A rewrite of a long note can outlast a proxy's idle limit. A client that sends `keep_alive: true` gets a 200 whose body is blanks until the note is ready; a failure after that arrives in the body as `{"error", "status"}`, which both clients turn back into an API error. Without the flag a rewrite keeps the short budget.

### Services an account brings

Speech, image text and embedding services resolve like the AI provider: the workspace owner's own service (`transcribe_*`, `ocr_*`, `embed_*` in their settings), else the server's from the environment, else none. `AppState::transcriber_for`, `ocr_for` and `embed_model_for` are the only places that decide; never read `state.transcribe` and its siblings directly for a workspace's notes. Unlike `LLM_*`, the environment here is a default, not a lock. Each has its own workspace switch (`search`, `transcription`, `image_text`), independent of `enabled`, and members see only the switch and a `*_ready` flag.

`/api/capabilities` says what the server provides, not what a workspace can use; clients combine it with the ready flags. A settings PUT that omits a service key keeps the stored one (`services::keep_unsent`), so an older client cannot erase it. An address a user typed goes through `HttpAccess::Account`, checked and pinned on every request; the operator's go through `HttpAccess::Operator`.

### Profile pictures

A picture is personal state in `user_avatars`, stored as the bytes the app uploads: a 160 px PNG it crops and shrinks itself, so the server keeps no image library. User payloads (`UserPublic`, `AccountPublic`) carry only its version, `avatar`, never the bytes, because they ride on every note view and roster. `GET /api/users/{id}/avatar` serves it to the person themselves, their workspace co-members, and the participants of notes that show them, and answers not found to anyone else. Clients key their copy by user and version, so a new upload is fetched once and an old one never again.

### Settings

The backend stores a per-user opaque JSON document capped at 16 KB. `SettingsStore` supplies defaults and owns client serialization. Adding a setting usually requires changes to defaults, JSON load, `toJson`, mutation methods, UI, and tests.

Managed settings are described by the backend configuration registry. A field can be server-supplied and locked. Secret managed values must be usable by the server but never returned to the client. Backend helpers that compute effective LLM/notification configuration must remain consistent with frontend lock and redaction behavior.

Every notification connector key in `kNotifyChannels` must match a backend connector identifier. Preserve all channel-specific fields when serializing settings, even if their section is collapsed or temporarily disabled.

Connector keys are managed keys too: the SMTP server is in `MANAGED_KEYS`, so a deployment can pin its mail account and leave each user only `smtp_to`. Any read site that resolves a notification channel must therefore go through `ManagedSettings::overlay`/`overlay_onto` rather than reading the stored document straight, the reminder sweep and the `/api/notify/test` probe both do. On the client, `_ownManagedValues` in `SettingsStore` covers the notify keys for the same reason it covers the LLM ones: a save from a device that sees a pinned value must not persist the server's copy over the user's own.

### Semantic search and chat

Embeddings come from an external OpenAI-compatible API (the workspace owner's, or `EMBED_URL`), never from a model loaded in-process, keep it that way, since an in-process model dominates the server's memory. The vector width is probed rather than hardcoded, and `{model}:{dims}:text-v{N}` (`search::index_signature`) is the index signature, kept per workspace collection because each owner may use another model: change any part, including `EMBED_TEXT_VERSION` when the embedded text changes shape, and `catch_up_search` empties that workspace's collection and re-embeds it, at startup or when its owner changes service. Links are embedded as their host and path words (`readable_links`), never as raw URLs, whose subword noise lands near every query. sqlite-vec uses one virtual table per workspace and one vector per note. Search/chat select the caller's accessible workspace collections and must still recheck every hit through the repository, especially for direct shares into an otherwise inaccessible workspace. Search is optional; route behavior, `/api/capabilities`, settings visibility, and tests must agree when it is unavailable.

Chat retrieval and writes depend on the same optional embedding and LLM configuration paths. Stream frame types are shared conceptually between `handlers/chat.rs` and `models/chat.dart`; add unknown-frame resilience on the client when extending the protocol.

### Files, previews, and transcription

Attachment metadata lives in SQLite, but bytes live behind `FileStore`. Disk and S3 behavior must remain equivalent. File URLs are signed, expire, and may use range requests; inline media and forced downloads intentionally differ in content disposition. The client limits selected files to 25 MB and the server enforces its own 30 MB ceiling.

Do not cache attachment bytes in shared preferences. The offline cache stores note metadata and signed URLs; URLs may expire and must be refreshed from the API.

Link previews are fetched by the backend. Preserve URL scheme validation, DNS/IP checks, redirect revalidation, response-size limits, timeouts, and the private-host opt-in. Do not move arbitrary URL fetching into the client.

Audio-note creation and retranscription are asynchronous. Keep the note usable while the transcript is pending or failed, and keep transcription failures from rolling back the uploaded clip.

Text recognized in an image is derived data cached in `attachment_ocr`, not attachment metadata: a row exists only after a successful reading, an empty `text` is the real answer for a wordless picture, and a missing row is the backlog every start works through. Recognition failures therefore store nothing on purpose. It reaches search twice over, appended to the note's embedded text on the server and matched as note text by the client, so both paths must keep seeing it. Adding or deleting a picture changes the note's searchable text and has to re-index it.

## Common change paths

### Add or change an endpoint

1. Add the handler in the closest `backend/src/handlers` module.
2. Export it from `handlers/mod.rs` if needed and register the route in `backend/src/lib.rs`.
3. Add or change repository/service methods at the appropriate seam.
4. Update the Flutter `Api` interface and `ApiClient` implementation.
5. Update `app/test/fake_api.dart` so frontend tests still compile.
6. Add real-router backend coverage and client coverage for the caller.

### Add a workspace-scoped concept

Decide first whether it is workspace state (shared by every member, like labels) or per-user state. Workspace state needs a `workspace_id` column, membership-scoped repository queries rather than owner-scoped ones, notification to the whole roster instead of one user, and a client filter through `WorkspaceScope` so switching workspaces switches it.

### Add a persisted note field

1. Update Rust domain and request/update payloads.
2. Update create/update application logic and side-effect classification.
3. Update `SqliteRepository`, the SQLite schema, SQL statements, row decoding, and tests.
4. Update the Dart model, copy/JSON methods, local cache, API payloads, and `FakeApi`.
5. Update store/UI behavior and both focused and cross-layer tests.

The workspace-owned schema includes a transactional, one-time collections migration in `sqlite_schema.rs`. Schema changes must preserve that upgrade path, fresh-database creation and compatible backup validation (currently backup v3, importing v1/v2). Never rewrite or delete a developer's local database as part of a code change.

### Add a setting or optional capability

For an ordinary setting, update all `SettingsStore` default/load/save paths and the relevant UI, on the `SettingsPage` someone would look under. A setting every member of a workspace should share belongs on the workspace (see Workspace AI), not in the settings document. For a managed setting, also update backend config parsing, descriptors, secret redaction, and effective-value helpers. For an optional service, keep startup wiring, `AppState`, `/api/capabilities`, settings visibility, disabled endpoint behavior, and test fakes aligned.

### Add a platform-specific feature

Use conditional exports with a neutral shared interface plus explicit web/native/stub files. The web build must never resolve `dart:io`; native builds must never require `dart:html`. Existing runtime config, download, connectivity, file-drop, audio, and share-intake modules are the patterns to follow.

"Native" is not "mobile": the same io file also runs on macOS and Windows. Branch on `defaultTargetPlatform` inside it when a desktop wants different behavior (`download_io.dart` picks a save dialog over the share sheet) or when a plugin has no desktop implementation (`audio_player_io.dart` gates `just_audio`, which is missing on Windows and Linux). Phone-only features — home widgets, geofenced reminders, share intake, the camera source — stay behind their existing android/iOS checks, so a new desktop inherits them switched off. macOS is sandboxed: a capability that talks to the network, the microphone, or the filesystem needs the matching key in both `macos/Runner/*.entitlements`.

### Change notifications or attachments

A notification connector touches the backend `Connector` model, connector builder and probe/scheduler behavior, frontend channel registry/settings serialization, settings UI, and deterministic tests. A connector reaching a service over something other than HTTP still owes the private-endpoint policy: `outbound::ensure_allowed_host` is the non-HTTP counterpart of `resolve_http_url`, and it deliberately promises less (a policy gate, not a pinned resolver), because an SMTP server's certificate is issued for its hostname. The policy guards addresses users enter; an operator-pinned `LLM_BASE_URL` or `SMTP_HOST` is exempt, so `OpenAiCompatLlm::new` and `default_connectors` take the `ManagedSettings` to recognize them.

An attachment change usually touches upload handlers, metadata persistence, both `FileStore` implementations, URL signing/serving, client URL resolution, editor/card rendering, cleanup, and tests for authorization and ranges.

## Testing guidance

Backend API tests use the real router and in-memory SQLite. Use the fake embedder, Whisper client, OCR engine, LLM client, and notification connectors in `backend/tests/api/helpers.rs`; do not call real providers. Use local deterministic HTTP fixtures for unfurl and S3 behavior.

Frontend tests use `FakeApi`. Store tests should cover optimistic state immediately, eventual server calls, retry/drop policy, queue persistence, and server-refetch reconciliation. Widget tests should avoid timing assumptions when a shared motion duration or debounce helper can be awaited instead.

Place regressions near the layer that owns the rule, then add a cross-layer test when serialization, authorization, or asynchronous side effects are involved. Prefer behavior assertions over implementation-detail assertions.

A bug fix starts with the test. Write it, run it, watch it fail for the reason you claim the bug is. Only then write the fix, and watch the same test pass. A fix that never had a red test is unverified.

## Coding and maintenance conventions

- Preserve optimistic UI behavior: network calls should not move onto the direct interaction path without a deliberate product decision.
- Keep `NotesStore`, large screens, and large handlers as coordinators. Extract pure transformations, focused widgets, repository helpers, or background helpers before adding another unrelated responsibility.
- Prefer existing shared UI helpers such as `Motion`, `showAppSnack`, palette/label utilities, and settings section components.
- Before writing or changing Flutter UI, read `.claude/skills/flutter-ui/SKILL.md`: tokens, alignment rules, and the visual check a UI change needs.
- Return backend failures through `ApiError`; do not expose internal error chains, provider credentials, or managed secrets.
- Treat WebSocket events as invalidation signals unless the protocol is explicitly redesigned on both sides.
- Keep caches user-scoped. Clear or switch them correctly at logout/account/server changes.
- Do not commit generated or runtime data such as `app/build`, `app/.dart_tool`, `backend/target`, SQLite databases, upload directories, logs, or model caches. `Cargo.lock` and `app/pubspec.lock` are intentionally tracked.
- Do not perform broad formatting, dependency upgrades, database deletion, or generated platform rewrites as collateral work.
- Repository documentation should use plain text without emoji.

### Code style

- Pull recurring or meaningful literals out into named constants or enums. A value fixed by a spec gets a constant even when used once: HTTP status codes, the 16 KB settings cap, the 500-record checklist history cap. Self-explanatory one-offs stay inline.
- Prefer early return and `continue` to nesting. Avoid the arrow anti-pattern.
- Keep function names under 30 characters.
- A parameter that selects behavior takes an enum, not a `bool`. `openFullscreen: true` says nothing at the call site; a named variant does. New signatures only, do not churn existing ones.
- Always brace `if`, including one-liners. The tree predates this rule, so apply it to lines you write or change, never as a sweep.
- Separate logical blocks with a blank line.
- Comment what a block does and why, in as few words as that takes. Reach for a concrete example, or an ASCII diagram when the shape of a system is the hard part.
- Fields and functions stay private. Widening visibility is a design change, not an implementation detail: ask before promoting anything to internal or public.
- Talk to the layer directly below you and no further. A screen or a handler never reaches a raw socket, a SQL query, or a device API; it goes through whatever owns that. Low-level mechanics belong behind a domain boundary such as `SqliteRepository`, `FileStore`, or `ApiClient`.

### Scope of a change

- Touch only what the change requires, and keep the diff small.
- Do not comment, rename, or reformat a block you did not otherwise modify.

### Writing for people

Comments, commit messages, and replies: the fewest words that carry the meaning. Pick each one, cut the rest.

No superlatives, no praise, no agreeing for its own sake. Say what is true, including when the answer is that the request is wrong.

### Commit messages

Conventional Commits, lowercase after the type prefix, imperative mood, no trailing period, as in `fix: stop the live-sync socket from multiplying its reconnects`. The subject must complete the sentence "if applied, this commit will ...".

Blank line before the body. Wrap the body at 72 characters. The body carries what changed and why; the diff already carries how.
