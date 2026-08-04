import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router.dart';
import '../state/app_scope.dart';
import '../theme/tokens.dart';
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
          TextButton(
            onPressed: _busy ? null : _skip,
            child: const Text('Not now'),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: TyloSpacing.x4xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              size: 56,
              color: TyloBrand.defaultColor,
            ),
            const SizedBox(height: TyloSpacing.lg),

            Text("You're on the list",
                style: Theme.of(context).textTheme.displayLarge),
            const SizedBox(height: TyloSpacing.x2xs),
            Text(
              'TYLO launches in Miami-Dade and Broward soon. Turn on notifications and we will tell you the moment you can start driving.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: TyloSpacing.x2xl),

            const _Reason(
              icon: Icons.rocket_launch_outlined,
              text: 'The day TYLO goes live in your city',
            ),
            const _Reason(
              icon: Icons.description_outlined,
              text: 'If a document needs re-uploading',
            ),
            const _Reason(
              icon: Icons.trending_up,
              text: 'When your waitlist position moves',
            ),
          ],
        ),
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.md),
      child: Row(
        children: [
          Icon(icon, size: 22, color: TyloText.tertiary),
          const SizedBox(width: TyloSpacing.x2xs),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
