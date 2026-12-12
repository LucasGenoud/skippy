"use client";

import { useState } from "react";
import { Bot, Copy, Eye, KeyRound, LoaderCircle, NotebookPen, Plus, RefreshCw, Shield, SlidersHorizontal, type LucideIcon } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade } from "@/components/common/reveal";
import { showAppSnack } from "@/components/common/snack";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { L10n, useT } from "@/lib/i18n";
import { claudeCodeCommand, mcpUrl, TOKEN_SCOPES, type ApiToken, type CreatedApiToken, type TokenScope, type Workspace } from "@/lib/models";
import { formatDate, useApi, useSettings, useWorkspaces } from "@/lib/store";
import { copyText } from "@/lib/browser/files";
import { Field, FormDialog, FormSectionLabel } from "@/components/common/form-dialog";
import { SettingsRow } from "@/components/common/settings-rows";
import { Segmented } from "@/components/common/segmented";
import { useDialog } from "@/hooks/use-dialog";
import { useRemote } from "../kit/use-remote";
import { DenseRow, RevocableList } from "../sharing/revocable-list";

const MAX_TOKEN_NAME_LENGTH = 80;

/** The select value for "every workspace" (a Radix item cannot be empty). */
const EVERY_WORKSPACE = "*";

const SCOPE_ICONS: Record<TokenScope, LucideIcon> = { read: Eye, write: NotebookPen, manage: Shield };

/** What [scope] lets a token do, in [where] for a read-only one. */
function scopeHint(scope: TokenScope, where: string): string {
  const t = L10n.current;
  switch (scope) {
    case "read":
      return t.tokenReadHint(where);
    case "write":
      return t.tokenWriteHint;
    case "manage":
      return t.tokenManageHint;
  }
}

/**
 * "Read only · last used 3 Jul 2026", with "Only Home · " between them for a
 * token limited to one workspace ([workspaceName] resolves its id).
 */
export function tokenMeta(token: ApiToken, format: (d: Date) => string, workspaceName: (id: string) => string | null = () => null): string {
  const t = L10n.current;
  const scope = TOKEN_SCOPES.find((s) => s.id === token.scope)?.label ?? token.scope;
  const reach = token.workspaceId ? `${t.tokenOnly(workspaceName(token.workspaceId) ?? t.tokenOneWorkspace)} · ` : "";
  return `${scope} · ${reach}${token.lastUsedAt === null ? t.tokenNeverUsed : t.tokenLastUsed(format(token.lastUsedAt))}`;
}

/**
 * Personal access tokens, which let an AI assistant reach these notes over
 * MCP: created here, shown once, revocable here.
 */
export function AiAccessSection() {
  const t = useT();
  const api = useApi();
  const workspaces = useWorkspaces();
  const dateFormat = useSettings((s) => s.dateFormat);
  const { remote: load, reload: refresh, update } = useRemote<readonly ApiToken[]>(() => api.fetchApiTokens());
  const creator = useDialog();
  const [created, setCreated] = useState<CreatedApiToken | null>(null);
  const [createdOpen, setCreatedOpen] = useState(false);
  const [revoking, setRevoking] = useState<ApiToken | null>(null);
  const [revokeOpen, setRevokeOpen] = useState(false);
  const [creating, setCreating] = useState(false);
  const [revokingId, setRevokingId] = useState<string | null>(null);
  const scoper = useDialog();
  const [scoping, setScoping] = useState<ApiToken | null>(null);
  const workspaceName = (id: string) => workspaces.find((w) => w.id === id)?.name ?? null;

  async function create(name: string, scope: TokenScope, workspaceId: string | null) {
    let result: CreatedApiToken;
    setCreating(true);
    try {
      result = await api.createApiToken(name, scope, workspaceId ? { workspaceId } : {});
    } catch {
      showAppSnack(t.tokenCreateFailed, { kind: "danger" });
      return;
    } finally {
      setCreating(false);
    }
    update((tokens) => [...tokens, result.token]);
    setCreated(result);
    setCreatedOpen(true);
  }

  async function changeScope(token: ApiToken, scope: TokenScope) {
    setRevokingId(token.id);
    try {
      const updated = await api.updateApiTokenScope(token.id, scope);
      update((tokens) => tokens.map((other) => (other.id === updated.id ? updated : other)));
      showAppSnack(t.tokenUpdated, { icon: KeyRound });
    } catch {
      showAppSnack(t.tokenUpdateFailed, { kind: "danger" });
    } finally {
      setRevokingId(null);
    }
  }

  async function revoke(token: ApiToken) {
    setRevokingId(token.id);
    try {
      await api.deleteApiToken(token.id);
      update((tokens) => tokens.filter((other) => other.id !== token.id));
      showAppSnack(t.tokenRevoked, { icon: KeyRound });
    } catch {
      showAppSnack(t.tokenRevokeFailed, { kind: "danger" });
    } finally {
      setRevokingId(null);
    }
  }

  const tokens = load.state === "ready" ? load.value : [];
  const live = tokens.length;

  return (
    <div>
      <CrossFade stateKey={load.state} className="w-full">
        {load.state === "loading" ? (
          <SettingsRow icon={Bot} title={t.assistantAccess} subtitle={t.loading} />
        ) : load.state === "failed" ? (
          <SettingsRow
            icon={Bot}
            tone="destructive"
            title={t.assistantAccess}
            subtitle={t.serverUnreachableNow}
            trailing={<IconButton size="sm" label={t.tryAgain} icon={<RefreshCw />} onClick={() => void refresh()} />}
          />
        ) : (
          <SettingsRow
            icon={Bot}
            title={t.assistantAccess}
            subtitle={live === 0 ? t.assistantAccessHint : t.tokensLive(live)}
            trailing={
              <Button variant="ghost" size="sm" disabled={creating} onClick={() => creator.show(true)}>
                <CrossFade stateKey={creating}>{creating ? <LoaderCircle aria-hidden className="animate-spin" /> : <Plus aria-hidden />}</CrossFade>
                {t.tokenNew}
              </Button>
            }
          />
        )}
      </CrossFade>
      <RevocableList items={tokens} keyOf={(token) => token.id}>
        {(token) => {
          const ScopeIcon = SCOPE_ICONS[token.scope];
          return (
            <DenseRow
              icon={<ScopeIcon aria-hidden />}
              title={token.name}
              meta={tokenMeta(token, (d) => formatDate(d, dateFormat), workspaceName)}
              state={revokingId === token.id ? "pending" : "idle"}
              actions={
                <>
                  <IconButton
                    size="sm"
                    label={t.tokenChangeScope}
                    icon={<SlidersHorizontal />}
                    onClick={() => {
                      setScoping(token);
                      scoper.show(true);
                    }}
                  />
                  <IconButton
                    size="sm"
                    label={t.tokenRevoke}
                    icon={<KeyRound />}
                    onClick={() => {
                      setRevoking(token);
                      setRevokeOpen(true);
                    }}
                  />
                </>
              }
            />
          );
        }}
      </RevocableList>
      <NewTokenDialog
        key={creator.key}
        workspaces={workspaces}
        open={creator.open}
        onOpenChange={creator.onOpenChange}
        onCreate={(name, scope, workspaceId) => void create(name, scope, workspaceId)}
      />
      {scoping ? (
        <ScopeDialog
          key={scoper.key}
          token={scoping}
          where={scoping.workspaceId ? (workspaceName(scoping.workspaceId) ?? t.tokenOneWorkspace) : t.tokenEveryWorkspace}
          open={scoper.open}
          onOpenChange={scoper.onOpenChange}
          onSave={(scope) => void changeScope(scoping, scope)}
        />
      ) : null}
      {created ? <TokenCreatedDialog created={created} baseUrl={api.baseUrl} open={createdOpen} onOpenChange={setCreatedOpen} /> : null}
      <AlertDialog open={revokeOpen} onOpenChange={setRevokeOpen}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>{t.tokenRevokeTitle(revoking?.name ?? "")}</AlertDialogTitle>
            <AlertDialogDescription>{t.tokenRevokeBody}</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
            <AlertDialogAction onClick={() => revoking && void revoke(revoking)}>{t.revoke}</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}

/** Names a token and picks what it may do, and where. */
function NewTokenDialog({
  workspaces,
  open,
  onOpenChange,
  onCreate,
}: {
  workspaces: readonly Workspace[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onCreate: (name: string, scope: TokenScope, workspaceId: string | null) => void;
}) {
  const t = useT();
  const [name, setName] = useState("");
  const [scope, setScope] = useState<TokenScope>("read");
  // The one workspace it reaches; null for all of them.
  const [workspaceId, setWorkspaceId] = useState<string | null>(null);
  const ready = name.trim() !== "";
  const where = workspaces.find((w) => w.id === workspaceId)?.name ?? t.tokenEveryWorkspace;

  function submit() {
    if (!ready) {
      return;
    }
    onOpenChange(false);
    onCreate(name.trim(), scope, workspaceId);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.tokenNewTitle}
      onSubmit={submit}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button onClick={submit} disabled={!ready}>
            {t.create}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Field label={t.paletteName} htmlFor="token-name" helper={`${name.length}/${MAX_TOKEN_NAME_LENGTH}`}>
          <Input
            id="token-name"
            autoFocus
            maxLength={MAX_TOKEN_NAME_LENGTH}
            placeholder={t.tokenNameExample}
            value={name}
            onChange={(e) => setName(e.target.value)}
          />
        </Field>
        <ScopePicker scope={scope} onChange={setScope} />
        {/* One workspace leaves nothing to choose. */}
        {workspaces.length > 1 ? (
          <Field label={t.tokenWhere} htmlFor="token-workspace">
            <Select value={workspaceId ?? EVERY_WORKSPACE} onValueChange={(v) => setWorkspaceId(v === EVERY_WORKSPACE ? null : v)}>
              <SelectTrigger id="token-workspace" className="w-full">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value={EVERY_WORKSPACE}>{t.allWorkspaces}</SelectItem>
                {workspaces.map((w) => (
                  <SelectItem key={w.id} value={w.id}>
                    {w.name}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </Field>
        ) : null}
        <p className="-mt-2 text-xs text-on-surface-variant">{scopeHint(scope, where)}</p>
      </div>
    </FormDialog>
  );
}

function ScopePicker({ scope, onChange }: { scope: TokenScope; onChange: (scope: TokenScope) => void }) {
  const t = useT();
  return (
    <div className="flex flex-col gap-2">
      <FormSectionLabel>{t.tokenWhatItMayDo}</FormSectionLabel>
      <Segmented
        label={t.tokenWhatItMayDo}
        value={scope}
        onChange={onChange}
        options={TOKEN_SCOPES.map((s) => ({ value: s.id, label: s.label }))}
        className="w-full"
      />
    </div>
  );
}

/** Changes what an existing token may do. Its secret and reach stay. */
function ScopeDialog({
  token,
  where,
  open,
  onOpenChange,
  onSave,
}: {
  token: ApiToken;
  where: string;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSave: (scope: TokenScope) => void;
}) {
  const t = useT();
  const [scope, setScope] = useState<TokenScope>(token.scope);
  const changed = scope !== token.scope;

  function submit() {
    if (!changed) {
      return;
    }
    onOpenChange(false);
    onSave(scope);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={token.name}
      onSubmit={submit}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button onClick={submit} disabled={!changed}>
            {t.save}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <ScopePicker scope={scope} onChange={setScope} />
        <p className="-mt-2 text-xs text-on-surface-variant">{scopeHint(scope, where)}</p>
      </div>
    </FormDialog>
  );
}

/** The secret, shown this once, with what to paste where. Only Done closes it. */
function TokenCreatedDialog({
  created,
  baseUrl,
  open,
  onOpenChange,
}: {
  created: CreatedApiToken;
  baseUrl: string;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}) {
  const t = useT();
  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        showCloseButton={false}
        onInteractOutside={(e) => e.preventDefault()}
        onEscapeKeyDown={(e) => e.preventDefault()}
        className="sm:max-w-[520px]"
      >
        <DialogHeader>
          <DialogTitle>{t.tokenCreated}</DialogTitle>
          <DialogDescription className="text-error">{t.tokenCopyNow}</DialogDescription>
        </DialogHeader>
        <div className="flex min-w-0 flex-col gap-3">
          <CopyField label={t.token} value={created.secret} />
          <CopyField label={t.llmServerUrl} value={mcpUrl(baseUrl)} />
          <CopyField label="Claude Code" value={claudeCodeCommand(baseUrl, created.secret)} />
          <p className="text-xs text-on-surface-variant">{t.tokenOtherClients}</p>
        </div>
        <DialogFooter>
          <Button onClick={() => onOpenChange(false)}>{t.done}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function CopyField({ label, value }: { label: string; value: string }) {
  const t = useT();
  return (
    <div className="flex flex-col gap-1">
      <FormSectionLabel>{label}</FormSectionLabel>
      <div className="flex items-start gap-2 rounded-md bg-code-fill px-3 py-2">
        <code className="min-w-0 flex-1 font-mono text-xs break-all select-all">{value}</code>
        <IconButton
          size="sm"
          label={t.copyThing(label.toLowerCase())}
          icon={<Copy />}
          className="-my-1 -mr-2"
          onClick={() => {
            void copyText(value).then((ok) => (ok ? showAppSnack(t.thingCopied(label), { icon: Copy }) : showAppSnack(t.copyFailed, { kind: "danger" })));
          }}
        />
      </div>
    </div>
  );
}
