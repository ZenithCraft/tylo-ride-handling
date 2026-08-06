import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Account creation.
///
/// The agreement is an explicit checkbox rather than fine print under the
/// button: this form collects a name, a phone number and — a few screens later
/// — photographs of identity documents, and consent to that should be an act
/// rather than an inference.
class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _referral = TextEditingController();

  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();

  bool _agreed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _referral.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  bool get _valid =>
      _agreed &&
      _fullName.text.trim().length >= 2 &&
      _email.text.trim().isNotEmpty &&
      // Matches the server's floor. Checking here as well means the driver
      // finds out while typing rather than after a round trip.
      _password.text.length >= 10;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);
    final email = _email.text.trim();

    try {
      await state.auth.register(
        email: email,
        password: _password.text,
        fullName: _fullName.text.trim(),
        phone: _phone.text.trim(),
        referralCode: _referral.text.trim(),
      );

      await state.onSignedIn();
      if (mounted) context.go(Routes.verifyEmail, extra: email);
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
    final legal = AppScope.of(context).config?.legal ?? Legal.fallback;

    return TyloScaffold(
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'Create Account',
            loading: _busy,
            onPressed: _valid ? _submit : null,
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          TextButton(
            onPressed: () => context.go(Routes.signIn),
            style: TextButton.styleFrom(
              foregroundColor: TyloText.secondary,
              textStyle: TyloType.body,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Already have an account? '),
                  TextSpan(
                    text: 'Sign in',
                    style: TyloType.bodyStrong
                        .copyWith(color: TyloBrand.defaultColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: TyloSpacing.md),
          const TyloHeading(
            title: 'Create your driver account',
            subtitle: 'Fill in the information below to get started.',
          ),

          TyloTextField(
            label: 'Full name',
            controller: _fullName,
            hint: 'John Doe',
            prefixIcon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.md),
          TyloTextField(
            label: 'Email',
            controller: _email,
            hint: 'john.doe@gmail.com',
            prefixIcon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.md),
          TyloTextField(
            label: 'Phone number',
            controller: _phone,
            hint: '+1 (305) 555-0123',
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\- ]')),
            ],
          ),
          const SizedBox(height: TyloSpacing.md),
          TyloTextField(
            label: 'Password',
            controller: _password,
            hint: 'At least 10 characters',
            prefixIcon: Icons.lock_outline_rounded,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.md),
          TyloTextField(
            label: 'Referral code (optional)',
            controller: _referral,
            hint: 'ABC23456',
            prefixIcon: Icons.card_giftcard_outlined,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
          ),

          const SizedBox(height: TyloSpacing.lg),
          _Agreement(
            value: _agreed,
            onChanged: (v) => setState(() => _agreed = v),
            terms: _termsTap..onTap = () => _open(legal.termsUrl),
            privacy: _privacyTap..onTap = () => _open(legal.privacyUrl),
          ),

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.md),
            TyloErrorNotice(message: _error!),
          ],
        ],
      ),
    );
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
          .then((_) {}, onError: (_) {});
}

class _Agreement extends StatelessWidget {
  const _Agreement({
    required this.value,
    required this.onChanged,
    required this.terms,
    required this.privacy,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final TapGestureRecognizer terms;
  final TapGestureRecognizer privacy;

  @override
  Widget build(BuildContext context) {
    final link = TyloType.body.copyWith(
      color: TyloBrand.defaultColor,
      fontWeight: FontWeight.w600,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The tap target is the box itself. Tapping the sentence would fight
        // the two links inside it.
        Semantics(
          checked: value,
          label: 'Agree to the terms of service and privacy policy',
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: value ? TyloBrand.defaultColor : TyloSurface.card,
                borderRadius: BorderRadius.circular(TyloRadius.sm),
                border: Border.all(
                  color: value ? TyloBrand.defaultColor : TyloBorder.defaultColor,
                  width: TyloStroke.lg,
                ),
              ),
              child: value
                  ? const Icon(Icons.check_rounded,
                      size: 18, color: TyloText.inverse)
                  : null,
            ),
          ),
        ),
        const SizedBox(width: TyloSpacing.xs),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: TyloType.body,
              children: [
                const TextSpan(text: 'I agree to the '),
                TextSpan(text: 'Terms of service', style: link, recognizer: terms),
                const TextSpan(text: ' and '),
                TextSpan(text: 'Privacy policy', style: link, recognizer: privacy),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
