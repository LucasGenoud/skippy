# Organize and find notes

## Workspaces, collections and labels

| Level | What it is | Example |
| --- | --- | --- |
| **Workspace** | A separate space with its own collections and labels | Personal, Work |
| **Collection** | A group of notes in a workspace | Recipes, Projects |
| **Label** | A tag. A note can have more than one. | Urgent, To read |

Each note is in one collection. You can make a label available in the full
workspace, or only in one collection.

**All notes** shows the notes of all the collections in the workspace.

## Layouts

Each collection has its own layout. Open **Collection settings** to change it.

| Layout | What it shows |
| --- | --- |
| **Masonry** | Cards of different heights |
| **List** | One note on each row |
| **Board** | Columns, such as "To do" and "Done". Drag a note to change its column. |
| **Calendar** | Notes by the day that you wrote them, for a journal |

## Light and dark themes

Open **Settings** > **Appearance** to select a light theme, a dark theme, or
the theme of your device. You can also change the accent color.

## Search

Type words in the search box. Skippy also shows the matches in the other
collections. Text that it finds in pictures also matches, if
[text recognition](services.md) is on.

To search for an idea and not for exact words, use
[semantic search](services.md).

### Filters

Select the filter button in the search box, or type a filter:

| Filter | Finds |
| --- | --- |
| `label:work` | Notes with the label "work". `label:none` finds notes without a label. |
| `is:pinned` | Also `archived`, `trashed`, `shared`, `open` and `done`. The last two are for checklists. |
| `has:reminder` | Also `attachment`, `image`, `audio`, `link` and `label` |
| `kind:checklist` | Also `text`, `markdown`, `audio`, `drawing` and `tracker` |
| `color:blue` | Notes of that color |
| `assignee:me` | Notes that are [assigned to you](sharing.md#assign-a-note) |

Put `-` before a filter or a word to exclude it. For example,
`label:work is:open -has:reminder` finds open work checklists without a
reminder.

### Smart views

A smart view is a saved search. Open the search filters and select **Save as
smart view**. The view then shows in the sidebar for all members of the
workspace.
