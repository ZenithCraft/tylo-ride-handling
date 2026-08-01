/// A failure the backend described in its error envelope.
///
/// The API always answers with `{ statusCode, code, message, details?,
/// requestId? }`, so the app branches on [code] and shows [message]. Never
/// build user-facing copy from HTTP status alone — the backend's message is
/// already written for a driver to read.
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
    this.requestId,
  });

  final int statusCode;
  final String code;
  final String message;
  final Object? details;
  final String? requestId;

  /// The client is too old and must be updated before anything else works.
  bool get requiresUpgrade => statusCode == 426 || code == 'UPGRADE_REQUIRED';

  bool get isUnauthorised => statusCode == 401;
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => 'ApiException($statusCode $code): $message';
}

/// No usable network, or the request never reached the API.
class NetworkException implements Exception {
  NetworkException([this.message = 'No connection. Check your network and try again.']);
  final String message;

  @override
  String toString() => message;
}
