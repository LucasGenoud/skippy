// Coloured text inside a markdown note, written as a link whose target names
// the colours:
//
//   [text](color:red)
//   [text](highlight:yellow)
//   [text](color:red,highlight:yellow)
//
// Anywhere else it still reads as its text. The web client's copy is
// `lib/state/text-color.ts`; the server only reads the syntax
// (`backend/src/text_color.rs`), to keep it out of search and the LLM.

/// The colours text and its background can take. Names are stored in notes:
/// never rename one.
enum TextTint { red, orange, yellow, green, blue, purple, pink }

/// What a tint is put on.
enum TintTarget { text, background }

/// The colours one stretch of text carries.
typedef TextTints = ({TextTint? text, TextTint? background});

const _textScheme = 'color';
const _backgroundScheme = 'highlight';

final String _tintSource = () {
  final names = TextTint.values.map((t) => t.name).join('|');
  final one = '(?:$_textScheme|$_backgroundScheme):(?:$names)';
  return r'\[([^\[\]\n]+)\]\('
      '($one(?:,$one)?)'
      r'\)';
}();

/// Matches one coloured stretch: its text, then its colours.
final RegExp tintPattern = RegExp(_tintSource);

/// What cannot go inside a coloured stretch, and so splits one: the link
/// forms, code holding brackets, stray brackets, and a table's cell walls.
final RegExp _unpaintable = RegExp(
  r'`[^`\n]*[\[\]|][^`\n]*`'
  r'|!?\[\[[^\]\n]*\]\]'
  r'|!?\[[^\[\]\n]*\]\([^()\n]*\)'
  r'|[\[\]|]',
);

/// A line's list, task, quote and heading markers, which must stay in front.
final RegExp _lineMarkers = RegExp(
  r'^\s*(?:(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?|>\s?|#{1,6}\s+)*',
);

/// The colours in a token's target, such as `color:red,highlight:yellow`.
TextTints parseTints(String target) {
  TextTint? text;
  TextTint? background;
  for (final part in target.split(',')) {
    final [scheme, name] = part.split(':');
    final tint = TextTint.values.byName(name);
    if (scheme == _textScheme) {
      text = tint;
    } else {
      background = tint;
    }
  }
  return (text: text, background: background);
}

String _token(String label, TextTints tints) {
  final target = [
    if (tints.text case final tint?) '$_textScheme:${tint.name}',
    if (tints.background case final tint?) '$_backgroundScheme:${tint.name}',
  ].join(',');
  return target.isEmpty ? label : '[$label]($target)';
}

/// [text] with each coloured stretch reduced to its words.
String plainTints(String text) =>
    text.replaceAllMapped(tintPattern, (m) => m.group(1)!);

/// Puts [tint] on the selection, or takes it off when null, and says where the
/// selection lands. A stretch already coloured changes colour whole. With
/// nothing selected, a placeholder goes in, ready to be typed over.
({String text, int start, int end}) tintSelection(
  String text,
  int start,
  int end, {
  required TintTarget target,
  required TextTint? tint,
  String placeholder = 'text',
}) {
  for (final m in tintPattern.allMatches(text)) {
    final touched = start == end
        ? m.start < start && start < m.end
        : m.start < end && start < m.end;
    if (touched) {
      start = m.start < start ? m.start : start;
      end = m.end > end ? m.end : end;
    }
  }

  TextTints withTint(TextTints old) => switch (target) {
    TintTarget.text => (text: tint, background: old.background),
    TintTarget.background => (text: old.text, background: tint),
  };

  String paintWords(String words) {
    final core = words.trim();
    if (core.isEmpty || tint == null) {
      return words;
    }
    final lead = words.indexOf(core);
    return words.replaceRange(
      lead,
      lead + core.length,
      _token(core, withTint((text: null, background: null))),
    );
  }

  String paintLine(String line, {required bool whole}) {
    final from = whole ? _lineMarkers.firstMatch(line)!.end : 0;
    final out = StringBuffer(line.substring(0, from));
    var at = from;
    for (final m in _unpaintable.allMatches(line, from)) {
      out.write(paintWords(line.substring(at, m.start)));
      final held = m.group(0)!;
      final tinted = tintPattern.firstMatch(held);
      out.write(
        tinted == null
            ? held
            : _token(tinted.group(1)!, withTint(parseTints(tinted.group(2)!))),
      );
      at = m.end;
    }
    out.write(paintWords(line.substring(at)));
    return out.toString();
  }

  if (start == end && tint == null) {
    return (text: text, start: start, end: end);
  }

  final selected = start == end ? placeholder : text.substring(start, end);
  final opensLine = start == 0 || text[start - 1] == '\n';
  final lines = selected.split('\n');
  final painted = [
    for (final (i, line) in lines.indexed)
      paintLine(line, whole: i > 0 || opensLine),
  ].join('\n');

  // One stretch: select its words, so typing replaces them and not the syntax.
  final only = tintPattern.firstMatch(painted);
  final words = only != null && only.start == 0 && only.end == painted.length;
  return (
    text: text.replaceRange(start, end, painted),
    start: words ? start + 1 : start,
    end: words ? start + 1 + only.group(1)!.length : start + painted.length,
  );
}
