"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { useT, type Messages } from "@/lib/i18n";
import type { UrlSummaryLength } from "@/lib/models";
import { useSettingsController } from "@/lib/store";
import { CheckRow } from "../kit/check-row";
import { Field, FormDialog, FormSectionLabel } from "@/components/common/form-dialog";

export const MAX_PROMPT_LENGTH = 4000;

const LENGTHS: readonly { value: UrlSummaryLength; label: (t: Messages) => string }[] = [
  { value: "short", label: (t) => t.llmSummaryBrief },
  { value: "medium", label: (t) => t.llmSummaryStandard },
  { value: "long", label: (t) => t.llmSummaryDetailed },
];

/** Custom instructions, link summaries, and which note changes chat may make. */
export function LlmBehaviorDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (open: boolean) => void }) {
  const t = useT();
  const settings = useSettingsController();
  const [initial] = useState(() => settings.state);
  const [prompt, setPrompt] = useState(initial.llmPrompt);
  const [create, setCreate] = useState(initial.llmChatCreateEnabled);
  const [edit, setEdit] = useState(initial.llmChatEditEnabled);
  const [organize, setOrganize] = useState(initial.llmChatOrganizeEnabled);
  const [summarize, setSummarize] = useState(initial.autoSummarizeLinks);
  const [length, setLength] = useState<UrlSummaryLength>(initial.linkSummaryLength);

  function save() {
    settings.setLlmBehavior({ prompt, create, edit, organize });
    settings.setLinkSummarySettings({ automatically: summarize, length });
    onOpenChange(false);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.llmBehavior}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button onClick={save}>{t.save}</Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Field
          label={t.llmCustomInstructions}
          htmlFor="llm-prompt"
          helper={
            <span className="flex gap-2">
              <span className="flex-1">{t.llmCustomInstructionsHint}</span>
              <span className="tabular-nums">
                {prompt.length}/{MAX_PROMPT_LENGTH}
              </span>
            </span>
          }
        >
          <Textarea
            id="llm-prompt"
            autoFocus
            rows={3}
            className="max-h-48"
            maxLength={MAX_PROMPT_LENGTH}
            value={prompt}
            placeholder={t.llmCustomInstructionsExample}
            onChange={(e) => setPrompt(e.target.value)}
          />
        </Field>
        <div className="flex flex-col gap-1">
          <CheckRow title={t.llmSummarizeLinks} subtitle={t.llmSummarizeLinksHint} checked={summarize} onCheckedChange={setSummarize} />
          <Field label={t.llmSummaryLength} htmlFor="llm-summary-length" className="px-2 pt-1">
            <Select value={length} onValueChange={(v) => setLength(v as UrlSummaryLength)}>
              <SelectTrigger id="llm-summary-length" className="w-full">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {LENGTHS.map((l) => (
                  <SelectItem key={l.value} value={l.value}>
                    {l.label(t)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </Field>
        </div>
        <div className="flex flex-col gap-1">
          <FormSectionLabel className="px-2">{t.llmChatMay}</FormSectionLabel>
          <CheckRow title={t.llmCreateNotes} checked={create} onCheckedChange={setCreate} />
          <CheckRow title={t.llmEditContent} checked={edit} onCheckedChange={setEdit} />
          <CheckRow title={t.llmOrganize} subtitle={t.llmOrganizeHint} checked={organize} onCheckedChange={setOrganize} />
        </div>
      </div>
    </FormDialog>
  );
}
