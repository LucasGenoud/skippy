import type { ComponentProps, ReactNode } from "react";
import { cn } from "cn";

import { Button } from "@/components/ui/button";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";

type ButtonProps = Omit<ComponentProps<typeof Button>, "size" | "variant" | "children" | "aria-label">;

const SIZES = { sm: "icon-sm", default: "icon", lg: "icon-lg" } as const;

/**
 * A square ghost icon button with a hover tooltip (`AppIconButton`). The label
 * is both the tooltip and the accessible name. `active` marks a toggle that is on.
 */
export function IconButton({
  label,
  icon,
  size = "default",
  active,
  side = "bottom",
  className,
  ...props
}: ButtonProps & {
  label: string;
  icon: ReactNode;
  size?: keyof typeof SIZES;
  active?: boolean;
  side?: "top" | "bottom" | "left" | "right";
}) {
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <Button
          variant="ghost"
          size={SIZES[size]}
          aria-label={label}
          aria-pressed={active}
          className={cn(active && "text-primary hover:bg-transparent active:bg-transparent", className)}
          {...props}
        >
          {icon}
        </Button>
      </TooltipTrigger>
      <TooltipContent side={side}>{label}</TooltipContent>
    </Tooltip>
  );
}
