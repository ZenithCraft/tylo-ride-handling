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

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    // Placeholder. The wordmark is vector artwork inside the Figma file and
    // has not been exported yet — drop the asset in and swap this out.
    return const Text(
      'Tylo',
      style: TextStyle(
        fontFamily: TyloFontFamily.primaryFont,
        fontSize: TyloFontSize.huge2,
        fontWeight: FontWeight.w800,
        color: TyloText.inverse,
        letterSpacing: -1,
      ),
    );
  }
}
