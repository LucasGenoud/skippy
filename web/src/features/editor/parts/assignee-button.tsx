"use client";

import { useState } from "react";
import { IconButton } from "@/components/common/icon-button";
import { AssigneeAvatar, AssigneeChoices, AssigneeSurface } from "@/features/notes/assignee";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { useMediaQuery, WIDE_QUERY } from "@/hooks/use-media-query";
import { useT } from "@/lib/i18n";
import type { UserRef } from "@/lib/models/note";
import { UserCircle } from "@/lib/theme/material-icons";

/** Who has the open note, and the way to change it: a popover, or a sheet on a phone. */
export function AssigneeButton({ noteId, person }: { noteId: string; person: UserRef | null }) {
  const t = useT();
  const wide = useMediaQuery(WIDE_QUERY);
  const [open, setOpen] = useState(false);
  const face = <AssigneeAvatar person={person} empty={<UserCircle />} />;
  const label = person ? t.assignedTo(person.name) : t.assign;

  if (!wide) {
    return (
      <>
        <IconButton label={label} icon={face} onClick={() => setOpen(true)} />
        <AssigneeSurface noteIds={[noteId]} open={open} onOpenChange={setOpen} />
      </>
    );
  }
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <IconButton label={label} icon={face} />
      </PopoverTrigger>
      <PopoverContent align="end" aria-label={t.assignTo} className="w-72 px-1.5 pt-0 pb-1.5">
        <p className="px-2 pt-3 pb-1 text-base font-semibold">{t.assignTo}</p>
        <AssigneeChoices noteIds={[noteId]} onDone={() => setOpen(false)} />
      </PopoverContent>
    </Popover>
  );
}
