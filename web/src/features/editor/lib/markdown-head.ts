// The start of a markdown note, for the editor's first frame. Rendering a long
// note costs most on the frame that opens it, and only its first screen is
// seen then; the rest follows once the editor has settled. The cut falls on a
// blank line between blocks, outside a code fence and not inside a list, so
// the head renders exactly as the same lines do in the whole note.

const FENCE = /^\s*(```|~~~)/;
/** A line that would continue the block above it across a blank line. */
const CONTINUES = /^(\s+\S|\s*([-*+]|\d{1,9}[.)])\s)/;

/** [source] cut after about [lines] lines at a safe block boundary, or all of it. */
export function markdownHead(source: string, lines: number): string {
  const all = source.split("\n");
  if (all.length <= lines) {
    return source;
  }
  let fenced = false;
  let offset = 0;
  for (let i = 0; i < all.length; i++) {
    const line = all[i]!;
    if (FENCE.test(line)) {
      fenced = !fenced;
    }
    const blank = line.trim() === "";
    const next = all[i + 1];
    if (i >= lines && blank && !fenced && next !== undefined && next.trim() !== "" && !CONTINUES.test(next)) {
      return source.slice(0, offset).trimEnd();
    }
    offset += line.length + 1;
  }
  return source;
}
