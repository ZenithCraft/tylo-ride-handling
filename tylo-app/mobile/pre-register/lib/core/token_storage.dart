import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Credential storage.
///
/// Backed by the iOS Keychain and Android EncryptedSharedPreferences. The
/// refresh token is long-lived and grants new sessions, so it must never sit
/// in plain SharedPreferences.
///
/// Every read is fault-tolerant. Secure storage can fail for reasons that have
/// nothing to do with the app being wrong:
///
///   • web — values encrypted under a key the browser no longer has throw
///     `OperationError` from SubtleCrypto
///   • iOS — the Keychain is unreadable before first unlock under the
///     `first_unlock` accessibility we request
///   • either — a reinstall or OS migration can leave undecryptable data
///
/// In all of those cases the right outcome is "there is no session", not a
/// crash on the first screen of the app. A failed read clears the offending
/// entries so the next launch starts clean.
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
    try {
      await Future.wait([
        _storage.write(key: _accessKey, value: accessToken),
        _storage.write(key: _refreshKey, value: refreshToken),
      ]);
    } catch (e) {
      // The session still works for this run; it just will not survive a
      // restart. Better than failing a sign-in that otherwise succeeded.
      debugPrint('[storage] could not persist session: $e');
    }
  }

  Future<String?> readRefreshToken() => _read(_refreshKey);

  Future<String?> restore() async => _cachedAccess = await _read(_accessKey);

  Future<void> clear() async {
    _cachedAccess = null;
    await _delete();
  }

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      debugPrint('[storage] unreadable credentials, clearing: $e');
      await _delete();
      return null;
    }
  }

  Future<void> _delete() async {
    try {
      await Future.wait([
        _storage.delete(key: _accessKey),
        _storage.delete(key: _refreshKey),
      ]);
    } catch (e) {
      debugPrint('[storage] could not clear credentials: $e');
    }
  }
}
