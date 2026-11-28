import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/widgets/audio_player_view.dart';
import 'package:skippy/widgets/audio_waveform.dart';

void main() {
  testWidgets('shows elapsed and total time and toggles on tap', (
    tester,
  ) async {
    var toggles = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AudioPlayerView(
            playing: false,
            position: 65,
            duration: 125,
            onToggle: () => toggles++,
            onSeek: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('1:05 / 2:05'), findsOneWidget);
    await tester.tap(find.byType(AnimatedIcon));
    expect(toggles, 1);
  });

  group('seeking', () {
    late List<double> seeks;
    late ValueNotifier<double> reported;

    setUp(() {
      seeks = [];
      reported = ValueNotifier(10);
    });

    // The player reports its position through [reported], the way the web
    // and native engines feed the view a few times a second.
    Widget player({bool inList = false}) {
      final view = SizedBox(
        width: 400,
        child: ValueListenableBuilder<double>(
          valueListenable: reported,
          builder: (context, position, _) => AudioPlayerView(
            playing: false,
            position: position,
            duration: 100,
            onToggle: () {},
            onSeek: seeks.add,
          ),
        ),
      );
      return MaterialApp(
        home: Scaffold(
          body: inList
              ? ListView(
                  children: [
                    const SizedBox(height: 300),
                    Center(child: view),
                    const SizedBox(height: 900),
                  ],
                )
              : Center(child: view),
        ),
      );
    }

    Offset along(WidgetTester tester, double fraction) {
      final box = tester.getRect(find.byType(AudioWaveform));
      return Offset(box.left + box.width * fraction, box.center.dy);
    }

    testWidgets('a drag seeks once, where the finger lets go', (tester) async {
      await tester.pumpWidget(player());
      final gesture = await tester.startGesture(along(tester, 0.2));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(10, 0));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();

      final box = tester.getRect(find.byType(AudioWaveform));
      final released = along(tester, 0.2).dx + 60;
      expect(seeks, hasLength(1));
      expect(seeks.single, closeTo((released - box.left) / box.width * 100, 1));
    });

    testWidgets('stale reports do not pull the cursor back', (tester) async {
      await tester.pumpWidget(player());
      final gesture = await tester.startGesture(along(tester, 0.4));
      await gesture.moveTo(along(tester, 0.5));
      await tester.pump();

      // Mid-drag, the player still says 0:10; the finger says 0:50.
      reported.value = 10.2;
      await tester.pump();
      expect(find.text('0:50 / 1:40'), findsOneWidget);

      await gesture.up();
      await tester.pump();
      // The seek has not landed yet: the old position must not come back.
      reported.value = 10.4;
      await tester.pump();
      expect(find.text('0:50 / 1:40'), findsOneWidget);

      // Once it lands, the player is followed again.
      reported.value = 50.1;
      await tester.pump();
      reported.value = 51;
      await tester.pump();
      expect(find.text('0:51 / 1:40'), findsOneWidget);
    });

    testWidgets('a seek the player never makes gives way', (tester) async {
      await tester.pumpWidget(player());
      await tester.tapAt(along(tester, 0.5));
      await tester.pump();
      expect(seeks, hasLength(1));

      await tester.pump(const Duration(seconds: 3));
      reported.value = 10.6;
      await tester.pump();
      expect(find.text('0:11 / 1:40'), findsOneWidget);
    });

    testWidgets('scrolling past the waveform does not seek', (tester) async {
      await tester.pumpWidget(player(inList: true));
      final gesture = await tester.startGesture(along(tester, 0.5));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.moveBy(const Offset(0, -150));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(seeks, isEmpty);
    });
  });
}
