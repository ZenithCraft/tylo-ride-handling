import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final _picker = ImagePicker();
  DocumentType? _uploading;
  String? _error;

  Future<void> _pick(DocumentType type) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from library'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    // Compressed on device: the backend caps uploads at 5MB and a modern phone
    // camera will exceed that on a single photo.
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 2000,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _uploading = type;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      await state.documents.upload(
        type: type,
        file: picked,
        // The picker reports a MIME type on web; on device it usually does
        // not, so fall back to the extension.
        mimeType: picked.mimeType ??
            (picked.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg'),
      );
      await state.refresh();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } on NetworkException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).application;

    // Entered from the waitlist because something was rejected, rather than as
    // part of the first run through onboarding. In that case every document is
    // in scope, including the licence.
    final fixingRejections = app != null && !app.isDraft;

    final documents = fixingRejections
        ? (app.documents)
        : (app?.vehicleDocuments ?? const <DocumentState>[]);

    // Inspection never gates the step — see REQUIRED_DOCUMENTS on the server.
    final requiredProvided = documents
        .where((d) => d.required)
        .every((d) => d.status != DocumentStatus.missing);

    return TyloScaffold(
      title: fixingRejections ? 'Your documents' : 'Upload Documents',
      showBack: fixingRejections,
      stepCounter: fixingRejections
          ? null
          : TyloStepCounter(
              position: app?.flow.positionOf(OnboardingStep.documents) ?? 5,
              total: app?.flow.totalSteps ?? 6,
            ),
      footer: fixingRejections
          ? null
          : TyloButton(
              label: 'Next',
              onPressed:
                  requiredProvided ? () => context.go(Routes.verification) : null,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TyloSpacing.md),
          Text(
            fixingRejections
                ? 'One or more documents need re-uploading'
                : 'Please upload clear photos of your vehicle documents',
            style: TyloType.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          for (final document in documents)
            TyloDocumentTile(
              document: document,
              uploading: _uploading == document.type,
              onTap: () => _pick(document.type),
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
