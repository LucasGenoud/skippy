import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/util/attachment_image.dart';
import 'package:skippy/util/note_image.dart';
import 'package:skippy/widgets/inline_note_image.dart';

const _shot = Attachment(id: 'shot', mime: 'image/png', filename: 'shot.png');
const _url = 'http://fake.test/api/files/shot';

/// Puts a decoded picture in the image cache, so nothing is fetched.
Future<void> _seed(WidgetTester tester, int width, int height) async {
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
    () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image!))),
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

void main() {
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
