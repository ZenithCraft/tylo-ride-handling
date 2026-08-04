import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tylo_driver/core/preferences.dart';
import 'package:tylo_driver/core/token_storage.dart';

/// Reproduces the failure seen on Flutter web: SubtleCrypto throws
/// `OperationError` when a stored value cannot be decrypted with the key the
/// browser currently has. The same shape occurs on iOS when the Keychain is
/// read before first unlock.
class _ThrowingStorage implements FlutterSecureStorage {
  int deletes = 0;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      throw Exception('OperationError');

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      throw Exception('OperationError');

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    deletes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('TokenStorage', () {
    // The bug: an unreadable value crashed launch instead of signing the
    // driver out. A white screen on first open is unrecoverable for a user.
    test('treats unreadable credentials as no session', () async {
      final storage = _ThrowingStorage();
      final tokens = TokenStorage(storage);

      expect(await tokens.restore(), isNull);
      expect(await tokens.readRefreshToken(), isNull);
    });

    test('clears the bad entries so the next launch is clean', () async {
      final storage = _ThrowingStorage();
      await TokenStorage(storage).restore();

      expect(storage.deletes, greaterThan(0));
    });

    // A sign-in that worked should not fail because persistence did; the
    // session simply will not survive a restart.
    test('a failed write does not throw', () async {
      final tokens = TokenStorage(_ThrowingStorage());

      await tokens.save(accessToken: 'a', refreshToken: 'r');
      expect(tokens.accessToken, 'a');
    });
  });

  group('AppPreferences', () {
    test('assumes not prompted when unreadable', () async {
      expect(
        await AppPreferences(_ThrowingStorage()).hasBeenPromptedForPush(),
        isFalse,
      );
    });

    test('a failed write does not throw', () async {
      await AppPreferences(_ThrowingStorage()).markPromptedForPush();
    });
  });
}
