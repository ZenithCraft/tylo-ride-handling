import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _destination = TextEditingController();
  final _referral = TextEditingController();

  String _channel = 'phone';
  bool _busy = false;
  String? _error;

  /// Recognisers for the consent line. They own a listener each, so they are
  /// built once and disposed with the state rather than rebuilt every frame.
  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();

  @override
  void dispose() {
    _destination.dispose();
    _referral.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      // The server normalises to E.164 / lowercase, so the value it returns is
      // what the OTP screen must verify against — not what was typed.
      final normalised = await AppScope.read(context).auth.requestOtp(
            channel: _channel,
            destination: _destination.text.trim(),
          );

      if (!mounted) return;
      context.push(Routes.otp, extra: {
        'channel': _channel,
        'destination': normalised,
        'referralCode': _referral.text.trim(),
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } on NetworkException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = _channel == 'phone';
    final legal = AppScope.of(context).config?.legal ?? Legal.fallback;

    return TyloScaffold(
      showBack: true,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'Send code',
            loading: _busy,
            onPressed: _destination.text.trim().isEmpty ? null : _submit,
          ),
          const SizedBox(height: TyloSpacing.xs),
          // Consent is recorded at the moment the account is created. The app
          // collects a name, a phone number and photographs of identity
          // documents; none of that should be gathered without the driver
          // having been shown what they are agreeing to.
          Text.rich(
            TextSpan(
              style: TyloType.caption,
              children: [
                const TextSpan(text: 'By continuing you agree to our '),
                TextSpan(
                  text: 'Terms of Service',
                  style: TyloType.caption.copyWith(
                    color: TyloBrand.defaultColor,
                    fontWeight: FontWeight.w600,
                  ),
                  recognizer: _termsTap..onTap = () => _open(legal.termsUrl),
                ),
                const TextSpan(text: ' and '),
                TextSpan(
                  text: 'Privacy Policy',
                  style: TyloType.caption.copyWith(
                    color: TyloBrand.defaultColor,
                    fontWeight: FontWeight.w600,
                  ),
                  recognizer: _privacyTap..onTap = () => _open(legal.privacyUrl),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TyloHeading(
            title: 'Create your account',
            subtitle:
                'We will text or email you a six-digit code to confirm it is you.',
          ),

          _ChannelToggle(
            value: _channel,
            onChanged: (v) => setState(() {
              _channel = v;
              _destination.clear();
              _error = null;
            }),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloTextField(
            label: isPhone ? 'Phone number' : 'Email address',
            controller: _destination,
            hint: isPhone ? '(305) 555-0142' : 'you@example.com',
            error: _error,
            prefixIcon: isPhone ? Icons.phone_outlined : Icons.mail_outline,
            keyboardType:
                isPhone ? TextInputType.phone : TextInputType.emailAddress,
            autofillHints: [
              isPhone ? AutofillHints.telephoneNumber : AutofillHints.email,
            ],
            inputFormatters: isPhone
                ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\- ]'))]
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloTextField(
            label: 'Referral code (optional)',
            controller: _referral,
            hint: 'ABC23456',
            prefixIcon: Icons.card_giftcard_outlined,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
          ),
        ],
      ),
    );
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
          .then((_) {}, onError: (_) {});
}

/// Phone / email switch.
///
/// Material's SegmentedButton carries its own colour scheme and check-mark
/// affordance, which fights the rest of the form. This is the same control in
/// the app's own vocabulary: a pill track with a sliding selected state.
class _ChannelToggle extends StatelessWidget {
  const _ChannelToggle({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: TyloPalette.neutral00,
        borderRadius: BorderRadius.circular(TyloRadius.lg),
      ),
      child: Row(
        children: [
          _segment('phone', 'Phone', Icons.phone_outlined),
          _segment('email', 'Email', Icons.mail_outline),
        ],
      ),
    );
  }

  Widget _segment(String key, String label, IconData icon) {
    final selected = value == key;

    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(key),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? TyloSurface.card : Colors.transparent,
            borderRadius: BorderRadius.circular(TyloRadius.md),
            boxShadow: selected ? TyloElevation.cardPressed : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? TyloBrand.defaultColor : TyloText.tertiary,
              ),
              const SizedBox(width: TyloSpacing.x3xs),
              Text(
                label,
                style: TyloType.bodyStrong.copyWith(
                  color: selected ? TyloText.primary : TyloText.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
