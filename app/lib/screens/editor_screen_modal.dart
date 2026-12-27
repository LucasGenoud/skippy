part of 'editor_screen.dart';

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

/// Opens note [id] from something that is not its card (a link, a citation):
/// with no card to morph from, narrow layouts push it fullscreen.
Future<void> openLinkedNote(BuildContext context, String id) => openNoteEditor(
  context,
  noteId: id,
  openFullscreen: () => Navigator.of(context).push(
    NoteZoomRoute(
      settings: RouteSettings(name: noteRouteName(id)),
      builder: (_) => EditorScreen(noteId: id),
    ),
  ),
);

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
  NotePurpose purpose = NotePurpose.note,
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
            purpose: purpose,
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
