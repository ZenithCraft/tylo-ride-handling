import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// The confirmation the driver sees the moment they submit.
///
/// It exists because the last thing anyone does in this app is hand over four
/// photographs and then get nothing back. The one number on the screen — how
/// long review takes — is the answer to the only question they have.
class UnderReviewScreen extends StatelessWidget {
  const UnderReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final legal = AppScope.of(context).config?.legal ?? Legal.fallback;

    return TyloScaffold(
      showBack: false,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'See my place in line',
            onPressed: () => context.go(Routes.waitlist),
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          TyloButton(
            label: 'Need help? Contact support',
            variant: TyloButtonVariant.secondary,
            onPressed: () => launchUrl(
              Uri.parse(legal.supportUrl),
              mode: LaunchMode.externalApplication,
            ).then((_) {}, onError: (_) {}),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.x4xl),
          const Center(
            child: TyloIconChip(
              icon: Icons.assignment_turned_in_outlined,
              size: 120,
            ),
          ),
          const SizedBox(height: TyloSpacing.x3xl),

          Text.rich(
            TextSpan(
              style: TyloType.title,
              children: [
                const TextSpan(text: 'Thanks — your documents are '),
                TextSpan(
                  text: 'under review',
                  style: TyloType.title.copyWith(color: TyloBrand.defaultColor),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.md),
          Text(
            'We check your documents and information before launch, and will let you know if anything needs re-uploading.',
            style: TyloType.body,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: TyloSpacing.lg,
                vertical: TyloSpacing.md,
              ),
              decoration: BoxDecoration(
                color: TyloSurface.card,
                borderRadius: BorderRadius.circular(TyloRadius.x2xl),
                border: Border.all(color: TyloElevation.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 22, color: TyloBrand.defaultColor),
                  const SizedBox(width: TyloSpacing.xs),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Review time', style: TyloType.body),
                      Text(
                        'up to 48 hours',
                        style: TyloType.cardTitle
                            .copyWith(color: TyloBrand.defaultColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
