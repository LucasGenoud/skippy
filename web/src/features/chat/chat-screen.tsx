"use client";

import { useEffect, useRef, useState } from "react";
import { ArrowLeft, MessageSquarePlus, MessagesSquare, PencilLine, PencilOff, Settings } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade, Reveal } from "@/components/common/reveal";
import { showAppSnack } from "@/components/common/snack";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { isWorkspaceOwnedBy } from "@/lib/models/workspace";
import { closeTo, navigate } from "@/lib/router";
import { useActiveCollection, useAiIn, useAuth, useSession, useSettings, useSettingsController, useUi, useWorkspaces } from "@/lib/store/hooks";
import { serviceRunsIn } from "@/lib/store/settings-state";
import { useStoreSelector } from "@/lib/store/use-store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { chatAvailability, unavailableMessage, type ChatAvailability } from "./chat-availability";
import { ChatBubble } from "./chat-bubble";
import { ChatComposer } from "./chat-composer";
import { ChatReachPicker } from "./chat-reach-picker";
import { effectiveReach, homeOf, placeName, scopeOf, type ChatPlaces } from "./chat-reach";
import { ChatConversation, conversationFor, type ConversationState } from "./chat-conversation";

// Ask questions about your notes (`screens/chat_screen.dart`). Each turn the
// server retrieves the relevant notes, hands them to the workspace owner's
// LLM and streams the answer; the notes it drew from show as chips that open
// them. A turn can also create or change a note, offered back with an Undo.
// The conversation lives in memory for the session.

const RISE_PX = 12;

const selectTurns = (s: ConversationState) => s.turns;
const selectReach = (s: ConversationState) => s.reach;

export function ChatScreen() {
  const t = useT();
  const session = useSession();
  const settings = useSettingsController();
  const [conversation] = useState(() =>
    conversationFor(
      session,
      () =>
        new ChatConversation({
          api: session.api,
          reload: () => session.notes.load(),
          onUndoFailed: () => showAppSnack(t.chatUndoFailed, { kind: "danger" }),
        }),
    ),
  );
  const turns = useStoreSelector(conversation.store, selectTurns);
  const chosenReach = useStoreSelector(conversation.store, selectReach);
  const openWorkspaceId = useUi((s) => s.activeWorkspaceId);
  const collection = useActiveCollection();
  // A personal switch: a read-only turn answers a change request instead of making it.
  const readOnly = useSettings((s) => s.chatReadOnly);
  const workspaces = useWorkspaces();
  const userId = useAuth((s) => s.user?.id ?? null);

  // The chat reads the workspace being looked at, unless told otherwise.
  const places: ChatPlaces = { workspaces, workspace: workspaces.find((w) => w.id === openWorkspaceId) ?? null, collection };
  const reach = effectiveReach(chosenReach, places);
  const scope = homeOf(reach, places);
  const ai = useAiIn(scope?.id);
  const settingsLoaded = useSettings((s) => s.loaded);
  const searchReady = useSettings((s) => serviceRunsIn(s, ai, "search"));
  const availability = chatAvailability({ settingsLoaded, searchReady, ai });
  const role = scope && isWorkspaceOwnedBy(scope, userId) ? "owner" : "member";

  const [input, setInput] = useState("");
  const inputRef = useRef<HTMLTextAreaElement>(null);
  const busy = turns.at(-1)?.status === "streaming";
  const blocked = availability !== "ready" && availability !== "unknown";
  const reduced = useReducedMotion();

  useEffect(() => {
    inputRef.current?.focus();
  }, []);

  const send = (): void => {
    // Keep the caret in the field whatever happens, so the next question can follow.
    inputRef.current?.focus();
    if (blocked) {
      return;
    }
    if (conversation.send(input, scopeOf(reach, places, readOnly), placeName(reach, places))) {
      setInput("");
    }
  };

  const startOver = (): void => {
    conversation.clear();
    inputRef.current?.focus();
  };

  return (
    <div className="flex h-dvh flex-col bg-canvas">
      <header className="flex h-14 shrink-0 items-center gap-1 border-b border-hairline bg-surface px-2 sm:px-3">
        <IconButton label={t.back} data-page-back icon={<ArrowLeft />} onClick={() => closeTo({ name: "home" })} />
        <h1 className="min-w-0 flex-1 truncate pl-1 text-base font-semibold text-on-surface">{t.chatTitle}</h1>
        <IconButton
          label={t.readOnly}
          active={readOnly}
          icon={<CrossFade stateKey={readOnly}>{readOnly ? <PencilOff /> : <PencilLine />}</CrossFade>}
          onClick={() => settings.setChatReadOnly(!readOnly)}
        />
        <IconButton label={t.chatNew} icon={<MessageSquarePlus />} disabled={turns.length === 0} onClick={startOver} />
      </header>

      <div className="flex min-h-0 flex-1 flex-col-reverse overflow-y-auto">
        {/* column-reverse keeps the newest turn in view as answers grow; starting over fades the conversation out. */}
        <div className="relative mx-auto w-full max-w-[720px] px-4 pt-4 pb-2">
          <AnimatePresence initial={false} mode="popLayout">
            {turns.length === 0 ? (
              <motion.div
                key={blocked ? availability : "hint"}
                className="flex min-h-[50dvh] flex-col items-center justify-center text-center"
                initial={{ opacity: 0, y: RISE_PX }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, transition: transitionFor(TRANSITION.fast, reduced) }}
                transition={transitionFor(TRANSITION.slow, reduced)}
              >
                <MessagesSquare aria-hidden className="size-12 text-on-surface-variant/40" strokeWidth={1.25} />
                {blocked ? (
                  <Unavailable availability={availability} role={role} workspaceId={scope?.id ?? null} />
                ) : (
                  <p className="mt-4 max-w-sm text-sm text-on-surface-variant">{t.chatIntro}</p>
                )}
              </motion.div>
            ) : (
              <motion.div
                key="log"
                role="log"
                aria-live="polite"
                aria-label={t.chatConversation}
                exit={{ opacity: 0, transition: transitionFor(TRANSITION.fast, reduced) }}
              >
                {turns.map((turn) => (
                  <ChatBubble key={turn.id} turn={turn} onUndo={(id) => void conversation.undo(id)} />
                ))}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>

      <div className="mx-auto flex w-full max-w-[720px] shrink-0 flex-col gap-1.5 px-4 pt-1 pb-3">
        <Reveal>
          {blocked && turns.length > 0 ? (
            <p className="pb-2 text-xs text-on-surface-variant" role="status">
              {unavailableMessage(availability, role)}
            </p>
          ) : null}
        </Reveal>
        <div className="flex min-w-0">
          <ChatReachPicker reach={reach} places={places} readOnly={readOnly} onChange={(next) => conversation.setReach(next)} />
        </div>
        <ChatComposer
          value={input}
          onChange={setInput}
          onSend={send}
          onStop={() => conversation.stop()}
          busy={busy}
          disabled={blocked}
          readOnly={readOnly}
          inputRef={inputRef}
        />
      </div>
    </div>
  );
}

function Unavailable({ availability, role, workspaceId }: { availability: ChatAvailability; role: "owner" | "member"; workspaceId: string | null }) {
  const t = useT();
  const message = unavailableMessage(availability, role);
  const fix =
    role !== "owner"
      ? null
      : availability === "noProvider"
        ? { label: t.chatSetUpAi, go: () => navigate({ name: "settings", page: "ai-provider" }) }
        : availability === "switchedOff" && workspaceId
          ? { label: t.workspaceSettings, go: () => navigate({ name: "workspaceSettings", workspaceId }) }
          : null;
  return (
    <>
      <p className="mt-4 max-w-sm text-sm text-on-surface-variant" role="status">
        {message}
      </p>
      {fix ? (
        <Button variant="outline" className="mt-4" onClick={fix.go}>
          <Settings />
          {fix.label}
        </Button>
      ) : null}
    </>
  );
}
