import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
    return TyloScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Enter your code', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'Sent to ${widget.destination}',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x4xl),

          if (_busy)
            const Center(child: CircularProgressIndicator())
          else
            TyloOtpField(onCompleted: _verify, error: _error),

          const SizedBox(height: TyloSpacing.x2xl),
          Center(
            child: TextButton(
              onPressed: _cooldown > 0 ? null : _resend,
              child: Text(_cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend code'),
            ),
          ),
        ],
      ),
    );
  }
}
