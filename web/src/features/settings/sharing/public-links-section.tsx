"use client";

import { useState } from "react";
import { Copy, Globe, GlobeLock, LayoutGrid, LinkIcon, RefreshCw, StickyNote, Tag, Unlink, Columns3 } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade } from "@/components/common/reveal";
import { showAppSnack } from "@/components/common/snack";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { useT } from "@/lib/i18n";
import { publicShareUrl, shareTargetNoun, type ShareLink, type ShareTarget } from "@/lib/models";
import { formatDate, useApi, useSettings } from "@/lib/store";
import { copyText } from "../kit/files";
import { SettingsRow } from "../kit/rows";
import { useRemote } from "../kit/use-remote";
import { DenseRow, RevocableList } from "./revocable-list";

const TARGET_ICONS: Record<ShareTarget, typeof StickyNote> = { note: StickyNote, notes: LayoutGrid, board: Columns3, label: Tag };

/**
 * Every public link this account has published, to copy or take down. Links
 * are made from what they point at; what is on the internet is an account
 * question, so it is answered here.
 */
export function PublicLinksSection() {
  const t = useT();
  const api = useApi();
  const dateFormat = useSettings((s) => s.dateFormat);
  const { remote: load, reload: refresh, update } = useRemote<readonly ShareLink[]>(() => api.fetchShareLinks());
  const [confirming, setConfirming] = useState<ShareLink | null>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [revokingToken, setRevokingToken] = useState<string | null>(null);

  async function revoke(link: ShareLink) {
    setRevokingToken(link.token);
    try {
      await api.deleteShareLink(link.token);
      update((links) => links.filter((x) => x.token !== link.token));
      showAppSnack(t.linkRevoked, { icon: Unlink, kind: "danger" });
    } catch {
      showAppSnack(t.linkRevokeFailed, { kind: "danger" });
    } finally {
      setRevokingToken(null);
    }
  }

  async function copy(link: ShareLink) {
    if (await copyText(publicShareUrl(api.baseUrl, link))) {
      showAppSnack(t.linkCopied, { icon: Copy });
    }
  }

  const refreshButton = <IconButton size="sm" label={load.state === "failed" ? t.tryAgain : t.refresh} icon={<RefreshCw />} onClick={() => void refresh()} />;
  const links = load.state === "ready" ? load.value : [];
  const stateKey = load.state === "ready" ? (links.length === 0 ? "empty" : "list") : load.state;

  return (
    <div>
      <CrossFade stateKey={stateKey} className="w-full">
        {load.state === "loading" ? (
          <SettingsRow icon={Globe} title={t.publicLinks} subtitle={t.loading} />
        ) : load.state === "failed" ? (
          <SettingsRow icon={GlobeLock} title={t.publicLinks} subtitle={t.serverUnreachableNow} trailing={refreshButton} />
        ) : links.length === 0 ? (
          <SettingsRow icon={Globe} title={t.publicLinks} subtitle={t.publicLinksNone} trailing={refreshButton} />
        ) : (
          <SettingsRow
            icon={Globe}
            title={t.publicLinks}
            subtitle={t.publicLinksLive(links.length)}
            trailing={refreshButton}
          />
        )}
      </CrossFade>
      <RevocableList items={links} keyOf={(l) => l.token}>
        {(link) => {
          const Icon = TARGET_ICONS[link.target] ?? LinkIcon;
          const meta =
            link.expiresAt === null
              ? `${shareTargetNoun(link.target)} · ${t.linkShared(formatDate(link.createdAt, dateFormat))}`
              : `${shareTargetNoun(link.target)} · ${t.linkExpires(formatDate(link.expiresAt, dateFormat))}`;
          return (
            <DenseRow
              icon={<Icon aria-hidden />}
              title={link.title}
              meta={meta}
              state={revokingToken === link.token ? "pending" : "idle"}
              actions={
                <>
                  <IconButton size="sm" label={t.copyLink} icon={<Copy />} onClick={() => void copy(link)} />
                  <IconButton
                    size="sm"
                    label={t.linkRevoke}
                    icon={<Unlink />}
                    onClick={() => {
                      setConfirming(link);
                      setConfirmOpen(true);
                    }}
                  />
                </>
              }
            />
          );
        }}
      </RevocableList>
      <AlertDialog open={confirmOpen} onOpenChange={setConfirmOpen}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>{t.linkRevokeTitle(confirming?.title ?? "")}</AlertDialogTitle>
            <AlertDialogDescription>{t.linkRevokeBody}</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
            <AlertDialogAction onClick={() => confirming && void revoke(confirming)}>{t.revoke}</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}
