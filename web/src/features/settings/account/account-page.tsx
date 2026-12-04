"use client";

import { IdCard, Languages, Lock, Mail, Trash2, User, X } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { showAppSnack } from "@/components/common/snack";
import { UserAvatar } from "@/components/common/user-avatar";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { ApiError } from "@/lib/api/errors";
import { APP_LANGUAGES, LANGUAGE_ENDONYMS, useT, type AppLanguage } from "@/lib/i18n";
import { useAuth, useAuthController, useAvatarUrl, useSettings, useSettingsController } from "@/lib/store";
import { pickFile } from "@/lib/browser/files";
import { SettingsRow, SettingsSection } from "@/components/common/settings-rows";
import { useDialog } from "@/hooks/use-dialog";
import type { AccountField } from "./account-errors";
import { DeleteAccountDialog } from "./delete-account-dialog";
import { EditAccountDialog } from "./edit-account-dialog";

const AVATAR_ROW_SIZE = 36;

export function AccountPage() {
  const t = useT();
  const user = useAuth((s) => s.user);
  const edit = useDialog<AccountField>();
  const del = useDialog();

  if (!user) {
    return null;
  }

  return (
    <>
      <SettingsSection>
        <PictureRow />
        <SettingsRow icon={IdCard} title={t.accountName} subtitle={user.name} onClick={() => edit.show("name")} />
        {/* An account made by single sign-on has no password to confirm either
            change with; its address belongs to the identity provider. */}
        {user.hasPassword ? (
          <>
            <SettingsRow icon={Mail} title={t.accountEmail} subtitle={user.email} onClick={() => edit.show("email")} />
            <SettingsRow icon={Lock} title={t.accountPassword} subtitle={t.accountPasswordHint} onClick={() => edit.show("password")} />
          </>
        ) : (
          <SettingsRow icon={Mail} title={t.accountEmail} subtitle={user.email} />
        )}
        <LanguageRow />
      </SettingsSection>
      <SettingsSection title={t.settingsDangerZone}>
        <SettingsRow icon={Trash2} tone="destructive" title={t.accountDelete} subtitle={t.accountDeleteHint} onClick={() => del.show(true)} />
      </SettingsSection>
      {edit.value ? <EditAccountDialog key={edit.key} field={edit.value} open={edit.open} onOpenChange={edit.onOpenChange} /> : null}
      <DeleteAccountDialog key={del.key} open={del.open} onOpenChange={del.onOpenChange} />
    </>
  );
}

/** The profile picture: tap to pick a new one, the cross to remove it. */
function PictureRow() {
  const t = useT();
  const auth = useAuthController();
  const user = useAuth((s) => s.user);
  const src = useAvatarUrl(user?.id ?? null, user?.avatar ?? null);
  if (!user) {
    return null;
  }
  const name = user.name.trim();

  async function change() {
    const file = await pickFile("image/*");
    if (!file) {
      return;
    }
    try {
      if (!(await auth.setAvatarImage(file))) {
        showAppSnack(t.accountPictureUnreadable, { kind: "warning" });
      }
    } catch (e) {
      showAppSnack(e instanceof ApiError ? e.serverMessage : t.accountPictureSaveFailed, { kind: "danger" });
    }
  }

  async function remove() {
    try {
      await auth.removeAvatar();
    } catch (e) {
      showAppSnack(e instanceof ApiError ? e.serverMessage : t.accountPictureRemoveFailed, { kind: "danger" });
    }
  }

  const hasPicture = user.avatar != null;
  return (
    <div className="relative">
      <SettingsRow
        leading={<UserAvatar name={name} src={src} size={AVATAR_ROW_SIZE} fallback={name ? undefined : <User className="size-5" />} />}
        title={t.accountPicture}
        subtitle={hasPicture ? t.accountChangePicture : t.accountAddPicture}
        trailing={hasPicture ? <span aria-hidden className="size-8 shrink-0" /> : undefined}
        onClick={() => void change()}
      />
      {/* A sibling of the row's button, not inside it, so it stays its own control. */}
      {hasPicture ? (
        <IconButton label={t.accountRemovePicture} size="sm" icon={<X />} onClick={() => void remove()} className="absolute top-1/2 right-2 -translate-y-1/2" />
      ) : null}
    </div>
  );
}

/** The language the app is shown in, each named in itself. */
function LanguageRow() {
  const t = useT();
  const settings = useSettingsController();
  const language = useSettings((s) => s.language);
  return (
    <SettingsRow
      icon={Languages}
      title={<label htmlFor="settings-language">{t.settingsLanguage}</label>}
      trailing={
        <Select value={language} onValueChange={(v) => settings.setLanguage(v as AppLanguage)}>
          <SelectTrigger id="settings-language" className="w-44">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {APP_LANGUAGES.map((l) => (
              <SelectItem key={l} value={l}>
                {l === "system" ? t.settingsLanguageDevice : LANGUAGE_ENDONYMS[l]}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      }
    />
  );
}
