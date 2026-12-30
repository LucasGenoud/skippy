# Skippy settings v2

Proposed design for Flutter and Next.js, updated 16 December 2026. The review below describes the clients before the redesign.

## Try the design

Open the [interactive walkthrough](settings-v2.html) in a browser. It uses sample data in memory. Reload to reset. The walkthrough covers the flows below. Other pages preview their contents. The implementation rules below define the full search, accessibility, navigation and persistence requirements.

1. Search for “layout” and open Layout & sorting in Studio. Choose List, then switch the workspace to Home. Choose Stay to check that the draft survives. Switch again and save.
2. Open Layout & sorting in Home. Roadmap still uses Masonry. Change your grid density through Appearance, then return to Studio. Studio’s Roadmap uses List and the personal density follows you.
3. Search for “AI” and open AI & assistant access. In Studio, Alex can see that Morgan controls AI. Switch to Home and reopen the same page. Alex owns Home and can change its switch.

## Decision

Give Settings one searchable index with three named groups. Show the account, workspace and collection together so people can find a control before they know who owns it. Keep the shortcuts beside the things they configure. Every path to a control opens the same editor.

The most important question to answer before someone saves is **who will see this change?** Show the target and impact above the controls. A person can make their own grid denser, change the layout for everyone using a collection, or allow AI across an entire workspace. Those choices deserve different wording and permissions.

## What makes settings hard to find today

| Current behavior in both clients | Consequence | Proposed change |
| --- | --- | --- |
| The gear and account menu open seven account pages. The workspace switcher opens a separate page with collections, statistics, people, AI and lifecycle actions. | Someone looking for members under Sharing can only manage public links there. A long collection list pushes People down the page. | Put People in the index and name the account destination Public links & tokens. Give collections their own list. |
| Appearance includes new note types and grid density. Layout lives in a collection editor. The toolbar also offers sorting. | Similar controls affect different people. | Separate note creation from appearance. Pair grid density with a link to shared layout. Label temporary and default sort explicitly. |
| The collection dialog waits for Save and selects the saved collection. The wide manager saves existing edits after a pause. Both stores clear temporary sort on every collection save. | The same edit can be reversible on one screen and already shared on another. A rename can change the current view. | Use one draft and explicit Save everywhere. Keep navigation and temporary sort independent of edits. |
| AI & search combines personal preferences, owner configuration and assistant tokens. It already links to workspace AI, which links back to provider setup. | A member can configure a provider and still have no effect on the current workspace. | Keep the links, name their targets, and show whose configuration is in effect. |

## What people see

Example for Alex, a member of Studio, browsing Roadmap. The right pane shows a selected section. Keep the target and impact visible while editing.

```text
Settings
[ Search settings                          ]

Your account · Alex                 Studio / Roadmap
  Account                           Layout & sorting
  Appearance                        Changes apply to everyone using Roadmap.
  New notes
  Reminders                         Layout
  AI & search                       Masonry    List    [Board]    Calendar
  Public links & tokens
  Backup & import                   Default sort                 Newest
  About                             Used in views that support sorting.

Workspace · Studio        [Change]  Board columns                 Open
  Overview                          Grid density for you          Open
  People
  Collections                                    Cancel    Save changes
  Labels & smart views
  AI & assistant access

Collection · Roadmap      [Change]
  Name & icon
  Layout & sorting
```

- On a phone, show the grouped index first. Keep search and compact links to all three group headings at the top so reaching Collection takes one tap even with large text. A row opens a full page. Back restores the index position, query and focused row.
- On wide screens, keep the index beside the detail pane using the existing settings breakpoint. Open Account by default. Contextual entry points select their exact row. Resizing preserves the destination, draft and focus. Announce the target and read-only reason to screen readers. Give each Change button a specific accessible name.
- Initially use the active workspace and collection. Change opens a searchable picker restricted to memberships or the chosen workspace's live collections. Changing workspace opens its Overview and resets the settings collection to that workspace's remembered live selection, then its first collection. Changing collection opens Name & icon. Keep these choices inside Settings. The notes view stays where the user left it.
- With no collections, replace the collection rows with Create collection. With no workspace available, keep account pages usable and explain the missing context. Never derive workspace membership from a directly shared note.
- Keep the workspace menu shortcut to Overview, Manage collections to Collections, and the collection menu and Cmd/Ctrl+G to Layout & sorting. The gear and account Settings open the index. Back from a shortcut returns to its caller. Cross-links return to the originating row. A cold deep link falls back to the index, then home.

## Where each control belongs

Use one editable home per control. Links below open that home with the relevant target selected. Keep existing action dialogs and validation.

| Your account | Contents and links |
| --- | --- |
| Account | Picture, name, email, password where supported, language, account deletion. Preserve single sign-on restrictions. |
| Appearance | Theme, accent, font, grid density and width, note palette, date and time formats. Link to Layout & sorting for the named collection. |
| New notes | Move starting note type and offered types here from Appearance. Keep the existing constraints between those choices. |
| Reminders | Channels, delivery preferences and saved places. Group supported device controls under On this device. Web offers no local scheduling. |
| AI & search | Personal semantic ranking, index status and actions, automatic transcription. Separate section for the provider, instructions, chat permissions, link summaries, rewrite tasks and transcript formatting used by workspaces you own. Link to the selected workspace's AI page. |
| Public links & tokens | Existing links published by this account and personal assistant tokens moved from AI & search. Keep creation of public links at the source. Link to People for membership and to workspace assistant access for policy. |
| Backup & import | Backup and export cover owned workspaces. Backup includes trash, readable export omits it. Keep restore selection and Google Keep destination explicit. |
| About | Versions, server capabilities and shortcut help where available. Link unavailable features to their status here. |

| Shared destination | Contents and authority |
| --- | --- |
| Workspace / Overview | Name, role, statistics and duplicate. Owner can rename. All members can duplicate. At the bottom, offer leave to non-owners or delete to the owner. Protect the default workspace and preserve typed confirmation and the copy option. |
| Workspace / People | Roster for members. Only the owner can add or remove people. Explain that access covers all collections. Keep single-note collaboration on the note. |
| Workspace / Collections | List, create, reorder and open a collection. Members can do all four. Show layout and default sort in each row. Move Duplicate workspace out of this list. |
| Workspace / Labels & smart views | Link to the existing shared managers. Show whether a label is offered everywhere or in one collection. Smart views are workspace definitions applied in the current collection. |
| Workspace / AI & assistant access | Owner controls workspace AI, labeling, chat and writing. Show assistant access separately. Members see effective status and who can change it. |
| Collection / Name & icon | Name, icon and color. Members can edit and delete, including General. Keep delete separate, name the collection and show the affected note count. Explain that notes go to workspace trash and restoration needs a live collection. |
| Collection / Layout & sorting | Shared layout and default sort. Link to board columns for a board, applicable labels in the workspace manager, and personal grid density. Columns belong to this collection and stay independent of labels. |

## Interaction rules

**Sorting.** Label the toolbar choice “Sort for me” and offer “Use collection default” with its current value. Link “Change default for everyone” to Layout & sorting. A temporary choice wins until cleared or its local session ends. Preserve it across renames, reorders and default changes. If an override is active after saving a default, show “Your temporary sort is still active” with Use default. Board card order stays independent.

**Saving.** Keep immediate personal toggles and existing explicit forms. For collection fields use Save changes and Cancel on both sizes, and Create for a new collection. Disable unchanged saves. Validate a trimmed name of 1–60 characters without control characters. Prompt Save, Discard or Stay before leaving a dirty page, including via search, browser Back or a picker. Cancel writes nothing. Save to the existing optimistic queue and show pending sync when offline. Keep reorder immediate. Creation inside Settings opens the new settings page without switching notes. Creation from the notes view still selects the new collection.

**AI.** Above provider setup say “Used by workspaces you own.” In a member's workspace say “Studio uses Morgan’s AI setup. Only Morgan can change workspace AI.” Use the roster name when available, otherwise “the workspace owner”. Show provider readiness from the workspace response. Offer setup only to the owner. Turning workspace AI off preserves the three feature choices. Respect server-pinned values and label locked controls “Managed by server”. A personal token does not grant access to a workspace that disallows assistants. Never display owner credentials, instructions or task prompts to members.

**Search.** Filter locally over translated page names, row titles and curated synonyms. Match case and accent insensitively, rank exact row names before prefixes and aliases, and group results by scope with names. Search the selected context only. Keep Change available and rerun the query when the target changes. Never index field values, people, note text or secrets. Open and focus the matching row without executing its action. Include readable locked rows with their reason. Omit inaccessible actions. An empty result offers Clear search and the context pickers.

| Query | Expected destinations |
| --- | --- |
| layout | Roadmap → Layout, Alex → Grid density |
| invite | Studio → People, with an owner-only explanation for members |
| AI | Studio → AI & assistant access, Alex → AI & search, Alex → Assistant tokens |
| sort | Roadmap → Default sort, with guidance for Sort for me |
| couleur | Roadmap → Couleur, Alex → Couleur d’accent and Couleurs des notes |

## Engineering handoff

1. **Define navigation and search together.** Use equivalent typed destination lists in Dart and TypeScript. Each entry carries a stable ID, scope, title and keyword translation keys, optional row anchor, visibility and editability rules, and a page builder. Resolve current names and capabilities at render time. Reuse existing localized strings. Edit the shared English and French ARBs in `app/lib/l10n/`. Run `flutter gen-l10n` in `app/` and `npm run l10n` in `web/`. Use “Your account / Votre compte”, “Workspace / Espace de travail”, “Collection / Collection” and “Search settings / Rechercher dans les paramètres”.
2. **Build the shared frame.** Start in `app/lib/screens/settings_screen.dart`, `app/lib/widgets/settings/settings_pages.dart`, `web/src/features/settings/{settings-screen.tsx,pages.ts}` and `web/src/lib/router.ts`. Keep existing account paths including `/settings/sharing` and add `/settings/new-notes`. Keep `/workspaces/:wid/settings` for Overview and append `people`, `collections`, `organization` or `ai` as child segments. Use `/workspaces/:wid/settings/collections/:cid/{identity,layout}`. Preserve the web base path and statistics route. Pass equivalent IDs through Flutter routes. Keep anchors in navigation state.
3. **Migrate the editors and shortcuts.** Reuse sections in `workspace_settings_screen.dart`, `workspace_ai_section.dart` and `web/src/features/workspace/`. Consolidate `collection_manager.dart` and `collection_settings.dart` with their web counterparts `shell/collections-dialog.tsx`, `workspace/collection-pane.tsx` and `workspace/collection-settings-dialog.tsx`. Remove delayed saves and unmount flushes. Update top bars, drawer/sidebar, workspace menus and shortcut handlers together.
4. **Keep writes scoped.** Resolve every editor by workspace and collection ID. Audit active-only helpers, especially reorder, label, view and stage managers. Pass explicit targets before exposing these links for inactive workspaces. Remove unconditional sort clearing in `app/lib/state/notes_store_workspaces.dart` and `web/src/lib/store/notes-store.ts`. Separate saving from selection. Merge edited fields into the latest live collection before its full PUT to preserve unrelated changes such as position. Keep last-write-wins for concurrent edits to the same field.
5. **Preserve the server contract.** No schema, API, backup or settings JSON migration. Retain personal settings serialization, managed redaction, account APIs and workspace permissions. Check `backend/src/handlers/{settings,workspaces,workspace_ai,collections}.rs`. Keep existing retry and sync issue handling. Network-only actions such as duplication must report their connection requirement. If a target disappears after refresh, invalidate the draft and return to its surviving parent with an explanation. Never silently retarget a write. Clear search and drafts on account or server change.

## Acceptance checks

Run the same scenarios on Flutter and Next.js at phone and desktop sizes. Extend Flutter's `settings_screen_test.dart`, `workspace_test.dart`, `workspace_ai_test.dart` and `collections_test.dart`, and the web settings, workspace, router and collection store suites.

- From the gear, find People, default sort and language directly in the index. From a shortcut, edit layout and return to the original notes. Test keyboard focus, screen reader labels, large text, French search and Back after resizing.
- With two workspaces containing identically named collections, edit and reorder in the inactive one. Check the queued IDs, unchanged active view and preserved temporary sort. In a separate edit, cancel, wait past the old debounce and close. Expect zero writes.
- Save offline, restart, reconnect and verify one logical change reaches another member. Verify permanent rejection surfaces a sync issue. Delete the target remotely mid-edit and confirm Save cannot recreate it.
- Compare owner, member and direct-share-only accounts. Verify default workspace protections, empty collections, locked AI, missing provider, unsupported services, token revocation and the absence of private values in results.
- Round-trip old and new routes, including a mismatched workspace and collection pair. Run `flutter analyze` and `flutter test` in `app/`, then `npm run typecheck` and `npm test` in `web/`. Update README and help paths when both clients ship.
