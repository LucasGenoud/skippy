"use client";

import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { ArrowLeft, ChevronRight, User } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { PageHeader } from "@/components/common/page-header";
import { WashSection } from "@/features/shell/sidebar-row";
import { CrossFade } from "@/components/common/reveal";
import { UserAvatar } from "@/components/common/user-avatar";
import { useT } from "@/lib/i18n";
import { closeTo, navigate, SETTINGS_PAGES, type SettingsPageId } from "@/lib/router";
import { useAuth, useAvatarUrl } from "@/lib/store";
import { pageVariants, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { cn } from "cn";
import { AboutPage } from "./about/about-page";
import { AccountPage } from "./account/account-page";
import { AiPage } from "./ai/ai-page";
import { AppearancePage } from "./appearance/appearance-page";
import { DataPage } from "./data/data-page";
import { mediaMatches, SPLIT_QUERY, useMediaQuery } from "@/hooks/use-media-query";
import { PAGE_ICONS, pageTitle, usePageSummary } from "./pages";
import { RemindersPage } from "./reminders/reminders-page";
import { SharingPage } from "./sharing/sharing-page";

const PAGE_BODIES: Record<SettingsPageId, () => React.JSX.Element | null> = {
  account: AccountPage,
  appearance: AppearancePage,
  reminders: RemindersPage,
  ai: AiPage,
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
 */
export function SettingsScreen({ page }: { page?: SettingsPageId }) {
  const t = useT();
  const wide = useMediaQuery(SPLIT_QUERY);
  const layout = settingsLayout(page, wide);
  const phonePage = !wide && layout.page !== null;

  function open(next: SettingsPageId) {
    // Beside the index a page swaps in place; on a phone it is a step deeper.
    navigate({ name: "settings", page: next }, { replace: mediaMatches(SPLIT_QUERY) });
  }

  function leave() {
    if (phonePage) {
      closeTo({ name: "settings", page: null });
      return;
    }
    closeTo({ name: "home" });
  }

  const title = phonePage && layout.page ? pageTitle(layout.page) : t.settings;
  return (
    <div className="flex h-dvh flex-col bg-surface text-on-surface">
      <header className="flex h-14 shrink-0 items-center gap-2 border-b border-hairline px-2">
        <IconButton label={t.back} data-page-back icon={<ArrowLeft />} onClick={leave} />
        <h1 className="min-w-0 truncate text-base font-semibold">
          <CrossFade stateKey={title}>{title}</CrossFade>
        </h1>
      </header>
      {wide ? (
        <div className="flex min-h-0 flex-1">
          <nav aria-label={t.settings} className="w-[300px] shrink-0 overflow-y-auto border-r border-hairline py-2">
            <WideIndex selected={layout.page} onOpen={open} />
          </nav>
          {layout.page ? (
            <main className="min-w-0 flex-1 overflow-y-auto">
              <PageView page={layout.page} titled />
            </main>
          ) : null}
        </div>
      ) : (
        <PhoneStack page={layout.page} onOpen={open} />
      )}
    </div>
  );
}

/**
 * A phone shows the index or one page. Opening a page pushes it over the
 * index, as the Flutter phone layout pushes a route; going back lets it
 * leave and finds the index where it was.
 */
function PhoneStack({ page, onOpen }: { page: SettingsPageId | null; onOpen: (page: SettingsPageId) => void }) {
  const t = useT();
  const reduced = useReducedMotion();
  return (
    <div className="relative min-h-0 flex-1">
      <nav aria-label={t.settings} inert={page !== null || undefined} className="absolute inset-0 overflow-y-auto px-4 py-2">
        <div className="mx-auto max-w-[640px]">
          <NarrowIndex onOpen={onOpen} />
        </div>
      </nav>
      <AnimatePresence initial={false}>
        {page ? (
          <motion.main
            key={page}
            className="absolute inset-0 overflow-y-auto bg-surface"
            variants={pageVariants(reduced)}
            initial="enter"
            animate="shown"
            exit="leave"
          >
            <PageView page={page} titled={false} />
          </motion.main>
        ) : null}
      </AnimatePresence>
    </div>
  );
}

/**
 * One page. Beside the wide index another page cross-fades in place
 * (`StateCrossFade`): both share the slot while the old one fades out.
 */
function PageView({ page, titled }: { page: SettingsPageId; titled: boolean }) {
  const reduced = useReducedMotion();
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
          {titled ? <PageHeader title={pageTitle(page)} /> : null}
          <Body />
        </motion.div>
      </AnimatePresence>
    </div>
  );
}

/** The phone index: who is signed in first, then every other page with its summary. */
function NarrowIndex({ onOpen }: { onOpen: (page: SettingsPageId) => void }) {
  const t = useT();
  const name = useAuth((s) => s.user?.name.trim() ?? "");
  const userId = useAuth((s) => s.user?.id ?? null);
  const version = useAuth((s) => s.user?.avatar ?? null);
  const src = useAvatarUrl(userId, version);
  return (
    <ul className="flex flex-col gap-0.5">
      <li className="border-b border-hairline pb-2">
        <IndexButton
          page="account"
          onOpen={onOpen}
          avatar={<UserAvatar name={name} src={src} size={36} fallback={name ? undefined : <User className="size-5" />} />}
          title={name || t.settingsAccount}
        />
      </li>
      {SETTINGS_PAGES.filter((p) => p.id !== "account").map((p) => (
        <li key={p.id} className="first-of-type:pt-2">
          <IndexButton page={p.id} onOpen={onOpen} title={p.title} />
        </li>
      ))}
    </ul>
  );
}

function IndexButton({
  page,
  onOpen,
  title,
  avatar,
}: {
  page: SettingsPageId;
  onOpen: (page: SettingsPageId) => void;
  title: string;
  avatar?: React.ReactNode;
}) {
  const summary = usePageSummary(page);
  const Icon = PAGE_ICONS[page];
  return (
    <button
      type="button"
      onClick={() => onOpen(page)}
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
function WideIndex({ selected, onOpen }: { selected: SettingsPageId | null; onOpen: (page: SettingsPageId) => void }) {
  useT(); // the page names follow the language
  return (
    <WashSection selected={selected} rows={SETTINGS_PAGES.map((p) => p.id).join(",")}>
      <ul className="flex flex-col gap-0.5">
        {SETTINGS_PAGES.map((p) => {
          const Icon = PAGE_ICONS[p.id];
          const active = p.id === selected;
          return (
            <li key={p.id}>
              <button
                type="button"
                data-row-key={p.id}
                aria-current={active ? "page" : undefined}
                onClick={() => onOpen(p.id)}
                className={cn(
                  "relative mx-3 flex h-10 w-[calc(100%-1.5rem)] items-center gap-3 rounded-sm px-3 text-left text-sm transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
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
                {p.title}
              </button>
            </li>
          );
        })}
      </ul>
    </WashSection>
  );
}
