import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class ReferralScreen extends StatelessWidget {
  const ReferralScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final referral = AppScope.of(context).application?.referral;

    return TyloScaffold(
      title: 'Invite drivers',
      footer: referral == null
          ? null
          : TyloButton(
              label: 'Share your code',
              onPressed: () => Share.share(
                'Join me on TYLO — drivers keep 100% of the fare. '
                'Use my code ${referral.code} to pre-register: ${referral.shareUrl}',
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TyloHeading(
            title: 'Move up the list',
            subtitle:
                'Every driver who pre-registers with your code moves you closer to the front.',
          ),

          if (referral != null) ...[
            // The code is the deliverable of this screen, so it is rendered as
            // a ticket rather than as a line of text on a card.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: TyloSpacing.x2xl,
                horizontal: TyloSpacing.lg,
              ),
              decoration: BoxDecoration(
                color: TyloBrand.subtle,
                borderRadius: BorderRadius.circular(TyloRadius.x2xl),
                border: Border.all(
                  color: TyloBrand.disabled,
                  width: TyloStroke.lg,
                ),
              ),
              child: Column(
                children: [
                  Text('Your code', style: TyloType.sectionLabel),
                  const SizedBox(height: TyloSpacing.x2xs),
                  SelectableText(
                    referral.code,
                    style: TyloType.hero.copyWith(
                      color: TyloBrand.defaultColor,
                      letterSpacing: 6,
                      fontSize: 34,
                    ),
                  ),
                  const SizedBox(height: TyloSpacing.md),
                  TextButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy code'),
                    style: TextButton.styleFrom(
                      foregroundColor: TyloBrand.defaultColor,
                      textStyle: TyloType.bodyStrong,
                    ),
                    onPressed: () async {
                      await Clipboard.setData(
                          ClipboardData(text: referral.code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: TyloPalette.neutral1000,
                            content: Text(
                              'Code copied',
                              style: TyloType.body
                                  .copyWith(color: TyloText.inverse),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: TyloSpacing.md),
            TyloCard(
              child: Row(
                children: [
                  const TyloIconChip(icon: Icons.groups_outlined),
                  const SizedBox(width: TyloSpacing.xs),
                  Expanded(
                    child: Text('Drivers joined', style: TyloType.cardTitle),
                  ),
                  Text(
                    '${referral.invitedCount}',
                    style: TyloType.headline
                        .copyWith(color: TyloBrand.defaultColor),
                  ),
                ],
              ),
            ),
          ] else
            const TyloCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TyloSkeleton(height: 15, width: 90),
                  SizedBox(height: TyloSpacing.x2xs),
                  TyloSkeleton(height: 34, width: 190),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
