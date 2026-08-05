import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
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
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: state.refresh,
          color: TyloBrand.defaultColor,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              TyloSpacing.md,
              0,
              TyloSpacing.md,
              TyloSpacing.x4xl,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: TyloSpacing.xs,
                ),
                child: Row(
                  children: [
                    const TyloLogo(height: 26, variant: TyloLogoVariant.dark),
                    const Spacer(),
                    Material(
                      color: TyloSurface.card,
                      shape: const CircleBorder(
                        side: BorderSide(color: TyloElevation.hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => context.push(Routes.account),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(Icons.person_outline_rounded,
                              size: 20, color: TyloText.primary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              _PositionCard(waitlist: waitlist),
              const SizedBox(height: TyloSpacing.md),

              _StatusBanner(status: app?.status ?? PreregStatus.submitted),

              if (app != null && app.hasRejectedDocuments) ...[
                const SizedBox(height: TyloSpacing.md),
                TyloCard(
                  onTap: () => context.push(Routes.documents),
                  child: Row(
                    children: [
                      TyloIconChip(
                        icon: Icons.error_outline_rounded,
                        background:
                            TyloPalette.error25.withValues(alpha: 0.3),
                        foreground: TyloStatus.danger,
                      ),
                      const SizedBox(width: TyloSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('A document needs re-uploading',
                                style: TyloType.cardTitle),
                            const SizedBox(height: 2),
                            Text('Tap to fix it', style: TyloType.body),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: TyloText.tertiary),
                    ],
                  ),
                ),
              ],

              if (waitlist != null) ...[
                const SizedBox(height: TyloSpacing.md),
                _LaunchProgress(waitlist: waitlist),
              ],

              const SizedBox(height: TyloSpacing.md),
              _ReferralCard(referral: app?.referral),

              const SizedBox(height: TyloSpacing.x2xl),
              const TyloSectionLabel('What happens next'),
              const _WhatHappensNext(),

              if (state.lastError != null) ...[
                const SizedBox(height: TyloSpacing.md),
                Text(state.lastError!, style: TyloType.caption),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The number the driver reopened the app to see.
class _PositionCard extends StatelessWidget {
  const _PositionCard({required this.waitlist});

  final WaitlistState? waitlist;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TyloSpacing.x3xl,
        horizontal: TyloSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [TyloPalette.primaryBase, TyloPalette.primary900],
        ),
        borderRadius: BorderRadius.circular(TyloRadius.x3xl),
        boxShadow: [
          BoxShadow(
            color: TyloBrand.defaultColor.withValues(alpha: 0.32),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'Your place in line',
            style: TyloType.body.copyWith(color: TyloPalette.primary25),
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          Text(
            waitlist == null ? '—' : '#${waitlist!.position}',
            style: TyloType.hero.copyWith(
              color: TyloText.inverse,
              fontSize: 56,
              height: 1.05,
            ),
          ),
          if (waitlist != null) ...[
            const SizedBox(height: TyloSpacing.x2xs),
            Text(
              'of ${waitlist!.totalRegistered} drivers in ${waitlist!.city}',
              style: TyloType.body.copyWith(color: TyloPalette.primary50),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Progress toward the city's driver goal.
///
/// Hidden entirely when no goal is set — a bar with nothing to fill reads as
/// broken, and "we will notify you" is a better message than a false target.
class _LaunchProgress extends StatelessWidget {
  const _LaunchProgress({required this.waitlist});

  final WaitlistState waitlist;

  @override
  Widget build(BuildContext context) {
    final goal = waitlist.driverGoal;
    if (goal == null || goal <= 0) return const SizedBox.shrink();

    final progress = (waitlist.totalRegistered / goal).clamp(0.0, 1.0);

    return TyloCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Getting ${waitlist.city} ready',
                    style: TyloType.cardTitle),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TyloType.cardTitle
                    .copyWith(color: TyloBrand.defaultColor),
              ),
            ],
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          Text(
            '${waitlist.totalRegistered} of $goal drivers signed up',
            style: TyloType.body,
          ),
          const SizedBox(height: TyloSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(TyloRadius.pilled),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: TyloBrand.subtle,
                valueColor:
                    const AlwaysStoppedAnimation(TyloBrand.defaultColor),
              ),
            ),
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          Row(
            children: [
              Icon(
                waitlist.launchDate == null
                    ? Icons.notifications_none_rounded
                    : Icons.event_available_outlined,
                size: 15,
                color: TyloText.tertiary,
              ),
              const SizedBox(width: TyloSpacing.x4xs),
              Expanded(
                child: Text(
                  waitlist.launchDate == null
                      // No date is set. Saying so is better than a countdown to
                      // a target nobody has committed to.
                      ? 'We will notify you as soon as a launch date is set.'
                      : 'Launching ${_formatDate(waitlist.launchDate!)}',
                  style: TyloType.caption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${months[d.month - 1]} ${d.year}';
  }
}

/// The only action available to a waitlisted driver, so it is given the weight
/// of one rather than being a row in a menu.
class _ReferralCard extends StatelessWidget {
  const _ReferralCard({required this.referral});

  final ReferralState? referral;

  @override
  Widget build(BuildContext context) {
    final invited = referral?.invitedCount ?? 0;

    return TyloCard(
      onTap: () => context.push(Routes.referral),
      child: Row(
        children: [
          const TyloIconChip(
            icon: Icons.card_giftcard_rounded,
            background: TyloBrand.defaultColor,
            foreground: TyloText.inverse,
            size: 48,
          ),
          const SizedBox(width: TyloSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Move up the list', style: TyloType.cardTitle),
                const SizedBox(height: 2),
                Text(
                  referral == null
                      ? 'Invite other drivers with your code'
                      : invited == 0
                          ? 'Share your code — no one has joined yet'
                          : '$invited driver${invited == 1 ? '' : 's'} joined with your code',
                  style: TyloType.body,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: TyloText.tertiary),
        ],
      ),
    );
  }
}

/// The question every waitlisted driver has, answered on the screen they
/// reopen. Also gives the app something to say between now and launch.
class _WhatHappensNext extends StatelessWidget {
  const _WhatHappensNext();

  static const _steps = [
    (
      icon: Icons.check_circle_outline_rounded,
      title: 'You pre-registered',
      body: 'Your place on the list is held.',
      done: true,
    ),
    (
      icon: Icons.fact_check_outlined,
      title: 'We check your documents',
      body: 'We will message you if anything needs re-uploading.',
      done: false,
    ),
    (
      icon: Icons.notifications_active_outlined,
      title: 'We tell you at launch',
      body: 'You will be among the first drivers online in your city.',
      done: false,
    ),
    (
      icon: Icons.directions_car_outlined,
      title: 'You start driving',
      body: 'Choose a membership and keep 100% of every fare.',
      done: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return TyloCard(
      padding: const EdgeInsets.all(TyloSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rail: the marker plus the line to the next step. Drawing it
                  // as one column keeps the connector aligned with the markers
                  // whatever the copy wraps to.
                  Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _steps[i].done
                              ? TyloBrand.defaultColor
                              : TyloBrand.subtle,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _steps[i].icon,
                          size: 15,
                          color: _steps[i].done
                              ? TyloText.inverse
                              : TyloBrand.defaultColor,
                        ),
                      ),
                      if (i != _steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: TyloElevation.hairline,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: TyloSpacing.xs),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: i == _steps.length - 1 ? 0 : TyloSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_steps[i].title, style: TyloType.bodyStrong),
                          const SizedBox(height: 2),
                          Text(_steps[i].body, style: TyloType.caption),
                        ],
                      ),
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

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final PreregStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, body, tone, icon) = switch (status) {
      PreregStatus.submitted => (
          'You are on the list',
          'We will notify you the moment TYLO launches in your city.',
          TyloBadgeTone.brand,
          Icons.how_to_reg_outlined,
        ),
      PreregStatus.underReview => (
          'Under review',
          'We are checking your documents. Nothing is needed from you right now.',
          TyloBadgeTone.warning,
          Icons.hourglass_top_outlined,
        ),
      PreregStatus.documentsPending => (
          'Action needed',
          'One or more documents need to be re-uploaded.',
          TyloBadgeTone.danger,
          Icons.priority_high_rounded,
        ),
      PreregStatus.approved => (
          'Approved',
          'You are cleared to drive as soon as TYLO launches.',
          TyloBadgeTone.success,
          Icons.verified_outlined,
        ),
      PreregStatus.rejected => (
          'Not approved',
          'Contact support if you think this is a mistake.',
          TyloBadgeTone.danger,
          Icons.block_outlined,
        ),
      PreregStatus.draft => (
          'Incomplete',
          'Finish your pre-registration to claim a position.',
          TyloBadgeTone.neutral,
          Icons.edit_outlined,
        ),
    };

    return TyloCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloIconChip(icon: icon),
          const SizedBox(width: TyloSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TyloBadge(label: label, tone: tone),
                const SizedBox(height: TyloSpacing.x3xs),
                Text(body, style: TyloType.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
