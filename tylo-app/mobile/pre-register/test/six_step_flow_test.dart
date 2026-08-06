import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/models/preregistration.dart';

/// The client's reading of the flow the server describes.
///
/// These are pure model tests: the step order, the counter offset and the
/// split between the licence and the vehicle documents are the three things
/// the six-step redesign moved, and all three are decided here rather than in
/// a widget.
void main() {
  Map<String, dynamic> stateJson({
    String nextStep = 'personal_info',
    List<String> completed = const [],
  }) =>
      {
        'status': 'draft',
        'nextStep': nextStep,
        'completedSteps': completed,
        'flow': {
          'totalSteps': 6,
          'steps': [
            {'step': 'personal_info', 'label': 'Personal Information', 'position': 2},
            {'step': 'license', 'label': "Driver's Licence", 'position': 3},
            {'step': 'vehicle_info', 'label': 'Vehicle Details', 'position': 4},
            {'step': 'documents', 'label': 'Upload Documents', 'position': 5},
            {'step': 'verification', 'label': 'Consent & Verification', 'position': 6},
          ],
        },
        'documents': [
          {'type': 'license', 'status': 'missing', 'required': true},
          {'type': 'insurance', 'status': 'missing', 'required': true},
          {'type': 'registration', 'status': 'missing', 'required': true},
          {'type': 'inspection', 'status': 'missing', 'required': false},
        ],
      };

  group('flow', () {
    test('the first form is step 2 of 6, because the intro is step 1', () {
      final app = PreregistrationState.fromJson(stateJson());

      expect(app.flow.totalSteps, 6);
      expect(app.flow.positionOf(OnboardingStep.personalInfo), 2);
      expect(app.flow.positionOf(OnboardingStep.verification), 6);
    });

    // Losing the payload must not leave the counter reading "of 0".
    test('falls back to six steps when the server omits the flow', () {
      final json = stateJson()..remove('flow');
      final app = PreregistrationState.fromJson(json);

      expect(app.flow.totalSteps, 6);
    });
  });

  group('documents', () {
    test('the licence is kept out of the vehicle-documents step', () {
      final app = PreregistrationState.fromJson(stateJson());

      expect(app.licenceDocument?.type, DocumentType.license);
      expect(
        app.vehicleDocuments.map((d) => d.type),
        [DocumentType.insurance, DocumentType.registration, DocumentType.inspection],
      );
    });

    // The design draws Inspection unchecked with Next still enabled.
    test('inspection is collected but does not gate the step', () {
      final app = PreregistrationState.fromJson(stateJson());
      final inspection =
          app.documents.firstWhere((d) => d.type == DocumentType.inspection);

      expect(inspection.required, isFalse);
      expect(app.documents.where((d) => d.required).length, 3);
    });
  });

  group('OnboardingStep.parse', () {
    test('reads the five tracked steps', () {
      expect(OnboardingStep.parse('personal_info'), OnboardingStep.personalInfo);
      expect(OnboardingStep.parse('license'), OnboardingStep.license);
      expect(OnboardingStep.parse('vehicle_info'), OnboardingStep.vehicleInfo);
      expect(OnboardingStep.parse('documents'), OnboardingStep.documents);
      expect(OnboardingStep.parse('verification'), OnboardingStep.verification);
    });

    // An application created before the redesign still has this cursor. The
    // router has to send it somewhere rather than crash on an unknown value.
    test('resumes a legacy review cursor at the step that replaced it', () {
      expect(OnboardingStep.parse('review'), OnboardingStep.verification);
    });

    test('returns null for anything it does not know', () {
      expect(OnboardingStep.parse('something_new'), isNull);
      expect(OnboardingStep.parse(null), isNull);
    });
  });
}
