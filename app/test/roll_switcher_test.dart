import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/roll_switcher.dart';

Widget _title(DateTime month) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: RollingText(value: month, label: 'M${month.month}'),
    ),
  ),
);

/// The offset of [label]'s text from where it rests.
double _dy(WidgetTester tester, String label, double rest) =>
    tester.getTopLeft(find.text(label)).dy - rest;

void main() {
  testWidgets('a later month rolls up, an earlier one down', (tester) async {
    await tester.pumpWidget(_title(DateTime(2026, 3)));
    final rest = tester.getTopLeft(find.text('M3')).dy;

    await tester.pumpWidget(_title(DateTime(2026, 4)));
    await tester.pump(Motion.base ~/ 4);
    expect(_dy(tester, 'M3', rest), lessThan(0), reason: 'old leaves upward');
    expect(_dy(tester, 'M4', rest), greaterThan(0), reason: 'new rises');
    await tester.pumpAndSettle();
    expect(_dy(tester, 'M4', rest), 0);

    await tester.pumpWidget(_title(DateTime(2026, 2)));
    await tester.pump(Motion.base ~/ 4);
    expect(_dy(tester, 'M4', rest), greaterThan(0), reason: 'old drops');
    expect(_dy(tester, 'M2', rest), lessThan(0), reason: 'new falls in');
    await tester.pumpAndSettle();
    expect(find.text('M4'), findsNothing);
    expect(_dy(tester, 'M2', rest), 0);
  });
}
