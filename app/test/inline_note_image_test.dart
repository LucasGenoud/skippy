import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/picture_shapes.dart';
import 'package:skippy/util/attachment_image.dart';
import 'package:skippy/util/note_image.dart';
import 'package:skippy/widgets/inline_note_image.dart';

import 'smooth.dart';

const _shot = Attachment(id: 'shot', mime: 'image/png', filename: 'shot.png');
const _url = 'http://fake.test/api/files/shot';

/// Puts a decoded picture in the image cache, so nothing is fetched.
/// [arrival] holds the picture back, as a slow connection would.
Future<void> _seed(
  WidgetTester tester,
  int width,
  int height, {
  Future<void>? arrival,
}) async {
  final image = await tester.runAsync(() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    return recorder.endRecording().toImage(width, height);
  });
  final provider = ResizeImage.resizeIfNeeded(
    640,
    null,
    AttachmentImage(attachmentId: _shot.id, url: _url),
  );
  final key = await provider.obtainKey(ImageConfiguration.empty);
  imageCache.putIfAbsent(
    key,
    () => OneFrameImageStreamCompleter(
      arrival == null
          ? Future.value(ImageInfo(image: image!))
          : arrival.then((_) => ImageInfo(image: image!)),
    ),
  );
  addTearDown(imageCache.clear);
}

Future<Rect> _edge(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 600,
          child: InlineNoteImage(attachment: _shot, url: _url),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.getRect(find.byType(PictureEdge));
}

/// A note with text under its picture, which must hold still.
Widget _note() => const MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 600,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InlineNoteImage(attachment: _shot, url: _url),
          Text('below'),
        ],
      ),
    ),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PictureShapes.instance.reset();
  });

  testWidgets('a picture seen on an earlier launch never moves the text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await PictureShapes.instance.load();
    await _seed(tester, 300, 100);
    await tester.pumpWidget(_note());
    await tester.pumpAndSettle();
    final rest = tester.getTopLeft(find.text('below')).dy;

    // The app starts again: nothing decoded, nothing in memory.
    await tester.pumpWidget(const SizedBox());
    imageCache.clear();
    PictureShapes.instance.reset();
    await PictureShapes.instance.load();
    final arrival = Completer<void>();
    await _seed(tester, 300, 100, arrival: arrival.future);

    await tester.pumpWidget(_note());
    expect(tester.getTopLeft(find.text('below')).dy, rest);
    arrival.complete();
    await tester.idle();
    for (var i = 0; i < 30; i++) {
      expect(tester.getTopLeft(find.text('below')).dy, rest);
      await tester.pump(kFrame);
    }
  });

  testWidgets('a picture never seen before moves the text once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (width, height) in [(300, 50), (300, 200)]) {
      imageCache.clear();
      PictureShapes.instance.reset();
      await tester.pumpWidget(const SizedBox());
      final arrival = Completer<void>();
      await _seed(tester, width, height, arrival: arrival.future);
      await tester.pumpWidget(_note());
      arrival.complete();
      await tester.idle();
      await expectOneMove(tester, find.text('below'));
    }
  });

  testWidgets('a known picture that fails to load keeps its room', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    PictureShapes.instance.learnAttachment(_shot.id, 3);
    // The test client answers every request with an error.
    await tester.pumpWidget(_note());
    final rest = tester.getTopLeft(find.text('below')).dy;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('below')).dy, rest);
    expect(rest, greaterThan(200));
  });

  testWidgets('a tall picture is framed at its own width', (tester) async {
    await _seed(tester, 500, 1000);
    final edge = await _edge(tester);
    expect(edge.size, const Size(240, 480));
    expect(edge.left, 0);
  });

  testWidgets('a small picture still fills the text width', (tester) async {
    await _seed(tester, 300, 100);
    expect((await _edge(tester)).size, const Size(600, 200));
  });
}
