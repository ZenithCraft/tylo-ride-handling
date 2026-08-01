import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Credential storage.
///
/// Backed by the iOS Keychain and Android EncryptedSharedPreferences. The
/// refresh token is long-lived and grants new sessions, so it must never sit
/// in plain SharedPreferences.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  final FlutterSecureStorage _storage;

  static const _accessKey = 'tylo.access_token';
  static const _refreshKey = 'tylo.refresh_token';

  String? _cachedAccess;

  /// Kept in memory as well as on disk: the access token is read on every
  /// request, and a Keychain hit per call is needless latency.
  String? get accessToken => _cachedAccess;

  Future<void> save({required String accessToken, required String refreshToken}) async {
    _cachedAccess = accessToken;
    await Future.wait([
      _storage.write(key: _accessKey, value: accessToken),
      _storage.write(key: _refreshKey, value: refreshToken),
    ]);
  }

  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  Future<String?> restore() async {
    _cachedAccess = await _storage.read(key: _accessKey);
    return _cachedAccess;
  }

  Future<void> clear() async {
    _cachedAccess = null;
    await Future.wait([
      _storage.delete(key: _accessKey),
      _storage.delete(key: _refreshKey),
    ]);
  }
}
