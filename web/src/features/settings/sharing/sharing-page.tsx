"use client";

import { useT } from "@/lib/i18n";
import { Hint, SettingsSection } from "../kit/rows";
import { AiAccessSection } from "./ai-access-section";
import { PublicLinksSection } from "./public-links-section";

export function SharingPage() {
  const t = useT();
  return (
    <SettingsSection>
      <PublicLinksSection />
      <AiAccessSection />
      <Hint>{t.settingsAssistantAccessHint}</Hint>
    </SettingsSection>
  );
}
