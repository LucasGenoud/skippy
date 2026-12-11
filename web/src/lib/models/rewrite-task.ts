import { L10n } from "@/lib/i18n";
import { asObject, str } from "@/lib/util/json";

/** One user-configurable AI action shown in note menus. */
export interface NoteRewriteTask {
  readonly id: string;
  readonly name: string;
  readonly prompt: string;
}

export function parseRewriteTask(json: unknown): NoteRewriteTask | null {
  const map = asObject(json);
  if (!map) {
    return null;
  }
  const id = str(map.id).trim();
  const name = str(map.name).trim();
  const prompt = str(map.prompt).trim();
  if (!id || !name || !prompt) {
    return null;
  }
  return { id, name, prompt };
}

/** The empty id no parsed task has, so a free-text task meets no saved one. */
const FREE_TEXT_TASK_ID = "";

/** An instruction written for one rewrite rather than saved in settings. */
export function freeTextRewriteTask(instruction: string): NoteRewriteTask {
  return { id: FREE_TEXT_TASK_ID, name: instruction, prompt: instruction };
}

export function isFreeTextTask(task: NoteRewriteTask): boolean {
  return task.id === FREE_TEXT_TASK_ID;
}

export const DEFAULT_REWRITE_TASKS: readonly NoteRewriteTask[] = [
  {
    id: "concise",
    name: "Make concise",
    prompt: "Clean up this note and make it concise. Preserve every important fact, intent, and task; do not add new information.",
  },
  {
    id: "grammar",
    name: "Fix grammar",
    prompt: "Fix grammar, spelling, punctuation, and syntax only. Do not summarize, rephrase for style, add information, remove information, or change tone.",
  },
];

/**
 * The name to show: a stock task still under its stock name in the shown
 * language, one the user renamed as they wrote it.
 */
export function rewriteTaskLabel(task: NoteRewriteTask): string {
  if (isFreeTextTask(task)) {
    return L10n.current.rewriteCustomDone;
  }
  const stock = DEFAULT_REWRITE_TASKS.some((t) => t.id === task.id && t.name === task.name);
  return stock ? L10n.current.rewriteTaskName(task.id) : task.name;
}
