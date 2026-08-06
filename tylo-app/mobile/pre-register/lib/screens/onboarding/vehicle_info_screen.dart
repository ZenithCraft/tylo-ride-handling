import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class VehicleInfoScreen extends StatefulWidget {
  const VehicleInfoScreen({super.key});

  @override
  State<VehicleInfoScreen> createState() => _VehicleInfoScreenState();
}

class _VehicleInfoScreenState extends State<VehicleInfoScreen> {
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _colour = TextEditingController();
  final _plate = TextEditingController();

  int? _year;
  bool _busy = false;
  String? _error;

  /// The backend rejects anything before 2005, so the picker should not offer
  /// years the server will refuse.
  late final List<int> _years = List.generate(
    DateTime.now().year + 1 - 2005 + 1,
    (i) => DateTime.now().year + 1 - i,
  );

  @override
  void dispose() {
    _make.dispose();
    _model.dispose();
    _colour.dispose();
    _plate.dispose();
    super.dispose();
  }

  bool get _valid =>
      _make.text.trim().isNotEmpty && _model.text.trim().isNotEmpty && _year != null;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      final next = await state.prereg.saveVehicle(
        make: _make.text.trim(),
        model: _model.text.trim(),
        year: _year!,
        colour: _colour.text.trim(),
        plate: _plate.text.trim(),
      );
      state.apply(next);
      if (mounted) context.go(Routes.documents);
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
      title: 'Vehicle Details',
      stepCounter: TyloStepCounter(
        position: app?.flow.positionOf(OnboardingStep.vehicleInfo) ?? 4,
        total: app?.flow.totalSteps ?? 6,
      ),
      footer: TyloButton(
        label: 'Next',
        loading: _busy,
        onPressed: _valid ? _save : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.md),
          Text(
            'Enter your vehicle information',
            style: TyloType.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          TyloTextField(
            label: 'Make',
            controller: _make,
            hint: 'Toyota',
            prefixIcon: Icons.directions_car_outlined,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.lg),
          TyloTextField(
            label: 'Model',
            controller: _model,
            hint: 'Camry',
            prefixIcon: Icons.tag_outlined,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloDropdown<int>(
            label: 'Year',
            value: _year,
            hint: 'Select a year',
            prefixIcon: Icons.calendar_today_outlined,
            items: _years
                .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                .toList(),
            onChanged: (v) => setState(() => _year = v),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloTextField(
            label: 'Colour (optional)',
            controller: _colour,
            hint: 'Silver',
            prefixIcon: Icons.palette_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: TyloSpacing.lg),
          TyloTextField(
            label: 'Licence plate (optional)',
            controller: _plate,
            hint: '8ABC123',
            prefixIcon: Icons.confirmation_number_outlined,
            textCapitalization: TextCapitalization.characters,
            maxLength: 12,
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
