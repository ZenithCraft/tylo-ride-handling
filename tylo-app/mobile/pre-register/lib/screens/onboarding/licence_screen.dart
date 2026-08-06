import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Step 3 of 6 — the driving licence, on its own.
///
/// It is separated from the vehicle documents because it proves the person
/// rather than the car, and because it is the one document every driver is
/// certain to be carrying. Asking for it early means an abandoned application
/// still leaves something worth reviewing.
class LicenceScreen extends StatefulWidget {
  const LicenceScreen({super.key});

  @override
  State<LicenceScreen> createState() => _LicenceScreenState();
}

class _LicenceScreenState extends State<LicenceScreen> {
  final _picker = ImagePicker();
  bool _busy = false;
  String? _error;

  Future<void> _upload() async {
    final source = await showTyloImageSourceSheet(context);
    if (source == null || !mounted) return;

    // Compressed on device: the backend caps uploads at 5MB and a modern phone
    // camera will exceed that on a single photo.
    final picked =
        await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 2000);
    if (picked == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);
    try {
      await state.documents.upload(
        type: DocumentType.license,
        file: picked,
        // The picker reports a MIME type on web; on device it usually does
        // not, so fall back to the extension.
        mimeType: picked.mimeType ??
            (picked.name.toLowerCase().endsWith('.png')
                ? 'image/png'
                : 'image/jpeg'),
      );
      await state.refresh();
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
    final licence = app?.licenceDocument;
    final provided = licence != null && licence.status != DocumentStatus.missing;
    final total = app?.flow.totalSteps ?? 6;
    final position = app?.flow.positionOf(OnboardingStep.license) ?? 3;

    return TyloScaffold(
      title: "Driver's Licence",
      stepCounter: TyloStepCounter(position: position, total: total),
      footer: TyloButton(
        label: 'Next',
        onPressed: provided ? () => context.go(Routes.vehicleInfo) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.md),
          Text(
            "Upload a photo of your driver's license",
            style: TyloType.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          // Dashed rather than solid: a dashed edge reads as "drop something
          // here" where a solid one reads as a card that is already complete.
          _DropZone(
            provided: provided,
            rejected: licence?.status == DocumentStatus.rejected,
            busy: _busy,
            onUpload: _busy ? null : _upload,
          ),

          const SizedBox(height: TyloSpacing.md),
          Text(
            'Make sure all the information is clear and readable',
            style: TyloType.body,
            textAlign: TextAlign.center,
          ),

          if (licence?.status == DocumentStatus.rejected &&
              licence?.rejectionReason != null) ...[
            const SizedBox(height: TyloSpacing.md),
            TyloErrorNotice(message: licence!.rejectionReason!),
          ],

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.md),
            TyloErrorNotice(message: _error!),
          ],
        ],
      ),
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({
    required this.provided,
    required this.rejected,
    required this.busy,
    required this.onUpload,
  });

  final bool provided;
  final bool rejected;
  final bool busy;
  final VoidCallback? onUpload;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DashedBorderPainter(),
      child: Padding(
        padding: const EdgeInsets.all(TyloSpacing.lg),
        child: Column(
          children: [
            Container(
              height: 168,
              width: double.infinity,
              decoration: BoxDecoration(
                color: provided ? TyloBrand.subtle : TyloElevation.page,
                borderRadius: BorderRadius.circular(TyloRadius.lg),
                border: Border.all(
                  color: rejected ? TyloBorder.danger : TyloElevation.hairline,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    provided ? Icons.check_circle_rounded : Icons.badge_outlined,
                    size: 44,
                    color: provided ? TyloStatus.success : TyloText.tertiary,
                  ),
                  const SizedBox(height: TyloSpacing.x2xs),
                  Text(
                    provided ? 'Licence received' : 'Front of your licence',
                    style: TyloType.bodyStrong,
                  ),
                ],
              ),
            ),
            const SizedBox(height: TyloSpacing.md),
            TyloButton(
              label: provided ? 'Replace photo' : 'Upload photo',
              loading: busy,
              icon: const Icon(Icons.cloud_upload_outlined),
              onPressed: onUpload,
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the dashed outline the design uses for the drop zone.
///
/// Flutter has no dashed border, and pulling in a package for one shape is not
/// worth the dependency — the path is a rounded rectangle walked in fixed
/// steps.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = TyloBrand.disabled
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(TyloRadius.x2xl),
        ),
      );

    const dash = 7.0;
    const gap = 5.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dash),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) => false;
}
