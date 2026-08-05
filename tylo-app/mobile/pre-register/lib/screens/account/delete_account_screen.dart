import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

/// In-app account deletion.
///
/// Required by App Store Guideline 5.1.1(v) for any app that offers account
/// creation — an app without it is rejected, so this ships in Phase 1 rather
/// than being deferred. Typed confirmation is deliberate friction: deletion
/// revokes every session immediately and cannot be undone from the app.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      await state.account.deleteAccount();
      // Sessions are already dead server-side; clear locally so the router
      // returns to the signed-out stack.
      await state.signOut();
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
    final canDelete = _confirm.text.trim().toUpperCase() == 'DELETE';

    return TyloScaffold(
      title: 'Delete account',
      footer: TyloButton(
        label: 'Delete my account',
        variant: TyloButtonVariant.danger,
        loading: _busy,
        onPressed: canDelete ? _delete : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TyloIconChip(
            icon: Icons.warning_amber_rounded,
            size: 64,
            background: TyloPalette.error25.withValues(alpha: 0.3),
            foreground: TyloStatus.danger,
          ),
          const SizedBox(height: TyloSpacing.lg),
          const TyloHeading(
            title: 'This cannot be undone',
            subtitle: 'Deleting your account removes:',
          ),

          const _Bullet('Your pre-registration and waitlist position'),
          const _Bullet('Your vehicle details'),
          const _Bullet('Every document you uploaded'),
          const _Bullet('Your referral code and its invitations'),

          const SizedBox(height: TyloSpacing.lg),
          Text(
            'Some records are kept for a limited period where the law requires it. Your data is permanently erased after 30 days.',
            style: Theme.of(context).textTheme.bodySmall,
          ),

          const SizedBox(height: TyloSpacing.x2xl),
          TyloTextField(
            label: 'Type DELETE to confirm',
            controller: _confirm,
            hint: 'DELETE',
            textCapitalization: TextCapitalization.characters,
            error: _error,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  ', style: TextStyle(color: TyloText.tertiary)),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
        ],
      ),
    );
  }
}
