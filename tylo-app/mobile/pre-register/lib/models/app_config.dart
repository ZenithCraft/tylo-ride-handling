/// Content served by `GET /app-config`.
///
/// Deliberately not hardcoded in the app: a mobile release costs a store
/// review cycle, so a membership price or an eligibility rule that needs
/// correcting is a backend deploy rather than a resubmission.
library;

class MembershipPlan {
  const MembershipPlan({
    required this.code,
    required this.name,
    required this.priceCents,
    required this.interval,
    required this.highlights,
    required this.featured,
  });

  final String code;
  final String name;
  final int priceCents;

  /// `week` or `month`.
  final String interval;
  final List<String> highlights;
  final bool featured;

  factory MembershipPlan.fromJson(Map<String, dynamic> json) => MembershipPlan(
        code: json['code'] as String,
        name: json['name'] as String,
        priceCents: json['priceCents'] as int,
        interval: json['interval'] as String,
        highlights:
            (json['highlights'] as List<dynamic>).map((e) => e as String).toList(),
        featured: json['featured'] as bool? ?? false,
      );

  String get price => '\$${(priceCents / 100).toStringAsFixed(0)}';
  String get per => interval == 'week' ? 'per week' : 'per month';
}

class Requirement {
  const Requirement({required this.title, required this.detail});

  final String title;
  final String detail;

  factory Requirement.fromJson(Map<String, dynamic> json) => Requirement(
        title: json['title'] as String,
        detail: json['detail'] as String,
      );
}

class Comparison {
  const Comparison({
    required this.competitorCommissionRate,
    required this.defaultTripsPerWeek,
    required this.defaultAverageFareCents,
  });

  final double competitorCommissionRate;
  final int defaultTripsPerWeek;
  final int defaultAverageFareCents;

  factory Comparison.fromJson(Map<String, dynamic> json) => Comparison(
        competitorCommissionRate:
            (json['competitorCommissionRate'] as num).toDouble(),
        defaultTripsPerWeek: json['defaultTripsPerWeek'] as int,
        defaultAverageFareCents: json['defaultAverageFareCents'] as int,
      );

  int get competitorPercent => (competitorCommissionRate * 100).round();
}

class CityLaunch {
  const CityLaunch({
    required this.id,
    required this.name,
    required this.state,
    required this.driversRegistered,
    this.driverGoal,
    this.launchDate,
  });

  final String id;
  final String name;
  final String state;
  final int driversRegistered;
  final int? driverGoal;
  final DateTime? launchDate;

  factory CityLaunch.fromJson(Map<String, dynamic> json) => CityLaunch(
        id: json['id'] as String,
        name: json['name'] as String,
        state: json['state'] as String,
        driversRegistered: json['driversRegistered'] as int? ?? 0,
        driverGoal: json['driverGoal'] as int?,
        launchDate: json['launchDate'] == null
            ? null
            : DateTime.tryParse(json['launchDate'] as String),
      );

  /// 0–1, or null when no goal is set — the app hides progress rather than
  /// showing progress toward nothing.
  double? get progress {
    final goal = driverGoal;
    if (goal == null || goal <= 0) return null;
    return (driversRegistered / goal).clamp(0.0, 1.0);
  }
}

/// Where the account menu's legal and support rows point.
///
/// Served rather than compiled in: Apple rejects a dead privacy-policy link,
/// and counsel revises these documents on a schedule that should not be tied to
/// store review. Defaults keep the rows working against an older backend.
class Legal {
  const Legal({
    required this.privacyUrl,
    required this.termsUrl,
    required this.supportUrl,
    required this.supportEmail,
    required this.updateUrl,
  });

  final String privacyUrl;
  final String termsUrl;
  final String supportUrl;
  final String supportEmail;

  /// Where the forced-update wall sends the driver. It has a compiled-in
  /// default because the 426 that raises that screen can also block the call
  /// that would have supplied this value.
  final String updateUrl;

  static const fallback = Legal(
    privacyUrl: 'https://tylo.app/privacy',
    termsUrl: 'https://tylo.app/terms',
    supportUrl: 'https://tylo.app/support',
    supportEmail: 'support@tylo.app',
    updateUrl: 'https://tylo.app/app',
  );

  factory Legal.fromJson(Map<String, dynamic> json) => Legal(
        privacyUrl: json['privacyUrl'] as String? ?? fallback.privacyUrl,
        termsUrl: json['termsUrl'] as String? ?? fallback.termsUrl,
        supportUrl: json['supportUrl'] as String? ?? fallback.supportUrl,
        supportEmail: json['supportEmail'] as String? ?? fallback.supportEmail,
        updateUrl: json['updateUrl'] as String? ?? fallback.updateUrl,
      );
}

class AppConfig {
  const AppConfig({
    required this.membershipPlans,
    required this.requirements,
    required this.comparison,
    required this.cities,
    required this.legal,
  });

  final List<MembershipPlan> membershipPlans;
  final List<Requirement> requirements;
  final Comparison comparison;
  final List<CityLaunch> cities;
  final Legal legal;

  factory AppConfig.fromJson(Map<String, dynamic> json) => AppConfig(
        membershipPlans: (json['membershipPlans'] as List<dynamic>)
            .map((e) => MembershipPlan.fromJson(e as Map<String, dynamic>))
            .toList(),
        requirements: (json['requirements'] as List<dynamic>)
            .map((e) => Requirement.fromJson(e as Map<String, dynamic>))
            .toList(),
        comparison: Comparison.fromJson(json['comparison'] as Map<String, dynamic>),
        cities: (json['cities'] as List<dynamic>)
            .map((e) => CityLaunch.fromJson(e as Map<String, dynamic>))
            .toList(),
        legal: json['legal'] == null
            ? Legal.fallback
            : Legal.fromJson(json['legal'] as Map<String, dynamic>),
      );

  CityLaunch? cityByName(String name) {
    for (final c in cities) {
      if (c.name == name) return c;
    }
    return null;
  }
}
