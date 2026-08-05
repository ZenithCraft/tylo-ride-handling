import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();

  List<City> _cities = const [];
  String? _cityId;
  bool _busy = false;
  bool _loadingCities = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCities());
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    try {
      final cities = await AppScope.read(context).prereg.cities();
      if (mounted) setState(() => _cities = cities);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on NetworkException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingCities = false);
    }
  }

  bool get _valid =>
      _firstName.text.trim().isNotEmpty &&
      _lastName.text.trim().isNotEmpty &&
      _cityId != null;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      final next = await state.prereg.savePersonalInfo(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        cityId: _cityId!,
      );
      state.apply(next);
      if (mounted) context.go(Routes.vehicleInfo);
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
      showBack: false,
      footer: TyloButton(
        label: 'Continue',
        loading: _busy,
        onPressed: _valid ? _save : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloStepper(
            steps: const ['Your details', 'Your vehicle', 'Documents', 'Review'],
            current: 0,
            completed: app?.completedSteps.map((s) => s.index).toList() ?? const [],
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          const TyloHeading(
            title: 'About you',
            subtitle:
                'Use your legal name, exactly as it appears on your driving licence.',
          ),

          TyloTextField(
            label: 'First name',
            controller: _firstName,
            prefixIcon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.givenName],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.lg),
          TyloTextField(
            label: 'Last name',
            controller: _lastName,
            prefixIcon: Icons.badge_outlined,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.familyName],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TyloSpacing.lg),

          TyloDropdown<String>(
            label: 'Where you will drive',
            value: _cityId,
            hint: 'Select a city',
            prefixIcon: Icons.location_on_outlined,
            loading: _loadingCities,
            items: _cities
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.label)))
                .toList(),
            onChanged: (v) => setState(() => _cityId = v),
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
