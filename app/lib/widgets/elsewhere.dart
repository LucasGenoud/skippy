import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/collection.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/label_style.dart';
import '../util/motion.dart';

// A search looks in the open collection first. These say what it found in the
// others: a heading per collection under the grid, or one line over a board or
// a calendar.

/// Names the collection its matches are in, and opens it.
class ElsewhereHeading extends StatelessWidget {
  final NoteCollection collection;
  final VoidCallback onTap;

  const ElsewhereHeading({
    super.key,
    required this.collection,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: kBorderRadius,
        child: Padding(
          padding: const EdgeInsets.all(kSpaceSm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                collection.icon == null
                    ? Icons.folder_outlined
                    : labelIconFor(collection.icon),
                size: kCompactIconSize,
                color: PaletteEntry.hexToColor(collection.color) ?? muted,
              ),
              const SizedBox(width: kSpaceInline),
              Flexible(
                child: Text(
                  collection.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: kSpaceXs),
              Icon(Icons.chevron_right, size: kCompactIconSize, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// "3 matches in other collections", with a way to see them. Folds away at
/// zero.
class ElsewhereBar extends StatelessWidget {
  final int count;
  final VoidCallback onShow;

  const ElsewhereBar({super.key, required this.count, required this.onShow});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.emphasized,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Motion.fast,
        child: count == 0
            ? const SizedBox(key: ValueKey('none'), width: double.infinity)
            : _bar(context),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('bar'),
      margin: const EdgeInsets.fromLTRB(kSpaceLg, kSpaceSm, kSpaceLg, 0),
      padding: const EdgeInsets.fromLTRB(
        kSpaceMd,
        kSpaceXs,
        kSpaceXs,
        kSpaceXs,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(kCardRadius),
        border: Border.all(color: hairlineColor(scheme)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search,
            size: kCompactIconSize,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: Text(
              context.l10n.matchesElsewhere(count),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          TextButton(onPressed: onShow, child: Text(context.l10n.showMatches)),
        ],
      ),
    );
  }
}
