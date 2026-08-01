import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/models/preregistration.dart';
import 'package:tylo_driver/widgets/tylo_widgets.dart';

/// The JSON below is exactly what `GET /preregistration/me` returns. These
/// tests are the contract between the backend and this app's router — if the
/// shape drifts, the driver lands on the wrong screen.
void main() {
  group('PreregistrationState', () {
    test('parses a fresh draft application', () {
      final state = PreregistrationState.fromJson({
        'status': 'draft',
        'nextStep': 'personal_info',
        'completedSteps': <String>[],
        'documents': [
          {'type': 'license', 'status': 'missing'},
          {'type': 'insurance', 'status': 'missing'},
          {'type': 'registration', 'status': 'missing'},
        ],
        'waitlist': null,
        'referral': {'code': 'NZ3STWC6', 'invitedCount': 0},
      });

      expect(state.status, PreregStatus.draft);
      expect(state.isDraft, isTrue);
      expect(state.nextStep, OnboardingStep.personalInfo);
      expect(state.documents, hasLength(3));
      expect(state.waitlist, isNull);
      expect(state.referral!.code, 'NZ3STWC6');
    });

    test('maps snake_case status and step names', () {
      final state = PreregistrationState.fromJson({
        'status': 'documents_pending',
        'nextStep': 'vehicle_info',
        'completedSteps': ['personal_info', 'vehicle_info'],
        'documents': <dynamic>[],
      });

      expect(state.status, PreregStatus.documentsPending);
      expect(state.nextStep, OnboardingStep.vehicleInfo);
      expect(state.completedSteps,
          [OnboardingStep.personalInfo, OnboardingStep.vehicleInfo]);
    });

    test('a null nextStep means the application is submitted', () {
      final state = PreregistrationState.fromJson({
        'status': 'submitted',
        'nextStep': null,
        'completedSteps': ['personal_info', 'vehicle_info', 'documents', 'review'],
        'documents': <dynamic>[],
        'waitlist': {
          'position': 1,
          'totalRegistered': 42,
          'city': 'Miami-Dade',
          'launchDate': null,
        },
      });

      expect(state.nextStep, isNull);
      expect(state.isDraft, isFalse);
      expect(state.waitlist!.position, 1);
      expect(state.waitlist!.city, 'Miami-Dade');
    });

    // A rejection routes the driver back to the documents screen, so this flag
    // has to be right or they get stranded on the waitlist with no way to fix it.
    test('detects rejected documents and carries the reason', () {
      final state = PreregistrationState.fromJson({
        'status': 'documents_pending',
        'nextStep': null,
        'completedSteps': <String>[],
        'documents': [
          {'type': 'license', 'status': 'approved'},
          {
            'type': 'insurance',
            'status': 'rejected',
            'rejectionReason': 'Photo is not legible',
          },
        ],
      });

      expect(state.hasRejectedDocuments, isTrue);
      expect(state.rejectedDocuments.single.type, DocumentType.insurance);
      expect(state.rejectedDocuments.single.rejectionReason, 'Photo is not legible');
    });

    test('unknown enum values degrade instead of throwing', () {
      final state = PreregistrationState.fromJson({
        'status': 'something_new_from_the_server',
        'nextStep': 'not_a_step',
        'completedSteps': <String>[],
        'documents': <dynamic>[],
      });

      expect(state.status, PreregStatus.draft);
      expect(state.nextStep, isNull);
    });
  });

  group('TyloDocumentTile', () {
    testWidgets('shows the rejection reason inline', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TyloDocumentTile(
            document: DocumentState(
              type: DocumentType.insurance,
              status: DocumentStatus.rejected,
              rejectionReason: 'Photo is not legible',
            ),
          ),
        ),
      ));

      expect(find.text('Action needed'), findsOneWidget);
      expect(find.text('Photo is not legible'), findsOneWidget);
    });

    testWidgets('a missing document reads as required, with no reason', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: TyloDocumentTile(
            document: DocumentState(
              type: DocumentType.license,
              status: DocumentStatus.missing,
            ),
          ),
        ),
      ));

      expect(find.text('Required'), findsOneWidget);
      expect(find.textContaining('legible'), findsNothing);
    });
  });
}
