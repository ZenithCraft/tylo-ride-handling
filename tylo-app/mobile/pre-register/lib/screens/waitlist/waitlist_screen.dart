import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

/// The screen a driver reopens weeks later from a push notification.
///
/// It has to justify keeping the app installed, so it leads with the concrete
/// thing they came back for — their position — and gives them one action that
/// improves it.
class WaitlistScreen extends StatelessWidget {
  const WaitlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final app = state.application;
    final waitlist = app?.waitlist;

    return Scaffold(
      appBar: AppBar(
        // 22 is the Material 3 AppBar title size, so the mark occupies the
        // same space the title text did. Light app bar, so the dark cut.
        title: const TyloLogo(height: 22, variant: TyloLogoVariant.dark),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Account',
            onPressed: () => context.push(Routes.account),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: state.refresh,
          child: ListView(
            padding: const EdgeInsets.all(TyloSpacing.md),
            children: [
              _StatusBanner(status: app?.status ?? PreregStatus.submitted),
              const SizedBox(height: TyloSpacing.md),

              TyloCard(
                padding: const EdgeInsets.all(TyloSpacing.x2xl),
                child: Column(
                  children: [
                    Text('Your position',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: TyloSpacing.x2xs),
                    Text(
                      waitlist == null ? '—' : '#${waitlist.position}',
                      style: const TextStyle(
                        fontFamily: TyloFontFamily.primaryFont,
                        fontSize: TyloFontSize.huge2,
                        fontWeight: FontWeight.w800,
                        color: TyloBrand.defaultColor,
                      ),
                    ),
                    if (waitlist != null) ...[
                      const SizedBox(height: TyloSpacing.x2xs),
                      Text(
                        'of ${waitlist.totalRegistered} drivers in ${waitlist.city}',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: TyloSpacing.md),

              TyloCard(
                onTap: () => context.push(Routes.referral),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Move up the list',
                              style: Theme.of(context).textTheme.labelLarge),
                          const SizedBox(height: 2),
                          Text(
                            app?.referral == null
                                ? 'Invite other drivers with your code'
                                : '${app!.referral!.invitedCount} driver(s) joined with your code',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: TyloText.tertiary),
                  ],
                ),
              ),

              if (app != null && app.hasRejectedDocuments) ...[
                const SizedBox(height: TyloSpacing.md),
                TyloCard(
                  onTap: () => context.push(Routes.documents),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: TyloStatus.danger),
                      const SizedBox(width: TyloSpacing.x2xs),
                      Expanded(
                        child: Text(
                          'A document needs to be re-uploaded',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: TyloText.tertiary),
                    ],
                  ),
                ),
              ],

              if (state.lastError != null) ...[
                const SizedBox(height: TyloSpacing.md),
                Text(state.lastError!,
                    style: const TextStyle(color: TyloText.tertiary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final PreregStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, body, tone) = switch (status) {
      PreregStatus.submitted => (
          'You are on the list',
          'We will notify you the moment TYLO launches in your city.',
          TyloBadgeTone.brand,
        ),
      PreregStatus.underReview => (
          'Under review',
          'We are checking your documents. Nothing is needed from you right now.',
          TyloBadgeTone.warning,
        ),
      PreregStatus.documentsPending => (
          'Action needed',
          'One or more documents need to be re-uploaded.',
          TyloBadgeTone.danger,
        ),
      PreregStatus.approved => (
          'Approved',
          'You are cleared to drive as soon as TYLO launches.',
          TyloBadgeTone.success,
        ),
      PreregStatus.rejected => (
          'Not approved',
          'Contact support if you think this is a mistake.',
          TyloBadgeTone.danger,
        ),
      PreregStatus.draft => (
          'Incomplete',
          'Finish your pre-registration to claim a position.',
          TyloBadgeTone.neutral,
        ),
    };

    return TyloCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloBadge(label: label, tone: tone),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}
