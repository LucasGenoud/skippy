import 'package:flutter_test/flutter_test.dart';

/// A 60 Hz phone's frame, the coarsest most people see.
const Duration kFrame = Duration(milliseconds: 16);

/// How long after a tap everything must have started moving.
const int _maxStillFrames = 2;

/// Follows [part] down the screen after a tap, frame by frame, until the
/// interface settles. Fails when it stands still first, turns back, or takes
/// more than [maxStep] of the whole way in one frame: each reads as a stutter.
Future<void> expectOneMove(
  WidgetTester tester,
  Finder part, {
  double maxStep = 0.45,
}) async {
  final tops = <double>[];
  double top() => tester.getTopLeft(part.last).dy;

  await tester.pump();
  tops.add(top());
  for (var i = 0; i < 40; i++) {
    await tester.pump(kFrame);
    tops.add(top());
  }

  final way = tops.last - tops.first;
  final trace = tops.map((t) => t.toStringAsFixed(1)).join(' ');
  expect(way.abs(), greaterThan(1), reason: 'never moved: $trace');
  expect(
    (tops[_maxStillFrames] - tops.first).abs(),
    greaterThan(0),
    reason: 'stood still first: $trace',
  );
  for (var i = 1; i < tops.length; i++) {
    final step = (tops[i] - tops[i - 1]) / way;
    expect(step, greaterThan(-0.01), reason: 'turned back: $trace');
    expect(step, lessThan(maxStep), reason: 'jumped: $trace');
  }
}
