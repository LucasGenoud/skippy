import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/widgets/image_mosaic.dart';

/// A plain PNG of [width] x [height], for a lead picture with a known shape.
Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF336699),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

const double _width = 300;

Widget _mosaic(ImageProvider lead) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: _width,
      child: ImageMosaic(
        style: MosaicStyle.card,
        leadImage: lead,
        tiles: const [SizedBox(key: ValueKey('only'))],
      ),
    ),
  ),
);

double _heightOf(WidgetTester tester) =>
    tester.getSize(find.byType(ImageMosaic)).height;

void main() {
  testWidgets('a remounted mosaic opens at its picture\'s shape at once', (
    tester,
  ) async {
    final bytes = (await tester.runAsync(() => _png(400, 200)))!;
    final lead = MemoryImage(bytes);

    // First sight: the shape arrives once the picture decodes.
    await tester.pumpWidget(_mosaic(lead));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(_heightOf(tester), _width / 2);

    // Opening the note again, after the decoded picture left the cache (as
    // it does on a phone full of photos): no estimate, no resize.
    await tester.pumpWidget(const SizedBox());
    imageCache
      ..clear()
      ..clearLiveImages();
    await tester.pumpWidget(_mosaic(lead));
    expect(_heightOf(tester), _width / 2);
  });
}
