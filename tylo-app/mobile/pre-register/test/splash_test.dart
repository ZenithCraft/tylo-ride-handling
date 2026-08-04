import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/screens/splash_screen.dart';
import 'package:tylo_driver/state/app_state.dart';
import 'package:tylo_driver/theme/tokens.dart';

void main() {
  group('SplashScreen', () {
    testWidgets('paints the brand gradient right-to-left', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

      final decorated = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(SplashScreen),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      final gradient =
          (decorated.decoration as BoxDecoration).gradient! as LinearGradient;

      // linear-gradient(270deg, …) points west: 0% on the right, 100% left.
      expect(gradient.begin, Alignment.centerRight);
      expect(gradient.end, Alignment.centerLeft);
      expect(gradient.colors, [TyloPalette.primaryBase, TyloPalette.primary900]);
    });

    testWidgets('shows the wordmark', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
      expect(find.text('Tylo'), findsOneWidget);
    });
  });

  group('splash timing', () {
    // A fixed 1500ms navigate would race the bootstrap request and land the
    // driver on the wrong screen whenever the network is slower than the
    // animation. It must be a floor, not a timer.
    test('the hold matches the design', () {
      expect(AppState.splashMinimumDuration, const Duration(milliseconds: 1500));
    });
  });
}
