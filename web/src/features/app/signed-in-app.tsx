"use client";

import { useRoute } from "@/lib/router";
import { SessionProvider, useSettings } from "@/lib/store/hooks";
import type { Session } from "@/lib/store/session";
import { ShortcutHelpHost } from "@/features/shell";
import { LanguageSync } from "./language-sync";
import { SessionLifecycle } from "./lifecycle";
import { RouteOutlet } from "./route-outlet";
import { ThemeSync } from "./theme-sync";

function SignedInTheme() {
  const mode = useSettings((s) => s.themeMode);
  const accent = useSettings((s) => s.accentColor);
  const font = useSettings((s) => s.font);
  return <ThemeSync accent={accent} mode={mode} font={font} />;
}

export function SignedInApp({ session }: { session: Session }) {
  const route = useRoute();
  return (
    <SessionProvider session={session}>
      <SignedInTheme />
      <LanguageSync />
      <SessionLifecycle session={session} />
      <RouteOutlet route={route} />
      {/* Once for every route: Settings > About opens it too. */}
      <ShortcutHelpHost />
    </SessionProvider>
  );
}
