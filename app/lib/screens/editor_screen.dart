import 'dart:async';

import '../widgets/collection_settings.dart';
import 'package:animations/animations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/dropped_file.dart';
import '../models/note.dart';
import '../state/checklist_tree.dart';
import '../state/drawing.dart';
import '../state/tracker.dart';
import '../state/editor_history.dart';
import '../state/inline_images.dart';
import '../state/note_links.dart';
import '../state/note_availability.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../util/home_widgets.dart';
import '../util/keyboard.dart';
import '../util/label_style.dart';
import '../util/linkify.dart';
import '../util/motion.dart';
import '../util/note_routes.dart';
import '../util/platform.dart';
import '../util/snack.dart';
import '../util/widget_payload.dart';
import 'history_screen.dart';
import '../widgets/checklist/animated_checklist.dart';
import '../widgets/animated_presence.dart';
import '../widgets/animated_reveal.dart';
import '../widgets/audio_player.dart';
import '../widgets/color_picker.dart';
import '../widgets/drawing/drawing_canvas.dart';
import '../widgets/tracker/tracker_editor.dart';
import '../widgets/editor/add_to_home_screen_help.dart';
import '../widgets/editor/attachment_tiles.dart';
import '../widgets/editor/compose_bar_reveal.dart';
import '../widgets/editor/editor_bottom_bar.dart';
import '../widgets/editor/editor_morph.dart';
import '../widgets/editor/editor_resize.dart';

export '../widgets/editor/editor_morph.dart' show MorphSource;
import '../widgets/editor/highlighted_text_field.dart';
import '../widgets/editor/note_actions_button.dart';
import '../widgets/note_actions.dart';
import '../widgets/editor/note_links_panel.dart';
import '../widgets/file_drop.dart';
import '../widgets/labels_sheet.dart';
import '../widgets/link_preview.dart';
import '../widgets/move_note_sheet.dart';
import '../state/markdown_editing.dart';
import '../widgets/link_summary_indicator.dart';
import '../widgets/app_icon_button.dart';
import '../widgets/deferred_build.dart';
import '../widgets/markdown_toolbar.dart';
import '../widgets/note_zoom.dart';
import '../widgets/paste_files.dart';
import '../widgets/pick_image.dart';
import '../widgets/pin_icon.dart';
import '../widgets/reminders/reminder_editing.dart';
import '../widgets/screen_width.dart';
import '../widgets/transcribing_indicator.dart';
import '../widgets/state_cross_fade.dart';
import '../widgets/inline_note_image.dart';
import '../widgets/note_markdown.dart';
import '../widgets/note_pattern.dart';
import '../l10n/l10n.dart';

part 'editor_screen_actions.dart';
part 'editor_screen_checklist.dart';
part 'editor_screen_edge_swipe.dart';
part 'editor_screen_links.dart';
part 'editor_screen_uploads.dart';

/// Full-screen note editor. Everything autosaves as you type (the store
/// debounces the network write); empty notes are discarded on close, exactly
/// on wide layouts.
///
/// With [noteId] null this is the "new note" editor: the note is only created
/// in the store on the first actual change, so backing out of an untouched
/// editor never produces a phantom note.
///
/// The editor keeps a session history of the note's content, undo/redo
/// buttons in the bottom bar (typing bursts group into single steps; checks,
/// adds, removes, reorders and conversions are each their own step).
class EditorScreen extends StatefulWidget {
  final String? noteId;
  final NoteKind kind;

  /// Presented as a centered dialog (wide/desktop layouts) rather than a
  /// fullscreen route: the body shrinks to its content and the back arrow
  /// becomes a close button. Use [openNoteEditor] instead of setting this
  /// directly.
  final bool modal;

  /// Labels a new note starts with, the view it was composed in (a label
  /// filter) files it automatically. Ignored when [noteId] is given.
  final Set<String> labelIds;

  /// Board column a note composed from that column starts in.
  final String? stageId;

  /// Whether this editor was opened from the board. Column placement is a
  /// board-specific control, so it stays out of the ordinary note editor.
  final bool openedFromBoard;

  /// Opens a checklist with its empty "add item" row focused and the keyboard
  /// up, ready to type. For the home-screen widget's Add item row: a widget
  /// takes no text input on either platform, so the item is written here.
  final bool addChecklistItem;

  const EditorScreen({
    super.key,
    this.noteId,
    this.kind = NoteKind.text,
    this.modal = false,
    this.labelIds = const {},
    this.stageId,
    this.openedFromBoard = false,
    this.addChecklistItem = false,
  });

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

/// Whether this layout opens notes as a centered modal
/// instead of fullscreen. Same breakpoint as the quick-add bar.
///
/// Reads the width alone: [MediaQuery.sizeOf] is one aspect covering both axes,
/// so asking it would rebuild the whole editor on every frame of the Android
/// keyboard's slide (the activity is `adjustResize`, so the view really does
/// shrink). See [ScreenWidth].
bool wantsModalEditor(BuildContext context) =>
    ScreenWidth.isAtLeast(context, kWideBreakpoint);

/// Width the wide-layout modal grows to.
const double _modalMaxWidth = 600;

/// Widest the note's own fields get, centred in a wider editor.
const double _editorContentWidth = 680;

/// Only a gesture that begins within this left-hand edge can dismiss the
/// fullscreen editor. Keeping the recognizer out of the arena elsewhere
/// preserves horizontal interactions inside the note.
const double _edgeDismissWidth = 24;
const double _edgeDismissDistance = 72;
const double _edgeDismissFlingVelocity = 700;

/// How far the note has to be pulled down past its top to put the keyboard
/// away. Far enough that a scroll back to the top never does it by accident.
const double _pullToHideKeyboard = 48;

/// Open the editor for the current layout: a centered modal over a dimmed
/// barrier on wide screens, or the given fullscreen container-transform
/// ([openFullscreen], from an enclosing OpenContainer) on narrow ones.
/// Dismissing the modal, barrier tap, Escape, or the close button,
/// finalizes the note exactly like popping the fullscreen editor.
///
/// With [source] the modal grows out of it and shrinks back into it on close,
/// so a card on a desktop grid opens into the editor the way it does on a
/// phone (see [EditorMorph]); without one it fades in from the middle of the
/// screen.
Future<void> openNoteEditor(
  BuildContext context, {
  required VoidCallback openFullscreen,
  String? noteId,
  NoteKind kind = NoteKind.text,
  Set<String> labelIds = const {},
  String? stageId,
  bool openedFromBoard = false,
  MorphSource? source,
}) {
  // Drop focus from whatever field held it (search bar, quick-add, chat
  // composer). Without this the enclosing FocusScope remembers that field
  // and hands focus straight back when the editor pops, resummoning the
  // soft keyboard right as the note closes.
  FocusManager.instance.primaryFocus?.unfocus();
  if (!wantsModalEditor(context)) {
    openFullscreen();
    return Future<void>.value();
  }
  final expansion = ValueNotifier(_lastExpanded);
  // The editor stands in for its source until it has shrunk back into it.
  if (source != null && !Motion.reduced(context)) {
    source.onHidden?.call(true);
  }
  final route = showGeneralDialog<void>(
    context: context,
    // Named so a widget or notification tap can tell this note is already
    // open and raise it instead of stacking a second editor over it.
    routeSettings: noteId == null
        ? null
        : RouteSettings(name: noteRouteName(noteId)),
    barrierDismissible: true,
    barrierLabel: L10n.current.closeNote,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: Motion.slow,
    // The morph wraps the dialog itself in the page, where its laid-out size
    // is known, so the route adds no transition of its own for it.
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        source == null || Motion.reduced(context)
        ? FadeScaleTransition(animation: animation, child: child)
        : child,
    pageBuilder: (context, animation, secondaryAnimation) {
      final morphs = source != null && !Motion.reduced(context);
      return _EditorExpansion(
        notifier: expansion,
        child: _AboveKeyboard(
          expansion: expansion,
          morph: (radius, child) => morphs
              ? Builder(
                  builder: (context) => EditorMorph(
                    animation: animation,
                    source: source,
                    color: _morphColor(context, noteId),
                    endRadius: radius,
                    contentWidth: _editorContentWidth,
                    child: child,
                  ),
                )
              : child,
          child: EditorScreen(
            noteId: noteId,
            kind: kind,
            modal: true,
            labelIds: labelIds,
            stageId: stageId,
            openedFromBoard: openedFromBoard,
          ),
        ),
      );
    },
  );
  return route.whenComplete(() {
    _lastExpanded = expansion.value;
    expansion.dispose();
  });
}

/// The editor's background for [noteId], which the open/close morph's
/// surface shares so the two meet without a seam.
Color _morphColor(BuildContext context, String? noteId) {
  final theme = Theme.of(context);
  final color = context.select<NotesStore, String?>(
    (store) => noteId == null ? null : store.noteById(noteId)?.color,
  );
  final fill = context.select<SettingsStore, Color?>(
    (settings) =>
        color == null ? null : settings.resolveColor(color, theme.brightness),
  );
  return fill ?? theme.colorScheme.surface;
}

/// Whether the last modal editor was left filling the window, so the next
/// note opens the way the user last chose. Kept for the session only.
bool _lastExpanded = false;

/// Whether the modal editor fills the window instead of floating at
/// [_modalMaxWidth]. Toggled from the editor's top bar.
class _EditorExpansion extends InheritedNotifier<ValueNotifier<bool>> {
  const _EditorExpansion({required super.notifier, required super.child});

  static ValueNotifier<bool>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_EditorExpansion>()?.notifier;
}

/// Centres the modal editor in the space the keyboard leaves, so the line
/// being written never ends up underneath it, and moves it between floating
/// and filling the window.
///
/// Reads the keyboard inset here rather than in the route's page builder: the
/// inset changes on every frame of the keyboard's slide, and only this box
/// needs to follow it, not the editor inside.
class _AboveKeyboard extends StatefulWidget {
  /// Share of the free height the dialog may take.
  static const double _heightShare = 0.85;

  final ValueNotifier<bool> expansion;

  /// Wraps the clipped editor in the open/close morph, given the corner
  /// radius the editor has right now.
  final Widget Function(double radius, Widget child) morph;

  final Widget child;

  const _AboveKeyboard({
    required this.expansion,
    required this.morph,
    required this.child,
  });

  @override
  State<_AboveKeyboard> createState() => _AboveKeyboardState();
}

class _AboveKeyboardState extends State<_AboveKeyboard>
    with SingleTickerProviderStateMixin {
  /// 0 just after a toggle, 1 at rest.
  late final AnimationController _resize = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.expansion.addListener(_toggled);
  }

  @override
  void dispose() {
    widget.expansion.removeListener(_toggled);
    _resize.dispose();
    super.dispose();
  }

  void _toggled() {
    if (Motion.reduced(context)) {
      _resize.value = 1;
    } else {
      _resize.forward(from: 0);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final expanded = widget.expansion.value;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: AnimatedBuilder(
            animation: _resize,
            child: widget.child,
            builder: (context, child) {
              final t = Motion.emphasized.transform(_resize.value);
              // Floating corners round off as the editor reaches the edges.
              final radius = kDialogRadius * (expanded ? 1 - t : t);
              return EditorResizeBox(
                expanded: expanded,
                progress: t,
                child: ConstrainedBox(
                  constraints: expanded
                      ? BoxConstraints.loose(constraints.biggest)
                      : BoxConstraints(
                          maxWidth: _modalMaxWidth,
                          maxHeight:
                              constraints.maxHeight *
                              _AboveKeyboard._heightShare,
                        ),
                  child: widget.morph(
                    radius,
                    ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EditorScreenState extends State<EditorScreen> {
  static const _uuid = Uuid();

  /// [setState] for this library's extensions, which may not call it.
  void _rebuild(VoidCallback change) => setState(change);

  late final NotesStore _store;
  late final SettingsStore _settings;
  late final TextEditingController _titleController;
  late final MarkdownEditingController _contentController;
  final _findController = TextEditingController();
  final _titleFocus = FocusNode();
  final _contentFocus = FocusNode();
  final _formatBarFocus = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _formatBarShown = false;
  final _findFocus = FocusNode();

  String? _noteId;
  bool _closing = false;
  bool _finding = false;
  bool _uploading = false;
  // Page summaries in flight, each with the switch that drops its request.
  final Map<String, Completer<void>> _summaryAborts = {};
  // Files currently mid-upload, shown as dimmed placeholder tiles right where
  // their real attachment tile will appear once the network call resolves.
  final List<DroppedFile> _pendingUploads = [];
  bool _previewMarkdown = false;

  /// What follows a `[[` being typed in the body; null when none is.
  String? _linkQuery;
  bool _reminderPickerOpen = false;
  double _edgeSwipeDistance = 0;
  Offset _edgeSwipeOrigin = Offset.zero;
  bool _edgeSwipeDismissed = false;

  // Marks where the note's content ends, so a tap below it can be told apart.
  final _contentEndKey = GlobalKey();
  // Bumped to hand the caret to the checklist's new-item row.
  final _composerFocusRequests = ValueNotifier<int>(0);
  double _pulledPastTop = 0;
  bool _pullHidKeyboard = false;

  // Undo/redo session history (see EditorHistory for the grouping rules).
  // Replaced outright when the editor switches notes (duplicate).
  late EditorHistory _history;
  bool _restoring = false;

  Note? get _note => _noteId == null ? null : _store.noteById(_noteId!);

  // Backlinks scan every note's text, so they are kept until the store
  // changes instead of being recomputed on each keystroke's rebuild.
  String? _backlinksNoteId;
  List<Note>? _backlinks;

  void _dropBacklinks() => _backlinks = null;

  List<Note> _backlinksTo(String id) {
    if (_backlinks case final cached? when _backlinksNoteId == id) {
      return cached;
    }

    _backlinksNoteId = id;
    return _backlinks = _store.backlinks(id);
  }

  /// Typing while the AI rewrites the note would be lost when the rewrite
  /// lands, so the fields hold still until it does.
  bool get _rewriting => _noteId != null && _store.isRewritingNote(_noteId!);

  @override
  void initState() {
    super.initState();
    _store = context.read<NotesStore>();
    _store.addListener(_dropBacklinks);
    _settings = context.read<SettingsStore>();
    _noteId = widget.noteId;
    if (_noteId != null) _store.beginEditing(_noteId!);
    final note = _note;
    // Existing markdown notes open in their rendered form. A new markdown
    // draft still opens as source so typing can begin immediately.
    _previewMarkdown = note?.kind == NoteKind.markdown;
    _titleController = TextEditingController(text: note?.title ?? '');
    _contentController = MarkdownEditingController(
      text: note?.content ?? '',
      markdownEnabled: (note?.kind ?? widget.kind) == NoteKind.markdown,
    );
    _titleController.addListener(_onTextChanged);
    _contentController.addListener(_onTextChanged);
    _contentController.addListener(_syncLinkQuery);
    _contentFocus.addListener(_syncLinkQuery);
    _contentFocus.addListener(_syncFormatBar);
    _formatBarFocus.addListener(_syncFormatBar);
    _findController.addListener(() => setState(() {}));
    _history = EditorHistory(_currentSnapshot());
    // A brand-new note opens on its title, whatever its kind. But focusing on
    // mount makes iOS raise the keyboard while the open transition (container
    // morph / fade-scale modal) is still animating, the two animations fight
    // and the layout resizes mid-open, which stutters. Wait for the route to
    // finish opening, then focus.
    if (widget.noteId == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusTitleAfterOpen(),
      );
    }
  }

  void _focusTitleAfterOpen() {
    if (!mounted) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      _titleFocus.requestFocus();
      return;
    }
    void onStatus(AnimationStatus status) {
      if (status != AnimationStatus.completed &&
          status != AnimationStatus.dismissed) {
        return;
      }
      animation.removeStatusListener(onStatus);
      if (mounted && status == AnimationStatus.completed) {
        _titleFocus.requestFocus();
      }
    }

    animation.addStatusListener(onStatus);
  }

  @override
  void dispose() {
    _store.removeListener(_dropBacklinks);
    _finalize();
    _composerFocusRequests.dispose();
    _titleController.dispose();
    _contentController.dispose();
    _findController.dispose();
    _titleFocus.dispose();
    _contentFocus.dispose();
    _formatBarFocus.dispose();
    _findFocus.dispose();
    // A summary landing after close is thrown away, so stop paying for it.
    for (final abort in _summaryAborts.values) {
      abort.complete();
    }
    super.dispose();
  }

  // -------------------------------------------------------------------
  // Lifecycle

  NoteKind get _kind => _note?.kind ?? widget.kind;

  void _ensureNote() {
    if (_noteId != null) return;
    _noteId = _store
        .createDraft(
          kind: widget.kind,
          labelIds: widget.labelIds,
          stageId: widget.stageId,
        )
        .id;
    _store.beginEditing(_noteId!, newNote: true);
  }

  void _finalize() {
    if (_closing) return;
    _closing = true;
    if (_noteId == null) {
      return;
    }
    final note = _note;
    if (note != null && note.isChecklist) {
      // Drop rows that are just whitespace before the final save.
      final pruned = [
        for (final item in note.items)
          if (item.text.trim().isNotEmpty) item,
      ];
      if (pruned.length != note.items.length) {
        _store.updateNoteContent(_noteId!, items: pruned);
      }
    }
    final id = _noteId!;
    _store.finalizeNote(
      id,
      retainEmpty: _settings.locationReminderForNote(id) != null,
    );
    // dispose runs while Flutter locks the tree; reveal the updated card once
    // the closing frame has finished.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.endEditing(id));
  }

  void _onTextChanged() {
    if (_restoring) return;
    final title = _titleController.text;
    final content = _contentController.text;
    if (_noteId == null) {
      if (title.trim().isEmpty && content.trim().isEmpty) return;
      _ensureNote();
    }

    // The controllers also notify when only the caret or selection moves;
    // that is not an edit, and saving it would stamp the note as changed.
    final note = _note;
    if (note != null &&
        note.title == title &&
        (_kind == NoteKind.checklist || note.content == content)) {
      return;
    }

    _store.updateNoteContent(
      _noteId!,
      title: title,
      content: _kind != NoteKind.checklist ? content : null,
      // Typing must never rebuild the whole grid behind the editor on every
      // keystroke; the store throttles the notification instead.
      urgent: false,
    );
    _afterChange();
    setState(() {});
  }

  /// New content for a kind that [NoteKind.holdsData], such as a finished
  /// stroke or a count: saved at once and recorded as its own undo step,
  /// since there is no typing burst to group it into.
  void _setDataContent(String content) {
    _restoring = true;
    _contentController.text = content;
    _restoring = false;
    _ensureNote();
    _store.updateNoteContent(
      _noteId!,
      title: _titleController.text,
      content: content,
    );
    _afterChange(discrete: true);
    setState(() {});
  }

  // -------------------------------------------------------------------
  // Undo / redo

  EditorSnapshot _currentSnapshot() {
    final note = _note;
    if (note != null) {
      return EditorSnapshot(
        kind: note.kind,
        title: note.title,
        content: note.content,
        items: List<ChecklistItem>.from(note.items),
      );
    }
    return EditorSnapshot(
      kind: widget.kind,
      title: _titleController.text,
      content: _contentController.text,
      items: const [],
    );
  }

  /// Record history after a mutation. Typing groups into bursts; [discrete]
  /// ops (check, add, remove, reorder, convert) always start a new step.
  void _afterChange({bool discrete = false}) {
    if (_restoring) return;
    _history.record(_currentSnapshot(), discrete: discrete);
  }

  void _undo() {
    final snapshot = _history.undo(_currentSnapshot());
    if (snapshot != null) _applySnapshot(snapshot);
  }

  void _redo() {
    final snapshot = _history.redo(_currentSnapshot());
    if (snapshot != null) _applySnapshot(snapshot);
  }

  void _applySnapshot(EditorSnapshot snapshot) {
    _restoring = true;
    FocusManager.instance.primaryFocus?.unfocus();
    _titleController.text = snapshot.title;
    _contentController.text = snapshot.content;
    final hasContent =
        snapshot.title.trim().isNotEmpty ||
        snapshot.content.trim().isNotEmpty ||
        snapshot.items.any((i) => i.text.trim().isNotEmpty);
    if (_noteId == null && hasContent) _ensureNote();
    if (_noteId != null) {
      _store.updateNoteContent(
        _noteId!,
        kind: snapshot.kind,
        title: snapshot.title,
        content: snapshot.content,
        items: snapshot.items,
      );
    }
    _history.resetTo(snapshot);
    _restoring = false;
    setState(() {});
  }

  Future<void> _editReminder() async {
    if (_reminderPickerOpen) return;
    _reminderPickerOpen = true;
    try {
      await editNoteReminder(
        context,
        noteId: _noteId,
        ensureNote: () {
          _ensureNote();
          return _noteId!;
        },
      );
    } finally {
      _reminderPickerOpen = false;
    }
  }

  Future<void> _openShare() async {
    final left = await shareNote(context, _note);
    if (left && mounted) Navigator.of(context).pop();
  }

  // -------------------------------------------------------------------
  // External (collaborator/undo) updates for the plain text fields

  void _syncTextFields() {
    final note = _note;
    if (note == null) return;
    if (!_titleFocus.hasFocus && _titleController.text != note.title) {
      _restoring = true;
      _titleController.text = note.title;
      _restoring = false;
    }
    if (_kind != NoteKind.checklist &&
        !_contentFocus.hasFocus &&
        _contentController.text != note.content) {
      _restoring = true;
      _contentController.text = note.content;
      _restoring = false;
    }
  }

  // -------------------------------------------------------------------
  // Build

  int get _matchCount {
    final q = _findController.text.trim().toLowerCase();
    final note = _note;
    if (q.isEmpty || note == null) return 0;
    if (note.isChecklist) {
      return note.items.where((i) => i.text.toLowerCase().contains(q)).length;
    }
    return note.prose.toLowerCase().split(q).length - 1;
  }

  /// Enters find-in-note mode with the search field focused.
  ///
  /// `autofocus` alone does not do it: it only claims focus when nothing else
  /// in the scope holds it, so opening search while the caret was in the note
  /// left focus on the note — you typed your query into the note itself. The
  /// field does not exist until this rebuild lands, hence the post-frame ask.
  void _openFind() {
    setState(() => _finding = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _finding) _findFocus.requestFocus();
    });
  }

  /// Leaves find-in-note mode, releasing the keyboard with it. Dropping the
  /// field from the tree is not enough: focus returns to whatever held it
  /// before (usually the note's own text field), so the keyboard stays up over
  /// a note you are no longer typing in.
  void _closeFind() {
    FocusManager.instance.primaryFocus?.unfocus();
    _findController.clear();
    setState(() => _finding = false);
  }

  /// Top bar: find-in-note mode swaps every action for a close button;
  /// otherwise trashed notes get restore/delete and live ones can be pinned.
  AppBar _buildAppBar(Note? note) {
    final trashed = note?.trashed ?? false;
    final pinned = note?.pinned ?? false;
    final scheme = Theme.of(context).colorScheme;
    final can = NoteAvailability(_store, note);
    return AppBar(
      backgroundColor: Colors.transparent,
      // Full-screen editors are the phone presentation. A quiet rule keeps
      // their action bar visually separate from the editable note below;
      // desktop modals remain one compact surface.
      bottom: widget.modal
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                key: const Key('editor-top-separator'),
                height: 1,
                color: hairlineColor(scheme),
              ),
            ),
      leading: widget.modal
          ? CloseButton(onPressed: () => Navigator.of(context).maybePop())
          : BackButton(onPressed: () => Navigator.of(context).maybePop()),
      // Opening and closing find cross-fade the title and the action row
      // together, so the bar changes mode rather than swapping in a frame.
      title: _barCrossFade(
        _finding
            ? TextField(
                key: const ValueKey('find-field'),
                controller: _findController,
                focusNode: _findFocus,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: context.l10n.findInNote,
                  border: InputBorder.none,
                  suffixText: _findController.text.trim().isEmpty
                      ? null
                      : context.l10n.matchesFound(_matchCount),
                ),
              )
            : const SizedBox.shrink(key: ValueKey('no-find-field')),
        alignment: AlignmentDirectional.centerStart,
      ),
      // The editor fades in from a third of the way through its morph, so
      // these buttons are built a frame late instead of in the one that
      // starts it.
      actions: [
        DeferredBuild(
          child: _barCrossFade(
            _finding
                ? AppIconButton(
                    key: const ValueKey('find-close'),
                    icon: const Icon(Icons.close),
                    tooltip: context.l10n.closeSearch,
                    onPressed: _closeFind,
                  )
                : Row(
                    key: const ValueKey('note-actions'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSize(
                        duration: Motion.reduced(context)
                            ? Duration.zero
                            : Motion.fast,
                        curve: Motion.standard,
                        child: _kind == NoteKind.markdown && !trashed
                            ? _markdownModeButton()
                            : const SizedBox.shrink(),
                      ),
                      if (!trashed) ...[
                        AppIconButton(
                          icon: PinIcon(pinned: pinned),
                          tooltip: pinned
                              ? context.l10n.unpin
                              : context.l10n.pin,
                          onPressed: _togglePin,
                        ),
                      ] else ...[
                        AppIconButton(
                          icon: const Icon(Icons.restore_from_trash_outlined),
                          tooltip: context.l10n.restore,
                          onPressed: () async {
                            await CollectionPicker.restore(context, note!.id);
                            if (mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                        ),
                        AppIconButton(
                          icon: const Icon(Icons.delete_forever_outlined),
                          tooltip: context.l10n.deleteForever,
                          onPressed: () {
                            _store.deleteForever(note!.id);
                            Navigator.of(context).pop();
                            showAppSnack(
                              L10n.current.noteDeletedForever,
                              icon: Icons.delete_forever_outlined,
                              kind: SnackKind.danger,
                            );
                          },
                        ),
                      ],
                      if (_EditorExpansion.of(context) case final expansion?)
                        _expandButton(expansion),
                      // Everything else you do *to* the note. The bottom bar keeps what
                      // goes *into* it, so neither menu has to nest.
                      NoteActionsButton(
                        isOwner: can.isOwner,
                        kind: _kind,
                        noteTitle: _titleController.text,
                        onFind: _openFind,
                        onCopy: can.canCopy ? _copyNoteToClipboard : null,
                        onArchive: !trashed && can.canArchive
                            ? _archiveAndClose
                            : null,
                        archived: note?.archived ?? false,
                        onShare: can.canEdit ? _openShare : null,
                        onDelete: can.canTrash ? _deleteAndClose : null,
                        onDuplicate: can.canDuplicate ? _duplicateNote : null,
                        moveTargets: _moveTargets(can),
                        onMove: _moveNote,
                        onLabels: note != null && can.canEdit
                            ? () => LabelsSheet.show(context, note.id)
                            : null,
                        labelsHint: note == null
                            ? null
                            : noteLabelsHint(_store, note),
                        placeHint: note == null
                            ? null
                            : notePlaceHint(_store, note, _moveTargets(can)),
                        onHistory: can.canShowHistory
                            ? () => NoteHistoryScreen.open(context, _noteId!)
                            : null,
                        // A trashed note must not be pinnable: the widget would
                        // outlive the note itself.
                        onAddToHomeScreen: HomeWidgets.supported && can.canEdit
                            ? _addToHomeScreen
                            : null,
                        onTranscribe: _canTranscribe(note, can)
                            ? () => _store.retranscribe(_noteId!)
                            : null,
                        onConvert: can.canEdit ? _convertKind : null,
                        onRewrite: can.canRewrite ? _rewriteWithAi : null,
                        rewriteTasks: can.rewriteTasks,
                        rewriting:
                            note != null && _store.isRewritingNote(note.id),
                        gridSpan: note?.gridSpan ?? 1,
                        onGridSpan: can.canSetGridSpan
                            ? (span) => _store.setGridSpan(_noteId!, span)
                            : null,
                      ),
                    ],
                  ),
            alignment: AlignmentDirectional.centerEnd,
          ),
        ),
        const SizedBox(width: kSpaceXs),
      ],
    );
  }

  /// Fades one state of the app bar's slot into the next in place, pinned to
  /// [alignment] so neither side drifts while the two overlap.
  Widget _barCrossFade(Widget child, {required AlignmentGeometry alignment}) =>
      AnimatedSwitcher(
        duration: Motion.reduced(context) ? Duration.zero : Motion.fast,
        switchInCurve: Motion.standard,
        switchOutCurve: Motion.standard,
        layoutBuilder: (current, previous) =>
            Stack(alignment: alignment, children: [...previous, ?current]),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    // select, not watch: sync status, queue progress and edits to unrelated
    // notes change nothing drawn here, and a rebuild costs the whole note
    // body. Linked notes count only through their titles and backlinks.
    context.select<NotesStore, List<Object?>>((s) {
      final note = _noteId == null ? null : s.noteById(_noteId!);
      return [
        note,
        s.workspaces,
        if (note != null) ...[
          for (final link in findNoteLinks(note.content))
            s.linkTitleFor(link.noteId),
          s.backlinks(note.id),
          for (final id in note.labelIds) s.labelById(id),
          s.stagesForNote(note),
          s.isRewritingNote(note.id),
          s.canAutoDiscard(note.id),
        ],
      ];
    });
    final settings = context.watch<SettingsStore>();
    final note = _note;

    // The note vanished under us (deleted elsewhere / we left it).
    if (_noteId != null && note == null && !_closing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }

    _syncTextFields();

    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final fill = note == null
        ? null
        : settings.resolveColor(note.color, brightness);
    final bg = fill ?? scheme.surface;
    final trashed = note?.trashed ?? false;
    final query = _finding ? _findController.text.trim() : '';

    final labels = [
      for (final id in note?.labelIds ?? const <String>{})
        if (_store.labelById(id) case final Label label) label,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return PopScope(
      // Release the keyboard the instant the close starts (close button,
      // system back, swipe-back, modal barrier tap) instead of when the
      // route finishes disposing, otherwise it lingers through the whole
      // closing animation and can stay stuck up.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) dismissKeyboard();
      },
      child: PasteFileArea(
        enabled: !trashed,
        onFiles: _addPastedFiles,
        child: FileDropArea(
          hint: context.l10n.dropFilesAttach,
          onFiles: _addDroppedFiles,
          child: AnimatedContainer(
            duration: Motion.base,
            curve: Motion.standard,
            color: bg,
            child: NotePatternBackground(
              pattern: note?.pattern ?? NotePattern.none,
              child: CallbackShortcuts(
                bindings: _historyShortcuts,
                child: _editorShell(
                  note: note,
                  body: SafeArea(
                    // heightFactor 1 makes the modal hug its content instead of
                    // stretching to the dialog's max height; fullscreen keeps the
                    // usual fill (the column is max-size there anyway).
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: _hugsContent ? 1.0 : null,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _editorContentWidth,
                        ),
                        child: Column(
                          // Modal: shrink to the note's content (the dialog grows
                          // with the note) instead of filling the screen.
                          mainAxisSize: _hugsContent
                              ? MainAxisSize.min
                              : MainAxisSize.max,
                          children: [
                            Flexible(
                              fit: _hugsContent ? FlexFit.loose : FlexFit.tight,
                              child: _noteFields(
                                note,
                                settings,
                                labels,
                                trashed: trashed,
                                query: query,
                              ),
                            ),
                            ..._composeBars(note, settings, trashed: trashed),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Undo and redo, under both platforms' chords.
  Map<ShortcutActivator, VoidCallback> get _historyShortcuts => {
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
        _redo,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
        _redo,
    const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redo,
  };

  /// The scrolling note itself: title, body, and everything attached to it.
  Widget _noteFields(
    Note? note,
    SettingsStore settings,
    List<Label> labels, {
    required bool trashed,
    required String query,
  }) {
    return GestureDetector(
      onTap: trashed ? () => showAppSnack(L10n.current.cantEditInTrash) : null,
      onTapUp: trashed ? null : _onTapBelowContent,
      child: NotificationListener<ScrollNotification>(
        onNotification: _hideKeyboardOnPull,
        child: _noteList(
          note,
          settings,
          labels,
          trashed: trashed,
          query: query,
        ),
      ),
    );
  }

  /// A tap in the empty space under the note carries on writing at its end,
  /// the way a sheet of paper would.
  void _onTapBelowContent(TapUpDetails details) {
    final end = _contentEndKey.currentContext?.findRenderObject();
    if (end is! RenderBox || !end.attached || _rewriting) {
      return;
    }
    if (details.globalPosition.dy <= end.localToGlobal(Offset.zero).dy) {
      return;
    }

    switch (_kind) {
      case NoteKind.checklist:
        _composerFocusRequests.value++;
      case NoteKind.text || NoteKind.markdown when !_previewMarkdown:
        _contentFocus.requestFocus();
        _contentController.selection = TextSelection.collapsed(
          offset: _contentController.text.length,
        );
      default:
        break;
    }
  }

  /// Pulling the note down past its top puts the keyboard away: there is
  /// nothing above the title to scroll to, so the gesture means nothing else.
  /// iOS reports it as a bounce below zero, Android as overscroll.
  bool _hideKeyboardOnPull(ScrollNotification notification) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _pulledPastTop = 0;
      _pullHidKeyboard = false;
      return false;
    }

    final dragging = switch (notification) {
      ScrollUpdateNotification(:final dragDetails) => dragDetails != null,
      OverscrollNotification(:final dragDetails) => dragDetails != null,
      _ => false,
    };
    if (!dragging || _pullHidKeyboard) {
      return false;
    }

    final metrics = notification.metrics;
    if (notification is OverscrollNotification && notification.overscroll < 0) {
      _pulledPastTop -= notification.overscroll;
    } else if (metrics.pixels < metrics.minScrollExtent) {
      _pulledPastTop = metrics.minScrollExtent - metrics.pixels;
    }
    if (_pulledPastTop < _pullToHideKeyboard) {
      return false;
    }

    _pullHidKeyboard = true;
    if (isTouchPrimaryPlatform && isEditingText()) {
      dismissKeyboard();
    }
    return false;
  }

  Widget _noteList(
    Note? note,
    SettingsStore settings,
    List<Label> labels, {
    required bool trashed,
    required String query,
  }) {
    return ListView(
      shrinkWrap: _hugsContent,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        _titleField(trashed: trashed),
        // Turning a note into a checklist (or back) cross-fades the body.
        // Text and markdown share one field, so they are one state.
        StateCrossFade(
          state: _kind == NoteKind.markdown ? NoteKind.text : _kind,
          child: _contentEditor(trashed: trashed, query: query),
        ),
        AnimatedReveal(
          child: (note?.summarizingLinks ?? false)
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: LinkSummaryIndicator(
                    onCancel: () => _store.cancelLinkSummaries(note!.id),
                  ),
                )
              : null,
        ),
        // Images sit directly under the text; other files follow as
        // download tiles.
        AnimatedPresence(
          layout: (children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          children: _buildAttachments(note),
        ),
        AnimatedReveal(
          child:
              note != null &&
                  (note.reminderAt != null ||
                      settings.locationReminderForNote(note.id) != null ||
                      labels.isNotEmpty)
              ? _metaChips(note, settings, labels)
              : null,
        ),
        AnimatedReveal(child: _linksSection(note)),
        // Rich preview cards for any links in the note, kept as the very
        // last thing so they always sit below everything else.
        AnimatedReveal(child: _linkPreviews(note)),
        SizedBox(key: _contentEndKey),
      ],
    );
  }

  Widget _titleField({required bool trashed}) {
    return TextField(
      controller: _titleController,
      focusNode: _titleFocus,
      readOnly: trashed || _rewriting,
      enabled: !trashed,
      maxLines: null,
      // Flutter defaults to `none`, which tells the keyboard to stop
      // capitalizing. A title is a line someone writes, so ask for what the
      // platform would do anyway.
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      // Enter moves on to the body. A checklist has no single body field, so
      // `next` traversal carries the caret to its new-item row instead.
      onSubmitted: (_) {
        if (_kind != NoteKind.checklist) {
          _contentFocus.requestFocus();
        }
      },
      contentInsertionConfiguration: PasteFileArea.insertionOf(context),
      style: Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: context.l10n.title,
        border: InputBorder.none,
      ),
    );
  }

  Widget? _linkPreviews(Note? note) {
    if (note == null || findUrls(noteLinkText(note)).isEmpty) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LinkPreviewList(
        text: noteLinkText(note),
        onSummarize: NoteAvailability(_store, note).canSummarizeLinks
            ? _summarizeUrl
            : null,
        summarizingUrls: _summaryAborts.keys.toSet(),
        onStopSummarize: _stopSummarizing,
      ),
    );
  }

  /// What sits under the note while composing: the link picker, the markdown
  /// toolbar, upload progress, and the bottom bar.
  List<Widget> _composeBars(
    Note? note,
    SettingsStore settings, {
    required bool trashed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return [
      AnimatedReveal(
        child: _linkQuery == null || trashed
            ? null
            : NoteLinkPicker(
                notes: _store.linkTargets(_linkQuery!, excludeId: _noteId),
                query: _linkQuery!,
                onPick: _insertNoteLink,
              ),
      ),
      // Formatting accessory bar while writing markdown. The tap region stops
      // a click on it from counting as a click away from the body.
      ComposeBarReveal(
        child:
            _kind == NoteKind.markdown &&
                _formatBarShown &&
                !_previewMarkdown &&
                !_finding &&
                !trashed
            ? TextFieldTapRegion(
                child: Focus(
                  focusNode: _formatBarFocus,
                  child: Padding(
                    // Lined up with the bottom bar's buttons, clear of its
                    // hairline below.
                    padding: const EdgeInsets.fromLTRB(
                      kSpaceMd,
                      kSpaceXs,
                      kSpaceMd,
                      kSpaceSm,
                    ),
                    child: MarkdownToolbar(
                      controller: _contentController,
                      focusNode: _contentFocus,
                    ),
                  ),
                ),
              )
            : null,
      ),
      AnimatedReveal(
        child: _uploading ? const LinearProgressIndicator(minHeight: 2) : null,
      ),
      DecoratedBox(
        key: widget.modal ? null : const Key('editor-bottom-separator'),
        decoration: BoxDecoration(
          border: widget.modal
              ? null
              : Border(top: BorderSide(color: hairlineColor(scheme))),
        ),
        // A frame after the app bar's buttons, for the same reason.
        child: DeferredBuild(
          frames: 2,
          placeholder: EditorBottomBar.placeholder(context),
          child: EditorBottomBar(
            trashed: trashed,
            editedStamp: note == null
                ? ''
                : context.l10n.editedStamp(
                    settings.editedLabel(note.updatedAt),
                  ),
            onPalette: trashed
                ? null
                : () => ColorPickerSheet.show(
                    context,
                    selected: () => _note?.color ?? 'default',
                    onSelect: _setColor,
                    selectedPattern: () => _note?.pattern ?? NotePattern.none,
                    onSelectPattern: _setPattern,
                  ),
            // Labelling is available from the first moment, like colour and
            // pin: filing a note is often the first thing you do, and the draft
            // materializes on demand.
            onLabels: trashed ? null : _editLabels,
            onReminder: trashed ? null : _editReminder,
            onImage: trashed || _uploading ? null : _pickImage,
            onAttach: trashed || _uploading ? null : _pickFile,
            onUndo: trashed || !_history.canUndo ? null : _undo,
            onRedo: trashed || !_history.canRedo ? null : _redo,
          ),
        ),
      ),
    ];
  }

  /// Fullscreen: a regular Scaffold. Modal: no Scaffold, it would expand to
  /// the dialog's max height, so a min-height column lets the dialog hug the
  /// note's content.
  Widget _editorShell({required Note? note, required Widget body}) {
    if (!widget.modal) {
      final scaffold = Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(note),
        body: body,
      );
      // Wide layouts use a dialog with a close button. On a narrow fullscreen
      // editor, match the familiar mobile back gesture without competing with
      // horizontal controls anywhere other than the screen edge.
      if (wantsModalEditor(context)) return scaffold;
      return RawGestureDetector(
        gestures: {
          _EdgeDismissGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                _EdgeDismissGestureRecognizer
              >(
                () =>
                    _EdgeDismissGestureRecognizer(edgeWidth: _edgeDismissWidth),
                (recognizer) {
                  recognizer
                    ..onStart = _onEdgeSwipeStart
                    ..onUpdate = _onEdgeSwipeUpdate
                    ..onEnd = _onEdgeSwipeEnd
                    ..onCancel = _onEdgeSwipeCancel;
                },
              ),
        },
        child: scaffold,
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: _hugsContent ? MainAxisSize.min : MainAxisSize.max,
        children: [
          _buildAppBar(note),
          Flexible(
            fit: _hugsContent ? FlexFit.loose : FlexFit.tight,
            child: body,
          ),
        ],
      ),
    );
  }

  /// A modal editor sizes itself to the note unless it fills the window.
  bool get _hugsContent =>
      widget.modal && !(_EditorExpansion.of(context)?.value ?? false);

  /// The zoom route carrying this editor, when it can follow the finger.
  NoteZoomRoute? get _zoomRoute => switch (ModalRoute.of(context)) {
    final NoteZoomRoute route => route,
    _ => null,
  };

  /// The note's main content area: checklist rows, rendered markdown
  /// preview, or the (highlightable) plain text field.
  Widget _contentEditor({required bool trashed, required String query}) {
    if (_kind == NoteKind.audio) {
      return _audioEditor(trashed: trashed, query: query);
    }
    if (_kind == NoteKind.drawing) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
        child: DrawingCanvas(
          drawing: Drawing.parse(_contentController.text),
          onChanged: trashed
              ? null
              : (drawing) => _setDataContent(drawing.encode()),
        ),
      );
    }
    if (_kind == NoteKind.tracker) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
        child: TrackerEditor(
          tracker: Tracker.parse(_contentController.text),
          today: DateTime.now(),
          onChanged: trashed
              ? null
              : (tracker) => _setDataContent(tracker.encode()),
        ),
      );
    }
    if (_kind == NoteKind.checklist) {
      return AnimatedChecklist(
        items: _items,
        readOnly: trashed || _rewriting,
        autofocusNew: widget.addChecklistItem && !trashed,
        highlightQuery: query,
        // Suggestions come from THIS note's checked history only, never
        // from other notes.
        suggestionsFor: (q, exclude) =>
            _store.suggestionsFor(_noteId, q, exclude: exclude),
        onToggle: _toggleItem,
        onItemTextChanged: _updateItemText,
        onRemove: _removeItem,
        onClearChecked: _clearCheckedItems,
        onAdd: _addItem,
        onInsertAfter: _insertItemAfter,
        onReorderItems: _setItems,
        reminders: _note?.itemReminders ?? const {},
        onSetReminder: trashed ? null : _editItemReminder,
        onIndentItem: trashed ? null : _indentItem,
        focusComposer: _composerFocusRequests,
      );
    }
    if (_kind == NoteKind.markdown) {
      // Source and preview cross-fade in place rather than cutting over.
      return StateCrossFade(
        state: _previewMarkdown,
        child: _previewMarkdown
            ? _markdownPreview(trashed: trashed)
            : _textEditor(trashed: trashed, query: query),
      );
    }
    return _textEditor(trashed: trashed, query: query);
  }

  Widget _markdownPreview({required bool trashed}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      // MarkdownBody's selectable mode owns the selection paint and gesture
      // handling. Wrapping it in a SelectionArea creates a second, offset
      // selection highlight on web.
      child: MarkdownBody(
        data: _contentController.text.isEmpty
            ? '*${context.l10n.nothingToPreview}*'
            : markdownNoteLinks(
                _contentController.text,
                titleFor: _store.linkTitleFor,
              ),
        selectable: true,
        styleSheet: noteMarkdownStyle(Theme.of(context)),
        builders: noteMarkdownBuilders(CodeBlockMode.interactive),
        imageBuilder: inlineImageBuilder(
          attachments: _note?.attachments ?? const [],
          urlFor: _store.fileUrl,
        ),
        checkboxBuilder: _previewTaskBox(trashed: trashed),
        // A tap on preview text returns to its markdown source. Drag and
        // long-press gestures remain owned by the selectable text.
        onTapText: trashed ? null : _editMarkdownFromPreview,
        onTapLink: (text, href, title) {
          if (href == null) {
            return;
          }
          if (noteIdFromHref(href) case final String id) {
            _openLinkedNote(id);
            return;
          }
          launchSafeLink(href);
        },
      ),
    );
  }

  /// Draws the preview's task boxes, tappable to tick without leaving the
  /// preview. The renderer hands over only checked or not, in document order,
  /// so each box takes the next position as it is drawn; the modulo keeps that
  /// right should the renderer draw the same document twice.
  MarkdownCheckboxBuilder _previewTaskBox({required bool trashed}) {
    final count = taskCount(_contentController.text);
    var next = 0;
    return (checked) {
      final index = count == 0 ? 0 : next++ % count;
      return PreviewTaskBox(
        checked: checked,
        onTap: trashed || _rewriting ? null : () => _toggleTask(index),
      );
    };
  }

  /// Ticks a task from the preview. The source changes like any typed edit,
  /// so it is saved, versioned and undoable the same way.
  void _toggleTask(int index) {
    final text = toggleTask(_contentController.text, index);
    if (text == _contentController.text) {
      return;
    }
    _contentController.value = _contentController.value.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
  }

  Widget _textEditor({required bool trashed, required String query}) {
    return HighlightedTextField(
      controller: _contentController,
      focusNode: _contentFocus,
      readOnly: trashed || _rewriting,
      query: query,
      monospace: _kind == NoteKind.markdown,
      // Focus is requested after the open transition settles (see initState)
      // so iOS doesn't raise the keyboard mid-animation.
      autofocus: false,
    );
  }

  /// Switches a markdown note between its rendered and source forms.
  /// Grows the modal to fill the window, or back to its floating size.
  Widget _expandButton(ValueNotifier<bool> expansion) => StateCrossFade(
    state: expansion.value,
    alignment: AlignmentDirectional.center,
    child: AppIconButton(
      icon: Icon(
        expansion.value ? Icons.close_fullscreen : Icons.open_in_full,
        size: 20,
      ),
      tooltip: expansion.value
          ? context.l10n.exitFullScreen
          : context.l10n.fullScreen,
      onPressed: () => expansion.value = !expansion.value,
    ),
  );

  Widget _markdownModeButton() => StateCrossFade(
    state: _previewMarkdown,
    alignment: AlignmentDirectional.center,
    child: AppIconButton(
      icon: Icon(
        _previewMarkdown ? Icons.edit_outlined : Icons.visibility_outlined,
      ),
      tooltip: _previewMarkdown
          ? context.l10n.editMarkdown
          : context.l10n.preview,
      onPressed: () => _setMarkdownPreview(!_previewMarkdown),
    ),
  );

  /// The bar follows focus into its own buttons, so keyboard users can reach it.
  void _syncFormatBar() {
    final shown = _contentFocus.hasFocus || _formatBarFocus.hasFocus;
    if (shown == _formatBarShown || !mounted) {
      return;
    }

    setState(() => _formatBarShown = shown);
  }

  void _setMarkdownPreview(bool preview) {
    if (_previewMarkdown == preview) return;
    if (preview) _contentFocus.unfocus();
    setState(() => _previewMarkdown = preview);
    if (!preview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _contentFocus.requestFocus();
      });
    }
  }

  void _editMarkdownFromPreview() {
    _setMarkdownPreview(false);
  }

  /// Whether the menu offers to run Whisper again: an editable audio note
  /// with a clip, on a server that transcribes, not already transcribing.
  bool _canTranscribe(Note? note, NoteAvailability can) {
    if (note == null || note.trashed || !can.canEdit) {
      return false;
    }
    return note.audioClip != null &&
        !note.transcribing &&
        _settings.audioTranscriptionCapable;
  }

  /// Audio note: the clip player on top, then the transcript, a live
  /// "Transcribing…" animation while Whisper runs, a retry affordance if it
  /// failed, otherwise the transcript as an editable text field.
  Widget _audioEditor({required bool trashed, required String query}) {
    final note = _note;
    final clip = note?.audioClip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (clip != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: AudioPlayerBar(url: _store.fileUrl(clip)),
          ),
        // Transcribing, failed, and the transcript itself come and go as the
        // server works; each grows in or out rather than jumping.
        AnimatedPresence(
          layout: (children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          children: [
            if (note?.transcribing ?? false)
              const Padding(
                key: ValueKey('transcribing'),
                padding: EdgeInsets.only(top: 8, bottom: 8),
                child: TranscribingIndicator(),
              ),
            if (!(note?.transcribing ?? false) &&
                (note?.transcriptFailed ?? false))
              Padding(
                key: const ValueKey('transcript-failed'),
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: TranscriptFailed(
                  onRetry: _canTranscribe(note, NoteAvailability(_store, note))
                      ? () => _store.retranscribe(_noteId!)
                      : null,
                ),
              ),
            if (!(note?.transcribing ?? false))
              HighlightedTextField(
                key: const ValueKey('transcript'),
                controller: _contentController,
                focusNode: _contentFocus,
                readOnly: trashed,
                query: query,
                autofocus: false,
              ),
          ],
        ),
      ],
    );
  }

  /// Reminder and label chips shown under the note content.
  Widget _metaChips(Note note, SettingsStore settings, List<Label> labels) {
    final trashed = note.trashed;
    final chips = <Widget>[
      if (note.reminderAt != null)
        InputChip(
          key: const ValueKey('reminder'),
          avatar: const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(_reminderLabel(note, settings)),
          visualDensity: VisualDensity.compact,
          onPressed: trashed ? null : _editReminder,
          onDeleted: trashed
              ? null
              : () {
                  _store.setReminder(note.id, null);
                },
        ),
      if (settings.locationReminderForNote(note.id)
          case final locationReminder?)
        if (settings.savedLocationById(locationReminder.locationId)
            case final location?)
          InputChip(
            key: const ValueKey('location-reminder'),
            avatar: const Icon(Icons.location_on_outlined, size: 16),
            label: Text('${locationReminder.label} · ${location.name}'),
            visualDensity: VisualDensity.compact,
            onPressed: trashed ? null : _editReminder,
            onDeleted: trashed
                ? null
                : () {
                    settings.removeLocationReminder(note.id);
                  },
          ),
      for (final label in labels) _labelChip(context, label, trashed, note.id),
    ];
    // Spacing lives on each chip rather than on the Wrap, so a chip collapsing
    // out takes its gap with it.
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AnimatedPresence(
        axis: Axis.horizontal,
        layout: (children) => Wrap(runSpacing: 8, children: children),
        children: [
          for (final chip in chips)
            Padding(
              key: chip.key,
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: chip,
            ),
        ],
      ),
    );
  }

  String _reminderLabel(Note note, SettingsStore settings) =>
      '${settings.reminderLabel(note.reminderAt!)}'
      '${note.reminderRepeat == null ? '' : ' · ${note.reminderRepeat!.label}'}';

  /// One label chip in the editor: a neutral chip led by the label's icon
  /// (custom or default) in its colour.
  Widget _labelChip(
    BuildContext context,
    Label label,
    bool trashed,
    String noteId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final tint = labelColor(label, scheme.onSurfaceVariant);
    return InputChip(
      key: ValueKey('label-${label.id}'),
      avatar: Icon(labelIcon(label), size: 16, color: tint),
      label: Text(label.name),
      visualDensity: VisualDensity.compact,
      onDeleted: trashed
          ? null
          : () => _store.toggleLabelOnNote(noteId, label.id),
      onPressed: trashed ? null : () => LabelsSheet.show(context, noteId),
    );
  }

  /// Images render inline, in upload order; every other file becomes a
  /// download tile below them. Files still mid-upload render as placeholder
  /// tiles in the same two groups, after their real counterparts, so a pick
  /// shows up immediately instead of only once the network call resolves.
  List<Widget> _buildAttachments(Note? note) {
    final trashed = note?.trashed ?? false;
    // Pictures a markdown note places in its text show there, not here.
    final placed = _kind == NoteKind.markdown
        ? inlineImageIds(_contentController.text)
        : const <String>{};
    return attachmentTiles(
      attachments: [
        for (final a in note?.attachments ?? const <Attachment>[])
          if (!placed.contains(a.id)) a,
      ],
      uploading: _pendingUploads,
      urlOf: _store.fileUrl,
      onRemove: trashed
          ? null
          : (attachment) {
              _store.removeAttachment(note!.id, attachment.id);
            },
    );
  }
}

/// A horizontal drag recognizer that only enters the gesture arena when the
/// touch starts at the screen's left edge. The editor can therefore offer an
/// Android/iOS-style back swipe without stealing normal horizontal gestures.
class _EdgeDismissGestureRecognizer extends HorizontalDragGestureRecognizer {
  _EdgeDismissGestureRecognizer({required this.edgeWidth});

  final double edgeWidth;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (event.position.dx <= edgeWidth) {
      super.addAllowedPointer(event);
    }
  }
}
