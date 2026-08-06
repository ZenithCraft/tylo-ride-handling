/// Mirrors the backend's `PreregistrationStateDto`.
///
/// This is the routing contract: `GET /preregistration/me` returns it on every
/// session restore and the router decides which stack to show from it. The
/// client never infers progress from local state — a driver who abandons at
/// document upload and returns three days later from a push must land exactly
/// where the server says.
library;

enum PreregStatus {
  draft,
  submitted,
  documentsPending,
  underReview,
  approved,
  rejected;

  static PreregStatus parse(String? raw) => switch (raw) {
        'draft' => PreregStatus.draft,
        'submitted' => PreregStatus.submitted,
        'documents_pending' => PreregStatus.documentsPending,
        'under_review' => PreregStatus.underReview,
        'approved' => PreregStatus.approved,
        'rejected' => PreregStatus.rejected,
        _ => PreregStatus.draft,
      };
}

/// The five steps the server tracks.
///
/// `review` is gone from the flow but still parsed: an application created
/// before the six-step design can come back with that cursor, and the router
/// has to send it somewhere rather than crash.
enum OnboardingStep {
  personalInfo,
  license,
  vehicleInfo,
  documents,
  verification;

  static OnboardingStep? parse(String? raw) => switch (raw) {
        'personal_info' => OnboardingStep.personalInfo,
        'license' => OnboardingStep.license,
        'vehicle_info' => OnboardingStep.vehicleInfo,
        'documents' => OnboardingStep.documents,
        'verification' => OnboardingStep.verification,
        // Legacy cursor: an application that stopped at the old review screen
        // resumes at the step that replaced it.
        'review' => OnboardingStep.verification,
        _ => null,
      };

  String get label => switch (this) {
        OnboardingStep.personalInfo => 'Personal Information',
        OnboardingStep.license => "Driver's Licence",
        OnboardingStep.vehicleInfo => 'Vehicle Details',
        OnboardingStep.documents => 'Upload Documents',
        OnboardingStep.verification => 'Consent & Verification',
      };
}

enum DocumentType {
  license,
  insurance,
  registration,
  inspection;

  static DocumentType parse(String raw) => switch (raw) {
        'license' => DocumentType.license,
        'insurance' => DocumentType.insurance,
        'inspection' => DocumentType.inspection,
        _ => DocumentType.registration,
      };

  String get wire => switch (this) {
        DocumentType.license => 'license',
        DocumentType.insurance => 'insurance',
        DocumentType.registration => 'registration',
        DocumentType.inspection => 'inspection',
      };

  String get title => switch (this) {
        DocumentType.license => 'Driver\'s licence',
        DocumentType.insurance => 'Insurance',
        DocumentType.registration => 'Registration',
        DocumentType.inspection => 'Inspection',
      };

  String get description => switch (this) {
        DocumentType.license => 'Front of your valid US driving licence',
        DocumentType.insurance => 'Upload a photo of your valid insurance card',
        DocumentType.registration => 'Upload a photo of your vehicle registration',
        DocumentType.inspection => 'Upload a photo of your vehicle inspection report',
      };
}

enum DocumentStatus {
  missing,
  uploaded,
  approved,
  rejected;

  static DocumentStatus parse(String? raw) => switch (raw) {
        'uploaded' => DocumentStatus.uploaded,
        'approved' => DocumentStatus.approved,
        'rejected' => DocumentStatus.rejected,
        _ => DocumentStatus.missing,
      };
}

class DocumentState {
  const DocumentState({
    required this.type,
    required this.status,
    this.required = true,
    this.rejectionReason,
  });

  final DocumentType type;
  final DocumentStatus status;

  /// False for the inspection certificate, which is collected when a driver
  /// has one and never blocks the application.
  final bool required;

  final String? rejectionReason;

  factory DocumentState.fromJson(Map<String, dynamic> json) => DocumentState(
        type: DocumentType.parse(json['type'] as String),
        status: DocumentStatus.parse(json['status'] as String?),
        required: json['required'] as bool? ?? true,
        rejectionReason: json['rejectionReason'] as String?,
      );
}

/// How many screens the flow has and what each is called.
///
/// Served rather than compiled in, so gaining or losing a step does not leave
/// installed clients disagreeing with the server about "of 6".
class FlowState {
  const FlowState({required this.steps, required this.totalSteps});

  final List<FlowStep> steps;
  final int totalSteps;

  static const fallback = FlowState(steps: [], totalSteps: 6);

  factory FlowState.fromJson(Map<String, dynamic> json) => FlowState(
        steps: (json['steps'] as List<dynamic>? ?? [])
            .map((e) => FlowStep.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalSteps: json['totalSteps'] as int? ?? 6,
      );

  /// 1-based and inclusive of the intro screen, so the first form is 2.
  int positionOf(OnboardingStep step) {
    for (final s in steps) {
      if (s.step == step) return s.position;
    }
    return 1;
  }
}

class FlowStep {
  const FlowStep({required this.step, required this.label, required this.position});

  final OnboardingStep? step;
  final String label;
  final int position;

  factory FlowStep.fromJson(Map<String, dynamic> json) => FlowStep(
        step: OnboardingStep.parse(json['step'] as String?),
        label: json['label'] as String? ?? '',
        position: json['position'] as int? ?? 1,
      );
}

class WaitlistState {
  const WaitlistState({
    required this.position,
    required this.totalRegistered,
    required this.city,
    this.launchDate,
    this.driverGoal,
  });

  final int position;
  final int totalRegistered;
  final String city;

  /// Null until a date is announced — the app says "we will notify you"
  /// rather than counting down to nothing.
  final DateTime? launchDate;

  /// Drivers wanted before launch. Null hides the progress bar rather than
  /// showing progress toward zero.
  final int? driverGoal;

  factory WaitlistState.fromJson(Map<String, dynamic> json) => WaitlistState(
        position: json['position'] as int,
        totalRegistered: json['totalRegistered'] as int? ?? 0,
        city: json['city'] as String? ?? '—',
        launchDate: json['launchDate'] == null
            ? null
            : DateTime.tryParse(json['launchDate'] as String),
        driverGoal: json['driverGoal'] as int?,
      );
}

class ReferralState {
  const ReferralState({required this.code, required this.invitedCount});

  final String code;
  final int invitedCount;

  factory ReferralState.fromJson(Map<String, dynamic> json) => ReferralState(
        code: json['code'] as String,
        invitedCount: json['invitedCount'] as int? ?? 0,
      );

  String get shareUrl => 'https://links.tylo.app/r/$code';
}

class PreregistrationState {
  const PreregistrationState({
    required this.status,
    required this.nextStep,
    required this.completedSteps,
    required this.documents,
    required this.flow,
    this.waitlist,
    this.referral,
  });

  final PreregStatus status;
  final OnboardingStep? nextStep;
  final List<OnboardingStep> completedSteps;
  final List<DocumentState> documents;
  final FlowState flow;
  final WaitlistState? waitlist;
  final ReferralState? referral;

  /// The documents collected on the vehicle-documents step — everything but
  /// the licence, which has a step of its own.
  List<DocumentState> get vehicleDocuments =>
      documents.where((d) => d.type != DocumentType.license).toList();

  DocumentState? get licenceDocument {
    for (final d in documents) {
      if (d.type == DocumentType.license) return d;
    }
    return null;
  }

  factory PreregistrationState.fromJson(Map<String, dynamic> json) => PreregistrationState(
        status: PreregStatus.parse(json['status'] as String?),
        nextStep: OnboardingStep.parse(json['nextStep'] as String?),
        flow: json['flow'] == null
            ? FlowState.fallback
            : FlowState.fromJson(json['flow'] as Map<String, dynamic>),
        completedSteps: (json['completedSteps'] as List<dynamic>? ?? [])
            .map((e) => OnboardingStep.parse(e as String))
            .whereType<OnboardingStep>()
            .toList(),
        documents: (json['documents'] as List<dynamic>? ?? [])
            .map((e) => DocumentState.fromJson(e as Map<String, dynamic>))
            .toList(),
        waitlist: json['waitlist'] == null
            ? null
            : WaitlistState.fromJson(json['waitlist'] as Map<String, dynamic>),
        referral: json['referral'] == null
            ? null
            : ReferralState.fromJson(json['referral'] as Map<String, dynamic>),
      );

  bool get isDraft => status == PreregStatus.draft;

  /// A rejected document hands the application back to the driver, so this
  /// takes priority over the plain waitlist view.
  List<DocumentState> get rejectedDocuments =>
      documents.where((d) => d.status == DocumentStatus.rejected).toList();

  bool get hasRejectedDocuments => rejectedDocuments.isNotEmpty;
}

class City {
  const City({required this.id, required this.name, required this.state});

  final String id;
  final String name;
  final String state;

  factory City.fromJson(Map<String, dynamic> json) => City(
        id: json['id'] as String,
        name: json['name'] as String,
        state: json['state'] as String,
      );

  String get label => '$name, $state';
}
