// Coloured text inside a markdown note, ported from `state/text_color.dart`:
// a link whose target names the colours.
//
//   [text](color:red)
//   [text](highlight:yellow)
//   [text](color:red,highlight:yellow)
//
// Anywhere else it still reads as its text. The server only reads the syntax,
// to keep it out of search and the LLM.

/** The colours text and its background can take. Names are stored in notes: never rename one. */
export const TEXT_TINTS = ["red", "orange", "yellow", "green", "blue", "purple", "pink"] as const;
export type TextTint = (typeof TEXT_TINTS)[number];

/** What a tint is put on. */
export type TintTarget = "text" | "background";

/** The colours one stretch of text carries. */
export type TextTints = Readonly<Record<TintTarget, TextTint | null>>;

interface TextSelection {
  readonly text: string;
  readonly start: number;
  readonly end: number;
}

const TEXT_SCHEME = "color";
const BACKGROUND_SCHEME = "highlight";
const NO_TINTS: TextTints = { text: null, background: null };

const ONE_TINT = `(?:${TEXT_SCHEME}|${BACKGROUND_SCHEME}):(?:${TEXT_TINTS.join("|")})`;
const TINT_TARGET = `${ONE_TINT}(?:,${ONE_TINT})?`;
/** One coloured stretch: its text, then its colours. */
const TINT_SOURCE = `\\[([^\\[\\]\\n]+)\\]\\((${TINT_TARGET})\\)`;
const WHOLE_TOKEN = new RegExp(`^${TINT_SOURCE}$`);
const WHOLE_TARGET = new RegExp(`^${TINT_TARGET}$`);
const tintPattern = (): RegExp => new RegExp(TINT_SOURCE, "g");

/**
 * What cannot go inside a coloured stretch, and so splits one: the link forms,
 * code holding brackets, stray brackets, and a table's cell walls.
 */
const UNPAINTABLE = /`[^`\n]*[[\]|][^`\n]*`|!?\[\[[^\]\n]*\]\]|!?\[[^[\]\n]*\]\([^()\n]*\)|[[\]|]/g;

/** A line's list, task, quote and heading markers, which must stay in front. */
const LINE_MARKERS = /^\s*(?:(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?|>\s?|#{1,6}\s+)*/;

/** The colours a link target such as `color:red,highlight:yellow` names, or null for any other target. */
export function parseTints(target: string): TextTints | null {
  if (!WHOLE_TARGET.test(target)) {
    return null;
  }
  let tints = NO_TINTS;
  for (const part of target.split(",")) {
    const [scheme, name] = part.split(":") as [string, TextTint];
    tints = { ...tints, [scheme === TEXT_SCHEME ? "text" : "background"]: name };
  }
  return tints;
}

function token(label: string, tints: TextTints): string {
  const target = [tints.text && `${TEXT_SCHEME}:${tints.text}`, tints.background && `${BACKGROUND_SCHEME}:${tints.background}`].filter(Boolean).join(",");
  return target ? `[${label}](${target})` : label;
}

/** [text] with each coloured stretch reduced to its words. */
export function plainTints(text: string): string {
  return text.replace(tintPattern(), (_, label: string) => label);
}

/**
 * Puts [tint] on the selection, or takes it off when null, and says where the
 * selection lands. A stretch already coloured changes colour whole. With
 * nothing selected, a placeholder goes in, ready to be typed over.
 */
export function tintSelection(edit: TextSelection, target: TintTarget, tint: TextTint | null, placeholder = "text"): TextSelection {
  const { text } = edit;
  let { start, end } = edit;
  for (const m of text.matchAll(tintPattern())) {
    const from = m.index;
    const to = from + m[0].length;
    const touched = start === end ? from < start && start < to : from < end && start < to;
    if (touched) {
      start = Math.min(start, from);
      end = Math.max(end, to);
    }
  }
  if (start === end && tint === null) {
    return { text, start, end };
  }

  const paintWords = (words: string): string => {
    const core = words.trim();
    if (!core || tint === null) {
      return words;
    }
    const lead = words.indexOf(core);
    return `${words.slice(0, lead)}${token(core, { ...NO_TINTS, [target]: tint })}${words.slice(lead + core.length)}`;
  };

  const paintLine = (line: string, whole: boolean): string => {
    const from = whole ? LINE_MARKERS.exec(line)![0].length : 0;
    let out = line.slice(0, from);
    let at = from;
    for (const m of line.slice(from).matchAll(UNPAINTABLE)) {
      const held = m[0];
      const index = from + m.index;
      const tinted = WHOLE_TOKEN.exec(held);
      out += paintWords(line.slice(at, index));
      out += tinted ? token(tinted[1]!, { ...parseTints(tinted[2]!)!, [target]: tint }) : held;
      at = index + held.length;
    }
    return out + paintWords(line.slice(at));
  };

  const selected = start === end ? placeholder : text.slice(start, end);
  const opensLine = start === 0 || text[start - 1] === "\n";
  const painted = selected
    .split("\n")
    .map((line, i) => paintLine(line, i > 0 || opensLine))
    .join("\n");

  // One stretch: select its words, so typing replaces them and not the syntax.
  const only = WHOLE_TOKEN.exec(painted);
  return {
    text: `${text.slice(0, start)}${painted}${text.slice(end)}`,
    start: only ? start + 1 : start,
    end: only ? start + 1 + only[1]!.length : start + painted.length,
  };
}
