import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/animated_reveal.dart';
import 'package:skippy/widgets/animated_swap.dart';

import 'smooth.dart';

void main() {
  const below = Text('below');

  Widget page(List<Widget> children, {bool reduced = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget swap(double height, {Object? state, InPlaceResize? inPlace}) =>
      AnimatedSwap(
        state: state ?? height,
        inPlace: inPlace ?? InPlaceResize.ease,
        child: SizedBox(height: height),
      );

  double belowTop(WidgetTester tester) =>
      tester.getTopLeft(find.text('below')).dy;

  testWidgets('shrinks at once instead of waiting for the fade', (
    tester,
  ) async {
    await tester.pumpWidget(page([swap(300), below]));
    await tester.pumpWidget(page([swap(100), below]));
    await expectOneMove(tester, find.text('below'));
    expect(belowTop(tester), 100);
  });

  testWidgets('one inside another moves on the same frame', (tester) async {
    Widget nested(String? text) => page([
      AnimatedSwap(
        state: 'outer',
        child: Column(
          children: [
            AnimatedReveal(
              child: text == null
                  ? null
                  : SizedBox(height: 200, child: Text(text)),
            ),
            const Text('inside'),
          ],
        ),
      ),
      below,
    ]);
    double gap() =>
        belowTop(tester) - tester.getTopLeft(find.text('inside')).dy;

    await tester.pumpWidget(nested(null));
    final rest = gap();
    for (final text in ['open', null]) {
      await tester.pumpWidget(nested(text));
      for (var i = 0; i < 30; i++) {
        await tester.pump(kFrame);
        expect(gap(), moreOrLessEquals(rest, epsilon: 0.01));
      }
    }
  });

  testWidgets('content that grows in place eases or follows, as asked', (
    tester,
  ) async {
    Widget at(double height, InPlaceResize inPlace) =>
        page([swap(height, state: 'same', inPlace: inPlace), below]);

    await tester.pumpWidget(at(100, InPlaceResize.ease));
    await tester.pumpWidget(at(200, InPlaceResize.ease));
    expect(belowTop(tester), 100);
    await tester.pumpAndSettle();
    expect(belowTop(tester), 200);

    await tester.pumpWidget(at(300, InPlaceResize.follow));
    expect(belowTop(tester), 300);
  });

  testWidgets('a swap undone midway turns around from where it is', (
    tester,
  ) async {
    await tester.pumpWidget(page([swap(300), below]));
    await tester.pumpWidget(page([swap(100), below]));
    await tester.pump(Motion.base ~/ 4);
    final midway = belowTop(tester);
    expect(midway, inExclusiveRange(100, 300));

    await tester.pumpWidget(page([swap(300), below]));
    expect(belowTop(tester), moreOrLessEquals(midway, epsilon: 0.01));
    await tester.pumpAndSettle();
    expect(belowTop(tester), 300);
  });

  testWidgets('only the arriving content takes touches', (tester) async {
    final taps = <String>[];
    Widget button(String name) => page([
      AnimatedSwap(
        state: name,
        child: TextButton(
          onPressed: () => taps.add(name),
          child: const SizedBox(width: 200, height: 40),
        ),
      ),
    ]);
    await tester.pumpWidget(button('old'));
    await tester.pumpWidget(button('new'));
    await tester.pump(kFrame);
    await tester.tapAt(const Offset(100, 20));
    expect(taps, ['new']);
    await tester.pumpAndSettle();
  });

  testWidgets('reduce motion swaps in one frame', (tester) async {
    await tester.pumpWidget(page([swap(300), below], reduced: true));
    await tester.pumpWidget(page([swap(100), below], reduced: true));
    expect(belowTop(tester), 100);
  });
}
