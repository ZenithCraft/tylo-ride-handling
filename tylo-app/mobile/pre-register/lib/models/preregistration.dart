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

enum OnboardingStep {
  personalInfo,
  vehicleInfo,
  documents,
  review;

  static OnboardingStep? parse(String? raw) => switch (raw) {
        'personal_info' => OnboardingStep.personalInfo,
        'vehicle_info' => OnboardingStep.vehicleInfo,
        'documents' => OnboardingStep.documents,
        'review' => OnboardingStep.review,
        _ => null,
      };

  String get label => switch (this) {
        OnboardingStep.personalInfo => 'Your details',
        OnboardingStep.vehicleInfo => 'Your vehicle',
        OnboardingStep.documents => 'Documents',
        OnboardingStep.review => 'Review',
      };
}

enum DocumentType {
  license,
  insurance,
  registration;

  static DocumentType parse(String raw) => switch (raw) {
        'license' => DocumentType.license,
        'insurance' => DocumentType.insurance,
        _ => DocumentType.registration,
      };

  String get wire => switch (this) {
        DocumentType.license => 'license',
        DocumentType.insurance => 'insurance',
        DocumentType.registration => 'registration',
      };

  String get title => switch (this) {
        DocumentType.license => 'Driver\'s licence',
        DocumentType.insurance => 'Insurance',
        DocumentType.registration => 'Vehicle registration',
      };

  String get description => switch (this) {
        DocumentType.license => 'Front of your valid US driving licence',
        DocumentType.insurance => 'Current proof of insurance',
        DocumentType.registration => 'Registration for the vehicle you will drive',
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
    this.rejectionReason,
  });

  final DocumentType type;
  final DocumentStatus status;
  final String? rejectionReason;

  factory DocumentState.fromJson(Map<String, dynamic> json) => DocumentState(
        type: DocumentType.parse(json['type'] as String),
        status: DocumentStatus.parse(json['status'] as String?),
        rejectionReason: json['rejectionReason'] as String?,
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
    this.waitlist,
    this.referral,
  });

  final PreregStatus status;
  final OnboardingStep? nextStep;
  final List<OnboardingStep> completedSteps;
  final List<DocumentState> documents;
  final WaitlistState? waitlist;
  final ReferralState? referral;

  factory PreregistrationState.fromJson(Map<String, dynamic> json) => PreregistrationState(
        status: PreregStatus.parse(json['status'] as String?),
        nextStep: OnboardingStep.parse(json['nextStep'] as String?),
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
