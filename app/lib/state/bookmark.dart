import '../models/note.dart';
import '../util/linkify.dart';

/// A note shown as a bookmark: the link it saves, the title it leads with
/// (empty when the title is the link itself), and whatever was written under
/// it.
typedef Bookmark = ({String url, String title, String body});

/// The bookmark a note reads as, or null when it is an ordinary note.
///
/// A bookmark is not a stored kind but a way of showing a text or markdown
/// note whose only link stands alone: as the whole title, or as the first
/// line of its text. Pasting a link therefore makes one, and writing a second
/// link, or anything beside the first, makes it a note again, with nothing to
/// convert or sync. Text under the link, such as a server-written page
/// summary, stays the bookmark's body rather than undoing it.
Bookmark? bookmarkOf(Note note) {
  if (note.kind != NoteKind.text && note.kind != NoteKind.markdown) {
    return null;
  }

  // Pictures make it a photo note with a link, not a bookmark.
  if (note.attachments.isNotEmpty) {
    return null;
  }

  final title = note.title.trim();
  final content = note.content.trim();
  final titleUrls = findUrls(title);
  final contentUrls = findUrls(content);
  if (titleUrls.length + contentUrls.length != 1) {
    return null;
  }

  // https://example.com  <- the title
  // What it is about.    <- the body
  if (titleUrls.isNotEmpty) {
    final link = titleUrls.single;
    if (link.start != 0 || link.end != title.length) {
      return null;
    }
    return (url: link.url, title: '', body: content);
  }

  // Title (optional)
  // https://example.com  <- first line of the text
  // What it is about.    <- the body
  final link = contentUrls.single;
  final lineEnd = content.indexOf('\n');
  final firstLineEnd = lineEnd < 0 ? content.length : lineEnd;
  if (link.start != 0 ||
      content.substring(0, firstLineEnd).trim().length != link.end) {
    return null;
  }
  return (
    url: link.url,
    title: note.title,
    body: content.substring(firstLineEnd).trim(),
  );
}
