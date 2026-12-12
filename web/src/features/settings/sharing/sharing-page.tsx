"use client";

import { SettingsSection } from "@/components/common/settings-rows";
import { PublicLinksSection } from "./public-links-section";

export function SharingPage() {
  return (
    <SettingsSection>
      <PublicLinksSection />
    </SettingsSection>
  );
}
