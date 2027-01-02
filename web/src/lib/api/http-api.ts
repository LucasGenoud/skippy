import { SERVICE_WIRE } from "@/lib/models/account-service";
import type { ServiceFeature } from "@/lib/models/workspace";
import {
  aiSwitchesToJson,
  collectionToJson,
  isFreeTextTask,
  itemRemindersToJson,
  itemsToJson,
  parseApiToken,
  parseAttachment,
  parseAuthUser,
  parseCreatedApiToken,
  parseLabel,
  parseLinkPreview,
  parseManagedSetting,
  parseNote,
  parseNoteVersion,
  parsePublicShare,
  parseSearchStats,
  parseShareLink,
  parseStage,
  parseWorkspace,
  savedViewToJson,
  type AiSwitches,
  type ApiToken,
  type Attachment,
  type AuthUser,
  type Capabilities,
  type ChatMessage,
  type CreatedApiToken,
  type Label,
  type LabelScope,
  type LinkPreview,
  type ManagedSetting,
  type Note,
  type NoteCollection,
  type NoteRewriteTask,
  type NoteVersion,
  type PublicShare,
  type ReindexStatus,
  type ReminderRepeat,
  type SavedView,
  type SearchStats,
  type ShareLink,
  type Stage,
  type TokenScope,
  type UrlSummaryLength,
  type Workspace,
  type WorkspaceCopyContent,
} from "@/lib/models";
import { reminderAtToWire } from "@/lib/models/reminder-repeat";
import { asArray, asObject, num, str, type JsonObject } from "@/lib/util/json";
import type {
  AccountUpdate,
  Api,
  AuthResult,
  ChatStream,
  ChatTurnOptions,
  ProbeResult,
  ShareLinkRequest,
  SsoResult,
  TokenAccess,
  Unsubscribe,
  UploadBody,
} from "./client";
import { ApiError } from "./errors";
import { connectChangeEvents, openChatStream } from "./sockets";
import { HttpTransport, throwLateError, type TransportOptions } from "./transport";

// The fetch/WebSocket implementation of `Api`, one method per endpoint
// (`ApiClient` in `app/lib/api/`). Requests go through `HttpTransport`.

/** Longest wait for one attachment's bytes, as a backup reads every file. */
const ATTACHMENT_TIMEOUT_MS = 60_000;
const DEFAULT_SEARCH_LIMIT = 20;

type HttpApiOptions = TransportOptions;

export class HttpApi implements Api {
  private readonly http: HttpTransport;

  constructor(options: HttpApiOptions) {
    this.http = new HttpTransport(options);
  }

  get baseUrl(): string {
    return this.http.baseUrl;
  }

  set baseUrl(url: string) {
    this.http.baseUrl = url;
  }

  /** Session token; set by the auth store after sign-in. */
  get token(): string | null {
    return this.http.token;
  }

  set token(token: string | null) {
    this.http.token = token;
  }

  /** Called when the current server rejects the active session. */
  get onUnauthorized(): (() => void) | null {
    return this.http.onUnauthorized;
  }

  set onUnauthorized(callback: (() => void) | null) {
    this.http.onUnauthorized = callback;
  }

  async checkConnection(): Promise<void> {
    const health = asObject(await this.http.get("/health", { auth: "anonymous", deadline: "probe" }));
    // Another web service answering there does not count.
    if (typeof health?.ok !== "boolean") {
      throw new Error(`not a Skippy server: ${this.baseUrl}`);
    }
  }

  // -- auth -------------------------------------------------------------------

  private async authCall(path: string, body: Record<string, string>): Promise<AuthResult> {
    const data = asObject(await this.http.post(path, body, { auth: "anonymous" })) ?? {};
    return { token: str(data.token), user: parseAuthUser(data.user) };
  }

  register(name: string, email: string, password: string): Promise<AuthResult> {
    return this.authCall("/auth/register", { name, email, password });
  }

  login(email: string, password: string): Promise<AuthResult> {
    return this.authCall("/auth/login", { email, password });
  }

  async logout(): Promise<void> {
    // Carries the token being revoked; a 401 here must not re-trigger sign-out.
    await this.http.request("POST", "/auth/logout", { auth: "revoking" });
  }

  async requestPasswordReset(email: string): Promise<void> {
    await this.http.post("/auth/forgot-password", { email }, { auth: "anonymous" });
  }

  async resetPassword(token: string, password: string): Promise<string> {
    const data = asObject(await this.http.post("/auth/reset-password", { token, password }, { auth: "anonymous" }));
    return data?.email == null ? "" : String(data.email);
  }

  ssoStartUrl(options: { returnTo: string; codeChallenge: string }): string {
    return this.http.url("/auth/sso/start", { return_to: options.returnTo, code_challenge: options.codeChallenge });
  }

  async ssoExchange(code: string, codeVerifier: string): Promise<SsoResult> {
    const data = asObject(await this.http.post("/auth/sso/exchange", { code, code_verifier: codeVerifier }, { auth: "anonymous" })) ?? {};
    return { token: str(data.token), user: parseAuthUser(data.user), created: data.created === true };
  }

  async me(): Promise<AuthUser> {
    return parseAuthUser(await this.http.get("/auth/me"));
  }

  async deleteAccount(currentPassword: string): Promise<void> {
    await this.http.del("/auth/me", { current_password: currentPassword });
  }

  async updateAccount(update: AccountUpdate): Promise<AuthUser> {
    const body: Record<string, string> = {};
    if (update.name !== undefined) {
      body.name = update.name;
    }
    if (update.email !== undefined) {
      body.email = update.email;
    }
    if (update.currentPassword !== undefined) {
      body.current_password = update.currentPassword;
    }
    if (update.newPassword !== undefined) {
      body.new_password = update.newPassword;
    }
    return parseAuthUser(await this.http.patch("/auth/me", body));
  }

  async setAvatar(png: UploadBody): Promise<AuthUser> {
    const raw = png instanceof Blob ? png : new Blob([png as BlobPart], { type: "image/png" });
    await this.http.request("PUT", "/auth/me/avatar", { raw, contentType: "image/png" });
    return this.me();
  }

  async removeAvatar(): Promise<AuthUser> {
    await this.http.del("/auth/me/avatar");
    return this.me();
  }

  fetchAvatar(userId: string, version: number): Promise<Blob | null> {
    return this.http.sessionBlob(`/users/${encodeURIComponent(userId)}/avatar`, { v: String(version) });
  }

  // -- workspaces -------------------------------------------------------------

  async fetchWorkspaces(): Promise<Workspace[]> {
    return asArray(await this.http.get("/workspaces")).map(parseWorkspace);
  }

  async createWorkspace(id: string, name: string): Promise<Workspace> {
    return parseWorkspace(await this.http.post("/workspaces", { id, name }));
  }

  async renameWorkspace(id: string, name: string): Promise<Workspace> {
    return parseWorkspace(await this.http.patch(`/workspaces/${id}`, { name }));
  }

  async updateWorkspaceViews(id: string, views: { notesEnabled: boolean; boardEnabled: boolean }): Promise<Workspace> {
    return parseWorkspace(await this.http.patch(`/workspaces/${id}`, { notes_enabled: views.notesEnabled, board_enabled: views.boardEnabled }));
  }

  async updateWorkspaceAi(id: string, switches: AiSwitches): Promise<Workspace> {
    return parseWorkspace(await this.http.patch(`/workspaces/${id}`, { ai: aiSwitchesToJson(switches) }));
  }

  async duplicateWorkspace(id: string, name: string, content: WorkspaceCopyContent, options?: { reminders?: boolean }): Promise<Workspace> {
    // A full copy can take a while; no ordinary timeout, like the Dart upload client.
    return parseWorkspace(
      await this.http.request("POST", `/workspaces/${id}/duplicate`, {
        body: { name, content, reminders: options?.reminders ?? false },
        deadline: "none",
      }),
    );
  }

  async putCollection(collection: NoteCollection): Promise<void> {
    await this.http.put(`/workspaces/${collection.workspaceId}/collections/${collection.id}`, collectionToJson(collection));
  }

  async deleteCollection(workspaceId: string, id: string): Promise<void> {
    await this.http.del(`/workspaces/${workspaceId}/collections/${id}`);
  }

  async putSavedView(workspaceId: string, view: SavedView): Promise<void> {
    await this.http.put(`/workspaces/${workspaceId}/smart-views/${view.id}`, savedViewToJson(view));
  }

  async deleteSavedView(workspaceId: string, id: string): Promise<void> {
    await this.http.del(`/workspaces/${workspaceId}/smart-views/${id}`);
  }

  async deleteWorkspace(id: string): Promise<void> {
    await this.http.del(`/workspaces/${id}`);
  }

  async addWorkspaceMember(workspaceId: string, email: string): Promise<Workspace> {
    return parseWorkspace(await this.http.post(`/workspaces/${workspaceId}/members`, { email }));
  }

  async removeWorkspaceMember(workspaceId: string, userId: string): Promise<void> {
    await this.http.del(`/workspaces/${workspaceId}/members/${userId}`);
  }

  // -- notes ------------------------------------------------------------------

  async fetchNotes(): Promise<Note[]> {
    return asArray(await this.http.get("/notes")).map(parseNote);
  }

  async createNote(note: Note, options?: { preserveTimestamps?: boolean }): Promise<Note> {
    const body: JsonObject = {
      id: note.id,
      ...(note.workspaceId ? { workspace_id: note.workspaceId } : {}),
      collection_id: note.collectionId,
      kind: note.kind,
      title: note.title,
      content: note.content,
      items: itemsToJson(note.items),
      color: note.color,
      pattern: note.pattern,
      pinned: note.pinned,
      position: note.position,
      grid_span: note.gridSpan,
      label_ids: [...note.labelIds],
      stage_position: note.stagePosition,
    };
    if (note.reminderAt) {
      body.reminder_at = reminderAtToWire(note.reminderAt, note.reminderRepeat);
    }
    if (note.reminderRepeat) {
      body.reminder_repeat = note.reminderRepeat;
    }
    // A checklist composed offline arrives with its item alarms in the same request.
    if (Object.keys(note.itemReminders).length > 0) {
      body.item_reminders = itemRemindersToJson(note.itemReminders);
    }
    if (note.stageId !== null) {
      body.stage_id = note.stageId;
    }
    if (note.assignee) {
      body.assignee_id = note.assignee.id;
    }
    if (note.isTemplate) {
      body.is_template = true;
    }
    if (options?.preserveTimestamps) {
      body.archived = note.archived;
      body.trashed = note.trashed;
      body.created_at = note.createdAt.toISOString();
      body.updated_at = note.updatedAt.toISOString();
    }
    return parseNote(await this.http.post("/notes", body));
  }

  async patchNote(id: string, fields: JsonObject): Promise<Note> {
    return parseNote(await this.http.patch(`/notes/${id}`, fields));
  }

  async setItemReminder(noteId: string, itemId: string, at: Date | null, repeat?: ReminderRepeat | null): Promise<void> {
    await this.http.put(`/notes/${noteId}/item-reminders/${encodeURIComponent(itemId)}`, {
      reminder_at: at === null ? null : reminderAtToWire(at, repeat),
      reminder_repeat: at === null ? null : (repeat ?? null),
    });
  }

  async rewriteNote(id: string, task: NoteRewriteTask, signal?: AbortSignal): Promise<Note> {
    const data = await this.http.request("POST", `/notes/${id}/rewrite`, {
      body: { ...(isFreeTextTask(task) ? { instruction: task.prompt } : { task_id: task.id }), keep_alive: true },
      deadline: "rewrite",
      signal,
    });
    throwLateError(data);
    return parseNote(data);
  }

  async deleteNote(id: string): Promise<void> {
    await this.http.del(`/notes/${id}`);
  }

  async reorderNotes(ids: readonly string[]): Promise<void> {
    await this.http.post("/notes/reorder", { ids });
  }

  async fetchNoteVersions(noteId: string): Promise<NoteVersion[]> {
    return asArray(await this.http.get(`/notes/${noteId}/versions`)).map(parseNoteVersion);
  }

  async restoreNoteVersion(noteId: string, versionId: string): Promise<Note> {
    return parseNote(await this.http.post(`/notes/${noteId}/versions/${versionId}/restore`));
  }

  async fetchChecklistHistory(): Promise<Record<string, string[]>> {
    const byNote: Record<string, string[]> = {};
    for (const entry of asArray(await this.http.get("/checklist-history"))) {
      const map = asObject(entry);
      if (!map || typeof map.note_id !== "string" || typeof map.text !== "string") {
        continue;
      }
      (byNote[map.note_id] ??= []).push(map.text);
    }
    return byNote;
  }

  // -- public share links -----------------------------------------------------

  async fetchShareLinks(): Promise<ShareLink[]> {
    return asArray(await this.http.get("/share-links")).map(parseShareLink);
  }

  async createShareLink(request: ShareLinkRequest): Promise<ShareLink> {
    const body: JsonObject = { target: request.target };
    if (request.noteId) {
      body.note_id = request.noteId;
    }
    if (request.workspaceId) {
      body.workspace_id = request.workspaceId;
    }
    if (request.collectionId) {
      body.collection_id = request.collectionId;
    }
    if (request.labelId) {
      body.label_id = request.labelId;
    }
    if (request.expiresAt) {
      body.expires_at = request.expiresAt.toISOString();
    }
    return parseShareLink(await this.http.post("/share-links", body));
  }

  async deleteShareLink(token: string): Promise<void> {
    await this.http.del(`/share-links/${token}`);
  }

  // -- personal access tokens -------------------------------------------------

  async fetchApiTokens(): Promise<ApiToken[]> {
    return asArray(await this.http.get("/tokens")).map(parseApiToken);
  }

  async createApiToken(name: string, scope: TokenScope, workspaceIds: readonly string[] | null = null): Promise<CreatedApiToken> {
    const body: JsonObject = { name, scope };
    if (workspaceIds) {
      body.workspace_ids = [...workspaceIds];
      // A server from before several could be chosen reads only this one, and
      // must not take its absence for "every workspace".
      body.workspace_id = workspaceIds[0] ?? null;
    }
    return parseCreatedApiToken(await this.http.post("/tokens", body));
  }

  async updateApiToken(id: string, access: TokenAccess): Promise<ApiToken> {
    const body: JsonObject = { scope: access.scope, workspace_ids: access.workspaceIds ? [...access.workspaceIds] : null };
    return parseApiToken(await this.http.patch(`/tokens/${id}`, body));
  }

  async deleteApiToken(id: string): Promise<void> {
    await this.http.del(`/tokens/${id}`);
  }

  async fetchPublicShare(token: string): Promise<PublicShare> {
    // No Authorization: a reader following the link is usually signed out.
    return parsePublicShare(await this.http.get(`/public/${token}`, { auth: "anonymous" }));
  }

  // -- labels -----------------------------------------------------------------

  async fetchLabels(): Promise<Label[]> {
    return asArray(await this.http.get("/labels")).map(parseLabel);
  }

  async createLabel(
    id: string,
    name: string,
    options: { workspaceId: string; collectionId?: string | null; color?: string | null; icon?: string | null; position?: number | null },
  ): Promise<void> {
    // Empty strings clear a field server-side; an omitted position appends.
    const body: JsonObject = { id };
    if (options.workspaceId) {
      body.workspace_id = options.workspaceId;
    }
    if (options.collectionId) {
      body.collection_id = options.collectionId;
    }
    Object.assign(body, { name, color: options.color ?? "", icon: options.icon ?? "" });
    if (options.position != null) {
      body.position = options.position;
    }
    await this.http.post("/labels", body);
  }

  async updateLabel(
    id: string,
    name: string,
    options?: { color?: string | null; icon?: string | null; position?: number | null; scope?: LabelScope },
  ): Promise<void> {
    const body: JsonObject = { name, color: options?.color ?? "", icon: options?.icon ?? "" };
    if (options?.position != null) {
      body.position = options.position;
    }
    // Absent keeps the label's scope; null offers it workspace-wide.
    if (options?.scope !== undefined) {
      body.collection_id = options.scope.collectionId;
    }
    await this.http.patch(`/labels/${id}`, body);
  }

  async deleteLabel(id: string): Promise<void> {
    await this.http.del(`/labels/${id}`);
  }

  // -- stages -----------------------------------------------------------------

  async fetchStages(): Promise<Stage[]> {
    return asArray(await this.http.get("/stages")).map(parseStage);
  }

  async createStage(
    id: string,
    name: string,
    options: { workspaceId: string; collectionId?: string | null; color?: string | null; position?: number | null },
  ): Promise<void> {
    const body: JsonObject = { id };
    if (options.workspaceId) {
      body.workspace_id = options.workspaceId;
    }
    Object.assign(body, { collection_id: options.collectionId ?? null, name, color: options.color ?? "" });
    if (options.position != null) {
      body.position = options.position;
    }
    await this.http.post("/stages", body);
  }

  async updateStage(id: string, name: string, options?: { color?: string | null; position?: number | null }): Promise<void> {
    const body: JsonObject = { name, color: options?.color ?? "" };
    if (options?.position != null) {
      body.position = options.position;
    }
    await this.http.patch(`/stages/${id}`, body);
  }

  async deleteStage(id: string): Promise<void> {
    await this.http.del(`/stages/${id}`);
  }

  // -- sharing ----------------------------------------------------------------

  async addCollaborator(noteId: string, email: string): Promise<Note> {
    return parseNote(await this.http.post(`/notes/${noteId}/collaborators`, { email }));
  }

  async removeCollaborator(noteId: string, userId: string): Promise<void> {
    await this.http.del(`/notes/${noteId}/collaborators/${userId}`);
  }

  // -- attachments ------------------------------------------------------------

  async uploadAttachment(noteId: string, body: UploadBody, mime: string, filename: string): Promise<Attachment> {
    const blob = body instanceof Blob ? body : new Blob([body as BlobPart], { type: mime });
    const typed = blob.type === mime ? blob : new Blob([blob], { type: mime });
    const form = new FormData();
    form.append("file", typed, filename || "file");
    // Uploads bypass the ordinary timeout: a large file on a slow link takes time.
    return parseAttachment(await this.http.request("POST", `/notes/${noteId}/attachments`, { form, deadline: "none" }));
  }

  async deleteAttachment(attachmentId: string): Promise<void> {
    await this.http.del(`/attachments/${attachmentId}`);
  }

  fileUrl(attachmentId: string): string {
    return `${this.baseUrl}/api/files/${attachmentId}`;
  }

  attachmentUrl(attachment: Attachment): string {
    if (attachment.url) {
      return `${this.baseUrl}${attachment.url}`;
    }
    return this.fileUrl(attachment.id);
  }

  attachmentBytes(attachment: Attachment): Promise<Uint8Array> {
    return this.http.bytes(this.attachmentUrl(attachment), ATTACHMENT_TIMEOUT_MS);
  }

  // -- settings ---------------------------------------------------------------

  async fetchSettings(): Promise<JsonObject> {
    return asObject(await this.http.get("/settings")) ?? {};
  }

  async putSettings(settings: JsonObject): Promise<void> {
    await this.http.put("/settings", settings);
  }

  async semanticSearch(query: string, options?: { limit?: number; workspaceId?: string | null }): Promise<string[]> {
    const params: Record<string, string> = { q: query, limit: String(options?.limit ?? DEFAULT_SEARCH_LIMIT) };
    if (options?.workspaceId) {
      params.workspace_id = options.workspaceId;
    }
    const data = asArray(await this.http.get("/search", { query: params }));
    return data.map((hit) => str(asObject(hit)?.note_id)).filter((id) => id !== "");
  }

  async fetchCapabilities(): Promise<Capabilities> {
    const map = asObject(await this.http.get("/capabilities", { auth: "anonymous" })) ?? {};
    return {
      semanticSearch: map.semantic_search === true,
      audioTranscription: map.audio_transcription === true,
      imageOcr: map.image_ocr === true,
      // Absent on servers older than the reset feature.
      passwordReset: map.password_reset === true,
      // Null when the server offers no single sign-on, or predates it.
      ssoName: asObject(map.sso)?.name == null ? null : String(asObject(map.sso)?.name),
      // Absent on servers older than the switch, which always allowed it.
      passwordLogin: map.password_login !== false,
      // Likewise: older servers let anyone create an account.
      registration: map.registration !== false,
      serverVersion: map.server_version == null ? null : String(map.server_version),
    };
  }

  async fetchSearchStats(): Promise<SearchStats> {
    return parseSearchStats(await this.http.get("/search/stats"));
  }

  async reindexEmbeddings(): Promise<number> {
    return Math.trunc(num(asObject(await this.http.post("/search/reindex"))?.total));
  }

  async fetchReindexStatus(): Promise<ReindexStatus> {
    const map = asObject(await this.http.get("/search/reindex/status")) ?? {};
    return { running: map.running === true, done: Math.trunc(num(map.done)), total: Math.trunc(num(map.total)) };
  }

  async fetchManagedSettings(): Promise<Record<string, ManagedSetting>> {
    const map = asObject(await this.http.get("/managed-settings")) ?? {};
    const out: Record<string, ManagedSetting> = {};
    for (const [key, value] of Object.entries(map)) {
      if (asObject(value)) {
        out[key] = parseManagedSetting(value);
      }
    }
    return out;
  }

  async transcribeNote(noteId: string): Promise<void> {
    await this.http.post(`/notes/${noteId}/transcribe`);
  }

  async unfurl(url: string): Promise<LinkPreview | null> {
    try {
      const data = asObject(await this.http.get("/unfurl", { query: { url } }));
      return data ? parseLinkPreview(data) : null;
    } catch (error) {
      // Invalid/blocked URL (400) or auth/transient error: no preview.
      if (error instanceof ApiError) {
        return null;
      }
      throw error;
    }
  }

  async summarizeUrl(url: string, options: { noteId: string; length?: UrlSummaryLength; signal?: AbortSignal }): Promise<string> {
    const data = await this.http.request("POST", "/unfurl/summary", {
      body: { url, note_id: options.noteId, length: options.length ?? "short" },
      deadline: "ai",
      signal: options.signal,
    });
    return str(asObject(data)?.summary);
  }

  async cancelLinkSummaries(noteId: string): Promise<void> {
    await this.http.del(`/notes/${noteId}/link-summaries`);
  }

  // -- live sync and chat -----------------------------------------------------

  changeEvents(listener: () => void): Unsubscribe {
    return connectChangeEvents({
      url: () => this.http.webSocketUrl("/ws"),
      token: () => this.token,
      listener,
      factory: this.http.webSocketFactory,
    });
  }

  async testLlm(config: { baseUrl: string; apiKey: string; model: string }): Promise<ProbeResult> {
    const map = asObject(await this.http.post("/llm/test", { base_url: config.baseUrl, api_key: config.apiKey, model: config.model })) ?? {};
    return { ok: map.ok === true, error: typeof map.error === "string" ? map.error : null };
  }

  async testService(service: ServiceFeature, settings: Readonly<Record<string, string>>): Promise<ProbeResult> {
    const map = asObject(await this.http.post("/services/test", { service: SERVICE_WIRE[service], settings }, { deadline: "ai" })) ?? {};
    return { ok: map.ok === true, error: typeof map.error === "string" ? map.error : null };
  }

  async testNotify(config: Readonly<Record<string, string>>): Promise<ProbeResult> {
    const map = asObject(await this.http.post("/notify/test", config)) ?? {};
    return { ok: map.ok === true, error: typeof map.error === "string" ? map.error : null };
  }

  async confirmedEmails(): Promise<string[]> {
    const confirmed = asObject(await this.http.get("/notify/email"))?.confirmed;
    if (!Array.isArray(confirmed)) {
      throw new Error("unexpected answer");
    }
    return confirmed.map(String);
  }

  async sendEmailCode(email: string): Promise<void> {
    await this.http.post("/notify/email/code", { email });
  }

  async confirmEmail(email: string, code: string): Promise<void> {
    await this.http.post("/notify/email/confirm", { email, code });
  }

  chat(message: string, history: readonly ChatMessage[], options?: ChatTurnOptions): ChatStream {
    let url = "";
    try {
      url = this.http.webSocketUrl("/chat");
    } catch {
      url = "";
    }
    return openChatStream({
      url,
      token: this.token,
      factory: (u) => {
        if (!u) {
          throw new Error("invalid backend URL");
        }
        return this.http.webSocketFactory(u);
      },
      request: (token) => {
        const frame: Record<string, unknown> = {
          token,
          message,
          history: history.map((m) => ({ role: m.role, content: m.content })),
        };
        if (options?.workspaceId) {
          frame.workspace_id = options.workspaceId;
        }
        if (options?.collectionId) {
          frame.collection_id = options.collectionId;
        }
        if (options?.collectionOnly) {
          frame.collection_only = true;
        }
        if (options?.readOnly) {
          frame.read_only = true;
        }
        return frame;
      },
    });
  }
}
