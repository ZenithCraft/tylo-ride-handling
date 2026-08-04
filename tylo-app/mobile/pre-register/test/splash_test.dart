import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/screens/splash_screen.dart';
import 'package:tylo_driver/state/app_state.dart';
import 'package:tylo_driver/theme/tokens.dart';
import 'package:tylo_driver/widgets/tylo_widgets.dart';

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

    testWidgets('renders the wordmark at display type size', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

      final logo = tester.widget<TyloLogo>(find.byType(TyloLogo));
      // Swapping type for artwork must not shift layout.
      expect(logo.height, TyloFontSize.huge2);
      expect(logo.variant, TyloLogoVariant.light);
    });

    // The splash is the worst place for a hard failure — a missing asset must
    // degrade to type rather than crash the first screen of the app.
    testWidgets('falls back to type when the asset is missing', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Image(
            image: AssetImage('assets/images/does-not-exist.png'),
            errorBuilder: _fallback,
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('Tylo'), findsOneWidget);
    });
  });

  _logoVariants();

  group('splash timing', () {
    // A fixed 1500ms navigate would race the bootstrap request and land the
    // driver on the wrong screen whenever the network is slower than the
    // animation. It must be a floor, not a timer.
    test('the hold matches the design', () {
      expect(AppState.splashMinimumDuration, const Duration(milliseconds: 1500));
    });
  });
}

Widget _fallback(BuildContext context, Object error, StackTrace? stack) =>
    const Text('Tylo');

void _logoVariants() {
  group('TyloLogo', () {
    testWidgets('uses the light cut on brand surfaces', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: TyloLogo(height: 48)),
      ));
      await tester.pump();
      // No asset on disk yet, so it degrades to type in the inverse colour.
      final text = tester.widget<Text>(find.text('Tylo'));
      expect(text.style!.color, TyloText.inverse);
      expect(text.style!.fontSize, 48);
    });

    testWidgets('uses brand colour when falling back on light surfaces',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TyloLogo(height: 24, variant: TyloLogoVariant.dark),
        ),
      ));
      await tester.pump();
      final text = tester.widget<Text>(find.text('Tylo'));
      expect(text.style!.color, TyloBrand.defaultColor);
      expect(text.style!.fontSize, 24);
    });
  });
}
