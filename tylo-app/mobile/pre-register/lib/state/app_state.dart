import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/token_storage.dart';
import '../data/repositories.dart';
import '../models/preregistration.dart';

enum SessionPhase { starting, signedOut, signedIn }

/// Application state the router reads.
///
/// Deliberately thin: it holds the session phase and the server's view of the
/// application, and nothing else. Screens own their own form state. The one
/// rule that matters is that [prereg] is never inferred locally — it is
/// whatever the server last said, so resuming lands where the server says.
class AppState extends ChangeNotifier {
  AppState({required this.baseUrl}) {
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
    account = AccountRepository(api);
  }

  final String baseUrl;

  late final TokenStorage tokens;
  late final ApiClient api;
  late final AuthRepository auth;
  late final PreregistrationRepository prereg;
  late final DocumentsRepository documents;
  late final AccountRepository account;

  SessionPhase _phase = SessionPhase.starting;
  PreregistrationState? _application;
  bool _upgradeRequired = false;
  String? _lastError;

  SessionPhase get phase => _phase;
  PreregistrationState? get application => _application;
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

    await _resolveSession();

    final remaining = splashMinimumDuration - DateTime.now().difference(startedAt);
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);

    notifyListeners();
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
  }

  Future<void> signOut() async {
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
    api.dispose();
    super.dispose();
  }
}
