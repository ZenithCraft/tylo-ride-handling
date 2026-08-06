import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// "We've sent a verification link."
///
/// The driver is already signed in at this point — registration returns a
/// session — so this is not a gate. It is the screen that explains why nothing
/// has arrived yet and gives them the two things they might need: a way into
/// their mail, and a way to send the link again.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  /// Resend is capped server-side at five an hour; the countdown stops the
  /// driver spending that allowance on impatience.
  int _cooldown = 45;
  Timer? _timer;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await AppScope.read(context).auth.resendVerificationEmail();
      _startCooldown();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } on NetworkException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TyloScaffold(
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'Open my email',
            variant: TyloButtonVariant.secondary,
            icon: const Icon(Icons.mail_outline_rounded),
            // A mailto: with no address opens the default client at its inbox
            // on both platforms. There is no way to deep-link a specific
            // provider's app without knowing which one the driver uses.
            onPressed: () => launchUrl(
              Uri.parse('mailto:'),
              mode: LaunchMode.externalApplication,
            ).then((_) {}, onError: (_) {}),
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          TextButton(
            onPressed: _cooldown > 0 || _sending ? null : _resend,
            style: TextButton.styleFrom(
              foregroundColor: TyloBrand.defaultColor,
              disabledForegroundColor: TyloText.tertiary,
              textStyle: TyloType.bodyStrong,
            ),
            child: Text(
              _cooldown > 0
                  ? 'Resend link (${_cooldown.toString().padLeft(2, '0')}s)'
                  : 'Resend link',
            ),
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          // Continuing is allowed: the application can be filled in while the
          // address is unverified, and blocking here would strand anyone who
          // mistyped their address behind a link they can never receive.
          TextButton(
            onPressed: () => context.go(Routes.getStarted),
            style: TextButton.styleFrom(
              foregroundColor: TyloText.secondary,
              textStyle: TyloType.body,
            ),
            child: const Text('Continue for now'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.x4xl),
          const Center(
            child: TyloIconChip(icon: Icons.mark_email_unread_outlined, size: 96),
          ),
          const SizedBox(height: TyloSpacing.x3xl),

          Text(
            'Verify your\nemail address',
            style: TyloType.title.copyWith(fontSize: 32),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.md),
          Text(
            "We've sent a verification link to",
            style: TyloType.body.copyWith(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          Text(
            widget.email,
            style: TyloType.cardTitle.copyWith(fontSize: 17),
            textAlign: TextAlign.center,
          ),

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.lg),
            TyloErrorNotice(message: _error!),
          ],
        ],
      ),
    );
  }
}

/// Confirmation, after the link has been consumed.
class EmailVerifiedScreen extends StatelessWidget {
  const EmailVerifiedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TyloScaffold(
      showBack: false,
      footer: TyloButton(
        label: 'Continue',
        onPressed: () => context.go(Routes.getStarted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.x4xl),
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: TyloBrand.defaultColor,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 52,
                color: TyloText.inverse,
              ),
            ),
          ),
          const SizedBox(height: TyloSpacing.x3xl),
          Text(
            'Email verified\nsuccessfully',
            style: TyloType.title.copyWith(fontSize: 32),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.md),
          Text(
            'Your email address has been verified successfully.',
            style: TyloType.body.copyWith(fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
