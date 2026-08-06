import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Step 1 of 6 — the pitch, before any form.
///
/// It holds no server state, which is why the backend tracks only five steps
/// and the counter is offset by one. Its job is to set the expectation that
/// this is short, and to give a returning driver somewhere to log in from.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final total = AppScope.of(context).application?.flow.totalSteps ?? 6;

    return TyloScaffold(
      stepCounter: TyloStepCounter(position: 1, total: total),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TyloButton(
            label: 'Get started',
            onPressed: () => context.go(Routes.personalInfo),
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          TextButton(
            onPressed: () => context.push(Routes.signIn),
            style: TextButton.styleFrom(
              foregroundColor: TyloText.secondary,
              textStyle: TyloType.body,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Already a driver? '),
                  TextSpan(
                    text: 'Log in',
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.lg),
          Text(
            'Become a Driver',
            style: TyloType.title.copyWith(fontSize: 34),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.xs),
          Text(
            'Drive and earn with TYLO',
            style: TyloType.body.copyWith(fontSize: 17),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x3xl),

          // The design has an illustration here. Until the artwork is
          // exported from the design file this stands in with the app's own
          // vocabulary rather than a grey box — it still communicates the
          // three things the illustration does.
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: TyloSpacing.x3xl,
              horizontal: TyloSpacing.lg,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [TyloBrand.subtle, Color(0x00EFE7FE)],
              ),
              borderRadius: BorderRadius.circular(TyloRadius.x3xl),
            ),
            child: Column(
              children: [
                const TyloIconChip(
                  icon: Icons.directions_car_filled_rounded,
                  size: 96,
                  background: TyloBrand.defaultColor,
                  foreground: TyloText.inverse,
                ),
                const SizedBox(height: TyloSpacing.x2xl),
                for (final point in const [
                  (Icons.savings_outlined, 'Keep 100% of your fare'),
                  (Icons.schedule_outlined, 'Drive on your own schedule'),
                  (Icons.bolt_outlined, 'Takes about five minutes'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: TyloSpacing.xs),
                    child: Row(
                      children: [
                        Icon(point.$1, size: 20, color: TyloBrand.defaultColor),
                        const SizedBox(width: TyloSpacing.x2xs),
                        Expanded(
                          child: Text(point.$2, style: TyloType.bodyStrong),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
