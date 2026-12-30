"use client";

import { memo, useState } from "react";
import { Archive, ArchiveArrowUp, BellPlus, BellRing, CircleAlert, FilePlus2, ImagePlus, Palette, Tag } from "@/lib/theme/material-icons";

import { BackgroundPicker } from "@/components/common/color-picker";
import { IconButton } from "@/components/common/icon-button";
import { REMINDER_POPOVER_CLASS, ReminderPicker } from "@/components/common/reminder-picker";
import { showAppSnack } from "@/components/common/snack";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { TooltipProvider } from "@/components/ui/tooltip";
import { NoteLabelPicker } from "@/features/editor/label-picker";
import { useT } from "@/lib/i18n";
import { hasReminder, isNoteEmpty, type Note } from "@/lib/models/note";
import { setNotePlaceReminder, setNoteTimeReminder } from "@/features/reminders/reminder-editing";
import { firstWeekday, useNotesController, usePlaceReminder, useSettings, useSettingsController } from "@/lib/store";
import type { NotePatternId } from "@/lib/theme/patterns";

import { filesWithinLimit, openFromTemplate, toggleArchive, uploadFiles } from "../note-actions";
import { NoteActionsMenu } from "../menu/note-actions-menu";
import { pickFiles } from "@/lib/browser/files";
import { useBrightness } from "@/lib/theme/use-brightness";

/**
 * The pointer-only row along a card's footer (`note_card/actions.dart`):
 * what you put into the note (colour, labels, reminder, image), then
 * archive and the note menu for what you do to it. The card reserves
 * its slot at all times, so revealing it never moves anything.
 */
export const CardActions = memo(function CardActions({
  note,
  placement,
  onOverlayChange,
}: {
  note: Note;
  placement: "board" | "collection";
  onOverlayChange: (open: boolean) => void;
}) {
  const t = useT();
  const notes = useNotesController();
  const palette = useSettings((s) => s.palette);
  const use24h = useSettings((s) => s.use24hTime);
  const settings = useSettingsController();
  const places = useSettings((s) => s.savedLocations);
  const weekStart = useSettings(firstWeekday);
  const { reminder: place } = usePlaceReminder(note.id);
  const brightness = useBrightness();
  const [colorOpen, setColorOpen] = useState(false);
  const [reminderOpen, setReminderOpen] = useState(false);
  const reminder = hasReminder(note) || place !== null;

  const overlay = (setter: (open: boolean) => void) => (open: boolean) => {
    setter(open);
    onOverlayChange(open);
  };

  const addImage = async (): Promise<void> => {
    const picked = filesWithinLimit(await pickFiles({ accept: "image/*" }));
    if (picked.length === 0) {
      return;
    }
    try {
      await uploadFiles(notes, note.id, picked);
    } catch {
      showAppSnack(t.uploadImageFailed, { icon: CircleAlert, kind: "danger" });
    }
  };

  const stop = (event: { stopPropagation(): void }): void => event.stopPropagation();

  return (
    <TooltipProvider>
      <div
        className="flex h-full items-center justify-evenly border-t border-outline-variant/55 pt-1.5"
        onClick={stop}
        onPointerDown={stop}
        onMouseDown={stop}
        onTouchStart={stop}
      >
        <Popover open={colorOpen} onOpenChange={overlay(setColorOpen)}>
          <PopoverTrigger asChild>
            <IconButton label={t.noteColor} size="sm" icon={<Palette />} />
          </PopoverTrigger>
          <PopoverContent className="w-[332px]" onClick={stop}>
            <BackgroundPicker
              color={note.color}
              onColorChange={(key) => notes.setColor(note.id, key)}
              pattern={note.pattern as NotePatternId}
              onPatternChange={(pattern) => notes.setPattern(note.id, pattern)}
              brightness={brightness}
              palette={palette}
              title={t.noteBackground}
            />
          </PopoverContent>
        </Popover>
        <NoteLabelPicker noteIds={[note.id]}>
          <IconButton label={t.addLabel} size="sm" icon={<Tag />} />
        </NoteLabelPicker>
        {note.isTemplate ? (
          <IconButton label={t.useTemplate} size="sm" icon={<FilePlus2 />} disabled={isNoteEmpty(note)} onClick={() => openFromTemplate(notes, note.id)} />
        ) : (
          <>
            <Popover open={reminderOpen} onOpenChange={overlay(setReminderOpen)}>
              <PopoverTrigger asChild>
                <IconButton label={reminder ? t.editReminder : t.addReminder} size="sm" icon={reminder ? <BellRing /> : <BellPlus />} />
              </PopoverTrigger>
              <PopoverContent className={REMINDER_POPOVER_CLASS} onClick={stop}>
                <ReminderPicker
                  title={t.setReminder}
                  value={note.reminderAt ? { at: note.reminderAt, repeat: note.reminderRepeat ?? undefined } : null}
                  use24h={use24h}
                  weekStartsOn={weekStart}
                  places={places}
                  place={place}
                  onChange={(value) => {
                    setNoteTimeReminder(notes, settings, note.id, value);
                    overlay(setReminderOpen)(false);
                  }}
                  onPlace={(choice) => {
                    setNotePlaceReminder(notes, settings, note.id, choice);
                    overlay(setReminderOpen)(false);
                  }}
                />
              </PopoverContent>
            </Popover>
            <IconButton label={t.addImage} size="sm" icon={<ImagePlus />} onClick={() => void addImage()} />
            {/* Compose on the left; archive, then the menu, manage. */}
            <span aria-hidden className="h-4 w-px bg-outline-variant" />
            <IconButton
              label={note.archived ? t.unarchiveNote : t.archiveNote}
              size="sm"
              icon={note.archived ? <ArchiveArrowUp /> : <Archive />}
              onClick={() => toggleArchive(notes, notes.noteById(note.id) ?? note)}
            />
          </>
        )}
        <NoteActionsMenu noteId={note.id} placement={placement} onOpenChange={onOverlayChange} />
      </div>
    </TooltipProvider>
  );
});
