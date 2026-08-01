import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
      state.apply(next);
      // The router moves to the waitlist once status leaves `draft`.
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

          Text('Almost done', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'Submit to claim your place on the TYLO driver waitlist. You can still update your details afterwards.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          TyloCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Documents', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: TyloSpacing.x2xs),
                for (final d in app?.documents ?? const <DocumentState>[])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(d.type.title,
                            style: Theme.of(context).textTheme.bodyLarge),
                        TyloBadge(
                          label: d.status == DocumentStatus.missing ? 'Missing' : 'Provided',
                          tone: d.status == DocumentStatus.missing
                              ? TyloBadgeTone.danger
                              : TyloBadgeTone.success,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.md),
            Text(_error!, style: const TextStyle(color: TyloStatus.danger)),
          ],
        ],
      ),
    );
  }
}
