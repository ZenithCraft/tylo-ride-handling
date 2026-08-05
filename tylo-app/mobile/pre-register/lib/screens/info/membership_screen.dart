import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Membership pricing.
///
/// The driver-first model is the whole proposition — drivers pay a membership
/// and keep 100% of the fare — and it appeared nowhere in the app. Prices come
/// from the API so a change is a backend deploy, not a store release.
class MembershipScreen extends StatelessWidget {
  const MembershipScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plans = AppScope.of(context).config?.membershipPlans;

    return TyloScaffold(
      title: 'Membership',
      footer: TyloButton(
        label: 'See what you would keep',
        variant: TyloButtonVariant.secondary,
        icon: const Icon(Icons.calculate_outlined),
        onPressed: () => context.push(Routes.earnings),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _NoCommissionCard(),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloSectionLabel('Choose your plan'),

          if (plans == null)
            // Skeletons shaped like the plan cards: the layout does not jump
            // when the real content lands.
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: TyloSpacing.xs),
                child: TyloCard(
                  child: Row(
                    children: [
                      TyloSkeleton(height: 44, width: 44, radius: TyloRadius.lg),
                      SizedBox(width: TyloSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TyloSkeleton(height: 15, width: 80),
                            SizedBox(height: TyloSpacing.x3xs),
                            TyloSkeleton(height: 24, width: 130),
                            SizedBox(height: TyloSpacing.x3xs),
                            TyloSkeleton(height: 13, width: 170),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
          else
            for (final plan in plans) _PlanCard(plan: plan),

          const SizedBox(height: TyloSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline_rounded,
                  size: 16, color: TyloText.tertiary),
              const SizedBox(width: TyloSpacing.x3xs),
              Expanded(
                child: Text(
                  'Membership starts when TYLO launches. Nothing is charged while you are on the waitlist.',
                  style: TyloType.caption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The proposition, stated once, in the strongest surface on the screen.
///
/// Dark rather than white: it is the one card that is an argument rather than a
/// choice, and putting it on the same white as the plans below made the whole
/// screen read as an undifferentiated list.
class _NoCommissionCard extends StatelessWidget {
  const _NoCommissionCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TyloSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B1F52), Color(0xFF1A1633)],
        ),
        borderRadius: BorderRadius.circular(TyloRadius.x2xl),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332B1F52),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TyloBadge(label: 'DRIVER-FIRST', tone: TyloBadgeTone.brand),
          const SizedBox(height: TyloSpacing.xs),
          Text(
            'Keep 100% of your fare',
            style: TyloType.title.copyWith(color: TyloText.inverse),
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'No commission on any trip. You pay a flat membership and every dollar a passenger pays for the ride is yours.',
            style: TyloType.body.copyWith(color: TyloPalette.neutral50),
          ),
          const SizedBox(height: TyloSpacing.md),
          const _Tick('No per-ride commission, ever'),
          const _Tick('Cancel or change plan any time'),
        ],
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.x4xs),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded,
              size: 18, color: TyloPalette.primary300),
          const SizedBox(width: TyloSpacing.x3xs),
          Expanded(
            child: Text(
              label,
              style: TyloType.body.copyWith(color: TyloText.inverse),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final MembershipPlan plan;

  IconData get _icon => switch (plan.code) {
        'weekly' => Icons.calendar_view_week_outlined,
        'monthly' => Icons.calendar_month_outlined,
        _ => Icons.star_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.xs),
      // The recommended tier is outlined and tinted in brand rather than
      // shouted about with a colour fill — it stays scannable next to the
      // others.
      child: TyloCard(
        highlighted: plan.featured,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TyloIconChip(
                  icon: _icon,
                  background:
                      plan.featured ? TyloBrand.defaultColor : TyloBrand.subtle,
                  foreground:
                      plan.featured ? TyloText.inverse : TyloBrand.defaultColor,
                ),
                const SizedBox(width: TyloSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(plan.name, style: TyloType.cardTitle),
                          ),
                          if (plan.featured)
                            const TyloBadge(
                              label: 'MOST POPULAR',
                              tone: TyloBadgeTone.brand,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(plan.price, style: TyloType.headline),
                          const SizedBox(width: 4),
                          Text(plan.per, style: TyloType.caption),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (plan.highlights.isNotEmpty) ...[
              const SizedBox(height: TyloSpacing.xs),
              const Divider(height: TyloStroke.md),
              const SizedBox(height: TyloSpacing.xs),
              for (final highlight in plan.highlights)
                Padding(
                  padding: const EdgeInsets.only(bottom: TyloSpacing.x4xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_rounded,
                          size: 17, color: TyloStatus.success),
                      const SizedBox(width: TyloSpacing.x3xs),
                      Expanded(child: Text(highlight, style: TyloType.body)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
