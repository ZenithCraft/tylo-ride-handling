import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/core/preferences.dart';
import 'package:tylo_driver/core/push_service.dart';
import 'package:tylo_driver/state/app_state.dart';

/// In-memory stand-in so the prompt-once rule can be tested without a keystore.
class _FakePreferences implements AppPreferences {
  bool prompted = false;

  @override
  Future<bool> hasBeenPromptedForPush() async => prompted;

  @override
  Future<void> markPromptedForPush() async => prompted = true;

  @override
  Future<void> clear() async => prompted = false;
}

class _RecordingPush implements PushService {
  int permissionRequests = 0;
  bool grant = true;
  final _refresh = StreamController<String>.broadcast();

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return grant;
  }

  @override
  Future<String?> getToken() async => grant ? 'token-abc' : null;

  @override
  Stream<String> get onTokenRefresh => _refresh.stream;
}

void main() {
  late _FakePreferences prefs;
  late _RecordingPush push;
  late AppState state;

  setUp(() {
    prefs = _FakePreferences();
    push = _RecordingPush();
    state = AppState(
      baseUrl: 'http://localhost:3000/api/v1',
      pushService: push,
      appPreferences: prefs,
    );
  });

  group('push opt-in', () {
    test('is offered before the driver has been asked', () async {
      expect(await state.shouldPromptForPush(), isTrue);
    });

    // iOS allows one system dialog per install. Asking twice shows a soft
    // prompt that can no longer lead anywhere, which reads as broken.
    test('is not offered again once asked', () async {
      await state.declinePush();
      expect(await state.shouldPromptForPush(), isFalse);
    });

    test('declining records the ask without requesting permission', () async {
      await state.declinePush();
      expect(push.permissionRequests, 0);
      expect(prefs.prompted, isTrue);
    });

    test('a refused permission does not count as enabled', () async {
      push.grant = false;
      expect(await state.enablePush(), isFalse);
      // Still marked: the OS will not show the dialog again either.
      expect(prefs.prompted, isTrue);
    });

    // Registration hits the network; without a server it must fail soft rather
    // than trap the driver on the opt-in screen.
    test('a failed registration never blocks the driver', () async {
      expect(await state.enablePush(), isFalse);
    });

    test('the silent path does not raise the OS dialog', () async {
      await state.enablePush(prompt: false);
      expect(push.permissionRequests, 0);
      // and it must not consume the one-shot prompt
      expect(prefs.prompted, isFalse);
    });
  });
}
