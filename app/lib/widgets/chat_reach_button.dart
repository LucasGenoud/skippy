import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/chat_reach.dart';
import '../theme.dart';
import '../util/motion.dart';

/// Says which notes the next chat question is answered from, and changes it.
/// It sits on the message field, so the answer's source is in view while
/// asking.
class ChatReachButton extends StatelessWidget {
  final ChatReach reach;
  final ChatPlaces places;

  /// Where new notes go matters only while the chat may write them.
  final bool readOnly;
  final ValueChanged<ChatReach> onChanged;

  const ChatReachButton({
    super.key,
    required this.reach,
    required this.places,
    required this.readOnly,
    required this.onChanged,
  });

  static const double _menuWidth = 300;

  static IconData _icon(ChatReach reach) => switch (reach) {
    ChatReach.collection => Icons.folder_outlined,
    ChatReach.workspace => Icons.layers_outlined,
    ChatReach.all => Icons.language_outlined,
  };

  String _hint(BuildContext context, ChatReach reach) => switch (reach) {
    ChatReach.collection => context.l10n.chatThisCollection,
    ChatReach.workspace => context.l10n.chatThisWorkspace,
    ChatReach.all => [
      context.l10n.chatAllWorkspacesHint,
      if (places.closedToChat.isNotEmpty)
        context.l10n.chatNotRead(places.closedToChat.join(', ')),
    ].join('\n'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.colorScheme.onSurfaceVariant;
    final small = theme.textTheme.bodySmall?.copyWith(color: quiet);
    return PopupMenuButton<ChatReach>(
      key: const Key('chat-reach'),
      tooltip: context.l10n.chatReadsHint,
      popUpAnimationStyle: Motion.menuFor(context),
      borderRadius: kBorderRadius,
      constraints: const BoxConstraints.tightFor(width: _menuWidth),
      initialValue: reach,
      onSelected: onChanged,
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(context.l10n.chatReadsTitle, style: small),
        ),
        for (final option in places.reaches)
          PopupMenuItem(
            value: option,
            child: _ReachRow(
              icon: _icon(option),
              name: places.nameOf(option),
              hint: _hint(context, option),
              selected: option == reach,
            ),
          ),
        if (!readOnly) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            enabled: false,
            height: 32,
            child: Text(
              context.l10n.chatNewNotesIn(places.newNotesIn(reach)),
              style: small,
            ),
          ),
        ],
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpaceSm,
          vertical: kSpaceInline,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: Motion.fast,
              switchInCurve: Motion.swapIn,
              switchOutCurve: Motion.swapOut,
              child: Icon(
                _icon(reach),
                key: ValueKey(reach),
                size: 16,
                color: quiet,
              ),
            ),
            const SizedBox(width: kSpaceInline),
            Flexible(
              child: Text(
                context.l10n.chatReads(places.nameOf(reach)),
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(color: quiet),
              ),
            ),
            const SizedBox(width: kSpaceHair),
            Icon(Icons.expand_more, size: 16, color: quiet),
          ],
        ),
      ),
    );
  }
}

class _ReachRow extends StatelessWidget {
  final IconData icon;
  final String name;
  final String hint;
  final bool selected;

  const _ReachRow({
    required this.icon,
    required this.name,
    required this.hint,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpaceSm),
      child: Row(
        children: [
          Icon(icon, size: kCompactIconSize, color: quiet),
          const SizedBox(width: kSpaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: kSpaceLineGap),
                Text(
                  hint,
                  style: theme.textTheme.bodySmall?.copyWith(color: quiet),
                ),
              ],
            ),
          ),
          const SizedBox(width: kSpaceSm),
          SizedBox(
            width: kCompactIconSize,
            child: selected
                ? Icon(
                    Icons.check,
                    size: kCompactIconSize,
                    color: theme.colorScheme.primary,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
