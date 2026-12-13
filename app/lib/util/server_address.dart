/// How the sign-in screen reads a server address someone typed or pasted.
library;

final _scheme = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*://');
final _trailingSlashes = RegExp(r'/+$');
final _whitespace = RegExp(r'\s');

/// The addresses to try for [input], best first, or none when it is not a
/// web address. Query and fragment are dropped. With a path, the bare origin
/// comes first (a link to a page on the server, such as a shared note), then
/// the path as given (a server under a sub-path). With no scheme, https comes
/// before http, which a server on a home network often only speaks:
///
///   notes.example.com/s/8f2a?x=1  ->  https://notes.example.com
///                                     https://notes.example.com/s/8f2a
///                                     http://notes.example.com
///                                     http://notes.example.com/s/8f2a
List<String> serverCandidates(String input) {
  final trimmed = input.trim();
  // Uri would percent-encode a space into the host; no address has one.
  if (trimmed.isEmpty || _whitespace.hasMatch(trimmed)) {
    return const [];
  }

  if (_scheme.hasMatch(trimmed)) {
    return _addressesOf(trimmed);
  }
  final secure = _addressesOf('https://$trimmed');
  if (secure.isEmpty) {
    return const [];
  }
  return [...secure, ..._addressesOf('http://$trimmed')];
}

/// The origin of [url], then its path when it has one.
List<String> _addressesOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    return const [];
  }

  final origin = uri.origin;
  final path = uri.path.replaceAll(_trailingSlashes, '');
  if (path.isEmpty) {
    return [origin];
  }
  return [origin, '$origin$path'];
}

/// [url] without its scheme or trailing slashes, for display.
String displayServerUrl(String url) => url
    .replaceFirst(RegExp('^https?://'), '')
    .replaceFirst(_trailingSlashes, '');
