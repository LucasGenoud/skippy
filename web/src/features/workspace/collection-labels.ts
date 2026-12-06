import { CalendarDays, Columns3, LayoutDashboard, ListChecks, Rows3, type LucideIcon } from "@/lib/theme/material-icons";
import { L10n, type Messages } from "@/lib/i18n";
import type { CollectionLayout, CollectionSort } from "@/lib/models";

// How collections are named in settings: layouts and default sorts, in the
// shown language (`_Layout` and `_sortLabels` in collection_settings.dart).

export const LAYOUT_OPTIONS: readonly { value: CollectionLayout; label: (t: Messages) => string; icon: LucideIcon }[] = [
  { value: "masonry", label: (t) => t.layoutMasonry, icon: LayoutDashboard },
  { value: "list", label: (t) => t.layoutList, icon: Rows3 },
  { value: "board", label: (t) => t.layoutBoard, icon: Columns3 },
  { value: "calendar", label: (t) => t.layoutCalendar, icon: CalendarDays },
  { value: "tasks", label: (t) => t.layoutTasks, icon: ListChecks },
];

export const SORT_OPTIONS: readonly { value: CollectionSort; label: (t: Messages) => string }[] = [
  { value: "custom", label: (t) => t.sortCustom },
  { value: "edited", label: (t) => t.statsLastEdited },
  { value: "newest", label: (t) => t.sortNewestFirst },
  { value: "oldest", label: (t) => t.sortOldest },
];

/** A stored layout's name; unknown layouts read as masonry, as they render. */
export function layoutLabel(layout: string, t: Messages = L10n.current): string {
  return (LAYOUT_OPTIONS.find((o) => o.value === layout) ?? LAYOUT_OPTIONS[0])?.label(t) ?? t.layoutMasonry;
}

/** Spacing between new collections' positions, as the Flutter client writes them. */
export const COLLECTION_POSITION_STEP = 1024;
