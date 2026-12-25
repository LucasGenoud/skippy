"use client";

import { useState } from "react";
import { Bot, Copy, Eye, KeyRound, LoaderCircle, NotebookPen, Plus, RefreshCw, Shield, SlidersHorizontal, type LucideIcon } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade, Reveal } from "@/components/common/reveal";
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
import { L10n, useT } from "@/lib/i18n";
import { claudeCodeCommand, mcpUrl, TOKEN_SCOPES, type ApiToken, type CreatedApiToken, type TokenScope, type Workspace } from "@/lib/models";
import type { TokenAccess } from "@/lib/api/client";
import { formatDate, useApi, useSettings, useWorkspaces } from "@/lib/store";
import { copyText } from "@/lib/browser/files";
import { Field, FormDialog, FormSectionLabel } from "@/components/common/form-dialog";
import { SettingsRow } from "@/components/common/settings-rows";
import { Segmented } from "@/components/common/segmented";
import { useDialog } from "@/hooks/use-dialog";
import { CheckRow } from "../kit/check-row";
import { useRemote } from "../kit/use-remote";
import { DenseRow, RevocableList } from "../sharing/revocable-list";

const MAX_TOKEN_NAME_LENGTH = 80;

/** Past this many, a reach is counted rather than spelled out. */
const MAX_NAMED_WORKSPACES = 2;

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

/** "Home, Work", or "4 workspaces" ([nameOf] resolves an id). */
export function reachLabel(ids: readonly string[], nameOf: (id: string) => string | null): string {
  const t = L10n.current;
  return ids.length > MAX_NAMED_WORKSPACES ? t.tokenWorkspaceCount(ids.length) : ids.map((id) => nameOf(id) ?? t.tokenOneWorkspace).join(", ");
}

/**
 * "Read only · last used 3 Jul 2026", with "Only Home, Work · " between them
 * for a token limited to some workspaces ([workspaceName] resolves their ids).
 */
export function tokenMeta(token: ApiToken, format: (d: Date) => string, workspaceName: (id: string) => string | null = () => null): string {
  const t = L10n.current;
  const scope = TOKEN_SCOPES.find((s) => s.id === token.scope)?.label ?? token.scope;
  const reach = token.workspaceIds ? `${t.tokenOnly(reachLabel(token.workspaceIds, workspaceName))} · ` : "";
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

  async function create(name: string, scope: TokenScope, workspaceIds: readonly string[] | null) {
    let result: CreatedApiToken;
    setCreating(true);
    try {
      result = await api.createApiToken(name, scope, workspaceIds);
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

  async function changeAccess(token: ApiToken, access: TokenAccess) {
    setRevokingId(token.id);
    try {
      const updated = await api.updateApiToken(token.id, access);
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
        onCreate={(name, access) => void create(name, access.scope, access.workspaceIds)}
      />
      {scoping ? (
        <AccessDialog
          key={scoper.key}
          token={scoping}
          workspaces={workspaces}
          open={scoper.open}
          onOpenChange={scoper.onOpenChange}
          onSave={(access) => void changeAccess(scoping, access)}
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
  onCreate: (name: string, access: TokenAccess) => void;
}) {
  const t = useT();
  const [name, setName] = useState("");
  const [access, setAccess] = useState<TokenAccess>({ scope: "read", workspaceIds: null });
  const ready = name.trim() !== "" && reachesSomething(access);

  function submit() {
    if (!ready) {
      return;
    }
    onOpenChange(false);
    onCreate(name.trim(), access);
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
        <AccessFields access={access} workspaces={workspaces} onChange={setAccess} />
      </div>
    </FormDialog>
  );
}

/** A token limited to no workspace at all would be no use. */
const reachesSomething = (access: TokenAccess): boolean => access.workspaceIds === null || access.workspaceIds.length > 0;

/** What a token may do, and where. */
function AccessFields({ access, workspaces, onChange }: { access: TokenAccess; workspaces: readonly Workspace[]; onChange: (access: TokenAccess) => void }) {
  const t = useT();
  const { scope, workspaceIds } = access;
  const nameOf = (id: string) => workspaces.find((w) => w.id === id)?.name ?? null;
  const where = workspaceIds === null ? t.tokenEveryWorkspace : reachLabel(workspaceIds, nameOf);
  return (
    <>
      <div className="flex flex-col gap-2">
        <FormSectionLabel>{t.tokenWhatItMayDo}</FormSectionLabel>
        <Segmented
          label={t.tokenWhatItMayDo}
          value={scope}
          onChange={(next) => onChange({ ...access, scope: next })}
          options={TOKEN_SCOPES.map((s) => ({ value: s.id, label: s.label }))}
          className="w-full"
        />
      </div>
      {/* One workspace leaves nothing to choose, unless the token is already limited. */}
      {workspaces.length > 1 || workspaceIds !== null ? (
        <WorkspaceChecks chosen={workspaceIds} workspaces={workspaces} onChange={(next) => onChange({ ...access, workspaceIds: next })} />
      ) : null}
      <p className="-mt-2 text-xs text-on-surface-variant">{reachesSomething(access) ? scopeHint(scope, where) : t.tokenPickWorkspace}</p>
    </>
  );
}

/** "All workspaces", or any number of them picked one by one. */
function WorkspaceChecks({
  chosen,
  workspaces,
  onChange,
}: {
  /** Null for every workspace. */
  chosen: readonly string[] | null;
  workspaces: readonly Workspace[];
  onChange: (chosen: readonly string[] | null) => void;
}) {
  const t = useT();
  return (
    <div role="group" aria-label={t.tokenWhere} className="flex flex-col gap-1">
      <FormSectionLabel>{t.tokenWhere}</FormSectionLabel>
      <CheckRow title={t.allWorkspaces} subtitle={t.tokenAllWorkspacesHint} checked={chosen === null} onCheckedChange={(all) => onChange(all ? null : [])} />
      <Reveal>
        {chosen ? (
          <div className="flex flex-col gap-1">
            {workspaces.map((w) => (
              <CheckRow
                key={w.id}
                title={w.name}
                checked={chosen.includes(w.id)}
                onCheckedChange={(on) => onChange(on ? [...chosen, w.id] : chosen.filter((id) => id !== w.id))}
              />
            ))}
          </div>
        ) : null}
      </Reveal>
    </div>
  );
}

/** Changes what an existing token may do and where. Its secret stays. */
function AccessDialog({
  token,
  workspaces,
  open,
  onOpenChange,
  onSave,
}: {
  token: ApiToken;
  workspaces: readonly Workspace[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSave: (access: TokenAccess) => void;
}) {
  const t = useT();
  const [access, setAccess] = useState<TokenAccess>(() => ({
    scope: token.scope,
    // A workspace the account has since left cannot be granted again.
    workspaceIds: token.workspaceIds?.filter((id) => workspaces.some((w) => w.id === id)) ?? null,
  }));
  const ready = reachesSomething(access) && !sameAccess(access, token);

  function submit() {
    if (!ready) {
      return;
    }
    onOpenChange(false);
    onSave(access);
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
          <Button onClick={submit} disabled={!ready}>
            {t.save}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <AccessFields access={access} workspaces={workspaces} onChange={setAccess} />
      </div>
    </FormDialog>
  );
}

function sameAccess(a: TokenAccess, b: TokenAccess): boolean {
  const key = (ids: readonly string[] | null) => (ids === null ? null : [...ids].sort().join(" "));
  return a.scope === b.scope && key(a.workspaceIds) === key(b.workspaceIds);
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
