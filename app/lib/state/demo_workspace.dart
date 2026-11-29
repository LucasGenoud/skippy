import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/services.dart' show rootBundle;

import '../models/collection.dart';
import '../models/note.dart';
import '../models/saved_view.dart';
import '../util/backup.dart';
import 'drawing.dart';
import 'note_links.dart';
import 'sparse_position.dart';
import 'tracker.dart';

const kDemoWorkspaceName = 'Demo';

/// The pictures the demo attaches, bundled with the app.
const kDemoPhotos = ['sunset', 'tiles', 'tram', 'nata'];

const _photoMime = 'image/jpeg';

Future<List<BackupAttachment>> loadDemoPhotos() async => [
  for (final name in kDemoPhotos)
    BackupAttachment(
      filename: '$name.jpg',
      mime: _photoMime,
      bytes: (await rootBundle.load(
        'assets/demo/$name.jpg',
      )).buffer.asUint8List(),
    ),
];

// Backup ids are local to the backup: the import gives everything new ids.
const _general = 'general';
const _projects = 'projects';
const _journal = 'journal';
const _recipes = 'recipes';

const _work = 'work';
const _home = 'home';
const _travel = 'travel';
const _ideas = 'ideas';
const _reading = 'reading';

const _stageIdeas = 'stage-ideas';
const _stageDoing = 'stage-doing';
const _stageReview = 'stage-review';
const _stageDone = 'stage-done';

// Notes other notes link to. A link names a UUID, so these are UUIDs.
const _onboardingId = 'd3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e01';
const _pastaId = 'd3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e02';
const _shakshukaId = 'd3e0c8a2-5b1f-4c7e-9a40-6f2b1c8d0e03';

/// A workspace with examples of what Skippy does: every note kind, the four
/// collection layouts, labels, smart views, reminders, links and pictures.
/// Dates are relative to [now], so reminders are ahead and the journal and
/// trackers are recent.
BackupWorkspace demoWorkspace(
  DateTime now, {
  List<BackupAttachment> photos = const [],
}) {
  final demo = _DemoBuilder(now);

  return BackupWorkspace(
    id: 'demo',
    name: kDemoWorkspaceName,
    isDefault: false,
    collections: [
      _collection(_general, 'General', 'masonry', icon: 'inbox', at: 0),
      _collection(_projects, 'Projects', 'board', icon: 'rocket', at: 1),
      _collection(_journal, 'Journal', 'calendar', icon: 'stories', at: 2),
      _collection(_recipes, 'Recipes', 'list', icon: 'restaurant', at: 3),
    ],
    labels: const [
      BackupLabel(id: _work, name: 'Work', color: '#1A73E8', icon: 'work'),
      BackupLabel(
        id: _home,
        name: 'Home',
        color: '#188038',
        icon: 'home',
        position: kPositionGap,
      ),
      BackupLabel(
        id: _travel,
        name: 'Travel',
        color: '#FF7043',
        icon: 'travel',
        position: 2 * kPositionGap,
      ),
      BackupLabel(
        id: _ideas,
        name: 'Ideas',
        color: '#9334E6',
        icon: 'idea',
        position: 3 * kPositionGap,
      ),
      BackupLabel(
        id: _reading,
        name: 'Reading',
        color: '#00897B',
        icon: 'book',
        position: 4 * kPositionGap,
      ),
    ],
    stages: const [
      BackupStage(
        id: _stageIdeas,
        collectionId: _projects,
        name: 'Ideas',
        color: '#5F6368',
      ),
      BackupStage(
        id: _stageDoing,
        collectionId: _projects,
        name: 'In progress',
        color: '#1A73E8',
        position: kPositionGap,
      ),
      BackupStage(
        id: _stageReview,
        collectionId: _projects,
        name: 'Review',
        color: '#FF7043',
        position: 2 * kPositionGap,
      ),
      BackupStage(
        id: _stageDone,
        collectionId: _projects,
        name: 'Done',
        color: '#188038',
        position: 3 * kPositionGap,
      ),
    ],
    savedViews: const [
      SavedView(
        id: 'view-soon',
        name: 'Coming up',
        query: 'has:reminder',
        icon: 'alarm',
        color: '#FF7043',
      ),
      SavedView(
        id: 'view-work',
        name: 'Open work',
        query: 'label:work is:open',
        icon: 'task',
        color: '#1A73E8',
        position: kPositionGap,
      ),
    ],
    notes: [
      ...demo.general(photos),
      ...demo.projects(),
      ...demo.journal(),
      ...demo.recipes(),
    ],
  );
}

NoteCollection _collection(
  String id,
  String name,
  String layout, {
  required String icon,
  required int at,
}) => NoteCollection(
  id: id,
  workspaceId: 'demo',
  name: name,
  icon: icon,
  layout: layout,
  position: at * kPositionGap,
);

class _DemoBuilder {
  _DemoBuilder(this.now);

  final DateTime now;
  var _itemCount = 0;

  /// Local time [days] from today at [hour]:[minute].
  DateTime _day(int days, [int hour = 9, int minute = 0]) =>
      DateTime(now.year, now.month, now.day + days, hour, minute);

  BackupChecklistItem _item(String text, {int depth = 0, bool done = false}) =>
      BackupChecklistItem(
        id: 'item-${_itemCount++}',
        text: text,
        done: done,
        depth: depth,
      );

  BackupNote _note({
    required String id,
    required String collection,
    required int at,
    NoteKind kind = NoteKind.text,
    String title = '',
    String content = '',
    List<BackupChecklistItem> items = const [],
    String color = 'default',
    NotePattern pattern = NotePattern.none,
    bool pinned = false,
    bool archived = false,
    bool trashed = false,
    int gridSpan = 1,
    String? stage,
    DateTime? reminderAt,
    ReminderRepeat? reminderRepeat,
    List<ItemReminder> itemReminders = const [],
    DateTime? created,
    DateTime? edited,
    List<String> labels = const [],
    List<BackupAttachment> attachments = const [],
  }) {
    final createdAt = created ?? _day(-3 - at, 10);
    return BackupNote(
      collectionId: collection,
      id: id,
      kind: kind,
      title: title,
      content: content,
      items: items,
      color: color,
      pattern: pattern,
      pinned: pinned,
      archived: archived,
      trashed: trashed,
      position: at * kPositionGap,
      gridSpan: gridSpan,
      stageId: stage,
      stagePosition: at * kPositionGap,
      reminderAt: reminderAt,
      reminderRepeat: reminderRepeat,
      itemReminders: itemReminders,
      createdAt: createdAt,
      updatedAt: edited ?? createdAt,
      labelIds: labels,
      attachments: attachments,
    );
  }

  List<BackupNote> general(List<BackupAttachment> photos) {
    final reserve = _item('Reserve a table at Taberna');
    return [
      _note(
        id: 'lisbon',
        collection: _general,
        at: 0,
        kind: NoteKind.checklist,
        title: 'Lisbon weekend',
        color: 'orange',
        pinned: true,
        reminderAt: _day(4, 7, 30),
        labels: [_travel],
        items: [
          _item('Pack'),
          _item('Rain jacket', depth: 1),
          _item('Camera charger', depth: 1, done: true),
          _item('Adapters', depth: 1),
          _item('Book the train', done: true),
          reserve,
          _item('Sunset at Miradouro da Graça'),
        ],
        itemReminders: [ItemReminder(itemId: reserve.id, at: _day(1, 18))],
      ),
      _note(
        id: 'gifts',
        collection: _general,
        at: 1,
        title: 'Gift ideas for Sam',
        content:
            'Film camera from the flea market\n'
            'A pottery class for two\n'
            'That book on Japanese gardens',
        color: 'yellow',
        pattern: NotePattern.stars,
        pinned: true,
        labels: [_ideas],
      ),
      _note(
        id: 'photos',
        collection: _general,
        at: 2,
        title: 'Lisbon, last spring',
        content: 'Tiles in Alfama, the 28 tram, and the light at Graça.',
        gridSpan: 2,
        labels: [_travel],
        attachments: photos,
      ),
      _note(
        id: 'launch',
        collection: _general,
        at: 3,
        kind: NoteKind.markdown,
        title: 'Q4 launch',
        color: 'blue',
        labels: [_work],
        content:
            '## Goals\n'
            '- Ship the new **onboarding**, see '
            '${noteLinkToken(_onboardingId, 'Onboarding flow')}\n'
            '- Cut sign-up time in half\n\n'
            '## Timeline\n'
            '1. Design review on Monday\n'
            '2. Beta to 200 users\n'
            '3. Public launch\n\n'
            '> Keep the first screen to one question.',
      ),
      _note(
        id: 'groceries',
        collection: _general,
        at: 4,
        kind: NoteKind.checklist,
        title: 'Groceries',
        labels: [_home],
        items: [
          _item('Oat milk'),
          _item('Sourdough'),
          _item('Tagliatelle'),
          _item('Parmesan'),
          _item('Lemons', done: true),
          _item('Basil', done: true),
        ],
      ),
      _note(
        id: 'water',
        collection: _general,
        at: 5,
        kind: NoteKind.tracker,
        title: 'Glasses of water',
        color: 'teal',
        content: _tracker(TrackerStyle.count, [5, 8, 7, 6, 8, 7, 8]),
      ),
      _note(
        id: 'garden',
        collection: _general,
        at: 6,
        kind: NoteKind.drawing,
        title: 'Balcony garden',
        content: _gardenSketch(),
        labels: [_home],
      ),
      _note(
        id: 'run',
        collection: _general,
        at: 7,
        kind: NoteKind.tracker,
        title: 'Morning run',
        color: 'green',
        content: _tracker(TrackerStyle.habit, [
          1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 1, 1, 0, 0, 1, 1, //
        ]),
      ),
      _note(
        id: 'priya',
        collection: _general,
        at: 8,
        kind: NoteKind.checklist,
        title: '1:1 with Priya',
        reminderAt: _day(1, 10),
        labels: [_work],
        items: [
          _item('Hiring plan'),
          _item('Offsite dates', done: true),
          _item('Feedback on the beta'),
        ],
      ),
      _note(
        id: 'bookmark',
        collection: _general,
        at: 9,
        content: 'https://docs.skippy-notes.com',
        labels: [_reading],
      ),
      _note(
        id: 'plants',
        collection: _general,
        at: 10,
        title: 'Water the plants',
        content: 'Fern and monstera on Sunday. Cactus once a month.',
        color: 'green',
        reminderAt: _nextSunday(),
        reminderRepeat: ReminderRepeat.weekly,
        labels: [_home],
      ),
      _note(
        id: 'reading',
        collection: _general,
        at: 11,
        title: 'To read',
        content:
            'The Overstory\n'
            'Piranesi\n'
            'Four Thousand Weeks\n'
            'The Remains of the Day',
        color: 'gray',
        labels: [_reading],
      ),
      _note(
        id: 'dinner',
        collection: _general,
        at: 12,
        kind: NoteKind.markdown,
        title: 'Dinners this week',
        content:
            '- **Thursday**: ${noteLinkToken(_pastaId, 'Pasta al limone')}\n'
            '- **Saturday**: ${noteLinkToken(_shakshukaId, 'Shakshuka')}, '
            'friends over',
        labels: [_home],
      ),
      _note(
        id: 'about',
        collection: _general,
        at: 13,
        kind: NoteKind.markdown,
        title: 'About this demo',
        content:
            'Everything in this workspace is an example. Open notes, move '
            'them around, and try each collection in the sidebar: a board, '
            'a calendar journal and a list.\n\n'
            'When you are done, delete the whole workspace from the '
            'workspace menu. Your own notes are not in it.',
      ),
      _note(
        id: 'archived',
        collection: _general,
        at: 14,
        kind: NoteKind.checklist,
        title: 'Summer packing',
        archived: true,
        items: [_item('Sunscreen', done: true), _item('Hat', done: true)],
      ),
      _note(
        id: 'trashed',
        collection: _general,
        at: 15,
        title: 'Old wifi name',
        content: 'Moved to the new router in September.',
        trashed: true,
      ),
    ];
  }

  List<BackupNote> projects() => [
    _note(
      id: 'widget-idea',
      collection: _projects,
      at: 0,
      stage: _stageIdeas,
      title: 'Dark mode for the widget',
      content: 'Follow the system setting, keep the accent colour.',
      labels: [_ideas],
    ),
    _note(
      id: 'maps-idea',
      collection: _projects,
      at: 1,
      stage: _stageIdeas,
      title: 'Offline maps for place reminders',
      color: 'yellow',
      labels: [_ideas],
    ),
    _note(
      id: _onboardingId,
      collection: _projects,
      at: 2,
      stage: _stageDoing,
      kind: NoteKind.checklist,
      title: 'Onboarding flow',
      color: 'blue',
      labels: [_work],
      reminderAt: _day(3, 17),
      items: [
        _item('Pick a first collection', done: true),
        _item('Import from Keep'),
        _item('Map the labels', depth: 1),
        _item('Invite a friend'),
      ],
    ),
    _note(
      id: 'pricing',
      collection: _projects,
      at: 3,
      stage: _stageDoing,
      title: 'Pricing page copy',
      content: 'One plan, self-hosted free. Lead with privacy, then sync.',
      labels: [_work],
    ),
    _note(
      id: 'release',
      collection: _projects,
      at: 4,
      stage: _stageReview,
      kind: NoteKind.markdown,
      title: 'Release notes 1.4',
      color: 'orange',
      labels: [_work],
      content:
          '### New\n- Calendar layout\n- Habit tracker\n\n'
          '### Fixed\n- Search finds text in pictures',
    ),
    _note(
      id: 'api',
      collection: _projects,
      at: 5,
      stage: _stageDone,
      kind: NoteKind.checklist,
      title: 'Move to the new API',
      color: 'green',
      items: [
        _item('Tokens', done: true),
        _item('Rate limits', done: true),
        _item('Docs', done: true),
      ],
    ),
  ];

  List<BackupNote> journal() {
    BackupNote entry(int daysAgo, String title, String content, {int at = 0}) {
      final written = _day(-daysAgo, 21, 15);
      return _note(
        id: 'journal-$daysAgo',
        collection: _journal,
        at: at,
        kind: NoteKind.markdown,
        title: title,
        content: content,
        created: written,
        edited: written,
      );
    }

    return [
      entry(0, 'Quiet evening', 'Finished *Piranesi*. Tea, rain, early night.'),
      entry(
        1,
        'Market morning',
        'Bought too many lemons again. Pasta al limone it is.',
        at: 1,
      ),
      entry(2, 'Long run', 'Ten kilometres along the river, no stops.', at: 2),
      entry(4, 'Call with Mum', 'She is planting tulips for spring.', at: 3),
      entry(
        6,
        'Sketching',
        'Drew the balcony plan. Basil gets the sunny corner.',
        at: 4,
      ),
      entry(9, 'First frost', 'The fern came inside for winter.', at: 5),
      entry(13, 'Museum day', 'The azulejo museum, finally.', at: 6),
      entry(
        365,
        'A year ago',
        'Landed in Lisbon. The light here is something else.',
        at: 7,
      ),
    ];
  }

  List<BackupNote> recipes() => [
    _note(
      id: _pastaId,
      collection: _recipes,
      at: 0,
      kind: NoteKind.markdown,
      title: 'Pasta al limone',
      color: 'yellow',
      labels: [_home],
      content:
          '**Serves 2, 20 minutes**\n\n'
          '- 200 g tagliatelle\n- 2 lemons, zest and juice\n'
          '- 40 g butter\n- 50 g parmesan\n\n'
          '1. Cook the pasta, keep a cup of the water.\n'
          '2. Melt the butter with the zest.\n'
          '3. Toss everything with a splash of pasta water.',
    ),
    _note(
      id: _shakshukaId,
      collection: _recipes,
      at: 1,
      kind: NoteKind.markdown,
      title: 'Shakshuka',
      color: 'red',
      content:
          'Peppers and onion, then tomatoes, cumin and paprika. '
          'Make wells, crack in the eggs, cover until just set.',
    ),
    _note(
      id: 'oats',
      collection: _recipes,
      at: 2,
      kind: NoteKind.checklist,
      title: 'Overnight oats',
      items: [
        _item('Oats and milk, half and half'),
        _item('Chia seeds'),
        _item('Berries in the morning'),
      ],
    ),
  ];

  DateTime _nextSunday() {
    final days = (DateTime.sunday - now.weekday) % DateTime.daysPerWeek;
    return _day(days == 0 ? DateTime.daysPerWeek : days, 10);
  }

  /// A tracker whose log ends today: [perDay] counts back from today.
  String _tracker(TrackerStyle style, List<int> perDay) {
    var tracker = Tracker(style: style);
    for (var i = 0; i < perDay.length; i++) {
      tracker = tracker.add(_day(-i), perDay[i]);
    }
    return tracker.encode();
  }
}

/// A sun over three pots of flowers, drawn as pen strokes.
String _gardenSketch() {
  const ink = null;
  const sun = 0xF9A825;
  const leaf = 0x43A047;
  const terracotta = 0xC0623E;
  const petals = [0xE53935, 0x8E24AA, 0xFB8C00];

  List<Offset> arc(Offset c, double r, [double from = 0, double to = 360]) => [
    for (var a = from; a <= to; a += 12)
      c + Offset.fromDirection(a * math.pi / 180, r),
  ];

  final strokes = <Stroke>[
    Stroke(color: sun, width: 10, points: arc(const Offset(820, 150), 70)),
    for (var a = 0; a < 360; a += 45)
      Stroke(
        color: sun,
        width: 8,
        points: [
          const Offset(820, 150) + Offset.fromDirection(a * math.pi / 180, 95),
          const Offset(820, 150) + Offset.fromDirection(a * math.pi / 180, 125),
        ],
      ),
    const Stroke(
      color: ink,
      width: 6,
      points: [Offset(60, 690), Offset(940, 690)],
    ),
  ];

  for (var i = 0; i < 3; i++) {
    final x = 220.0 + i * 260;
    final top = 560.0;
    strokes
      ..add(
        Stroke(
          color: terracotta,
          width: 8,
          points: [
            Offset(x - 80, top),
            Offset(x + 80, top),
            Offset(x + 60, 690),
            Offset(x - 60, 690),
            Offset(x - 80, top),
          ],
        ),
      )
      ..add(
        Stroke(
          color: leaf,
          width: 7,
          points: [Offset(x, top), Offset(x + 6, 420), Offset(x, 330)],
        ),
      )
      ..add(
        Stroke(
          color: leaf,
          width: 7,
          points: [
            Offset(x + 4, 470),
            Offset(x + 50, 430),
            Offset(x + 70, 440),
          ],
        ),
      );
    final head = Offset(x, 300);
    for (var a = 0; a < 360; a += 60) {
      final centre = head + Offset.fromDirection(a * math.pi / 180, 34);
      strokes.add(Stroke(color: petals[i], width: 8, points: arc(centre, 22)));
    }
    strokes.add(Stroke(color: sun, width: 20, points: [head]));
  }
  return Drawing(strokes).encode();
}
