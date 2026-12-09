import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/note_zoom.dart';

void main() {
  testWidgets('the flying card face is built once, not every frame', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 160,
              height: 120,
              child: NoteZoom(
                closedColor: Colors.white,
                openColor: Colors.white,
                closedShape: const RoundedRectangleBorder(),
                openBuilder: (_) => const Scaffold(body: Text('Open')),
                closedBuilder: (_, open) {
                  builds++;
                  return GestureDetector(
                    onTap: open,
                    child: const Text('Card'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Card'));
    builds = 0;
    for (var i = 0; i < Motion.slow.inMilliseconds ~/ 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // The source hiding rebuilds it once and the route builds its copy once;
    // the frames in between only move pixels.
    expect(builds, lessThanOrEqualTo(2));
    await tester.pumpAndSettle();
  });

  // Rotating a phone switches the home between its phone and wide layouts,
  // which replaces the card a note was opened from. The open note must
  // survive that, and close without a card to fly back to.
  testWidgets('an open note outlives the card it grew out of', (tester) async {
    final showCard = ValueNotifier(true);
    addTearDown(showCard.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: showCard,
            builder: (_, show, _) => show
                ? Center(
                    child: SizedBox(
                      width: 160,
                      height: 120,
                      child: NoteZoom(
                        closedColor: Colors.white,
                        openColor: Colors.white,
                        closedShape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(10)),
                        ),
                        openBuilder: (context) => Scaffold(
                          body: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Close'),
                          ),
                        ),
                        closedBuilder: (_, open) => GestureDetector(
                          onTap: open,
                          child: const Text('Card'),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Card'));
    await tester.pumpAndSettle();

    showCard.value = false;
    await tester.pump();
    // A new window size reruns the route's transition builder.
    tester.view.physicalSize = const Size(2400, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Close'), findsNothing);
  });
}
