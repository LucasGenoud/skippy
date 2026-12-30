"use client";

import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { ArrowLeft, ChevronRight, Layers, User } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { PageHeader } from "@/components/common/page-header";
import { SettingsRow } from "@/components/common/settings-rows";
import { WashSection } from "@/features/shell/sidebar-row";
import { CrossFade } from "@/components/common/reveal";
import { UserAvatar } from "@/components/common/user-avatar";
import { useT } from "@/lib/i18n";
import { SectionLabel } from "@/components/common/section-label";
import { closeTo, navigate, settingsParent, type SettingsPageId } from "@/lib/router";
import { useAuth, useAvatarUrl, useWorkspaces } from "@/lib/store";
import { pageVariants, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { cn } from "cn";
import { AboutPage } from "./about/about-page";
import { AccountPage } from "./account/account-page";
import { AiAssistantsPage, AiProviderPage, AiSearchPage, AiTranscriptionPage } from "./ai/ai-feature-pages";
import { AiPage } from "./ai/ai-page";
import { AppearancePage } from "./appearance/appearance-page";
import { DataPage } from "./data/data-page";
import { SPLIT_QUERY, useMediaQuery } from "@/hooks/use-media-query";
import { INDEX_PAGES, openSettingsPage, PAGE_ICONS, pageTitle, usePageSummary, type IndexPageId } from "./pages";
import { RemindersPage } from "./reminders/reminders-page";
import { SharingPage } from "./sharing/sharing-page";

const PAGE_BODIES: Record<SettingsPageId, () => React.JSX.Element | null> = {
  account: AccountPage,
  appearance: AppearancePage,
  reminders: RemindersPage,
  ai: AiPage,
  "ai-provider": AiProviderPage,
  "ai-search": AiSearchPage,
  "ai-transcription": AiTranscriptionPage,
  "ai-assistants": AiAssistantsPage,
  sharing: SharingPage,
  data: DataPage,
  about: AboutPage,
};

/** What the screen shows for a route page at a width. */
export function settingsLayout(page: SettingsPageId | undefined, wide: boolean): { index: boolean; page: SettingsPageId | null } {
  if (wide) {
    return { index: true, page: page ?? "account" };
  }
  return page === undefined ? { index: true, page: null } : { index: false, page };
}

/**
 * The account's settings as an index of pages. A phone opens one page at a
 * time (`/settings/<page>` pushed over the index); a wide window keeps the
 * index beside the open page and swaps the page in place.
 *
 *   narrow                  wide
 *   +-------------+         +------------+------------------+
 *   | (Me)      > |         | Account    | Appearance       |
 *   | Appearance> |   -->   |#Appearance |  THEME           |
 *   | Reminders > |         | Reminders  |  Theme  [Auto]   |
 *   +-------------+         +------------+------------------+
 *
 * A page inside another (`settingsParent`) goes one step deeper in the same
 * slot, and its back button returns to the page that opened it.
 */
export function SettingsScreen({ page }: { page?: SettingsPageId }) {
  const t = useT();
  const wide = useMediaQuery(SPLIT_QUERY);
  const layout = settingsLayout(page, wide);
  const phonePage = !wide && layout.page !== null;

  function leave() {
    if (phonePage && layout.page) {
      closeTo({ name: "settings", page: settingsParent(layout.page) });
      return;
    }
    closeTo({ name: "home" });
  }

  // Beside the index a nested page has its own way back, which Escape takes.
  const nested = wide && layout.page !== null && settingsParent(layout.page) !== null;
  const title = phonePage && layout.page ? pageTitle(layout.page, t) : t.settings;
  return (
    <div className="flex h-dvh flex-col bg-surface text-on-surface">
      <header className="flex h-14 shrink-0 items-center gap-2 border-b border-hairline px-2">
        <IconButton label={t.back} data-page-back={nested ? undefined : true} icon={<ArrowLeft />} onClick={leave} />
        <h1 className="min-w-0 truncate text-base font-semibold">
          <CrossFade stateKey={title}>{title}</CrossFade>
        </h1>
      </header>
      {wide ? (
        <div className="flex min-h-0 flex-1">
          <nav aria-label={t.settings} className="w-[300px] shrink-0 overflow-y-auto border-r border-hairline py-2">
            <WideIndex selected={layout.page && (settingsParent(layout.page) ?? layout.page)} />
          </nav>
          {layout.page ? (
            <main className="min-w-0 flex-1 overflow-y-auto">
              <PageView page={layout.page} titled />
            </main>
          ) : null}
        </div>
      ) : (
        <PhoneStack page={layout.page} />
      )}
    </div>
  );
}

/**
 * A phone shows the index or one page. Opening a page pushes it over what
 * opened it, as the Flutter phone layout pushes a route; going back lets it
 * leave and finds the page under it where it was.
 */
function PhoneStack({ page }: { page: SettingsPageId | null }) {
  const t = useT();
  const reduced = useReducedMotion();
  const parent = page && settingsParent(page);
  const layers = [parent, page].filter((p) => p !== null);
  return (
    <div className="relative min-h-0 flex-1">
      <nav aria-label={t.settings} inert={page !== null || undefined} className="absolute inset-0 overflow-y-auto px-4 py-2">
        <div className="mx-auto max-w-[640px]">
          <NarrowIndex />
        </div>
      </nav>
      <AnimatePresence initial={false}>
        {layers.map((layer) => (
          <motion.main
            key={layer}
            inert={layer !== page || undefined}
            className="absolute inset-0 overflow-y-auto bg-surface"
            variants={pageVariants(reduced)}
            initial="enter"
            animate="shown"
            exit="leave"
          >
            <PageView page={layer} titled={false} />
          </motion.main>
        ))}
      </AnimatePresence>
    </div>
  );
}

/**
 * One page. Beside the wide index another page cross-fades in place
 * (`StateCrossFade`): both share the slot while the old one fades out.
 */
function PageView({ page, titled }: { page: SettingsPageId; titled: boolean }) {
  const t = useT();
  const reduced = useReducedMotion();
  const parent = settingsParent(page);
  const Body = PAGE_BODIES[page];
  return (
    <div className="grid">
      <AnimatePresence initial={false}>
        <motion.div
          key={page}
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={transitionFor(TRANSITION.fast, reduced)}
          className={cn("w-full max-w-[640px] px-4 pb-8 [grid-area:1/1]", titled ? "pl-6" : "mx-auto")}
        >
          {titled ? <PageHeader leading={parent ? <BackTo page={parent} /> : undefined} title={pageTitle(page, t)} /> : null}
          <Body />
        </motion.div>
      </AnimatePresence>
    </div>
  );
}

/** The way up from a page inside [page], beside the wide index. */
function BackTo({ page }: { page: SettingsPageId }) {
  const t = useT();
  return <IconButton label={t.back} data-page-back icon={<ArrowLeft />} onClick={() => navigate({ name: "settings", page }, { replace: true })} />;
}

/** The phone index: who is signed in first, then every other page with its summary. */
function NarrowIndex() {
  const t = useT();
  const name = useAuth((s) => s.user?.name.trim() ?? "");
  const userId = useAuth((s) => s.user?.id ?? null);
  const version = useAuth((s) => s.user?.avatar ?? null);
  const src = useAvatarUrl(userId, version);
  return (
    <>
      <ul className="flex flex-col gap-0.5">
        <li className="border-b border-hairline pb-2">
          <IndexButton
            page="account"
            avatar={<UserAvatar name={name} src={src} size={36} fallback={name ? undefined : <User className="size-5" />} />}
            title={name || t.settingsAccount}
          />
        </li>
        {INDEX_PAGES.filter((p) => p.id !== "account").map((p) => (
          <li key={p.id} className="first-of-type:pt-2">
            <IndexButton page={p.id as IndexPageId} title={p.title(t)} />
          </li>
        ))}
      </ul>
      <WorkspaceIndex layout="narrow" />
    </>
  );
}

/** A row of the wide index. */
const WIDE_ROW =
  "flex h-10 items-center gap-3 rounded-sm px-3 text-left text-sm transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50";

/**
 * Each workspace's own settings, listed under the account's so that every
 * setting is reachable from here.
 */
function WorkspaceIndex({ layout }: { layout: "narrow" | "wide" }) {
  const t = useT();
  const workspaces = useWorkspaces();
  if (workspaces.length === 0) {
    return null;
  }
  return (
    <section className="mt-3 border-t border-hairline pt-4">
      <SectionLabel className="px-3 pb-2">{t.settingsWorkspaces}</SectionLabel>
      {workspaces.map((w) => {
        const open = () => navigate({ name: "workspaceSettings", workspaceId: w.id });
        return layout === "narrow" ? (
          <SettingsRow key={w.id} icon={Layers} title={w.name} onClick={open} />
        ) : (
          <button key={w.id} type="button" onClick={open} className={cn(WIDE_ROW, "w-full text-on-surface hover:bg-hover active:bg-pressed")}>
            <Layers aria-hidden className="size-[18px] shrink-0 text-on-surface-variant" />
            <span className="min-w-0 flex-1 truncate">{w.name}</span>
            <ChevronRight aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
          </button>
        );
      })}
    </section>
  );
}

function IndexButton({ page, title, avatar }: { page: IndexPageId; title: string; avatar?: React.ReactNode }) {
  const summary = usePageSummary(page);
  const Icon = PAGE_ICONS[page];
  return (
    <button
      type="button"
      onClick={() => openSettingsPage(page)}
      className="flex min-h-14 w-full items-center gap-4 rounded-md px-3 py-2.5 text-left transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
    >
      {avatar !== undefined ? (
        <span aria-hidden className="inline-flex shrink-0">
          {avatar}
        </span>
      ) : (
        <Icon aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
      )}
      <span className="flex min-w-0 flex-1 flex-col">
        <span className="truncate text-sm text-on-surface">{title}</span>
        {/* Two lines, as on Flutter: a French summary runs longer than a phone row. */}
        <span className="line-clamp-2 text-xs break-words text-on-surface-variant">{summary}</span>
      </span>
      <ChevronRight aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
    </button>
  );
}

/**
 * The wide index: names only, since the page itself is open beside it. The
 * open page is marked by the sidebar's sliding wash, so choosing a page moves
 * the highlight the way choosing a collection does.
 */
function WideIndex({ selected }: { selected: SettingsPageId | null }) {
  const t = useT();
  return (
    <>
      <WashSection selected={selected} rows={INDEX_PAGES.map((p) => p.id).join(",")}>
        <ul className="flex flex-col gap-0.5">
          {INDEX_PAGES.map((p) => {
            const Icon = PAGE_ICONS[p.id];
            const active = p.id === selected;
            return (
              <li key={p.id}>
                <button
                  type="button"
                  data-row-key={p.id}
                  aria-current={active ? "page" : undefined}
                  onClick={() => openSettingsPage(p.id)}
                  className={cn(
                    WIDE_ROW,
                    "relative mx-3 w-[calc(100%-1.5rem)]",
                    active ? "font-medium text-on-secondary-container" : "text-on-surface hover:bg-hover active:bg-pressed",
                  )}
                >
                  <Icon
                    aria-hidden
                    className={cn(
                      "size-[18px] shrink-0 transition-colors duration-150 ease-standard",
                      active ? "text-on-secondary-container" : "text-on-surface-variant",
                    )}
                  />
                  {p.title(t)}
                </button>
              </li>
            );
          })}
        </ul>
      </WashSection>
      <div className="px-3">
        <WorkspaceIndex layout="wide" />
      </div>
    </>
  );
}
