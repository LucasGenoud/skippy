import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/l10n.dart';
import '../models/collection.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/label_style.dart';
import '../util/motion.dart';
import '../util/snack.dart';
import 'confirm_dialog.dart';
import 'drag_reorder_list.dart';
import 'form_dialog.dart';
import 'glyph_picker.dart';
import 'staggered_entrance.dart';
import 'state_cross_fade.dart';

part 'collection_layout_picker.dart';
part 'collection_manager.dart';
part 'collection_picker.dart';

/// The open collection's header tile, which the index title lines up with.
const double _paneHeaderHeight = 40;

const int _nameMaxLength = 60;
const double _sortFieldWidth = 200;
const double _hexFieldWidth = 124;

/// The default orders a collection offers, by their wire value.
Map<String, String> get _sortLabels => {
  'custom': L10n.current.sortCustom,
  'edited': L10n.current.statsLastEdited,
  'newest': L10n.current.sortNewestFirst,
  'oldest': L10n.current.sortOldest,
  'reminder': L10n.current.sortReminder,
};

IconData _collectionIcon(NoteCollection c) =>
    c.icon == null ? Icons.folder_outlined : labelIconFor(c.icon);

/// The editing state both editors share: the standalone dialog and the wide
/// manager's pane. Both write only on Save, onto the collection as it is then.
mixin _CollectionEditing<T extends StatefulWidget> on State<T> {
  NoteCollection? get original;
  String get workspaceId;

  /// The collection as the fields last matched it: when the editor opened,
  /// or when it last saved. Edits are measured against it.
  late NoteCollection? baseline = original;

  late final name = TextEditingController(text: baseline?.name ?? '');
  late String layout = baseline?.layout ?? _Layout.masonry.wire;
  late String sort = baseline?.sort ?? 'custom';
  late String? icon = baseline?.icon;
  late String? color = baseline?.color;
  // Without its '#': the field draws one of its own in front.
  late final hex = TextEditingController(text: _bareHex(color));

  static String _bareHex(String? hex) => hex?.replaceFirst('#', '') ?? '';
  String? nameError;

  /// Whether an existing collection has edits not yet saved.
  bool get isDirty {
    final b = baseline;
    if (b == null) {
      return false;
    }
    return name.text.trim() != b.name ||
        layout != b.layout ||
        sort != b.sort ||
        icon != b.icon ||
        color != b.color;
  }

  /// Saves the edits to an existing collection and takes the result as the
  /// new baseline. False when the collection was deleted meanwhile, which
  /// writes nothing and says so.
  bool saveEdits() {
    final c = collectionFromFields();
    if (c == null) {
      return false;
    }

    final store = context.read<NotesStore>();
    if (!store.editCollection(baseline!, c)) {
      showAppSnack(context.l10n.collectionGoneUnsaved, kind: SnackKind.warning);
      return false;
    }

    final saved = store.collections.where((x) => x.id == c.id).firstOrNull;
    setState(() => _rebase(saved ?? c));
    return true;
  }

  void _rebase(NoteCollection c) {
    baseline = c;
    name.text = c.name;
    layout = c.layout;
    sort = c.sort;
    icon = c.icon;
    color = c.color;
    hex.text = _bareHex(c.color);
  }

  /// True when nothing unsaved would be lost, or the person chose to lose it.
  Future<bool> confirmLeave() async {
    if (!isDirty) {
      return true;
    }
    return confirmAction(
      context,
      title: context.l10n.discardChangesTitle,
      body: context.l10n.discardChangesBody(baseline!.name),
      action: context.l10n.discard,
    );
  }

  @override
  void dispose() {
    name.dispose();
    hex.dispose();
    super.dispose();
  }

  void _set(VoidCallback change) => setState(change);

  /// The collection as edited, or null with [nameError] set when the name
  /// is missing.
  NoteCollection? collectionFromFields() {
    final trimmed = name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => nameError = context.l10n.enterCollectionName);
      return null;
    }
    final store = context.read<NotesStore>();
    return NoteCollection(
      id: original?.id ?? const Uuid().v4(),
      workspaceId: workspaceId,
      name: trimmed,
      layout: layout,
      sort: sort,
      icon: icon,
      color: color,
      position: original?.position ?? store.collections.length * 1024.0,
    );
  }

  /// How many notes the collection holds, outside the trash.
  int noteCount(NotesStore store) {
    final c = original;
    if (c == null) {
      return 0;
    }
    return store
        .notesInWorkspace(c.workspaceId)
        .where((n) => n.collectionId == c.id && !n.trashed)
        .length;
  }

  /// Asks first, then sends the collection's notes to the workspace trash.
  Future<bool> confirmDelete() async {
    final store = context.read<NotesStore>();
    final c = original!;
    final count = noteCount(store);
    final confirmed = await confirmAction(
      context,
      title: context.l10n.deleteThingTitleBare(c.name),
      body: context.l10n.deleteCollectionBody(count),
      action: context.l10n.deleteCollection,
    );
    if (!confirmed || !mounted) {
      return false;
    }
    store.deleteCollection(c.id);
    return true;
  }

  /// The boxed name field of the standalone dialog. The wide manager edits
  /// the name in its header instead.
  Widget nameField({VoidCallback? onSubmit}) => TextField(
    controller: name,
    autofocus: original == null,
    maxLength: _nameMaxLength,
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(
      labelText: context.l10n.paletteName,
      errorText: nameError,
      isDense: true,
      counterText: '',
      border: kFieldBorder,
    ),
    onChanged: (_) => _set(() => nameError = null),
    onSubmitted: (_) => onSubmit?.call(),
  );

  /// Everything but the name, in two groups: how the notes are laid out,
  /// which the whole workspace shares, and how the collection looks.
  Widget fields(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = PaletteEntry.hexToColor(color);
    final note = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FormSectionLabel(context.l10n.layout),
        const SizedBox(height: kSpaceXs),
        Text(context.l10n.sharedWithWorkspace, style: note),
        const SizedBox(height: kSpaceMd),
        _LayoutPicker(
          key: const ValueKey('collection-layout'),
          selected: _Layout.of(layout),
          onSelected: (l) => _set(() => layout = l.wire),
        ),
        const SizedBox(height: kSpaceMd),
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.sortNotesBy,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            SizedBox(
              width: _sortFieldWidth,
              child: DropdownButtonFormField<String>(
                initialValue: sort,
                isDense: true,
                isExpanded: true,
                style: theme.textTheme.bodyMedium,
                // As tall as the colour field below, so the two compact
                // fields read as one kind of control.
                decoration: const InputDecoration(
                  isDense: true,
                  border: kFieldBorder,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: kSpaceMd,
                    vertical: kSpaceSm,
                  ),
                ),
                items: [
                  for (final MapEntry(key: value, value: label)
                      in _sortLabels.entries)
                    DropdownMenuItem(
                      value: value,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => _set(() => sort = v!),
              ),
            ),
          ],
        ),
        const Divider(height: kSpaceLg * 2 + 1),
        // A colour that is not a preset is typed in beside the heading, so
        // the swatches keep a row of their own.
        Row(
          children: [
            Expanded(child: FormSectionLabel(context.l10n.color)),
            SizedBox(
              width: _hexFieldWidth,
              child: Tooltip(
                message: context.l10n.customColor,
                child: TextField(
                  controller: hex,
                  style: theme.textTheme.bodyMedium,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: kFieldBorder,
                    hintText: 'RRGGBB',
                    prefixIcon: Icon(Icons.tag, size: 16),
                    prefixIconConstraints: BoxConstraints(minWidth: 32),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: kSpaceSm,
                      vertical: kSpaceSm,
                    ),
                  ),
                  onChanged: (value) {
                    final parsed = PaletteEntry.hexToColor(value);
                    _set(
                      () => color = parsed == null
                          ? (value.trim().isEmpty ? null : color)
                          : PaletteEntry.colorToHex(parsed),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: kSpaceSm),
        Wrap(
          spacing: kSpaceSm,
          runSpacing: kSpaceSm,
          children: [
            for (final preset in <Color?>[null, ...kAccentPresets])
              Tooltip(
                message: preset == null
                    ? context.l10n.themeDefault
                    : PaletteEntry.colorToHex(preset),
                child: ColorDot(
                  color: preset,
                  selected: tint == preset,
                  onTap: () => _set(() {
                    color = preset == null
                        ? null
                        : PaletteEntry.colorToHex(preset);
                    hex.text = _bareHex(color);
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: kSpaceLg + kSpaceSm),
        FormSectionLabel(context.l10n.icon),
        const SizedBox(height: kSpaceSm),
        IconGrid(
          selected: icon,
          defaultIcon: Icons.folder_outlined,
          tint: tint ?? scheme.onSurfaceVariant,
          onSelect: (key) => _set(() => icon = key),
        ),
      ],
    );
  }
}

/// One collection on its own: from the shortcut, the empty state, a phone's
/// collection list, and the workspace settings.
class CollectionSettings extends StatefulWidget {
  final NoteCollection? collection;
  final String workspaceId;
  const CollectionSettings({
    super.key,
    this.collection,
    required this.workspaceId,
  });

  static Future<void> show(
    BuildContext context, {
    NoteCollection? collection,
    String? workspaceId,
  }) => showFormDialog<void>(
    context,
    builder: (_) => CollectionSettings(
      collection: collection,
      workspaceId:
          workspaceId ??
          collection?.workspaceId ??
          context.read<NotesStore>().activeWorkspaceId!,
    ),
  );

  @override
  State<CollectionSettings> createState() => _CollectionSettingsState();
}

class _CollectionSettingsState extends State<CollectionSettings>
    with _CollectionEditing {
  @override
  NoteCollection? get original => widget.collection;

  @override
  String get workspaceId => widget.workspaceId;

  void _save() {
    if (widget.collection == null) {
      _create();
      return;
    }
    // A deleted collection still closes the dialog: there is nothing left
    // to edit, and the toast says why.
    if (!isDirty) {
      return;
    }
    saveEdits();
    Navigator.pop(context);
  }

  /// A new collection opens in the notes view when it is created in the
  /// workspace on screen.
  void _create() {
    final c = collectionFromFields();
    if (c == null) {
      return;
    }
    final store = context.read<NotesStore>();
    store.saveCollection(c);
    if (store.activeWorkspaceId == c.workspaceId) {
      store.selectCollection(c.id);
    }
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (await confirmDelete() && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: Text(
      widget.collection == null
          ? context.l10n.newCollection
          : context.l10n.collectionSettings,
    ),
    width: 460,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Clear of the field's floating label, which a dialog's title gap
        // would otherwise clip.
        const SizedBox(height: kSpaceXs),
        nameField(onSubmit: _save),
        const SizedBox(height: kSpaceLg + kSpaceSm),
        fields(context),
        if (widget.collection != null) ...[
          const Divider(height: 40),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              label: Text(context.l10n.deleteCollection),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        onPressed: widget.collection == null || isDirty ? _save : null,
        child: Text(context.l10n.save),
      ),
    ],
  );
}
