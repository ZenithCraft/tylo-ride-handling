import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Brand moment on launch.
///
/// Held for at least `AppState.splashMinimumDuration` while credentials are
/// restored and the server is asked where this driver belongs. The router
/// leaves only once both the minimum has elapsed and that answer has arrived,
/// so a slow network shows a deliberate pause rather than a flash of the
/// wrong screen.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  /// `linear-gradient(270deg, #7733F6 0%, #5109DD 99.99%)`
  ///
  /// A CSS angle of 270deg points west, so the 0% stop sits on the right edge
  /// and the final stop on the left — hence centerRight → centerLeft.
  static const gradient = LinearGradient(
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
    colors: [TyloPalette.primaryBase, TyloPalette.primary900],
  );

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: SizedBox.expand(child: Center(child: _Wordmark())),
      ),
    );
  }
}

/// The TYLO wordmark.
///
/// Falls back to type if the asset is absent rather than throwing: a missing
/// image would otherwise crash the very first screen of the app, and the
/// splash is the one place a hard failure is least recoverable.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  static const assetPath = 'assets/images/logo.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: 260,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Text(
        'Tylo',
        style: TextStyle(
          fontFamily: TyloFontFamily.primaryFont,
          fontSize: TyloFontSize.huge2,
          fontWeight: FontWeight.w800,
          color: TyloText.inverse,
          letterSpacing: -1,
        ),
      ),
    );
  }
}
