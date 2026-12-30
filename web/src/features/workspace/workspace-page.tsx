"use client";

import type { ReactNode } from "react";
import { ArrowLeft } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { useT } from "@/lib/i18n";
import { closeTo, type Route } from "@/lib/router";

/** A full page with a back button, shared by the workspace's settings, AI and stats. */
export function WorkspacePage({
  title,
  subtitle,
  parent = { name: "home" },
  children,
}: {
  title: string;
  subtitle?: string;
  parent?: Route;
  children: ReactNode;
}) {
  const t = useT();
  return (
    <div className="flex h-dvh flex-col bg-surface text-on-surface">
      <header className="flex h-14 shrink-0 items-center gap-2 border-b border-hairline px-2">
        <IconButton label={t.back} data-page-back icon={<ArrowLeft />} onClick={() => closeTo(parent)} />
        <div className="flex min-w-0 flex-col">
          <h1 className="truncate text-base leading-5 font-semibold">{title}</h1>
          {subtitle ? <span className="truncate text-xs text-on-surface-variant">{subtitle}</span> : null}
        </div>
      </header>
      <main className="min-h-0 flex-1 overflow-y-auto">
        <div className="mx-auto max-w-[640px] px-4 pt-2 pb-8">{children}</div>
      </main>
    </div>
  );
}
