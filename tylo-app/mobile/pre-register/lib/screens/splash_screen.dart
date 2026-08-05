import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../widgets/tylo_widgets.dart';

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
        child: SizedBox.expand(child: Center(child: _AnimatedWordmark())),
      ),
    );
  }
}

/// Fades and settles the wordmark in over the first 700ms.
///
/// The screen is held for 1500ms regardless, so a static mark leaves the app
/// looking frozen for a second and a half. A short entrance makes the same
/// wait read as deliberate.
class _AnimatedWordmark extends StatefulWidget {
  const _AnimatedWordmark();

  @override
  State<_AnimatedWordmark> createState() => _AnimatedWordmarkState();
}

class _AnimatedWordmarkState extends State<_AnimatedWordmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  // Settles down to its resting size rather than growing into place, which
  // reads as arriving rather than inflating.
  late final Animation<double> _scale = Tween(begin: 1.08, end: 1.0).animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TyloLogo(height: TyloFontSize.huge2),
            const SizedBox(height: TyloSpacing.md),
            // The line the launch video opens on. On a screen held for a second
            // and a half, the mark alone leaves the driver reading nothing.
            Text(
              'Drive & Earn with TYLO',
              style: TyloType.bodyStrong.copyWith(
                color: TyloText.inverse,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

