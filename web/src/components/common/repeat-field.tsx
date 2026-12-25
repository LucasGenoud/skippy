"use client";

import { useId, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";

import { IconButton } from "@/components/common/icon-button";
import { Segmented } from "@/components/common/segmented";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { useT } from "@/lib/i18n";
import { MAX_REPEAT_EVERY, REPEAT_UNITS, repeatLabel, repeatOf, repeatRule, type ReminderRepeat, type RepeatUnit } from "@/lib/models/reminder-repeat";
import { Minus, Plus } from "@/lib/theme/material-icons";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

/** What the reminder is on. Ticking a checklist item removes its reminder, so only a note can count from "done". */
export type ReminderSubject = "note" | "item";

const NO_REPEAT = "none";
const CUSTOM = "custom";
const PRESETS = ["daily", "weekdays", "weekly", "monthly", "yearly"] as const;

/** Where "Custom…" starts: the first interval the list does not already name. */
const FIRST_CUSTOM_EVERY = 2;

/**
 * How a reminder repeats (`RepeatField`): the everyday choices in one list,
 * "Custom…" for an interval, and what the next one counts from.
 */
export function RepeatField({
  value,
  onChange,
  subject,
}: {
  value: ReminderRepeat | undefined;
  onChange(value: ReminderRepeat | undefined): void;
  subject: ReminderSubject;
}) {
  const t = useT();
  const reduced = useReducedMotion();
  const id = useId();
  const rule = value ? repeatRule(value) : null;
  const [custom, setCustom] = useState(rule !== null && rule.every > 1);
  const from = rule?.from ?? "date";
  const reveal = {
    initial: { opacity: 0 },
    animate: { opacity: 1 },
    exit: { opacity: 0 },
    transition: transitionFor(TRANSITION.fast, reduced),
  };

  const pick = (choice: string): void => {
    setCustom(choice === CUSTOM);
    if (choice === NO_REPEAT) {
      onChange(undefined);
    } else if (choice === "weekdays") {
      onChange("weekdays");
    } else if (choice === CUSTOM) {
      const unit = rule && rule.unit !== "weekdays" ? rule.unit : "weekly";
      onChange(repeatOf(unit, Math.max(rule?.every ?? 1, FIRST_CUSTOM_EVERY), from));
    } else {
      onChange(repeatOf(choice as RepeatUnit, 1, from));
    }
  };

  const unit = rule && rule.unit !== "weekdays" ? rule.unit : null;
  return (
    <div className="flex flex-col gap-3">
      <div className="flex flex-col gap-1.5">
        <Label htmlFor={id} className="text-xs text-on-surface-variant">
          {t.repeat}
        </Label>
        <Select value={custom ? CUSTOM : (rule?.unit ?? NO_REPEAT)} onValueChange={pick}>
          <SelectTrigger id={id} className="w-full">
            <SelectValue />
          </SelectTrigger>
          <SelectContent position="popper">
            <SelectItem value={NO_REPEAT}>{t.doesNotRepeat}</SelectItem>
            {PRESETS.map((preset) => (
              <SelectItem key={preset} value={preset}>
                {repeatLabel(preset)}
              </SelectItem>
            ))}
            <SelectItem value={CUSTOM}>{t.repeatCustom}</SelectItem>
          </SelectContent>
        </Select>
      </div>
      <AnimatePresence initial={false} mode="popLayout">
        {custom && unit && rule ? (
          <motion.div key="interval" {...reveal} className="flex items-center gap-2">
            <span className="flex-1 text-sm text-on-surface-variant">{t.repeatInterval}</span>
            <IconButton label={t.intervalDecrease} icon={<Minus />} disabled={rule.every <= 1} onClick={() => onChange(repeatOf(unit, rule.every - 1, from))} />
            <span aria-live="polite" className="w-6 text-center text-sm font-medium tabular-nums text-on-surface">
              {rule.every}
            </span>
            <IconButton
              label={t.intervalIncrease}
              icon={<Plus />}
              disabled={rule.every >= MAX_REPEAT_EVERY}
              onClick={() => onChange(repeatOf(unit, rule.every + 1, from))}
            />
            <Select value={unit} onValueChange={(next) => onChange(repeatOf(next as RepeatUnit, rule.every, from))}>
              <SelectTrigger aria-label={t.repeatInterval} className="w-32">
                <SelectValue />
              </SelectTrigger>
              <SelectContent position="popper">
                {REPEAT_UNITS.map((option) => (
                  <SelectItem key={option} value={option}>
                    {t.repeatUnit(option, rule.every)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </motion.div>
        ) : null}
        {unit && rule && subject === "note" ? (
          <motion.div key="from" {...reveal} className="flex flex-col gap-1.5">
            <span className="text-xs font-medium text-on-surface-variant">{t.repeatStartsFrom}</span>
            <Segmented
              label={t.repeatStartsFrom}
              value={from}
              onChange={(next) => onChange(repeatOf(unit, rule.every, next))}
              options={[
                { value: "date", label: t.repeatFromDate },
                { value: "done", label: t.repeatFromDone },
              ]}
            />
            <p className="text-xs text-on-surface-variant">{from === "done" ? t.repeatFromDoneHint(t.repeatSpan(unit, rule.every)) : t.repeatFromDateHint}</p>
          </motion.div>
        ) : null}
      </AnimatePresence>
    </div>
  );
}
