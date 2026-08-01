import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'api_exception.dart';
import 'token_storage.dart';

typedef UnauthorisedHandler = Future<void> Function();
typedef UpgradeHandler = void Function();

/// The single way this app talks to the backend.
///
/// Responsibilities kept here rather than in callers: bearer auth, one-shot
/// refresh-and-retry on 401, the `x-app-version` header that drives the
/// server's forced-upgrade gate, and translating the error envelope into
/// [ApiException].
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.tokens,
    http.Client? httpClient,
    this.onUnauthorised,
    this.onUpgradeRequired,
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final TokenStorage tokens;
  final http.Client _http;

  /// Called when refreshing fails — the session is gone, sign the driver out.
  final UnauthorisedHandler? onUnauthorised;

  /// Called on 426 so the app can show the blocking update screen.
  final UpgradeHandler? onUpgradeRequired;

  String? _appVersion;
  Future<bool>? _refreshInFlight;

  Future<String> get _version async =>
      _appVersion ??= (await PackageInfo.fromPlatform()).version;

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async =>
      _send('GET', path, query: query);

  Future<Map<String, dynamic>> post(String path, {Object? body}) async =>
      _send('POST', path, body: body);

  Future<Map<String, dynamic>> put(String path, {Object? body}) async =>
      _send('PUT', path, body: body);

  Future<Map<String, dynamic>> patch(String path, {Object? body}) async =>
      _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> delete(String path, {Object? body}) async =>
      _send('DELETE', path, body: body);

  /// Lists are common enough that callers should not each unwrap them.
  Future<List<dynamic>> getList(String path, {Map<String, String>? query}) async {
    final res = await _send('GET', path, query: query, expectList: true);
    return res['data'] as List<dynamic>;
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool expectList = false,
    bool isRetry = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-app-version': await _version,
      if (tokens.accessToken != null) 'Authorization': 'Bearer ${tokens.accessToken}',
    };

    http.Response res;
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _http.send(request).timeout(const Duration(seconds: 30));
      res = await http.Response.fromStream(streamed);
    } on SocketException {
      throw NetworkException();
    } on TimeoutException {
      throw NetworkException('The request timed out. Try again.');
    }

    // A stale access token is normal — refresh once, then replay. Guarded so
    // concurrent 401s trigger a single refresh rather than a stampede.
    if (res.statusCode == 401 && !isRetry) {
      final refreshed = await _refreshOnce();
      if (refreshed) {
        return _send(method, path, body: body, query: query, expectList: expectList, isRetry: true);
      }
      await onUnauthorised?.call();
    }

    return _decode(res, expectList: expectList);
  }

  Map<String, dynamic> _decode(http.Response res, {required bool expectList}) {
    final hasBody = res.body.isNotEmpty;
    final decoded = hasBody ? jsonDecode(res.body) : null;

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (decoded is List) return {'data': decoded};
      if (decoded is Map<String, dynamic>) return decoded;
      return const {};
    }

    final map = decoded is Map<String, dynamic> ? decoded : const <String, dynamic>{};
    final error = ApiException(
      statusCode: res.statusCode,
      code: map['code'] as String? ?? 'UNKNOWN',
      message: map['message'] as String? ?? 'Something went wrong. Please try again.',
      details: map['details'],
      requestId: map['requestId'] as String? ?? res.headers['x-request-id'],
    );

    if (error.requiresUpgrade) onUpgradeRequired?.call();
    throw error;
  }

  /// Concurrent 401s must trigger one refresh, not one per in-flight request.
  Future<bool> _refreshOnce() =>
      _refreshInFlight ??= _doRefresh().whenComplete(() => _refreshInFlight = null);

  Future<bool> _doRefresh() async {
    final refreshToken = await tokens.readRefreshToken();
    if (refreshToken == null) return false;

    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode != 200) return false;

      final map = jsonDecode(res.body) as Map<String, dynamic>;
      await tokens.save(
        accessToken: map['accessToken'] as String,
        refreshToken: map['refreshToken'] as String,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  void dispose() => _http.close();
}
