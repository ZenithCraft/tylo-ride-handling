import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_config.dart';
import '../state/app_scope.dart';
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
    // The 426 that raised this screen may also have blocked the app-config
    // call, so the destination falls back to a compiled-in default rather than
    // leaving the only button on a dead-end screen doing nothing.
    final legal = AppScope.of(context).config?.legal ?? Legal.fallback;

    return TyloScaffold(
      showBack: false,
      footer: TyloButton(
        label: 'Update TYLO',
        icon: const Icon(Icons.download_rounded),
        onPressed: () => launchUrl(
          Uri.parse(legal.updateUrl),
          mode: LaunchMode.externalApplication,
        ).then((_) {}, onError: (_) {}),
      ),
      child: const Padding(
        padding: EdgeInsets.only(top: TyloSpacing.x4xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TyloIconChip(icon: Icons.system_update_alt_rounded, size: 72),
            SizedBox(height: TyloSpacing.lg),
            TyloHeading(
              title: 'Time to update',
              subtitle:
                  'This version of TYLO is no longer supported. Update to the latest version to carry on where you left off — your pre-registration is safe.',
            ),
          ],
        ),
      ),
    );
  }
}
