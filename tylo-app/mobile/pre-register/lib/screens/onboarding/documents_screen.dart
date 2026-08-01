import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_exception.dart';
import '../../models/preregistration.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/tokens.dart';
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
    final documents = app?.documents ?? const <DocumentState>[];
    final allProvided =
        documents.isNotEmpty && documents.every((d) => d.status != DocumentStatus.missing);

    // Entered from the waitlist because something was rejected, rather than as
    // part of the first run through onboarding.
    final fixingRejections = app != null && !app.isDraft;

    return TyloScaffold(
      showBack: fixingRejections,
      footer: fixingRejections
          ? null
          : TyloButton(
              label: 'Continue',
              onPressed: allProvided ? () => context.go(Routes.review) : null,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!fixingRejections) ...[
            TyloStepper(
              steps: const ['Your details', 'Your vehicle', 'Documents', 'Review'],
              current: 2,
              completed: app?.completedSteps.map((s) => s.index).toList() ?? const [],
            ),
            const SizedBox(height: TyloSpacing.x2xl),
          ],

          Text(
            fixingRejections ? 'Update your documents' : 'Your documents',
            style: Theme.of(context).textTheme.displayLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            fixingRejections
                ? 'One or more documents need to be re-uploaded before we can approve you.'
                : 'Photos are fine. We check these before launch, so they do not have to be perfect today.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: TyloSpacing.x2xl),

          for (final document in documents)
            _uploading == document.type
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: TyloSpacing.md),
                    child: LinearProgressIndicator(),
                  )
                : TyloDocumentTile(
                    document: document,
                    onTap: () => _pick(document.type),
                  ),

          if (_error != null) ...[
            const SizedBox(height: TyloSpacing.md),
            Text(_error!, style: const TextStyle(color: TyloStatus.danger)),
          ],
        ],
      ),
    );
  }
}
