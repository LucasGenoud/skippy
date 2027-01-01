import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/text_color.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'state_cross_fade.dart';

/// How wide the formatting tray is drawn.
enum MarkdownToolbarSpan {
  /// Across the whole width it is given, the buttons sharing it: the floating
  /// editor, a phone.
  fill,

  /// Hugging its buttons, centred: the editor filling a wide window, where a
  /// window-wide band would read as a second bottom bar.
  hug,

  /// Hugging its buttons at the start, under the quick-add composer.
  start,
}

/// Formatting accessory bar for markdown notes: each button inserts the
/// matching markdown around the current selection (or at the caret), so
/// headings, bold, lists and links are one tap away instead of remembering
/// the syntax. Operates directly on the editor's [controller], so the change
/// flows through the note's normal autosave/undo path.
class MarkdownToolbar extends StatefulWidget {
  final TextEditingController controller;

  /// Refocused after a button runs so typing continues in the field.
  final FocusNode? focusNode;

  final MarkdownToolbarSpan span;

  const MarkdownToolbar({
    super.key,
    required this.controller,
    this.focusNode,
    this.span = MarkdownToolbarSpan.start,
  });

  @override
  State<MarkdownToolbar> createState() => _MarkdownToolbarState();
}

class _MarkdownToolbarState extends State<MarkdownToolbar> {
  /// A button's hover shape, inside the tray. It widens to share a tray that
  /// has room to spare.
  static const double _buttonSize = 36;

  /// How narrow a button may get when that lets the whole row fit.
  static const double _tightButtonWidth = 32;

  /// Space between the tray's edge and the buttons' hover shapes.
  static const double _inset = kSpaceXs;

  static const double _dividerHeight = 16;
  static const double _dividerWidth = 1 + 2 * kSpaceXs;

  /// The colour strip laid over the buttons, when one is open.
  TintTarget? _picking;

  TextEditingController get controller => widget.controller;
  FocusNode? get focusNode => widget.focusNode;

  ({int start, int end}) _range() {
    final sel = controller.selection;
    final len = controller.text.length;
    if (!sel.isValid) return (start: len, end: len);
    return (start: sel.start, end: sel.end);
  }

  /// Wrap the selection in [left]/[right]; with no selection, drop the markers
  /// in and park the caret between them.
  void _wrap(String left, String right) {
    final text = controller.text;
    final (:start, :end) = _range();
    final selected = text.substring(start, end);
    final replaced = text.replaceRange(start, end, '$left$selected$right');
    final inner = start + left.length;
    controller.value = TextEditingValue(
      text: replaced,
      selection: selected.isEmpty
          ? TextSelection.collapsed(offset: inner)
          : TextSelection(
              baseOffset: inner,
              extentOffset: inner + selected.length,
            ),
    );
    focusNode?.requestFocus();
  }

  /// Rewrite every line the selection touches through [transform].
  void _lines(String Function(String line) transform) {
    final text = controller.text;
    final (:start, :end) = _range();
    final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
    var lineEnd = text.indexOf('\n', end);
    if (lineEnd < 0) lineEnd = text.length;
    final rewritten = text
        .substring(lineStart, lineEnd)
        .split('\n')
        .map(transform)
        .join('\n');
    controller.value = TextEditingValue(
      text: text.replaceRange(lineStart, lineEnd, rewritten),
      selection: TextSelection.collapsed(offset: lineStart + rewritten.length),
    );
    focusNode?.requestFocus();
  }

  /// Set the heading level, replacing any heading marker already there so
  /// levels swap cleanly instead of stacking `# # `.
  String _heading(int level, String line) =>
      '${'#' * level} ${line.replaceFirst(RegExp(r'^#{1,6}\s*'), '')}';

  /// Add [marker] to the line, or strip it if it's already there (toggle).
  String _togglePrefix(String marker, String line) =>
      line.startsWith(marker) ? line.substring(marker.length) : '$marker$line';

  /// Makes the line a task, turning a plain bullet into one rather than
  /// stacking markers; on a task it removes the box and bullet.
  String _toggleTask(String line) {
    final task = RegExp(r'^- \[[ xX]\] ');
    if (task.hasMatch(line)) {
      return line.replaceFirst(task, '');
    }
    if (line.startsWith('- ')) {
      return '- [ ] ${line.substring(2)}';
    }
    return '- [ ] $line';
  }

  void _insertLink() {
    final text = controller.text;
    final (:start, :end) = _range();
    final label = start == end ? 'text' : text.substring(start, end);
    const url = 'url';
    final replaced = text.replaceRange(start, end, '[$label]($url)');
    // Select the "url" placeholder so the address is what you type next.
    final urlStart = start + label.length + 3; // past `[label](`
    controller.value = TextEditingValue(
      text: replaced,
      selection: TextSelection(
        baseOffset: urlStart,
        extentOffset: urlStart + url.length,
      ),
    );
    focusNode?.requestFocus();
  }

  void _pick(TintTarget? target) {
    setState(() => _picking = target);
    focusNode?.requestFocus();
  }

  void _tint(TintTarget target, TextTint? tint) {
    final (:start, :end) = _range();
    final edit = tintSelection(
      controller.text,
      start,
      end,
      target: target,
      tint: tint,
    );
    controller.value = TextEditingValue(
      text: edit.text,
      selection: TextSelection(baseOffset: edit.start, extentOffset: edit.end),
    );
    _pick(null);
  }

  /// The buttons, in groups: headings, inline marks, colours, blocks, link.
  List<List<_TrayAction>> _actions(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    _TrayAction heading(int level) => (
      label: l10n.mdHeading(level),
      icon: Text(
        'H$level',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      run: () => _lines((line) => _heading(level, line)),
    );

    return [
      [heading(1), heading(2), heading(3)],
      [
        (
          label: l10n.mdBold,
          icon: const Icon(Icons.format_bold),
          run: () => _wrap('**', '**'),
        ),
        (
          label: l10n.mdItalic,
          icon: const Icon(Icons.format_italic),
          run: () => _wrap('_', '_'),
        ),
        (
          label: l10n.mdStrike,
          icon: const Icon(Icons.format_strikethrough),
          run: () => _wrap('~~', '~~'),
        ),
        (
          label: l10n.mdInlineCode,
          icon: const Icon(Icons.code),
          run: () => _wrap('`', '`'),
        ),
      ],
      [
        (
          label: l10n.mdTextColor,
          icon: const Icon(Icons.format_color_text),
          run: () => _pick(TintTarget.text),
        ),
        (
          label: l10n.mdTextBackground,
          icon: const Icon(Icons.format_color_fill),
          run: () => _pick(TintTarget.background),
        ),
      ],
      [
        (
          label: l10n.mdCodeBlock,
          icon: const Icon(Icons.data_object),
          run: () => _wrap('```\n', '\n```'),
        ),
        (
          label: l10n.mdBullets,
          icon: const Icon(Icons.format_list_bulleted),
          run: () => _lines((line) => _togglePrefix('- ', line)),
        ),
        (
          label: l10n.mdTask,
          icon: const Icon(Icons.check_box_outlined),
          run: () => _lines(_toggleTask),
        ),
        (
          label: l10n.mdNumbered,
          icon: const Icon(Icons.format_list_numbered),
          run: () => _lines((line) => _togglePrefix('1. ', line)),
        ),
        (
          label: l10n.mdQuote,
          icon: const Icon(Icons.format_quote),
          run: () => _lines((line) => _togglePrefix('> ', line)),
        ),
      ],
      [(label: l10n.mdLink, icon: const Icon(Icons.link), run: _insertLink)],
    ];
  }

  /// Back, no colour, then one swatch per colour.
  List<List<_TrayAction>> _swatches(BuildContext context, TintTarget target) {
    final l10n = context.l10n;
    return [
      [
        (
          label: l10n.back,
          icon: const Icon(Icons.arrow_back),
          run: () => _pick(null),
        ),
      ],
      [
        (
          label: l10n.mdNoColor,
          icon: const Icon(Icons.format_color_reset_outlined),
          run: () => _tint(target, null),
        ),
        for (final tint in TextTint.values)
          (
            label: l10n.colorName(tint.name),
            icon: _TintSwatch(target: target, tint: tint),
            run: () => _tint(target, tint),
          ),
      ],
    ];
  }

  /// The width [groups] take with every button at its usual size.
  double _naturalWidth(List<List<_TrayAction>> groups) =>
      groups.expand((g) => g).length * _buttonSize +
      (groups.length - 1) * _dividerWidth +
      2 * _inset;

  /// One row of buttons sharing [width], tightening a little to fit it, then
  /// scrolling sideways. Buttons keep [_inset] from the tray's edges and its corner is theirs
  /// plus that inset, so their hover shapes sit concentric inside it.
  Widget _row(List<List<_TrayAction>> groups, double width) {
    final scheme = Theme.of(context).colorScheme;
    final spare = width - _naturalWidth(groups);
    final shared = _buttonSize + spare / groups.expand((g) => g).length;
    final size = Size(
      shared < _tightButtonWidth ? _buttonSize : shared,
      _buttonSize,
    );

    // A short hairline between groups.
    final divider = Container(
      width: 1,
      height: _dividerHeight,
      margin: const EdgeInsets.symmetric(horizontal: kSpaceXs),
      color: hairlineColor(scheme),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(_inset),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, group) in groups.indexed) ...[
            if (i > 0) divider,
            for (final action in group)
              IconButton(
                tooltip: action.label,
                onPressed: action.run,
                iconSize: kCompactIconSize,
                color: scheme.onSurfaceVariant,
                style: IconButton.styleFrom(
                  fixedSize: size,
                  minimumSize: size,
                  maximumSize: size,
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const RoundedRectangleBorder(
                    borderRadius: kSmallBorderRadius,
                  ),
                ),
                icon: action.icon,
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final actions = _actions(context);
    final picking = _picking;

    return LayoutBuilder(
      builder: (context, constraints) => TweenAnimationBuilder<double>(
        // 1 spans the width given, 0 hugs the buttons.
        tween: Tween(end: widget.span == MarkdownToolbarSpan.fill ? 1 : 0),
        duration: reduced ? Duration.zero : Motion.base,
        curve: Motion.standard,
        builder: (context, spread, _) {
          final room = constraints.maxWidth;
          final hugged = math.min(_naturalWidth(actions), room);
          final width = hugged + (room - hugged) * spread;
          return Align(
            alignment: widget.span == MarkdownToolbarSpan.start
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.center,
            heightFactor: 1,
            child: Container(
              width: width,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: toolbarTrayColor(Theme.of(context).colorScheme),
                borderRadius: kCardBorderRadius,
              ),
              // The strip lies over the buttons rather than in their place, so
              // the tray keeps its width and its scroll offset.
              child: Stack(
                children: [
                  ExcludeFocus(
                    excluding: picking != null,
                    child: ExcludeSemantics(
                      excluding: picking != null,
                      child: IgnorePointer(
                        ignoring: picking != null,
                        child: AnimatedOpacity(
                          opacity: picking == null ? 1 : 0,
                          duration: reduced ? Duration.zero : Motion.fast,
                          curve: picking == null
                              ? Motion.swapIn
                              : Motion.swapOut.flipped,
                          child: _row(actions, width),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: picking == null,
                      child: StateCrossFade(
                        state: picking,
                        child: picking == null
                            ? const SizedBox.shrink()
                            : _row(_swatches(context, picking), width),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One button of the tray.
typedef _TrayAction = ({String label, Widget icon, VoidCallback run});

/// A letter wearing the colour the way the note will.
class _TintSwatch extends StatelessWidget {
  final TintTarget target;
  final TextTint tint;

  const _TintSwatch({required this.target, required this.tint});

  static const double _size = 24;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onText = target == TintTarget.text;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onText ? null : tintedFillColor(scheme, tint),
        borderRadius: kSmallBorderRadius,
      ),
      child: Text(
        'A',
        style: theme.textTheme.titleMedium?.copyWith(
          height: 1,
          fontWeight: FontWeight.w600,
          color: onText ? tintedTextColor(scheme, tint) : scheme.onSurface,
        ),
      ),
    );
  }
}
