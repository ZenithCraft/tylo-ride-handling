import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small non-secret flags.
///
/// Backed by the same secure store as credentials rather than pulling in
/// shared_preferences for two booleans. Nothing here is sensitive; it is
/// simply the storage that already exists.
///
/// Reads are fault-tolerant for the same reasons as [TokenStorage] — an
/// undecryptable value must not crash launch. Failing to "false" means the
/// driver is asked about notifications one extra time, which is a far better
/// outcome than a white screen.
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
  Future<bool> hasBeenPromptedForPush() async {
    try {
      return await _storage.read(key: _pushPromptedKey) == 'true';
    } catch (e) {
      debugPrint('[prefs] unreadable, assuming not prompted: $e');
      return false;
    }
  }

  Future<void> markPromptedForPush() async {
    try {
      await _storage.write(key: _pushPromptedKey, value: 'true');
    } catch (e) {
      debugPrint('[prefs] could not persist push prompt: $e');
    }
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _pushPromptedKey);
    } catch (e) {
      debugPrint('[prefs] could not clear: $e');
    }
  }
}
