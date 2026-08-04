import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small non-secret flags.
///
/// Backed by the same secure store as credentials rather than pulling in
/// shared_preferences for two booleans. Nothing here is sensitive; it is
/// simply the storage that already exists.
class AppPreferences {
  AppPreferences([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _pushPromptedKey = 'tylo.push_prompted';

  /// Whether the driver has already seen the push soft prompt.
  ///
  /// iOS allows exactly one system permission dialog per install — once it is
  /// dismissed the app cannot raise it again. Asking a second time would show
  /// a soft prompt that leads nowhere, so it is asked once and remembered.
  Future<bool> hasBeenPromptedForPush() async =>
      await _storage.read(key: _pushPromptedKey) == 'true';

  Future<void> markPromptedForPush() =>
      _storage.write(key: _pushPromptedKey, value: 'true');

  Future<void> clear() => _storage.delete(key: _pushPromptedKey);
}
