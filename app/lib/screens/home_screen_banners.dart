part of 'home_screen.dart';

class _ViewHeader extends StatelessWidget {
  final String title;
  final bool isTrash;
  final bool hasTrashedNotes;
  final VoidCallback onEmptyTrash;

  const _ViewHeader({
    required this.title,
    required this.isTrash,
    required this.hasTrashedNotes,
    required this.onEmptyTrash,
  });

  @override
  Widget build(BuildContext context) {
    return PageHeader(
      title: HomeTopBar.showsTitle(context) ? null : title,
      subtitle: isTrash ? context.l10n.trashAutoDelete : null,
      trailing: isTrash && hasTrashedNotes
          ? TextButton.icon(
              onPressed: onEmptyTrash,
              icon: const Icon(Icons.delete_forever_outlined, size: 20),
              label: Text(context.l10n.emptyTrash),
            )
          : null,
    );
  }
}

/// Shown once an outage is confirmed: says what the user is looking at (their
/// own cached notes), that edits aren't lost, and offers an immediate retry
/// rather than leaving them to wait out the background one.
class _OfflineBanner extends StatefulWidget {
  final Future<void> Function() onRetry;
  const _OfflineBanner({required this.onRetry});

  @override
  State<_OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<_OfflineBanner> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await widget.onRetry();
    } finally {
      // The banner is gone the moment the retry succeeds, so guard the setState.
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, kSpaceSm),
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceLg,
        vertical: kSpaceSm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: kBorderRadius,
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: kSpaceMd),
          Expanded(
            child: Text(
              context.l10n.offlineBanner,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          TextButton(
            onPressed: _retrying ? null : _retry,
            child: AnimatedSwitcher(
              duration: Motion.fast,
              switchInCurve: Motion.standard,
              switchOutCurve: Motion.standard,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: animation, child: child),
              ),
              child: _retrying
                  ? const SmallSpinner(key: ValueKey('retrying'), size: 16)
                  : Text(context.l10n.retry, key: const ValueKey('retry')),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Keyboard shortcut intents. `whileTyping` marks bindings that may also fire
// while a text field has focus (modifier chords, Escape); printable keys
// leave it false so their action stays disabled during typing and the
// keystroke falls through to the field.
