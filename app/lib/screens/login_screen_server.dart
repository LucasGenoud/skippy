part of 'login_screen.dart';

/// Whether the active server answered the capabilities probe.
enum _Reachability { checking, reachable, unreachable }

/// What the sign-in card shows: the form, or the server list.
enum _Pane { signIn, servers }

/// How long typing pauses before an address is checked.
const _kProbeDebounce = Duration(milliseconds: 400);

/// The status dot beside the active server.
const double _kStatusDotSize = 8;

/// The server the form signs in to, above it, so the choice that decides
/// what the form offers reads first. Turns into a banner with a way out when
/// the server does not answer.
class _ServerStatusRow extends StatelessWidget {
  final String url;
  final _Reachability reachability;
  final bool busy;
  final VoidCallback onChange;
  final VoidCallback onRetry;

  const _ServerStatusRow({
    required this.url,
    required this.reachability,
    required this.busy,
    required this.onChange,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final unreachable = reachability == _Reachability.unreachable;
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.emphasized,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Motion.fast,
        child: unreachable
            ? _UnreachableBanner(
                key: const ValueKey('unreachable'),
                url: url,
                busy: busy,
                onChange: onChange,
                onRetry: onRetry,
              )
            : _ActiveServer(
                key: const ValueKey('active'),
                url: url,
                reachability: reachability,
                busy: busy,
                onChange: onChange,
              ),
      ),
    );
  }
}

class _ActiveServer extends StatelessWidget {
  final String url;
  final _Reachability reachability;
  final bool busy;
  final VoidCallback onChange;

  const _ActiveServer({
    super.key,
    required this.url,
    required this.reachability,
    required this.busy,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        kSpaceMd,
        kSpaceSm,
        kSpaceXs,
        kSpaceSm,
      ),
      decoration: BoxDecoration(
        borderRadius: kBorderRadius,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: Motion.base,
            curve: Motion.standard,
            width: _kStatusDotSize,
            height: _kStatusDotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: reachability == _Reachability.reachable
                  ? scheme.primary
                  : scheme.outlineVariant,
            ),
          ),
          const SizedBox(width: kSpaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.serverSigningInTo,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: kSpaceLineGap),
                Text(
                  displayServerUrl(url),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: kSpaceSm),
          TextButton(
            onPressed: busy ? null : onChange,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(context.l10n.serverChange),
          ),
        ],
      ),
    );
  }
}

class _UnreachableBanner extends StatelessWidget {
  final String url;
  final bool busy;
  final VoidCallback onChange;
  final VoidCallback onRetry;

  const _UnreachableBanner({
    super.key,
    required this.url,
    required this.busy,
    required this.onChange,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onBanner = scheme.onErrorContainer;
    return Container(
      padding: const EdgeInsets.all(kSpaceMd),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: kBorderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.cloud_off_outlined, size: 18, color: onBanner),
              const SizedBox(width: kSpaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.serverCantReach(displayServerUrl(url)),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: onBanner,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpaceLineGap),
                    Text(
                      context.l10n.serverCantReachHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onBanner,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpaceSm),
          // Ink and text in the banner's own colour, not the accent.
          Wrap(
            alignment: WrapAlignment.end,
            spacing: kSpaceXs,
            children: [
              TextButton.icon(
                onPressed: busy ? null : onRetry,
                style: TextButton.styleFrom(foregroundColor: onBanner),
                icon: const Icon(Icons.refresh),
                label: Text(context.l10n.retry),
              ),
              TextButton(
                onPressed: busy ? null : onChange,
                style: TextButton.styleFrom(foregroundColor: onBanner),
                child: Text(context.l10n.serverChangeServer),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What the add-a-server field knows about what was typed.
enum _AddressCheck { idle, invalid, checking, found, notFound }

/// "Where are your notes?": the saved servers to switch between, and a field
/// that checks a new address while it is typed. Replaces the sign-in form in
/// the same card rather than opening a dialog over it.
class _ServerStep extends StatefulWidget {
  final String activeUrl;
  final List<String> savedUrls;
  final Future<String?> Function(List<String> candidates) findServer;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;
  final VoidCallback onBack;

  const _ServerStep({
    super.key,
    required this.activeUrl,
    required this.savedUrls,
    required this.findServer,
    required this.onSelect,
    required this.onAdd,
    required this.onRemove,
    required this.onBack,
  });

  @override
  State<_ServerStep> createState() => _ServerStepState();
}

class _ServerStepState extends State<_ServerStep> {
  final _address = TextEditingController();
  Timer? _debounce;

  /// Bumped on every edit, so a check that finishes late is ignored.
  int _generation = 0;
  _AddressCheck _check = _AddressCheck.idle;
  String? _found;
  Future<void>? _pending;

  @override
  void dispose() {
    _debounce?.cancel();
    _address.dispose();
    super.dispose();
  }

  void _edited(String _) {
    _debounce?.cancel();
    _generation++;
    _pending = null;
    final empty = _address.text.trim().isEmpty;
    setState(() {
      _check = _AddressCheck.idle;
      _found = null;
    });
    if (empty) {
      return;
    }
    _debounce = Timer(_kProbeDebounce, () => _pending = _probe());
  }

  Future<void> _probe() async {
    final candidates = serverCandidates(_address.text);
    if (candidates.isEmpty) {
      setState(() => _check = _AddressCheck.invalid);
      return;
    }

    final generation = _generation;
    setState(() => _check = _AddressCheck.checking);
    final found = await widget.findServer(candidates);
    if (!mounted || generation != _generation) {
      return;
    }
    setState(() {
      _found = found;
      _check = found == null ? _AddressCheck.notFound : _AddressCheck.found;
    });
  }

  Future<void> _submit() async {
    if (_address.text.trim().isEmpty) {
      setState(() => _check = _AddressCheck.invalid);
      return;
    }

    // A second press on an address nothing answers at saves it anyway.
    final candidates = serverCandidates(_address.text);
    if (_check == _AddressCheck.notFound && candidates.isNotEmpty) {
      widget.onAdd(candidates.first);
      return;
    }

    _debounce?.cancel();
    final generation = _generation;
    await (_pending ??= _probe());
    if (!mounted || generation != _generation) {
      return;
    }
    if (_found case final String url) {
      widget.onAdd(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canRemove = widget.savedUrls.length > 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: context.l10n.back,
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: kSpaceXs),
            Expanded(
              child: Text(
                context.l10n.serverStepTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(context.l10n.savedServers, style: sectionLabelStyle(theme)),
        const SizedBox(height: kSpaceSm),
        // The card is painted, so the tiles' ink needs its own Material.
        Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final url in widget.savedUrls)
                Padding(
                  padding: const EdgeInsets.only(bottom: kRowGap),
                  child: _SavedServerTile(
                    url: url,
                    active: url == widget.activeUrl,
                    onTap: () => widget.onSelect(url),
                    onRemove: canRemove && url != widget.activeUrl
                        ? () => widget.onRemove(url)
                        : null,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(context.l10n.serverAddLabel, style: sectionLabelStyle(theme)),
        const SizedBox(height: kSpaceSm),
        TextField(
          controller: _address,
          keyboardType: TextInputType.url,
          autocorrect: false,
          textInputAction: TextInputAction.go,
          onChanged: _edited,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'https://notes.example.com',
            border: kFieldBorder,
            prefixIcon: const Icon(Icons.dns_outlined),
          ),
        ),
        const SizedBox(height: kSpaceSm),
        AnimatedSwitcher(
          duration: Motion.fast,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [...previous, ?current],
          ),
          child: _AddressStatus(
            key: ValueKey(_check),
            check: _check,
            found: _found,
            scheme: scheme,
          ),
        ),
        const SizedBox(height: kSpaceLg),
        FilledButton(
          onPressed: _check == _AddressCheck.checking ? null : _submit,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: Text(
            _check == _AddressCheck.notFound
                ? context.l10n.serverAddAnyway
                : context.l10n.serverUseThisServer,
          ),
        ),
      ],
    );
  }
}

/// One saved server: tap to sign in there.
class _SavedServerTile extends StatelessWidget {
  final String url;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const _SavedServerTile({
    required this.url,
    required this.active,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onRemove = this.onRemove;
    return ListTile(
      dense: true,
      contentPadding: kModalRowPadding,
      shape: kRoundedShape,
      selected: active,
      selectedTileColor: scheme.surfaceContainerHighest,
      leading: active
          ? Icon(Icons.check, size: _kServerCheckSize, color: scheme.primary)
          : const SizedBox(width: _kServerCheckSize),
      minLeadingWidth: _kServerCheckSize,
      title: Text(
        displayServerUrl(url),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: active ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      trailing: onRemove == null
          ? null
          : IconButton(
              tooltip: context.l10n.remove,
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: Icon(Icons.close, size: 16, color: scheme.onSurfaceVariant),
            ),
      onTap: onTap,
    );
  }
}

/// The line under the address field: a hint, or what checking it found.
class _AddressStatus extends StatelessWidget {
  final _AddressCheck check;
  final String? found;
  final ColorScheme scheme;

  const _AddressStatus({
    super.key,
    required this.check,
    required this.found,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final (Widget? icon, String text, Color color) = switch (check) {
      _AddressCheck.idle => (
        null,
        context.l10n.serverAddressHint,
        scheme.onSurfaceVariant,
      ),
      _AddressCheck.invalid => (
        Icon(Icons.error_outline, size: 16, color: scheme.error),
        context.l10n.serverUrlInvalid,
        scheme.error,
      ),
      _AddressCheck.checking => (
        const SmallSpinner(),
        context.l10n.serverChecking,
        scheme.onSurfaceVariant,
      ),
      _AddressCheck.found => (
        Icon(Icons.check_circle_outline, size: 16, color: scheme.primary),
        context.l10n.serverFound(displayServerUrl(found ?? '')),
        scheme.primary,
      ),
      _AddressCheck.notFound => (
        Icon(Icons.error_outline, size: 16, color: scheme.error),
        context.l10n.serverNoSkippy,
        scheme.error,
      ),
    };
    return Row(
      children: [
        if (icon != null) ...[
          SizedBox.square(dimension: 16, child: Center(child: icon)),
          const SizedBox(width: kSpaceInline),
        ],
        Expanded(
          child: Text(text, style: style?.copyWith(color: color)),
        ),
      ],
    );
  }
}
