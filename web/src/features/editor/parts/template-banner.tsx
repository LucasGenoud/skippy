"use client";

import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { LayoutTemplate } from "@/lib/theme/material-icons";

/** Says this is the template itself rather than a note, and offers the note (`_templateBanner`). */
export function TemplateBanner({ onUse }: { onUse: (() => void) | null }) {
  const t = useT();
  return (
    <div className="flex h-10 items-center gap-2 text-sm font-medium text-on-surface-variant">
      <LayoutTemplate aria-hidden className="size-[18px]" />
      <span className="flex-1">{t.template}</span>
      {onUse ? (
        <Button variant="ghost" size="sm" className="-mr-3 text-primary hover:text-primary" onClick={onUse}>
          {t.useTemplate}
        </Button>
      ) : null}
    </div>
  );
}
