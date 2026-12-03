"use client";

import { useState, type FormEvent } from "react";
import { ChevronRight, Link2, LogOut, Send, UserPlus, X } from "@/lib/theme/material-icons";

import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Separator } from "@/components/ui/separator";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { CrossFade } from "@/components/common/reveal";
import { IconButton } from "@/components/common/icon-button";
import { RowAlignedField, avatarTitleGap } from "@/components/common/row-aligned-field";
import { UserAvatar } from "@/components/common/user-avatar";
import { useT } from "@/lib/i18n";
import { ApiError } from "@/lib/api/errors";
import { isNoteOwnedBy, type UserRef } from "@/lib/models/note";
import { useAvatarUrl, useNote, useNotesController, useSession } from "@/lib/store";
import { PublicLinkDialog } from "./public-link-dialog";

// Collaborators of one note (`share_dialog.dart`). The owner adds and removes
// people by email; a collaborator sees the roster and may leave, which closes
// the note for them.

/** The roster's avatars, small enough to sit in a list row. */
const AVATAR_PX = 32;

function PersonRow({
  person,
  name,
  tone,
  subtitle,
  action,
}: {
  person: UserRef | null;
  name: string;
  tone: "accent" | "wash";
  subtitle?: string;
  action?: React.ReactNode;
}) {
  const src = useAvatarUrl(person?.id, person?.avatar);
  return (
    <li className="flex min-h-11 items-center rounded-md px-1">
      <UserAvatar name={name} src={src} size={AVATAR_PX} tone={tone} />
      <span className="min-w-0 flex-1" style={{ marginLeft: avatarTitleGap(AVATAR_PX) }}>
        <span className="block truncate text-sm text-on-surface">{name}</span>
        {subtitle ? <span className="block text-xs text-on-surface-variant">{subtitle}</span> : null}
      </span>
      {action}
    </li>
  );
}

export function ShareDialog({ noteId, open, onOpenChange }: { noteId: string; open: boolean; onOpenChange(open: boolean): void }) {
  const [linkOpen, setLinkOpen] = useState(false);
  return (
    <>
      <Dialog open={open} onOpenChange={onOpenChange}>
        <DialogContent>
          {open ? <ShareBody noteId={noteId} onClose={() => onOpenChange(false)} onPublicLink={() => setLinkOpen(true)} /> : null}
        </DialogContent>
      </Dialog>
      <PublicLinkDialog noteId={noteId} open={linkOpen} onOpenChange={setLinkOpen} />
    </>
  );
}

function ShareBody({ noteId, onClose, onPublicLink }: { noteId: string; onClose(): void; onPublicLink(): void }) {
  const t = useT();
  const store = useNotesController();
  const { userId: me } = useSession();
  const note = useNote(noteId);
  const [email, setEmail] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!note) {
    return (
      <>
        <DialogHeader>
          <DialogTitle>{t.collaborators}</DialogTitle>
          <DialogDescription>{t.noteGone}</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <Button variant="ghost" onClick={onClose}>
            {t.close}
          </Button>
        </DialogFooter>
      </>
    );
  }
  const isOwner = isNoteOwnedBy(note, me);

  const add = async (event?: FormEvent): Promise<void> => {
    event?.preventDefault();
    const address = email.trim();
    if (!address || busy) {
      return;
    }
    setBusy(true);
    setError(null);
    try {
      await store.addCollaborator(noteId, address);
      setEmail("");
    } catch (e) {
      setError(e instanceof ApiError ? e.serverMessage : t.serverUnreachableNow);
    } finally {
      setBusy(false);
    }
  };

  const remove = (person: UserRef): void => {
    const leaving = person.id === me;
    store.removeCollaborator(noteId, person.id);
    if (leaving) {
      onClose();
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{t.collaborators}</DialogTitle>
        <DialogDescription className="sr-only">{t.everyoneCanEdit}</DialogDescription>
      </DialogHeader>
      <ul className="-mx-1 flex flex-col gap-1">
        <PersonRow person={note.owner ?? null} name={note.owner?.name || t.you} tone="accent" subtitle={t.owner} />
        {note.collaborators.map((person) => {
          const self = person.id === me;
          const canAct = isOwner || self;
          return (
            <PersonRow
              key={person.id}
              person={person}
              tone={self ? "accent" : "wash"}
              name={self ? t.nameYou(person.name) : person.name}
              action={
                canAct ? (
                  <IconButton
                    size="sm"
                    label={self ? t.leaveNote : t.remove}
                    icon={self ? <LogOut /> : <X />}
                    onClick={() => remove(person)}
                  />
                ) : null
              }
            />
          );
        })}
      </ul>
      {isOwner ? (
        <>
          <form className="flex items-center gap-2" onSubmit={(e) => void add(e)}>
            <RowAlignedField
              icon={UserPlus}
              indent={4}
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder={t.addPeopleByEmail}
              aria-label={t.addPeopleByEmail}
              className="flex-1"
              disabled={busy}
            />
            <CrossFade stateKey={busy}>
              <IconButton type="submit" label={t.share} icon={busy ? <Spinner /> : <Send />} disabled={busy || email.trim() === ""} />
            </CrossFade>
          </form>
          <AnimatedFormError message={error} className="pt-0" />
          <Separator />
          <button
            type="button"
            onClick={onPublicLink}
            className="-mx-1 flex min-h-12 items-center gap-3 rounded-md px-2 text-left transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <Link2 aria-hidden className="size-5 text-on-surface-variant" />
            <span className="min-w-0 flex-1">
              <span className="block text-sm text-on-surface">{t.publicLink}</span>
              <span className="block text-xs text-on-surface-variant">{t.publicLinkHint}</span>
            </span>
            <ChevronRight aria-hidden className="size-4 text-on-surface-variant" />
          </button>
        </>
      ) : (
        <p className="text-xs text-on-surface-variant">{t.everyoneCanEdit}</p>
      )}
      <DialogFooter>
        <Button variant="ghost" onClick={onClose}>
          {t.done}
        </Button>
      </DialogFooter>
    </>
  );
}

function Spinner() {
  return <span aria-hidden className="size-4 animate-spin rounded-full border-2 border-on-surface-variant/30 border-t-primary" />;
}
