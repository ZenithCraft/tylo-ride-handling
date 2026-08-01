import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';

import 'router.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

/// Overridable at build time so one binary can point at dev, staging or
/// production without a code change:
///
///   flutter run --dart-define=API_BASE_URL=https://api.tylo.app/api/v1
const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Where the API lives when nothing was injected.
///
/// The host loopback address differs by platform, and getting it wrong fails
/// as a connection timeout rather than anything descriptive:
///   • web       — the browser is already on the host, so localhost is correct
///   • Android   — the emulator maps the host to 10.0.2.2
///   • iOS/macOS — the simulator shares the host network
String get _defaultBaseUrl {
  if (kIsWeb) return 'http://localhost:3000/api/v1';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000/api/v1';
  }
  return 'http://localhost:3000/api/v1';
}

String get apiBaseUrl =>
    _configuredBaseUrl.isNotEmpty ? _configuredBaseUrl : _defaultBaseUrl;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TyloDriverApp());
}

class TyloDriverApp extends StatefulWidget {
  const TyloDriverApp({super.key});

  @override
  State<TyloDriverApp> createState() => _TyloDriverAppState();
}

class _TyloDriverAppState extends State<TyloDriverApp> {
  late final AppState _state;
  late final _router = buildRouter(_state);

  @override
  void initState() {
    super.initState();
    _state = AppState(baseUrl: apiBaseUrl);
    // Restores credentials and asks the server where this driver belongs; the
    // router holds on the splash screen until that answer arrives.
    _state.bootstrap();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp.router(
        title: 'TYLO Driver',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: _router,
      ),
    );
  }
}
