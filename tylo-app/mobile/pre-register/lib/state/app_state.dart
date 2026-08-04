import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/preferences.dart';
import '../core/push_service.dart';
import '../core/token_storage.dart';
import '../data/repositories.dart';
import '../models/app_config.dart';
import '../models/preregistration.dart';

enum SessionPhase { starting, signedOut, signedIn }

/// Application state the router reads.
///
/// Deliberately thin: it holds the session phase and the server's view of the
/// application, and nothing else. Screens own their own form state. The one
/// rule that matters is that [prereg] is never inferred locally — it is
/// whatever the server last said, so resuming lands where the server says.
class AppState extends ChangeNotifier {
  AppState({
    required this.baseUrl,
    PushService? pushService,
    AppPreferences? appPreferences,
  })  : push = pushService ?? StubPushService(),
        preferences = appPreferences ?? AppPreferences() {
    tokens = TokenStorage();
    api = ApiClient(
      baseUrl: baseUrl,
      tokens: tokens,
      onUnauthorised: _forceSignOut,
      onUpgradeRequired: () {
        if (!_upgradeRequired) {
          _upgradeRequired = true;
          notifyListeners();
        }
      },
    );
    auth = AuthRepository(api, tokens);
    prereg = PreregistrationRepository(api);
    documents = DocumentsRepository(api);
    devices = DevicesRepository(api);
    appConfig = AppConfigRepository(api);
    account = AccountRepository(api);

    // A rotated token is useless to the server until it is re-registered, and
    // rotation happens silently — on reinstall, restore, or at the platform's
    // discretion. Missing it means a driver who never hears about launch.
    _tokenRefresh = push.onTokenRefresh.listen(_registerDevice);
  }

  final String baseUrl;

  late final TokenStorage tokens;
  late final ApiClient api;
  late final AuthRepository auth;
  late final PreregistrationRepository prereg;
  late final DocumentsRepository documents;
  late final DevicesRepository devices;
  late final AppConfigRepository appConfig;
  late final AccountRepository account;

  final PushService push;
  final AppPreferences preferences;
  StreamSubscription<String>? _tokenRefresh;
  String? _registeredToken;

  SessionPhase _phase = SessionPhase.starting;
  PreregistrationState? _application;
  AppConfig? _config;
  bool _upgradeRequired = false;
  String? _lastError;

  SessionPhase get phase => _phase;
  PreregistrationState? get application => _application;

  /// Server-supplied content: membership pricing, eligibility, launch
  /// progress. Null until it loads; screens render a placeholder rather than
  /// blocking, since none of it gates the application itself.
  AppConfig? get config => _config;
  bool get upgradeRequired => _upgradeRequired;
  String? get lastError => _lastError;

  /// How long the splash stays up regardless of how fast bootstrap finishes.
  ///
  /// Matches the 1500ms hold in the design. It is a *minimum*, not a timer:
  /// navigating on a fixed delay would race the bootstrap request and land the
  /// driver on the wrong screen whenever the network is slower than the
  /// animation.
  static const splashMinimumDuration = Duration(milliseconds: 1500);

  /// Called once at launch. Restores credentials, then asks the server where
  /// the driver actually is.
  Future<void> bootstrap() async {
    final startedAt = DateTime.now();

    // Runs alongside session resolution rather than after it — the splash hold
    // is dead time otherwise, and neither depends on the other.
    unawaited(loadConfig());

    try {
      await _resolveSession();
    } catch (e) {
      // Last line of defence. Anything unhandled here would otherwise leave
      // the app stuck on the splash forever, since the router only moves when
      // the phase changes. Signed out is always a recoverable state.
      debugPrint('[bootstrap] failed, treating as signed out: $e');
      _phase = SessionPhase.signedOut;
    }

    final remaining = splashMinimumDuration - DateTime.now().difference(startedAt);
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);

    notifyListeners();
  }

  /// Loads server-supplied content.
  ///
  /// Fire-and-forget by design: pricing and eligibility copy are informational,
  /// so a failure here must never delay the splash or block the application.
  /// The screens that use it show a placeholder until it arrives.
  Future<void> loadConfig() async {
    try {
      _config = await appConfig.fetch();
      notifyListeners();
    } catch (e) {
      debugPrint('[config] load failed: $e');
    }
  }

  Future<void> _resolveSession() async {
    final token = await tokens.restore();
    if (token == null) {
      _phase = SessionPhase.signedOut;
      return;
    }

    try {
      _application = await prereg.fetch();
      _phase = SessionPhase.signedIn;
    } on ApiException catch (e) {
      // 401 has already been handled by the client's refresh path; anything
      // still failing here means there is no usable session.
      if (e.isUnauthorised) {
        await tokens.clear();
        _phase = SessionPhase.signedOut;
      } else {
        _lastError = e.message;
        _phase = SessionPhase.signedIn;
      }
    } on NetworkException {
      // Offline at launch with a stored session: stay signed in and let the
      // screen show its cached/offline state rather than bouncing to sign-in.
      _phase = SessionPhase.signedIn;
    }
  }

  /// Re-reads the server's view. Every mutation returns the new state, so most
  /// callers should prefer [apply] over an extra round trip.
  Future<void> refresh() async {
    try {
      _application = await prereg.fetch();
      _lastError = null;
    } on ApiException catch (e) {
      _lastError = e.message;
    } on NetworkException catch (e) {
      _lastError = e.message;
    }
    notifyListeners();
  }

  /// Adopts the state returned by a mutation.
  void apply(PreregistrationState next) {
    _application = next;
    _lastError = null;
    notifyListeners();
  }

  Future<void> onSignedIn() async {
    _phase = SessionPhase.signedIn;
    await refresh();
    // If permission was already granted on a previous install or session,
    // re-register silently — no prompt, no screen.
    unawaited(enablePush(prompt: false));
  }

  /// Whether the soft prompt still needs to be shown after submission.
  Future<bool> shouldPromptForPush() async =>
      !await preferences.hasBeenPromptedForPush();

  /// Requests permission if needed, then registers this device.
  ///
  /// Returns whether push ended up enabled. [prompt] is false on the silent
  /// path, where the OS dialog must not be raised.
  Future<bool> enablePush({bool prompt = true}) async {
    if (prompt) await preferences.markPromptedForPush();

    try {
      final granted = prompt ? await push.requestPermission() : true;
      if (!granted) return false;

      final token = await push.getToken();
      if (token == null) return false;

      await _registerDevice(token);
      return true;
    } catch (e) {
      // Push is a nice-to-have at this point in the journey; failing to
      // register must never block a driver from reaching the waitlist.
      debugPrint('[push] registration failed: $e');
      return false;
    }
  }

  Future<void> declinePush() => preferences.markPromptedForPush();

  Future<void> _registerDevice(String token) async {
    final info = await PackageInfo.fromPlatform();

    await devices.register(
      token: token,
      platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      locale: PlatformDispatcher.instance.locale.languageCode,
      appVersion: info.version,
    );

    _registeredToken = token;
  }

  Future<void> signOut() async {
    // Deregister first: once the session is gone the endpoint would reject
    // us, and a token left behind means launch notifications going to a phone
    // that is no longer signed in.
    final token = _registeredToken;
    if (token != null) {
      await devices.unregister(token).catchError((_) {});
      _registeredToken = null;
    }

    await auth.logout();
    _application = null;
    _phase = SessionPhase.signedOut;
    notifyListeners();
  }

  Future<void> _forceSignOut() async {
    await tokens.clear();
    _application = null;
    _phase = SessionPhase.signedOut;
    notifyListeners();
  }

  @override
  void dispose() {
    _tokenRefresh?.cancel();
    api.dispose();
    super.dispose();
  }
}
