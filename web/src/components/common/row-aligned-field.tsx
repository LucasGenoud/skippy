import type { ComponentProps } from "react"
import type { LucideIcon } from "@/lib/theme/material-icons"
import { cn } from "cn"

import { ROW_TITLE_INSET } from "@/lib/theme/spacing"

/** A row's icon column is 24px wide; the field's icon is 20, centred on it. */
const ROW_ICON = 24
const FIELD_ICON = 20

/**
 * The gap an avatar of `size` px needs so the title after it starts on the
 * rows' title column, like a row led by an icon (`avatarTitleGap`).
 */
export function avatarTitleGap(size: number): number {
  return ROW_TITLE_INSET - size
}

/**
 * A text field set among list rows (`rowAlignedFieldDecoration`): its icon on
 * the rows' icon column and its text on their title column, so "Invite by
 * email" lines up with the people listed above it. Underlined, like Flutter's
 * undecorated field, with the line taking the accent on focus. `indent` is how
 * far in the rows' content starts from the field's edge.
 */
export function RowAlignedField({
  icon: Icon,
  indent = 0,
  className,
  ...props
}: Omit<ComponentProps<"input">, "size"> & { icon: LucideIcon; indent?: number }) {
  return (
    <div className={cn("relative flex items-center", className)}>
      <Icon
        aria-hidden
        className="pointer-events-none absolute size-5 text-on-surface-variant"
        style={{ left: indent + (ROW_ICON - FIELD_ICON) / 2 }}
      />
      <input
        {...props}
        className="h-10 w-full min-w-0 border-0 border-b border-outline bg-transparent pr-2 text-sm text-on-surface outline-none transition-[border-color,box-shadow] duration-150 ease-standard placeholder:text-on-surface-variant hover:border-on-surface focus:border-primary focus:shadow-[inset_0_-1px_0_var(--primary)] disabled:opacity-50"
        style={{ paddingLeft: indent + ROW_TITLE_INSET }}
      />
    </div>
  )
}
