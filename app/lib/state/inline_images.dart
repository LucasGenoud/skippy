// Pictures placed inside a markdown note.
//
// A picture is one of the note's attachments, referenced from the text as
//
//   ![alt](attachment:<attachment id>)
//
// so it renders where it is written instead of in the mosaic above the note.
// The server only reads the syntax (`backend/src/inline_images.rs`): to keep
// it out of search and the LLM, and to remap ids in a workspace copy.

import '../models/note.dart';

/// The URI scheme an inline picture's target uses.
const kInlineImageScheme = 'attachment';

final RegExp _imagePattern = RegExp(
  r'!\[([^\]\n]*)\]\(' + kInlineImageScheme + r':([0-9A-Za-z-]+)\)',
);

/// Characters that would end the alt text early.
final RegExp _altUnsafe = RegExp(r'[\[\]\r\n]');

/// The markdown that places [attachmentId] in the text.
String inlineImageToken(String attachmentId, {String alt = ''}) =>
    '![${alt.replaceAll(_altUnsafe, ' ').trim()}]'
    '($kInlineImageScheme:$attachmentId)';

/// A picture alone on its line, with more text on the next.
final RegExp _imageLine = RegExp(
  '^(${_imagePattern.pattern})[ \\t]*\\n(?=\\S)',
  multiLine: true,
);

/// [text] with a picture alone on its line made a paragraph of its own. The
/// renderer draws the line break after it as a space, which would indent the
/// text below.
String separateInlineImages(String text) =>
    text.replaceAllMapped(_imageLine, (m) => '${m.group(1)}\n\n');

/// Ids of the attachments [text] places inline.
Set<String> inlineImageIds(String text) => {
  for (final match in _imagePattern.allMatches(text)) match.group(2)!,
};

/// The attachment an image target points at, or null for any other image.
String? attachmentIdFromSrc(Uri src) =>
    src.scheme == kInlineImageScheme ? src.path : null;

/// [text] with each inline picture reduced to its alt text, for exports a
/// person reads, where the attachment id means nothing.
String plainInlineImages(String text) =>
    text.replaceAllMapped(_imagePattern, (m) => m.group(1)!);

/// [text] with pictures pointing at the attachment ids [ids] maps them to,
/// for a restore that gives every attachment a new id.
String remapInlineImages(String text, Map<String, String> ids) =>
    text.replaceAllMapped(_imagePattern, (m) {
      final target = ids[m.group(2)!];
      if (target == null) {
        return m.group(0)!;
      }
      return inlineImageToken(target, alt: m.group(1)!);
    });

/// The pictures a note shows in its mosaic: all of them, less those a
/// markdown note places in its text. A note converted away from markdown
/// shows them all again, so none is ever out of sight.
List<Attachment> mosaicImages(
  NoteKind kind,
  String content,
  List<Attachment> attachments,
) {
  final placed = kind == NoteKind.markdown
      ? inlineImageIds(content)
      : const <String>{};
  return [
    for (final a in attachments)
      if (a.isImage && !placed.contains(a.id)) a,
  ];
}

/// [text] with [token] placed at [caret] as a paragraph of its own, and the
/// caret after it. Blank lines on both sides keep the picture out of the
/// paragraphs around it, where markdown would run them together. A caret
/// outside the text places it at the end.
({String text, int caret}) placeAsParagraph(
  String text,
  int caret,
  String token,
) {
  final at = caret < 0 || caret > text.length ? text.length : caret;
  final before = at == 0
      ? ''
      : _breaks(_paragraphBreak - _newlinesBefore(text, at));
  final after = _breaks(_paragraphBreak - _newlinesAfter(text, at));
  return (
    text: text.replaceRange(at, at, '$before$token$after'),
    caret: at + before.length + token.length + after.length,
  );
}

const _paragraphBreak = 2;

String _breaks(int count) => '\n' * count.clamp(0, _paragraphBreak);

int _newlinesBefore(String text, int at) {
  var count = 0;
  while (count < _paragraphBreak &&
      at - count > 0 &&
      text[at - count - 1] == '\n') {
    count++;
  }
  return count;
}

int _newlinesAfter(String text, int at) {
  var count = 0;
  while (count < _paragraphBreak &&
      at + count < text.length &&
      text[at + count] == '\n') {
    count++;
  }
  return count;
}
