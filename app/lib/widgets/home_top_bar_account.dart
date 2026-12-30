part of 'home_top_bar.dart';

class _UserAvatarMenu extends StatelessWidget {
  /// Below the wide breakpoint the bar has no room for a share button, so it
  /// joins sort and theme in here. Null when the open view cannot be shared.
  final VoidCallback? onShareView;
  final bool sortable;

  const _UserAvatarMenu({this.onShareView, required this.sortable});

  /// Wider than Material's 280, which cut the hints short.
  static const double _menuMinWidth = 112;
  static const double _menuMaxWidth = 360;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final settings = context.watch<SettingsStore>();
    final scheme = Theme.of(context).colorScheme;
    final user = auth.user;
    final name = user?.name ?? '';
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';
    final avatar = UserAvatar(
      userId: user?.id,
      version: user?.avatar,
      radius: 18,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      fallback: Text(
        initial,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    );
    final syncStatus = context.select<NotesStore, SyncStatus>(
      (s) => s.syncStatus,
    );
    final issueCount = context.select<NotesStore, int>(
      (s) => s.syncIssues.length,
    );
    final cacheFailure = context.select<NotesStore, String?>(
      (s) => s.cacheFailure,
    );
    final issueLabel = context.l10n.changesNeedAttention(issueCount);
    final themeAction = _currentThemeAction(settings.themeMode);

    return PopupMenuButton<String>(
      popUpAnimationStyle: Motion.menuFor(context),
      offset: const Offset(0, 48),
      constraints: const BoxConstraints(
        minWidth: _menuMinWidth,
        maxWidth: _menuMaxWidth,
      ),
      tooltip:
          '${name.isEmpty ? context.l10n.settingsAccount : name}, ${cacheFailure != null
              ? context.l10n.offlineStorageAttentionLower
              : issueCount > 0
              ? issueLabel
              : context.l10n.syncStatusName(syncStatus.name)}',
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Row(
            children: [
              avatar,
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      auth.user?.email ?? auth.activeUrl,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'sync',
          child: Row(
            children: [
              Icon(
                issueCount > 0 || cacheFailure != null
                    ? Icons.error_outline
                    : Icons.cloud_done_outlined,
                size: 20,
                color: issueCount > 0 || cacheFailure != null
                    ? scheme.error
                    : scheme.onSurface,
              ),
              const SizedBox(width: kSpaceMd),
              Flexible(
                child: Text(
                  cacheFailure != null
                      ? context.l10n.offlineStorageAttention
                      : issueCount > 0
                      ? issueLabel
                      : context.l10n.syncStatusLine(
                          context.l10n.syncStatusName(syncStatus.name),
                        ),
                  maxLines: 2,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'settings',
          child: Row(
            children: [
              Icon(Icons.settings_outlined, size: 20, color: scheme.onSurface),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: MenuLabel(
                  context.l10n.settings,
                  hint: context.l10n.settingsMenuHint,
                ),
              ),
            ],
          ),
        ),
        if (!HomeTopBar.showsTitle(context)) ...[
          if (onShareView != null)
            PopupMenuItem<String>(
              value: 'share-view',
              child: Row(
                children: [
                  Icon(Icons.ios_share, size: 20, color: scheme.onSurface),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: MenuLabel(
                      context.l10n.shareThisView,
                      hint: context.l10n.asPublicLink,
                    ),
                  ),
                ],
              ),
            ),
          if (sortable)
            PopupMenuItem<String>(
              value: 'sort',
              child: Row(
                children: [
                  Icon(Icons.swap_vert, size: 20, color: scheme.onSurface),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: MenuLabel(
                      context.l10n.sortBy,
                      hint: context.l10n.sortByHint,
                    ),
                  ),
                ],
              ),
            ),
          PopupMenuItem<String>(
            value: 'theme',
            child: Row(
              children: [
                Icon(themeAction.icon, size: 20, color: scheme.onSurface),
                const SizedBox(width: kSpaceMd),
                Text(context.l10n.themeIs(themeAction.label)),
              ],
            ),
          ),
        ],
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout, size: 20, color: scheme.error),
              const SizedBox(width: kSpaceMd),
              Text(context.l10n.signOut, style: TextStyle(color: scheme.error)),
            ],
          ),
        ),
      ],
      onSelected: (value) async {
        if (value == 'sync' ||
            value == 'settings' ||
            value == 'sort' ||
            value == 'logout' ||
            value == 'share-view') {
          await Motion.waitForMenuDismissal(context);
          if (!context.mounted) return;
        }
        if (value == 'sync') {
          _showSyncSheet(context);
        } else if (value == 'share-view') {
          onShareView?.call();
        } else if (value == 'settings') {
          Navigator.of(context).push(SettingsScreen.route());
        } else if (value == 'sort') {
          _showSortSheet(context);
        } else if (value == 'theme') {
          settings.cycleThemeMode();
        } else if (value == 'logout') {
          auth.signOut();
        }
      },
      child: Padding(
        padding: const EdgeInsets.all(kSpaceInline),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            avatar,
            Positioned(
              right: -2,
              bottom: -2,
              child: _SyncBadge(status: syncStatus),
            ),
          ],
        ),
      ),
    );
  }
}

void _showSyncSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Consumer<NotesStore>(
        builder: (context, store, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                context.l10n.syncStatus,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: kSpaceSm),
              if (store.cacheFailure != null) ...[
                Text(context.l10n.offlineCopyFailedHint),
                TextButton(
                  onPressed: store.saveSnapshot,
                  child: Text(context.l10n.retryOfflineSave),
                ),
              ],
              Text(
                store.syncIssues.isEmpty
                    ? store.cacheFailure != null
                          ? context.l10n.offlineCopyFailed
                          : store.syncStatus == SyncStatus.offline
                          ? context.l10n.offlineWillSync
                          : store.pendingChanges == 0
                          ? context.l10n.allChangesSaved
                          : context.l10n.pendingChanges(store.pendingChanges)
                    : context.l10n.changesNeedAttention(
                        store.syncIssues.length,
                      ),
              ),
              for (final issue in store.syncIssues) ...[
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    issue.label.isEmpty
                        ? context.l10n.untitledNote
                        : issue.label,
                  ),
                  subtitle: Text(
                    issue.isConflict
                        ? context.l10n.conflictHint
                        : issue.message,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (issue.isConflict)
                      FilledButton(
                        onPressed: () => ConflictDialog.show(context, issue),
                        child: Text(context.l10n.conflictReview),
                      ),
                    if (issue.copyText case final text? when text.isNotEmpty)
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: text));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(context.l10n.editCopied)),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_outlined),
                        label: Text(context.l10n.copyEdit),
                      ),
                    if (!issue.isConflict)
                      TextButton(
                        onPressed: () => store.retrySyncIssue(issue),
                        child: Text(context.l10n.retry),
                      ),
                    TextButton(
                      onPressed: () => store.dismissSyncIssue(issue),
                      child: Text(context.l10n.dismiss),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// A small connectivity/sync indicator overlaid on the avatar: offline (no
/// server), syncing (unsynced local edits in flight, animated), or synced
/// (all changes saved). A bare glyph, no plate behind it.
class _SyncBadge extends StatefulWidget {
  final SyncStatus status;
  const _SyncBadge({required this.status});

  @override
  State<_SyncBadge> createState() => _SyncBadgeState();
}

class _SyncBadgeState extends State<_SyncBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: Motion.pulse,
  );

  @override
  void initState() {
    super.initState();
    _syncSpin();
  }

  @override
  void didUpdateWidget(_SyncBadge old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) _syncSpin();
  }

  void _syncSpin() {
    if (widget.status == SyncStatus.syncing ||
        widget.status == SyncStatus.connecting) {
      _spin.repeat();
    } else {
      _spin.stop();
      _spin.value = 0;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color color, String tip) = switch (widget.status) {
      SyncStatus.offline => (
        Icons.cloud_off_rounded,
        scheme.error,
        context.l10n.offlineWillSyncShort,
      ),
      SyncStatus.failed => (
        Icons.error_rounded,
        scheme.error,
        context.l10n.changesNeedAttentionShort,
      ),
      SyncStatus.connecting => (
        Icons.sync_rounded,
        scheme.primary,
        context.l10n.connecting,
      ),
      SyncStatus.syncing => (
        Icons.sync_rounded,
        scheme.primary,
        context.l10n.syncing,
      ),
      SyncStatus.synced => (
        Icons.cloud_done_rounded,
        // A calm green that reads the same in light and dark.
        const Color(0xFF34A853),
        context.l10n.allChangesSaved,
      ),
    };
    return Tooltip(
      message: tip,
      child: RotationTransition(
        turns: _spin,
        child: Icon(
          icon,
          size: 13,
          color: color,
          // The glyph sits over the corner of the avatar and the bar at once.
          // A disc behind it would read as a sticker on the avatar, so it
          // carries its own soft shadow instead: enough to hold its edge
          // against the avatar's fill, invisible against the bar.
          shadows: [
            Shadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 2),
          ],
        ),
      ),
    );
  }
}

/// Sort control: the available "Sort by" options. Anything but custom order
/// disables drag-to-reorder (positions stay untouched).
List<(SortMode, String)> get _sortModes => [
  (SortMode.custom, L10n.current.sortCustom),
  (SortMode.edited, L10n.current.sortEdited),
  (SortMode.newest, L10n.current.sortNewest),
  (SortMode.oldest, L10n.current.sortOldest),
  (SortMode.reminder, L10n.current.sortReminder),
];
