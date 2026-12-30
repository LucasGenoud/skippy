"use client";

import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { ArrowLeft, Check, CircleAlert, CircleCheck, ExternalLink, Server, X } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { ButtonSpinner } from "./auth-frame";
import { LoginField } from "./login-field";
import { findServer, probeServer, type FoundServer, type ServerProbe } from "./server-probe";
import { displayUrl, serverCandidates } from "./server-url";

// "Where are your notes?" (`_ServerStep`): the saved servers to switch
// between, and a field that checks a new address while it is typed. Replaces
// the sign-in form in the same card rather than opening a dialog over it.

/** How long typing pauses before an address is checked. */
const PROBE_DEBOUNCE_MS = 400;

type Check =
  | { readonly state: "idle" }
  | { readonly state: "invalid" }
  | { readonly state: "checking" }
  | { readonly state: "found"; readonly url: string }
  /** It answers, but only its own page may use it. */
  | { readonly state: "closed"; readonly url: string }
  | { readonly state: "notFound" };

function checkOf(server: FoundServer | null): Check {
  if (server === null) {
    return { state: "notFound" };
  }
  return { state: server.answer === "skippy" ? "found" : "closed", url: server.url };
}

interface ServerStepProps {
  activeUrl: string;
  savedUrls: readonly string[];
  /** The server this page would use with nothing saved. */
  defaultUrl: string;
  onSelect(url: string): void;
  onAdd(url: string): void;
  onRemove(url: string): void;
  onBack(): void;
  probe?: ServerProbe;
}

export function ServerStep({ activeUrl, savedUrls, defaultUrl, onSelect, onAdd, onRemove, onBack, probe = probeServer }: ServerStepProps) {
  const t = useT();
  const [value, setValue] = useState("");
  const [check, setCheck] = useState<Check>({ state: "idle" });
  // The check for the current value, so a submit can wait on it; bumped on every edit.
  const pending = useRef<{ value: string; result: Promise<FoundServer | null> } | null>(null);
  const canRemove = savedUrls.length > 1;

  const run = (input: string): Promise<FoundServer | null> => {
    if (pending.current?.value === input) {
      return pending.current.result;
    }
    const candidates = serverCandidates(input);
    if (candidates.length === 0) {
      setCheck({ state: "invalid" });
      return Promise.resolve(null);
    }
    setCheck({ state: "checking" });
    const result = findServer(candidates, probe).then((server) => {
      if (pending.current?.value === input) {
        setCheck(checkOf(server));
      }
      return server;
    });
    pending.current = { value: input, result };
    return result;
  };

  // Check what was typed once typing pauses.
  useEffect(() => {
    if (value.trim() === "") {
      return;
    }
    const timer = setTimeout(() => void run(value), PROBE_DEBOUNCE_MS);
    return () => clearTimeout(timer);
    // `run` reads the latest props itself; the value is what restarts the wait.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [value]);

  const submit = async (event: FormEvent): Promise<void> => {
    event.preventDefault();
    if (value.trim() === "") {
      setCheck({ state: "invalid" });
      return;
    }
    // A second press on an address nothing answers at saves it anyway.
    const candidates = serverCandidates(value);
    if (check.state === "notFound" && candidates.length > 0) {
      onAdd(candidates[0]!);
      return;
    }
    const input = value;
    const found = await run(input);
    if (found?.answer === "skippy" && pending.current?.value === input) {
      onAdd(found.url);
    }
  };

  const showDefault = defaultUrl !== "" && !savedUrls.includes(defaultUrl);
  return (
    <div className="flex flex-col">
      <div className="flex items-center gap-1">
        <IconButton label={t.back} icon={<ArrowLeft />} onClick={onBack} className="-ml-2" />
        <h2 className="text-xl font-semibold text-on-surface">{t.serverStepTitle}</h2>
      </div>

      <h3 className="mt-5 mb-2 text-xs font-medium text-on-surface-variant">{t.savedServers}</h3>
      <ul aria-label={t.savedServers} className="flex flex-col gap-0.5">
        {savedUrls.map((url) => {
          const active = url === activeUrl;
          return (
            <li key={url} className={cn("flex items-center gap-0.5 rounded-md pr-1", active ? "bg-hover" : "hover:bg-hover")}>
              <button
                type="button"
                aria-current={active || undefined}
                className="flex min-h-10 min-w-0 flex-1 items-center gap-3 rounded-md px-2 text-left text-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
                onClick={() => onSelect(url)}
              >
                <Check aria-hidden className={cn("size-[18px] shrink-0 text-primary", !active && "invisible")} />
                <span className={cn("truncate text-on-surface", active && "font-semibold")}>{displayUrl(url)}</span>
                {url === defaultUrl ? <span className="shrink-0 text-xs text-on-surface-variant">{t.colorDefault}</span> : null}
              </button>
              {canRemove && !active ? <IconButton size="sm" label={t.remove} icon={<X className="size-4" />} onClick={() => onRemove(url)} /> : null}
            </li>
          );
        })}
        {showDefault ? (
          <li className="rounded-md hover:bg-hover">
            <button
              type="button"
              className="flex min-h-10 w-full items-center gap-3 rounded-md px-2 text-left text-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
              onClick={() => onAdd(defaultUrl)}
            >
              <Server aria-hidden className="size-[18px] shrink-0 text-on-surface-variant" />
              <span className="truncate text-on-surface">{t.serverUseThis(displayUrl(defaultUrl))}</span>
            </button>
          </li>
        ) : null}
      </ul>

      <form onSubmit={submit} noValidate className="mt-5 flex flex-col">
        <LoginField
          label={t.serverAddLabel}
          icon={Server}
          type="url"
          inputMode="url"
          autoComplete="url"
          autoCapitalize="none"
          spellCheck={false}
          placeholder="https://notes.example.com"
          value={value}
          onChange={(e) => {
            setValue(e.target.value);
            pending.current = null;
            setCheck({ state: "idle" });
          }}
        />
        <div role="status" className="pt-2 text-xs">
          <CrossFade stateKey={check.state}>
            <AddressStatus check={check} />
          </CrossFade>
        </div>
        {check.state === "closed" ? (
          <Button asChild size="lg" className="mt-4 w-full">
            <a href={check.url}>
              <ExternalLink />
              {t.serverOpen(displayUrl(check.url))}
            </a>
          </Button>
        ) : (
          <Button type="submit" size="lg" className="mt-4 w-full" disabled={check.state === "checking"}>
            {check.state === "notFound" ? t.serverAddAnyway : t.serverUseThisServer}
          </Button>
        )}
      </form>
    </div>
  );
}

/** The line under the address field: a hint, or what checking it found. */
function AddressStatus({ check }: { check: Check }) {
  const t = useT();
  const line = (icon: ReactNode, text: string, tone: string) => (
    <span className={cn("inline-flex items-center gap-1.5", tone)}>
      {icon}
      {text}
    </span>
  );
  switch (check.state) {
    case "idle":
      return line(null, t.serverAddressHint, "text-on-surface-variant");
    case "invalid":
      return line(<CircleAlert aria-hidden className="size-4" />, t.serverUrlInvalid, "text-error");
    case "checking":
      return line(<ButtonSpinner />, t.serverChecking, "text-on-surface-variant");
    case "found":
      return line(<CircleCheck aria-hidden className="size-4" />, t.serverFound(displayUrl(check.url)), "text-primary");
    case "closed":
      return line(<CircleAlert aria-hidden className="size-4 shrink-0" />, t.serverClosed(displayUrl(check.url)), "text-on-surface-variant");
    case "notFound":
      return line(<CircleAlert aria-hidden className="size-4" />, t.serverNoSkippy, "text-error");
  }
}
