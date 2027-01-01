import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/animated_swap.dart';
import 'package:skippy/widgets/pin_icon.dart';
import 'package:skippy/widgets/state_cross_fade.dart';
import 'package:skippy/widgets/view_swap.dart';

import 'smooth.dart' show kFrame;

/// How much of [part] is drawn: its opacity times its scale.
double _shown(WidgetTester tester, Finder part) {
  if (part.evaluate().isEmpty) {
    return 0;
  }

  var shown = 1.0;
  part.evaluate().first.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is FadeTransition) {
      shown *= widget.opacity.value;
    } else if (widget is ScaleTransition) {
      shown *= widget.scale.value;
    } else if (widget is Opacity) {
      shown *= widget.opacity;
    }
    return true;
  });
  return shown;
}

/// Two things in one spot read as a stutter, so no frame may show both.
void main() {
  final swaps = <String, (Widget Function(bool), Finder, Finder)>{
    'AnimatedSwap': (
      (on) => AnimatedSwap(state: on, child: Text(on ? 'new' : 'old')),
      find.text('old'),
      find.text('new'),
    ),
    'StateCrossFade': (
      (on) => StateCrossFade(state: on, child: Text(on ? 'new' : 'old')),
      find.text('old'),
      find.text('new'),
    ),
    'ViewSwap': (
      (on) => ViewSwap(viewKey: on, child: Text(on ? 'new' : 'old')),
      // The old view leaves as a picture of itself.
      find.byType(RawImage),
      find.text('new'),
    ),
    'PinIcon': (
      (on) => PinIcon(pinned: on),
      find.byIcon(Icons.push_pin_outlined),
      find.byIcon(Icons.push_pin),
    ),
  };

  for (final MapEntry(key: name, value: (build, before, after))
      in swaps.entries) {
    testWidgets('$name never shows both sides at once', (tester) async {
      Widget page(bool on) => MaterialApp(
        home: Scaffold(body: Center(child: build(on))),
      );
      await tester.pumpWidget(page(false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(true));

      for (var at = Duration.zero; at < Motion.slow; at += kFrame) {
        final old = _shown(tester, before);
        final next = _shown(tester, after);
        expect(
          old < next ? old : next,
          lessThan(0.01),
          reason: 'at ${at.inMilliseconds}ms: old $old, new $next',
        );
        await tester.pump(kFrame);
      }

      await tester.pumpAndSettle();
      expect(_shown(tester, before), 0);
      expect(_shown(tester, after), 1);
    });
  }
}
