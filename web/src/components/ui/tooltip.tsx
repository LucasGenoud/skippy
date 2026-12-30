"use client";

import * as React from "react";
import { cn } from "cn";
import { Tooltip as TooltipPrimitive } from "radix-ui";

function TooltipProvider({ delayDuration = 600, ...props }: React.ComponentProps<typeof TooltipPrimitive.Provider>) {
  return <TooltipPrimitive.Provider data-slot="tooltip-provider" delayDuration={delayDuration} {...props} />;
}

// Each tooltip brings its own provider, so one works without an app-level
// TooltipProvider; wrap a toolbar in one to share the skip delay across it.
function Tooltip({ ...props }: React.ComponentProps<typeof TooltipPrimitive.Root>) {
  return (
    <TooltipProvider>
      <TooltipPrimitive.Root data-slot="tooltip" {...props} />
    </TooltipProvider>
  );
}

/** Keys that move focus from control to control. */
const isMoveKey = (key: string): boolean => key === "Tab" || key.startsWith("Arrow");

/** Whether the last input was one of them, so focus went where someone sent it. */
let movingFocus = false;
if (typeof window !== "undefined") {
  window.addEventListener("keydown", (event) => (movingFocus = isMoveKey(event.key)), true);
  window.addEventListener("pointerdown", () => (movingFocus = false), true);
}

/**
 * Radix opens a tooltip on any focus, including the one a dialog gives its
 * first control or a closing menu gives back. The tooltip would then cover
 * the dialog unasked and take the next Escape.
 */
function TooltipTrigger({ onFocus, ...props }: React.ComponentProps<typeof TooltipPrimitive.Trigger>) {
  return (
    <TooltipPrimitive.Trigger
      data-slot="tooltip-trigger"
      onFocus={(event) => {
        onFocus?.(event);
        if (!movingFocus) {
          event.preventDefault();
        }
      }}
      {...props}
    />
  );
}

function TooltipContent({ className, sideOffset = 6, children, ...props }: React.ComponentProps<typeof TooltipPrimitive.Content>) {
  return (
    <TooltipPrimitive.Portal>
      <TooltipPrimitive.Content
        data-slot="tooltip-content"
        sideOffset={sideOffset}
        className={cn(
          "z-50 w-fit max-w-72 origin-(--radix-tooltip-content-transform-origin) rounded-md border border-outline-variant bg-tooltip px-2 py-1 text-2xs font-medium text-balance text-on-surface shadow-raised animate-in fade-in-0 zoom-in-95 duration-150 ease-standard data-[side=bottom]:slide-in-from-top-1 data-[side=left]:slide-in-from-right-1 data-[side=right]:slide-in-from-left-1 data-[side=top]:slide-in-from-bottom-1 data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:zoom-out-95",
          className,
        )}
        {...props}
      >
        {children}
      </TooltipPrimitive.Content>
    </TooltipPrimitive.Portal>
  );
}

export { Tooltip, TooltipTrigger, TooltipContent, TooltipProvider };
