import * as React from "react";
import { cn } from "cn";
import { Checkbox as CheckboxPrimitive } from "radix-ui";

// A checked box is the accent at full strength (primaryContainer) with the
// tick in onPrimaryContainer, the same fill a filled button wears. The corner
// is 4px (kCheckBorderRadius): on an 18px box anything rounder reads as a
// pill. The fill fades in over FAST and the tick draws itself along its
// stroke, as Flutter's Checkbox does, rather than appearing. The checklist's
// springy pop and confetti (`PopCheckbox`) belong to the checklist row.
function Checkbox({ className, ...props }: React.ComponentProps<typeof CheckboxPrimitive.Root>) {
  return (
    <CheckboxPrimitive.Root
      data-slot="checkbox"
      className={cn(
        "peer size-[18px] shrink-0 rounded-check border-[1.5px] border-on-surface-variant/70 bg-transparent text-on-primary-container transition-[background-color,border-color,box-shadow] duration-150 ease-standard outline-none hover:border-on-surface hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:cursor-not-allowed disabled:opacity-50 aria-invalid:border-destructive data-[state=checked]:border-primary-container data-[state=checked]:bg-primary-container data-[state=indeterminate]:border-primary-container data-[state=indeterminate]:bg-primary-container",
        className,
      )}
      {...props}
    >
      <CheckboxPrimitive.Indicator data-slot="checkbox-indicator" className="grid place-content-center text-current">
        <svg
          aria-hidden
          viewBox="0 0 24 24"
          className="size-3.5"
          fill="none"
          stroke="currentColor"
          strokeWidth={3}
          strokeLinecap="round"
          strokeLinejoin="round"
        >
          <path d="M4 12l5 5L20 6" pathLength={1} className="animate-check-draw" />
        </svg>
      </CheckboxPrimitive.Indicator>
    </CheckboxPrimitive.Root>
  );
}

export { Checkbox };
