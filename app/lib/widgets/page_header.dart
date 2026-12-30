import 'package:flutter/material.dart';

import '../theme.dart';
import 'roll_switcher.dart';

/// The title block a destination opens with: Reminders, Archive, Trash.
///
/// ```text
///   Title                                  [trailing]
///   subtitle
/// ```
///
/// Callers place it on the same edge as the cards below; the title is inset a
/// touch from that edge, the same inset as a section label, and [trailing]
/// sits flush with it.
class PageHeader extends StatelessWidget {
  /// Null where the top bar already names the destination: the block then
  /// keeps only its subtitle and [trailing].
  final String? title;

  /// One quiet line under the title. Rolls when it changes.
  final String? subtitle;

  /// Which way [subtitle] rolls: down where the page went back in time.
  final RollDirection subtitleRoll;
  final Widget? trailing;

  /// Before the title: a back button, on a page inside another.
  final Widget? leading;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleRoll = RollDirection.up,
    this.trailing,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = this.title;
    final subtitle = this.subtitle;
    final leading = this.leading;
    return Padding(
      // A button brings its own inset, which puts its icon on the title's edge.
      padding: EdgeInsetsDirectional.fromSTEB(
        leading == null ? kSpaceSm : 0,
        kSpaceLg,
        0,
        kSpaceXs,
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading, const SizedBox(width: kSpaceXs)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title, style: theme.textTheme.headlineSmall),
                if (subtitle != null) ...[
                  if (title != null) const SizedBox(height: kSpaceLineGap),
                  RollingText(
                    label: subtitle,
                    direction: subtitleRoll,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
