import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/saved_view.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart' show PaletteEntry;
import '../util/label_style.dart';
import '../util/search_query.dart';
import 'drag_reorder_list.dart';
import 'form_dialog.dart';
import 'glyph_picker.dart';
import 'search_filters_sheet.dart';
import 'settings/accent_color.dart' show kAccentPresets;
import 'staggered_entrance.dart';
import '../theme.dart';
import '../l10n/l10n.dart';

/// Create or edit a smart view: a name for the sidebar, the search it stands
/// for, and the glyph it wears. Deliberately the same shape as the label
/// editor, they are the two things that appear in the sidebar's lists.
class SavedViewDialog extends StatefulWidget {
  /// Null creates a new view.
  final String? savedViewId;

  /// Seeds the query field when creating, so "save this search" arrives with
  /// what the box already holds.
  final String initialQuery;

  const SavedViewDialog({super.key, this.savedViewId, this.initialQuery = ''});

  /// Returns the view that was created or edited, or null if the dialog was
  /// dismissed or the view deleted, so the caller can open what it saved.
  static Future<SavedView?> show(
    BuildContext context, {
    String? savedViewId,
    String initialQuery = '',
  }) {
    final store = context.read<NotesStore>();
    return showFormDialog<SavedView>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: SavedViewDialog(
          savedViewId: savedViewId,
          initialQuery: initialQuery,
        ),
      ),
    );
  }

  @override
  State<SavedViewDialog> createState() => _SavedViewDialogState();
}

class _SavedViewDialogState extends State<SavedViewDialog> {
  late final TextEditingController _name;
  late final TextEditingController _query;
  String? _color;
  String? _icon;
  String? _nameError;
  String? _queryError;
  bool _showFilters = false;
  String? _workspaceId;

  bool get _isNew => widget.savedViewId == null;

  @override
  void initState() {
    super.initState();
    _workspaceId = context.read<NotesStore>().activeWorkspaceId;
    final existing = widget.savedViewId == null
        ? null
        : context.read<NotesStore>().savedViewById(widget.savedViewId!);
    _name = TextEditingController(text: existing?.name ?? '');
    _query = TextEditingController(
      text: existing?.query ?? widget.initialQuery.trim(),
    );
    _color = existing?.color;
    _icon = existing?.icon;
  }

  @override
  void dispose() {
    _name.dispose();
    _query.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<NotesStore>();
    if (_workspaceId == null ||
        store.activeWorkspaceId != _workspaceId ||
        (!_isNew && store.savedViewById(widget.savedViewId!) == null)) {
      setState(() => _nameError = context.l10n.smartViewGone);
      return;
    }
    final name = _name.text.trim();
    final query = _query.text.trim();
    final nameError = _nameProblem(store, name);
    // An empty query would pin a view that just repeats the grid, and one made
    // only of unusable operators can never match, so neither is worth saving.
    final queryError = query.isEmpty
        ? context.l10n.enterSearch
        : _operatorProblem(parseSearchQuery(query));
    if (nameError != null || queryError != null) {
      setState(() {
        _nameError = nameError;
        _queryError = queryError;
      });
      return;
    }
    final SavedView saved;
    if (_isNew) {
      saved = store.addSavedView(
        name: name,
        query: query,
        icon: _icon,
        color: _color,
      );
    } else {
      store.updateSavedView(
        widget.savedViewId!,
        name: name,
        query: query,
        icon: _icon,
        color: _color,
      );
      saved = store.savedViewById(widget.savedViewId!)!;
    }
    Navigator.of(context).pop(saved);
  }

  String? _nameProblem(NotesStore store, String name) {
    if (name.isEmpty) return context.l10n.enterName;
    final clash = store.savedViews.any(
      (v) =>
          v.id != widget.savedViewId &&
          v.name.toLowerCase() == name.toLowerCase(),
    );
    return clash ? context.l10n.smartViewExists(name) : null;
  }

  String? _operatorProblem(SearchQuery parsed) {
    final unknown = parsed.unknownFilters;
    if (unknown.isEmpty) return null;
    return context.l10n.noSuchFilter(
      unknown.map((f) => f.toString()).join(', '),
    );
  }

  Future<void> _delete() async {
    final store = context.read<NotesStore>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(context.l10n.deleteThingTitle(_name.text.trim())),
        content: Text(context.l10n.smartViewDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (store.activeWorkspaceId == _workspaceId) {
      store.removeSavedView(widget.savedViewId!);
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FormDialog(
      title: Text(
        _isNew ? context.l10n.newSmartView : context.l10n.editSmartView,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: _isNew,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.paletteName,
              isDense: true,
              border: kFieldBorder,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: kSpaceLg),
          TextField(
            controller: _query,
            decoration: InputDecoration(
              labelText: context.l10n.settingsSearch,
              isDense: true,
              border: kFieldBorder,
              hintText: 'label:work is:pinned hasnot:reminder',
              helperText: context.l10n.sameFiltersAsSearch,
              errorText: _queryError,
            ),
            onChanged: (_) {
              if (_queryError != null) setState(() => _queryError = null);
            },
            onSubmitted: (_) => _save(),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _showFilters = !_showFilters),
            icon: const Icon(Icons.tune),
            label: Text(context.l10n.searchFilters),
          ),
          if (_showFilters)
            ListenableBuilder(
              listenable: _query,
              builder: (context, _) => SearchFilterChips(
                query: _query.text,
                onChanged: (query) {
                  _query.value = TextEditingValue(
                    text: query,
                    selection: TextSelection.collapsed(offset: query.length),
                  );
                  if (_queryError != null) setState(() => _queryError = null);
                },
              ),
            ),
          const SizedBox(height: 20),
          FormSectionLabel(context.l10n.color),
          const SizedBox(height: kSpaceMd),
          Wrap(
            spacing: kSpaceSm,
            runSpacing: kSpaceSm,
            children: [
              ColorDot(
                color: null,
                selected: _color == null,
                onTap: () => setState(() => _color = null),
              ),
              for (final c in kAccentPresets)
                ColorDot(
                  color: c,
                  selected:
                      _color != null && PaletteEntry.hexToColor(_color) == c,
                  onTap: () =>
                      setState(() => _color = PaletteEntry.colorToHex(c)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FormSectionLabel(context.l10n.icon),
          const SizedBox(height: kSpaceMd),
          IconGrid(
            selected: _icon,
            tint: PaletteEntry.hexToColor(_color) ?? scheme.onSurfaceVariant,
            onSelect: (key) => setState(() => _icon = key),
          ),
        ],
      ),
      actions: [
        if (!_isNew)
          TextButton(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: Text(context.l10n.delete),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(_isNew ? context.l10n.save : context.l10n.done),
        ),
      ],
    );
  }
}

/// The list of smart views: create, reorder, edit, delete. Mirrors
/// [EditLabelsDialog] in `labels_sheet.dart`, the sidebar's other editable
/// list.
class EditSmartViewsDialog extends StatelessWidget {
  const EditSmartViewsDialog({super.key});

  static Future<void> show(BuildContext context) {
    final store = context.read<NotesStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: const EditSmartViewsDialog(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final views = store.savedViews;
    final scheme = Theme.of(context).colorScheme;
    return FormDialog(
      title: Text(context.l10n.editSmartViews),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: kModalRowPadding,
            shape: kRoundedShape,
            leading: const Icon(Icons.add),
            title: Text(context.l10n.createNewSmartView),
            onTap: () => SavedViewDialog.show(context),
          ),
          const Divider(height: 8),
          DragReorderList<SavedView>(
            items: views,
            idOf: (view) => view.id,
            onReorder: (id, newIndex) => store.reorderSavedViews(
              views.indexWhere((v) => v.id == id),
              newIndex,
            ),
            rowBuilder: (context, view, index, handle) => StaggeredEntrance(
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
                      labelIconFor(view.icon),
                      color:
                          PaletteEntry.hexToColor(view.color) ??
                          scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                title: Text(view.name, overflow: TextOverflow.ellipsis),
                subtitle: Text(view.query, overflow: TextOverflow.ellipsis),
                onTap: () =>
                    SavedViewDialog.show(context, savedViewId: view.id),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: context.l10n.deleteSmartView,
                  onPressed: () => store.removeSavedView(view.id),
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
