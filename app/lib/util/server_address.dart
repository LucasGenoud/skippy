/// How the sign-in screen reads a server address someone typed or pasted.
library;

final _scheme = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*://');
final _trailingSlashes = RegExp(r'/+$');
final _whitespace = RegExp(r'\s');

/// A lone word, with no dot, scheme or port to say it is a machine's name.
final _loneWord = RegExp(r'^[^.:/?#]+(?:[/?#]|$)');
final _localhost = RegExp(r'^localhost(?:[/?#]|$)', caseSensitive: false);
final _domain = RegExp(
  '^[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?'
  r'(?:\.[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?)*$',
);
final _endsInNumber = RegExp(r'(?:^|\.)\d+$');
const _maxPort = 65535;

/// The addresses to try for [input], best first, or none when it is not
/// http(s), a domain or IP address, and optionally a port. Query and fragment are dropped. With a path, the bare origin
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
  if (_loneWord.hasMatch(trimmed) && !_localhost.hasMatch(trimmed)) {
    return const [];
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
      uri.userInfo.isNotEmpty ||
      uri.port > _maxPort ||
      !_isHost(uri.host)) {
    return const [];
  }

  final origin = uri.origin;
  final path = uri.path.replaceAll(_trailingSlashes, '');
  if (path.isEmpty) {
    return [origin];
  }
  return [origin, '$origin$path'];
}

/// Whether [host] is a domain, a machine's name or an IP address.
bool _isHost(String host) {
  // Uri only accepts a colon in a host it has read as an IPv6 address.
  if (host.contains(':')) {
    return true;
  }
  if (!_endsInNumber.hasMatch(host)) {
    return _domain.hasMatch(host);
  }
  try {
    Uri.parseIPv4Address(host);
    return true;
  } on FormatException {
    return false;
  }
}

/// [url] without its scheme or trailing slashes, for display.
String displayServerUrl(String url) => url
    .replaceFirst(RegExp('^https?://'), '')
    .replaceFirst(_trailingSlashes, '');
