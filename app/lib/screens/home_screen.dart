import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../models/dropped_file.dart';
import '../models/note.dart';
import '../models/saved_view.dart';
import '../models/share_link.dart';
import '../state/note_collection.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/app_menu.dart';
import '../util/launch_action.dart';
import '../util/motion.dart';
import '../util/platform.dart';
import '../util/search_query.dart';
import '../util/snack.dart';
import '../widgets/animated_presence.dart';
import '../widgets/animated_reveal.dart';
import '../widgets/app_drawer.dart';
import '../widgets/assignee.dart';
import '../widgets/board/board_view.dart';
import '../widgets/board/move_to_stage_sheet.dart';
import '../widgets/collection_settings.dart';
import '../widgets/color_picker.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/elsewhere.dart';
import '../widgets/empty_state.dart';
import '../widgets/file_drop.dart';
import '../widgets/home_fabs.dart';
import '../widgets/home_top_bar.dart';
import '../widgets/journal/journal_view.dart';
import '../widgets/labels_sheet.dart';
import '../widgets/masonry.dart';
import '../widgets/move_note_sheet.dart';
import '../widgets/note_actions.dart';
import '../widgets/note_card.dart';
import '../widgets/note_zoom.dart';
import '../widgets/page_header.dart';
import '../widgets/public_link_dialog.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/recording_sheet.dart';
import '../widgets/reminders/reminders_view.dart';
import '../widgets/saved_view_dialog.dart';
import '../widgets/screen_width.dart';
import '../widgets/search_filters_sheet.dart';
import '../widgets/search_query_controller.dart';
import '../widgets/selection_pill.dart';
import '../widgets/share_dialog.dart';
import '../widgets/shortcut_help.dart';
import '../widgets/skeleton.dart';
import '../widgets/small_spinner.dart';
import '../widgets/view_swap.dart';
import 'editor_screen.dart';
import 'settings_screen.dart';

part 'home_screen_banners.dart';
part 'home_screen_body.dart';
part 'home_screen_search.dart';
part 'home_screen_selection.dart';
part 'home_screen_shortcuts.dart';

/// What one build of the home screen shows, worked out once in `build` and
/// handed to the pieces that draw it.
typedef _HomeView = ({
  NoteSections sections,

  /// Matches in each other collection, while searching one.
  List<CollectionMatches> elsewhere,
  bool searching,
  bool collectionView,
  bool semanticAvailable,
  bool semanticActive,
  bool semanticLoading,
  bool dragEnabled,
  GridDensity density,
  GridWidth gridWidth,
});

/// How the grid fills the width it is given: the gutter either side, the
/// widest the cards may spread, and how many columns fit in between.
typedef _GridMetrics = ({double pad, double maxWidth, int columns});

class HomeScreen extends StatefulWidget {
  /// A note asked for from outside the app (Siri, a control, a tile, a
  /// launcher shortcut). The screen opens it and clears the request.
  final ValueNotifier<LaunchNoteKind?>? newNoteRequest;

  const HomeScreen({super.key, this.newNoteRequest});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Stands in for no animation where a zero duration is not allowed.
const Duration _instantResize = Duration(milliseconds: 1);

class _HomeScreenState extends State<HomeScreen> {
  /// [setState] for this library's extensions, which may not call it.
  void _rebuild(VoidCallback change) => setState(change);

  ViewSelection _selection = ViewSelection.notes;
  String? _shownWorkspaceId;
  String _query = '';
  bool _listMode = false;
  bool _isSidebarOpen = true;
  final Set<String> _selectedNoteIds = {};
  bool _selectionMode = false;
  final _selectionModeNotifier = ValueNotifier(false);
  // Paints a background behind the `label:`/`is:` operators, and is what
  // the filter sheet edits while it stays open.
  final _searchController = SearchQueryController();
  final _searchFocus = FocusNode();
  final _scrollController = ScrollController();

  /// Holds focus whenever nothing else does: the Shortcuts above it only see
  /// key events while something in their subtree is focused, so without this
  /// node the bindings would go dead on a freshly loaded page.
  final _pageFocus = FocusNode(
    skipTraversal: true,
    debugLabel: 'home-shortcuts',
  );

  final ValueNotifier<bool> _drawerOpen = ValueNotifier(false);

  bool _menuSettingsOpen = false;

  /// Preferences in the Mac's menu bar, which stays within reach of whatever
  /// is open, Settings included.
  Future<void> _openMenuSettings() async {
    if (_menuSettingsOpen) {
      return;
    }
    _menuSettingsOpen = true;
    await Navigator.of(context).push(SettingsScreen.route());
    _menuSettingsOpen = false;
  }

  @override
  void initState() {
    super.initState();
    snackBottomClearance = _snackClearance;
    FocusManager.instance.addListener(_reclaimFocus);
    widget.newNoteRequest?.addListener(_takeNewNoteRequest);
    onMenuSettings(_openMenuSettings);
    // A request that arrived before this screen existed, on a cold start.
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeNewNoteRequest());
  }

  /// The store being waited on to finish its first load, and the listener
  /// doing the waiting.
  NotesStore? _loadWaitStore;
  VoidCallback? _loadWaiter;

  /// Open the note asked for from outside the app. Waits for the first load:
  /// until then there is no collection to file the note in.
  void _takeNewNoteRequest() {
    final request = widget.newNoteRequest;
    final kind = request?.value;
    if (request == null || kind == null || !mounted) {
      return;
    }

    final store = context.read<NotesStore>();
    if (store.loading) {
      _awaitFirstLoad(store);
      return;
    }

    request.value = null;
    switch (kind) {
      case LaunchNoteKind.preferred:
        _newNote();
      case LaunchNoteKind.checklist:
        _newNote(NoteKind.checklist);
      case LaunchNoteKind.voice:
        unawaited(_recordVoiceNote());
    }
  }

  void _awaitFirstLoad(NotesStore store) {
    if (_loadWaiter != null) {
      return;
    }

    void waiter() {
      if (store.loading) {
        return;
      }
      _stopAwaitingLoad();
      _takeNewNoteRequest();
    }

    _loadWaitStore = store;
    _loadWaiter = waiter;
    store.addListener(waiter);
  }

  void _stopAwaitingLoad() {
    final waiter = _loadWaiter;
    if (waiter != null) {
      _loadWaitStore?.removeListener(waiter);
    }
    _loadWaitStore = null;
    _loadWaiter = null;
  }

  /// Straight into the recorder, as the audio button does.
  Future<void> _recordVoiceNote() async {
    final store = context.read<NotesStore>();
    if (store.activeCollection == null) {
      CollectionSettings.show(context);
      return;
    }

    final transcriptionAvailable = context
        .read<SettingsStore>()
        .transcribesAudioIn(store.aiIn(store.activeWorkspaceId));
    final labelIds = _composeLabelIds;
    final clip = await RecordingSheet.show(context);
    if (clip == null) {
      return;
    }

    final id = await store.createAudioNote(
      clip.bytes,
      clip.mime,
      labelIds: labelIds,
      transcriptionAvailable: transcriptionAvailable,
    );
    if (id == null) {
      showAppSnack(L10n.current.recordingSaveFailed);
    }
  }

  /// When focus falls back to the route's own scope, a dismissed editor
  /// dialog, a collapsed quick-add, nothing inside the page is focused any
  /// more, so pick focus back up to keep the keyboard shortcuts live. Scopes
  /// of other routes, or the drawer's, never match the home route's scope.
  void _reclaimFocus() {
    if (!mounted) return;
    if (FocusManager.instance.primaryFocus == FocusScope.of(context)) {
      _pageFocus.requestFocus();
    }
  }

  /// The state's own context sits above the Scaffold, so Scaffold.of()
  /// can't reach it, open the drawer through a key instead.
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Card heights every grid this screen builds starts from, so going back
  /// to a collection or view lays its cards out where they settled before.
  final _cardHeights = MasonryHeights();

  /// Lets a pinned or unpinned card fly between the two sections.
  final _cardHandoff = MasonryHandoff();

  void _toggleSidebar() {
    if (!ScreenWidth.isAtLeast(context, kWideBreakpoint)) {
      _scaffoldKey.currentState?.openDrawer();
    } else {
      setState(() => _isSidebarOpen = !_isSidebarOpen);
    }
  }

  // Semantic search: ranked ids from the server, refreshed as you type. The
  // on/off preference is persisted in settings so it survives an app restart.
  bool get _semantic => context.read<SettingsStore>().semanticRanking;

  /// The workspace whose server refused to search by meaning.
  String? _semanticRefusedIn;
  List<String>? _semanticIds;
  bool _semanticBusy = false;
  Timer? _semanticDebounce;

  @override
  void dispose() {
    if (snackBottomClearance == _snackClearance) {
      snackBottomClearance = () => 0;
    }
    FocusManager.instance.removeListener(_reclaimFocus);
    widget.newNoteRequest?.removeListener(_takeNewNoteRequest);
    onMenuSettings(null);
    _stopAwaitingLoad();
    _semanticDebounce?.cancel();
    _drawerOpen.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _pageFocus.dispose();
    _scrollController.dispose();
    _selectionModeNotifier.dispose();
    super.dispose();
  }

  /// What match highlighting should tint: the free text of the box, without
  /// its `label:`/`is:` operators. Those are structure rather than words, and
  /// tinting them would light up unrelated runs of text inside the cards.
  String get _highlightQuery => parseSearchQuery(_effectiveQuery).text;

  void _selectView(ViewSelection selection) {
    // A new view starts at its top, not at whatever depth the last one was
    // scrolled to. Picking the view already shown glides back up instead.
    if (_scrollController.hasClients) {
      if (selection == _selection) {
        _scrollController.animateTo(
          0,
          duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
          curve: Motion.emphasized,
        );
      } else {
        _scrollController.jumpTo(0);
      }
    }

    context.read<NotesStore>().rememberWorkspaceView(selection);
    setState(() {
      _selection = selection;
      _query = '';
      _searchController.clear();
      _selectionMode = false;
      _selectedNoteIds.clear();
    });
    _selectionModeNotifier.value = false;
  }

  /// Labels a note composed right now should start with: the label being
  /// filtered on, so it stays in view instead of dropping out of the list the
  /// moment it's written. Empty in every other view.
  Set<String> get _composeLabelIds =>
      _selection.view == NoteView.label && _selection.labelId != null
      ? {_selection.labelId!}
      : const {};

  /// The Templates page writes templates.
  NotePurpose get _composePurpose => _selection.view == NoteView.templates
      ? NotePurpose.template
      : NotePurpose.note;

  // Keyboard shortcut callbacks. The bindings are [_homeShortcuts];
  // widgets/shortcut_help.dart and the README document the full set.
  /// [kind] null is the user's default kind.
  void _newNote([NoteKind? requested]) {
    final settings = context.read<SettingsStore>();
    final kind = requested ?? settings.defaultNoteKind;
    if (!settings.offersKind(kind)) {
      return;
    }
    if (kind == NoteKind.audio && _composePurpose == NotePurpose.template) {
      return;
    }
    if (context.read<NotesStore>().activeCollection == null) {
      CollectionSettings.show(context);
      return;
    }
    openNoteEditor(
      context,
      kind: kind,
      labelIds: _composeLabelIds,
      purpose: _composePurpose,
      openFullscreen: () => Navigator.of(context).push(
        NoteZoomRoute(
          builder: (_) => EditorScreen(
            kind: kind,
            labelIds: _composeLabelIds,
            purpose: _composePurpose,
          ),
        ),
      ),
    );
  }

  void _focusSearch() => _searchFocus.requestFocus();

  /// Escape backs out of whatever the screen is currently "in": selection
  /// mode first (it's the more modal of the two), then the search.
  void _escape() {
    if (_selectionMode) {
      _cancelSelection();
      _pageFocus.requestFocus();
      return;
    }
    _clearSearch();
  }

  /// Back undoes what sits over the notes before it leaves the app. Android
  /// asks beforehand whether it will, and an open drawer alone does not say.
  Widget _backScope({required Widget child}) => ValueListenableBuilder(
    valueListenable: _drawerOpen,
    builder: (context, drawerOpen, child) => PopScope(
      canPop: !drawerOpen && !_selectionMode && _query.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        if (drawerOpen) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        _escape();
      },
      child: child!,
    ),
    child: child,
  );

  void _clearSearch() {
    _searchController.clear();
    _onQueryChanged('');
    _pageFocus.requestFocus();
  }

  /// What publishing "this view" would put on the internet, or null when the
  /// open view is not publishable.
  ///
  /// Archive, trash, reminders, templates and smart views are all deliberately excluded.
  /// The first four are private housekeeping, and a smart view is a query
  /// this account holds, not a thing the server can resolve for a stranger.
  /// Workspaces the user only belongs to are excluded too: publishing a whole
  /// view exposes every member's notes, so it stays the owner's call, which
  /// the server enforces independently.
  PublicLinkTarget? _shareViewTarget(NotesStore store) {
    final workspace = store.activeWorkspace;
    if (workspace == null) return null;
    if (!workspace.isOwnedBy(store.currentUserId)) return null;
    switch (_selection.view) {
      case NoteView.notes:
        return PublicLinkTarget(
          target: ShareTarget.notes,
          workspaceId: workspace.id,
          collectionId: store.activeCollection?.id,
          title: store.activeCollection?.name ?? workspace.name,
          scopeDescription: context.l10n.publicScopeNotes(
            store.activeCollection?.name ?? workspace.name,
          ),
        );
      case NoteView.board:
        return PublicLinkTarget(
          target: ShareTarget.board,
          workspaceId: workspace.id,
          collectionId: store.activeCollection?.id,
          title: context.l10n.boardOf(
            store.activeCollection?.name ?? workspace.name,
          ),
          scopeDescription: context.l10n.publicScopeBoard(
            store.activeCollection?.name ?? workspace.name,
          ),
        );
      case NoteView.label:
        final label = store.labelById(_selection.labelId!);
        if (label == null) return null;
        return PublicLinkTarget(
          target: ShareTarget.label,
          labelId: label.id,
          collectionId: store.activeCollection?.id,
          title: label.name,
          scopeDescription: context.l10n.publicScopeLabel(label.name),
        );
      case NoteView.all:
      case NoteView.reminders:
      case NoteView.templates:
      case NoteView.archive:
      case NoteView.trash:
      case NoteView.smart:
        return null;
    }
  }

  Future<void> _shareCurrentView(NotesStore store) async {
    final target = _shareViewTarget(store);
    if (target == null) return;
    await PublicLinkDialog.show(context, target: target, api: store.api);
  }

  /// Saves [query] as a smart view and opens it, so the sidebar entry the user
  /// just made is the thing they end up looking at.
  Future<void> _saveSearchAsView(String query) async {
    final saved = await SavedViewDialog.show(context, initialQuery: query);
    if (!mounted || saved == null) return;
    _selectView(ViewSelection.smart(saved.id));
    showAppSnack(
      L10n.current.smartViewSaved,
      icon: Icons.bookmark_added_outlined,
    );
  }

  String _viewTitle(NotesStore store) => switch (_selection.view) {
    NoteView.notes ||
    NoteView.board => store.activeCollection?.name ?? L10n.current.collections,
    NoteView.all => L10n.current.allNotes,
    NoteView.reminders => L10n.current.settingsReminders,
    NoteView.templates => L10n.current.templates,
    NoteView.archive => L10n.current.archive,
    NoteView.trash => L10n.current.trash,
    NoteView.label => store.labelById(_selection.labelId!)?.name ?? '',
    NoteView.smart => _savedView?.name ?? L10n.current.smartView,
  };

  /// The saved view the current selection points at, or null when the
  /// selection is anything else (or points at a view that has since been
  /// deleted, on this device or another one).
  SavedView? get _savedView {
    final id = _selection.savedViewId;
    if (id == null) return null;
    return context.read<NotesStore>().savedViewById(id);
  }

  /// What actually filters the grid: the open smart view's saved query with
  /// whatever is typed in the box appended. Terms are ANDed, so typing narrows
  /// a smart view further rather than replacing it.
  String get _effectiveQuery => _queryFor(context.read<NotesStore>());

  String _queryFor(NotesStore store) {
    final label = _selection.view == NoteView.label
        ? store.labelById(_selection.labelId!)
        : null;
    final saved = label == null
        ? (_selection.view == NoteView.smart
              ? store.savedViewById(_selection.savedViewId!)?.query
              : null)
        : 'label:"${label.name}"';
    if (saved == null || saved.isEmpty) return _query;
    if (_query.trim().isEmpty) return saved;
    return '$saved $_query';
  }

  /// Files dropped anywhere on the grid become one new note (web only).
  Future<void> _createNoteFromDrop(List<DroppedFile> files) async {
    final store = context.read<NotesStore>();
    final accepted = withinUploadLimit(files);
    if (accepted.isEmpty) return;
    final labelIds = _composeLabelIds;
    final id = await store.createNoteWithFiles(accepted, labelIds: labelIds);
    if (id == null) {
      showAppSnack(
        L10n.current.dropUploadFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    }
  }

  Future<void> _confirmEmptyTrash(NotesStore store) async {
    final confirmed = await confirmAction(
      context,
      title: context.l10n.emptyTrashTitle,
      body: context.l10n.emptyTrashBody,
      action: context.l10n.emptyTrash,
    );
    if (confirmed) {
      store.emptyTrash();
      showAppSnack(
        L10n.current.trashEmptied,
        icon: Icons.delete_sweep_outlined,
        kind: SnackKind.danger,
      );
    }
  }

  ViewSelection _primaryView(NotesStore store) =>
      store.activeCollection?.layout == 'board'
      ? ViewSelection.board
      : ViewSelection.notes;

  bool _viewIsAvailable(ViewSelection selection, NotesStore store) =>
      switch (selection.view) {
        NoteView.notes => store.activeCollection?.layout != 'board',
        NoteView.board => store.activeCollection?.layout == 'board',
        NoteView.label => store.labels.any(
          (label) => label.id == selection.labelId,
        ),
        // A smart view deleted on another device leaves this one pointing at
        // nothing; treat that like a deleted label and fall back to the grid.
        NoteView.smart =>
          context.read<NotesStore>().savedViewById(selection.savedViewId!) !=
              null,
        NoteView.all ||
        NoteView.reminders ||
        NoteView.templates ||
        NoteView.archive ||
        NoteView.trash => true,
      };

  /// Each workspace reopens its own last navigation destination. Shared
  /// setting changes and deleted labels can invalidate that destination; in
  /// those cases use the remaining primary view and remember the fallback.
  void _reconcileWorkspaceView(NotesStore store) {
    final workspace = store.activeWorkspace;
    if (workspace == null) return;
    final workspaceChanged = _shownWorkspaceId != workspace.id;
    // Another workspace is another grid; open it at the top. Deferred because
    // this runs during build.
    if (workspaceChanged && _shownWorkspaceId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    }
    final remembered = store.lastWorkspaceView(workspace.id);
    final candidate = workspaceChanged && remembered != null
        ? remembered
        : _selection;
    final target = _viewIsAvailable(candidate, store)
        ? candidate
        : _primaryView(store);
    _shownWorkspaceId = workspace.id;
    if (target == _selection) {
      if (workspaceChanged && remembered == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && store.activeWorkspaceId == workspace.id) {
            store.rememberWorkspaceView(target);
          }
        });
      }
      return;
    }
    // Runs before build reads the selection, so the first frame already
    // shows the workspace's own view rather than building a grid to drop.
    _selection = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && store.activeWorkspaceId == workspace.id) {
        store.rememberWorkspaceView(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<NotesStore>();
    _reconcileWorkspaceView(store);
    final viewState = context.select(
      (NotesStore s) => (
        sections: s.notesFor(_selection, _queryFor(s), display: true),
        elsewhere: _query.trim().isEmpty
            ? const <Note>[]
            : s.notesElsewhere(_selection, _queryFor(s)),
        loading: s.loading,
        offline: s.offline,
      ),
    );
    final ai = store.aiIn(store.activeWorkspaceId);
    final settings = context.select(
      (SettingsStore s) => (
        semanticSearchAvailable: s.semanticSearchIn(ai),
        semanticRanking: s.semanticRanking,
        gridDensity: s.gridDensity,
        gridWidth: s.gridWidth,
      ),
    );
    _listMode = store.activeCollection?.layout == 'list';
    final collectionView = !_selection.view.spansWorkspace;
    // Only offer semantic search when the workspace has it and the user
    // hasn't turned it off.
    final semanticAvailable =
        _semanticRefusedIn != store.activeWorkspaceId &&
        settings.semanticSearchAvailable;
    final searching = _query.trim().isNotEmpty;
    // Semantic mode replaces keyword *ranking* with the server's, not the
    // query's filters: `label:work sourdough` still has to mean notes labelled
    // work, so the ranked ids run through the same rules as the typed path and
    // only supply the order. It also needs words to rank, so a query that is
    // nothing but operators stays on the keyword path.
    final semanticActive =
        _semantic &&
        semanticAvailable &&
        _semanticText.isNotEmpty &&
        const {
          NoteView.notes,
          NoteView.all,
          NoteView.board,
        }.contains(_selection.view);
    final rankedIds = _semanticIds;
    final canReorder =
        !searching &&
        store.sortMode == SortMode.custom &&
        (_selection.view == NoteView.notes ||
            _selection.view == NoteView.templates ||
            _selection.view == NoteView.archive);
    final elsewhere = semanticActive && rankedIds != null && searching
        ? _rankedElsewhere(store, rankedIds)
        : viewState.elsewhere;
    final view = (
      elsewhere: collectionView
          ? groupByCollection(
              elsewhere,
              store.collections.where(
                (c) => c.id != store.activeCollection?.id,
              ),
            )
          : const <CollectionMatches>[],
      sections: semanticActive && rankedIds != null
          ? _rankedSections(
              store,
              rankedIds,
              collectionView ? store.collectionScope : store.workspaceScope,
            )
          : viewState.sections,
      searching: searching,
      collectionView: collectionView,
      semanticAvailable: semanticAvailable,
      semanticActive: semanticActive,
      // Loading indicator in the results area while the first semantic search
      // is in flight (no ranked results to show yet). On a refine the previous
      // results stay put and only the in-bar spinner signals the fetch, so the
      // grid doesn't flash a skeleton on every keystroke.
      semanticLoading: semanticActive && _semanticBusy && rankedIds == null,
      // Trash never reorders, but a card can still be dragged out of it onto
      // a collection, which restores it there.
      dragEnabled:
          canReorder || _selectionMode || _selection.view == NoteView.trash,
      density: settings.gridDensity,
      gridWidth: settings.gridWidth,
    );

    final page = Shortcuts(
      shortcuts: _homeShortcuts,
      child: Actions(
        actions: _shortcutActions(store),
        child: Focus(
          focusNode: _pageFocus,
          autofocus: true,
          child: FileDropArea(
            hint: context.l10n.dropFilesHint,
            onFiles: _createNoteFromDrop,
            child: GestureDetector(
              excludeFromSemantics: true,
              onTap: _pageFocus.requestFocus,
              child: Scaffold(
                key: _scaffoldKey,
                onDrawerChanged: (open) => _drawerOpen.value = open,
                drawer: AppDrawer(selection: _selection, onSelect: _selectView),
                // The note-creation FABs live inside the body (not the
                // Scaffold's floatingActionButton slot) so a floating SnackBar
                // sits at the bottom instead of floating above this tall FAB
                // column. Still in the body, so the drawer scrim covers them
                // like a normal FAB.
                body: Column(
                  children: [
                    _topBar(store, view),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: hairlineColor(Theme.of(context).colorScheme),
                    ),
                    Expanded(
                      // Landscape-notch insets. The top one is consumed by the
                      // bar above; at the bottom, lists run on under the home
                      // indicator and leave it room at their end.
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: Row(
                          children: [
                            if (ScreenWidth.isAtLeast(context, kWideBreakpoint))
                              AppSidebar(
                                isOpen: _isSidebarOpen,
                                selection: _selection,
                                selectedNoteIds: _selectedNoteIds,
                                onSelectionFiled: _cancelSelection,
                                onSelect: _selectView,
                              ),
                            Expanded(
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: _viewSwitcher(store, view),
                                  ),
                                  if (store.activeCollection != null)
                                    Positioned.fill(
                                      child: SafeArea(
                                        top: false,
                                        child: _newNoteButton(),
                                      ),
                                    ),
                                  _selectionPill(store, view),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return _backScope(child: page);
  }

  /// The semantic results for the open view: the server's ranking, put
  /// through the same filters as a typed query.
  NoteSections _rankedSections(
    NotesStore store,
    List<String> rankedIds,
    WorkspaceScope scope,
  ) => NoteSections(
    const [],
    filterNotes(
      notes: [
        for (final id in rankedIds)
          if (store.displayNoteById(id) case final Note note) note,
      ],
      labels: store.labels,
      selection: _selection,
      // Filters only: the ranking already answered the words.
      query: parseSearchQuery(_effectiveQuery).filtersOnly,
      currentUserId: store.currentUserId,
      scope: scope,
    ),
  );

  /// The ranking's matches outside the open collection.
  List<Note> _rankedElsewhere(NotesStore store, List<String> rankedIds) {
    if (_selection.view.spansWorkspace) {
      return const [];
    }
    final here = store.collectionScope;
    return [
      for (final note in _rankedSections(
        store,
        rankedIds,
        store.workspaceScope,
      ).others)
        if (!here.contains(note)) note,
    ];
  }

  bool _isOnTop() => ModalRoute.of(context)?.isCurrent ?? true;

  Map<Type, Action<Intent>> _shortcutActions(NotesStore store) => {
    _NewNoteIntent: _HomeAction<_NewNoteIntent>(
      onTop: _isOnTop,
      onInvoke: (intent) => _newNote(intent.kind),
    ),
    _FocusSearchIntent: _HomeAction<_FocusSearchIntent>(
      onTop: _isOnTop,
      onInvoke: (_) => _focusSearch(),
    ),
    _EscapeIntent: _HomeAction<_EscapeIntent>(
      onTop: _isOnTop,
      onInvoke: (_) => _escape(),
    ),
    _ToggleLayoutIntent: _HomeAction<_ToggleLayoutIntent>(
      onTop: _isOnTop,
      onInvoke: (_) =>
          CollectionSettings.show(context, collection: store.activeCollection),
    ),
    _ShortcutHelpIntent: _HomeAction<_ShortcutHelpIntent>(
      onTop: _isOnTop,
      onInvoke: (_) => showShortcutHelp(context),
    ),
  };

  /// The band across the top: search while browsing, bulk actions while notes
  /// are selected.
  Widget _topBar(NotesStore store, _HomeView view) {
    // Paint the status-bar/notch area in the bar's own surface color and keep
    // its content below the top inset (a bare SafeArea would leave a
    // scaffold-colored strip up there).
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          // Desktop has no status bar to hold the bar off the window's top
          // edge, so it gets breathing room here instead, matched on the
          // bottom so the bar sits centered in the space above the divider
          // rather than pinned to it.
          padding: EdgeInsets.symmetric(
            vertical: ScreenWidth.isAtLeast(context, kWideBreakpoint)
                ? kSpaceInline
                : 0,
          ),
          child: HomeTopBar(
            controller: _searchController,
            focusNode: _searchFocus,
            semantic: _semantic,
            semanticAvailable: view.semanticAvailable,
            semanticBusy: _semanticBusy,
            onQuery: _onQueryChanged,
            onToggleSemantic: _toggleSemantic,
            onOpenFilters: _openSearchFilters,
            onShareView: _shareViewTarget(store) == null
                ? null
                : () => _shareCurrentView(store),
            onToggleSidebar: _toggleSidebar,
            // Wide, the selection floats over the notes and the bar keeps
            // searching.
            selection: _selectionMode && !HomeTopBar.showsTitle(context)
                ? _selectionActions(store, view)
                : null,
            title: _viewTitle(store),
            // All notes keeps its own order.
            sortable: _selection.view != NoteView.all,
          ),
        ),
      ),
    );
  }

  SelectionActions _selectionActions(NotesStore store, _HomeView view) {
    final selected = _selectedNotes(store);
    final visibleNotes = [...view.sections.pinned, ...view.sections.others];
    final actsOnNotes =
        _selection.view != NoteView.trash &&
        _selection.view != NoteView.templates;
    return SelectionActions(
      count: _selectedNoteIds.length,
      total: visibleNotes.length,
      allSelected:
          visibleNotes.isNotEmpty &&
          visibleNotes.every((note) => _selectedNoteIds.contains(note.id)),
      pinSelected:
          selected.isNotEmpty && !selected.every((note) => note.pinned),
      archiveSelected: _selection.view != NoteView.archive,
      canArchive: actsOnNotes,
      canShare: actsOnNotes,
      canRestore: _selection.view == NoteView.trash,
      canTrash: _selection.view != NoteView.trash,
      canMoveToStage: _selection.view == NoteView.board,
      canMoveToCollection: actsOnNotes,
      canMoveToWorkspace:
          _selection.view != NoteView.trash && store.workspaces.length > 1,
      canAssign:
          actsOnNotes && AssigneeSheet.peopleOnAll(store, selected).length > 1,
      onCancel: _cancelSelection,
      onToggleSelectAll: () => _toggleSelectAll(visibleNotes),
      onArchive: () =>
          _setArchivedForSelected(store, _selection.view != NoteView.archive),
      onRestore: () => _restoreSelected(store),
      onTrash: () => _trashSelected(store),
      onAddLabel: (anchor) => _addLabelToSelected(store, anchor),
      onMoveToStage: (anchor) => _moveSelectedToStage(store, anchor),
      onMoveToCollection: (anchor) =>
          _moveSelected(store, NoteMoveTarget.collection, anchor),
      onMoveToWorkspace: (anchor) =>
          _moveSelected(store, NoteMoveTarget.workspace, anchor),
      onAssign: (anchor) => _assignSelected(store, anchor),
      onSetColor: (anchor) => _setColorForSelected(store, anchor),
      onPin: () => _setPinnedForSelected(
        store,
        _selectedNotes(store).any((note) => !note.pinned),
      ),
      onShare: (anchor) => _shareSelected(store, anchor),
      onCopy: () => copyNotesText(_selectedNotes(store)),
    );
  }

  /// The new-note button in the corner of the view, offering every kind. It
  /// steps aside while the selection pill holds the bottom edge.
  Widget _newNoteButton() {
    final hidden = _showsSelectionPill;
    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: IgnorePointer(
          ignoring: hidden,
          child: AnimatedOpacity(
            opacity: hidden ? 0 : 1,
            duration: Motion.fast,
            curve: Motion.standard,
            child: AnimatedScale(
              scale: hidden ? _hiddenFabScale : 1,
              duration: Motion.fast,
              curve: Motion.standard,
              child: NewNoteFabs(
                labelIds: _composeLabelIds,
                purpose: _composePurpose,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const double _hiddenFabScale = 0.9;

  /// What a toast shown meanwhile rises over: the pill and a gap.
  double _snackClearance() =>
      mounted && _showsSelectionPill ? SelectionPill.height + kSpaceSm : 0;

  /// Room under the last row for the selection pill and its margin, so every
  /// card can be scrolled clear of it.
  static double get _pillClearance => SelectionPill.height + 2 * kSpaceLg;

  /// How far the selection pill rises into place, as a share of its height.
  static const double _pillRise = 0.4;

  /// The selection's actions on a wide window, floating at the bottom centre
  /// of the notes.
  Widget _selectionPill(NotesStore store, _HomeView view) {
    final reduced = Motion.reduced(context);
    return Positioned(
      left: kSpaceLg,
      right: kSpaceLg,
      bottom: kSpaceLg + MediaQuery.viewPaddingOf(context).bottom,
      child: Center(
        child: AnimatedSwitcher(
          duration: reduced ? Duration.zero : Motion.base,
          reverseDuration: reduced ? Duration.zero : Motion.fast,
          switchInCurve: Motion.swapInSurface,
          switchOutCurve: Motion.swapOut,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: animation.drive(
                Tween(begin: const Offset(0, _pillRise), end: Offset.zero),
              ),
              child: child,
            ),
          ),
          child: _showsSelectionPill
              // A narrow notes area drops the captions, and past that
              // shrinks the pill rather than clipping it.
              ? LayoutBuilder(
                  key: const ValueKey('selection-pill'),
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SelectionPill(
                      actions: _selectionActions(store, view),
                      captions: box.maxWidth >= SelectionPill.captionedMinWidth
                          ? PillCaptions.shown
                          : PillCaptions.hidden,
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('no-selection-pill')),
        ),
      ),
    );
  }

  /// Wrap a header-like widget (section label, view header) so its edges line
  /// up with the grid's cards: same outer pad and same max width cap,
  /// centered the same way, so it tracks the grid's left edge whether the grid
  /// fills the area or sits centered within a narrower band.
  Widget _alignedToGrid(Widget child, _GridMetrics grid) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: grid.pad),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: grid.maxWidth),
            // Fill the capped width (unlike the grid's masonry, a bare Text
            // would shrink to its content and then get centered), so the child
            // left-aligns to the grid's left edge.
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }

  /// A section's heading, which folds in and out with its section.
  Widget _sectionLabel(String text, _GridMetrics grid, {required bool shown}) {
    return _folding(
      grid,
      shown: shown,
      child: Padding(
        key: ValueKey(text),
        // 8px inset from the card's left edge, matching the view header.
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Text(text, style: sectionLabelStyle(Theme.of(context))),
      ),
    );
  }

  /// [child] lined up with the cards, folding in and out as [shown] flips.
  Widget _folding(
    _GridMetrics grid, {
    required bool shown,
    required Widget child,
  }) {
    return _alignedToGrid(
      AnimatedPresence(
        layout: (children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
        children: [if (shown) child],
      ),
      grid,
    );
  }

  Widget _grid(
    NotesStore store,
    List<Note> notes,
    _GridMetrics grid,
    _HomeView view, {
    required String section,
    required int entranceOffset,
  }) {
    final query = _highlightQuery;
    Widget tile(Note note) => NoteTile(
      key: ValueKey(note.id),
      note: note,
      showCollection:
          _selection.view == NoteView.archive ||
          _selection.view == NoteView.all,
      query: query,
      selectionMode: _selectionMode,
      selectionModeListenable: isTouchPrimaryPlatform
          ? null
          : _selectionModeNotifier,
      selected: _selectedNoteIds.contains(note.id),
      onSelectionChanged: (selected) => _toggleNoteSelection(note.id, selected),
      swipeToArchive: true,
    );

    // A list is the grid at one column: it builds only the cards near the
    // screen, and they glide, arrive and leave the same way.
    final customOrder =
        store.sortMode == SortMode.custom &&
        _query.trim().isEmpty &&
        (_selection.view == NoteView.notes ||
            _selection.view == NoteView.archive);
    final reduced = Motion.reduced(context);
    return SliverPadding(
      // Keyed so the grid keeps its place, and its cross-fade, when the
      // pinned section above it comes or goes.
      key: ValueKey('grid-$section'),
      padding: EdgeInsets.symmetric(horizontal: grid.pad),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: grid.maxWidth),
            // Another collection or workspace is another grid: the old one
            // fades out as one layer while the new cards slide in one by one.
            // Another label or view of the same notes is the same grid, so
            // the cards both show glide to their new slots while the rest
            // leave and arrive (see AnimatedMasonry).
            //
            // The grid's height follows its cards rather than jumping, so the
            // section below slides when a card arrives, leaves or grows.
            child: AnimatedSize(
              // Never zero: a zero-length resize completes inside layout,
              // which re-dirties the box mid-layout.
              duration: reduced ? _instantResize : Motion.base,
              curve: Motion.emphasized,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              child: AnimatedSwitcher(
                duration: reduced ? Duration.zero : Motion.base,
                reverseDuration: reduced ? Duration.zero : Motion.fast,
                switchInCurve: Motion.swapInSurface,
                switchOutCurve: Motion.swapOut,
                transitionBuilder: (child, animation) => AnimatedBuilder(
                  animation: animation,
                  child: child,
                  builder: (context, child) {
                    final leaving =
                        animation.status == AnimationStatus.reverse ||
                        animation.status == AnimationStatus.dismissed;
                    return IgnorePointer(
                      ignoring: leaving,
                      child: Opacity(
                        opacity: leaving ? animation.value : 1,
                        child: child,
                      ),
                    );
                  },
                ),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: AnimatedMasonry(
                  key: ValueKey(
                    '$section-${store.activeWorkspaceId}-'
                    '${store.activeCollection?.id}',
                  ),
                  heights: _cardHeights,
                  handoff: _cardHandoff,
                  notes: notes,
                  columns: grid.columns,
                  spacing: 8,
                  entranceOffset: entranceOffset,
                  dragEnabled: view.dragEnabled,
                  draggableIds: _selectionMode ? _selectedNoteIds : null,
                  reorderGroupIds: customOrder ? _selectedNoteIds : const {},
                  dragFeedbackLabel:
                      _selectionMode && _selectedNoteIds.length > 1
                      ? context.l10n.moveCards(_selectedNoteIds.length)
                      : null,
                  scrollController: _scrollController,
                  // A sidebar drop owns the gesture; crossing grid tiles on the
                  // way there must not also persist an incidental reorder.
                  onReorder: (reorder) {
                    if (reorder.acceptedByTarget || !customOrder) {
                      return MasonryReorderDecision.restore;
                    }
                    store.reorder(reorder.orderedIds);
                    return MasonryReorderDecision.keep;
                  },
                  onStationaryLongPress: (id) =>
                      _toggleNoteSelection(id, !_selectedNoteIds.contains(id)),
                  // Desktop card chrome observes the mode; its body only changes
                  // when that card's own selection changes.
                  itemBuildKey: (note) => Object.hash(
                    query,
                    isTouchPrimaryPlatform ? _selectionMode : null,
                    _selectedNoteIds.contains(note.id),
                  ),
                  itemBuilder: (context, note) => tile(note),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
