import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.channel,
    required this.destination,
    this.referralCode,
  });

  final String channel;
  final String destination;
  final String? referralCode;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  bool _busy = false;
  String? _error;

  /// Resend is rate-limited server-side (5/hour per destination); the cooldown
  /// here stops the driver burning that allowance by tapping repeatedly.
  int _cooldown = 30;
  Timer? _timer;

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
    setState(() => _cooldown = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _verify(String code) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      await state.auth.verifyOtp(
        channel: widget.channel,
        destination: widget.destination,
        code: code,
        referralCode: widget.referralCode,
      );
      // The router takes over from here — it reads the server's view of the
      // application and decides which stack the driver belongs in.
      await state.onSignedIn();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } on NetworkException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await AppScope.read(context)
          .auth
          .requestOtp(channel: widget.channel, destination: widget.destination);
      _startCooldown();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final byPhone = widget.channel == 'phone';

    return TyloScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloIconChip(
            icon: byPhone ? Icons.sms_outlined : Icons.mark_email_unread_outlined,
            size: 56,
          ),
          const SizedBox(height: TyloSpacing.lg),
          Text('Enter your code', style: TyloType.title),
          const SizedBox(height: TyloSpacing.x2xs),
          Text.rich(
            TextSpan(
              style: TyloType.body,
              children: [
                TextSpan(text: byPhone ? 'We texted a code to ' : 'We emailed a code to '),
                TextSpan(
                  text: widget.destination,
                  style: TyloType.bodyStrong,
                ),
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.x4xl),

          // The field keeps its place while verifying so the six digits the
          // driver just typed stay on screen — swapping in a bare spinner
          // reads as though the entry was discarded.
          Opacity(
            opacity: _busy ? 0.4 : 1,
            child: IgnorePointer(
              ignoring: _busy,
              child: TyloOtpField(onCompleted: _verify, error: _error),
            ),
          ),

          const SizedBox(height: TyloSpacing.lg),
          Center(
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : TextButton(
                    onPressed: _cooldown > 0 ? null : _resend,
                    style: TextButton.styleFrom(
                      foregroundColor: TyloBrand.defaultColor,
                      disabledForegroundColor: TyloText.tertiary,
                      textStyle: TyloType.bodyStrong,
                    ),
                    child: Text(
                      _cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend code',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
