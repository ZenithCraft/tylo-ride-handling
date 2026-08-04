import 'dart:async';

import 'package:flutter/foundation.dart';

/// Push notifications, behind an adapter.
///
/// The concrete FCM implementation is not wired yet: `firebase_messaging`
/// needs `google-services.json` and `GoogleService-Info.plist` at build time,
/// and adding the dependency before those exist breaks the Android build.
/// Everything above this interface — the opt-in flow, token registration,
/// deep links — is real, so landing FCM is one class and one line in
/// `AppState`.
///
/// Mirrors how the backend treats SMS: `SMS_PROVIDER=console` until Twilio
/// credentials arrive.
abstract class PushService {
  /// Shows the OS permission dialog. Returns whether push is now allowed.
  Future<bool> requestPermission();

  /// The device token, or null when permission was refused.
  Future<String?> getToken();

  /// Tokens rotate — on reinstall, restore, or at the platform's discretion.
  Stream<String> get onTokenRefresh;
}

/// Development stand-in. Reports a stable fake token so the registration path
/// can be exercised end to end against the real API.
class StubPushService implements PushService {
  final _refresh = StreamController<String>.broadcast();

  @override
  Future<bool> requestPermission() async {
    debugPrint('[push] permission requested (stub — always granted)');
    return true;
  }

  @override
  Future<String?> getToken() async {
    const token = 'stub-device-token-0000000000000000';
    debugPrint('[push] token: $token');
    return token;
  }

  @override
  Stream<String> get onTokenRefresh => _refresh.stream;

  void dispose() => _refresh.close();
}
