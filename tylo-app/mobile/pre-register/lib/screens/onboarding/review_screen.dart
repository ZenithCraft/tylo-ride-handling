import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../router.dart';
import '../../models/preregistration.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      // Submitting claims a waitlist position from a Postgres sequence, so it
      // is idempotent server-side — a double tap cannot burn a second number.
      final next = await state.prereg.submit();

      // Ask about notifications now: the driver has just invested ten minutes,
      // which is the moment they are most likely to accept. Only once — iOS
      // gives a single shot at the system dialog.
      final ask = await state.shouldPromptForPush();
      state.apply(next);

      if (ask && mounted) context.go(Routes.pushOptIn);
      // Otherwise the router moves to the waitlist once status leaves `draft`.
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

    return TyloScaffold(
      footer: TyloButton(
        label: 'Submit pre-registration',
        loading: _busy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloStepper(
            steps: const ['Your details', 'Your vehicle', 'Documents', 'Review'],
            current: 3,
            completed: app?.completedSteps.map((s) => s.index).toList() ?? const [],
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloHeading(
            title: 'Almost done',
            subtitle:
                'Submit to claim your place on the TYLO driver waitlist. You can still update your details afterwards.',
          ),

          const TyloSectionLabel('Documents'),
          TyloListCard(
            children: [
              for (final d in app?.documents ?? const <DocumentState>[])
                TyloListRow(
                  icon: switch (d.type) {
                    DocumentType.license => Icons.badge_outlined,
                    DocumentType.insurance => Icons.verified_user_outlined,
                    DocumentType.registration => Icons.directions_car_outlined,
                  },
                  label: d.type.title,
                  trailing: TyloBadge(
                    label: d.status == DocumentStatus.missing
                        ? 'Missing'
                        : 'Provided',
                    tone: d.status == DocumentStatus.missing
                        ? TyloBadgeTone.danger
                        : TyloBadgeTone.success,
                    icon: d.status == DocumentStatus.missing
                        ? Icons.priority_high_rounded
                        : Icons.check_rounded,
                  ),
                ),
            ],
          ),
          const SizedBox(height: TyloSpacing.lg),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.schedule_rounded,
                  size: 16, color: TyloText.tertiary),
              const SizedBox(width: TyloSpacing.x3xs),
              Expanded(
                child: Text(
                  'We review pre-registrations before launch and will let you know if anything needs re-uploading.',
                  style: TyloType.caption,
                ),
              ),
            ],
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
