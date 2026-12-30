part of 'home_screen.dart';

/// Searching: the query, meaning-based ranking and the filters sheet.
extension _HomeSearch on _HomeScreenState {
  void _onQueryChanged(String q) {
    _rebuild(() => _query = q);
    _scheduleSemantic();
  }

  /// Opens every collection's notes on [query], from a search that was
  /// looking in one.
  void _searchAllNotes(String query) {
    _selectView(ViewSelection.all);
    _searchController.text = query;
    _onQueryChanged(query);
  }

  /// Opens the collection a match is in, keeping the search.
  void _searchCollection(String id) {
    context.read<NotesStore>().selectCollection(id);
    _rebuild(() {});
  }

  void _toggleSemantic() {
    final settings = context.read<SettingsStore>();
    settings.setSemanticRanking(!settings.semanticRanking);
    _scheduleSemantic();
  }

  /// What the embedder should actually be asked to rank: the words, without
  /// the operators. Sending `is:pinned` to a semantic endpoint asks it to find
  /// notes that read like the string "is:pinned", which is meaningless.
  String get _semanticText => parseSearchQuery(_effectiveQuery).text.trim();

  void _scheduleSemantic() {
    _semanticDebounce?.cancel();
    if (!_semantic || _semanticText.isEmpty) {
      _rebuild(() {
        _semanticIds = null;
        _semanticBusy = false;
      });
      return;
    }
    // Show the loading state right away (spinner in the bar, skeleton in the
    // body on a first search) rather than only once the debounce fires, the
    // user toggled/typed, so results are on their way.
    _rebuild(() => _semanticBusy = true);
    _semanticDebounce = Timer(const Duration(milliseconds: 350), () async {
      final query = _semanticText;
      final store = context.read<NotesStore>();
      final workspaceId = store.activeWorkspaceId;
      try {
        final notes = await store.semanticSearch(query);
        if (!mounted || _semanticText != query) return;
        _rebuild(() => _semanticIds = [for (final n in notes) n.id]);
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.statusCode == 503) {
          _rebuild(() {
            _semanticRefusedIn = workspaceId;
            _semanticIds = null;
          });
          showAppSnack(L10n.current.semanticSearchDisabled);
        }
      } catch (_) {
        // Network hiccup: keep whatever results we had.
      } finally {
        // Only the fetch for the query still in the box clears the loading
        // state, a superseded fetch finishing must not switch off the
        // spinner/skeleton while the newer search is still on its way.
        if (mounted && _semanticText == query) {
          _rebuild(() => _semanticBusy = false);
        }
      }
    });
  }

  /// The cheat sheet of search operators, and the way from a search you like
  /// to a smart view that keeps it.
  ///
  /// The sheet toggles filters on the controller directly and stays open, so
  /// this only handles what it wants done after it closes.
  Future<void> _openSearchFilters() async {
    final result = await SearchFiltersSheet.show(
      context,
      controller: _searchController,
      onChanged: _onQueryChanged,
    );
    if (!mounted) return;
    switch (result) {
      case SaveAsSmartView():
        await _saveSearchAsView(_query);
      case null:
        // Back to the box they were just building, caret at the end.
        if (_query.trim().isNotEmpty) _searchFocus.requestFocus();
    }
  }
}
