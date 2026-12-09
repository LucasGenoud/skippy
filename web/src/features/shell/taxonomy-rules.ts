import { L10n, type Messages } from "@/lib/i18n";
import { filterToString, parseSearchQuery, unknownFilters } from "@/lib/util/search-query";

// Validation for the sidebar's editable lists (`LabelEditorDialog._validate`,
// `SavedViewDialog._save`). The server refuses duplicate names, so catch them
// before the request.

interface Named {
  readonly id: string;
  readonly name: string;
}

function clashes(name: string, existing: readonly Named[], selfId: string | null): boolean {
  const lower = name.toLowerCase();
  return existing.some((x) => x.id !== selfId && x.name.toLowerCase() === lower);
}

/** The label name's problem, or null when it is valid. */
export function labelNameProblem(name: string, labels: readonly Named[], selfId: string | null, t: Messages = L10n.current): string | null {
  if (name === "") {
    return t.enterName;
  }
  return clashes(name, labels, selfId) ? t.labelExists(name) : null;
}

export function smartViewNameProblem(name: string, views: readonly Named[], selfId: string | null, t: Messages = L10n.current): string | null {
  if (name === "") {
    return t.enterName;
  }
  return clashes(name, views, selfId) ? t.smartViewExists(name) : null;
}

/**
 * An empty query would pin a view that repeats the grid, and one made only of
 * unusable operators can never match, so neither is worth saving.
 */
export function smartViewQueryProblem(query: string, t: Messages = L10n.current): string | null {
  if (query === "") {
    return t.enterSearch;
  }
  const unknown = unknownFilters(parseSearchQuery(query));
  return unknown.length === 0 ? null : t.noSuchFilter(unknown.map(filterToString).join(", "));
}
