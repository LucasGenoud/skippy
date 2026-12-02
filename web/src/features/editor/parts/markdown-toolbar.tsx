"use client";

import { Bold, Code, Italic, Link, List, ListChecks, ListOrdered, Quote, SquareCode, Strikethrough } from "lucide-react";
import { Fragment, type ReactNode } from "react";

import { IconButton } from "@/components/common/icon-button";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import type { MarkdownAction } from "../lib/markdown-format";
import { useEditorWords } from "../lib/words";

// The formatting tray of a markdown note (`markdown_toolbar.dart`, 861ac61): a
// quiet rounded tray that hugs its buttons and scrolls sideways when they
// outgrow it, rising out of the bottom bar while the body has the caret. The
// buttons keep a 4px inset from its edge, and hairlines split them into
// headings, inline marks, blocks and the link. A button never takes focus
// (pointer-down is cancelled), so the selection it acts on is still there.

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

export function MarkdownToolbar({ onAction }: { onAction(action: MarkdownAction): void }) {
  const t = useT();
  const words = useEditorWords();
  return (
    <TooltipProvider>
      <div className="flex px-3 pt-1 pb-2">
        <div role="toolbar" aria-label={words.formatting} className="flex max-w-full items-center overflow-x-auto rounded-lg bg-toolbar-tray p-1 [scrollbar-width:none]">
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
    </TooltipProvider>
  );
}
