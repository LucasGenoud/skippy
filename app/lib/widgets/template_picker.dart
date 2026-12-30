import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../screens/editor_screen.dart';
import '../state/drawing.dart';
import '../state/inline_images.dart';
import '../state/note_links.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../state/text_color.dart';
import '../theme.dart';
import '../util/snack.dart';
import 'drawing/drawing_painter.dart';
import 'form_dialog.dart';
import 'note_pattern.dart';

/// Keeps a copy of note [id] among the templates, and says so.
void saveNoteAsTemplate(NotesStore store, String id) {
  if (store.saveAsTemplate(id) == null) {
    return;
  }
  showAppSnack(
    L10n.current.savedAsTemplate,
    icon: Icons.dashboard_customize_outlined,
  );
}

/// Starts a note from template [id] and opens it.
Future<void> openFromTemplate(
  BuildContext context,
  String id, {
  Set<String> labelIds = const {},
}) async {
  final note = context.read<NotesStore>().startFromTemplate(
    id,
    labelIds: labelIds,
  );
  if (note != null) {
    await openLinkedNote(context, note.id);
  }
}

/// The open workspace's templates, two to a row, each showing how a note
/// started from it begins.
class TemplatePicker extends StatelessWidget {
  static const double _maxWidth = 480;
  static const int _columns = 2;

  const TemplatePicker({super.key});

  /// Picks a template and opens a note started from it, with [labelIds] on
  /// top of the template's own. [anchor] is the control that opened it.
  static Future<void> show(
    BuildContext context, {
    Set<String> labelIds = const {},
    Rect? anchor,
  }) async {
    final store = context.read<NotesStore>();
    final picked = await showAdaptiveSelectionSurface<String>(
      context,
      isScrollControlled: true,
      maxWidth: _maxWidth,
      anchor: anchor,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: const TemplatePicker(),
      ),
    );
    if (picked != null && context.mounted) {
      await openFromTemplate(context, picked, labelIds: labelIds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = context.watch<NotesStore>().templates;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ModalHeader(title: context.l10n.newFromTemplate),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  kModalInset,
                  kSpaceLg,
                  kModalInset,
                  kModalInset,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _columns,
                  mainAxisSpacing: kSpaceSm,
                  crossAxisSpacing: kSpaceSm,
                  mainAxisExtent: _TemplateTile.height,
                ),
                itemCount: templates.length,
                itemBuilder: (context, i) => _TemplateTile(
                  template: templates[i],
                  onTap: () => Navigator.pop(context, templates[i].id),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One template in miniature: its colour, its title, and its first lines.
class _TemplateTile extends StatelessWidget {
  static const double height = 132;
  static const int _maxRows = 4;

  final Note template;
  final VoidCallback onTap;

  const _TemplateTile({required this.template, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fill = context.watch<SettingsStore>().resolveColor(
      template.color,
      theme.brightness,
    );
    final title = template.title.trim();
    return Material(
      color: fill ?? scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: kCardBorderRadius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: NotePatternBackground(
        pattern: template.pattern,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(kSpaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty) ...[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: kSpaceXs),
                ],
                Expanded(child: _body(theme)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Markdown read as words: its own syntax, and what Skippy adds to it.
  static String _plain(String content) => plainTints(
    plainInlineImages(plainNoteLinks(content)),
  ).replaceAll(_markdownMarks, '').trim();

  static final _markdownMarks = RegExp(r'^#{1,6} |\*\*|~~|`', multiLine: true);

  Widget _body(ThemeData theme) {
    final muted = theme.colorScheme.onSurfaceVariant;
    final style = theme.textTheme.bodySmall?.copyWith(color: muted);
    if (template.isDrawing) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: DrawingPreview(drawing: Drawing.parse(template.content)),
      );
    }
    if (template.isTracker) {
      return Icon(Icons.track_changes_outlined, color: muted);
    }
    if (!template.isChecklist) {
      return Text(
        _plain(template.content),
        maxLines: _maxRows,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final rows = template.items.where((i) => i.text.trim().isNotEmpty);
    return Column(
      children: [
        for (final item in rows.take(_maxRows))
          Row(
            children: [
              Icon(
                Icons.check_box_outline_blank,
                size: theme.textTheme.bodySmall?.fontSize,
                color: muted,
              ),
              const SizedBox(width: kSpaceXs),
              Expanded(
                child: Text(
                  item.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
