// Ordered things (cards, columns, labels, collections, smart views) store a
// sparse `position` rather than an index, so a move rewrites only the item
// that moved:
//
//   1024     2048     3072          drop C between A and B
//    A        B        C       ->   A 1024, C 1536, B 2048

/** Spacing between neighbours placed at either end of a list. */
export const POSITION_GAP = 1024;

export const byPosition = <T extends { position: number }>(a: T, b: T): number => a.position - b.position;

/** A position between [above] and [below]; [alone] when both are absent. */
export function positionBetween(above: number | null | undefined, below: number | null | undefined, alone = POSITION_GAP): number {
  const hasAbove = above !== null && above !== undefined;
  const hasBelow = below !== null && below !== undefined;
  if (!hasAbove && !hasBelow) {
    return alone;
  }
  if (!hasAbove) {
    return (below as number) - POSITION_GAP;
  }
  if (!hasBelow) {
    return above + POSITION_GAP;
  }
  return (above + below) / 2;
}

/**
 * The position for an item dropped at [index] among [others] (the other
 * items' positions, in order, without the moved one). [current] is kept when
 * there is nothing to order against.
 */
export function positionAt(others: readonly number[], index: number, current: number): number {
  const slot = Math.min(Math.max(index, 0), others.length);
  return positionBetween(slot > 0 ? others[slot - 1] : null, slot < others.length ? others[slot] : null, current);
}

/** One gap past the largest of [positions] (or past 0 when there are none below it). */
export function positionAfterAll(positions: Iterable<number>): number {
  let max = 0;
  for (const position of positions) {
    if (position > max) {
      max = position;
    }
  }
  return max + POSITION_GAP;
}

/** One gap before the smallest of [positions] (or before 0 when there are none above it). */
export function positionBeforeAll(positions: Iterable<number>): number {
  let min = 0;
  for (const position of positions) {
    if (position < min) {
      min = position;
    }
  }
  return min - POSITION_GAP;
}

/**
 * Every position in a list after one item moved to [index] among [others],
 * in the new order. Usually only the moved item changes, by [positionAt].
 * Halving one gap again and again exhausts a double after about 50 drops,
 * and the midpoint lands on a neighbour; then the whole list is respaced
 * [POSITION_GAP] apart, so the order stays strict and can split again.
 */
export function positionsAfterMove(others: readonly number[], index: number, current: number): number[] {
  const slot = Math.min(Math.max(index, 0), others.length);
  const placed = positionAt(others, slot, current);
  const above = slot > 0 ? others[slot - 1] : undefined;
  const below = slot < others.length ? others[slot] : undefined;
  const fits = (above === undefined || placed > above) && (below === undefined || placed < below);
  if (fits) {
    return [...others.slice(0, slot), placed, ...others.slice(slot)];
  }
  return Array.from({ length: others.length + 1 }, (_, i) => (i + 1) * POSITION_GAP);
}

/**
 * The writes a move makes: [moved] dropped at [index] among [others] (the
 * rest of the list, in order), as each item whose position changes paired
 * with its new one. One pair, unless the gap ran out and the list respaced.
 */
export function repositionAfterMove<T>(others: readonly T[], moved: T, index: number, positionOf: (item: T) => number): [T, number][] {
  const slot = Math.min(Math.max(index, 0), others.length);
  const positions = positionsAfterMove(others.map(positionOf), slot, positionOf(moved));
  const placed = [...others.slice(0, slot), moved, ...others.slice(slot)];
  // Both lists have one entry per item, so the fallback never applies.
  return placed.flatMap((item, i): [T, number][] => {
    const position = positions[i] ?? positionOf(item);
    return position === positionOf(item) ? [] : [[item, position]];
  });
}
