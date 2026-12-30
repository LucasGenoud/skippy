"use client";

import { cn } from "cn";
import { useState } from "react";
import { BellPlus, CirclePlus, Image as ImageIcon, Palette, Paperclip, Redo2, Tag, Undo2 } from "@/lib/theme/material-icons";

import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { TooltipProvider } from "@/components/ui/tooltip";
import { BackgroundPicker } from "@/components/common/color-picker";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { REMINDER_POPOVER_CLASS, ReminderPicker, type PlaceOptions, type ReminderValue } from "@/components/common/reminder-picker";
import { useT } from "@/lib/i18n";
import type { NotePattern, NotePurpose } from "@/lib/models/note";
import type { Brightness } from "@/lib/theme/accent";
import type { PaletteEntry } from "@/lib/theme/palette";
import { useAfterFrames } from "../lib/deferred";
import { useMinWidth } from "@/hooks/use-media-query";
import { NoteLabelPicker } from "../label-picker";
import { firstWeekday, useSettings } from "@/lib/store";

// The editor's bottom strip (`editor_bottom_bar.dart`): what goes into the
// note on the left, the edited stamp in the middle, undo and redo on the
// right. Below 360px the two insert actions fold into one. Built two frames
// after the editor opens (`DeferredBuild(frames: 2)`), over a placeholder of
// its own height, so the morph's first frames stay light.

interface BottomBarProps {
  noteId: string;
  trashed: boolean;
  /** A template offers no reminder and no files, so it shows neither. */
  purpose: NotePurpose;
  wide: boolean;
  editedStamp: string;
  color: string;
  pattern: NotePattern;
  brightness: Brightness;
  palette: readonly PaletteEntry[];
  onColor(key: string): void;
  onPattern(pattern: NotePattern): void;
  reminder: ReminderValue | null;
  use24h: boolean;
  onReminder(value: ReminderValue | null): void;
  placeOptions: PlaceOptions;
  onImage: (() => void) | null;
  onAttach: (() => void) | null;
  onUndo: (() => void) | null;
  onRedo: (() => void) | null;
}

/** The bar's height (`h-12`), which its placeholder keeps. */
const BAR = "flex h-12 shrink-0 items-center gap-0.5 px-3 pb-1";

export function BottomBar(props: BottomBarProps) {
  const built = useAfterFrames(2);
  if (!built) {
    return <div aria-hidden className={BAR} />;
  }
  return <Bar {...props} />;
}

/** Below this width the bar folds its secondary actions away. */
const ROOMY_BAR_MIN_WIDTH = 360;

function Bar(props: BottomBarProps) {
  const t = useT();
  const weekStart = useSettings(firstWeekday);
  const [reminderOpen, setReminderOpen] = useState(false);
  const veryNarrow = !useMinWidth(ROOMY_BAR_MIN_WIDTH);
  const live = !props.trashed;
  return (
    <TooltipProvider>
      <div className={cn(BAR, "animate-in fade-in-0 duration-150")}>
        <Popover>
          <PopoverTrigger asChild>
            <IconButton label={t.noteColor} icon={<Palette />} side="top" disabled={!live} />
          </PopoverTrigger>
          <PopoverContent side="top" align="start" className="w-[min(380px,calc(100vw-2rem))]">
            <BackgroundPicker
              color={props.color}
              onColorChange={props.onColor}
              pattern={props.pattern}
              onPatternChange={(p) => props.onPattern(p as NotePattern)}
              brightness={props.brightness}
              palette={props.palette}
              title={t.noteBackground}
            />
          </PopoverContent>
        </Popover>
        {live ? (
          <NoteLabelPicker noteIds={[props.noteId]}>
            <IconButton label={t.labels} icon={<Tag />} side="top" />
          </NoteLabelPicker>
        ) : (
          <IconButton label={t.labels} icon={<Tag />} side="top" disabled />
        )}
        {props.purpose === "note" ? (
          <>
            <Popover open={reminderOpen} onOpenChange={setReminderOpen}>
              <PopoverTrigger asChild>
                <IconButton label={t.remindMe} icon={<BellPlus />} side="top" disabled={!live} />
              </PopoverTrigger>
              <PopoverContent side="top" align="start" className={REMINDER_POPOVER_CLASS}>
                <ReminderPicker
                  title={t.setReminder}
                  value={props.reminder}
                  use24h={props.use24h}
                  weekStartsOn={weekStart}
                  {...props.placeOptions}
                  onChange={(value) => {
                    props.onReminder(value);
                    setReminderOpen(false);
                  }}
                  onPlace={(choice) => {
                    props.placeOptions.onPlace(choice);
                    setReminderOpen(false);
                  }}
                />
              </PopoverContent>
            </Popover>
            {veryNarrow ? (
              <DropdownMenu>
                <DropdownMenuTrigger asChild>
                  <IconButton label={t.addToNote} icon={<CirclePlus />} side="top" disabled={!props.onImage && !props.onAttach} />
                </DropdownMenuTrigger>
                <DropdownMenuContent side="top" align="start">
                  <DropdownMenuItem disabled={!props.onImage} onSelect={() => props.onImage?.()}>
                    <ImageIcon />
                    <MenuLabel label={t.addImage} />
                  </DropdownMenuItem>
                  <DropdownMenuItem disabled={!props.onAttach} onSelect={() => props.onAttach?.()}>
                    <Paperclip />
                    <MenuLabel label={t.attachFile} />
                  </DropdownMenuItem>
                </DropdownMenuContent>
              </DropdownMenu>
            ) : (
              <>
                <IconButton label={t.addImage} icon={<ImageIcon />} side="top" disabled={!props.onImage} onClick={() => props.onImage?.()} />
                <IconButton label={t.attachFile} icon={<Paperclip />} side="top" disabled={!props.onAttach} onClick={() => props.onAttach?.()} />
              </>
            )}
          </>
        ) : null}
        {/* The whole middle band, so the stamp is not cut down to "Edit…". */}
        <div className="flex min-w-0 flex-1 items-center justify-center px-2">
          {props.wide ? <span className="min-w-0 truncate text-xs text-on-surface-variant">{props.editedStamp}</span> : null}
        </div>
        <IconButton label={t.undo} icon={<Undo2 />} side="top" disabled={!props.onUndo} onClick={() => props.onUndo?.()} />
        <IconButton label={t.redo} icon={<Redo2 />} side="top" disabled={!props.onRedo} onClick={() => props.onRedo?.()} />
      </div>
    </TooltipProvider>
  );
}
