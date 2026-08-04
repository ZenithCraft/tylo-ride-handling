import 'package:flutter/material.dart';

import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final trips = _trips ?? comparison.defaultTripsPerWeek.toDouble();
    final fare = _fare ?? comparison.defaultAverageFareCents / 100;

    final grossWeekly = trips * fare;
    final competitorKeeps = grossWeekly * (1 - comparison.competitorCommissionRate);
    // TYLO takes no commission — the membership is a separate fixed cost, and
    // it is shown on the membership screen rather than buried in this figure.
    final tyloKeeps = grossWeekly;
    final difference = tyloKeeps - competitorKeeps;

    return TyloScaffold(
      title: 'Your earnings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What you would keep',
              style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            'Move the sliders to match a normal week for you.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          _Slider(
            label: 'Trips per week',
            value: trips,
            min: 5,
            max: 120,
            display: trips.round().toString(),
            onChanged: (v) => setState(() => _trips = v),
          ),
          _Slider(
            label: 'Average fare',
            value: fare,
            min: 6,
            max: 60,
            display: '\$${fare.toStringAsFixed(0)}',
            onChanged: (v) => setState(() => _fare = v),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloCard(
            padding: const EdgeInsets.all(TyloSpacing.x2xl),
            child: Column(
              children: [
                Text('On TYLO you keep',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: TyloSpacing.x3xs),
                Text(
                  '\$${tyloKeeps.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontFamily: TyloFontFamily.primaryFont,
                    fontSize: TyloFontSize.huge2,
                    fontWeight: FontWeight.w800,
                    color: TyloBrand.defaultColor,
                  ),
                ),
                Text('per week', style: Theme.of(context).textTheme.bodySmall),
                const Divider(height: TyloSpacing.x2xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'On a ${comparison.competitorPercent}% commission app',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    Text(
                      '\$${competitorKeeps.toStringAsFixed(0)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.md),

          TyloCard(
            child: Row(
              children: [
                const Icon(Icons.trending_up, color: TyloStatus.success),
                const SizedBox(width: TyloSpacing.x2xs),
                Expanded(
                  child: Text(
                    '\$${difference.toStringAsFixed(0)} more per week, before your membership.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TyloSpacing.md),

          Text(
            'An estimate based on the figures you entered. Actual earnings depend on how much you drive, where, and when.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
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
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            Text(display, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
