import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/collection.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../util/label_style.dart';
import '../util/motion.dart';
import 'form_dialog.dart';
import 'glyph_picker.dart';
import 'drag_reorder_list.dart';
import 'settings/accent_color.dart' show kAccentPresets;
import 'staggered_entrance.dart';
import 'state_cross_fade.dart';
import '../theme.dart';
import '../l10n/l10n.dart';

/// How a collection lays its notes out, as the editor offers them.
enum _Layout {
  masonry('masonry', Icons.dashboard_outlined),
  list('list', Icons.view_agenda_outlined),
  board('board', Icons.view_kanban_outlined),
  calendar('calendar', Icons.calendar_month_outlined),
  tasks('tasks', Icons.checklist);

  final String wire;
  final IconData icon;

  const _Layout(this.wire, this.icon);

  String get label => switch (this) {
    _Layout.masonry => L10n.current.layoutMasonry,
    _Layout.list => L10n.current.layoutList,
    _Layout.board => L10n.current.layoutBoard,
    _Layout.calendar => L10n.current.layoutCalendar,
    _Layout.tasks => L10n.current.layoutTasks,
  };

  static _Layout of(String wire) =>
      values.firstWhere((l) => l.wire == wire, orElse: () => masonry);
}

/// The layouts side by side, each a tile with its glyph over its name, so
/// all of them fit a phone's width without truncating.
class _LayoutPicker extends StatelessWidget {
  final _Layout selected;
  final ValueChanged<_Layout> onSelected;

  const _LayoutPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final l in _Layout.values) ...[
          if (l != _Layout.values.first) const SizedBox(width: kSpaceSm),
          Expanded(
            child: _LayoutTile(
              layout: l,
              selected: l == selected,
              onTap: () => onSelected(l),
            ),
          ),
        ],
      ],
    );
  }
}

class _LayoutTile extends StatelessWidget {
  final _Layout layout;
  final bool selected;
  final VoidCallback onTap;

  const _LayoutTile({
    required this.layout,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: kBorderRadius,
        // The fill and border settle onto the chosen tile, and its glyph
        // lifts a touch, rather than the choice snapping across.
        child: AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.standard,
          padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
          decoration: BoxDecoration(
            borderRadius: kBorderRadius,
            color: selected
                ? scheme.primaryContainer
                : scheme.primaryContainer.withValues(alpha: 0),
            border: Border.all(
              color: selected ? scheme.primaryContainer : scheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.1 : 1,
                duration: Motion.fast,
                curve: Motion.pop,
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: ink),
                  duration: Motion.fast,
                  curve: Motion.standard,
                  builder: (context, color, _) =>
                      Icon(layout.icon, size: 22, color: color),
                ),
              ),
              const SizedBox(height: kSpaceXs),
              AnimatedDefaultTextStyle(
                duration: Motion.fast,
                curve: Motion.standard,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
                // Five tiles share a phone's width; a long name ("Calendrier")
                // shrinks a little rather than losing its end.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(layout.label, maxLines: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
};

IconData _collectionIcon(NoteCollection c) =>
    c.icon == null ? Icons.folder_outlined : labelIconFor(c.icon);

/// Every collection in the workspace, to reorder and edit.
///
/// A phone gets a list that opens each collection as its own page. A wide
/// window keeps the list beside the open collection instead, so editing one
/// never stacks a second dialog on top of the first.
class ManageCollectionsDialog extends StatelessWidget {
  const ManageCollectionsDialog({super.key});

  static Future<void> show(BuildContext context) {
    final store = context.read<NotesStore>();
    if (!isNarrowScreen(context)) {
      return showDialog<void>(
        context: context,
        builder: (_) => ChangeNotifierProvider.value(
          value: store,
          child: const _CollectionsSplit(),
        ),
      );
    }
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: const ManageCollectionsDialog(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    // In the accent, so adding reads as an action rather than one more row.
    final accent = Theme.of(context).colorScheme.primary;
    return FormDialog(
      title: Text(context.l10n.manageCollections),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const ValueKey('new-collection'),
            contentPadding: kModalRowPadding,
            shape: kRoundedShape,
            iconColor: accent,
            textColor: accent,
            leading: const Icon(Icons.add),
            title: Text(context.l10n.newCollection),
            onTap: () => CollectionSettings.show(context),
          ),
          const Divider(height: 8),
          DragReorderList<NoteCollection>(
            items: store.collections,
            idOf: (collection) => collection.id,
            onReorder: store.moveCollection,
            rowBuilder: (context, collection, index, handle) =>
                StaggeredEntrance(
                  index: index,
                  child: ListTile(
                    contentPadding: kModalRowPadding,
                    shape: kRoundedShape,
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        handle,
                        const SizedBox(width: kSpaceXs),
                        Icon(
                          _collectionIcon(collection),
                          color: PaletteEntry.hexToColor(collection.color),
                        ),
                      ],
                    ),
                    title: Text(
                      collection.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(_Layout.of(collection.layout).label),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => CollectionSettings.show(
                      context,
                      collection: collection,
                    ),
                  ),
                ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.done),
        ),
      ],
    );
  }
}

/// The wide manager: the collections on the left, the open one on the right.
class _CollectionsSplit extends StatefulWidget {
  const _CollectionsSplit();

  static const double _width = 820;
  static const double _height = 620;
  static const double _indexWidth = 260;

  @override
  State<_CollectionsSplit> createState() => _CollectionsSplitState();
}

class _CollectionsSplitState extends State<_CollectionsSplit> {
  /// The open collection; null while a new one is being drafted.
  late String? _selectedId =
      context.read<NotesStore>().activeCollection?.id ??
      context.read<NotesStore>().collections.firstOrNull?.id;

  /// Where to go back to when a draft is abandoned.
  String? _beforeDraft;

  void _select(String? id) => setState(() => _selectedId = id);

  void _startDraft() => setState(() {
    _beforeDraft = _selectedId;
    _selectedId = null;
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final collections = store.collections;
    final selected = collections.where((c) => c.id == _selectedId).firstOrNull;
    // A collection deleted from here (or elsewhere) hands over to its
    // neighbour rather than leaving the pane empty.
    final drafting = _selectedId == null || selected == null;
    final height = math.min(
      _CollectionsSplit._height,
      MediaQuery.sizeOf(context).height * 0.85,
    );

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: _CollectionsSplit._width,
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _CollectionsSplit._indexWidth,
              child: _CollectionIndex(
                collections: collections,
                selectedId: drafting ? null : _selectedId,
                drafting: drafting,
                onSelect: _select,
                onCreate: _startDraft,
                onReorder: store.moveCollection,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: StateCrossFade(
                state: drafting ? null : selected.id,
                child: _CollectionPane(
                  key: ValueKey(drafting ? null : selected.id),
                  collection: drafting ? null : selected,
                  workspaceId: store.activeWorkspaceId!,
                  onCreated: _select,
                  onCancelDraft: collections.isEmpty
                      ? null
                      : () => _select(
                          _beforeDraft ?? collections.firstOrNull?.id,
                        ),
                  onDeleted: () => _select(
                    collections
                        .where((c) => c.id != _selectedId)
                        .firstOrNull
                        ?.id,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The left column of the wide manager: a header with the one way to add a
/// collection, then the collections to pick and reorder.
class _CollectionIndex extends StatelessWidget {
  final List<NoteCollection> collections;
  final String? selectedId;
  final bool drafting;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  final void Function(String id, int index) onReorder;

  const _CollectionIndex({
    required this.collections,
    required this.selectedId,
    required this.drafting,
    required this.onSelect,
    required this.onCreate,
    required this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // As tall as the open collection's header, so the two titles share
        // a line.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kModalInset,
            kModalInset,
            kModalInset - kSpaceSm,
            0,
          ),
          child: SizedBox(
            height: _paneHeaderHeight,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.collections,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('new-collection'),
                  onPressed: drafting ? null : onCreate,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(context.l10n.newShort),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: kSpaceMd),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(kSpaceSm, 0, kSpaceSm, kSpaceSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DragReorderList<NoteCollection>(
                  items: collections,
                  idOf: (collection) => collection.id,
                  onReorder: onReorder,
                  rowBuilder: (context, collection, index, handle) => _IndexRow(
                    collection: collection,
                    handle: handle,
                    selected: collection.id == selectedId,
                    onTap: () => onSelect(collection.id),
                  ),
                ),
                // The collection being drafted takes its place at the end
                // of the list, where it will land, so the index says what
                // the pane beside it is doing.
                AnimatedSize(
                  duration: Motion.base,
                  curve: Motion.standard,
                  alignment: Alignment.topCenter,
                  child: drafting
                      ? const _DraftRow()
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A row whose selection fill fades in rather than snapping, like the
/// settings index beside its open page.
class _SelectableRow extends StatelessWidget {
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  const _SelectableRow({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = selected ? 1.0 : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: target, end: target),
      duration: Motion.fast,
      curve: Motion.standard,
      builder: (context, t, child) => Material(
        color: Color.lerp(Colors.transparent, scheme.secondaryContainer, t),
        borderRadius: kBorderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
      child: child,
    );
  }
}

/// The height of an index row, a draft's included.
const double _indexRowHeight = 44;

/// The width of `DragReorderList`'s grip: its 20px icon and hairline padding.
const double _handleWidth = 24;

class _IndexRow extends StatelessWidget {
  final NoteCollection collection;
  final Widget handle;
  final bool selected;
  final VoidCallback onTap;

  const _IndexRow({
    required this.collection,
    required this.handle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kRowGap),
      child: _SelectableRow(
        selected: selected,
        onTap: onTap,
        child: SizedBox(
          height: _indexRowHeight,
          child: Row(
            children: [
              handle,
              const SizedBox(width: kSpaceXs),
              Icon(
                _collectionIcon(collection),
                color: PaletteEntry.hexToColor(collection.color),
              ),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: Text(
                  collection.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: kSpaceSm),
            ],
          ),
        ),
      ),
    );
  }
}

/// The selected placeholder for a collection not created yet. It lines its
/// icon up with the rows above, which have a drag handle in front.
class _DraftRow extends StatelessWidget {
  const _DraftRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kRowGap),
      child: _SelectableRow(
        selected: true,
        onTap: null,
        child: SizedBox(
          height: _indexRowHeight,
          child: Row(
            children: [
              const SizedBox(width: _handleWidth + kSpaceXs),
              Icon(Icons.add, color: muted),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: Text(
                  context.l10n.newCollection,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The editing state both editors share: the standalone dialog, which saves
/// on Save, and the wide manager's pane, which saves as you go.
mixin _CollectionEditing<T extends StatefulWidget> on State<T> {
  NoteCollection? get original;
  String get workspaceId;

  late final name = TextEditingController(text: original?.name ?? '');
  late String layout = original?.layout ?? _Layout.masonry.wire;
  late String sort = original?.sort ?? 'custom';
  late String? icon = original?.icon;
  late String? color = original?.color;
  // Without its '#': the field draws one of its own in front.
  late final hex = TextEditingController(text: _bareHex(color));

  static String _bareHex(String? hex) => hex?.replaceFirst('#', '') ?? '';
  String? nameError;

  /// Called after any field changes.
  void edited() {}

  @override
  void dispose() {
    name.dispose();
    hex.dispose();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    edited();
  }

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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(context.l10n.deleteThingTitleBare(c.name)),
        content: Text(context.l10n.deleteCollectionBody(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.deleteCollection),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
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

/// The open collection in the wide manager. An existing one saves as it is
/// edited, the way the settings pages do; a new one waits for Create, since
/// it has no name to exist under until then.
class _CollectionPane extends StatefulWidget {
  final NoteCollection? collection;
  final String workspaceId;
  final ValueChanged<String> onCreated;
  final VoidCallback? onCancelDraft;
  final VoidCallback onDeleted;

  const _CollectionPane({
    super.key,
    required this.collection,
    required this.workspaceId,
    required this.onCreated,
    required this.onCancelDraft,
    required this.onDeleted,
  });

  @override
  State<_CollectionPane> createState() => _CollectionPaneState();
}

class _CollectionPaneState extends State<_CollectionPane>
    with _CollectionEditing {
  /// Typing a name saves once the typing pauses, not on every keystroke.
  static const _nameSaveDelay = Duration(milliseconds: 500);

  Timer? _pendingSave;

  @override
  NoteCollection? get original => widget.collection;

  @override
  String get workspaceId => widget.workspaceId;

  bool get _isNew => widget.collection == null;

  @override
  void edited() {
    if (_isNew) {
      return;
    }
    _pendingSave?.cancel();
    _pendingSave = Timer(_nameSaveDelay, _save);
  }

  @override
  void dispose() {
    // Leaving the collection, or closing the dialog, keeps what was typed.
    if (_pendingSave?.isActive ?? false) {
      _pendingSave!.cancel();
      _save();
    }
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty) {
      return;
    }
    final store = context.read<NotesStore>();
    // Edits can land after the collection was deleted elsewhere.
    if (!store.collections.any((c) => c.id == original!.id)) {
      return;
    }
    store.saveCollection(collectionFromFields()!);
  }

  void _create() {
    final c = collectionFromFields();
    if (c == null) {
      return;
    }
    final store = context.read<NotesStore>();
    store.saveCollection(c);
    store.selectCollection(c.id);
    widget.onCreated(c.id);
  }

  Future<void> _delete() async {
    _pendingSave?.cancel();
    if (await confirmDelete()) {
      widget.onDeleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = PaletteEntry.hexToColor(color) ?? scheme.onSurfaceVariant;
    final glyph = icon == null ? Icons.folder_outlined : labelIconFor(icon);
    // No box until hovered or focused: the title reads as the collection's
    // name, and still shows it can be edited in place.
    final hidden = OutlineInputBorder(
      borderRadius: kBorderRadius,
      borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The collection as the sidebar will show it, following every edit.
        Padding(
          padding: kModalTitlePadding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: Motion.fast,
                curve: Motion.standard,
                width: _paneHeaderHeight,
                height: _paneHeaderHeight,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.14),
                  borderRadius: kBorderRadius,
                ),
                child: Icon(glyph, color: tint),
              ),
              // The field's own padding makes up the rest of the gap, so the
              // name starts where a plain title would.
              const SizedBox(width: kSpaceMd - kSpaceSm),
              Expanded(
                child: TextField(
                  key: const ValueKey('collection-name'),
                  controller: name,
                  autofocus: _isNew,
                  maxLength: _nameMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  style: theme.textTheme.titleLarge,
                  decoration: InputDecoration(
                    hintText: context.l10n.nameTheCollection,
                    errorText: nameError,
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.transparent,
                    hoverColor: scheme.onSurface.withValues(alpha: 0.04),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: kSpaceSm,
                      vertical: kSpaceSm,
                    ),
                    enabledBorder: hidden,
                    border: hidden,
                    focusedBorder: kFieldBorder.copyWith(
                      borderSide: BorderSide(color: scheme.primary),
                    ),
                  ),
                  onChanged: (_) => _set(() => nameError = null),
                  onSubmitted: (_) => _isNew ? _create() : _save(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: modalBodyPadding(hasFooter: true),
            child: fields(context),
          ),
        ),
        const Divider(height: 1),
        ModalFooter(
          children: _isNew
              ? [
                  if (widget.onCancelDraft != null)
                    TextButton(
                      onPressed: widget.onCancelDraft,
                      child: Text(context.l10n.cancel),
                    ),
                  const SizedBox(width: kSpaceSm),
                  FilledButton(
                    onPressed: _create,
                    child: Text(context.l10n.create),
                  ),
                ]
              : [
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.l10n.deleteCollection),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.done),
                  ),
                ],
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
    final c = collectionFromFields();
    if (c == null) {
      return;
    }
    final store = context.read<NotesStore>();
    store.saveCollection(c);
    store.selectCollection(c.id);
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
      FilledButton(onPressed: _save, child: Text(context.l10n.save)),
    ],
  );
}

/// Uses the same destination chooser for moving and restoring notes.
class CollectionPicker {
  static Future<String?> show(
    BuildContext context,
    String workspaceId, {
    String? selectedId,
  }) {
    final collections =
        context.read<NotesStore>().workspaceById(workspaceId)?.collections ??
        [];
    return showAdaptiveSelectionSurface<String>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModalHeader(title: context.l10n.chooseCollection),
              const SizedBox(height: kSpaceSm),
              for (final c in collections)
                ListTile(
                  leading: Icon(
                    c.icon == null
                        ? Icons.folder_outlined
                        : labelIconFor(c.icon),
                    color: PaletteEntry.hexToColor(c.color),
                  ),
                  title: Text(c.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text(switch (c.layout) {
                    'board' => context.l10n.layoutBoard,
                    'calendar' => context.l10n.layoutCalendar,
                    'tasks' => context.l10n.layoutTasks,
                    'list' => context.l10n.layoutList,
                    _ => context.l10n.layoutMasonry,
                  }),
                  selected: c.id == selectedId,
                  trailing: c.id == selectedId ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, c.id),
                ),
              const SizedBox(height: kSpaceSm),
              if (collections.isEmpty)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(context.l10n.createCollectionFirst),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> restore(BuildContext context, String noteId) async {
    final store = context.read<NotesStore>();
    final note = store.noteById(noteId);
    if (note == null) {
      return;
    }
    final exists =
        store
            .workspaceById(note.workspaceId)
            ?.collections
            .any((c) => c.id == note.collectionId) ??
        false;
    if (exists) {
      store.restoreFromTrash(noteId);
      return;
    }
    final id = await show(context, note.workspaceId);
    if (id != null) {
      store.restoreFromTrash(noteId, collectionId: id);
    }
  }
}
