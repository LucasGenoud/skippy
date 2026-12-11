import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/note.dart';
import '../screens/editor_screen.dart';
import '../state/settings_store.dart';
import '../util/note_routes.dart';
import 'note_zoom.dart';

/// Opens [note] from the row it wraps: morphing out of the row into a
/// fullscreen page on phones, or into the centred editor on wide screens.
class OpensNote extends StatelessWidget {
  final Note note;
  final Widget Function(VoidCallback open) builder;

  const OpensNote({super.key, required this.note, required this.builder});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final fill = context.select<SettingsStore, Color?>(
      (s) => s.resolveColor(note.color, brightness),
    );
    return NoteZoom(
      routeSettings: RouteSettings(name: noteRouteName(note.id)),
      closedColor: scheme.surface,
      openColor: fill ?? scheme.surface,
      closedShape: const RoundedRectangleBorder(),
      openBuilder: (context) => EditorScreen(noteId: note.id),
      closedBuilder: (context, open) => builder(
        () => openNoteEditor(
          context,
          noteId: note.id,
          openFullscreen: open,
          source: MorphSource(
            context,
            radius: 0,
            face: (_) => Material(color: scheme.surface, child: builder(() {})),
          ),
        ),
      ),
    );
  }
}
