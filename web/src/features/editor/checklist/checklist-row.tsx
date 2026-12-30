"use client";

import { memo, useEffect, useRef, useState, type CSSProperties, type KeyboardEvent, type ReactNode } from "react";
import { AlarmClock, AlarmClockCheck, GripVertical, History, Plus, X } from "@/lib/theme/material-icons";
import { motion, useAnimate, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { Checkbox } from "@/components/ui/checkbox";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { IconButton } from "@/components/common/icon-button";
import { ReminderChip } from "@/components/common/reminder-chip";
import { PlaysOnMount } from "@/components/common/plays-on-mount";
import { REMINDER_POPOVER_CLASS, ReminderPicker, type ReminderValue } from "@/components/common/reminder-picker";
import type { ChecklistItem, ItemReminder } from "@/lib/models/note";
import { DURATION, EASE, flourish } from "@/lib/theme/motion";
import { useT } from "@/lib/i18n";
import { GrowingTextarea, syncGrow } from "../parts/growing-textarea";
import { INDENT_STEP } from "./checklist-view";
import { firstWeekday, reminderLabel, useSettings } from "@/lib/store";

// One checklist row and the composer that writes the next one
// (`animated_checklist.dart`, `checklist_row_input.dart`). The text field is
// uncontrolled: the browser owns it while it has focus, and an edit from
// elsewhere (undo, another device) lands only once the caret has left, so a
// keyboard that deletes and retypes a word is never overwritten mid-burst.

/** Everything a row does goes through the list, via one stable object. */
export interface RowActions {
  toggle(item: ChecklistItem): void;
  text(item: ChecklistItem, value: string): void;
  key(item: ChecklistItem, event: KeyboardEvent<HTMLTextAreaElement>, value: string): boolean;
  remove(item: ChecklistItem): void;
  focus(itemId: string | null): void;
  register(itemId: string, element: HTMLTextAreaElement): () => void;
  setReminder(item: ChecklistItem, value: ReminderValue | null): void;
  pick(rowId: string, suggestion: string): void;
  /** The row's text as the store holds it now (props can lag a throttle behind). */
  latest(itemId: string): string | null;
}

const CONTROL_FADE =
  "transition-opacity duration-150 ease-standard opacity-0 group-hover/row:opacity-100 group-focus-within/row:opacity-100 [@media(hover:none)]:opacity-100";

/** Keeps a row's field as tall as its wrapped text, without measuring it. */
export const fitHeight = syncGrow;

export function Suggestions({
  suggestions,
  query,
  active,
  onPick,
}: {
  suggestions: readonly string[];
  query: string;
  active: number;
  onPick(text: string): void;
}) {
  const t = useT();
  const q = query.trim().toLowerCase();
  return (
    <ul
      role="listbox"
      aria-label={t.suggestions}
      className="absolute top-full left-14 z-30 max-h-72 w-[min(300px,calc(100%-3.5rem))] overflow-y-auto rounded-lg border border-outline-variant bg-popover py-1 shadow-popover animate-in fade-in-0 zoom-in-95 duration-150"
    >
      {suggestions.map((text, i) => {
        const at = q ? text.toLowerCase().indexOf(q) : -1;
        return (
          <li key={text}>
            <button
              type="button"
              role="option"
              aria-selected={i === active}
              onPointerDown={(e) => e.preventDefault()}
              onClick={() => onPick(text)}
              className={cn(
                "flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-on-surface transition-colors duration-150 ease-standard",
                i === active ? "bg-hover" : "hover:bg-hover active:bg-pressed",
              )}
            >
              <History aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
              <span className="truncate">
                {at < 0 ? (
                  text
                ) : (
                  <>
                    {text.slice(0, at)}
                    <b className="font-bold">{text.slice(at, at + q.length)}</b>
                    {text.slice(at + q.length)}
                  </>
                )}
              </span>
            </button>
          </li>
        );
      })}
    </ul>
  );
}

/** Confetti dots a tick throws off (`PopCheckbox._spawnParticles`). */
const CONFETTI_COUNT = 10;
/** The pop's peak scale, reached 30% in. */
const POP_PEAK = 1.6;
const POP_PEAK_AT = 0.3;

interface Confetti {
  readonly x: number;
  readonly y: number;
  readonly size: number;
  readonly tone: "primary" | "tertiary";
}

function spawnConfetti(): Confetti[] {
  return Array.from({ length: CONFETTI_COUNT }, (_, i) => {
    // Evenly fanned around the box, with a little jitter so no two bursts match.
    const angle = (i / CONFETTI_COUNT) * 2 * Math.PI + Math.random() * 0.6;
    const distance = 14 + Math.random() * 10;
    return { x: Math.cos(angle) * distance, y: Math.sin(angle) * distance, size: 3 + Math.random() * 3, tone: i % 2 === 0 ? "primary" : "tertiary" };
  });
}

/**
 * The checkbox (`pop_checkbox.dart`): a tap balloons it to 1.6x and lets it
 * settle back elastically over SLOW, and ticking (not unticking) throws ten
 * dots out from behind it that race out and fade. Pure decoration, so
 * reduced motion drops it.
 */
export function PopCheckbox({ checked, disabled, onToggle, label }: { checked: boolean; disabled?: boolean; onToggle(): void; label: string }) {
  const [scope, animate] = useAnimate<HTMLSpanElement>();
  const reduced = useReducedMotion();
  const [burst, setBurst] = useState<{ key: number; dots: Confetti[] } | null>(null);
  return (
    <span className="relative inline-flex size-6 items-center justify-center">
      {burst ? (
        <PlaysOnMount key={burst.key}>
          <span aria-hidden className="pointer-events-none absolute inset-0">
            {burst.dots.map((dot, i) => (
              <motion.span
                key={i}
                className={cn("absolute top-1/2 left-1/2 rounded-full", dot.tone === "primary" ? "bg-primary" : "bg-tertiary")}
                style={{ width: dot.size, height: dot.size, marginLeft: -dot.size / 2, marginTop: -dot.size / 2 }}
                initial={{ x: 0, y: 0, opacity: 1, scale: 1 }}
                animate={{ x: dot.x, y: dot.y, opacity: 0, scale: 0.6 }}
                transition={{
                  duration: DURATION.slow / MS,
                  x: { duration: DURATION.slow / MS, ease: [...EASE.standard] },
                  y: { duration: DURATION.slow / MS, ease: [...EASE.standard] },
                  opacity: { duration: DURATION.slow / MS, ease: [...EASE.accelerate] },
                }}
                onAnimationComplete={i === 0 ? () => setBurst((b) => (b?.dots === burst.dots ? null : b)) : undefined}
              />
            ))}
          </span>
        </PlaysOnMount>
      ) : null}
      <span ref={scope} className="inline-flex">
        <Checkbox
          className="border-2"
          checked={checked}
          disabled={disabled}
          aria-label={label}
          onCheckedChange={() => {
            if (!reduced && scope.current) {
              void animate(
                scope.current,
                { scale: [1, POP_PEAK, 1] },
                { duration: DURATION.slow / MS, times: [0, POP_PEAK_AT, 1], ease: [[...EASE.standard], flourish] },
              );
              if (!checked) {
                setBurst((b) => ({ key: (b?.key ?? 0) + 1, dots: spawnConfetti() }));
              }
            }
            onToggle();
          }}
        />
      </span>
    </span>
  );
}

const MS = 1000;

function ReminderButton({
  reminder,
  use24h,
  onChange,
  children,
}: {
  reminder: ItemReminder | undefined;
  use24h: boolean;
  onChange(value: ReminderValue | null): void;
  children: ReactNode;
}) {
  const t = useT();
  const weekStart = useSettings(firstWeekday);
  const [open, setOpen] = useState(false);
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>{children}</PopoverTrigger>
      <PopoverContent className={REMINDER_POPOVER_CLASS} align="end">
        <ReminderPicker
          title={t.setReminder}
          subject="item"
          value={reminder ? { at: reminder.at, repeat: reminder.repeat ?? undefined } : null}
          use24h={use24h}
          weekStartsOn={weekStart}
          onChange={(value) => {
            onChange(value);
            setOpen(false);
          }}
        />
      </PopoverContent>
    </Popover>
  );
}

interface ChecklistRowProps {
  item: ChecklistItem;
  reminder: ItemReminder | undefined;
  readOnly: boolean;
  match: "none" | "match" | "current";
  dragging: boolean;
  /** Extra indent while the handle is dragged sideways. */
  depthPreview: number;
  use24h: boolean;
  suggestions: readonly string[] | null;
  suggestionQuery: string;
  activeSuggestion: number;
  actions: RowActions;
  handleProps?: Record<string, unknown>;
  setSortableNode?(element: HTMLElement | null): void;
  sortableStyle?: CSSProperties;
  /** Nested rows travelling with this one during a drag. */
  carried?: ReactNode;
}

export const ChecklistRow = memo(function ChecklistRow(props: ChecklistRowProps) {
  const {
    item,
    reminder,
    readOnly,
    actions,
    match,
    dragging,
    depthPreview,
    use24h,
    suggestions,
    suggestionQuery,
    activeSuggestion,
    handleProps,
    setSortableNode,
    sortableStyle,
    carried,
  } = props;
  const dateFormat = useSettings((s) => s.dateFormat);
  const t = useT();
  const field = useRef<HTMLTextAreaElement>(null);
  const canRemind = !readOnly && !item.done;

  // An edit made elsewhere reaches the field only while the caret is away.
  useEffect(() => {
    const el = field.current;
    if (el && document.activeElement !== el && el.value !== item.text) {
      el.value = item.text;
      fitHeight(el);
    }
  }, [item.text]);

  useEffect(() => {
    if (match === "current") {
      field.current?.scrollIntoView({ block: "nearest", behavior: "smooth" });
    }
  }, [match]);

  const depth = item.depth + depthPreview;
  const reminderWhen = reminder ? reminderLabel(reminder.at, { use24hTime: use24h, dateFormat }) : "";
  return (
    <div ref={setSortableNode} style={sortableStyle} data-dragging-row={dragging || undefined} className={cn("relative", dragging && "z-20")}>
      <div style={{ paddingLeft: Math.max(0, depth) * INDENT_STEP }} className="transition-[padding] duration-150 ease-standard">
        <div
          data-row={item.id}
          className={cn(
            "group/row relative flex min-h-11 items-start rounded-md transition-[background-color,box-shadow] duration-150 ease-standard",
            dragging
              ? "bg-surface-container-high shadow-raised"
              : match === "current"
                ? "bg-primary-container/60"
                : match === "match"
                  ? "bg-primary-container/25"
                  : !readOnly && "hover:bg-on-surface/4 focus-within:bg-primary/[0.035]",
          )}
        >
          <span
            {...handleProps}
            aria-label={t.dragToReorder}
            className={cn(
              "flex h-11 w-6 shrink-0 cursor-grab touch-none items-center justify-center text-on-surface-variant/70 active:cursor-grabbing",
              item.done || readOnly ? "pointer-events-none opacity-0" : CONTROL_FADE,
              dragging && "opacity-100",
            )}
          >
            <GripVertical aria-hidden className="size-4" />
          </span>
          <span className="flex h-11 w-9 shrink-0 items-center justify-center">
            <PopCheckbox checked={item.done} disabled={readOnly} label={item.text || t.listItem} onToggle={() => actions.toggle(item)} />
          </span>
          <div className="flex min-w-0 flex-1 flex-col py-2.5">
            <GrowingTextarea
              ref={(el) => {
                field.current = el;
                return el ? actions.register(item.id, el) : undefined;
              }}
              defaultValue={item.text}
              readOnly={readOnly}
              aria-label={t.listItem}
              autoCapitalize="sentences"
              enterKeyHint="next"
              boxClassName="text-base leading-6"
              className={cn("text-on-surface transition-colors duration-150 ease-standard", item.done && "text-on-surface-variant line-through")}
              onInput={(e) => actions.text(item, e.currentTarget.value)}
              onKeyDown={(e) => {
                if (actions.key(item, e, e.currentTarget.value)) {
                  e.preventDefault();
                }
              }}
              onFocus={() => actions.focus(item.id)}
              onBlur={(e) => {
                actions.focus(null);
                const latest = actions.latest(item.id);
                if (latest !== null && e.currentTarget.value !== latest) {
                  e.currentTarget.value = latest;
                  fitHeight(e.currentTarget);
                }
              }}
            />
            {reminder ? (
              <span className="pt-1.5">
                {canRemind ? (
                  <ReminderButton reminder={reminder} use24h={use24h} onChange={(v) => actions.setReminder(item, v)}>
                    <ReminderChip at={reminder.at} repeat={reminder.repeat} label={reminderWhen} onClick={() => undefined} />
                  </ReminderButton>
                ) : (
                  <ReminderChip at={reminder.at} repeat={reminder.repeat} label={reminderWhen} />
                )}
              </span>
            ) : null}
          </div>
          {canRemind ? (
            <span className={cn("flex h-11 items-center", reminder ? "" : CONTROL_FADE)}>
              <ReminderButton reminder={reminder} use24h={use24h} onChange={(v) => actions.setReminder(item, v)}>
                <IconButton
                  size="sm"
                  label={reminder ? t.editReminder : t.remindAboutItem}
                  icon={reminder ? <AlarmClockCheck className="text-primary" /> : <AlarmClock />}
                />
              </ReminderButton>
            </span>
          ) : null}
          {readOnly ? null : (
            <span className={cn("flex h-11 items-center pr-1", CONTROL_FADE)}>
              <IconButton size="sm" label={t.removeItem} icon={<X />} onClick={() => actions.remove(item)} />
            </span>
          )}
          {suggestions && suggestions.length > 0 ? (
            <Suggestions suggestions={suggestions} query={suggestionQuery} active={activeSuggestion} onPick={(text) => actions.pick(item.id, text)} />
          ) : null}
        </div>
      </div>
      {carried}
    </div>
  );
});

/** The "+" that gives way to a checkbox in one slot once the composer has text. */
export function ComposerLeading({ composing, onTick }: { composing: boolean; onTick(): void }) {
  const t = useT();
  return (
    <span className="relative flex h-11 w-9 shrink-0 items-center justify-center" data-testid="composer-leading">
      <Plus
        aria-hidden
        className={cn(
          "absolute size-5 text-on-surface-variant transition-[opacity,scale] duration-150 ease-standard",
          composing ? "scale-70 opacity-0" : "scale-100 opacity-100",
        )}
      />
      <span
        className={cn(
          "absolute transition-[opacity,scale] duration-240 ease-back",
          composing ? "scale-100 opacity-100 delay-75" : "pointer-events-none scale-60 opacity-0",
        )}
      >
        <PopCheckbox checked={false} label={t.checkOff} disabled={!composing} onToggle={onTick} />
      </span>
    </span>
  );
}
