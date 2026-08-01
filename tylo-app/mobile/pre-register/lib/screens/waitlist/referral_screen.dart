import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
          Text('Move up the list', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'Every driver who pre-registers with your code moves you closer to the front.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          if (referral != null) ...[
            TyloCard(
              padding: const EdgeInsets.all(TyloSpacing.x2xl),
              child: Column(
                children: [
                  Text('Your code', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: TyloSpacing.x2xs),
                  SelectableText(
                    referral.code,
                    style: const TextStyle(
                      fontFamily: TyloFontFamily.primaryFont,
                      fontSize: TyloFontSize.x3xl,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: TyloBrand.defaultColor,
                    ),
                  ),
                  const SizedBox(height: TyloSpacing.md),
                  TextButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy code'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: referral.code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copied')),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Drivers joined', style: Theme.of(context).textTheme.bodyLarge),
                  Text(
                    '${referral.invitedCount}',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
