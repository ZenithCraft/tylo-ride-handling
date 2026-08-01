import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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

  @override
  void dispose() {
    _destination.dispose();
    _referral.dispose();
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

    return TyloScaffold(
      showBack: true,
      footer: TyloButton(
        label: 'Send code',
        loading: _busy,
        onPressed: _destination.text.trim().isEmpty ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Create your account', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'We will text or email you a six-digit code to confirm it is you.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'phone', label: Text('Phone')),
              ButtonSegment(value: 'email', label: Text('Email')),
            ],
            selected: {_channel},
            onSelectionChanged: (v) => setState(() {
              _channel = v.first;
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
            keyboardType: isPhone ? TextInputType.phone : TextInputType.emailAddress,
            autofillHints: [isPhone ? AutofillHints.telephoneNumber : AutofillHints.email],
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
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
          ),
        ],
      ),
    );
  }
}
