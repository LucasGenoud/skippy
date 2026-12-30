part of 'home_screen.dart';

/// What fills the page under the top bar, by the open view.
extension _HomeBody on _HomeScreenState {
  /// [_viewBody], sliding one kind of view (grid, a board, reminders) out as
  /// another slides in. Grid to grid is left to the grid's own switcher.
  Widget _viewSwitcher(NotesStore store, _HomeView view) {
    final layout = view.collectionView ? store.activeCollection?.layout : null;
    final kind = switch (layout) {
      'board' || 'calendar' =>
        '$layout-${store.activeWorkspaceId}-${store.activeCollection?.id}',
      _ => _selection.view == NoteView.reminders ? 'reminders' : 'grid',
    };
    return ViewSwap(viewKey: kind, child: _viewBody(store, view));
  }

  /// [child] under a line saying the search found more elsewhere: a board or
  /// a calendar has no room for another collection's cards.
  Widget _withElsewhereBar(_HomeView view, Widget child) {
    final query = _effectiveQuery;
    return Column(
      children: [
        ElsewhereBar(
          count: view.elsewhere.fold(0, (sum, m) => sum + m.notes.length),
          onShow: () => _searchAllNotes(query),
        ),
        Expanded(child: child),
      ],
    );
  }

  /// What fills the area beside the sidebar. The board and the reminders lay
  /// their notes out their own way; every other view is the grid.
  Widget _viewBody(NotesStore store, _HomeView view) {
    // The board is a horizontal container of independently scrolling columns,
    // so it replaces the sliver stack rather than nesting an opposing scroll
    // inside it.
    if (view.collectionView && store.activeCollection?.layout == 'board') {
      return _withElsewhereBar(
        view,
        // Columns end above the home indicator.
        SafeArea(
          top: false,
          child: BoardView(
            query: _effectiveQuery,
            rankedIds: view.semanticActive ? _semanticIds?.toSet() : null,
            selectionMode: _selectionMode,
            selectedIds: _selectedNoteIds,
            onSelectionChanged: _toggleNoteSelection,
            onToggleColumnSelection: _toggleSelectAll,
            onSelectionFiled: _cancelSelection,
          ),
        ),
      );
    }
    // A journal files notes on the days they were written, a month at a
    // time, beside a calendar.
    if (view.collectionView && store.activeCollection?.layout == 'calendar') {
      return _withElsewhereBar(
        view,
        JournalView(
          notes: [...view.sections.pinned, ...view.sections.others],
          query: _highlightQuery,
          composer: _showsQuickAdd(store, view, ScreenWidth.of(context))
              ? QuickAddBar(labelIds: _composeLabelIds)
              : null,
          selectionMode: _selectionMode,
          selectionModeListenable: isTouchPrimaryPlatform
              ? null
              : _selectionModeNotifier,
          selectedIds: _selectedNoteIds,
          onSelectionChanged: _toggleNoteSelection,
        ),
      );
    }
    // Reminders fall on days rather than in a grid, so they get an agenda and
    // a calendar of their own.
    if (_selection.view == NoteView.reminders) {
      return RemindersView(query: _effectiveQuery);
    }
    return _notesGrid(store, view);
  }

  Widget _notesGrid(NotesStore store, _HomeView view) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < kWideBreakpoint;
        final grid = _gridMetrics(width, view.density, view.gridWidth);
        final scheme = Theme.of(context).colorScheme;
        return RefreshIndicator(
          // refresh, not load: the indicator draws its own spinner, so
          // flipping `loading` would swap the grid for skeletons under the
          // user's finger.
          onRefresh: store.refresh,
          edgeOffset: 16,
          color: scheme.primary,
          backgroundColor: scheme.surfaceContainerHigh,
          elevation: 2,
          child: CustomScrollView(
            controller: _scrollController,
            // Scrolling search results puts the keyboard away so they can be
            // read; it covers half of them otherwise.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            // Phones keep pull-to-refresh available even when the list is
            // short. On desktop, forcing that physics makes a fully visible
            // grid move despite having nowhere to scroll.
            physics: compact ? const AlwaysScrollableScrollPhysics() : null,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: kSpaceLg)),
              _offlineBannerSliver(store),
              if (_showsQuickAdd(store, view, width)) _quickAddSliver(store),
              // Wide, the top bar names the view, so only Trash keeps a
              // header here, for its notice and "Empty trash".
              if (!view.collectionView &&
                  _viewTitle(store).isNotEmpty &&
                  (!HomeTopBar.showsTitle(context) ||
                      _selection.view == NoteView.trash))
                _alignedToGrid(
                  _ViewHeader(
                    title: _viewTitle(store),
                    isTrash: _selection.view == NoteView.trash,
                    hasTrashedNotes: view.sections.others.isNotEmpty,
                    onEmptyTrash: () => _confirmEmptyTrash(store),
                  ),
                  grid,
                ),
              // Phones need clearance for their overlaid FAB stack. Desktop
              // keeps only the ordinary bottom gutter; the inline composer is
              // primary there, and a permanent 200px tail made short grids
              // scroll for no visible reason.
              ..._resultSlivers(
                store,
                view,
                grid,
                bottomGap: compact
                    ? 200
                    : (_selectionMode
                          ? _HomeScreenState._pillClearance
                          : kSpaceLg),
              ),
            ],
          ),
        );
      },
    );
  }

  static const double _oneColumnTextScale = 1.4;

  /// How the grid fills [width]: a wider gutter on a roomy window, cards
  /// capped at the chosen grid width (one readable column in list mode), and
  /// as many columns as fit the density's card width.
  _GridMetrics _gridMetrics(
    double width,
    GridDensity density,
    GridWidth gridWidth,
  ) {
    final pad = width >= 900 ? 32.0 : 16.0;
    final maxWidth = _listMode ? 600.0 : gridWidth.maxWidth;
    final usable = math.min(width - pad * 2, maxWidth);
    // Larger text needs wider cards; past a point two no longer fit a phone.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final fewest = textScale >= _oneColumnTextScale ? 1 : 2;
    final columns = _listMode
        ? 1
        : (usable / (density.targetWidth * math.max(1, textScale)))
              .floor()
              .clamp(fewest, density.maxColumns);
    return (pad: pad, maxWidth: maxWidth, columns: columns);
  }

  /// Always present so going on/offline grows/shrinks the banner smoothly
  /// instead of jolting the grid below it.
  Widget _offlineBannerSliver(NotesStore store) {
    return SliverToBoxAdapter(
      child: AnimatedSize(
        duration: Motion.base,
        curve: Motion.emphasized,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: Motion.base,
          switchInCurve: Motion.standard,
          switchOutCurve: Motion.standard,
          child: store.offline
              ? _OfflineBanner(onRetry: store.retryNow)
              : const SizedBox(width: double.infinity),
        ),
      ),
    );
  }

  /// Whether [view], laid out [width] wide, opens with the quick-add bar:
  /// a wide grid you compose into (all notes, or a label, where it files the
  /// note for you), or a journal on a wide window. Never while searching.
  bool _showsQuickAdd(NotesStore store, _HomeView view, double width) {
    if (view.searching) {
      return false;
    }

    final layout = view.collectionView ? store.activeCollection?.layout : null;
    if (layout == 'board') {
      return false;
    }
    if (layout == 'calendar') {
      return ScreenWidth.isAtLeast(context, kWideBreakpoint);
    }

    return width >= kWideBreakpoint &&
        (_selection.view == NoteView.notes ||
            _selection.view == NoteView.label);
  }

  /// Whether the selection floats over the notes rather than filling the
  /// top bar: a window wide enough for the titled bar.
  bool get _showsSelectionPill =>
      _selectionMode && HomeTopBar.showsTitle(context);

  Widget _quickAddSliver(NotesStore store) {
    return SliverToBoxAdapter(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: store.activeCollection == null
                ? FilledButton.icon(
                    onPressed: () => CollectionSettings.show(context),
                    icon: const Icon(Icons.add),
                    label: Text(context.l10n.createCollection),
                  )
                : QuickAddBar(labelIds: _composeLabelIds),
          ),
        ),
      ),
    );
  }

  /// The notes themselves, or what stands in for them: skeletons while they
  /// load, an empty state when there are none. [bottomGap] is the clearance
  /// left under the last card.
  List<Widget> _resultSlivers(
    NotesStore store,
    _HomeView view,
    _GridMetrics grid, {
    required double bottomGap,
  }) {
    if (store.loading || view.semanticLoading) {
      return [
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: grid.maxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(grid.pad, 8, grid.pad, 0),
                child: NotesSkeleton(columns: grid.columns),
              ),
            ),
          ),
        ),
      ];
    }

    // Every section is built even when it is empty: a card leaving the last
    // place it showed fades out like any other, the labels fold away, and the
    // empty state fades in once the grid is clear.
    final sections = view.sections;
    final pinned = sections.pinned.isNotEmpty;
    final elsewhere = view.elsewhere.any((m) => m.notes.isNotEmpty);
    return [
      _folding(
        grid,
        shown: elsewhere && sections.isEmpty,
        child: Padding(
          key: const ValueKey('none-here'),
          padding: const EdgeInsets.all(kSpaceSm),
          child: Text(
            context.l10n.noMatchesIn(store.activeCollection?.name ?? ''),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
      _sectionLabel(context.l10n.pinned, grid, shown: pinned),
      _grid(
        store,
        sections.pinned,
        grid,
        view,
        section: 'pinned',
        entranceOffset: 0,
      ),
      _sectionLabel(
        context.l10n.others,
        grid,
        shown: pinned && sections.others.isNotEmpty,
      ),
      _grid(
        store,
        sections.others,
        grid,
        view,
        section: 'others',
        entranceOffset: sections.pinned.length,
      ),
      _sectionLabel(context.l10n.inOtherCollections, grid, shown: elsewhere),
      for (final (:collection, :notes) in view.elsewhere) ...[
        _folding(
          grid,
          shown: notes.isNotEmpty,
          child: ElsewhereHeading(
            key: ValueKey('elsewhere-${collection.id}'),
            collection: collection,
            onTap: () => _searchCollection(collection.id),
          ),
        ),
        _grid(
          store,
          notes,
          grid,
          view,
          section: 'elsewhere-${collection.id}',
          entranceOffset: 0,
        ),
      ],
      // Fills unused space without extending it, or holds the empty state.
      SliverFillRemaining(
        hasScrollBody: false,
        child: AnimatedSwitcher(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          reverseDuration: Motion.reduced(context)
              ? Duration.zero
              : Motion.fast,
          switchInCurve: Motion.emphasized,
          switchOutCurve: Motion.standard,
          transitionBuilder: Motion.viewSwap,
          child: sections.isEmpty && !elsewhere
              ? KeyedSubtree(
                  key: const ValueKey('empty'),
                  child: _emptyState(view),
                )
              : _BottomGap(key: const ValueKey('gap'), height: bottomGap),
        ),
      ),
    ];
  }

  Widget _emptyState(_HomeView view) {
    if (view.searching) {
      return EmptyState(
        icon: Icons.search_off,
        message: context.l10n.noMatchingNotes,
      );
    }

    final (icon, message) = switch (_selection.view) {
      NoteView.notes ||
      NoteView.all => (Icons.sticky_note_2_outlined, context.l10n.emptyNotes),
      NoteView.board => (Icons.view_kanban_outlined, context.l10n.emptyNotes),
      NoteView.reminders => (
        Icons.notifications_outlined,
        context.l10n.emptyReminders,
      ),
      NoteView.templates => (
        Icons.dashboard_customize_outlined,
        context.l10n.emptyTemplates,
      ),
      NoteView.archive => (Icons.archive_outlined, context.l10n.emptyArchive),
      NoteView.trash => (Icons.delete_outline, context.l10n.emptyTrashView),
      NoteView.label => (Icons.label_outline, context.l10n.emptyLabel),
      NoteView.smart => (
        Icons.filter_alt_outlined,
        context.l10n.emptySmartView,
      ),
    };

    switch (_selection.view) {
      // A smart view is a query, so the way out of an empty one is to go and
      // look at the notes, not to write a note that probably won't match it.
      case NoteView.smart || NoteView.archive || NoteView.trash:
        return EmptyState(
          icon: icon,
          message: message,
          actionLabel: context.l10n.browseNotes,
          actionIcon: Icons.sticky_note_2_outlined,
          onAction: () => _selectView(_primaryView(context.read<NotesStore>())),
        );
      case NoteView.templates:
        return EmptyState(
          icon: icon,
          message: message,
          actionLabel: context.l10n.newTemplate,
          onAction: _newNote,
        );
      case NoteView.notes ||
          NoteView.all ||
          NoteView.board ||
          NoteView.reminders ||
          NoteView.label:
        return EmptyState(
          icon: icon,
          message: message,
          actionLabel: context.l10n.createNote,
          onAction: _newNote,
          showBrandMark: _selection.view == NoteView.notes,
        );
    }
  }
}

/// Room under the last card: [height], and the home indicator's own.
class _BottomGap extends StatelessWidget {
  final double height;

  const _BottomGap({super.key, required this.height});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: height + MediaQuery.viewPaddingOf(context).bottom);
}
