import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/models/preregistration.dart';
import 'package:tylo_driver/theme/tokens.dart';
import 'package:tylo_driver/widgets/tylo_widgets.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('TyloCard', () {
    // A 1px outline on every surface is what makes an interface read as a
    // wireframe. Elevation comes from the design file's shadow style instead.
    testWidgets('carries both a hairline and a shadow', (tester) async {
      await tester.pumpWidget(_wrap(const TyloCard(child: Text('x'))));

      final box = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .first;
      final decoration = box.decoration! as BoxDecoration;

      // The border alone reads as a wireframe and the shadow alone loses the
      // card's edge against white content inside it, so a resting card has to
      // have both.
      expect(decoration.boxShadow, isNotEmpty);
      expect(decoration.border, isNotNull);
      expect(decoration.color, TyloSurface.card);
    });

    testWidgets('highlighting tints the fill and thickens the border',
        (tester) async {
      await tester.pumpWidget(
        _wrap(const TyloCard(highlighted: true, child: Text('x'))),
      );

      final box = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .first;
      final decoration = box.decoration! as BoxDecoration;

      expect(decoration.color, TyloBrand.subtle);
      expect(
        (decoration.border! as Border).top.color,
        TyloBrand.defaultColor,
      );
      // A highlighted card is already distinguished by fill and outline;
      // adding elevation on top would make it float off the page.
      expect(decoration.boxShadow, isNull);
    });
  });

  group('TyloDocumentTile', () {
    // Replacing the row with a bare progress bar loses the driver's place and
    // hides which document is being sent.
    testWidgets('shows progress in place while uploading', (tester) async {
      await tester.pumpWidget(_wrap(const TyloDocumentTile(
        uploading: true,
        document: DocumentState(
          type: DocumentType.license,
          status: DocumentStatus.missing,
        ),
      )));

      expect(find.text("Driver's licence"), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      // The status pill is replaced while in flight, not stacked alongside.
      expect(find.text('Required'), findsNothing);
    });

    testWidgets('is not tappable mid-upload', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_wrap(TyloDocumentTile(
        uploading: true,
        onTap: () => taps++,
        document: const DocumentState(
          type: DocumentType.insurance,
          status: DocumentStatus.missing,
        ),
      )));

      await tester.tap(find.byType(TyloDocumentTile));
      expect(taps, 0);
    });
  });

  group('TyloErrorNotice', () {
    testWidgets('offers a way out when one is given', (tester) async {
      var retried = 0;
      await tester.pumpWidget(_wrap(
        TyloErrorNotice(message: 'No connection', onRetry: () => retried++),
      ));

      expect(find.text('No connection'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
    });

    testWidgets('omits retry when there is nothing to retry', (tester) async {
      await tester.pumpWidget(_wrap(const TyloErrorNotice(message: 'Bad code')));
      expect(find.text('Try again'), findsNothing);
    });
  });

  group('tokens', () {
    // Extracted from the design file's effect styles; the app had none until
    // they were emitted to Dart.
    test('shadows reached the Dart tokens', () {
      expect(TyloShadow.full, isNotEmpty);
      expect(TyloShadow.full.first.blurRadius, greaterThan(0));
    });
  });
}
