part of 'api_client.dart';

/// Opens the live-sync and chat sockets. Production passes
/// [WebSocketChannel.connect]; tests substitute a channel they can drive.
typedef WebSocketChannelFactory = WebSocketChannel Function(Uri uri);

/// Fire-and-forget cleanup. Cancelling a subscription or closing a sink that
/// never finished connecting can itself fail, and an unhandled rejection there
/// would be one more line in the very log storm the reconnect logic exists to
/// avoid. Nothing downstream cares whether teardown succeeded.
void _ignoreFailure(Future<void>? work) {
  work?.then<void>((_) {}, onError: (Object _) {});
}

/// Wraps a client so no request can hang forever. A phone that is connected to
/// a network with no route to the server may otherwise wait for the operating
/// system's much longer socket timeout before the app can report offline.
class _TimeoutClient extends http.BaseClient {
  _TimeoutClient(this._inner, this.timeout);

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request).timeout(timeout);

  @override
  void close() => _inner.close();
}

/// Shared HTTP/WebSocket transport concerns. Domain methods remain on
/// [ApiClient], while URL construction, authentication, timeout handling, and
/// response decoding have one focused implementation.
abstract class _ApiTransport {
  _ApiTransport({
    required this.baseUrl,
    required Duration requestTimeout,
    required Duration aiRequestTimeout,
    required this.probeTimeout,
    http.Client? httpClient,
    WebSocketChannelFactory? webSocketFactory,
  }) : _uploadClient = httpClient ?? http.Client(),
       _webSocketFactory = webSocketFactory ?? WebSocketChannel.connect {
    _client = _TimeoutClient(_uploadClient, requestTimeout);
    _aiClient = _TimeoutClient(_uploadClient, aiRequestTimeout);
  }

  String baseUrl;
  final Duration probeTimeout;
  final http.Client _uploadClient;
  final WebSocketChannelFactory _webSocketFactory;
  late final http.Client _client;

  /// For requests a model answers, which take far longer than the rest.
  late final http.Client _aiClient;

  /// Session token; set by the auth store after sign-in.
  String? token;

  /// Invoked when the current server rejects the active session.
  VoidCallback? onUnauthorized;

  Uri _uri(String path) => Uri.parse('$baseUrl/api$path');

  Map<String, String> _headers({bool json = true}) => {
    if (json) 'content-type': 'application/json',
    if (token != null) 'authorization': 'Bearer $token',
  };

  Uri _webSocketUri(String path) {
    final httpUri = _uri(path);
    final scheme = switch (httpUri.scheme) {
      'https' => 'wss',
      'http' => 'ws',
      _ => throw FormatException('backend URL must use http or https'),
    };
    return httpUri.replace(scheme: scheme);
  }

  /// The returned channel is not connected yet; await its `ready` before
  /// writing to the sink.
  WebSocketChannel _connectWebSocket(String path) =>
      _webSocketFactory(_webSocketUri(path));

  Future<void> checkConnection() => checkConnectionAt(baseUrl);

  /// [checkConnection] against a server that may not be the active one yet.
  /// Another web service answering there does not count.
  Future<void> checkConnectionAt(String otherBaseUrl) async {
    final response = await _client
        .get(Uri.parse('$otherBaseUrl/api/health'))
        .timeout(probeTimeout);
    final health = _decode(response, authed: false);
    if (health is! Map || health['ok'] is! bool) {
      throw FormatException('not a Skippy server: $otherBaseUrl');
    }
  }

  // One authenticated JSON request on the timeout-bounded client, decoded.
  // A [body] is sent as JSON.

  Future<dynamic> _get(String path) async =>
      _decode(await _client.get(_uri(path), headers: _headers()));

  Future<dynamic> _post(String path, [Object? body]) async => _decode(
    await _client.post(_uri(path), headers: _headers(), body: _json(body)),
  );

  Future<dynamic> _put(String path, [Object? body]) async => _decode(
    await _client.put(_uri(path), headers: _headers(), body: _json(body)),
  );

  Future<dynamic> _patch(String path, [Object? body]) async => _decode(
    await _client.patch(_uri(path), headers: _headers(), body: _json(body)),
  );

  Future<dynamic> _delete(String path, [Object? body]) async => _decode(
    await _client.delete(_uri(path), headers: _headers(), body: _json(body)),
  );

  /// A POST a model answers, on the AI timeout. Completing [abort] drops it,
  /// and it then throws [http.RequestAbortedException].
  Future<dynamic> _postToAi(
    String path,
    Object? body, {
    Future<void>? abort,
  }) async {
    final request = http.AbortableRequest(
      'POST',
      _uri(path),
      abortTrigger: abort,
    )..headers.addAll(_headers());
    if (_json(body) case final String json) {
      request.body = json;
    }
    return _decode(
      await http.Response.fromStream(await _aiClient.send(request)),
    );
  }

  /// A kept-alive response starts before its outcome is known, so a failure
  /// arrives under a 200 with its status in the body:
  /// `{"error": …, "status": 502}`.
  static void _throwLateError(Object? data) {
    if (data case {'error': final String error, 'status': final int status}) {
      throw ApiException(status, jsonEncode({'error': error}));
    }
  }

  static String? _json(Object? body) => body == null ? null : jsonEncode(body);

  dynamic _decode(
    http.Response response, {
    bool authed = true,
    String? requestToken,
  }) {
    final authorization = response.request?.headers['authorization'];
    final sentToken =
        requestToken ??
        (authorization != null && authorization.startsWith('Bearer ')
            ? authorization.substring('Bearer '.length)
            : null);
    final requestUrl = response.request?.url.toString();
    final currentApiBase = _uri('/').toString();
    final currentServer =
        requestUrl == null || requestUrl.startsWith(currentApiBase);
    if (response.statusCode == 401 &&
        authed &&
        currentServer &&
        sentToken != null &&
        sentToken == token) {
      onUnauthorized?.call();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, response.body);
    }
    if (response.body.isEmpty) return null;
    return jsonDecode(utf8.decode(response.bodyBytes));
  }
}
