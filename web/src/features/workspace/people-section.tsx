"use client";

import { useState } from "react";
import { LoaderCircle, LogOut, Send, UserPlus, X } from "@/lib/theme/material-icons";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { UserAvatar } from "@/components/common/user-avatar";
import { IconButton } from "@/components/common/icon-button";
import { Input } from "@/components/ui/input";
import { ApiError } from "@/lib/api/errors";
import { useT } from "@/lib/i18n";
import type { Workspace } from "@/lib/models";
import { closeTo } from "@/lib/router";
import { useAuth, useAvatarUrl, useNotesController } from "@/lib/store";
import { Hint } from "@/components/common/settings-rows";
import { RevocableList } from "@/features/settings/sharing/revocable-list";

/** A workspace's or person's first character, for the avatar that stands in for them. */
export function initialOf(name: string): string {
  const first = Array.from(name.trim())[0];
  return first ? first.toUpperCase() : "?";
}

/** People's avatars on the roster: Flutter's 16 px radius. */
const AVATAR_SIZE = 32;

/**
 * One person on the roster, with their picture when they have one;
 * [initialFrom] is whose initial stands in when [name] is a label like "You".
 */
function Person({
  userId,
  avatar,
  name,
  initialFrom = name,
  role,
  tone,
  action,
}: {
  userId: string | null;
  avatar: number | null | undefined;
  name: string;
  initialFrom?: string;
  role: string;
  tone: "owner" | "member";
  action?: React.ReactNode;
}) {
  const src = useAvatarUrl(userId, avatar);
  return (
    <div className="flex min-h-14 items-center gap-4 rounded-md px-3 py-2">
      <UserAvatar name={initialFrom} src={src} size={AVATAR_SIZE} tone={tone === "owner" ? "accent" : "wash"} fallback={initialOf(initialFrom)} />
      <span className="flex min-w-0 flex-1 flex-col">
        <span className="truncate text-sm text-on-surface">{name}</span>
        <span className="text-xs text-on-surface-variant">{role}</span>
      </span>
      {action}
    </div>
  );
}

/** The owner, the members, and (for the owner) an invite field. */
export function PeopleSection({ workspace, isOwner }: { workspace: Workspace; isOwner: boolean }) {
  const t = useT();
  const notes = useNotesController();
  const me = notes.currentUserId;
  const myName = useAuth((s) => s.user?.name ?? "");
  const [email, setEmail] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function invite() {
    const trimmed = email.trim();
    if (!trimmed || busy) {
      return;
    }
    setBusy(true);
    setError(null);
    try {
      await notes.addWorkspaceMember(workspace.id, trimmed);
      setEmail("");
    } catch (e) {
      setError(e instanceof ApiError ? e.serverMessage : t.serverUnreachableNow);
    } finally {
      setBusy(false);
    }
  }

  function remove(userId: string) {
    notes.removeWorkspaceMember(workspace.id, userId);
    // Leaving takes the workspace away, and this page with it.
    if (userId === me) {
      closeTo({ name: "home" });
    }
  }

  return (
    <>
      <Person
        userId={workspace.owner?.id ?? null}
        avatar={workspace.owner?.avatar}
        name={isOwner ? t.you : workspace.owner?.name || t.owner}
        initialFrom={isOwner ? myName : undefined}
        role={t.owner}
        tone="owner"
      />
      <RevocableList items={workspace.members} keyOf={(m) => m.id}>
        {(member) => {
          const self = member.id === me;
          return (
            <Person
              userId={member.id}
              avatar={member.avatar}
              name={self ? t.nameYou(member.name) : member.name}
              role={t.member}
              tone="member"
              action={
                isOwner || self ? (
                  <IconButton
                    size="sm"
                    label={self ? t.leaveWorkspace : t.removeThing(member.name)}
                    icon={self ? <LogOut /> : <X />}
                    onClick={() => remove(member.id)}
                  />
                ) : undefined
              }
            />
          );
        }}
      </RevocableList>
      {isOwner ? (
        <div className="px-3 pt-2">
          <form
            className="flex items-center gap-2"
            onSubmit={(e) => {
              e.preventDefault();
              void invite();
            }}
          >
            <div className="relative flex-1">
              <UserPlus aria-hidden className="pointer-events-none absolute top-2.5 left-3 size-4 text-on-surface-variant" />
              <Input
                type="email"
                aria-label={t.inviteByEmail}
                placeholder={t.inviteByEmail}
                className="pl-9"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
              />
            </div>
            {busy ? (
              <span className="inline-flex size-9 items-center justify-center">
                <LoaderCircle aria-label={t.invite} className="size-5 animate-spin text-on-surface-variant" />
              </span>
            ) : (
              <IconButton type="submit" label={t.invite} icon={<Send />} />
            )}
          </form>
          <AnimatedFormError message={error} className="pt-2" />
        </div>
      ) : null}
      <Hint className="pt-3">{isOwner ? t.membersHint : t.membersHintNotOwner}</Hint>
    </>
  );
}
