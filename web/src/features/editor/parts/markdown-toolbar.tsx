"use client";

import {
  ArrowLeft,
  Bold,
  Code,
  DropletOff,
  FillColor,
  Italic,
  Link,
  List,
  ListChecks,
  ListOrdered,
  Quote,
  SquareCode,
  Strikethrough,
  TextColor,
} from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { Fragment, useState, type ReactNode } from "react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import { TEXT_TINTS, type TextTint, type TintTarget } from "@/lib/state/text-color";
import { TRANSITION } from "@/lib/theme/motion";
import type { MarkdownAction } from "../lib/markdown-format";

// The formatting tray of a markdown note (`markdown_toolbar.dart`): a quiet
// rounded tray rising out of the bottom bar while the body has the caret. In
// the floating editor its buttons share the whole width; in a window-filling
// one it hugs them. They tighten a little to fit, then scroll sideways. The buttons keep
// a 4px inset from its edge, and hairlines split them into headings, inline
// marks, colours, blocks and the link. The two colour buttons lay a strip of
// swatches over the tray. A button never takes focus (pointer-down is
// cancelled), so the selection it acts on is still there.

interface ToolbarAction {
  readonly action: MarkdownAction;
  readonly label: (t: Messages) => string;
  readonly icon: ReactNode;
}

const heading = (level: 1 | 2 | 3): ToolbarAction => ({
  action: `h${level}`,
  label: (t) => t.mdHeading(level),
  icon: <span className="text-sm leading-none font-semibold">H{level}</span>,
});

const HEADINGS: readonly ToolbarAction[] = [heading(1), heading(2), heading(3)];

const ACTION_GROUPS: readonly (readonly ToolbarAction[])[] = [
  [
    { action: "bold", label: (t) => t.mdBold, icon: <Bold /> },
    { action: "italic", label: (t) => t.mdItalic, icon: <Italic /> },
    { action: "strike", label: (t) => t.mdStrike, icon: <Strikethrough /> },
    { action: "code", label: (t) => t.mdInlineCode, icon: <Code /> },
  ],
  [
    { action: "codeBlock", label: (t) => t.mdCodeBlock, icon: <SquareCode /> },
    { action: "bullets", label: (t) => t.mdBullets, icon: <List /> },
    { action: "task", label: (t) => t.mdTask, icon: <ListChecks /> },
    { action: "numbers", label: (t) => t.mdNumbered, icon: <ListOrdered /> },
    { action: "quote", label: (t) => t.mdQuote, icon: <Quote /> },
  ],
  [{ action: "link", label: (t) => t.mdLink, icon: <Link /> }],
];

const COLORS: readonly { readonly target: TintTarget; readonly label: (t: Messages) => string; readonly icon: ReactNode }[] = [
  { target: "text", label: (t) => t.mdTextColor, icon: <TextColor /> },
  { target: "background", label: (t) => t.mdTextBackground, icon: <FillColor /> },
];

/** How wide the tray is drawn (`MarkdownToolbarSpan`): across the editor, or hugging its buttons. */
export type MarkdownToolbarSpan = "fill" | "hug";

interface MarkdownToolbarProps {
  span: MarkdownToolbarSpan;
  onAction(action: MarkdownAction): void;
  /** Puts a colour on the selection, or takes it off when null. */
  onTint(target: TintTarget, tint: TextTint | null): void;
}

export function MarkdownToolbar({ span, onAction, onTint }: MarkdownToolbarProps) {
  const t = useT();
  const [picking, setPicking] = useState<TintTarget | null>(null);
  const [inline, ...rest] = ACTION_GROUPS;

  const actions = (group: readonly ToolbarAction[]): ReactNode =>
    group.map(({ action, label, icon }) => <TrayButton key={action} label={label(t)} icon={icon} onClick={() => onAction(action)} />);

  return (
    <TooltipProvider>
      <div className="flex justify-center px-3 pt-1 pb-2">
        <div
          role="toolbar"
          aria-label={t.formatting}
          className={cn(
            "relative max-w-full min-w-0 overflow-hidden rounded-lg bg-toolbar-tray transition-[flex-grow] duration-240 ease-standard",
            span === "fill" ? "grow" : "grow-0",
          )}
        >
          <div
            inert={picking !== null}
            className={cn(
              "flex items-center overflow-x-auto p-1 transition-opacity duration-150 ease-standard [scrollbar-width:none]",
              picking !== null && "opacity-0",
            )}
          >
            {actions(HEADINGS)}
            <Divider />
            {actions(inline!)}
            <Divider />
            {COLORS.map(({ target, label, icon }) => (
              <TrayButton key={target} label={label(t)} icon={icon} onClick={() => setPicking(target)} />
            ))}
            {rest.map((group, i) => (
              <Fragment key={i}>
                <Divider />
                {actions(group)}
              </Fragment>
            ))}
          </div>
          {/* Over the buttons rather than in their place, so the tray keeps its width. */}
          <AnimatePresence>
            {picking !== null ? (
              <motion.div
                key={picking}
                className="absolute inset-0 flex items-center overflow-x-auto p-1 [scrollbar-width:none]"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                transition={TRANSITION.fast}
              >
                <TintStrip
                  target={picking}
                  onBack={() => setPicking(null)}
                  onPick={(tint) => {
                    onTint(picking, tint);
                    setPicking(null);
                  }}
                />
              </motion.div>
            ) : null}
          </AnimatePresence>
        </div>
      </div>
    </TooltipProvider>
  );
}

function TintStrip({ target, onBack, onPick }: { target: TintTarget; onBack(): void; onPick(tint: TextTint | null): void }) {
  const t = useT();
  return (
    <>
      <TrayButton label={t.back} icon={<ArrowLeft />} onClick={onBack} />
      <Divider />
      <TrayButton label={t.mdNoColor} icon={<DropletOff />} onClick={() => onPick(null)} />
      {TEXT_TINTS.map((tint) => (
        <TrayButton key={tint} label={t.colorName(tint)} icon={<TintSwatch target={target} tint={tint} />} onClick={() => onPick(tint)} />
      ))}
    </>
  );
}

/** A letter wearing the colour the way the note will. */
function TintSwatch({ target, tint }: { target: TintTarget; tint: TextTint }) {
  return (
    <span
      className="flex size-6 items-center justify-center rounded-sm text-base leading-none font-semibold text-on-surface"
      style={target === "text" ? { color: `var(--tint-text-${tint})` } : { backgroundColor: `var(--tint-fill-${tint})` }}
    >
      A
    </span>
  );
}

function TrayButton({ label, icon, onClick }: { label: string; icon: ReactNode; onClick(): void }) {
  return (
    <IconButton
      label={label}
      icon={icon}
      side="top"
      className="w-auto min-w-9 shrink grow basis-9 rounded-sm sm:min-w-8 text-on-surface-variant [&_svg]:size-5"
      onPointerDown={(e) => e.preventDefault()}
      onClick={onClick}
    />
  );
}

function Divider() {
  return <span aria-hidden className="mx-1 h-4 w-px shrink-0 bg-hairline" />;
}
