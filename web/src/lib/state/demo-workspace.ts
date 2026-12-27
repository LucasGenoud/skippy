import type { NoteKind, NotePattern, ItemReminder } from "@/lib/models/note";
import { type ReminderRepeat } from "@/lib/models/reminder-repeat";
import { DEFAULT_AI_SWITCHES, type NoteCollection } from "@/lib/models/workspace";
import type { BackupAttachment, BackupChecklistItem, BackupNote, BackupWorkspace } from "@/lib/util/backup/model";
import { Drawing, type Point, type Stroke } from "./drawing";
import { noteLinkToken } from "./note-links";
import { POSITION_GAP } from "./sparse-position";
import { Tracker, type TrackerStyle } from "./tracker";
import { BASE_PATH } from "@/lib/util/base-path";

// A workspace with examples of what Skippy does, ported from
// `state/demo_workspace.dart`. The words are English on purpose, as in the app.

export const DEMO_WORKSPACE_NAME = "Demo";

/** The pictures the demo attaches, served from `public/demo/<name>.jpg`. */
export const DEMO_PHOTOS = ["sunset", "tiles", "tram", "nata"] as const;

const PHOTO_MIME = "image/jpeg";
const PHOTO_DIR = `${BASE_PATH}/demo`;

/** The demo's pictures; one that cannot be fetched is left out. */
export async function loadDemoPhotos(fetcher: typeof fetch = fetch): Promise<BackupAttachment[]> {
  const loaded = await Promise.all(
    DEMO_PHOTOS.map(async (name): Promise<BackupAttachment | null> => {
      try {
        const response = await fetcher(`${PHOTO_DIR}/${name}.jpg`);
        if (!response.ok) {
          return null;
        }
        return { filename: `${name}.jpg`, mime: PHOTO_MIME, bytes: new Uint8Array(await response.arrayBuffer()) };
      } catch {
        return null;
      }
    }),
  );
  return loaded.filter((p): p is BackupAttachment => p !== null);
}

// Backup ids are local to the backup: the import gives everything new ids.
const GENERAL = "general";
const PROJECTS = "projects";
const JOURNAL = "journal";
const RECIPES = "recipes";

const WORK = "work";
const HOME = "home";
const TRAVEL = "travel";
const IDEAS = "ideas";
const READING = "reading";

const STAGE_IDEAS = "stage-ideas";
const STAGE_DOING = "stage-doing";
const STAGE_REVIEW = "stage-review";
const STAGE_DONE = "stage-done";

// Notes other notes link to. A link names a UUID, so these are UUIDs.
const ONBOARDING_ID = "d3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e01";
const PASTA_ID = "d3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e02";
const SHAKSHUKA_ID = "d3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e03";

const DEMO_ID = "demo";
const DAYS_PER_WEEK = 7;

/**
 * Every note kind, the four collection layouts, labels, smart views,
 * reminders, links and pictures. Dates are relative to [now], so reminders
 * are ahead and the journal and trackers are recent.
 */
export function demoWorkspace(now: Date, photos: readonly BackupAttachment[] = []): BackupWorkspace {
  const demo = new DemoBuilder(now);
  return {
    id: DEMO_ID,
    name: DEMO_WORKSPACE_NAME,
    isDefault: false,
    notesEnabled: true,
    boardEnabled: true,
    aiSwitches: DEFAULT_AI_SWITCHES,
    collections: [
      collection(GENERAL, "General", "masonry", "inbox", 0),
      collection(PROJECTS, "Projects", "board", "rocket", 1),
      collection(JOURNAL, "Journal", "calendar", "stories", 2),
      collection(RECIPES, "Recipes", "list", "restaurant", 3),
    ],
    labels: [
      { id: WORK, name: "Work", color: "#1A73E8", icon: "work", position: 0 },
      { id: HOME, name: "Home", color: "#188038", icon: "home", position: POSITION_GAP },
      { id: TRAVEL, name: "Travel", color: "#FF7043", icon: "travel", position: 2 * POSITION_GAP },
      { id: IDEAS, name: "Ideas", color: "#9334E6", icon: "idea", position: 3 * POSITION_GAP },
      { id: READING, name: "Reading", color: "#00897B", icon: "book", position: 4 * POSITION_GAP },
    ],
    stages: [
      { id: STAGE_IDEAS, collectionId: PROJECTS, name: "Ideas", color: "#5F6368", position: 0 },
      { id: STAGE_DOING, collectionId: PROJECTS, name: "In progress", color: "#1A73E8", position: POSITION_GAP },
      { id: STAGE_REVIEW, collectionId: PROJECTS, name: "Review", color: "#FF7043", position: 2 * POSITION_GAP },
      { id: STAGE_DONE, collectionId: PROJECTS, name: "Done", color: "#188038", position: 3 * POSITION_GAP },
    ],
    savedViews: [
      { id: "view-soon", name: "Coming up", query: "has:reminder", icon: "alarm", color: "#FF7043", position: 0 },
      { id: "view-work", name: "Open work", query: "label:work is:open", icon: "task", color: "#1A73E8", position: POSITION_GAP },
    ],
    notes: [...demo.general(photos), ...demo.projects(), ...demo.journal(), ...demo.recipes()],
  };
}

function collection(id: string, name: string, layout: string, icon: string, at: number): NoteCollection {
  return { id, workspaceId: DEMO_ID, name, icon, color: null, layout, sort: "custom", position: at * POSITION_GAP };
}

interface NoteSpec {
  readonly id: string;
  readonly collection: string;
  readonly at: number;
  readonly kind?: NoteKind;
  readonly title?: string;
  readonly content?: string;
  readonly items?: readonly BackupChecklistItem[];
  readonly color?: string;
  readonly pattern?: NotePattern;
  readonly pinned?: boolean;
  readonly archived?: boolean;
  readonly trashed?: boolean;
  readonly gridSpan?: number;
  readonly stage?: string;
  readonly reminderAt?: Date;
  readonly reminderRepeat?: ReminderRepeat;
  readonly itemReminders?: readonly ItemReminder[];
  readonly created?: Date;
  readonly edited?: Date;
  readonly labels?: readonly string[];
  readonly attachments?: readonly BackupAttachment[];
}

class DemoBuilder {
  private itemCount = 0;

  constructor(private readonly now: Date) {}

  /** Local time [days] from today at [hour]:[minute]. */
  private day(days: number, hour = 9, minute = 0): Date {
    return new Date(this.now.getFullYear(), this.now.getMonth(), this.now.getDate() + days, hour, minute);
  }

  private item(text: string, options: { depth?: number; done?: boolean } = {}): BackupChecklistItem {
    return { id: `item-${this.itemCount++}`, text, done: options.done ?? false, depth: options.depth ?? 0 };
  }

  private note(spec: NoteSpec): BackupNote {
    const createdAt = spec.created ?? this.day(-3 - spec.at, 10);
    return {
      collectionId: spec.collection,
      id: spec.id,
      kind: spec.kind ?? "text",
      title: spec.title ?? "",
      content: spec.content ?? "",
      items: spec.items ?? [],
      color: spec.color ?? "default",
      pattern: spec.pattern ?? "none",
      pinned: spec.pinned ?? false,
      archived: spec.archived ?? false,
      trashed: spec.trashed ?? false,
      isTemplate: false,
      position: spec.at * POSITION_GAP,
      gridSpan: spec.gridSpan ?? 1,
      stageId: spec.stage ?? null,
      stagePosition: spec.at * POSITION_GAP,
      reminderAt: spec.reminderAt ?? null,
      reminderRepeat: spec.reminderRepeat ?? null,
      itemReminders: spec.itemReminders ?? [],
      createdAt,
      updatedAt: spec.edited ?? createdAt,
      labelIds: spec.labels ?? [],
      attachments: spec.attachments ?? [],
    };
  }

  general(photos: readonly BackupAttachment[]): BackupNote[] {
    const reserve = this.item("Reserve a table at Taberna");
    return [
      this.note({
        id: "lisbon",
        collection: GENERAL,
        at: 0,
        kind: "checklist",
        title: "Lisbon weekend",
        color: "orange",
        pinned: true,
        reminderAt: this.day(4, 7, 30),
        labels: [TRAVEL],
        items: [
          this.item("Pack"),
          this.item("Rain jacket", { depth: 1 }),
          this.item("Camera charger", { depth: 1, done: true }),
          this.item("Adapters", { depth: 1 }),
          this.item("Book the train", { done: true }),
          reserve,
          this.item("Sunset at Miradouro da Graça"),
        ],
        itemReminders: [{ itemId: reserve.id, at: this.day(1, 18), repeat: null }],
      }),
      this.note({
        id: "gifts",
        collection: GENERAL,
        at: 1,
        title: "Gift ideas for Sam",
        content: "Film camera from the flea market\nA pottery class for two\nThat book on Japanese gardens",
        color: "yellow",
        pattern: "stars",
        pinned: true,
        labels: [IDEAS],
      }),
      this.note({
        id: "photos",
        collection: GENERAL,
        at: 2,
        title: "Lisbon, last spring",
        content: "Tiles in Alfama, the 28 tram, and the light at Graça.",
        gridSpan: 2,
        labels: [TRAVEL],
        attachments: photos,
      }),
      this.note({
        id: "launch",
        collection: GENERAL,
        at: 3,
        kind: "markdown",
        title: "Q4 launch",
        color: "blue",
        labels: [WORK],
        content:
          "## Goals\n" +
          `- Ship the new **onboarding**, see ${noteLinkToken(ONBOARDING_ID, "Onboarding flow")}\n` +
          "- Cut sign-up time in half\n\n" +
          "## Timeline\n" +
          "1. Design review on Monday\n" +
          "2. Beta to 200 users\n" +
          "3. Public launch\n\n" +
          "> Keep the first screen to one question.",
      }),
      this.note({
        id: "groceries",
        collection: GENERAL,
        at: 4,
        kind: "checklist",
        title: "Groceries",
        labels: [HOME],
        items: [
          this.item("Oat milk"),
          this.item("Sourdough"),
          this.item("Tagliatelle"),
          this.item("Parmesan"),
          this.item("Lemons", { done: true }),
          this.item("Basil", { done: true }),
        ],
      }),
      this.note({
        id: "water",
        collection: GENERAL,
        at: 5,
        kind: "tracker",
        title: "Glasses of water",
        color: "teal",
        content: this.tracker("count", [5, 8, 7, 6, 8, 7, 8]),
      }),
      this.note({
        id: "garden",
        collection: GENERAL,
        at: 6,
        kind: "drawing",
        title: "Balcony garden",
        content: gardenSketch(),
        labels: [HOME],
      }),
      this.note({
        id: "run",
        collection: GENERAL,
        at: 7,
        kind: "tracker",
        title: "Morning run",
        color: "green",
        content: this.tracker("habit", [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 1, 1, 0, 0, 1, 1]),
      }),
      this.note({
        id: "priya",
        collection: GENERAL,
        at: 8,
        kind: "checklist",
        title: "1:1 with Priya",
        reminderAt: this.day(1, 10),
        labels: [WORK],
        items: [this.item("Hiring plan"), this.item("Offsite dates", { done: true }), this.item("Feedback on the beta")],
      }),
      this.note({ id: "bookmark", collection: GENERAL, at: 9, content: "https://docs.skippy-notes.com", labels: [READING] }),
      this.note({
        id: "plants",
        collection: GENERAL,
        at: 10,
        title: "Water the plants",
        content: "Fern and monstera on Sunday. Cactus once a month.",
        color: "green",
        reminderAt: this.nextSunday(),
        reminderRepeat: "weekly",
        labels: [HOME],
      }),
      this.note({
        id: "reading",
        collection: GENERAL,
        at: 11,
        title: "To read",
        content: "The Overstory\nPiranesi\nFour Thousand Weeks\nThe Remains of the Day",
        color: "gray",
        labels: [READING],
      }),
      this.note({
        id: "dinner",
        collection: GENERAL,
        at: 12,
        kind: "markdown",
        title: "Dinners this week",
        content:
          `- **Thursday**: ${noteLinkToken(PASTA_ID, "Pasta al limone")}\n` + `- **Saturday**: ${noteLinkToken(SHAKSHUKA_ID, "Shakshuka")}, friends over`,
        labels: [HOME],
      }),
      this.note({
        id: "about",
        collection: GENERAL,
        at: 13,
        kind: "markdown",
        title: "About this demo",
        content:
          "Everything in this workspace is an example. Open notes, move " +
          "them around, and try each collection in the sidebar: a board, " +
          "a calendar journal and a list.\n\n" +
          "When you are done, delete the whole workspace from the " +
          "workspace menu. Your own notes are not in it.",
      }),
      this.note({
        id: "archived",
        collection: GENERAL,
        at: 14,
        kind: "checklist",
        title: "Summer packing",
        archived: true,
        items: [this.item("Sunscreen", { done: true }), this.item("Hat", { done: true })],
      }),
      this.note({
        id: "trashed",
        collection: GENERAL,
        at: 15,
        title: "Old wifi name",
        content: "Moved to the new router in September.",
        trashed: true,
      }),
    ];
  }

  projects(): BackupNote[] {
    return [
      this.note({
        id: "widget-idea",
        collection: PROJECTS,
        at: 0,
        stage: STAGE_IDEAS,
        title: "Dark mode for the widget",
        content: "Follow the system setting, keep the accent colour.",
        labels: [IDEAS],
      }),
      this.note({
        id: "maps-idea",
        collection: PROJECTS,
        at: 1,
        stage: STAGE_IDEAS,
        title: "Offline maps for place reminders",
        color: "yellow",
        labels: [IDEAS],
      }),
      this.note({
        id: ONBOARDING_ID,
        collection: PROJECTS,
        at: 2,
        stage: STAGE_DOING,
        kind: "checklist",
        title: "Onboarding flow",
        color: "blue",
        labels: [WORK],
        reminderAt: this.day(3, 17),
        items: [
          this.item("Pick a first collection", { done: true }),
          this.item("Import from Keep"),
          this.item("Map the labels", { depth: 1 }),
          this.item("Invite a friend"),
        ],
      }),
      this.note({
        id: "pricing",
        collection: PROJECTS,
        at: 3,
        stage: STAGE_DOING,
        title: "Pricing page copy",
        content: "One plan, self-hosted free. Lead with privacy, then sync.",
        labels: [WORK],
      }),
      this.note({
        id: "release",
        collection: PROJECTS,
        at: 4,
        stage: STAGE_REVIEW,
        kind: "markdown",
        title: "Release notes 1.4",
        color: "orange",
        labels: [WORK],
        content: "### New\n- Calendar layout\n- Habit tracker\n\n### Fixed\n- Search finds text in pictures",
      }),
      this.note({
        id: "api",
        collection: PROJECTS,
        at: 5,
        stage: STAGE_DONE,
        kind: "checklist",
        title: "Move to the new API",
        color: "green",
        items: [this.item("Tokens", { done: true }), this.item("Rate limits", { done: true }), this.item("Docs", { done: true })],
      }),
    ];
  }

  journal(): BackupNote[] {
    const entry = (daysAgo: number, title: string, content: string, at = 0): BackupNote => {
      const written = this.day(-daysAgo, 21, 15);
      return this.note({
        id: `journal-${daysAgo}`,
        collection: JOURNAL,
        at,
        kind: "markdown",
        title,
        content,
        created: written,
        edited: written,
      });
    };
    return [
      entry(0, "Quiet evening", "Finished *Piranesi*. Tea, rain, early night."),
      entry(1, "Market morning", "Bought too many lemons again. Pasta al limone it is.", 1),
      entry(2, "Long run", "Ten kilometres along the river, no stops.", 2),
      entry(4, "Call with Mum", "She is planting tulips for spring.", 3),
      entry(6, "Sketching", "Drew the balcony plan. Basil gets the sunny corner.", 4),
      entry(9, "First frost", "The fern came inside for winter.", 5),
      entry(13, "Museum day", "The azulejo museum, finally.", 6),
      entry(365, "A year ago", "Landed in Lisbon. The light here is something else.", 7),
    ];
  }

  recipes(): BackupNote[] {
    return [
      this.note({
        id: PASTA_ID,
        collection: RECIPES,
        at: 0,
        kind: "markdown",
        title: "Pasta al limone",
        color: "yellow",
        labels: [HOME],
        content:
          "**Serves 2, 20 minutes**\n\n" +
          "- 200 g tagliatelle\n- 2 lemons, zest and juice\n" +
          "- 40 g butter\n- 50 g parmesan\n\n" +
          "1. Cook the pasta, keep a cup of the water.\n" +
          "2. Melt the butter with the zest.\n" +
          "3. Toss everything with a splash of pasta water.",
      }),
      this.note({
        id: SHAKSHUKA_ID,
        collection: RECIPES,
        at: 1,
        kind: "markdown",
        title: "Shakshuka",
        color: "red",
        content: "Peppers and onion, then tomatoes, cumin and paprika. Make wells, crack in the eggs, cover until just set.",
      }),
      this.note({
        id: "oats",
        collection: RECIPES,
        at: 2,
        kind: "checklist",
        title: "Overnight oats",
        items: [this.item("Oats and milk, half and half"), this.item("Chia seeds"), this.item("Berries in the morning")],
      }),
    ];
  }

  private nextSunday(): Date {
    // JS counts Sunday as 0; Dart's (7 - weekday) % 7 is the same distance.
    const days = (DAYS_PER_WEEK - this.now.getDay()) % DAYS_PER_WEEK;
    return this.day(days === 0 ? DAYS_PER_WEEK : days, 10);
  }

  /** A tracker whose log ends today: [perDay] counts back from today. */
  private tracker(style: TrackerStyle, perDay: readonly number[]): string {
    let tracker = new Tracker(style);
    perDay.forEach((count, i) => {
      tracker = tracker.add(this.day(-i), count);
    });
    return tracker.encode();
  }
}

const DEGREES = Math.PI / 180;

const offset = (c: Point, degrees: number, r: number): Point => ({
  x: c.x + Math.cos(degrees * DEGREES) * r,
  y: c.y + Math.sin(degrees * DEGREES) * r,
});

function arc(c: Point, r: number): Point[] {
  const points: Point[] = [];
  for (let a = 0; a <= 360; a += 12) {
    points.push(offset(c, a, r));
  }
  return points;
}

/** A sun over three pots of flowers, drawn as pen strokes. */
function gardenSketch(): string {
  const sun = 0xf9a825;
  const leaf = 0x43a047;
  const terracotta = 0xc0623e;
  const petals = [0xe53935, 0x8e24aa, 0xfb8c00];
  const sunCentre = { x: 820, y: 150 };

  const strokes: Stroke[] = [{ color: sun, width: 10, points: arc(sunCentre, 70) }];
  for (let a = 0; a < 360; a += 45) {
    strokes.push({ color: sun, width: 8, points: [offset(sunCentre, a, 95), offset(sunCentre, a, 125)] });
  }
  strokes.push({
    color: null,
    width: 6,
    points: [
      { x: 60, y: 690 },
      { x: 940, y: 690 },
    ],
  });

  const top = 560;
  petals.forEach((petal, i) => {
    const x = 220 + i * 260;
    strokes.push(
      {
        color: terracotta,
        width: 8,
        points: [
          { x: x - 80, y: top },
          { x: x + 80, y: top },
          { x: x + 60, y: 690 },
          { x: x - 60, y: 690 },
          { x: x - 80, y: top },
        ],
      },
      {
        color: leaf,
        width: 7,
        points: [
          { x, y: top },
          { x: x + 6, y: 420 },
          { x, y: 330 },
        ],
      },
      {
        color: leaf,
        width: 7,
        points: [
          { x: x + 4, y: 470 },
          { x: x + 50, y: 430 },
          { x: x + 70, y: 440 },
        ],
      },
    );
    const head = { x, y: 300 };
    for (let a = 0; a < 360; a += 60) {
      strokes.push({ color: petal, width: 8, points: arc(offset(head, a, 34), 22) });
    }
    strokes.push({ color: sun, width: 20, points: [head] });
  });
  return new Drawing(strokes).encode();
}
