import * as React from "react";
import { cn } from "cn";
import { Popover as PopoverPrimitive } from "radix-ui";
import { floatingMotion, floatingSurface } from "@/components/ui/surface-styles";

const PopoverCloseContext = React.createContext<() => void>(() => undefined);

function Popover({ open, defaultOpen = false, onOpenChange, ...props }: React.ComponentProps<typeof PopoverPrimitive.Root>) {
  const [ownOpen, setOwnOpen] = React.useState(defaultOpen);
  const change = (next: boolean): void => {
    setOwnOpen(next);
    onOpenChange?.(next);
  };
  return (
    <PopoverCloseContext.Provider value={() => change(false)}>
      <PopoverPrimitive.Root data-slot="popover" open={open ?? ownOpen} onOpenChange={change} {...props} />
    </PopoverCloseContext.Provider>
  );
}

/** A Radix modal takes pointer events off the page while it is up. */
const underModal = (): boolean => document.body.style.pointerEvents === "none";

/**
 * Closes the popover when a click outside it opens a modal, such as a card
 * opening its note. Radix closes on that click too, but only hears it once the
 * modal is up, and by then it ignores the page below. Returns the handler that
 * marks a click as inside, portals included.
 */
function useCloseUnderModal(): () => void {
  const close = React.useContext(PopoverCloseContext);
  const latestClose = React.useRef(close);
  const inside = React.useRef(false);
  React.useEffect(() => {
    latestClose.current = close;
  });
  React.useEffect(() => {
    let timer: number | undefined;
    const onClick = (): void => {
      inside.current = false;
      if (underModal()) {
        return;
      }
      timer = window.setTimeout(() => {
        if (!inside.current && underModal()) {
          latestClose.current();
        }
      });
    };
    window.addEventListener("click", onClick, true);
    return () => {
      window.clearTimeout(timer);
      window.removeEventListener("click", onClick, true);
    };
  }, []);
  return () => {
    inside.current = true;
  };
}

function PopoverTrigger({ ...props }: React.ComponentProps<typeof PopoverPrimitive.Trigger>) {
  return <PopoverPrimitive.Trigger data-slot="popover-trigger" {...props} />;
}

function PopoverContent(props: React.ComponentProps<typeof PopoverPrimitive.Content>) {
  return (
    <PopoverPrimitive.Portal>
      <PopoverSurface {...props} />
    </PopoverPrimitive.Portal>
  );
}

/** Kept between a popover and the edges of the window. */
const EDGE_GAP_PX = 8;

/** The surface itself: mounted only while the popover shows, so a closed one listens to nothing. */
function PopoverSurface({
  className,
  align = "center",
  sideOffset = 4,
  collisionPadding = EDGE_GAP_PX,
  onClickCapture,
  ...props
}: React.ComponentProps<typeof PopoverPrimitive.Content>) {
  const markInside = useCloseUnderModal();
  return (
    <PopoverPrimitive.Content
      data-slot="popover-content"
      align={align}
      sideOffset={sideOffset}
      collisionPadding={collisionPadding}
      className={cn("z-50 w-72 origin-(--radix-popover-content-transform-origin) p-4 outline-hidden", floatingSurface, floatingMotion, className)}
      onClickCapture={(event) => {
        markInside();
        onClickCapture?.(event);
      }}
      {...props}
    />
  );
}

function PopoverAnchor({ ...props }: React.ComponentProps<typeof PopoverPrimitive.Anchor>) {
  return <PopoverPrimitive.Anchor data-slot="popover-anchor" {...props} />;
}

function PopoverHeader({ className, ...props }: React.ComponentProps<"div">) {
  return <div data-slot="popover-header" className={cn("flex flex-col gap-1 text-sm", className)} {...props} />;
}

function PopoverTitle({ className, ...props }: React.ComponentProps<"h2">) {
  return <div data-slot="popover-title" className={cn("font-medium", className)} {...props} />;
}

function PopoverDescription({ className, ...props }: React.ComponentProps<"p">) {
  return <p data-slot="popover-description" className={cn("text-xs text-on-surface-variant", className)} {...props} />;
}

export { Popover, PopoverTrigger, PopoverContent, PopoverAnchor, PopoverHeader, PopoverTitle, PopoverDescription };
