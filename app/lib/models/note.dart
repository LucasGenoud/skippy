import 'package:flutter/foundation.dart';
import '../l10n/l10n.dart';
import 'reminder_repeat.dart';

export 'reminder_repeat.dart';

enum NoteKind {
  text,
  checklist,
  markdown,
  audio,

  /// Freehand strokes, encoded into `content` by `state/drawing.dart`.
  drawing,

  /// A counter or habit log, encoded into `content` by `state/tracker.dart`.
  tracker;

  /// Wire name used by the API.
  String get wire => name;

  /// Whether `content` is data this kind encodes rather than text, so it is
  /// never searched, exported, rewritten or converted as words.
  bool get holdsData => this == drawing || this == tracker;

  static NoteKind fromWire(String? value) => switch (value) {
    'checklist' => NoteKind.checklist,
    'markdown' => NoteKind.markdown,
    'audio' => NoteKind.audio,
    'drawing' => NoteKind.drawing,
    'tracker' => NoteKind.tracker,
    _ => NoteKind.text,
  };
}

/// The texture drawn under a note, chosen beside its colour. The wire values
/// are shared with the backend, which stores them without interpreting them.
enum NotePattern {
  none,
  dots,
  grid,
  lines,
  diagonal,
  checks,
  airplanes,
  cars,
  notes,
  ideas,
  hearts,
  stars,
  coffee,
  leaves,
  weather,
  music,
  paws,
  space,
  sea,
  food;

  String get label => L10n.current.patternName(name);

  String get wire => name;

  /// An unknown value, from a newer client, draws plain rather than failing.
  static NotePattern fromWire(String? value) => NotePattern.values.firstWhere(
    (pattern) => pattern.wire == value,
    orElse: () => NotePattern.none,
  );
}

/// One user-configurable AI action shown in note menus.
class NoteRewriteTask {
  final String id;
  final String name;
  final String prompt;

  const NoteRewriteTask({
    required this.id,
    required this.name,
    required this.prompt,
  });

  /// An instruction written for one rewrite rather than saved in settings.
  /// Its empty id is one [fromJson] never yields, so it meets no saved task.
  const NoteRewriteTask.freeText(String instruction)
    : id = _freeTextId,
      name = instruction,
      prompt = instruction;

  static const _freeTextId = '';

  bool get isFreeText => id == _freeTextId;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'prompt': prompt};

  static NoteRewriteTask? fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    final prompt = (json['prompt'] as String? ?? '').trim();
    if (id.isEmpty || name.isEmpty || prompt.isEmpty) return null;
    return NoteRewriteTask(id: id, name: name, prompt: prompt);
  }

  @override
  bool operator ==(Object other) =>
      other is NoteRewriteTask &&
      other.id == id &&
      other.name == name &&
      other.prompt == prompt;

  @override
  int get hashCode => Object.hash(id, name, prompt);
}

/// The name to show: a stock task still under its stock name is shown in
/// the app's language, one the user renamed as they wrote it.
extension RewriteTaskLabel on NoteRewriteTask {
  String get label {
    if (isFreeText) {
      return L10n.current.rewriteCustomDone;
    }
    for (final stock in kDefaultNoteRewriteTasks) {
      if (stock.id == id && stock.name == name) {
        return L10n.current.rewriteTaskName(id);
      }
    }
    return name;
  }
}

const List<NoteRewriteTask> kDefaultNoteRewriteTasks = [
  NoteRewriteTask(
    id: 'concise',
    name: 'Make concise',
    prompt:
        'Clean up this note and make it concise. Preserve every important fact, intent, and task; do not add new information.',
  ),
  NoteRewriteTask(
    id: 'grammar',
    name: 'Fix grammar',
    prompt:
        'Fix grammar, spelling, punctuation, and syntax only. Do not summarize, rephrase for style, add information, remove information, or change tone.',
  ),
];

/// Deepest a checklist row may be nested, so three levels in all: task,
/// subtask, sub-subtask. Mirrors the backend's `MAX_ITEM_DEPTH`.
const int kMaxItemDepth = 2;

class ChecklistItem {
  final String id;
  final String text;
  final bool done;

  /// Nesting level, 0 for a top-level task. The list stays flat and carries
  /// its shape here rather than nesting: rows are ordered, reordered, dragged,
  /// versioned and given reminders as one sequence, and a tree would have to
  /// rewrite all of that.
  final int depth;

  const ChecklistItem({
    required this.id,
    required this.text,
    this.done = false,
    this.depth = 0,
  });

  ChecklistItem copyWith({String? text, bool? done, int? depth}) =>
      ChecklistItem(
        id: id,
        text: text ?? this.text,
        done: done ?? this.done,
        depth: depth ?? this.depth,
      );

  factory ChecklistItem.fromJson(Map<String, dynamic> json) => ChecklistItem(
    id: json['id'] as String,
    text: json['text'] as String? ?? '',
    done: json['done'] as bool? ?? false,
    // Absent for a row written before subtasks existed, which is what it was.
    depth: (json['depth'] as num?)?.toInt().clamp(0, kMaxItemDepth) ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'done': done,
    // Omitted at the top level, matching the server: a flat checklist reads
    // on the wire and in the cache exactly as it always has.
    if (depth > 0) 'depth': depth,
  };

  @override
  bool operator ==(Object other) =>
      other is ChecklistItem &&
      other.id == id &&
      other.text == text &&
      other.done == done &&
      other.depth == depth;

  @override
  int get hashCode => Object.hash(id, text, done, depth);
}

/// A reminder on one checklist item.
///
/// Deliberately not a field on [ChecklistItem]: items are content, and content
/// travels in note patches, version snapshots, and the editor's undo stack. A
/// reminder is none of those, it is a server sub-resource written one item at
/// a time, so keeping it beside the items instead of inside them is what stops
/// an undo (or a stale offline patch) from silently unscheduling an alarm.
class ItemReminder {
  final String itemId;
  final DateTime at;

  /// Null is a one-shot reminder; a cadence advances to the next occurrence
  /// once it is delivered, exactly like [Note.reminderRepeat].
  final ReminderRepeat? repeat;

  const ItemReminder({required this.itemId, required this.at, this.repeat});

  static ItemReminder? fromJson(Map<String, dynamic> json) {
    final itemId = (json['item_id'] as String?)?.trim() ?? '';
    final at = DateTime.tryParse(json['reminder_at'] as String? ?? '');
    if (itemId.isEmpty || at == null) return null;
    return ItemReminder(
      itemId: itemId,
      at: at.toLocal(),
      repeat: ReminderRepeat.fromWire(json['reminder_repeat'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'reminder_at': reminderAtToWire(at, repeat),
    'reminder_repeat': repeat?.wire,
  };

  @override
  bool operator ==(Object other) =>
      other is ItemReminder &&
      other.itemId == itemId &&
      other.at == at &&
      other.repeat == repeat;

  @override
  int get hashCode => Object.hash(itemId, at, repeat);
}

class UserRef {
  final String id;
  final String name;

  /// Version of the person's profile picture; null when they have none.
  final int? avatar;

  const UserRef({required this.id, required this.name, this.avatar});

  factory UserRef.fromJson(Map<String, dynamic> json) => UserRef(
    id: json['id'] as String,
    // Read old cached notes once so an offline upgrade remains usable.
    name: (json['name'] ?? json['username']) as String,
    avatar: (json['avatar'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (avatar != null) 'avatar': avatar,
  };

  /// What stands in for the picture of someone who has none.
  String get initial =>
      name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
}

class Attachment {
  final String id;
  final String mime;
  final String filename;
  final int size;

  /// Signed, time-limited URL path provided by the server
  /// (`/api/files/{id}?exp=..&sig=..`). The client resolves it against the API
  /// base to load the bytes; null only for a locally-built attachment that
  /// hasn't round-tripped through the server yet.
  final String? url;

  /// Text the server read out of the picture, when it runs OCR. Empty for
  /// everything else: a non-image, a server without the feature, a photo with
  /// no words in it, or a reading that has not finished. Search matches
  /// against it, which is how a photographed receipt is found again by what
  /// is printed on it.
  final String ocrText;

  const Attachment({
    required this.id,
    required this.mime,
    this.filename = '',
    this.size = 0,
    this.url,
    this.ocrText = '',
  });

  bool get isImage => mime.startsWith('image/');
  bool get isAudio => mime.startsWith('audio/');

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
    id: json['id'] as String,
    mime: json['mime'] as String? ?? '',
    filename: json['filename'] as String? ?? '',
    size: (json['size'] as num?)?.toInt() ?? 0,
    url: json['url'] as String?,
    ocrText: json['ocr_text'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'mime': mime,
    'filename': filename,
    'size': size,
    if (url != null) 'url': url,
    if (ocrText.isNotEmpty) 'ocr_text': ocrText,
  };
}

/// What a note being written is for.
enum NotePurpose { note, template }

class Note {
  final String id;

  /// The workspace holding this note. Everyone in that workspace can see it;
  /// per-note collaborators are an additional, narrower grant.
  final String workspaceId;
  final String? collectionId;
  final NoteKind kind;
  final String title;
  final String content;
  final List<ChecklistItem> items;
  final String color;
  final NotePattern pattern;
  final bool pinned;
  final bool archived;
  final bool trashed;

  /// A template: something to start notes from. It lives on the Templates page
  /// and nowhere a note does. Fixed at creation; both ways are a copy.
  final bool isTemplate;
  final double position;
  final int gridSpan;

  /// The board column holding this note, or null for unassigned. At most one,
  /// unlike [labelIds], stages are a separate, exclusive system, which is why
  /// the board never has to guess which column a note belongs in.
  final String? stageId;

  /// Order within [stageId]'s column. Separate from [position] so arranging
  /// the board never reshuffles the grid, and vice versa.
  final double stagePosition;

  /// Who has to act on the note, or null for nobody. Always someone who can
  /// open it; the server clears it when they no longer can.
  final UserRef? assignee;
  final DateTime? reminderAt;

  /// Null is a one-shot reminder; a cadence advances to the next occurrence
  /// once the server delivers the current one.
  final ReminderRepeat? reminderRepeat;

  /// Reminders on individual checklist items, keyed by item id. Empty for
  /// every other kind of note.
  final Map<String, ItemReminder> itemReminders;

  /// Audio-note transcription state: `none` (not an audio note or no clip yet),
  /// `pending` (Whisper running), `done`, or `failed`. Server-owned.
  final String transcriptStatus;

  /// True only while the server is generating automatic link summaries.
  final bool summarizingLinks;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Set<String> labelIds;
  final UserRef? owner;
  final List<UserRef> collaborators;
  final List<Attachment> attachments;

  const Note({
    required this.id,
    this.workspaceId = '',
    this.collectionId,
    this.kind = NoteKind.text,
    this.title = '',
    this.content = '',
    this.items = const [],
    this.color = 'default',
    this.pattern = NotePattern.none,
    this.pinned = false,
    this.archived = false,
    this.trashed = false,
    this.isTemplate = false,
    this.position = 0,
    this.gridSpan = 1,
    this.stageId,
    this.stagePosition = 0,
    this.assignee,
    this.reminderAt,
    this.reminderRepeat,
    this.itemReminders = const {},
    this.transcriptStatus = 'none',
    this.summarizingLinks = false,
    required this.createdAt,
    required this.updatedAt,
    this.labelIds = const {},
    this.owner,
    this.collaborators = const [],
    this.attachments = const [],
  });

  /// Whether this is a note someone still has: not in Trash, not a template.
  bool get isLive => !trashed && !isTemplate;

  bool get isChecklist => kind == NoteKind.checklist;
  bool get isAudio => kind == NoteKind.audio;
  bool get isDrawing => kind == NoteKind.drawing;

  bool get isTracker => kind == NoteKind.tracker;

  /// The part of [content] that reads as words: none of it for a kind that
  /// [NoteKind.holdsData], which search, exports and previews must never show.
  String get prose => kind.holdsData ? '' : content;

  /// The recorded clip, if this audio note has one.
  Attachment? get audioClip {
    for (final a in attachments) {
      if (a.isAudio) return a;
    }
    return null;
  }

  bool get transcribing => transcriptStatus == 'pending';
  bool get transcriptFailed => transcriptStatus == 'failed';

  /// Whether the note has no user-authored content. Metadata such as a
  /// reminder or collaborators does not make a wordless note non-empty.
  bool get isEmpty =>
      title.trim().isEmpty &&
      content.trim().isEmpty &&
      items.every((i) => i.text.trim().isEmpty) &&
      attachments.isEmpty;

  /// Whether closing the editor may silently remove this note. A reminder is
  /// a scheduled alarm the user asked for, and a collaborator is someone
  /// else's access, so either requires an explicit Archive or Delete action.
  ///
  /// Workspace sharing is store-level state and is added by
  /// `NotesStore.canAutoDiscard`.
  bool get canAutoDiscard => isEmpty && !hasReminder && collaborators.isEmpty;

  bool get isShared => collaborators.isNotEmpty;

  bool isOwnedBy(String? userId) => owner == null || owner!.id == userId;

  /// Marks a nullable [copyWith] argument as "not passed", so callers can tell
  /// "leave it alone" apart from "set it to null".
  static const _unset = 'sticky-notes-unset';

  Note copyWith({
    String? workspaceId,
    String? collectionId,
    NoteKind? kind,
    String? title,
    String? content,
    List<ChecklistItem>? items,
    String? color,
    NotePattern? pattern,
    bool? pinned,
    bool? archived,
    bool? trashed,
    double? position,
    int? gridSpan,
    Object? stageId = _unset,
    double? stagePosition,
    Object? assignee = _unset,
    Object? reminderAt = _unset,
    Object? reminderRepeat = _unset,
    Map<String, ItemReminder>? itemReminders,
    String? transcriptStatus,
    bool? summarizingLinks,
    DateTime? updatedAt,
    Set<String>? labelIds,
    List<UserRef>? collaborators,
    List<Attachment>? attachments,
  }) {
    return Note(
      id: id,
      workspaceId: workspaceId ?? this.workspaceId,
      collectionId: collectionId ?? this.collectionId,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      content: content ?? this.content,
      items: items ?? this.items,
      color: color ?? this.color,
      pattern: pattern ?? this.pattern,
      pinned: pinned ?? this.pinned,
      archived: archived ?? this.archived,
      trashed: trashed ?? this.trashed,
      isTemplate: isTemplate,
      position: position ?? this.position,
      gridSpan: gridSpan ?? this.gridSpan,
      stageId: stageId == _unset ? this.stageId : stageId as String?,
      stagePosition: stagePosition ?? this.stagePosition,
      assignee: assignee == _unset ? this.assignee : assignee as UserRef?,
      reminderAt: reminderAt == _unset
          ? this.reminderAt
          : reminderAt as DateTime?,
      reminderRepeat: reminderRepeat == _unset
          ? this.reminderRepeat
          : reminderRepeat as ReminderRepeat?,
      itemReminders: itemReminders ?? this.itemReminders,
      transcriptStatus: transcriptStatus ?? this.transcriptStatus,
      summarizingLinks: summarizingLinks ?? this.summarizingLinks,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      labelIds: labelIds ?? this.labelIds,
      owner: owner,
      collaborators: collaborators ?? this.collaborators,
      attachments: attachments ?? this.attachments,
    );
  }

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as String,
      workspaceId: json['workspace_id'] as String? ?? '',
      collectionId: json['collection_id'] as String?,
      kind: NoteKind.fromWire(json['kind'] as String?),
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      items: ((json['items'] as List?) ?? const [])
          .map((j) => ChecklistItem.fromJson(j as Map<String, dynamic>))
          .toList(),
      color: json['color'] as String? ?? 'default',
      pattern: NotePattern.fromWire(json['pattern'] as String?),
      pinned: json['pinned'] as bool? ?? false,
      archived: json['archived'] as bool? ?? false,
      trashed: json['trashed'] as bool? ?? false,
      isTemplate: json['is_template'] as bool? ?? false,
      position: (json['position'] as num?)?.toDouble() ?? 0,
      gridSpan: ((json['grid_span'] as num?)?.toInt() ?? 1).clamp(1, 3),
      stageId: json['stage_id'] as String?,
      // Absent for a cache written before boards existed; the grid position is
      // the natural initial order for a board column.
      stagePosition:
          (json['stage_position'] as num?)?.toDouble() ??
          (json['position'] as num?)?.toDouble() ??
          0,
      assignee: json['assignee'] == null
          ? null
          : UserRef.fromJson(json['assignee'] as Map<String, dynamic>),
      reminderAt: json['reminder_at'] == null
          ? null
          : DateTime.tryParse(json['reminder_at'] as String)?.toLocal(),
      reminderRepeat: ReminderRepeat.fromWire(
        json['reminder_repeat'] as String?,
      ),
      itemReminders: itemRemindersFromJson(json['item_reminders'] as List?),
      transcriptStatus: json['transcript_status'] as String? ?? 'none',
      summarizingLinks: json['summarizing_links'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now(),
      labelIds: ((json['label_ids'] as List?) ?? const [])
          .cast<String>()
          .toSet(),
      owner: json['owner'] == null
          ? null
          : UserRef.fromJson(json['owner'] as Map<String, dynamic>),
      collaborators: ((json['collaborators'] as List?) ?? const [])
          .map((j) => UserRef.fromJson(j as Map<String, dynamic>))
          .toList(),
      attachments: ((json['attachments'] as List?) ?? const [])
          .map((j) => Attachment.fromJson(j as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Full serialization for the offline cache. The ephemeral summary progress
  /// flag is intentionally excluded so a restart cannot restore a stale cue.
  Map<String, dynamic> toJson() => {
    'id': id,
    'workspace_id': workspaceId,
    'collection_id': collectionId,
    'kind': kind.wire,
    'title': title,
    'content': content,
    'items': itemsToJson(items),
    'color': color,
    'pattern': pattern.wire,
    'pinned': pinned,
    'archived': archived,
    'trashed': trashed,
    if (isTemplate) 'is_template': true,
    'position': position,
    'grid_span': gridSpan,
    'stage_id': stageId,
    'stage_position': stagePosition,
    'assignee': assignee?.toJson(),
    'reminder_at': reminderAt?.toUtc().toIso8601String(),
    'reminder_repeat': reminderRepeat?.wire,
    'item_reminders': itemRemindersToJson(itemReminders),
    'transcript_status': transcriptStatus,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'label_ids': labelIds.toList(),
    'owner': owner?.toJson(),
    'collaborators': [for (final c in collaborators) c.toJson()],
    'attachments': [for (final a in attachments) a.toJson()],
  };

  static List<Map<String, dynamic>> itemsToJson(List<ChecklistItem> items) => [
    for (final i in items) i.toJson(),
  ];

  /// This item's reminder, or null. Checked items never carry one: the server
  /// drops the reminder as the item is ticked off, and the client mirrors that
  /// so the device alarm goes away without waiting for a round trip.
  ItemReminder? reminderForItem(String itemId) => itemReminders[itemId];

  /// Whether anything about this note is scheduled: its own reminder, or one
  /// of its items'. What the Reminders view and `has:reminder` ask.
  bool get hasReminder => reminderAt != null || itemReminders.isNotEmpty;

  /// The soonest reminder attached to this note, of either kind. Orders the
  /// Reminders view, where a note with only item reminders belongs among the
  /// others rather than at the end.
  DateTime? get nextReminderAt {
    DateTime? soonest = reminderAt;
    for (final reminder in itemReminders.values) {
      if (soonest == null || reminder.at.isBefore(soonest)) {
        soonest = reminder.at;
      }
    }
    return soonest;
  }

  /// Item reminders in list order, which is how the wire carries them and how
  /// a reader expects to see them.
  List<ItemReminder> get orderedItemReminders => [
    for (final item in items)
      if (itemReminders[item.id] != null) itemReminders[item.id]!,
  ];

  static Map<String, ItemReminder> itemRemindersFromJson(List? json) {
    final parsed = <String, ItemReminder>{};
    for (final entry in json ?? const []) {
      if (entry is! Map) continue;
      final reminder = ItemReminder.fromJson(entry.cast<String, dynamic>());
      if (reminder != null) parsed[reminder.itemId] = reminder;
    }
    return parsed;
  }

  static List<Map<String, dynamic>> itemRemindersToJson(
    Map<String, ItemReminder> reminders,
  ) => [for (final reminder in reminders.values) reminder.toJson()];
}

/// A past state of a note's content from its edit history. Only content is
/// versioned (title/body/checklist/kind), never organizational state like
/// color, pins, or labels.
class NoteVersion {
  final String id;
  final String noteId;
  final NoteKind kind;
  final String title;
  final String content;
  final List<ChecklistItem> items;

  /// Who authored this state; null for the note's original/legacy snapshot.
  final UserRef? editedBy;
  final DateTime createdAt;

  const NoteVersion({
    required this.id,
    required this.noteId,
    this.kind = NoteKind.text,
    this.title = '',
    this.content = '',
    this.items = const [],
    this.editedBy,
    required this.createdAt,
  });

  bool get isChecklist => kind == NoteKind.checklist;

  factory NoteVersion.fromJson(Map<String, dynamic> json) => NoteVersion(
    id: json['id'] as String,
    noteId: json['note_id'] as String? ?? '',
    kind: NoteKind.fromWire(json['kind'] as String?),
    title: json['title'] as String? ?? '',
    content: json['content'] as String? ?? '',
    items: ((json['items'] as List?) ?? const [])
        .map((j) => ChecklistItem.fromJson(j as Map<String, dynamic>))
        .toList(),
    editedBy: json['edited_by'] == null
        ? null
        : UserRef.fromJson(json['edited_by'] as Map<String, dynamic>),
    // Parsed the same way as Note.created_at/updated_at (no toLocal), so the
    // timeline's timestamps line up with the note's own "Edited" stamp.
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '') ??
        DateTime.now(),
  );
}

class Label {
  final String id;

  /// The workspace this label belongs to. Labels are a shared taxonomy: every
  /// member of that workspace sees and uses the same set.
  final String workspaceId;
  final String name;

  /// Hex colour (`#RRGGBB`) for the label's chip/dot, or null for the theme
  /// default. [icon] is a stable key into the client's curated icon set (see
  /// `util/label_style.dart`), or null for the default label glyph.
  final String? color;
  final String? icon;

  /// Order in the sidebar's label list. Same sparse-position trick as
  /// [Stage.position].
  final double position;

  /// The one collection the label is offered in, or null for every
  /// collection of its workspace. A note filed elsewhere never carries it.
  final String? collectionId;

  const Label({
    required this.id,
    required this.name,
    this.workspaceId = '',
    this.color,
    this.icon,
    this.position = 0,
    this.collectionId,
  });

  factory Label.fromJson(Map<String, dynamic> json) => Label(
    id: json['id'] as String,
    workspaceId: json['workspace_id'] as String? ?? '',
    name: json['name'] as String,
    color: json['color'] as String?,
    icon: json['icon'] as String?,
    position: (json['position'] as num?)?.toDouble() ?? 0,
    collectionId: json['collection_id'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'workspace_id': workspaceId,
    'name': name,
    if (color != null) 'color': color,
    if (icon != null) 'icon': icon,
    'position': position,
    if (collectionId != null) 'collection_id': collectionId,
  };

  /// Whether a note filed in [collectionId] may carry this label.
  bool fits(String? collectionId) =>
      this.collectionId == null || this.collectionId == collectionId;

  Label copyWith({
    String? name,
    String? color,
    String? icon,
    double? position,
  }) => Label(
    id: id,
    workspaceId: workspaceId,
    name: name ?? this.name,
    color: color ?? this.color,
    icon: icon ?? this.icon,
    position: position ?? this.position,
    collectionId: collectionId,
  );
}

/// A label's new scope: [collectionId], or the whole workspace when null.
/// Passing no scope at all leaves the label's scope as it is.
class LabelScope {
  final String? collectionId;
  const LabelScope(this.collectionId);
}

/// A board column. Stages are workspace state like labels, every member sees
/// the same board, but a separate system on purpose: a note carries any number
/// of labels and at most one stage. Nothing here refers to [Label], and nothing
/// in [Label] refers to this.
///
/// Stages carry no icon: a column header is text-led, and a glyph per column is
/// noise rather than information.
@immutable
class Stage {
  final String id;
  final String workspaceId;
  final String? collectionId;
  final String name;

  /// Hex colour (`#RRGGBB`) for the column header, or null for the theme
  /// default.
  final String? color;

  /// Left-to-right order on the board.
  final double position;

  const Stage({
    required this.id,
    required this.name,
    this.workspaceId = '',
    this.collectionId,
    this.color,
    this.position = 0,
  });

  factory Stage.fromJson(Map<String, dynamic> json) => Stage(
    id: json['id'] as String,
    workspaceId: json['workspace_id'] as String? ?? '',
    collectionId: json['collection_id'] as String?,
    name: json['name'] as String,
    color: json['color'] as String?,
    position: (json['position'] as num?)?.toDouble() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'workspace_id': workspaceId,
    'collection_id': collectionId,
    'name': name,
    if (color != null) 'color': color,
    'position': position,
  };

  Stage copyWith({String? name, String? color, double? position}) => Stage(
    id: id,
    workspaceId: workspaceId,
    collectionId: collectionId,
    name: name ?? this.name,
    color: color ?? this.color,
    position: position ?? this.position,
  );
}

@immutable
class AuthUser {
  final String id;
  final String name;
  final String email;

  /// False for an account made by single sign-on: it has no password to
  /// confirm an email change or a deletion with.
  final bool hasPassword;

  /// Version of the profile picture; null when there is none.
  final int? avatar;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.hasPassword = true,
    this.avatar,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String,
    name: (json['name'] ?? json['username'] ?? '') as String,
    email: json['email'] as String? ?? '',
    // Absent from servers older than single sign-on, and from profiles
    // cached by older builds; every account had a password then.
    hasPassword: json['has_password'] != false,
    avatar: (json['avatar'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'has_password': hasPassword,
    if (avatar != null) 'avatar': avatar,
  };
}
