import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../models/workspace.dart';
import '../screens/editor_screen.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/skippy_icons.dart';
import '../util/snack.dart';
import 'note_zoom.dart';
import 'recording_sheet.dart';
import 'template_picker.dart';

/// The note-creation button. One button at rest, so nothing covers the grid;
/// tapping it unfolds the kinds of note above it, and the templates once there
/// are some:
///
///         [ ##  Template   ]
///         [ mic  Audio     ]
///         [ doc  Markdown  ]
///         [ box  Checklist ]
///         [ pen  Note      ]
///                       [x]
///
/// Each kind grows into its editor from where it sits. The kinds stay mounted
/// while folded, so a note closing back into its button has somewhere to land.
///
/// It offers every kind, even beside the quick-add bar, so one button always
/// starts any note.
class NewNoteFabs extends StatefulWidget {
  /// Labels every note these buttons create, set when a label view is open,
  /// so writing a note there keeps it in the view you wrote it in. This is the
  /// only way to compose into a label on a phone (no quick-add bar there).
  final Set<String> labelIds;

  /// On the Templates page these start templates.
  final NotePurpose purpose;

  const NewNoteFabs({
    super.key,
    this.labelIds = const {},
    this.purpose = NotePurpose.note,
  });

  @override
  State<NewNoteFabs> createState() => _NewNoteFabsState();
}

class _NewNoteFabsState extends State<NewNoteFabs>
    with SingleTickerProviderStateMixin {
  /// How far into the unfold each kind starts after the one below it.
  static const double _stagger = 0.12;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.base,
    reverseDuration: Motion.fast,
  );
  bool _open = false;
  Timer? _foldTimer;

  @override
  void dispose() {
    _foldTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    _foldTimer?.cancel();
    if (_open == open) {
      return;
    }

    setState(() => _open = open);
    if (Motion.reduced(context)) {
      _controller.value = open ? 1 : 0;
    } else if (open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  // Folded once the editor has grown over the menu, so the kind it grew
  // from holds still while the morph reads its position.
  void _foldAfterOpening() {
    _foldTimer?.cancel();
    _foldTimer = Timer(Motion.slow, () {
      if (mounted) {
        _setOpen(false);
      }
    });
  }

  /// The [index]th kind up from the button: fades in and rises into place,
  /// a beat after the one below it; folding runs the same steps backwards.
  /// Never scaled: the morph lays the kind's face out at its on-screen size.
  /// Every kind runs for the same length, so the topmost of [count] still
  /// lands as the unfold ends.
  Widget _unfolding(int index, int count, Widget child) {
    final start = index * _stagger;
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        start,
        start + 1 - (count - 1) * _stagger,
        curve: Motion.emphasized,
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  Widget _noteKind(IconData icon, String label, NoteKind kind) {
    final scheme = Theme.of(context).colorScheme;
    return NoteZoom(
      closedElevation: 3,
      closedColor: scheme.surface,
      openColor: scheme.surface,
      closedShape: kRoundedShape,
      closedBuilder: (context, open) => InkWell(
        customBorder: kRoundedShape,
        onTap: () {
          openNoteEditor(
            context,
            openFullscreen: open,
            kind: kind,
            labelIds: widget.labelIds,
            purpose: widget.purpose,
            source: MorphSource(
              context,
              radius: kRadius,
              face: (_) => Material(
                color: scheme.surface,
                child: _KindFace(icon: icon, label: label),
              ),
            ),
          );
          _foldAfterOpening();
        },
        child: _KindFace(icon: icon, label: label),
      ),
      openBuilder: (context) => EditorScreen(
        noteId: null,
        kind: kind,
        labelIds: widget.labelIds,
        purpose: widget.purpose,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsStore>();
    final offers = settings.offersKind;
    final forNotes = widget.purpose == NotePurpose.note;
    final hasTemplates = context.select<NotesStore, bool>(
      (s) => s.templates.isNotEmpty,
    );

    final ai = context.select<NotesStore, WorkspaceAi>(
      (s) => s.aiIn(s.activeWorkspaceId),
    );

    // Top to bottom, so the kind nearest the button is the last one here.
    final kinds = [
      if (forNotes && hasTemplates)
        _TemplateFab(labelIds: widget.labelIds, onPick: () => _setOpen(false)),
      if (forNotes && offers(NoteKind.audio))
        _AudioNoteFab(
          labelIds: widget.labelIds,
          transcriptionAvailable: settings.transcribesAudioIn(ai),
          onRecord: () => _setOpen(false),
        ),
      if (offers(NoteKind.tracker))
        _noteKind(
          Icons.track_changes_outlined,
          context.l10n.kindTrackerShort,
          NoteKind.tracker,
        ),
      if (offers(NoteKind.drawing))
        _noteKind(
          Icons.draw_outlined,
          context.l10n.kindDrawing,
          NoteKind.drawing,
        ),
      if (offers(NoteKind.markdown))
        _noteKind(
          SkippyIcons.markdown,
          context.l10n.kindMarkdown,
          NoteKind.markdown,
        ),
      if (offers(NoteKind.checklist))
        _noteKind(
          Icons.check_box_outlined,
          context.l10n.kindChecklist,
          NoteKind.checklist,
        ),
      _noteKind(
        Icons.edit_outlined,
        context.l10n.shareTargetNote,
        NoteKind.text,
      ),
    ];
    if (kinds.isEmpty) {
      return const SizedBox.shrink();
    }

    return TapRegion(
      onTapOutside: (_) => _setOpen(false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // A short window (a phone on its side) scrolls the kinds rather
          // than overflowing, anchored on the button. Unclipped, so their
          // shadows still show; folded, drags pass through to the grid.
          Flexible(
            child: IgnorePointer(
              ignoring: !_open,
              child: ExcludeSemantics(
                excluding: !_open,
                child: SingleChildScrollView(
                  reverse: true,
                  clipBehavior: Clip.none,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < kinds.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: kSpaceSm),
                          child: _unfolding(
                            kinds.length - 1 - i,
                            kinds.length,
                            kinds[i],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: kSpaceXs),
          Tooltip(
            message: _open
                ? context.l10n.close
                : forNotes
                ? context.l10n.newNote
                : context.l10n.newTemplate,
            child: _HoverLift(
              child: Material(
                color: scheme.primaryContainer,
                elevation: 4,
                clipBehavior: Clip.antiAlias,
                shape: kRoundedShape,
                child: InkWell(
                  onTap: () => _setOpen(!_open),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    // A quarter of a half turn: the plus becomes a cross.
                    child: RotationTransition(
                      turns: Tween(begin: 0.0, end: 0.125).animate(
                        CurvedAnimation(
                          parent: _controller,
                          curve: Motion.emphasized,
                        ),
                      ),
                      child: Icon(
                        Icons.add,
                        size: 28,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A kind's face: its icon and name on a raised pill, sized for a thumb.
class _KindFace extends StatelessWidget {
  final IconData icon;
  final String label;

  const _KindFace({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kSpaceLg),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: kCompactIconSize, color: scheme.onSurfaceVariant),
            const SizedBox(width: kSpaceMd),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Audio: records a clip in a focused sheet, then drops it into a new audio
/// note. Transcription is requested only when the optional Whisper service is
/// connected; recording and playback never depend on that service.
class _AudioNoteFab extends StatelessWidget {
  final Set<String> labelIds;
  final bool transcriptionAvailable;

  /// Folds the menu the sheet opens over.
  final VoidCallback onRecord;

  const _AudioNoteFab({
    this.labelIds = const {},
    required this.transcriptionAvailable,
    required this.onRecord,
  });

  Future<void> _record(BuildContext context) async {
    final store = context.read<NotesStore>();
    onRecord();
    final clip = await RecordingSheet.show(context);
    if (clip == null) return;
    final id = await store.createAudioNote(
      clip.bytes,
      clip.mime,
      labelIds: labelIds,
      transcriptionAvailable: transcriptionAvailable,
    );
    if (id == null) showAppSnack(L10n.current.recordingSaveFailed);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: kRoundedShape,
      child: InkWell(
        onTap: () => _record(context),
        child: _KindFace(icon: Icons.mic_none, label: context.l10n.kindAudio),
      ),
    );
  }
}

/// Opens the templates to start a note from one.
class _TemplateFab extends StatelessWidget {
  final Set<String> labelIds;

  /// Folds the menu the sheet opens over.
  final VoidCallback onPick;

  const _TemplateFab({required this.labelIds, required this.onPick});

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: 3,
    clipBehavior: Clip.antiAlias,
    shape: kRoundedShape,
    child: InkWell(
      onTap: () {
        onPick();
        TemplatePicker.show(context, labelIds: labelIds);
      },
      child: _KindFace(
        icon: Icons.dashboard_customize_outlined,
        label: context.l10n.template,
      ),
    ),
  );
}

/// Subtle hover feedback for the note-creation FABs: the button scales up a
/// touch under the pointer. Pointer-only by nature, touch never hovers.
class _HoverLift extends StatefulWidget {
  final Widget child;
  const _HoverLift({required this.child});

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.06 : 1.0,
        duration: Motion.fast,
        curve: Motion.standard,
        child: widget.child,
      ),
    );
  }
}
