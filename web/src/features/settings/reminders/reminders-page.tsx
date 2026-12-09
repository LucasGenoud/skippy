"use client";

import { BellRing, Send } from "@/lib/theme/material-icons";
import { useT } from "@/lib/i18n";
import { NOTIFY_CHANNELS } from "@/lib/models";
import { configuredNotifyChannels, notifyConfigured, useSettings, useSettingsController } from "@/lib/store";
import { SettingsRow, SettingsSection, SwitchRow } from "@/components/common/settings-rows";
import { useDialog } from "@/hooks/use-dialog";
import { NotifyDialog } from "./notify-dialog";
import { SavedPlacesSection } from "./saved-places";
import { orList } from "./notify-form";

const joinLabels = (a: readonly string[], b: readonly string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);

/**
 * Where reminders are delivered, and the places reminders can be set at. The
 * web schedules nothing on the device, so push channels are the delivery.
 */
export function RemindersPage() {
  const t = useT();
  const settings = useSettingsController();
  const channels = useSettings(configuredNotifyChannels, joinLabels);
  const configured = useSettings(notifyConfigured);
  const enabled = useSettings((s) => s.reminderNotificationsEnabled);
  const dialog = useDialog();
  const summary =
    channels.length === 0
      ? t.notifyNotConfigured(
          orList(
            NOTIFY_CHANNELS.map((c) => c.label),
            t,
          ),
        )
      : channels.join(" + ");

  return (
    <>
      <SettingsSection title={t.settingsPushNotifications}>
        <SettingsRow icon={Send} title={t.notifyChannels} subtitle={summary} onClick={() => dialog.show(true)} />
        <SwitchRow
          icon={BellRing}
          title={t.settingsReminderNotifications}
          subtitle={configured ? t.settingsReminderNotificationsHint : t.settingsConfigureChannelFirst}
          checked={configured && enabled}
          onCheckedChange={configured ? (v) => settings.setReminderNotificationsEnabled(v) : undefined}
        />
        <NotifyDialog key={dialog.key} open={dialog.open} onOpenChange={dialog.onOpenChange} />
      </SettingsSection>
      <SettingsSection title={t.settingsSavedPlaces}>
        <SavedPlacesSection />
      </SettingsSection>
    </>
  );
}
