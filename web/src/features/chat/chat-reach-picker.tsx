"use client";

import { ChevronDown, Folder, Globe, Layers, type LucideIcon } from "@/lib/theme/material-icons";
import { CrossFade } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { useT, type Messages } from "@/lib/i18n";
import { closedToChat, newNotesPlace, placeName, reachesIn, type ChatPlaces, type ChatReach } from "./chat-reach";

const ICONS: Record<ChatReach, LucideIcon> = { collection: Folder, workspace: Layers, all: Globe };

function reachHint(reach: ChatReach, t: Messages): string {
  switch (reach) {
    case "collection":
      return t.chatThisCollection;
    case "workspace":
      return t.chatThisWorkspace;
    case "all":
      return t.chatAllWorkspacesHint;
  }
}

/**
 * Says which notes the next question is answered from, and changes it. It
 * sits on the message field, so the answer's source is in view while asking.
 */
export function ChatReachPicker({
  reach,
  places,
  readOnly,
  onChange,
}: {
  reach: ChatReach;
  places: ChatPlaces;
  readOnly: boolean;
  onChange(reach: ChatReach): void;
}) {
  const t = useT();
  const Icon = ICONS[reach];
  const closed = closedToChat(places.workspaces);
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button variant="ghost" size="xs" title={t.chatReadsHint} className="max-w-full text-on-surface-variant">
          <CrossFade stateKey={reach}>
            <Icon />
          </CrossFade>
          <span className="truncate">{t.chatReads(placeName(reach, places))}</span>
          <ChevronDown />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" side="top" className="max-w-80">
        <DropdownMenuLabel>{t.chatReadsTitle}</DropdownMenuLabel>
        <DropdownMenuRadioGroup value={reach} onValueChange={(value) => onChange(value as ChatReach)}>
          {reachesIn(places).map((option) => (
            <DropdownMenuRadioItem key={option} value={option}>
              <span className="flex min-w-0 flex-col py-1">
                <span className="truncate">{placeName(option, places)}</span>
                <span className="text-xs text-on-surface-variant">{reachHint(option, t)}</span>
                {option === "all" && closed.length > 0 ? <span className="text-xs text-on-surface-variant">{t.chatNotRead(closed.join(", "))}</span> : null}
              </span>
            </DropdownMenuRadioItem>
          ))}
        </DropdownMenuRadioGroup>
        {readOnly ? null : (
          <>
            <DropdownMenuSeparator />
            <p className="px-3 py-1.5 text-xs text-on-surface-variant">{t.chatNewNotesIn(newNotesPlace(reach, places))}</p>
          </>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
