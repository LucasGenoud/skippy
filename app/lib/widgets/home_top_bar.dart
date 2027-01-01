import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/workspace.dart' show AiFeature, WorkspaceAi;
import '../screens/chat_screen.dart';
import '../screens/settings_screen.dart';
import '../state/auth_store.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'animated_presence.dart';
import 'app_icon_button.dart';
import 'app_logo.dart';
import 'conflict_dialog.dart';
import 'menu_label.dart';
import 'roll_switcher.dart';
import 'screen_width.dart';
import 'small_spinner.dart';
import 'user_avatar.dart';

part 'home_top_bar_account.dart';
part 'home_top_bar_sort.dart';

/// The top bar displays the active setting, matching Settings → Appearance.
/// Tapping still cycles to the next choice.
({IconData icon, String label}) _currentThemeAction(ThemeMode current) =>
    switch (current) {
      ThemeMode.system => (
        icon: Icons.brightness_auto_outlined,
        label: L10n.current.settingsThemeAuto,
      ),
      ThemeMode.light => (
        icon: Icons.light_mode_outlined,
        label: L10n.current.settingsThemeLight,
      ),
      ThemeMode.dark => (
        icon: Icons.dark_mode_outlined,
        label: L10n.current.settingsThemeDark,
      ),
    };

enum _SelectionAction {
  stage,
  collection,
  workspace,
  assign,
  label,
  share,
  copy,
  color,
  pin,
}

/// What the selection bar shows and does: how many notes are picked, and what
/// the open view lets you do to them. The home screen owns the selection and
/// builds one of these while it lasts.
/// Runs a selection action; [anchor] is the control that asked, on screen, for
/// a picker to hang from. Null from the phone's top bar menu.
typedef AnchoredAction = void Function(Rect? anchor);

class SelectionActions {
  final int count;

  /// How many notes are in view, the most select-all can take in.
  final int total;
  final bool allSelected;

  /// Whether the pin control pins (some are unpinned) or unpins (all are).
  final bool pinSelected;

  /// Whether the archive control archives or, inside the archive, unarchives.
  final bool archiveSelected;
  final bool canArchive;
  final bool canRestore;
  final bool canTrash;

  /// Bulk-file the selection into a board column. Only offered on the board,
  /// where columns are the thing on screen.
  final bool canShare;
  final bool canMoveToStage;

  /// Refile the selection in another collection, or workspace. Neither is
  /// offered in the trash; a workspace needs a second one to go to.
  final bool canMoveToCollection;
  final bool canMoveToWorkspace;

  /// Someone other than the user can open every selected note.
  final bool canAssign;
  final VoidCallback onCancel;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onArchive;
  final VoidCallback onRestore;
  final VoidCallback onTrash;
  final AnchoredAction onAddLabel;
  final AnchoredAction onMoveToStage;
  final AnchoredAction onMoveToCollection;
  final AnchoredAction onMoveToWorkspace;
  final AnchoredAction onAssign;
  final AnchoredAction onSetColor;
  final VoidCallback onPin;
  final AnchoredAction onShare;

  /// Puts every selected note on the clipboard as plain text.
  final VoidCallback onCopy;

  const SelectionActions({
    required this.count,
    required this.total,
    required this.allSelected,
    required this.pinSelected,
    required this.archiveSelected,
    required this.canArchive,
    required this.canRestore,
    required this.canTrash,
    required this.canShare,
    required this.canMoveToStage,
    required this.canMoveToCollection,
    required this.canMoveToWorkspace,
    required this.canAssign,
    required this.onCancel,
    required this.onToggleSelectAll,
    required this.onArchive,
    required this.onRestore,
    required this.onTrash,
    required this.onAddLabel,
    required this.onMoveToStage,
    required this.onMoveToCollection,
    required this.onMoveToWorkspace,
    required this.onAssign,
    required this.onSetColor,
    required this.onPin,
    required this.onShare,
    required this.onCopy,
  });
}

/// The home screen's top bar: menu + branding, the search pill (with clear
/// and semantic-search controls), and the quick-settings icons + avatar menu.
/// Below 650px it collapses into a single search pill.
class HomeTopBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool semantic;
  final bool semanticAvailable;
  final bool semanticBusy;
  final ValueChanged<String> onQuery;
  final VoidCallback onToggleSemantic;

  /// Opens the filter cheat sheet. It is the only place the `label:`/`is:`
  /// vocabulary is advertised, so the button sits in the pill itself.
  final VoidCallback onOpenFilters;

  /// Publishes the open view as a public link, or null when the current view
  /// is not something that can be published (trash, archive, reminders, a
  /// smart view, or a workspace this user does not own).
  final VoidCallback? onShareView;

  /// Whether the open view has an order to choose.
  final bool sortable;
  final VoidCallback onToggleSidebar;

  /// The selection bar's contents while notes are selected; null while
  /// browsing.
  final SelectionActions? selection;

  /// What is open: the collection, label, or library view. The wide bar leads
  /// with it, the way a document window names its document.
  final String title;

  const HomeTopBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.semantic,
    required this.semanticAvailable,
    required this.semanticBusy,
    required this.onQuery,
    required this.onToggleSemantic,
    required this.onOpenFilters,
    required this.onShareView,
    required this.sortable,
    required this.onToggleSidebar,
    required this.selection,
    required this.title,
  });

  /// The bar's own height, and the search pill inside it.
  static const double barHeight = 60;
  static const double _pillHeight = 36;

  /// A button's hover shape inside the desktop pill, and the gap that leaves
  /// around it: (36 - 28) / 2.
  static const double _pillButtonSize = 28;
  static const double _pillButtonInset = (_pillHeight - _pillButtonSize) / 2;

  /// The wide bar's search field: room for a query and several filter terms.
  static const double _searchWidth = 560;

  /// Notes chat needs the open workspace to be searched by meaning, and to
  /// allow chat with a provider from its owner.
  static bool _chatAvailable(BuildContext context) {
    final ai = context.select<NotesStore, WorkspaceAi>(
      (s) => s.aiIn(s.activeWorkspaceId),
    );
    return ai.allows(AiFeature.chat) &&
        context.select<SettingsStore, bool>((s) => s.searchReadyIn(ai));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // The bar keeps its height, so its text stops growing where a line would
    // no longer fit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: _modeSwitcher(context, scheme),
    );
  }

  static const double _maxTextScale = 1.6;

  /// Share of [Motion.base] the browsing bar waits for the selection bar to
  /// leave, which takes [Motion.fast].
  static const double _browsingDelay = 0.625;

  /// One switcher drives selection mode both ways: the selection bar's
  /// actions drop in on entry and lift back out on exit, and the browsing
  /// bar fades in once they have left.
  Widget _modeSwitcher(BuildContext context, ColorScheme scheme) {
    final reduced = Motion.reduced(context);
    // May overlap: each side times its own controls below.
    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : Motion.base,
      reverseDuration: reduced ? Duration.zero : Motion.fast,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.passthrough, children: [...previous, ?current]),
      transitionBuilder: (child, animation) {
        if (child.key == _selectingKey) {
          return _BarTransition(animation: animation, child: child);
        }
        return FadeTransition(
          opacity: animation.drive(
            CurveTween(
              curve: const Interval(_browsingDelay, 1, curve: Motion.standard),
            ),
          ),
          child: child,
        );
      },
      child: switch (selection) {
        final selection? => KeyedSubtree(
          key: _selectingKey,
          child: _selectionBar(context, scheme, selection),
        ),
        null => KeyedSubtree(
          key: _browsingKey,
          // Its own context, below the capped text size.
          child: Builder(builder: _browsingBar),
        ),
      },
    );
  }

  /// Whether the bar names the open view. A destination's own header leaves
  /// its title out where this holds, so the name is never shown twice.
  static bool showsTitle(BuildContext context) =>
      ScreenWidth.isAtLeast(context, _wideBarMinWidth);

  /// The brand mark beside the view's name on the wide bar.
  static const double _logoSize = 28;

  /// Below this the bar collapses into a single search pill.
  static const double _wideBarMinWidth = 650;

  /// Gap between the phone pill's edge and the buttons at its ends, the same
  /// as above and below them: (50px pill - 40px button pad) / 2.
  static const double _narrowPillInset = 5;

  /// Pads the 18px search spinner to the width of the toggle it replaces.
  static const double _busyInset = 14;

  static const _selectingKey = ValueKey('selecting');
  static const _browsingKey = ValueKey('browsing');

  Widget _browsingBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsStore>();
    final themeAction = _currentThemeAction(settings.themeMode);
    final isNarrow = !showsTitle(context);
    if (isNarrow) return _narrowBar(context, scheme);

    return Container(
      height: barHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: scheme.surface,
      child: Row(
        children: [
          AppIconButton(
            icon: const Icon(Icons.menu),
            tooltip: context.l10n.mainMenu,
            onPressed: onToggleSidebar,
          ),
          const SizedBox(width: kSpaceSm),
          const AppLogo(size: _logoSize),
          const SizedBox(width: kSpaceMd),
          // The view's name rolls as you move between views: the old one
          // slides up and out, the new one up and in from below.
          Expanded(
            child: RollingText(
              label: title,
              alignment: Alignment.centerLeft,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(width: kSpaceLg),
          // Twice the title's share, so the field grows with the window. The
          // slot takes its whole share even once the field stops growing, so
          // the actions after it stay at the end of the bar.
          Expanded(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _searchWidth),
                child: _searchWithChat(
                  context,
                  scheme,
                  child: _SearchPill(
                    focusNode: focusNode,
                    height: _pillHeight,
                    // The pill's buttons hover smaller than a toolbar's, keeping
                    // their shape off its edges.
                    child: IconButtonTheme(
                      data: IconButtonThemeData(
                        style: IconButton.styleFrom(
                          fixedSize: const Size.square(_pillButtonSize),
                          minimumSize: const Size.square(_pillButtonSize),
                          padding: EdgeInsets.zero,
                        ).merge(IconButtonTheme.of(context).style),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: kSpaceMd),
                          Icon(
                            Icons.search,
                            color: scheme.onSurfaceVariant,
                            size: 18,
                          ),
                          const SizedBox(width: kSpaceSm),
                          Expanded(
                            child: TextField(
                              controller: controller,
                              focusNode: focusNode,
                              onChanged: onQuery,
                              textInputAction: TextInputAction.search,
                              style: Theme.of(context).textTheme.bodyMedium,
                              decoration: InputDecoration(
                                hintText: context.l10n.settingsSearch,
                                hintStyle: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                                border: InputBorder.none,
                                isCollapsed: true,
                              ),
                            ),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: controller,
                            builder: (context, value, _) => _fadeScale(
                              child: value.text.isEmpty
                                  ? const SizedBox.shrink()
                                  : AppIconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      tooltip: context.l10n.clearSearch,
                                      onPressed: () {
                                        controller.clear();
                                        onQuery('');
                                      },
                                    ),
                            ),
                          ),
                          _filtersControl(),
                          if (semanticAvailable) _semanticControl(scheme),
                          const SizedBox(width: _pillButtonInset),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: kSpaceSm),
          // Quick settings and the avatar menu.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Comes and goes with the view, so it grows in and out rather
              // than shoving the row.
              AnimatedPresence(
                axis: Axis.horizontal,
                layout: (children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: [
                  if (onShareView != null)
                    AppIconButton(
                      key: const ValueKey('share-view'),
                      icon: const Icon(Icons.ios_share),
                      tooltip: context.l10n.shareThisView,
                      onPressed: onShareView,
                    ),
                ],
              ),
              if (sortable) const _SortButton(),
              AppIconButton(
                // The sun/moon rotates in as the theme flips, a nod to the
                // day/night metaphor without slowing the switch down.
                icon: AnimatedSwitcher(
                  duration: Motion.base,
                  switchInCurve: Motion.swapIn,
                  switchOutCurve: Motion.swapOut,
                  transitionBuilder: (child, animation) => RotationTransition(
                    turns: Tween<double>(
                      begin: 0.85,
                      end: 1,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    themeAction.icon,
                    key: ValueKey(settings.themeMode),
                  ),
                ),
                tooltip: context.l10n.themeTapToChange(themeAction.label),
                onPressed: settings.cycleThemeMode,
              ),
              AppIconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: context.l10n.settings,
                onPressed: () =>
                    Navigator.of(context).push(SettingsScreen.route()),
              ),
              const SizedBox(width: kSpaceInline),
              _UserAvatarMenu(onShareView: onShareView, sortable: sortable),
              const SizedBox(width: kSpaceXs),
            ],
          ),
        ],
      ),
    );
  }

  /// [child] with notes chat right beside it: one finds a note, the other
  /// answers from them. The button wears the pill's own fill and height, so
  /// the two read as a pair.
  Widget _searchWithChat(
    BuildContext context,
    ColorScheme scheme, {
    required Widget child,
  }) => Row(
    children: [
      Expanded(child: child),
      AnimatedPresence(
        axis: Axis.horizontal,
        layout: (children) =>
            Row(mainAxisSize: MainAxisSize.min, children: children),
        children: [
          if (_chatAvailable(context))
            Padding(
              key: const ValueKey('chat'),
              padding: const EdgeInsetsDirectional.only(start: kSpaceInline),
              child: IconButton(
                icon: const Icon(Icons.forum_outlined, size: 20),
                tooltip: context.l10n.chatTitle,
                style: IconButton.styleFrom(
                  backgroundColor: scheme.surfaceContainerHigh,
                  fixedSize: const Size.square(_pillHeight),
                  minimumSize: const Size.square(_pillHeight),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => ChatScreen.open(context),
              ),
            ),
        ],
      ),
    ],
  );

  /// The in-pill filter control: opens the cheat sheet of search operators.
  Widget _filtersControl() => AppIconButton(
    icon: const Icon(Icons.tune, size: 20),
    tooltip: L10n.current.searchFilters,
    onPressed: onOpenFilters,
  );

  /// The in-pill semantic-search control: a spinner while a search is in
  /// flight, otherwise the ✨ toggle. The two cross-fade instead of popping.
  Widget _semanticControl(ColorScheme scheme) {
    return _fadeScale(
      child: semanticBusy
          ? const Padding(
              key: ValueKey('busy'),
              padding: EdgeInsets.symmetric(horizontal: _busyInset),
              child: SmallSpinner(),
            )
          : AppIconButton(
              key: const ValueKey('toggle'),
              icon: Icon(
                Icons.auto_awesome,
                size: 20,
                color: semantic ? scheme.primary : null,
              ),
              tooltip: semantic
                  ? L10n.current.semanticOn
                  : L10n.current.searchByMeaning,
              onPressed: onToggleSemantic,
            ),
    );
  }

  /// Phone layout: the whole bar is a single search pill. The
  /// drawer button, search field, and the few icons that matter on a phone
  /// (chat, layout, avatar) live inside it; while typing they give way to
  /// clear + semantic-search. Sort/theme/settings tuck into the avatar menu,
  /// and branding lives in the drawer.
  /// Fills the pill's height around one line of text, so the whole pill takes
  /// the tap.
  static double _narrowFieldPadding(BuildContext context) {
    const pillBorder = 1;
    const inside = barHeight - 2 * (_narrowPillInset + pillBorder);
    final style = Theme.of(context).textTheme.bodyLarge!;
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        (style.height ?? 1);
    return math.max(0, (inside - line) / 2);
  }

  Widget _narrowBar(BuildContext context, ColorScheme scheme) {
    final chatAvailable = _chatAvailable(context);

    return Container(
      height: barHeight,
      // Tighter than the desktop bar's inset on purpose: the pill here holds
      // real buttons, and this leaves them their full 48px touch target.
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceMd,
        vertical: _narrowPillInset,
      ),
      color: scheme.surface,
      child: _SearchPill(
        focusNode: focusNode,
        child: Row(
          children: [
            const SizedBox(width: _narrowPillInset),
            AppIconButton(
              icon: const Icon(Icons.menu),
              tooltip: context.l10n.mainMenu,
              onPressed: onToggleSidebar,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onQuery,
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: context.l10n.searchYourNotes,
                  hintMaxLines: 1,
                  hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    vertical: _narrowFieldPadding(context),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([controller, focusNode]),
              builder: (context, _) {
                final searching = controller.text.isNotEmpty;
                // Once the field is focused (or already holds a query), the
                // pill is in "search mode": show only the clear + semantic
                // controls, not the chat/layout/avatar shortcuts. The two
                // control sets cross-fade rather than hard-swapping.
                final Widget controls;
                if (focusNode.hasFocus || searching) {
                  controls = Row(
                    key: const ValueKey('search-mode'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (searching)
                        AppIconButton(
                          icon: const Icon(Icons.close, size: 20),
                          tooltip: context.l10n.clearSearch,
                          onPressed: () {
                            controller.clear();
                            onQuery('');
                          },
                        ),
                      _filtersControl(),
                      if (semanticAvailable) _semanticControl(scheme),
                      const SizedBox(width: _narrowPillInset),
                    ],
                  );
                } else {
                  controls = Row(
                    key: const ValueKey('idle-mode'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (chatAvailable)
                        AppIconButton(
                          icon: const Icon(Icons.forum_outlined),
                          tooltip: context.l10n.chatTitle,
                          onPressed: () => ChatScreen.open(context),
                        ),
                      _UserAvatarMenu(
                        onShareView: onShareView,
                        sortable: sortable,
                      ),
                      const SizedBox(width: _narrowPillInset),
                    ],
                  );
                }
                return _swapControls(child: controls);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectionBar(
    BuildContext context,
    ColorScheme scheme,
    SelectionActions selection,
  ) {
    final selectionLabel = selection.count == 0
        ? context.l10n.selectNotes
        : context.l10n.selectedCount(selection.count);
    final controls = <Widget>[
      AppIconButton(
        icon: _fadeScale(
          child: Icon(
            selection.allSelected ? Icons.deselect_outlined : Icons.select_all,
            key: ValueKey(selection.allSelected),
          ),
        ),
        tooltip: selection.allSelected
            ? context.l10n.deselectAll
            : context.l10n.selectAll,
        onPressed: selection.onToggleSelectAll,
      ),
      PopupMenuButton<_SelectionAction>(
        popUpAnimationStyle: Motion.menuFor(context),
        enabled: selection.count > 0,
        tooltip: context.l10n.moreSelectionActions,
        onSelected: (action) async {
          if (action != _SelectionAction.pin &&
              action != _SelectionAction.copy) {
            await Motion.waitForMenuDismissal(context);
            if (!context.mounted) return;
          }
          switch (action) {
            case _SelectionAction.label:
              selection.onAddLabel(null);
            case _SelectionAction.stage:
              selection.onMoveToStage(null);
            case _SelectionAction.collection:
              selection.onMoveToCollection(null);
            case _SelectionAction.workspace:
              selection.onMoveToWorkspace(null);
            case _SelectionAction.assign:
              selection.onAssign(null);
            case _SelectionAction.share:
              selection.onShare(null);
            case _SelectionAction.copy:
              selection.onCopy();
            case _SelectionAction.color:
              selection.onSetColor(null);
            case _SelectionAction.pin:
              selection.onPin();
          }
        },
        itemBuilder: (context) => [
          if (selection.canMoveToStage)
            PopupMenuItem(
              value: _SelectionAction.stage,
              child: MenuRow(
                icon: Icons.view_kanban_outlined,
                label: context.l10n.moveToColumn,
              ),
            ),
          if (selection.canMoveToCollection)
            PopupMenuItem(
              value: _SelectionAction.collection,
              child: MenuRow(
                icon: Icons.folder_outlined,
                label: context.l10n.moveToCollection,
              ),
            ),
          if (selection.canMoveToWorkspace)
            PopupMenuItem(
              value: _SelectionAction.workspace,
              child: MenuRow(
                icon: Icons.drive_file_move_outlined,
                label: context.l10n.moveToWorkspace,
              ),
            ),
          PopupMenuItem(
            value: _SelectionAction.label,
            child: MenuRow(
              icon: Icons.label_outline,
              label: context.l10n.addLabel,
            ),
          ),
          if (selection.canAssign)
            PopupMenuItem(
              value: _SelectionAction.assign,
              child: MenuRow(
                icon: Icons.account_circle_outlined,
                label: context.l10n.assign,
              ),
            ),
          if (selection.canShare)
            PopupMenuItem(
              value: _SelectionAction.share,
              child: MenuRow(
                icon: Icons.person_add_alt_outlined,
                label: context.l10n.share,
              ),
            ),
          PopupMenuItem(
            value: _SelectionAction.copy,
            child: MenuRow(
              icon: Icons.content_copy_outlined,
              label: context.l10n.copyToClipboard,
            ),
          ),
          PopupMenuItem(
            value: _SelectionAction.color,
            child: MenuRow(
              icon: Icons.palette_outlined,
              label: context.l10n.changeColor,
            ),
          ),
          PopupMenuItem(
            value: _SelectionAction.pin,
            child: MenuRow(
              icon: selection.pinSelected
                  ? Icons.push_pin_outlined
                  : Icons.push_pin,
              label: selection.pinSelected
                  ? context.l10n.pinNotes
                  : context.l10n.unpinNotes,
            ),
          ),
        ],
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Center(child: Icon(Icons.more_vert)),
        ),
      ),
      if (selection.canArchive)
        AppIconButton(
          icon: _fadeScale(
            child: Icon(
              selection.archiveSelected
                  ? Icons.archive_outlined
                  : Icons.unarchive_outlined,
              key: ValueKey(selection.archiveSelected),
            ),
          ),
          tooltip: selection.archiveSelected
              ? context.l10n.archiveSelected
              : context.l10n.unarchiveSelected,
          onPressed: selection.count == 0 ? null : selection.onArchive,
        ),
      if (selection.canRestore)
        AppIconButton(
          icon: const Icon(Icons.restore_outlined),
          tooltip: context.l10n.restoreSelected,
          onPressed: selection.count == 0 ? null : selection.onRestore,
        ),
      if (selection.canTrash)
        AppIconButton(
          icon: Icon(Icons.delete_outline, color: scheme.error),
          tooltip: context.l10n.trashSelected,
          onPressed: selection.count == 0 ? null : selection.onTrash,
        ),
    ];
    return _SelectionBar(
      label: selectionLabel,
      onCancel: selection.onCancel,
      actions: controls,
    );
  }
}

/// Hands the selection bar its switcher animation, so the same controller
/// plays its entrance forward and its exit in reverse.
class _BarTransition extends InheritedWidget {
  final Animation<double> animation;

  const _BarTransition({required this.animation, required super.child});

  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BarTransition>()?.animation ??
      kAlwaysCompleteAnimation;

  @override
  bool updateShouldNotify(_BarTransition old) => old.animation != animation;
}

/// The bar in selection mode. Swapping the whole bar at once read as a
/// flicker, so the actions drop in from above, staggered left to right, and
/// leave the same way in reverse, right to left, when the selection ends. The
/// entrance runs once per stint in selection mode: picking further notes only
/// re-enables the icons already on screen.
class _SelectionBar extends StatelessWidget {
  final String label;
  final VoidCallback onCancel;
  final List<Widget> actions;

  const _SelectionBar({
    required this.label,
    required this.onCancel,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enter = _BarTransition.of(context);

    // The cancel button leads, then each action a beat later; the last one
    // still lands within Motion.base.
    final count = actions.length + 1;
    Widget dropIn(int index, Widget child) {
      final step = count <= 1 ? 0.0 : 0.5 / (count - 1);
      final start = step * index;
      final animation = enter.drive(
        CurveTween(
          curve: Interval(start, start + 0.5, curve: Motion.emphasized),
        ),
      );
      return SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, -0.75), end: Offset.zero),
        ),
        child: FadeTransition(opacity: animation, child: child),
      );
    }

    return Container(
      height: HomeTopBar.barHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: scheme.surface,
      child: Row(
        children: [
          dropIn(
            0,
            AppIconButton(
              icon: const Icon(Icons.close),
              tooltip: context.l10n.cancelSelection,
              onPressed: onCancel,
            ),
          ),
          Expanded(
            // The count changes as you pick notes, so it fades rather than
            // dropping, it's the one thing here that isn't a new control.
            child: FadeTransition(
              opacity: enter.drive(CurveTween(curve: Motion.standard)),
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          for (final (i, action) in actions.indexed) dropIn(i + 1, action),
        ],
      ),
    );
  }
}

/// Fade + scale between two states of a small control; the standard
/// transition for icons that appear, disappear, or swap inside the bar.
Widget _fadeScale({required Widget child}) {
  return AnimatedSwitcher(
    duration: Motion.fast,
    switchInCurve: Motion.swapIn,
    switchOutCurve: Motion.swapOut,
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(scale: animation, child: child),
    ),
    child: child,
  );
}

/// Fades one row of controls into another of a different width. Both rows stay
/// put against the end of the bar: centred, the narrower one would sit off its
/// place and jump once the other left. They share the same spots, so one is
/// gone before the other shows (see [Motion.swapOut]).
Widget _swapControls({required Widget child}) {
  return AnimatedSwitcher(
    duration: Motion.base,
    switchInCurve: Motion.swapIn,
    switchOutCurve: Motion.swapOut,
    layoutBuilder: (current, previous) => Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [...previous, ?current],
    ),
    child: child,
  );
}

/// The search pill's chrome. At rest it sits flush in the bar; when the field
/// gains focus it lifts, surface fill plus a soft shadow, so the active
/// search state is unmistakable.
class _SearchPill extends StatelessWidget {
  final FocusNode focusNode;
  final double? height;
  final Widget child;
  const _SearchPill({
    required this.focusNode,
    this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, child) {
        final focused = focusNode.hasFocus;
        return AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.standard,
          height: height,
          decoration: BoxDecoration(
            // In light mode the lifted pill goes white-on-white with the bar,
            // so the shadow does the separating; dark mode lifts by lightness.
            color: focused
                ? (light ? scheme.surface : scheme.surfaceContainerHighest)
                : scheme.surfaceContainerHigh,
            borderRadius: kBorderRadius,
            border: Border.all(
              color: focused ? scheme.outlineVariant : Colors.transparent,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: focused ? 0.10 : 0),
                blurRadius: focused ? 10 : 0,
                offset: Offset(0, focused ? 2 : 0),
              ),
            ],
          ),
          child: child,
        );
      },
      child: child,
    );
  }
}
