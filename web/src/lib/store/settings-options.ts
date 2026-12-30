import { calendarNames, L10n } from "@/lib/i18n";

// The choices a setting offers, each with its label.

export type { ThemeMode } from "@/lib/theme/accent";

/** [family] is the @font-face family, or null for the platform's own UI font. */
export const APP_FONTS = [
  {
    id: "system",
    get label(): string {
      return L10n.current.fontSystemDefault;
    },
    family: null,
  },
  { id: "inter", label: "Inter", family: "Inter" },
  { id: "nunito", label: "Nunito", family: "Nunito" },
  { id: "lora", label: "Lora", family: "Lora" },
  { id: "jetBrainsMono", label: "JetBrains Mono", family: "JetBrainsMono" },
] as const;
export type AppFont = (typeof APP_FONTS)[number]["id"];

/** July's short name in the shown language, for the date format examples. */
const julyShort = (): string => calendarNames().monthsShort[6] ?? "Jul";

// Labels and examples are getters so they follow the shown language.
export const DATE_FORMATS = [
  {
    id: "monthFirst",
    get label(): string {
      return L10n.current.dateFormatMonthFirst;
    },
    get example(): string {
      return `${julyShort()} 15, 2026`;
    },
  },
  {
    id: "dayFirst",
    get label(): string {
      return L10n.current.dateFormatDayFirst;
    },
    get example(): string {
      return `15 ${julyShort()} 2026`;
    },
  },
  {
    id: "numericUS",
    get label(): string {
      return L10n.current.dateFormatNumericUs;
    },
    example: "07/15/2026",
  },
  {
    id: "numericEU",
    get label(): string {
      return L10n.current.dateFormatNumericEu;
    },
    example: "15.07.2026",
  },
  {
    id: "iso",
    get label(): string {
      return L10n.current.dateFormatIso;
    },
    example: "2026-07-15",
  },
] as const;
export type AppDateFormat = (typeof DATE_FORMATS)[number]["id"];

/** How tightly the grid packs cards: the ideal card width and a column cap. */
export const GRID_DENSITIES = [
  {
    id: "compact",
    get label(): string {
      return L10n.current.gridCompact;
    },
    get blurb(): string {
      return L10n.current.gridCompactHint;
    },
    targetWidth: 200,
    maxColumns: 8,
  },
  {
    id: "comfortable",
    get label(): string {
      return L10n.current.gridComfortable;
    },
    get blurb(): string {
      return L10n.current.gridComfortableHint;
    },
    targetWidth: 250,
    maxColumns: 6,
  },
  {
    id: "spacious",
    get label(): string {
      return L10n.current.gridSpacious;
    },
    get blurb(): string {
      return L10n.current.gridSpaciousHint;
    },
    targetWidth: 320,
    maxColumns: 5,
  },
] as const;
export type GridDensity = (typeof GRID_DENSITIES)[number]["id"];

/** How wide the centred grid may grow. */
export const GRID_WIDTHS = [
  {
    id: "narrow",
    get label(): string {
      return L10n.current.gridNarrow;
    },
    maxWidth: 1100,
  },
  {
    id: "medium",
    get label(): string {
      return L10n.current.gridMedium;
    },
    maxWidth: 1400,
  },
  {
    id: "wide",
    get label(): string {
      return L10n.current.gridWide;
    },
    maxWidth: 1800,
  },
  {
    id: "full",
    get label(): string {
      return L10n.current.gridFull;
    },
    maxWidth: Number.POSITIVE_INFINITY,
  },
] as const;
export type GridWidth = (typeof GRID_WIDTHS)[number]["id"];

/** Board exit columns a user may show per collection. */
export type BoardExit = "archive" | "trash";
