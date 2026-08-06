import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Step 6 of 6 — what happens at launch.
///
/// The design puts a background-check consent and a selfie here. Neither is
/// built, deliberately: Checkr and DIDIT belong to the main app under SOW v3,
/// and a consent captured months before the process it authorises is a
/// liability rather than a head start. So the screen tells the driver what is
/// coming and records nothing.
///
/// The step still exists because removing it would leave the driver meeting an
/// identity check for the first time at launch, which is exactly the surprise
/// that loses people at the last hurdle.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      await state.prereg.acknowledgeVerification();

      // Submitting claims a waitlist position from a Postgres sequence, so it
      // is idempotent server-side — a double tap cannot burn a second number.
      final next = await state.prereg.submit();

      // Ask about notifications now: the driver has just invested ten minutes,
      // which is the moment they are most likely to accept. Only once — iOS
      // gives a single shot at the system dialog.
      final ask = await state.shouldPromptForPush();
      state.apply(next);

      if (!mounted) return;
      context.go(ask ? Routes.pushOptIn : Routes.underReview);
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
    final app = AppScope.of(context).application;
    final total = app?.flow.totalSteps ?? 6;
    final position = app?.flow.positionOf(OnboardingStep.verification) ?? 6;

    return TyloScaffold(
      title: 'Verification',
      stepCounter: TyloStepCounter(position: position, total: total),
      footer: TyloButton(
        label: 'Submit pre-registration',
        loading: _busy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.md),
          Text(
            'What happens before you drive',
            style: TyloType.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          Center(
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                const TyloIconChip(
                  icon: Icons.verified_user_outlined,
                  size: 104,
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: TyloSurface.card,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.schedule_rounded,
                    size: 26,
                    color: TyloStatus.warning,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloSectionLabel('At launch, not today'),
          const TyloListCard(
            children: [
              TyloListRow(
                icon: Icons.fact_check_outlined,
                label: 'Background check',
                value: 'Run in the main TYLO app before your first trip',
              ),
              TyloListRow(
                icon: Icons.face_retouching_natural_outlined,
                label: 'Identity verification',
                value: 'A quick selfie matched against your licence',
              ),
            ],
          ),
          const SizedBox(height: TyloSpacing.lg),

          Container(
            padding: const EdgeInsets.all(TyloSpacing.xs),
            decoration: BoxDecoration(
              color: TyloBrand.subtle,
              borderRadius: BorderRadius.circular(TyloRadius.lg),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 18, color: TyloBrand.defaultColor),
                const SizedBox(width: TyloSpacing.x2xs),
                Expanded(
                  child: Text(
                    'Nothing is checked and no consent is taken today. We will ask for both in the main app, when they actually run.',
                    style: TyloType.body.copyWith(color: TyloPalette.primary900),
                  ),
                ),
              ],
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.md),
            TyloErrorNotice(message: _error!),
          ],
        ],
      ),
    );
  }
}
