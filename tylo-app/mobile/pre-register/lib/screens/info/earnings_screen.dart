import 'package:flutter/material.dart';

import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// What a driver keeps on TYLO versus a commission platform.
///
/// This is the argument that actually moves a driver off Uber or Lyft, and it
/// is arithmetic — no backend call. The competitor rate comes from the API so
/// the claim stays correctable without a store release.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  double? _trips;
  double? _fare;

  @override
  Widget build(BuildContext context) {
    final comparison = AppScope.of(context).config?.comparison;

    if (comparison == null) {
      return const TyloScaffold(
        title: 'Your earnings',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TyloSkeleton(height: 28, width: 220),
            SizedBox(height: TyloSpacing.md),
            TyloSkeleton(height: 15),
            SizedBox(height: TyloSpacing.x2xl),
            TyloSkeleton(height: 72, radius: TyloRadius.xl),
            SizedBox(height: TyloSpacing.md),
            TyloSkeleton(height: 72, radius: TyloRadius.xl),
            SizedBox(height: TyloSpacing.md),
            TyloSkeleton(height: 190, radius: TyloRadius.x2xl),
          ],
        ),
      );
    }

    final trips = _trips ?? comparison.defaultTripsPerWeek.toDouble();
    final fare = _fare ?? comparison.defaultAverageFareCents / 100;

    final grossWeekly = trips * fare;
    final competitorKeeps =
        grossWeekly * (1 - comparison.competitorCommissionRate);
    // TYLO takes no commission — the membership is a separate fixed cost, and
    // it is shown on the membership screen rather than buried in this figure.
    final tyloKeeps = grossWeekly;
    final difference = tyloKeeps - competitorKeeps;

    return TyloScaffold(
      title: 'Your earnings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TyloHeading(
            title: 'What you would keep',
            subtitle: 'Move the sliders to match a normal week for you.',
          ),

          TyloCard(
            child: Column(
              children: [
                _Slider(
                  label: 'Trips per week',
                  icon: Icons.route_outlined,
                  value: trips,
                  min: 5,
                  max: 120,
                  display: trips.round().toString(),
                  onChanged: (v) => setState(() => _trips = v),
                ),
                const SizedBox(height: TyloSpacing.x2xs),
                _Slider(
                  label: 'Average fare',
                  icon: Icons.payments_outlined,
                  value: fare,
                  min: 6,
                  max: 60,
                  display: '\$${fare.toStringAsFixed(0)}',
                  onChanged: (v) => setState(() => _fare = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.lg),

          // The one number the screen exists to show. Everything above it is an
          // input and everything below is a caveat.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              vertical: TyloSpacing.x3xl,
              horizontal: TyloSpacing.lg,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [TyloPalette.primaryBase, TyloPalette.primary900],
              ),
              borderRadius: BorderRadius.circular(TyloRadius.x2xl),
              boxShadow: [
                BoxShadow(
                  color: TyloBrand.defaultColor.withValues(alpha: 0.32),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'On TYLO you keep',
                  style: TyloType.body.copyWith(color: TyloPalette.primary25),
                ),
                const SizedBox(height: TyloSpacing.x3xs),
                Text(
                  '\$${tyloKeeps.toStringAsFixed(0)}',
                  style: TyloType.hero.copyWith(color: TyloText.inverse),
                ),
                Text(
                  'per week',
                  style: TyloType.caption.copyWith(color: TyloPalette.primary50),
                ),
                const SizedBox(height: TyloSpacing.lg),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TyloSpacing.md,
                    vertical: TyloSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(TyloRadius.lg),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'On a ${comparison.competitorPercent}% commission app',
                          style: TyloType.body
                              .copyWith(color: TyloPalette.primary25),
                        ),
                      ),
                      const SizedBox(width: TyloSpacing.x2xs),
                      Text(
                        '\$${competitorKeeps.toStringAsFixed(0)}',
                        style: TyloType.cardTitle
                            .copyWith(color: TyloText.inverse),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.md),

          TyloCard(
            child: Row(
              children: [
                TyloIconChip(
                  icon: Icons.trending_up_rounded,
                  background: TyloPalette.success25.withValues(alpha: 0.4),
                  foreground: TyloPalette.success800,
                ),
                const SizedBox(width: TyloSpacing.xs),
                Expanded(
                  child: Text(
                    '\$${difference.toStringAsFixed(0)} more per week, before your membership.',
                    style: TyloType.cardTitle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.md),

          Text(
            'An estimate based on the figures you entered. Actual earnings depend on how much you drive, where, and when.',
            style: TyloType.caption,
          ),
        ],
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.icon,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: TyloText.tertiary),
            const SizedBox(width: TyloSpacing.x3xs),
            Expanded(child: Text(label, style: TyloType.bodyStrong)),
            Text(
              display,
              style: TyloType.headline.copyWith(color: TyloBrand.defaultColor),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 6,
            activeTrackColor: TyloBrand.defaultColor,
            inactiveTrackColor: TyloBrand.subtle,
            thumbColor: TyloSurface.card,
            overlayColor: TyloBrand.defaultColor.withValues(alpha: 0.12),
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 11,
              elevation: 3,
            ),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
