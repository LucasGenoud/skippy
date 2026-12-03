"use client";

import { forwardRef, useState, type TextareaHTMLAttributes } from "react";
import { cn } from "cn";

// A textarea that grows with its text without measuring it. The wrapper is a
// one-cell grid holding the field and an invisible copy of its text (the
// wrapper's `::after`), so the row is as tall as the text wraps to and the
// field stretches to it. Typing only writes the copy, never reads a height,
// so a list of these lays out once instead of once per field.
//
//   +-- grid cell ------------------+
//   | ::after  "text as typed "     |  sizes the cell (invisible)
//   | <textarea>                    |  stretched over it
//   +-------------------------------+

/** Keeps the size copy in step with [element]'s value; call after writing it. */
export function syncGrow(element: HTMLTextAreaElement | null): void {
  element?.parentElement?.setAttribute("data-grow", element.value);
}

type GrowingTextareaProps = Omit<TextareaHTMLAttributes<HTMLTextAreaElement>, "defaultValue" | "value"> & {
  /** Typography and padding, shared by the field and its size copy. */
  boxClassName?: string;
} & ({ defaultValue: string; value?: never } | { value: string; defaultValue?: never });

export const GrowingTextarea = forwardRef<HTMLTextAreaElement, GrowingTextareaProps>(function GrowingTextarea(
  { defaultValue, value, boxClassName, className, onInput, ...props },
  ref,
) {
  // Only the first value: later ones are written by syncGrow, so a render
  // never puts back a size copy older than the text in the field.
  const [initial] = useState(defaultValue);
  return (
    <div
      data-grow={value ?? initial}
      className={cn(
        "grid w-full min-w-0 after:invisible after:col-start-1 after:row-start-1 after:break-words after:whitespace-pre-wrap after:content-[attr(data-grow)_'_']",
        boxClassName,
      )}
    >
      <textarea
        ref={ref}
        rows={1}
        defaultValue={initial}
        value={value}
        className={cn("col-start-1 row-start-1 block w-full resize-none overflow-hidden bg-transparent p-0 outline-none [font:inherit]", className)}
        onInput={(event) => {
          if (value === undefined) {
            syncGrow(event.currentTarget);
          }
          onInput?.(event);
        }}
        {...props}
      />
    </div>
  );
});
