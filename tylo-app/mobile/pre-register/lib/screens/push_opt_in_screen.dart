import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router.dart';
import '../state/app_scope.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../widgets/tylo_widgets.dart';

/// Soft prompt for push permission.
///
/// iOS allows exactly one system permission dialog per install — if the driver
/// dismisses it, the app can never raise it again and they simply will not
/// hear about launch. So the ask is made here first, in our own words, and the
/// OS dialog is only triggered by an explicit yes.
///
/// Placed immediately after submission rather than at sign-up: by this point
/// the driver has spent ten minutes on the application, which is the moment
/// they are most likely to say yes.
class PushOptInScreen extends StatefulWidget {
  const PushOptInScreen({super.key});

  @override
  State<PushOptInScreen> createState() => _PushOptInScreenState();
}

class _PushOptInScreenState extends State<PushOptInScreen> {
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    await AppScope.read(context).enablePush();
    if (mounted) context.go(Routes.waitlist);
  }

  Future<void> _skip() async {
    await AppScope.read(context).declinePush();
    if (mounted) context.go(Routes.waitlist);
  }

  @override
  Widget build(BuildContext context) {
    return TyloScaffold(
      showBack: false,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'Notify me at launch',
            loading: _busy,
            onPressed: _enable,
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          TextButton(
            onPressed: _busy ? null : _skip,
            style: TextButton.styleFrom(
              foregroundColor: TyloText.secondary,
              textStyle: TyloType.bodyStrong,
            ),
            child: const Text('Not now'),
          ),
        ],
      ),
      child: const Padding(
        padding: EdgeInsets.only(top: TyloSpacing.x4xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TyloIconChip(
              icon: Icons.notifications_active_outlined,
              size: 72,
            ),
            SizedBox(height: TyloSpacing.lg),

            TyloHeading(
              title: "You're on the list",
              subtitle:
                  'TYLO launches in Miami-Dade and Broward soon. Turn on notifications and we will tell you the moment you can start driving.',
            ),

            TyloListCard(
              children: [
                TyloListRow(
                  icon: Icons.rocket_launch_outlined,
                  label: 'Launch day',
                  value: 'The day TYLO goes live in your city',
                ),
                TyloListRow(
                  icon: Icons.description_outlined,
                  label: 'Document updates',
                  value: 'If something needs re-uploading',
                ),
                TyloListRow(
                  icon: Icons.trending_up_rounded,
                  label: 'Your position',
                  value: 'When your place in line moves',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

