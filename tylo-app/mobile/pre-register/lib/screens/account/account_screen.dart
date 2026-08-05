import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  /// Opens an external destination.
  ///
  /// Failures are swallowed to a snackbar rather than thrown: there is no
  /// device configuration where a dead legal link should crash the app, and
  /// the driver needs the address either way if the handler is missing.
  static Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);

    if (!ok) {
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: TyloPalette.neutral1000,
          content: Text(
            'Could not open $url',
            style: TyloType.body.copyWith(color: TyloText.inverse),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final app = state.application;
    final legal = state.config?.legal ?? Legal.fallback;
    final waitlist = app?.waitlist;

    return TyloScaffold(
      title: 'Account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (waitlist != null) ...[
            TyloCard(
              child: Row(
                children: [
                  const TyloIconChip(icon: Icons.confirmation_number_outlined),
                  const SizedBox(width: TyloSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your place in line', style: TyloType.cardTitle),
                        const SizedBox(height: 2),
                        Text(waitlist.city, style: TyloType.body),
                      ],
                    ),
                  ),
                  Text('#${waitlist.position}', style: TyloType.headline),
                ],
              ),
            ),
            const SizedBox(height: TyloSpacing.x2xl),
          ],

          const TyloSectionLabel('Your application'),
          TyloListCard(
            children: [
              TyloListRow(
                icon: Icons.description_outlined,
                label: 'Your documents',
                value: 'Licence, insurance, registration',
                onTap: () => context.push(Routes.documents),
              ),
              TyloListRow(
                icon: Icons.card_giftcard_outlined,
                label: 'Invite drivers',
                value: 'Share your referral code',
                onTap: () => context.push(Routes.referral),
              ),
            ],
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloSectionLabel('Driving with TYLO'),
          TyloListCard(
            children: [
              TyloListRow(
                icon: Icons.workspace_premium_outlined,
                label: 'Membership pricing',
                onTap: () => context.push(Routes.membership),
              ),
              TyloListRow(
                icon: Icons.calculate_outlined,
                label: 'What you would keep',
                onTap: () => context.push(Routes.earnings),
              ),
              TyloListRow(
                icon: Icons.checklist_outlined,
                label: 'Driver requirements',
                onTap: () => context.push(Routes.requirements),
              ),
            ],
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloSectionLabel('Support & legal'),
          TyloListCard(
            children: [
              TyloListRow(
                icon: Icons.help_outline_rounded,
                label: 'Help',
                value: legal.supportEmail,
                onTap: () => _open(context, legal.supportUrl),
              ),
              TyloListRow(
                icon: Icons.shield_outlined,
                label: 'Privacy policy',
                onTap: () => _open(context, legal.privacyUrl),
              ),
              TyloListRow(
                icon: Icons.article_outlined,
                label: 'Terms of service',
                onTap: () => _open(context, legal.termsUrl),
              ),
            ],
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          TyloListCard(
            children: [
              TyloListRow(
                icon: Icons.logout_rounded,
                label: 'Sign out',
                onTap: state.signOut,
              ),
              // Two taps from here, and reachable mid-onboarding — App Store
              // Guideline 5.1.1(v) does not exempt a half-finished signup.
              TyloListRow(
                icon: Icons.delete_outline_rounded,
                label: 'Delete account',
                danger: true,
                onTap: () => context.push(Routes.deleteAccount),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
