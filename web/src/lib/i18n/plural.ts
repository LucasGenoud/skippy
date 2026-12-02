// The two ICU forms the ARB files use, as the generated catalogues call them.

const rules = new Map<string, Intl.PluralRules>();

function rulesFor(locale: string): Intl.PluralRules {
  let found = rules.get(locale);
  if (!found) {
    found = new Intl.PluralRules(locale);
    rules.set(locale, found);
  }
  return found;
}

/**
 * `{n, plural, =0{..} =1{..} one{..} other{..}}`: an exact `=n` case first,
 * then the locale's category, then `other`.
 */
export function plural(locale: string, count: number, cases: Readonly<Record<string, string>>): string {
  const exact = cases[`=${count}`];
  if (exact !== undefined) {
    return exact;
  }
  return cases[rulesFor(locale).select(count)] ?? cases.other ?? "";
}

/** `{key, select, a{..} other{..}}`. */
export function select(value: string, cases: Readonly<Record<string, string>>): string {
  return cases[value] ?? cases.other ?? "";
}
