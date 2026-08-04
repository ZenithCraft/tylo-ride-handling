import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

/// Eligibility, shown before sign-up.
///
/// A driver who cannot qualify finds out in ten seconds rather than after
/// uploading three documents — which also saves the review effort of rejecting
/// them later, and keeps the waitlist figure honest.
class RequirementsScreen extends StatelessWidget {
  const RequirementsScreen({super.key});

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
          Text('What you need to drive',
              style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'You do not need everything today. Pre-register now and we will guide you through the rest before launch.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          if (requirements == null)
            for (var i = 0; i < 4; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: TyloSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TyloSkeleton(height: 16, width: 200),
                    SizedBox(height: TyloSpacing.x3xs),
                    TyloSkeleton(height: 13),
                  ],
                ),
              )
          else
            for (final requirement in requirements)
              Padding(
                padding: const EdgeInsets.only(bottom: TyloSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: TyloBrand.defaultColor,
                    ),
                    const SizedBox(width: TyloSpacing.x2xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(requirement.title,
                              style: Theme.of(context).textTheme.labelLarge),
                          const SizedBox(height: 2),
                          Text(requirement.detail,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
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
