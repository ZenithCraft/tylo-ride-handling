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

void _logoVariants() {
  group('TyloLogo', () {
    // These assert the resolved asset rather than the missing-file fallback.
    // Whether the fallback renders depends on image-cache state carried
    // between tests, and the contract that matters here is "right cut, right
    // size" — a white mark on a light surface is invisible.
    testWidgets('uses the light cut on brand surfaces', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: TyloLogo(height: 48)),
      ));

      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, TyloLogo.lightAsset);
      expect(image.height, 48);
    });

    testWidgets('uses the dark cut on light surfaces', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TyloLogo(height: 24, variant: TyloLogoVariant.dark),
        ),
      ));

      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, TyloLogo.darkAsset);
      expect(image.height, 24);
    });
  });
}
