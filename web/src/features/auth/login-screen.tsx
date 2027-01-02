"use client";

import { useCallback, useEffect, useRef, useState, type FormEvent, type KeyboardEvent, type RefObject } from "react";
import { KeyRound, LogIn, Mail, User, UserPlus } from "@/lib/theme/material-icons";
import { motion, AnimatePresence, useReducedMotion } from "motion/react";
import { AutoHeight } from "@/components/common/auto-height";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { CrossFade, Reveal } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { useT } from "@/lib/i18n";
import type { StarterContent } from "@/lib/state/starter-notes";
import { useAuth, useAuthController } from "@/lib/store/hooks";
import { AuthFrame, ButtonSpinner } from "./auth-frame";
import { ForgotPasswordDialog } from "./forgot-password-dialog";
import { firstInvalidField, nextOnEnter, validateLogin, type FieldErrors, type LoginField as Field, type LoginMode } from "./form-rules";
import { LoginField, PasswordField, RevealPasswordButton, usePasswordVisibility } from "./login-field";
import { ServerStatus, type Reachability } from "./server-status";
import { ServerStep } from "./server-step";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

// Sign in or create an account (`screens/login_screen.dart`), on whichever
// server is picked underneath. A previously signed-in user never lands here
// while offline: the auth store opens the app from the cached profile.

const HTTP_UNAUTHORIZED = 401;
const HTTP_CONFLICT = 409;

/** What the active server said when asked for its capabilities. */
interface ServerProbe {
  readonly url: string;
  readonly reachable: boolean;
  /** It can email a reset link (depends on the deployment's mail setup). */
  readonly passwordReset: boolean;
  /** The identity provider's name when the server offers single sign-on. */
  readonly ssoName: string | null;
  /** False where the server signs in with single sign-on only. */
  readonly passwordLogin: boolean;
  /** False where the server takes no new accounts. */
  readonly registration: boolean;
}

/** What the sign-in card shows: the form, or the server list. */
type Pane = "signIn" | "servers";

/** What the sign-in screen offers on the active server. */
interface ServerOffer {
  /** Asks the active server again. */
  retry(): void;
  readonly reachability: Reachability;
  readonly passwordReset: boolean;
  readonly ssoName: string | null;
  readonly passwordLogin: boolean;
  readonly registration: boolean;
}

/** Asks the active server what it offers, once per server switch. */
function useServerProbe(): ServerOffer {
  const auth = useAuthController();
  const activeUrl = useAuth((s) => s.activeUrl);
  const [probe, setProbe] = useState<ServerProbe | null>(null);
  // Bumped by a retry, so the probe runs again for the same server.
  const [attempt, setAttempt] = useState(0);
  const retry = useCallback(() => {
    setProbe(null);
    setAttempt((n) => n + 1);
  }, []);

  useEffect(() => {
    let current = true;
    auth.api.fetchCapabilities().then(
      (caps) =>
        current && setProbe({ url: activeUrl, reachable: true, passwordReset: caps.passwordReset, ssoName: caps.ssoName, passwordLogin: caps.passwordLogin, registration: caps.registration }),
      // Unreachable, or too old to answer: no reset link. Signing in reports the failure itself.
      () => current && setProbe({ url: activeUrl, reachable: false, passwordReset: false, ssoName: null, passwordLogin: true, registration: true }),
    );
    return () => {
      current = false;
    };
  }, [auth, activeUrl, attempt]);

  if (probe === null || probe.url !== activeUrl) {
    return { retry, reachability: "checking", passwordReset: false, ssoName: null, passwordLogin: true, registration: true };
  }
  return {
    retry,
    reachability: probe.reachable ? "reachable" : "unreachable",
    passwordReset: probe.passwordReset,
    ssoName: probe.ssoName,
    passwordLogin: probe.passwordLogin,
    registration: probe.registration,
  };
}

export function LoginScreen() {
  const t = useT();
  const auth = useAuthController();
  const busy = useAuth((s) => s.busy);
  const error = useAuth((s) => s.error);
  const errorStatus = useAuth((s) => s.errorStatus);
  const activeUrl = useAuth((s) => s.activeUrl);
  const savedUrls = useAuth((s) => s.savedUrls);
  const { retry, reachability, passwordReset, ssoName, passwordLogin, registration } = useServerProbe();
  const [pane, setPane] = useState<Pane>("signIn");
  const fade = transitionFor(TRANSITION.fast, useReducedMotion());

  const [chosenMode, setMode] = useState<LoginMode>("signIn");
  const mode: LoginMode = registration ? chosenMode : "signIn";
  // Someone back from the reset page only has the password left to type.
  const [prefill] = useState(() => auth.state.prefillEmail);
  const [name, setName] = useState("");
  const [email, setEmail] = useState(prefill ?? "");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [errors, setErrors] = useState<FieldErrors>({});
  const [forgotOpen, setForgotOpen] = useState(false);
  // Whether a new account also gets the demo workspace.
  const [starter, setStarter] = useState<StarterContent>("welcome");
  // The page is on its way to the identity provider.
  const [leaving, setLeaving] = useState(false);
  const visibility = usePasswordVisibility();

  const nameRef = useRef<HTMLInputElement>(null);
  const emailRef = useRef<HTMLInputElement>(null);
  const passwordRef = useRef<HTMLInputElement>(null);
  const confirmRef = useRef<HTMLInputElement>(null);
  const focus = (field: Field): void => {
    const refs: Record<Field, RefObject<HTMLInputElement | null>> = { name: nameRef, email: emailRef, password: passwordRef, confirm: confirmRef };
    refs[field].current?.focus();
  };

  const creating = mode === "create";

  useEffect(() => {
    if (prefill !== null) {
      auth.setPrefillEmail(null);
    }
  }, [auth, prefill]);

  // The first field to fill takes focus, and again whenever the mode changes.
  useEffect(() => {
    if (mode === "create") {
      nameRef.current?.focus();
    } else if (prefill) {
      passwordRef.current?.focus();
    } else {
      emailRef.current?.focus();
    }
  }, [mode, prefill, pane]);

  const switchMode = (next: string): void => {
    if (next !== "signIn" && next !== "create") {
      return;
    }
    setMode(next);
    setErrors({});
    auth.clearError();
  };

  /** A keystroke clears that field's inline error and a rejection's outline. */
  const edited = (field: Field): void => {
    if (errors[field] !== undefined) {
      setErrors((current) => ({ ...current, [field]: undefined }));
    }
    if (auth.state.errorStatus !== null) {
      auth.clearError();
    }
  };

  /** Enter moves to the next field, as the Flutter form does; the last one submits. */
  const onEnter = (event: KeyboardEvent<HTMLInputElement>): void => {
    if (event.key !== "Enter" || event.nativeEvent.isComposing) {
      return;
    }
    const next = nextOnEnter(mode, event.currentTarget.name as Field);
    if (next === "submit") {
      return;
    }
    event.preventDefault();
    focus(next);
  };

  const submit = async (event: FormEvent): Promise<void> => {
    event.preventDefault();
    if (busy) {
      return;
    }
    const found = validateLogin(mode, { name, email, password, confirm });
    const first = firstInvalidField(found);
    setErrors(found);
    if (first !== null) {
      focus(first);
      return;
    }
    if (creating) {
      await auth.registerAccount(name.trim(), email.trim(), password, { starter });
    } else {
      await auth.signIn(email.trim(), password);
    }
  };

  const emailRejected = errorStatus === HTTP_UNAUTHORIZED || errorStatus === HTTP_CONFLICT;
  const passwordRejected = errorStatus === HTTP_UNAUTHORIZED;
  const passwordToggle = <RevealPasswordButton shown={visibility.shown} onToggle={visibility.toggle} />;

  const signInWithSso = (): void => {
    setLeaving(true);
    void auth.signInWithSso().catch(() => setLeaving(false));
  };

  const showPane = (next: Pane): void => {
    auth.clearError();
    setPane(next);
  };

  /** Switches server from the list and returns to the form. */
  const switchServer = (apply: (url: string) => void, url: string): void => {
    setPane("signIn");
    apply(url);
  };

  return (
    <AuthFrame>
      <AutoHeight inset>
        <AnimatePresence mode="wait" initial={false}>
          <motion.div key={pane} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={fade}>
            {pane === "servers" ? (
              <ServerStep
                activeUrl={activeUrl}
                savedUrls={savedUrls}
                defaultUrl={auth.defaultUrl()}
                onSelect={(url) => switchServer((u) => auth.setActiveUrl(u), url)}
                onAdd={(url) => switchServer((u) => auth.addUrl(u), url)}
                onRemove={(url) => auth.removeUrl(url)}
                onBack={() => showPane("signIn")}
              />
            ) : (
              <>
                <div className="mb-5">
                  <ServerStatus url={activeUrl} reachability={reachability} busy={busy} onChange={() => showPane("servers")} onRetry={retry} />
                </div>
                {passwordLogin ? (
                  <form onSubmit={submit} noValidate aria-label={creating ? t.createAccount : t.signIn}>
                    <Reveal>
                      {registration ? (
                        <div className="pb-5">
                          <Tabs value={mode} onValueChange={switchMode}>
                            <TabsList className="w-full">
                              <TabsTrigger value="signIn" disabled={busy}>
                                {t.signIn}
                              </TabsTrigger>
                              <TabsTrigger value="create" disabled={busy}>
                                {t.createAccount}
                              </TabsTrigger>
                            </TabsList>
                          </Tabs>
                        </div>
                      ) : null}
                    </Reveal>

                    <div>
                      <Reveal>
                        {creating ? (
                          <div className="pb-4">
                            <LoginField
                              ref={nameRef}
                              label={t.accountFullName}
                              icon={User}
                              placeholder={t.placeholderName}
                              autoComplete="name"
                              autoCapitalize="words"
                              value={name}
                              error={errors.name}
                              onChange={(e) => {
                                setName(e.target.value);
                                edited("name");
                              }}
                              name="name"
                              onKeyDown={onEnter}
                            />
                          </div>
                        ) : null}
                      </Reveal>

                      <LoginField
                        ref={emailRef}
                        label={t.accountEmail}
                        icon={Mail}
                        placeholder={t.placeholderEmail}
                        type="email"
                        inputMode="email"
                        // Password managers pair `username` with `current-password`; marking
                        // sign-in as plain email makes some treat it as a contact field.
                        autoComplete={creating ? "email" : "username"}
                        autoCapitalize="none"
                        spellCheck={false}
                        value={email}
                        error={errors.email}
                        rejected={emailRejected}
                        onChange={(e) => {
                          setEmail(e.target.value);
                          edited("email");
                        }}
                        name="email"
                        onKeyDown={onEnter}
                      />

                      <div className="mt-4">
                        <PasswordField
                          ref={passwordRef}
                          label={t.accountPassword}
                          placeholder={creating ? t.placeholderNewPassword : t.placeholderPassword}
                          shown={visibility.shown}
                          autoComplete={creating ? "new-password" : "current-password"}
                          value={password}
                          error={errors.password}
                          rejected={passwordRejected}
                          trailing={passwordToggle}
                          onChange={(e) => {
                            setPassword(e.target.value);
                            edited("password");
                          }}
                          name="password"
                          onKeyDown={onEnter}
                        />
                      </div>

                      {/* Only while signing in, and only where the server can send the mail. */}
                      <Reveal>
                        {!creating && passwordReset ? (
                          <div className="flex justify-end pt-1">
                            <Button type="button" variant="link" size="sm" className="h-7 px-0" disabled={busy} onClick={() => setForgotOpen(true)}>
                              {t.forgotPassword}
                            </Button>
                          </div>
                        ) : null}
                      </Reveal>

                      <Reveal>
                        {creating ? (
                          <div className="pt-4">
                            <PasswordField
                              ref={confirmRef}
                              label={t.confirmPassword}
                              placeholder={t.placeholderConfirmPassword}
                              shown={visibility.shown}
                              autoComplete="new-password"
                              value={confirm}
                              error={errors.confirm}
                              onChange={(e) => {
                                setConfirm(e.target.value);
                                edited("confirm");
                              }}
                              name="confirm"
                              onKeyDown={onEnter}
                            />
                          </div>
                        ) : null}
                      </Reveal>

                      {/* Only when creating an account: a Demo workspace beside the welcome notes. */}
                      <Reveal>
                        {creating ? (
                          <div className="pt-3">
                            <label
                              htmlFor="login-demo"
                              className="flex cursor-pointer items-start gap-[7px] rounded-md py-2 pr-3 pl-[11px] transition-colors duration-150 ease-standard hover:bg-hover"
                            >
                              {/* Box centred on the fields' icon column, text on their text column. */}
                              <Checkbox
                                id="login-demo"
                                className="mt-px"
                                checked={starter === "demo"}
                                disabled={busy}
                                onCheckedChange={(on) => setStarter(on === true ? "demo" : "welcome")}
                              />
                              <span className="flex min-w-0 flex-col">
                                <span className="text-sm text-on-surface">{t.loginDemoItems}</span>
                                <span className="text-xs text-on-surface-variant">{t.loginDemoItemsHint}</span>
                              </span>
                            </label>
                          </div>
                        ) : null}
                      </Reveal>

                      <AnimatedFormError message={error} />

                      {/* The tab switch and the busy spinner trade the button's icon and label in place. */}
                      <Button type="submit" size="lg" className="mt-6 w-full" disabled={busy}>
                        <CrossFade stateKey={`${mode}-${busy}`} className="justify-items-center">
                          <span className="inline-flex items-center gap-2">
                            {busy ? <ButtonSpinner /> : creating ? <UserPlus /> : <LogIn />}
                            {creating ? t.createAccount : t.signIn}
                          </span>
                        </CrossFade>
                      </Button>
                    </div>
                  </form>
                ) : null}

                {ssoName !== null ? (
                  <div className={passwordLogin ? undefined : "flex flex-col"}>
                    {passwordLogin ? (
                      <div className="flex items-center gap-3 py-4" role="separator">
                        <span className="h-px flex-1 bg-outline-variant" />
                        <span className="text-xs text-on-surface-variant">{t.or}</span>
                        <span className="h-px flex-1 bg-outline-variant" />
                      </div>
                    ) : (
                      <>
                        <p className="text-center text-sm text-on-surface-variant">{t.ssoHint(ssoName)}</p>
                        <AnimatedFormError message={error} />
                        <div className="h-6" />
                      </>
                    )}
                    <Button type="button" variant="outline" size="lg" className="w-full" disabled={busy || leaving} onClick={signInWithSso}>
                      {!passwordLogin && (busy || leaving) ? <ButtonSpinner /> : <KeyRound />}
                      {t.ssoContinue(ssoName)}
                    </Button>
                  </div>
                ) : null}
              </>
            )}
          </motion.div>
        </AnimatePresence>
      </AutoHeight>

      <ForgotPasswordDialog
        open={forgotOpen}
        onOpenChange={setForgotOpen}
        initialEmail={email.trim()}
        request={(address) => auth.requestPasswordReset(address)}
      />
    </AuthFrame>
  );
}
