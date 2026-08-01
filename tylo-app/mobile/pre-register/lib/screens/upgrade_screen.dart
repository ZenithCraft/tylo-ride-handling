import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../widgets/tylo_widgets.dart';

/// Blocking update wall, shown when the API answers 426.
///
/// Raising MIN_APP_VERSION on the server turns every old client's next request
/// into this screen, without waiting for a store release.
class UpgradeScreen extends StatelessWidget {
  const UpgradeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TyloScaffold(
      showBack: false,
      footer: TyloButton(label: 'Open the App Store', onPressed: () {}),
      child: Padding(
        padding: const EdgeInsets.only(top: TyloSpacing.x4xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Update TYLO', style: Theme.of(context).textTheme.displayLarge),
            const SizedBox(height: TyloSpacing.xs),
            Text(
              'This version is no longer supported. Update to the latest version to continue.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
