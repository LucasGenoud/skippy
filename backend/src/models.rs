use serde::{Deserialize, Serialize};

// ---------------------------------------------------------------------------
// Users & auth

#[derive(Debug, Clone, Serialize)]
pub struct UserPublic {
    pub id: String,
    pub name: String,
    /// Version of the profile picture at `/api/users/{id}/avatar`; absent
    /// when there is none.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub avatar: Option<i64>,
}

#[derive(Debug, Clone, Serialize)]
pub struct AccountPublic {
    pub id: String,
    pub name: String,
    pub email: String,
    /// False for an account made by single sign-on, which has no password to
    /// confirm changes with.
    pub has_password: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub avatar: Option<i64>,
}

#[derive(Debug, Clone)]
pub struct User {
    pub id: String,
    pub name: String,
    pub email: String,
    pub password_hash: String,
    /// Profile picture version, read alongside the row; see [`UserPublic`].
    pub avatar: Option<i64>,
}

impl User {
    pub fn public(&self) -> UserPublic {
        UserPublic {
            id: self.id.clone(),
            name: self.name.clone(),
            avatar: self.avatar,
        }
    }

    pub fn account(&self) -> AccountPublic {
        AccountPublic {
            id: self.id.clone(),
            name: self.name.clone(),
            email: self.email.clone(),
            has_password: self.has_password(),
            avatar: self.avatar,
        }
    }

    /// Whether the account can sign in with a password at all. Accounts made
    /// by single sign-on store [`NO_PASSWORD`].
    pub fn has_password(&self) -> bool {
        self.password_hash != NO_PASSWORD
    }
}

/// The stored hash of an account without a password. Not a valid PHC string,
/// so no password ever verifies against it.
pub const NO_PASSWORD: &str = "";

#[derive(Debug, Deserialize)]
pub struct RegisterRequest {
    pub name: String,
    pub email: String,
    pub password: String,
}

#[derive(Debug, Deserialize)]
pub struct LoginRequest {
    pub email: String,
    pub password: String,
}

#[derive(Debug, Deserialize)]
pub struct UpdateAccountRequest {
    #[serde(default)]
    pub name: Option<String>,
    #[serde(default)]
    pub email: Option<String>,
    #[serde(default)]
    pub current_password: Option<String>,
    #[serde(default)]
    pub new_password: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct DeleteAccountRequest {
    /// Not asked of an account without a password.
    #[serde(default)]
    pub current_password: String,
}

#[derive(Debug, Deserialize)]
pub struct SsoExchangeRequest {
    pub code: String,
    pub code_verifier: String,
}

/// [`AuthResponse`] plus whether the sign-in made the account, which a
/// password sign-in never does.
#[derive(Debug, Serialize)]
pub struct SsoExchangeResponse {
    pub token: String,
    pub user: AccountPublic,
    pub created: bool,
}

#[derive(Debug, Deserialize)]
pub struct ForgotPasswordRequest {
    pub email: String,
}

#[derive(Debug, Deserialize)]
pub struct ResetPasswordRequest {
    /// The secret from the emailed link.
    pub token: String,
    pub password: String,
}

/// What a redeemed reset link hands back: the address the link was sent to, so
/// the app can drop the person straight onto a prefilled sign-in form. It
/// tells the holder of the link nothing they did not already have.
#[derive(Debug, Serialize)]
pub struct ResetPasswordResponse {
    pub email: String,
}

#[derive(Debug, Serialize)]
pub struct AuthResponse {
    pub token: String,
    pub user: AccountPublic,
}

// ---------------------------------------------------------------------------
// Workspaces

/// Name given to the workspace every account starts with.
pub const DEFAULT_WORKSPACE_NAME: &str = "My notes";

/// A container for notes and labels. Every user gets one default workspace at
/// registration and may create more. Membership is per workspace: a member
/// sees every note it holds, and its labels are a taxonomy shared by everyone
/// in it.
#[derive(Debug, Clone)]
pub struct Workspace {
    pub id: String,
    pub owner_id: String,
    pub name: String,
    /// Whether the ordinary grid/list entry point is shown for this
    /// workspace. At least one of this and `board_enabled` is always true.
    pub notes_enabled: bool,
    /// Whether the kanban board entry point is shown for this workspace.
    pub board_enabled: bool,
    /// The workspace created with the account. It cannot be deleted or left,
    /// so a user always has somewhere for their notes to live.
    pub is_default: bool,
    pub created_at: String,
    pub ai: AiSwitches,
}

/// What AI a workspace allows. Only the owner flips these, and every member
/// gets the same AI there, run on the owner's provider. `enabled` gates
/// labeling, chat and writing without overwriting them, so turning AI back on
/// restores what was on before. The services stand on their own.
#[derive(Debug, Clone, Copy, PartialEq, Serialize)]
pub struct AiSwitches {
    pub enabled: bool,
    pub labeling: bool,
    pub chat: bool,
    pub writing: bool,
    /// Whether personal access tokens (MCP) may read and write its notes.
    pub assistant_access: bool,
    /// Search by meaning.
    pub search: bool,
    pub transcription: bool,
    /// Reading the text in pictures.
    pub image_text: bool,
}

impl Default for AiSwitches {
    fn default() -> Self {
        Self {
            enabled: true,
            labeling: true,
            chat: true,
            writing: true,
            assistant_access: true,
            search: true,
            transcription: true,
            image_text: true,
        }
    }
}

/// A PATCH of [`AiSwitches`]: a named switch changes, the rest keep theirs.
#[derive(Debug, Default, Deserialize)]
pub struct AiSwitchesPatch {
    pub enabled: Option<bool>,
    pub labeling: Option<bool>,
    pub chat: Option<bool>,
    pub writing: Option<bool>,
    pub assistant_access: Option<bool>,
    pub search: Option<bool>,
    pub transcription: Option<bool>,
    pub image_text: Option<bool>,
}

/// A workspace's AI as its members' clients see it: the switches in effect
/// (a server-pinned toggle wins), whether the owner has a provider to run
/// them, and the owner's rewrite tasks by name. The provider, its key, and
/// the task instructions stay on the server.
#[derive(Debug, Clone, Default, Serialize)]
pub struct WorkspaceAiView {
    #[serde(flatten)]
    pub switches: AiSwitches,
    #[serde(flatten)]
    pub owner: OwnerAiView,
}

/// What an owner has set up, or the server provides, as far as a member's
/// client is told.
#[derive(Debug, Clone, Default, PartialEq, Serialize)]
pub struct OwnerAiView {
    pub provider_ready: bool,
    pub search_ready: bool,
    pub transcription_ready: bool,
    pub image_text_ready: bool,
    pub rewrite_tasks: Vec<RewriteTaskName>,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct RewriteTaskName {
    pub id: String,
    pub name: String,
}

/// A workspace as served to one of its members, with the roster resolved to
/// display names.
#[derive(Debug, Clone, Serialize)]
pub struct WorkspaceView {
    pub collections: Vec<Collection>,
    pub smart_views: Vec<SavedView>,
    pub id: String,
    pub name: String,
    pub notes_enabled: bool,
    pub board_enabled: bool,
    pub owner: UserPublic,
    /// Everyone invited to the workspace, excluding the owner.
    pub members: Vec<UserPublic>,
    pub is_default: bool,
    pub created_at: String,
    pub ai: WorkspaceAiView,
}

/// A member-managed container. Deleted containers remain as trash provenance.
#[derive(Debug, Clone, Serialize, Deserialize, sqlx::FromRow)]
pub struct Collection {
    pub id: String,
    pub workspace_id: String,
    pub name: String,
    pub icon: Option<String>,
    pub color: Option<String>,
    pub layout: String,
    pub sort: String,
    pub position: f64,
}

/// A shared search definition, ordered within its workspace.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SavedView {
    pub id: String,
    pub name: String,
    pub query: String,
    pub icon: Option<String>,
    pub color: Option<String>,
    #[serde(default)]
    pub position: f64,
}

#[derive(Debug, Deserialize)]
pub struct CreateWorkspace {
    /// Client-generated id, so the optimistic UI can switch to a new workspace
    /// before the request round-trips. Server generates one when absent.
    #[serde(default)]
    pub id: Option<String>,
    pub name: String,
}

#[derive(Debug, Deserialize)]
pub struct UpdateWorkspace {
    pub name: Option<String>,
    pub notes_enabled: Option<bool>,
    pub board_enabled: Option<bool>,
    #[serde(default)]
    pub ai: Option<AiSwitchesPatch>,
}

#[derive(Debug, Deserialize)]
pub struct AddMember {
    pub email: String,
}

// ---------------------------------------------------------------------------
// Notes

pub const KIND_TEXT: &str = "text";
pub const KIND_CHECKLIST: &str = "checklist";
pub const KIND_MARKDOWN: &str = "markdown";
pub const KIND_AUDIO: &str = "audio";
/// Freehand strokes, kept as client-written JSON in `content`.
pub const KIND_DRAWING: &str = "drawing";
/// A counter or habit log, kept as client-written JSON in `content`.
pub const KIND_TRACKER: &str = "tracker";

/// Whether a kind's `content` is client-written data rather than text, so
/// nothing may read it as words or write words into it.
pub fn holds_data(kind: &str) -> bool {
    matches!(kind, KIND_DRAWING | KIND_TRACKER)
}

/// The part of a note's `content` that reads as words: none of it for a kind
/// that [`holds_data`], so search, the LLM, and assistants never see it.
pub fn prose<'a>(kind: &str, content: &'a str) -> &'a str {
    if holds_data(kind) { "" } else { content }
}

/// A note drawn on a plain background.
pub const NO_PATTERN: &str = "none";

/// Transcription lifecycle for an audio note. Non-audio notes are always
/// `none`. The server owns every transition (client never patches it).
pub const TRANSCRIPT_NONE: &str = "none";
pub const TRANSCRIPT_PENDING: &str = "pending";
pub const TRANSCRIPT_DONE: &str = "done";
pub const TRANSCRIPT_FAILED: &str = "failed";

/// How deeply a checklist item may be nested. Depth 0 is a top-level task, so
/// this allows three levels: task, subtask, sub-subtask. A cap rather than an
/// open tree because a checklist is read at a glance; past three levels the
/// indentation costs more width than the structure is worth on a phone.
pub const MAX_ITEM_DEPTH: u8 = 2;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ChecklistItem {
    pub id: String,
    pub text: String,
    pub done: bool,
    /// Nesting level, 0 for a top-level task. The list stays a flat array and
    /// carries its shape in this field rather than nesting the JSON: ordering,
    /// version snapshots, reordering, and the per-item reminder table are all
    /// keyed off a flat sequence, and a tree would rewrite every one of them.
    ///
    /// Defaulted so an item written before subtasks existed reads as
    /// top-level, which is exactly what it was, and omitted when it is 0 so a
    /// flat checklist, still the overwhelmingly common one, goes over the wire
    /// exactly as it did before subtasks existed.
    #[serde(default, skip_serializing_if = "is_top_level")]
    pub depth: u8,
}

fn is_top_level(depth: &u8) -> bool {
    *depth == 0
}

/// Force a checklist into a shape that can actually be drawn: the first item
/// is top-level, no item is deeper than [`MAX_ITEM_DEPTH`], and none is more
/// than one level deeper than the item above it.
///
/// An item deeper than its predecessor allows is pulled up to the deepest
/// level that still has a parent, rather than dropped: a client that reorders
/// a subtask out from under its task means to keep the row, not to lose it.
pub fn normalize_item_depths(items: &mut [ChecklistItem]) {
    let mut previous: Option<u8> = None;
    for item in items.iter_mut() {
        let ceiling = match previous {
            None => 0,
            Some(previous) => (previous + 1).min(MAX_ITEM_DEPTH),
        };
        item.depth = item.depth.min(ceiling);
        previous = Some(item.depth);
    }
}

/// A reminder on one checklist item. Stored in its own table rather than
/// inside the note's `items` blob: see the note on `note_item_reminders` in
/// the schema for why. `fired_at` is deliberately absent, it is server-owned
/// delivery bookkeeping and never crosses the wire.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ItemReminder {
    pub item_id: String,
    pub reminder_at: String,
    /// `daily`, `weekly`, `monthly`, `yearly`, or absent for one-shot. Same
    /// cadences as a note reminder.
    #[serde(default)]
    pub reminder_repeat: Option<String>,
}

/// One due item reminder, carried with the note holding it so the sweep can
/// render it and find its participants without a second lookup.
#[derive(Debug, Clone)]
pub struct DueItemReminder {
    pub note: NoteRecord,
    pub item_id: String,
    pub reminder_at: String,
    pub reminder_repeat: Option<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct Attachment {
    pub id: String,
    pub mime: String,
    pub filename: String,
    pub size: i64,
    /// Signed, time-limited relative URL for fetching the bytes
    /// (`/api/files/{id}?exp=..&sig=..`). Filled in by the handler layer when a
    /// note is served; `None` in the storage layer, which knows no signing key.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub url: Option<String>,
    /// Text an OCR service read out of the image, so a picture can be found by
    /// the words in it. `None` means "never successfully read", which is what
    /// keeps an interrupted or failed recognition eligible for a later retry;
    /// `Some("")` records that the picture holds no words. Never `Some` for a
    /// non-image, and always `None` when OCR is disabled on this server. Like
    /// [`Attachment::url`], it is only loaded where a note is served.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ocr_text: Option<String>,
}

/// An image attachment that has never been read for text, as handed to the
/// OCR backlog pass at startup. See [`crate::ocr`].
#[derive(Debug, Clone)]
pub struct OcrJob {
    pub attachment_id: String,
    pub note_id: String,
    pub mime: String,
    pub filename: String,
}

/// A note as stored, without the per-viewer decorations.
#[derive(Debug, Clone)]
pub struct NoteRecord {
    pub id: String,
    /// The workspace owns the note and controls its lifecycle. Everyone in
    /// that workspace can see and edit it; per-note collaborators are an
    /// additional, narrower grant.
    pub workspace_id: String,
    pub collection_id: Option<String>,
    /// Creator attribution only. It is nullable so a note in somebody else's
    /// workspace survives when its creator deletes their account.
    pub created_by: Option<String>,
    pub kind: String,
    pub title: String,
    pub content: String,
    pub items: Vec<ChecklistItem>,
    pub color: String,
    /// Background pattern drawn under the note (`none`, `dots`, `grid`, ...).
    /// Purely presentational, like `color`: the server never interprets it.
    pub pattern: String,
    pub pinned: bool,
    pub archived: bool,
    pub trashed: bool,
    pub position: f64,
    /// Number of masonry columns the card occupies. The client clamps this to
    /// the columns available, so a wide card becomes full-width on a phone.
    pub grid_span: i64,
    pub reminder_at: Option<String>,
    /// Optional cadence for a reminder (`daily`, `weekly`, `monthly`, or
    /// `yearly`). A missing cadence keeps the existing one-shot behaviour.
    pub reminder_repeat: Option<String>,
    /// When the reminder scheduler last delivered `reminder_at` (server-owned,
    /// not on the wire). `None` means "not fired yet"; cleared whenever the
    /// reminder is rescheduled so the new time fires again.
    pub reminder_fired_at: Option<String>,
    /// Audio-note transcription state (`none`/`pending`/`done`/`failed`).
    pub transcript_status: String,
    pub created_at: String,
    pub updated_at: String,
    /// Who last edited the note's content. Drives version-history coalescing
    /// (edits by the same author in one sitting collapse to a single version)
    /// and starts out `None` until the first edit. Not exposed on the wire.
    pub last_editor_id: Option<String>,
    /// The board stage holding this note, or `None` for unassigned. Stages are
    /// deliberately independent of labels: a note has at most one stage, and
    /// the storage layer keeps it inside the note's own workspace.
    pub stage_id: Option<String>,
    /// Order within the note's stage. Separate from `position` so arranging a
    /// board never reshuffles the grid's custom order, and vice versa.
    pub stage_position: f64,
    /// Who has to act on the note, or `None`. Always someone who can open it:
    /// the storage layer clears it when that stops being true.
    pub assignee_id: Option<String>,
    /// A template: something to start notes from, not a note to read. Fixed at
    /// creation. See [`NoteRecord::is_live`] for what that keeps it out of.
    pub is_template: bool,
}

impl NoteRecord {
    /// Whether searches, chat, assistants and public pages may show this:
    /// not in the trash, and not a template.
    pub fn is_live(&self) -> bool {
        !self.trashed && !self.is_template
    }
}

/// A note as served to a specific user: the labels they can see, plus the
/// sharing roster.
#[derive(Debug, Clone, Serialize)]
pub struct NoteView {
    #[serde(flatten)]
    pub note: NoteFields,
    /// Labels belong to the note's workspace, so its members all see the same
    /// set. A user who reached the note through a per-note share is not in that
    /// workspace and sees none of them.
    pub label_ids: Vec<String>,
    pub owner: UserPublic,
    pub collaborators: Vec<UserPublic>,
    /// Sent whole rather than as an id: someone who reached the note through
    /// a direct share has no workspace roster to look the person up in.
    pub assignee: Option<UserPublic>,
    pub attachments: Vec<Attachment>,
    /// Reminders on individual checklist items, in item order. Read-only
    /// here: they are written one at a time through their own sub-resource so
    /// two devices editing two items never clobber each other.
    pub item_reminders: Vec<ItemReminder>,
    /// Ephemeral server-side work state for the subtle client progress cue.
    pub summarizing_links: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct NoteFields {
    pub id: String,
    pub workspace_id: String,
    pub collection_id: Option<String>,
    pub kind: String,
    pub title: String,
    pub content: String,
    pub items: Vec<ChecklistItem>,
    pub color: String,
    pub pattern: String,
    pub pinned: bool,
    pub archived: bool,
    pub trashed: bool,
    pub position: f64,
    pub grid_span: i64,
    pub reminder_at: Option<String>,
    pub reminder_repeat: Option<String>,
    pub transcript_status: String,
    pub created_at: String,
    pub updated_at: String,
    pub stage_id: Option<String>,
    pub stage_position: f64,
    pub is_template: bool,
}

impl NoteFields {
    /// See [`NoteRecord::is_live`].
    pub fn is_live(&self) -> bool {
        !self.trashed && !self.is_template
    }
}

impl NoteRecord {
    pub fn fields(&self) -> NoteFields {
        NoteFields {
            id: self.id.clone(),
            workspace_id: self.workspace_id.clone(),
            collection_id: self.collection_id.clone(),
            kind: self.kind.clone(),
            title: self.title.clone(),
            content: self.content.clone(),
            items: self.items.clone(),
            color: self.color.clone(),
            pattern: self.pattern.clone(),
            pinned: self.pinned,
            archived: self.archived,
            trashed: self.trashed,
            position: self.position,
            grid_span: self.grid_span,
            reminder_at: self.reminder_at.clone(),
            reminder_repeat: self.reminder_repeat.clone(),
            transcript_status: self.transcript_status.clone(),
            created_at: self.created_at.clone(),
            updated_at: self.updated_at.clone(),
            stage_id: self.stage_id.clone(),
            stage_position: self.stage_position,
            is_template: self.is_template,
        }
    }
}

/// A past state of a note's content, kept for the version-history timeline.
/// Only content fields are versioned, organizational state (color, pin,
/// archive, labels, position) is not "content you'd want to roll back".
#[derive(Debug, Clone, Serialize)]
pub struct NoteVersion {
    pub id: String,
    pub note_id: String,
    pub kind: String,
    pub title: String,
    pub content: String,
    pub items: Vec<ChecklistItem>,
    /// User id that authored this state (`None` for the very first / legacy
    /// snapshot, which the handler attributes to the owner).
    pub edited_by: Option<String>,
    pub created_at: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct Label {
    pub id: String,
    /// Labels belong to a workspace, not a user: every member shares the same
    /// taxonomy, and a label applied to a note is visible to all of them.
    pub workspace_id: String,
    pub name: String,
    /// Hex colour (`#RRGGBB`) for the label's chip/dot, or `None` for the
    /// theme default. Purely presentational, the server never interprets it.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color: Option<String>,
    /// Stable key into the client's curated icon set (e.g. `"work"`), or
    /// `None` for the default label glyph.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub icon: Option<String>,
    /// Order in the sidebar's label list. Same sparse-position trick as
    /// [`Stage::position`].
    pub position: f64,
    /// The one collection the label is offered in, or `None` for every
    /// collection of its workspace. A note outside that collection never
    /// carries it.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub collection_id: Option<String>,
}

impl Label {
    /// Whether a note filed in `collection_id` may carry this label.
    pub fn fits(&self, collection_id: Option<&str>) -> bool {
        self.collection_id.is_none() || self.collection_id.as_deref() == collection_id
    }
}

/// A board column. Stages are workspace state like labels, every member sees
/// and uses the same set, but they are a separate system on purpose: a note
/// carries any number of labels and at most one stage, so the exclusivity a
/// board needs is a schema fact rather than a rule the client has to maintain.
/// Nothing here references labels, and nothing in labels references stages.
#[derive(Debug, Clone, Serialize)]
pub struct Stage {
    pub id: String,
    pub workspace_id: String,
    pub collection_id: Option<String>,
    pub name: String,
    /// Hex colour (`#RRGGBB`) for the column header, or `None` for the theme
    /// default. Purely presentational, the server never interprets it.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color: Option<String>,
    /// Left-to-right order of the column on the board.
    pub position: f64,
}

// ---------------------------------------------------------------------------
// Public share links

/// What a public link exposes. A link points at exactly one of these.
pub const SHARE_TARGET_NOTE: &str = "note";
/// A workspace's grid: its live notes, the way the owner sees them.
pub const SHARE_TARGET_NOTES: &str = "notes";
/// A workspace's board, columns included.
pub const SHARE_TARGET_BOARD: &str = "board";
/// One label's notes, across the workspace holding that label.
pub const SHARE_TARGET_LABEL: &str = "label";

pub const SHARE_TARGETS: &[&str] = &[
    SHARE_TARGET_NOTE,
    SHARE_TARGET_NOTES,
    SHARE_TARGET_BOARD,
    SHARE_TARGET_LABEL,
];

/// A read-only link handed out to people without an account.
///
/// The stored token is a random public identifier. HTTP responses append an
/// HMAC before exposing it as a bearer capability, so the stored row value is
/// not itself a working public URL. The identifier remains stored because a
/// share must be revocable and listable.
#[derive(Debug, Clone)]
pub struct ShareLink {
    pub token: String,
    /// Who published it. Only they can revoke it, and the public payload is
    /// assembled from what *they* can see.
    pub created_by: String,
    /// One of [`SHARE_TARGETS`].
    pub target: String,
    pub note_id: Option<String>,
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    pub label_id: Option<String>,
    pub created_at: String,
    /// RFC3339 instant after which the link stops resolving, or `None` for a
    /// link that lasts until it is revoked.
    pub expires_at: Option<String>,
}

/// A share link as listed for its owner, with the target named so the manage
/// screen can label the row without resolving ids itself.
#[derive(Debug, Clone, Serialize)]
pub struct ShareLinkView {
    pub token: String,
    pub target: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub note_id: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub label_id: Option<String>,
    /// What the link is called in the UI: the note's title, the workspace's
    /// name, or the label's name.
    pub title: String,
    pub created_at: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expires_at: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct CreateShareLink {
    /// One of [`SHARE_TARGETS`].
    pub target: String,
    #[serde(default)]
    pub note_id: Option<String>,
    #[serde(default)]
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    #[serde(default)]
    pub label_id: Option<String>,
    /// RFC3339. Absent means the link lasts until it is revoked.
    #[serde(default)]
    pub expires_at: Option<String>,
}

/// What a personal access token lets an MCP client do. Stored as its wire
/// name.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum TokenScope {
    /// Search, list and read notes.
    Read,
    /// Also create notes, add to them and edit them.
    Write,
    /// Also archive, move, trash and restore notes.
    Manage,
}

impl TokenScope {
    pub fn wire(self) -> &'static str {
        match self {
            TokenScope::Read => "read",
            TokenScope::Write => "write",
            TokenScope::Manage => "manage",
        }
    }

    pub fn from_wire(value: &str) -> Option<Self> {
        match value {
            "read" => Some(TokenScope::Read),
            "write" => Some(TokenScope::Write),
            "manage" => Some(TokenScope::Manage),
            _ => None,
        }
    }

    /// Whether this scope includes everything `needed` does: each scope adds
    /// to the one before it.
    pub fn allows(self, needed: TokenScope) -> bool {
        self.rank() >= needed.rank()
    }

    fn rank(self) -> u8 {
        match self {
            TokenScope::Read => 0,
            TokenScope::Write => 1,
            TokenScope::Manage => 2,
        }
    }
}

/// A personal access token as its owner sees it listed: never the secret.
#[derive(Debug, Clone, Serialize)]
pub struct ApiTokenView {
    pub id: String,
    pub name: String,
    pub scope: TokenScope,
    pub created_at: String,
    pub last_used_at: Option<String>,
    /// The workspaces the token reaches; null for every workspace.
    pub workspace_ids: Option<Vec<String>>,
    /// The first of them, for clients that predate several.
    pub workspace_id: Option<String>,
}

/// A token just created: the only time its secret is ever sent.
#[derive(Debug, Serialize)]
pub struct CreatedApiToken {
    #[serde(flatten)]
    pub token: ApiTokenView,
    pub secret: String,
}

#[derive(Debug, Deserialize)]
pub struct CreateApiToken {
    pub name: String,
    /// `read`, `write` or `manage`; anything else is refused rather than
    /// defaulted.
    pub scope: String,
    /// Limit the token to these of the account's workspaces.
    #[serde(default)]
    pub workspace_ids: Option<Vec<String>>,
    /// The same for a single workspace, from clients that predate several.
    #[serde(default)]
    pub workspace_id: Option<String>,
}

/// Changes what an existing token may do, where, or both. Its secret stays.
#[derive(Debug, Deserialize)]
pub struct UpdateApiToken {
    #[serde(default)]
    pub scope: Option<String>,
    /// Absent keeps the reach; null opens every workspace.
    #[serde(default, with = "double_option")]
    pub workspace_ids: Option<Option<Vec<String>>>,
}

/// A note as served to an anonymous reader.
///
/// Deliberately its own struct rather than a trimmed [`NoteView`]: everything
/// public is listed here, so adding a field to the private note model can
/// never widen a public page by accident. Absent on purpose are the owner and
/// collaborator identities, reminders (someone's schedule is not part of
/// reading a note), archive/trash state, and the transcription status.
#[derive(Debug, Clone, Serialize)]
pub struct PublicNote {
    pub id: String,
    pub kind: String,
    pub title: String,
    pub content: String,
    pub items: Vec<ChecklistItem>,
    pub color: String,
    pub pattern: String,
    pub pinned: bool,
    pub position: f64,
    pub grid_span: i64,
    pub label_ids: Vec<String>,
    pub stage_id: Option<String>,
    pub stage_position: f64,
    pub created_at: String,
    pub updated_at: String,
    /// Signed, time-limited URLs, the same ones a signed-in reader gets.
    pub attachments: Vec<Attachment>,
}

/// The whole payload behind a public link.
#[derive(Debug, Clone, Serialize)]
pub struct PublicShare {
    /// One of [`SHARE_TARGETS`], so the reader can render a note, a grid, or a
    /// board.
    pub target: String,
    pub title: String,
    /// Display name of whoever published the link. No id, no email.
    pub shared_by: String,
    pub notes: Vec<PublicNote>,
    /// Labels the payload's notes reference, so chips can be drawn.
    pub labels: Vec<Label>,
    /// Board columns; empty unless the target is a board.
    pub stages: Vec<Stage>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expires_at: Option<String>,
}

/// A checklist item text previously checked off in a note; powers typing
/// suggestions ("Mi…" -> "Milk") in that note's checklist rows. Scoped per
/// note, suggestions never leak from one note to another.
#[derive(Debug, Clone, Serialize)]
pub struct HistoryEntry {
    pub note_id: String,
    pub text: String,
    pub uses: i64,
}

// ---------------------------------------------------------------------------
// Request payloads

#[derive(Debug, Deserialize, Default)]
pub struct CreateNote {
    /// Client-generated id, so optimistic UIs can create notes before the
    /// request round-trips. Server generates one when absent.
    #[serde(default)]
    pub id: Option<String>,
    /// Which workspace to file the note in. Absent means the caller's default
    /// workspace, the API's deliberate default, relied on by the chat write
    /// path and by any caller that has no workspace in hand.
    #[serde(default)]
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    #[serde(default)]
    pub kind: Option<String>,
    #[serde(default)]
    pub title: String,
    #[serde(default)]
    pub content: String,
    #[serde(default)]
    pub items: Option<Vec<ChecklistItem>>,
    #[serde(default)]
    pub color: Option<String>,
    #[serde(default)]
    pub pattern: Option<String>,
    #[serde(default)]
    pub pinned: Option<bool>,
    #[serde(default)]
    pub archived: Option<bool>,
    /// Accepted for backup restore. Ordinary creates omit it and start live.
    #[serde(default)]
    pub trashed: Option<bool>,
    #[serde(default)]
    pub position: Option<f64>,
    #[serde(default)]
    pub grid_span: Option<i64>,
    #[serde(default)]
    pub reminder_at: Option<String>,
    #[serde(default)]
    pub reminder_repeat: Option<String>,
    /// Reminders for the checklist items created with the note. Accepted on
    /// create so an offline-composed checklist, or a restored backup, arrives
    /// complete instead of needing one follow-up write per item.
    #[serde(default)]
    pub item_reminders: Option<Vec<ItemReminder>>,
    #[serde(default)]
    pub label_ids: Option<Vec<String>>,
    /// Board stage to file the note in. Absent or null means unassigned; a
    /// stage from another workspace is dropped, the same way a foreign label
    /// is.
    #[serde(default)]
    pub stage_id: Option<String>,
    /// Defaults to `position`, so a note starts out ordered the same way on
    /// the board as it is in the grid.
    #[serde(default)]
    pub stage_position: Option<f64>,
    /// Dropped when that person cannot open the note.
    #[serde(default)]
    pub assignee_id: Option<String>,
    /// Creates a template. There is no way to turn a note into one later, or
    /// back: both directions are a copy.
    #[serde(default)]
    pub is_template: bool,
    #[serde(default)]
    pub created_at: Option<String>,
    #[serde(default)]
    pub updated_at: Option<String>,
}

/// Partial update: only fields present in the JSON body are applied.
/// `reminder_at` uses a nested Option so `"reminder_at": null` clears it
/// while an absent key leaves it untouched.
#[derive(Debug, Deserialize, Default)]
pub struct UpdateNote {
    /// Optional content-write precondition from the last server snapshot.
    /// Older clients omit it and keep last-write-wins behavior.
    pub if_unmodified_since: Option<String>,
    /// Moves the note to another workspace (owner only, and only into a
    /// workspace they belong to).
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    pub kind: Option<String>,
    pub title: Option<String>,
    pub content: Option<String>,
    pub items: Option<Vec<ChecklistItem>>,
    pub color: Option<String>,
    pub pattern: Option<String>,
    pub pinned: Option<bool>,
    pub archived: Option<bool>,
    pub trashed: Option<bool>,
    pub position: Option<f64>,
    pub grid_span: Option<i64>,
    #[serde(default, with = "double_option")]
    pub reminder_at: Option<Option<String>>,
    /// Optional recurrence cadence. Nested so a JSON `null` turns a
    /// recurring reminder back into a one-shot one without changing its due
    /// time, while an absent key leaves it alone.
    #[serde(default, with = "double_option")]
    pub reminder_repeat: Option<Option<String>>,
    pub label_ids: Option<Vec<String>>,
    /// Moves the note between board columns. Nested like `reminder_at` so
    /// `"stage_id": null` sends the note back to unassigned while an absent
    /// key leaves the stage untouched.
    #[serde(default, with = "double_option")]
    pub stage_id: Option<Option<String>>,
    pub stage_position: Option<f64>,
    /// `null` leaves the note with nobody; an absent key keeps the assignee.
    #[serde(default, with = "double_option")]
    pub assignee_id: Option<Option<String>>,
}

impl UpdateNote {
    /// Copy every provided field onto `record`. `label_ids` is not applied
    /// here: labels are per-viewer, so the handler routes them separately.
    pub fn apply_to(self, record: &mut NoteRecord) {
        // Exhaustive destructuring: adding a field to UpdateNote without
        // deciding how it patches the record fails to compile.
        let UpdateNote {
            if_unmodified_since: _,
            workspace_id,
            collection_id,
            kind,
            title,
            content,
            items,
            color,
            pattern,
            pinned,
            archived,
            trashed,
            position,
            grid_span,
            reminder_at,
            reminder_repeat,
            label_ids: _,
            stage_id,
            stage_position,
            assignee_id,
        } = self;
        if let Some(v) = collection_id {
            record.collection_id = Some(v);
        }
        if let Some(v) = workspace_id {
            record.workspace_id = v;
        }
        if let Some(v) = kind {
            record.kind = v;
        }
        if let Some(v) = title {
            record.title = v;
        }
        if let Some(v) = content {
            record.content = v;
        }
        if let Some(v) = items {
            record.items = v;
        }
        if let Some(v) = color {
            record.color = v;
        }
        if let Some(v) = pattern {
            record.pattern = v;
        }
        if let Some(v) = pinned {
            record.pinned = v;
        }
        if let Some(v) = archived {
            record.archived = v;
        }
        if let Some(v) = trashed {
            record.trashed = v;
        }
        if let Some(v) = position {
            record.position = v;
        }
        if let Some(v) = grid_span {
            record.grid_span = v;
        }
        if let Some(v) = reminder_at {
            record.reminder_at = v;
            // A reminder cannot recur after it has been removed. Keeping this
            // invariant here also covers older clients that only send
            // `reminder_at: null`.
            if record.reminder_at.is_none() {
                record.reminder_repeat = None;
            }
        }
        if let Some(v) = reminder_repeat {
            record.reminder_repeat = v;
        }
        if let Some(v) = stage_id {
            record.stage_id = v;
        }
        if let Some(v) = stage_position {
            record.stage_position = v;
        }
        if let Some(v) = assignee_id {
            record.assignee_id = v;
        }
    }
}

/// Distinguishes "key absent" (None) from "key: null" (Some(None)).
mod double_option {
    use serde::{Deserialize, Deserializer};

    pub fn deserialize<'de, D, T>(d: D) -> Result<Option<Option<T>>, D::Error>
    where
        D: Deserializer<'de>,
        T: Deserialize<'de>,
    {
        Option::<T>::deserialize(d).map(Some)
    }
}

/// Body of `PUT /api/notes/{id}/item-reminders/{item_id}`. A null or absent
/// `reminder_at` clears the item's reminder, which is why this is a plain
/// Option rather than the nested one `UpdateNote` uses: the whole resource is
/// being written, so there is no "leave it alone" case to express.
#[derive(Debug, Deserialize, Default)]
pub struct SetItemReminder {
    #[serde(default)]
    pub reminder_at: Option<String>,
    #[serde(default)]
    pub reminder_repeat: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct ReorderRequest {
    pub ids: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct LabelPayload {
    #[serde(default)]
    pub id: Option<String>,
    /// Which workspace the label belongs to. Absent means the caller's default
    /// workspace, mirroring note creation.
    #[serde(default)]
    pub workspace_id: Option<String>,
    pub name: String,
    #[serde(default)]
    pub color: Option<String>,
    #[serde(default)]
    pub icon: Option<String>,
    /// Absent on create (the label is appended to the sidebar list) and
    /// present when the list is reordered, mirroring [`StagePayload::position`].
    #[serde(default)]
    pub position: Option<f64>,
    /// The collection the label is limited to. Absent leaves an existing
    /// label's scope alone (a client predating scopes sends none), `null`
    /// offers it in the whole workspace.
    #[serde(default, with = "double_option")]
    pub collection_id: Option<Option<String>>,
}

/// Create/update body for a board stage. `position` is absent on create (the
/// stage is appended to the board) and present when columns are reordered.
#[derive(Debug, Deserialize)]
pub struct StagePayload {
    #[serde(default)]
    pub id: Option<String>,
    /// Which workspace the stage belongs to. Absent means the caller's default
    /// workspace, mirroring note and label creation.
    #[serde(default)]
    pub workspace_id: Option<String>,
    pub collection_id: Option<String>,
    pub name: String,
    #[serde(default)]
    pub color: Option<String>,
    #[serde(default)]
    pub position: Option<f64>,
}

#[derive(Debug, Deserialize)]
pub struct AddCollaborator {
    pub email: String,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn items(depths: &[u8]) -> Vec<ChecklistItem> {
        depths
            .iter()
            .enumerate()
            .map(|(index, depth)| ChecklistItem {
                id: index.to_string(),
                text: String::new(),
                done: false,
                depth: *depth,
            })
            .collect()
    }

    fn depths(items: &[ChecklistItem]) -> Vec<u8> {
        items.iter().map(|item| item.depth).collect()
    }

    #[test]
    fn item_depths_are_normalized_to_a_drawable_shape() {
        // Already valid lists are left exactly as they are.
        let mut list = items(&[0, 1, 2, 1, 0]);
        normalize_item_depths(&mut list);
        assert_eq!(depths(&list), vec![0, 1, 2, 1, 0]);

        // The first row is always top-level, whatever it claims.
        let mut list = items(&[2, 2]);
        normalize_item_depths(&mut list);
        assert_eq!(depths(&list), vec![0, 1]);

        // A row cannot be more than one level deeper than the one above it,
        // so a jump is pulled up to the deepest level that still has a parent
        // rather than dropped.
        let mut list = items(&[0, 2]);
        normalize_item_depths(&mut list);
        assert_eq!(depths(&list), vec![0, 1]);

        // Three levels, and no more.
        let mut list = items(&[0, 1, 2, 3, 4]);
        normalize_item_depths(&mut list);
        assert_eq!(depths(&list), vec![0, 1, 2, MAX_ITEM_DEPTH, MAX_ITEM_DEPTH]);

        // Coming back up is unconstrained: any shallower depth is a valid
        // place to land.
        let mut list = items(&[0, 1, 2, 0]);
        normalize_item_depths(&mut list);
        assert_eq!(depths(&list), vec![0, 1, 2, 0]);

        let mut empty: Vec<ChecklistItem> = vec![];
        normalize_item_depths(&mut empty);
        assert!(empty.is_empty());
    }

    #[test]
    fn an_item_written_before_subtasks_reads_as_top_level() {
        let item: ChecklistItem =
            serde_json::from_str(r#"{"id":"a","text":"Milk","done":false}"#).unwrap();
        assert_eq!(item.depth, 0);
    }
}
