import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/state/text_color.dart';
import 'package:skippy/theme.dart';
import 'package:skippy/widgets/note_markdown.dart';

// The rules mirror web/src/lib/state/text-color.test.ts.
void main() {
  ({String text, int start, int end}) paint(
    String text,
    int start,
    int end, {
    TintTarget target = TintTarget.text,
    TextTint? tint = TextTint.red,
  }) => tintSelection(text, start, end, target: target, tint: tint);

  test('wraps the selected words and keeps them selected', () {
    expect(paint('make red here', 5, 8), (
      text: 'make [red](color:red) here',
      start: 6,
      end: 9,
    ));
  });

  test('puts a placeholder in when nothing is selected', () {
    expect(paint('', 0, 0), (text: '[text](color:red)', start: 1, end: 5));
  });

  test('changes, combines and removes the colours of a stretch', () {
    const red = '[hi](color:red)';
    expect(paint(red, 1, 3, tint: TextTint.blue).text, '[hi](color:blue)');
    final both = paint(
      red,
      1,
      3,
      target: TintTarget.background,
      tint: TextTint.yellow,
    );
    expect(both.text, '[hi](color:red,highlight:yellow)');
    expect(
      paint(both.text, both.start, both.end, tint: null).text,
      '[hi](highlight:yellow)',
    );
    expect(paint(red, 2, 2, tint: null), (text: 'hi', start: 0, end: 2));
  });

  test('colours each line behind its markers', () {
    const text = '# Plan\n\n- [ ] milk\n1. eggs';
    expect(
      paint(text, 0, text.length).text,
      '# [Plan](color:red)\n\n- [ ] [milk](color:red)\n1. [eggs](color:red)',
    );
  });

  test('goes around links, pictures and table cells', () {
    const text = 'see [docs](https://x.test) and [[id|Note]] | end';
    expect(
      paint(text, 0, text.length).text,
      '[see](color:red) [docs](https://x.test) [and](color:red) '
      '[[id|Note]] | [end](color:red)',
    );
  });

  test('leaves text alone when there is no colour to remove', () {
    expect(paint('plain', 0, 5, tint: null).text, 'plain');
  });

  test('reduces a coloured stretch to its words', () {
    expect(
      plainTints('a [**b**](color:red) [c](https://x.test)'),
      'a **b** [c](https://x.test)',
    );
  });

  testWidgets('a note draws its colours, nested styles included', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MarkdownBody(
            data: 'plain [red **bold**](color:red,highlight:yellow) after',
            styleSheet: noteMarkdownStyle(Theme.of(context)),
            builders: noteMarkdownBuilders(CodeBlockMode.preview),
            inlineSyntaxes: noteInlineSyntaxes,
          ),
        ),
      ),
    );

    final scheme = Theme.of(tester.element(find.byType(MarkdownBody)));
    final styles = <String, TextStyle?>{};
    final text = tester.widget<Text>(find.byType(Text)).textSpan!;
    text.visitChildren((span) {
      if (span is TextSpan && span.text != null) {
        styles[span.text!] = span.style;
      }
      return true;
    });

    final colors = scheme.colorScheme;
    expect(styles['red ']!.color, tintedTextColor(colors, TextTint.red));
    expect(styles['bold']!.fontWeight, FontWeight.bold);
    expect(
      styles['bold']!.backgroundColor,
      tintedFillColor(colors, TextTint.yellow),
    );
    expect(styles[' after']!.backgroundColor, isNull);
  });
}
