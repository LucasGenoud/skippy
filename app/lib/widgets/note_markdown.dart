import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../l10n/l10n.dart';
import '../state/text_color.dart';
import '../theme.dart';
import '../util/app_fonts.dart';
import '../util/code_highlight.dart';
import '../util/motion.dart';
import '../util/snack.dart';

/// How a code block behaves where it is drawn.
enum CodeBlockMode {
  /// The editor, the chat and the public page: scrolls sideways, offers copy,
  /// and its text can be selected.
  interactive,

  /// A card in the grid: clipped at its edge, inert, nothing to press.
  preview,
}

/// Monospace for code: the bundled JetBrains Mono, with each platform's own
/// monospace behind it until the face is registered.
const _codeFamily = 'JetBrainsMono';
const _codeFallback = ['monospace', 'Menlo', 'Consolas', 'Courier New'];

/// Code sits a little smaller than prose, as monospace reads larger.
const _codeScale = 0.9;

/// The style every markdown note shares. [body] overrides the paragraph style.
MarkdownStyleSheet noteMarkdownStyle(ThemeData theme, {TextStyle? body}) {
  // Text drawn before the face lands falls back, then relays out on its own
  // once the engine registers it.
  AppFontLoader.instance.load(AppFont.jetBrainsMono);

  final scheme = theme.colorScheme;
  final p = body ?? theme.textTheme.bodyMedium;
  final size = (p?.fontSize ?? 14) * _codeScale;
  return MarkdownStyleSheet.fromTheme(theme).copyWith(
    p: p,
    a: TextStyle(color: scheme.primary),
    code: TextStyle(
      fontFamily: _codeFamily,
      fontFamilyFallback: _codeFallback,
      fontSize: size,
      color: scheme.onSurface,
      backgroundColor: codeFillColor(scheme),
    ),
    // [_CodeBlockBuilder] draws the block's own fill, edge and padding.
    codeblockDecoration: const BoxDecoration(),
    codeblockPadding: EdgeInsets.zero,
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: scheme.outlineVariant, width: 3)),
    ),
    blockquotePadding: const EdgeInsets.only(left: kSpaceMd),
  );
}

/// [noteMarkdownStyle] on a card, where headings stay within the title's size.
MarkdownStyleSheet cardMarkdownStyle(ThemeData theme) {
  final body = theme.textTheme.bodyMedium?.copyWith(height: 1.45);
  TextStyle? heading(double size) =>
      body?.copyWith(fontSize: size, fontWeight: FontWeight.w600);
  return noteMarkdownStyle(theme, body: body).copyWith(
    h1: heading(16),
    h2: heading(15),
    h3: heading(14),
    h4: heading(14),
    h5: heading(14),
    h6: heading(14),
  );
}

/// The custom element builders a note's markdown uses.
Map<String, MarkdownElementBuilder> noteMarkdownBuilders(CodeBlockMode mode) =>
    {'pre': _CodeBlockBuilder(mode), _tintTag: _TintBuilder()};

/// The syntaxes a note's markdown adds to the standard ones.
final List<md.InlineSyntax> noteInlineSyntaxes = [_TintSyntax()];

const _tintTag = 'tint';

/// Reads coloured text (see `state/text_color.dart`).
class _TintSyntax extends md.InlineSyntax {
  static const _openBracket = 0x5B;

  _TintSyntax() : super(tintPattern.pattern, startCharacter: _openBracket);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final words = parser.document.parseInline(match.group(1)!);
    parser.addNode(
      md.Element(_tintTag, words)..attributes['target'] = match.group(2)!,
    );
    return true;
  }
}

/// Draws coloured text as plain spans, so it wraps with the text around it.
class _TintBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final tints = parseTints(element.attributes['target']!);
    final style = (parentStyle ?? const TextStyle()).copyWith(
      color: switch (tints.text) {
        final tint? => tintedTextColor(scheme, tint),
        null => null,
      },
      backgroundColor: switch (tints.background) {
        final tint? => tintedFillColor(scheme, tint),
        null => null,
      },
    );
    // Flat, each span with its whole style: the renderer merges neighbouring
    // text one level deep.
    return Text.rich(
      TextSpan(children: [..._leaves(element.children ?? const [], style)]),
    );
  }

  Iterable<TextSpan> _leaves(List<md.Node> nodes, TextStyle style) sync* {
    for (final node in nodes) {
      if (node is! md.Element) {
        yield TextSpan(text: node.textContent, style: style);
        continue;
      }
      yield* _leaves(node.children ?? const [], _styled(node.tag, style));
    }
  }

  TextStyle _styled(String tag, TextStyle style) => switch (tag) {
    'strong' => style.copyWith(fontWeight: FontWeight.bold),
    'em' => style.copyWith(fontStyle: FontStyle.italic),
    'del' => style.copyWith(decoration: TextDecoration.lineThrough),
    'code' => style.copyWith(
      fontFamily: _codeFamily,
      fontFamilyFallback: _codeFallback,
    ),
    _ => style,
  };
}

/// Replaces the stock fenced block (plain text on a grey box) with a
/// highlighted one under a language label.
class _CodeBlockBuilder extends MarkdownElementBuilder {
  final CodeBlockMode mode;
  _CodeBlockBuilder(this.mode);

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.whereType<md.Element>().firstOrNull;
    final language = (code?.attributes['class'] ?? '').replaceFirst(
      'language-',
      '',
    );
    // A fence always ends in a newline the reader never typed.
    final source = element.textContent.replaceFirst(RegExp(r'\n$'), '');
    return _CodeBlock(source: source, language: language, mode: mode);
  }
}

class _CodeBlock extends StatelessWidget {
  final String source;
  final String language;
  final CodeBlockMode mode;

  const _CodeBlock({
    required this.source,
    required this.language,
    required this.mode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final interactive = mode == CodeBlockMode.interactive;
    final showHeader = language.isNotEmpty || interactive;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: kSpaceXs),
      decoration: BoxDecoration(
        color: codeFillColor(scheme),
        borderRadius: kBorderRadius,
        border: Border.all(color: hairlineColor(scheme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showHeader) _header(context, interactive),
          Padding(
            padding: EdgeInsets.fromLTRB(
              kSpaceMd,
              showHeader ? 0 : kSpaceMd,
              kSpaceMd,
              kSpaceMd,
            ),
            child: interactive
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText.rich(_spans(context)),
                  )
                : Text.rich(
                    _spans(context),
                    softWrap: false,
                    overflow: TextOverflow.clip,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool interactive) {
    final theme = Theme.of(context);
    final label = Text(
      language.toUpperCase(),
      style: sectionLabelStyle(theme)?.copyWith(fontSize: 10.5),
    );
    if (!interactive) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpaceMd,
          kSpaceSm,
          kSpaceMd,
          kSpaceHair,
        ),
        child: label,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: kSpaceMd),
      child: Row(
        children: [
          Expanded(child: label),
          IconButton(
            tooltip: L10n.current.copyCode,
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            color: theme.colorScheme.onSurfaceVariant,
            icon: const Icon(Icons.content_copy_outlined),
            onPressed: _copy,
          ),
        ],
      ),
    );
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: source));
    showAppSnack(L10n.current.codeCopied, icon: Icons.content_copy_outlined);
  }

  TextSpan _spans(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = codeSyntaxColors(scheme);
    final base = TextStyle(
      fontFamily: _codeFamily,
      fontFamilyFallback: _codeFallback,
      fontSize: (theme.textTheme.bodyMedium?.fontSize ?? 14) * _codeScale,
      height: 1.5,
      color: scheme.onSurface,
    );

    TextStyle? styleFor(CodeTokenKind kind) => switch (kind) {
      CodeTokenKind.plain => null,
      CodeTokenKind.keyword => TextStyle(
        color: colors.keyword,
        fontWeight: FontWeight.w600,
      ),
      CodeTokenKind.string => TextStyle(color: colors.string),
      CodeTokenKind.number => TextStyle(color: colors.number),
      CodeTokenKind.comment => TextStyle(
        color: colors.comment,
        fontStyle: FontStyle.italic,
      ),
      CodeTokenKind.type => TextStyle(color: colors.type),
      CodeTokenKind.call => TextStyle(color: colors.call),
    };

    return TextSpan(
      style: base,
      children: [
        for (final token in highlightCode(source, language: language))
          TextSpan(text: token.text, style: styleFor(token.kind)),
      ],
    );
  }
}

/// A task's box in a markdown preview: the app's checkbox (accent fill, 6px
/// corners) rather than the renderer's stock icon, and tappable when
/// [onTap] is given.
class PreviewTaskBox extends StatelessWidget {
  final bool checked;
  final VoidCallback? onTap;

  const PreviewTaskBox({super.key, required this.checked, this.onTap});

  static const double _size = 18;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = Motion.reduced(context) ? Duration.zero : Motion.fast;
    final box = AnimatedContainer(
      duration: duration,
      curve: Motion.standard,
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: checked ? scheme.primaryContainer : Colors.transparent,
        borderRadius: const BorderRadius.all(Radius.circular(kRadiusXs)),
        border: Border.all(
          color: checked ? scheme.primaryContainer : scheme.outline,
          width: 1.5,
        ),
      ),
      child: checked
          ? Icon(Icons.check, size: 14, color: scheme.onPrimaryContainer)
          : null,
    );
    return Semantics(
      checked: checked,
      button: onTap != null,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: onTap == null
            ? box
            : MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: box,
                ),
              ),
      ),
    );
  }
}
