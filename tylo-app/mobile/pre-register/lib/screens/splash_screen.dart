import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Shown while [AppState.bootstrap] restores credentials and asks the server
/// where the driver belongs. The router holds here until that answer arrives.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: TyloBrand.defaultColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'TYLO',
              style: TextStyle(
                color: TyloText.inverse,
                fontSize: TyloFontSize.huge2,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
            SizedBox(height: TyloSpacing.x2xl),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(color: TyloText.inverse, strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
