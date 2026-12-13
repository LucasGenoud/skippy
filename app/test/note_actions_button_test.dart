import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/l10n/l10n.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/widgets/editor/note_actions_button.dart';
import 'package:skippy/widgets/move_note_sheet.dart';
import 'finders.dart';

/// The app-bar menu is the "do things *to* this note" half of the editor. It
/// must stay one flat list: an earlier design nested the rarer half behind
/// "More note options", which put common-but-infrequent actions such as
/// Move to column three taps deep.
void main() {
  Widget menu({
    bool isOwner = true,
    NoteKind kind = NoteKind.text,
    void Function(NoteKind)? onConvert,
    ValueChanged<NoteRewriteTask>? onRewrite,
    ValueChanged<int>? onGridSpan,
    bool fromBoard = false,
    ValueChanged<NoteMoveTarget>? onMove,
    VoidCallback? onCopy,
    VoidCallback? onArchive,
    bool archived = false,
    VoidCallback? onDelete,
    VoidCallback? onShare,
    bool rewriting = false,
    VoidCallback? onTranscribe,
    VoidCallback? onLabels,
    String? labelsHint,
    String? placeHint,
  }) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(
        actions: [
          NoteActionsButton(
            isOwner: isOwner,
            kind: kind,
            onShare: onShare ?? () {},
            onDelete: onDelete ?? () {},
            onDuplicate: () {},
            onCopy: onCopy,
            onArchive: onArchive,
            archived: archived,
            moveTargets: [
              if (fromBoard) NoteMoveTarget.stage,
              NoteMoveTarget.workspace,
            ],
            onMove: onMove ?? (_) {},
            onHistory: () {},
            onConvert: onConvert,
            onRewrite: onRewrite,
            onGridSpan: onGridSpan,
            rewriting: rewriting,
            onTranscribe: onTranscribe,
            onLabels: onLabels,
            labelsHint: labelsHint,
            placeHint: placeHint,
          ),
        ],
      ),
    ),
  );

  testWidgets('the organize rows say where the note is now', (tester) async {
    var labels = 0;
    await tester.pumpWidget(
      menu(
        onLabels: () => labels++,
        labelsHint: 'Work, Ideas',
        placeHint: 'Home · General',
      ),
    );
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    expect(find.text('Work, Ideas'), findsOneWidget);
    expect(find.text('Home · General'), findsOneWidget);
    // Organize rows lead the list, under the one-tap actions.
    expect(
      tester.getTopLeft(find.text('Labels')).dy,
      lessThan(tester.getTopLeft(find.text('Version history')).dy),
    );
    await tester.tap(find.text('Labels'));
    await tester.pumpAndSettle();
    expect(labels, 1);
  });

  testWidgets('every note action is one tap inside a single flat sheet', (
    tester,
  ) async {
    await tester.pumpWidget(menu(fromBoard: true));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    for (final label in ['Share', 'Move to…', 'Version history', 'Duplicate']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Delete'), findsOneWidget);
    // No second level to navigate.
    expect(find.text('More note options'), findsNothing);
    // Only what the note offers: no copy or archive callback, no tile.
    expect(find.text('Copy'), findsNothing);
    expect(find.text('Archive'), findsNothing);
  });

  testWidgets('the frequent actions share one row above the rest', (
    tester,
  ) async {
    var copied = false;
    await tester.pumpWidget(menu(onCopy: () => copied = true));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    final copy = tester.getCenter(find.text('Copy'));
    expect(tester.getCenter(find.text('Share')).dy, copy.dy);
    expect(tester.getCenter(find.text('Delete')).dy, copy.dy);
    expect(
      tester.getCenter(find.text('Version history')).dy,
      greaterThan(copy.dy),
    );

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, isTrue);
  });

  testWidgets('the kinds of move are one row that opens on the first', (
    tester,
  ) async {
    NoteMoveTarget? opened;
    await tester.pumpWidget(
      menu(fromBoard: true, onMove: (target) => opened = target),
    );
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    expect(find.text('Move to column'), findsNothing);
    expect(find.text('Move to workspace'), findsNothing);
    await tester.tap(find.text('Move to…'));
    await tester.pumpAndSettle();
    expect(opened, NoteMoveTarget.stage);
  });

  testWidgets('rewrite is a chip row and the kind a segmented choice', (
    tester,
  ) async {
    NoteRewriteTask? rewritten;
    NoteKind? converted;
    await tester.pumpWidget(
      menu(
        kind: NoteKind.text,
        onRewrite: (mode) => rewritten = mode,
        onConvert: (target) => converted = target,
      ),
    );

    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    expect(find.text('Rewrite with AI'), findsOneWidget);
    expect(find.text('Make concise'), findsOneWidget);
    expect(find.text('Type'), findsOneWidget);
    // The note's own kind is shown, and picking it again changes nothing.
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Checklist'), findsOneWidget);
    expect(find.text('Markdown'), findsOneWidget);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(converted, isNull);
    expect(find.text('Type'), findsOneWidget);

    await tester.tap(find.text('Checklist'));
    await tester.pumpAndSettle();
    expect(converted, NoteKind.checklist);

    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Fix grammar'));
    await tester.tap(find.text('Fix grammar'));
    await tester.pumpAndSettle();
    expect(rewritten, kDefaultNoteRewriteTasks[1]);
  });

  testWidgets('a custom rewrite asks for the instruction to send', (
    tester,
  ) async {
    NoteRewriteTask? rewritten;
    await tester.pumpWidget(menu(onRewrite: (task) => rewritten = task));

    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Custom…'));
    await tester.tap(find.text('Custom…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rewrite-instruction')),
      '  Make it rhyme ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rewrite-instruction-submit')));
    await tester.pumpAndSettle();
    // The dialog waits out its dismissal before answering.
    await tester.pump(const Duration(seconds: 1));

    expect(rewritten?.isFreeText, isTrue);
    expect(rewritten?.prompt, 'Make it rhyme');
  });

  testWidgets('audio notes are convertible away from but never into', (
    tester,
  ) async {
    await tester.pumpWidget(menu(kind: NoteKind.audio, onConvert: (_) {}));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Checklist'), findsOneWidget);
  });

  testWidgets('an audio transcript can be rewritten with AI', (tester) async {
    NoteRewriteTask? rewritten;
    await tester.pumpWidget(
      menu(kind: NoteKind.audio, onRewrite: (task) => rewritten = task),
    );
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    expect(find.text('Rewrite with AI'), findsOneWidget);
    await tester.ensureVisible(find.text(kDefaultNoteRewriteTasks.first.label));
    await tester.tap(find.text(kDefaultNoteRewriteTasks.first.label));
    await tester.pumpAndSettle();
    expect(rewritten, kDefaultNoteRewriteTasks.first);
  });

  testWidgets('card width choices report the selected span', (tester) async {
    int? selected;
    await tester.pumpWidget(menu(onGridSpan: (span) => selected = span));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    expect(find.text('Card width'), findsOneWidget);
    await tester.tap(find.text('2 columns'));
    await tester.pumpAndSettle();
    expect(selected, 2);
  });

  testWidgets('a rewrite in flight replaces the trigger with a spinner', (
    tester,
  ) async {
    await tester.pumpWidget(menu(onRewrite: (_) {}, rewriting: true));
    expect(
      find.byKey(const ValueKey('editor-rewrite-progress')),
      findsOneWidget,
    );
  });

  testWidgets('Move to column is absent unless the note came from a board', (
    tester,
  ) async {
    await tester.pumpWidget(menu());
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    // With one kind of destination, the row names it.
    expect(find.text('Move to…'), findsNothing);
    expect(find.text('Move to workspace'), findsOneWidget);
  });

  testWidgets('only the owner is offered Delete', (tester) async {
    await tester.pumpWidget(menu(isOwner: false));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('an audio note can be transcribed again on demand', (
    tester,
  ) async {
    var transcribed = false;
    await tester.pumpWidget(
      menu(kind: NoteKind.audio, onTranscribe: () => transcribed = true),
    );
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Transcribe again'));
    await tester.pumpAndSettle();
    expect(transcribed, isTrue);
  });

  testWidgets('French labels fit the sheet on a phone', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L10n.use(const Locale('fr'));
    addTearDown(() => L10n.use(L10n.fallback));

    await tester.pumpWidget(
      menu(
        kind: NoteKind.checklist,
        onCopy: () {},
        onConvert: (_) {},
        onArchive: () {},
        archived: true,
      ),
    );
    await tester.tap(findAction('Actions de la note'));
    await tester.pumpAndSettle();

    // The type picker names the kind in a word, not "Liste de tâches".
    expect(find.text('Liste'), findsOneWidget);
    // The quick tiles shrink their labels together rather than cut one.
    for (final label in ['Copier', 'Partager', 'Désarchiver', 'Supprimer']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
    }
  });
}
