import 'dart:async';
import '../l10n/l10n.dart';

/// Plain-language explanation of a request that never reached the server's
/// application layer: DNS, TLS, routing and timeout failures.
///
/// On a self-hosted app this banner is usually the only diagnostic the person
/// signing in ever sees, so it names the host and says which link in the chain
/// broke instead of the one-size "can't reach the server".
///
/// The classification reads the exception's text rather than its type: the
/// interesting ones (`SocketException`, `HandshakeException`) live in
/// `dart:io`, which the web build cannot import, and the `http` package wraps
/// them in a `ClientException` whose message is the only thing left of the
/// original.
String describeConnectionFailure(Object error, String baseUrl) {
  final host = _hostOf(baseUrl);
  final text = error.toString();

  bool mentions(String needle) => text.toLowerCase().contains(needle);

  if (error is TimeoutException || mentions('timeout')) {
    return L10n.current.netTimeout(host);
  }
  if (mentions('failed host lookup') ||
      mentions('nodename nor servname') ||
      mentions('name or service not known') ||
      mentions('no address associated')) {
    return L10n.current.netLookup(host);
  }
  if (mentions('connection refused')) {
    return L10n.current.netRefused(host);
  }
  if (mentions('handshake') ||
      mentions('certificate') ||
      mentions('tls') && mentions('error')) {
    return L10n.current.netTls(host);
  }
  if (mentions('network is unreachable') ||
      mentions('no route to host') ||
      mentions('connection reset') ||
      mentions('connection closed') ||
      mentions('connection failed')) {
    return L10n.current.netUnreachable(host);
  }
  // Flutter web never sees the real cause: the browser reports a blocked or
  // failed fetch identically whether the server is down, the certificate is
  // untrusted, or CORS refused the response.
  if (mentions('xmlhttprequest') || mentions('failed to fetch')) {
    return L10n.current.netBrowser(host);
  }
  if (error is FormatException || mentions('formatexception')) {
    return L10n.current.netBadAddress;
  }
  return L10n.current.netGeneric(host);
}

/// The host to name in a message, falling back to whatever was configured when
/// it doesn't parse as a URL (which is itself worth showing).
String _hostOf(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  final host = uri?.host ?? '';
  if (host.isEmpty) return baseUrl.isEmpty ? L10n.current.theServer : baseUrl;
  return uri!.hasPort ? '$host:${uri.port}' : host;
}
