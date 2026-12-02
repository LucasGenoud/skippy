import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/inline_images.dart';

const _id = '11111111-1111-4111-8111-111111111111';

void main() {
  test('a token names its attachment and survives odd alt text', () {
    final token = inlineImageToken(_id, alt: 'a [b]\nc');
    expect(token, '![a  b  c](attachment:$_id)');
    expect(inlineImageIds('x $token y'), {_id});
  });

  test('only attachment targets resolve to an id', () {
    expect(attachmentIdFromSrc(Uri.parse('attachment:$_id')), _id);
    expect(attachmentIdFromSrc(Uri.parse('https://x.test/a.png')), isNull);
  });

  test('readable text keeps the alt only', () {
    expect(plainInlineImages('a ![cat](attachment:$_id) b'), 'a cat b');
  });

  test('remap points pictures at new ids and leaves the rest', () {
    expect(
      remapInlineImages('![a](attachment:old) ![b](attachment:other)', {
        'old': 'new',
      }),
      '![a](attachment:new) ![b](attachment:other)',
    );
  });

  test('the mosaic leaves out what a markdown note places inline', () {
    const placed = Attachment(id: _id, mime: 'image/png');
    const loose = Attachment(id: 'loose', mime: 'image/jpeg');
    const file = Attachment(id: 'file', mime: 'application/pdf');
    final content = inlineImageToken(_id);

    expect(
      mosaicImages(NoteKind.markdown, content, const [placed, loose, file]),
      [loose],
    );
    expect(mosaicImages(NoteKind.text, content, const [placed, loose, file]), [
      placed,
      loose,
    ]);
  });

  group('placeAsParagraph', () {
    test('makes a paragraph of its own around a caret mid-line', () {
      final r = placeAsParagraph('ab', 1, 'T');
      expect(r.text, 'a\n\nT\n\nb');
      expect(r.caret, 6);
    });

    test('reuses blank lines already there', () {
      expect(placeAsParagraph('a\n\n\nb', 2, 'T').text, 'a\n\nT\n\nb');
      expect(placeAsParagraph('', 0, 'T').text, 'T\n\n');
    });

    test('an invalid caret appends', () {
      expect(placeAsParagraph('ab', -1, 'T').text, 'ab\n\nT\n\n');
    });
  });
}
