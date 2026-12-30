import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../state/auth_store.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../widgets/screen_width.dart';
import '../widgets/settings/settings_pages.dart';
import '../widgets/state_cross_fade.dart';
import '../widgets/user_avatar.dart';
import 'workspace_settings_screen.dart';

export '../widgets/settings/settings_pages.dart' show SettingsPage;

/// The account's settings, as an index of [SettingsPage]s. A phone opens each
/// page on its own; a wide window keeps the index beside the open page.
///
/// ```text
///   narrow                  wide
///   ┌─────────────┐         ┌────────────┬──────────────────┐
///   │ (Me)      › │         │ Account    │ Appearance       │
///   │ Appearance› │   ──►   │▐Appearance │  THEME           │
///   │ Reminders › │         │ Reminders  │  Theme  [Auto]   │
///   └─────────────┘         └────────────┴──────────────────┘
/// ```
///
/// A page inside another ([SettingsPage.parent]) goes one step deeper in the
/// same slot, and back returns to the page that opened it.
class SettingsScreen extends StatefulWidget {
  /// The page to open on. Null shows the index on a phone, and Account beside
  /// it on a wide window.
  final SettingsPage? page;

  const SettingsScreen({super.key, this.page});

  static Route<void> route({SettingsPage? page}) =>
      MaterialPageRoute(builder: (_) => SettingsScreen(page: page));

  /// Wide enough for the index and a page side by side.
  static const double splitBreakpoint = 840;
  static const double _indexWidth = 300;
  static const double _pageMaxWidth = 640;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late SettingsPage _selected = widget.page ?? SettingsPage.account;

  @override
  Widget build(BuildContext context) {
    // Settings is a sheet of rows, not cards on a canvas, so the whole page is
    // the surface those rows are printed on.
    final background = Theme.of(context).colorScheme.surface;
    if (ScreenWidth.isAtLeast(context, SettingsScreen.splitBreakpoint)) {
      final parent = _parent;
      return PopScope(
        // Opened straight on an inner page, back returns to what opened it.
        canPop: parent == null || _selected == widget.page,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && parent != null) {
            _select(parent);
          }
        },
        child: Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            // Leaves settings; the page's own back button goes up a step.
            leading: ModalRoute.of(context)?.impliesAppBarDismissal ?? false
                ? BackButton(onPressed: () => Navigator.of(context).pop())
                : null,
            title: Text(context.l10n.settings),
          ),
          body: _split(),
        ),
      );
    }

    final page = widget.page;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(title: Text(page?.title ?? context.l10n.settings)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: SettingsScreen._pageMaxWidth,
          ),
          child: page == null
              ? _index()
              : SettingsPageBody(page: page, onOpen: _push),
        ),
      ),
    );
  }

  /// The page above the open one, or null at the top level.
  SettingsPage? get _parent => _selected.parent;

  Future<void> _select(SettingsPage page) async =>
      setState(() => _selected = page);

  Widget _index() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _AccountRow(onTap: () => _push(SettingsPage.account)),
        const Divider(height: 16),
        for (final page in SettingsPage.topLevel)
          if (page != SettingsPage.account)
            ListTile(
              leading: Icon(page.icon),
              title: Text(page.title),
              subtitle: Text(page.summary(context)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(page),
            ),
        const _WorkspaceIndex(),
      ],
    );
  }

  Future<void> _push(SettingsPage page) =>
      Navigator.of(context).push(SettingsScreen.route(page: page));

  Widget _split() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: SettingsScreen._indexWidth,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            children: [
              _WideIndex(selected: _parent ?? _selected, onOpen: _select),
              const _WorkspaceIndex(),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: StateCrossFade(
            state: _selected,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: SettingsScreen._pageMaxWidth,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: SettingsPageBody(
                    page: _selected,
                    titled: true,
                    onOpen: _select,
                    onBack: switch (_parent) {
                      null => null,
                      final parent => () => _select(parent),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The account as the index's first row: who is signed in.
class _AccountRow extends StatelessWidget {
  final VoidCallback onTap;

  const _AccountRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthStore?>()?.user;
    final scheme = Theme.of(context).colorScheme;
    final name = user?.name.trim() ?? '';
    return ListTile(
      leading: UserAvatar(
        userId: user?.id,
        version: user?.avatar,
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        fallback: name.isEmpty
            ? Icon(SettingsPage.account.icon)
            : Text(name.characters.first.toUpperCase()),
      ),
      title: Text(name.isEmpty ? SettingsPage.account.title : name),
      subtitle: Text(SettingsPage.account.summary(context)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Each workspace's own settings, listed under the account's so that every
/// setting is reachable from here.
class _WorkspaceIndex extends StatelessWidget {
  const _WorkspaceIndex();

  @override
  Widget build(BuildContext context) {
    final workspaces = context.watch<NotesStore?>()?.workspaces ?? const [];
    if (workspaces.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 16),
        SectionHeader(context.l10n.settingsWorkspaces),
        for (final workspace in workspaces)
          ListTile(
            shape: const RoundedRectangleBorder(
              borderRadius: kSmallBorderRadius,
            ),
            leading: const Icon(Icons.workspaces_outlined),
            title: Text(
              workspace.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(WorkspaceSettingsScreen.route(workspace.id)),
          ),
      ],
    );
  }
}

/// Where the wide index's selection wash sits, and how it got there.
typedef _Wash = ({double top, double height, bool slides});

/// The wide index. The open page is marked like a collection in the sidebar:
/// one wash under the rows, sliding from the old row to the new one rather
/// than a fill per row. Rows are found by key after layout.
class _WideIndex extends StatefulWidget {
  final SettingsPage selected;
  final ValueChanged<SettingsPage> onOpen;

  const _WideIndex({required this.selected, required this.onOpen});

  @override
  State<_WideIndex> createState() => _WideIndexState();
}

class _WideIndexState extends State<_WideIndex> {
  final _stackKey = GlobalKey();
  final _rowKeys = {
    for (final page in SettingsPage.topLevel) page: GlobalKey(),
  };
  _Wash? _wash;

  /// After this frame's layout, puts the wash under the selected row.
  void _placeWash() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      final stack = _stackKey.currentContext?.findRenderObject();
      final row = _rowKeys[widget.selected]?.currentContext?.findRenderObject();
      if (stack is! RenderBox || row is! RenderBox || !row.attached) {
        return;
      }

      final top = row.localToGlobal(Offset.zero, ancestor: stack).dy;
      final height = row.size.height;
      final was = _wash;
      if (was != null && was.top == top && was.height == height) {
        return;
      }
      // Slide from where it was; the first placement lands.
      setState(() => _wash = (top: top, height: height, slides: was != null));
    });
  }

  @override
  Widget build(BuildContext context) {
    _placeWash();
    final wash = _wash;
    return Stack(
      key: _stackKey,
      children: [
        if (wash != null) _SlidingWash(wash: wash),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final page in SettingsPage.topLevel)
              _IndexRow(
                rowKey: _rowKeys[page]!,
                page: page,
                selected: page == widget.selected,
                onTap: () => widget.onOpen(page),
              ),
          ],
        ),
      ],
    );
  }
}

/// The wide index's selection, as the sidebar's `_SlidingHighlight` draws it.
class _SlidingWash extends StatelessWidget {
  final _Wash wash;

  const _SlidingWash({required this.wash});

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return AnimatedPositioned(
      duration: wash.slides && !reduced ? Motion.base : Duration.zero,
      curve: Motion.emphasized,
      left: 0,
      right: 0,
      top: wash.top,
      height: wash.height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: kSmallBorderRadius,
          ),
        ),
      ),
    );
  }
}

/// A page in the wide index. Its key finds it for the wash; the selection is
/// drawn under it, not by it.
class _IndexRow extends StatelessWidget {
  final GlobalKey rowKey;
  final SettingsPage page;
  final bool selected;
  final VoidCallback onTap;

  const _IndexRow({
    required this.rowKey,
    required this.page,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Its own transparent Material, so hover ink paints over the wash.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kRowGap),
      child: Material(
        key: rowKey,
        type: MaterialType.transparency,
        // No summary: the page itself is open beside the index.
        child: ListTile(
          shape: const RoundedRectangleBorder(borderRadius: kSmallBorderRadius),
          selected: selected,
          selectedColor: scheme.onSecondaryContainer,
          leading: Icon(page.icon),
          title: Text(
            page.title,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
