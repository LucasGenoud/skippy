"use client";

import type { KeyboardEvent, ReactNode, Ref } from "react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { useT } from "@/lib/i18n";
import { X } from "@/lib/theme/material-icons";
import { GrowingTextarea } from "../parts/growing-textarea";
import { ComposerLeading } from "./checklist-row";

/** The list's last row, where the next item is written. `children` is its suggestion list. */
export function ChecklistComposer({
  ref,
  composing,
  focused,
  onTick,
  onInput,
  onKey,
  onFocus,
  onBlur,
  onClear,
  children,
}: {
  ref: Ref<HTMLTextAreaElement>;
  /** Whether what is typed has become an item. */
  composing: boolean;
  focused: boolean;
  onTick(): void;
  onInput(value: string): void;
  /** True when the key was taken. */
  onKey(event: KeyboardEvent<HTMLTextAreaElement>): boolean;
  onFocus(): void;
  onBlur(): void;
  onClear(): void;
  children: ReactNode;
}) {
  const t = useT();
  return (
    <div className="group/row relative flex min-h-11 items-start rounded-md focus-within:bg-primary/[0.035]">
      <span className="w-6 shrink-0" />
      <ComposerLeading composing={composing} onTick={onTick} />
      <div className="flex min-w-0 flex-1 py-2.5">
        <GrowingTextarea
          ref={ref}
          defaultValue=""
          aria-label={t.listItem}
          placeholder={t.listItem}
          autoCapitalize="sentences"
          enterKeyHint="next"
          boxClassName="text-base leading-6"
          className="text-on-surface placeholder:text-on-surface-variant/70"
          onInput={(e) => onInput(e.currentTarget.value)}
          onKeyDown={(e) => {
            if (onKey(e)) {
              e.preventDefault();
            }
          }}
          onFocus={onFocus}
          onBlur={onBlur}
        />
      </div>
      <span
        className={cn("flex h-11 items-center pr-1 transition-opacity duration-150 ease-standard", focused ? "opacity-100" : "pointer-events-none opacity-0")}
      >
        <IconButton size="sm" label={composing ? t.removeItem : t.closeKeyboard} icon={<X />} onPointerDown={(e) => e.preventDefault()} onClick={onClear} />
      </span>
      {children}
    </div>
  );
}
