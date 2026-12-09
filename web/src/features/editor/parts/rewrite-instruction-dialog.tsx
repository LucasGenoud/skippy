"use client";

import { useState } from "react";

import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { useT } from "@/lib/i18n";
import { freeTextRewriteTask, type NoteRewriteTask } from "@/lib/models/note";

// "Custom…" in the note's AI rewrites (`askRewriteInstruction`, 9892af9): the
// person writes what the AI should do, and that instruction goes to the
// server as the task. A blank one does nothing.

/** The server refuses a longer instruction. */
const MAX_INSTRUCTION_CHARS = 4000;

export function RewriteInstructionDialog({
  open,
  onOpenChange,
  onRewrite,
}: {
  open: boolean;
  onOpenChange(open: boolean): void;
  onRewrite(task: NoteRewriteTask): void;
}) {
  const t = useT();
  const [instruction, setInstruction] = useState("");
  const submit = (): void => {
    const text = instruction.trim();
    onOpenChange(false);
    setInstruction("");
    if (text !== "") {
      onRewrite(freeTextRewriteTask(text));
    }
  };
  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent aria-describedby={undefined}>
        <DialogHeader>
          <DialogTitle>{t.rewriteWithAi}</DialogTitle>
        </DialogHeader>
        <form
          className="flex flex-col gap-2"
          onSubmit={(event) => {
            event.preventDefault();
            submit();
          }}
        >
          <Label htmlFor="rewrite-instruction">{t.rewriteInstruction}</Label>
          <Textarea
            id="rewrite-instruction"
            autoFocus
            rows={3}
            maxLength={MAX_INSTRUCTION_CHARS}
            autoCapitalize="sentences"
            value={instruction}
            placeholder={t.rewriteInstructionHint}
            className="max-h-40"
            onChange={(e) => setInstruction(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
                e.preventDefault();
                submit();
              }
            }}
          />
          <DialogFooter className="pt-3">
            <Button type="button" variant="ghost" onClick={() => onOpenChange(false)}>
              {t.cancel}
            </Button>
            <Button type="submit" disabled={instruction.trim() === ""}>
              {t.rewriteAction}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
