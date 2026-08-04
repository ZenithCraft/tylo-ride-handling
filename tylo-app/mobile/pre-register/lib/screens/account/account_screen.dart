import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final app = state.application;

    return TyloScaffold(
      title: 'Account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (app?.waitlist != null)
            TyloCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Waitlist position',
                      style: Theme.of(context).textTheme.bodyLarge),
                  Text('#${app!.waitlist!.position}',
                      style: Theme.of(context).textTheme.headlineMedium),
                ],
              ),
            ),
          const SizedBox(height: TyloSpacing.md),

          _Item(
            icon: Icons.description_outlined,
            label: 'Your documents',
            onTap: () => context.push(Routes.documents),
          ),
          _Item(
            icon: Icons.card_giftcard_outlined,
            label: 'Invite drivers',
            onTap: () => context.push(Routes.referral),
          ),
          _Item(
            icon: Icons.workspace_premium_outlined,
            label: 'Membership pricing',
            onTap: () => context.push(Routes.membership),
          ),
          _Item(
            icon: Icons.calculate_outlined,
            label: 'What you would keep',
            onTap: () => context.push(Routes.earnings),
          ),
          _Item(
            icon: Icons.checklist_outlined,
            label: 'Driver requirements',
            onTap: () => context.push(Routes.requirements),
          ),
          _Item(
            icon: Icons.shield_outlined,
            label: 'Privacy policy',
            onTap: () {},
          ),
          _Item(
            icon: Icons.article_outlined,
            label: 'Terms of service',
            onTap: () {},
          ),
          _Item(
            icon: Icons.help_outline,
            label: 'Help',
            onTap: () {},
          ),

          const SizedBox(height: TyloSpacing.x2xl),
          const Divider(),
          const SizedBox(height: TyloSpacing.x2xs),

          _Item(
            icon: Icons.logout,
            label: 'Sign out',
            onTap: () => state.signOut(),
          ),
          // Two taps from here, and reachable mid-onboarding — App Store
          // Guideline 5.1.1(v) does not exempt a half-finished signup.
          _Item(
            icon: Icons.delete_outline,
            label: 'Delete account',
            danger: true,
            onTap: () => context.push(Routes.deleteAccount),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colour = danger ? TyloStatus.danger : TyloText.primary;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: colour),
      title: Text(label, style: TextStyle(color: colour, fontSize: TyloFontSize.md)),
      trailing: danger ? null : const Icon(Icons.chevron_right, color: TyloText.tertiary),
      onTap: onTap,
    );
  }
}
