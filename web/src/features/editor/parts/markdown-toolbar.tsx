"use client";

import { Bold, Code, Italic, Link, List, ListChecks, ListOrdered, Quote, SquareCode, Strikethrough } from "@/lib/theme/material-icons";
import { Fragment, type ReactNode } from "react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import type { MarkdownAction } from "../lib/markdown-format";

// The formatting tray of a markdown note (`markdown_toolbar.dart`): a quiet
// rounded tray, its buttons centred, that scrolls sideways when they outgrow
// it, rising out of the bottom bar while the body has the caret. It spans the
// floating editor and hugs its buttons in a window-filling one, cross-fading
// between the two so the buttons never move. The buttons keep a 4px inset
// from its edge, and hairlines split them into headings, inline marks, blocks
// and the link. A button never takes focus (pointer-down is cancelled), so
// the selection it acts on is still there.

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

const GROUPS: readonly (readonly ToolbarAction[])[] = [
  [heading(1), heading(2), heading(3)],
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

/** How wide the tray is drawn (`MarkdownToolbarSpan`): across the editor, or hugging its buttons. */
export type MarkdownToolbarSpan = "fill" | "hug";

export function MarkdownToolbar({ span, onAction }: { span: MarkdownToolbarSpan; onAction(action: MarkdownAction): void }) {
  const t = useT();
  const fill = span === "fill";
  return (
    <TooltipProvider>
      <div className="px-3 pt-1 pb-2">
        {/* The tray colour is translucent: the two trays fade against each other rather than stacking. */}
        <div className="relative flex justify-center">
          <div
            aria-hidden
            className={cn("absolute inset-0 rounded-lg bg-toolbar-tray transition-opacity duration-240 ease-standard", fill ? "opacity-100" : "opacity-0")}
          />
          <div
            role="toolbar"
            aria-label={t.formatting}
            className={cn(
              "relative flex max-w-full items-center overflow-x-auto rounded-lg p-1 transition-colors duration-240 ease-standard [scrollbar-width:none]",
              fill ? "bg-transparent" : "bg-toolbar-tray",
            )}
          >
            {GROUPS.map((group, i) => (
              <Fragment key={i}>
                {i > 0 ? <span aria-hidden className="mx-1 h-4 w-px shrink-0 bg-hairline" /> : null}
                {group.map(({ action, label, icon }) => (
                  <IconButton
                    key={action}
                    label={label(t)}
                    icon={icon}
                    side="top"
                    className="shrink-0 rounded-sm text-on-surface-variant [&_svg]:size-5"
                    onPointerDown={(e) => e.preventDefault()}
                    onClick={() => onAction(action)}
                  />
                ))}
              </Fragment>
            ))}
          </div>
        </div>
      </div>
    </TooltipProvider>
  );
}
