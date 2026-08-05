import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Eligibility, shown before sign-up.
///
/// A driver who cannot qualify finds out in ten seconds rather than after
/// uploading three documents — which also saves the review effort of rejecting
/// them later, and keeps the waitlist figure honest.
class RequirementsScreen extends StatelessWidget {
  const RequirementsScreen({super.key});

  /// Maps a requirement onto an icon by what it is about.
  ///
  /// The list is server-driven so it can be corrected without a store release,
  /// which means the app cannot hold a fixed icon per row. Matching on the
  /// title keeps the rows illustrated as copy changes, and falls back to a
  /// neutral tick rather than showing nothing.
  static IconData _iconFor(String title) {
    final t = title.toLowerCase();
    if (t.contains('licen')) return Icons.badge_outlined;
    if (t.contains('insur')) return Icons.verified_user_outlined;
    if (t.contains('age') || t.contains('21') || t.contains('old')) {
      return Icons.cake_outlined;
    }
    if (t.contains('vehicle') || t.contains('car')) {
      return Icons.directions_car_outlined;
    }
    if (t.contains('background') || t.contains('check')) {
      return Icons.fact_check_outlined;
    }
    if (t.contains('phone') || t.contains('smart')) {
      return Icons.smartphone_outlined;
    }
    return Icons.check_circle_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final requirements = AppScope.of(context).config?.requirements;

    return TyloScaffold(
      title: 'Requirements',
      footer: TyloButton(
        label: 'I qualify — continue',
        onPressed: () => context.push(Routes.signUp),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TyloHeading(
            title: 'What you need to drive',
            subtitle:
                'You do not need everything today. Pre-register now and we will guide you through the rest before launch.',
          ),

          if (requirements == null)
            TyloListCard(
              children: [
                for (var i = 0; i < 4; i++)
                  const Padding(
                    padding: EdgeInsets.all(TyloSpacing.md),
                    child: Row(
                      children: [
                        TyloSkeleton(
                            height: 44, width: 44, radius: TyloRadius.lg),
                        SizedBox(width: TyloSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TyloSkeleton(height: 15, width: 160),
                              SizedBox(height: TyloSpacing.x4xs),
                              TyloSkeleton(height: 13),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          else
            TyloListCard(
              children: [
                for (final requirement in requirements)
                  TyloListRow(
                    icon: _iconFor(requirement.title),
                    label: requirement.title,
                    value: requirement.detail,
                  ),
              ],
            ),

          const SizedBox(height: TyloSpacing.lg),
          Container(
            padding: const EdgeInsets.all(TyloSpacing.xs),
            decoration: BoxDecoration(
              color: TyloBrand.subtle,
              borderRadius: BorderRadius.circular(TyloRadius.lg),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 18, color: TyloBrand.defaultColor),
                const SizedBox(width: TyloSpacing.x2xs),
                Expanded(
                  child: Text(
                    'Background and identity checks run in the main TYLO app before your first trip — not today.',
                    style: TyloType.body.copyWith(color: TyloPalette.primary900),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
