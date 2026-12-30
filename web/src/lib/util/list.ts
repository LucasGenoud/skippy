/** Whether two lists hold the same items (by identity) in the same order. */
export function listEqual<T>(a: readonly T[], b: readonly T[]): boolean {
  return a === b || (a.length === b.length && a.every((item, i) => item === b[i]));
}
