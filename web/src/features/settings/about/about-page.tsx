"use client";

import { ImageUp, Keyboard, Mic, ScanSearch, Server, Monitor } from "@/lib/theme/material-icons";
import { useT } from "@/lib/i18n";
import { useSettings } from "@/lib/store";
import { SettingsRow, SettingsSection } from "../kit/rows";
import { CLIENT_VERSION } from "../kit/version";
import { openShortcutHelp } from "@/features/shell/shortcut-help";

export function AboutPage() {
  const t = useT();
  const NOT_SET_UP = t.settingsNotSetUpHere;
  const serverVersion = useSettings((s) => s.serverVersion);
  const search = useSettings((s) => s.semanticSearchCapable);
  const audio = useSettings((s) => s.audioTranscriptionCapable);
  const ocr = useSettings((s) => s.imageOcrCapable);

  return (
    <>
      <SettingsSection>
        <SettingsRow icon={Monitor} title={t.settingsClientVersion} subtitle={CLIENT_VERSION} />
        <SettingsRow icon={Server} title={t.settingsServerVersion} subtitle={serverVersion ?? t.settingsUnavailable} />
      </SettingsSection>
      <SettingsSection title={t.settingsThisServer}>
        <SettingsRow icon={ScanSearch} title={t.settingsSemanticSearch} subtitle={search ? t.settingsFindsByMeaning : NOT_SET_UP} />
        <SettingsRow
          icon={Mic}
          title={t.settingsVoiceTranscription}
          subtitle={audio ? t.settingsWhisperTranscribes : t.settingsNoTranscription}
        />
        <SettingsRow icon={ImageUp} title={t.settingsTextInImages} subtitle={ocr ? t.settingsTextInImagesHint : NOT_SET_UP} />
      </SettingsSection>
      <SettingsSection>
        <SettingsRow icon={Keyboard} title={t.settingsKeyboardShortcuts} subtitle={t.settingsKeyboardShortcutsHint} onClick={openShortcutHelp} />
      </SettingsSection>
    </>
  );
}
