part of 'collection_settings.dart';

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

  /// The open pane's question before leaving it with unsaved edits. A cross
  /// fade briefly keeps two panes, so the newest one registered wins.
  Future<bool> Function()? _leaveGuard;

  Future<bool> _mayLeave() async => await _leaveGuard?.call() ?? true;

  void _guard(Future<bool> Function() guard) => _leaveGuard = guard;

  void _unguard(Future<bool> Function() guard) {
    if (_leaveGuard == guard) {
      _leaveGuard = null;
    }
  }

  void _select(String? id) => setState(() => _selectedId = id);

  Future<void> _open(String id) async {
    if (id == _selectedId || !await _mayLeave() || !mounted) {
      return;
    }
    _select(id);
  }

  Future<void> _startDraft() async {
    if (!await _mayLeave() || !mounted) {
      return;
    }
    setState(() {
      _beforeDraft = _selectedId;
      _selectedId = null;
    });
  }

  /// Escape and the barrier ask too, as Done does.
  Future<void> _close(bool didPop) async {
    if (didPop || !await _mayLeave() || !mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _close(didPop),
      child: Dialog(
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
                  onSelect: _open,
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
                    onGuard: _guard,
                    onUnguard: _unguard,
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

/// The open collection in the wide manager. An existing one saves on Save
/// changes, like the dialog; a new one waits for Create.
class _CollectionPane extends StatefulWidget {
  final NoteCollection? collection;
  final String workspaceId;
  final ValueChanged<String> onCreated;
  final VoidCallback? onCancelDraft;
  final VoidCallback onDeleted;

  /// Registers and withdraws the pane's leave question with the manager.
  final ValueChanged<Future<bool> Function()> onGuard;
  final ValueChanged<Future<bool> Function()> onUnguard;

  const _CollectionPane({
    super.key,
    required this.onGuard,
    required this.onUnguard,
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
  @override
  NoteCollection? get original => widget.collection;

  @override
  String get workspaceId => widget.workspaceId;

  bool get _isNew => widget.collection == null;

  @override
  void initState() {
    super.initState();
    widget.onGuard(confirmLeave);
  }

  @override
  void dispose() {
    widget.onUnguard(confirmLeave);
    super.dispose();
  }

  void _save() {
    if (isDirty) {
      saveEdits();
    }
  }

  Future<void> _done() async {
    if (await confirmLeave() && mounted) {
      Navigator.of(context).pop();
    }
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                fields(context),
                // Apart from the fields and their Save, as in the dialog.
                if (!_isNew) ...[
                  const Divider(height: 40),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(context.l10n.deleteCollection),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
                  TextButton(onPressed: _done, child: Text(context.l10n.done)),
                  const SizedBox(width: kSpaceSm),
                  FilledButton(
                    onPressed: isDirty ? _save : null,
                    child: Text(context.l10n.saveChanges),
                  ),
                ],
        ),
      ],
    );
  }
}
