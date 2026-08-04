import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
        onPressed: () => context.push(Routes.earnings),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Keep 100% of your fare',
              style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'No commission on any trip. You pay a flat membership and every dollar a passenger pays for the ride is yours.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          if (plans == null)
            // Skeletons shaped like the plan cards: the layout does not jump
            // when the real content lands.
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: TyloSpacing.xs),
                child: TyloCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TyloSkeleton(height: 20, width: 90),
                      SizedBox(height: TyloSpacing.x2xs),
                      TyloSkeleton(height: 34, width: 130),
                      SizedBox(height: TyloSpacing.md),
                      TyloSkeleton(height: 14),
                      SizedBox(height: TyloSpacing.x3xs),
                      TyloSkeleton(height: 14, width: 180),
                    ],
                  ),
                ),
              )
          else
            for (final plan in plans) _PlanCard(plan: plan),

          const SizedBox(height: TyloSpacing.md),
          Text(
            'Membership starts when TYLO launches. Nothing is charged while you are on the waitlist.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final MembershipPlan plan;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.xs),
      // The recommended tier is outlined in brand rather than shouted about
      // with a colour fill — it stays scannable next to the others.
      child: TyloCard(
        highlighted: plan.featured,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(plan.name,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                if (plan.featured) const TyloBadge(label: 'Best value', tone: TyloBadgeTone.brand),
              ],
            ),
            const SizedBox(height: TyloSpacing.x3xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(plan.price,
                    style: Theme.of(context).textTheme.displayLarge),
                const SizedBox(width: TyloSpacing.x3xs),
                Text(plan.per, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
            const SizedBox(height: TyloSpacing.x2xs),
            for (final highlight in plan.highlights)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check, size: 18, color: TyloStatus.success),
                    const SizedBox(width: TyloSpacing.x3xs),
                    Expanded(
                      child: Text(highlight,
                          style: Theme.of(context).textTheme.bodyLarge),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
