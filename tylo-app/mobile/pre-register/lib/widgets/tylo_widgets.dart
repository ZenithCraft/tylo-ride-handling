import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/preregistration.dart';
import '../theme/tokens.dart';

/// Shared primitives, mirroring `@tylo/ui-native` so the two platforms stay
/// recognisably the same product. Every value comes from the generated tokens.

/// Which surface the wordmark sits on.
///
/// `light` leaves the artwork as-authored (white, for the brand gradient);
/// `dark` recolours it for light surfaces, where white would be invisible.
enum TyloLogoVariant { light, dark }

/// The TYLO wordmark.
///
/// [height] is set to the font size of the text it replaces, so swapping type
/// for artwork does not shift any layout.
///
/// One asset serves both surfaces. The mark is authored white on transparency
/// and is effectively a monochrome silhouette — 96% of its opaque pixels are
/// light — so a `srcIn` tint reproduces it faithfully in brand purple rather
/// than needing a second export to maintain.
///
/// Falls back to type if the asset is missing rather than throwing: the logo
/// appears on the splash, the least recoverable place in the app for a hard
/// failure.
class TyloLogo extends StatelessWidget {
  const TyloLogo({
    super.key,
    required this.height,
    this.variant = TyloLogoVariant.light,
    this.color,
  });

  final double height;
  final TyloLogoVariant variant;

  /// Overrides the tint. Ignored for [TyloLogoVariant.light], which keeps the
  /// artwork's own colour.
  final Color? color;

  static const asset = 'assets/images/logo.png';

  @override
  Widget build(BuildContext context) {
    final onLight = variant == TyloLogoVariant.dark;
    final tint = onLight ? (color ?? TyloBrand.defaultColor) : null;

    return Image.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      color: tint,
      // srcIn keeps the mark's alpha and replaces its colour — a plain
      // `color` without a blend mode would paint the whole box.
      colorBlendMode: tint == null ? null : BlendMode.srcIn,
      errorBuilder: (_, __, ___) => Text(
        'Tylo',
        style: TextStyle(
          fontFamily: TyloFontFamily.primaryFont,
          fontSize: height,
          fontWeight: FontWeight.w800,
          color: tint ?? TyloText.inverse,
          letterSpacing: -1,
          height: 1,
        ),
      ),
    );
  }
}

enum TyloButtonVariant { primary, secondary, tertiary, danger }

class TyloButton extends StatelessWidget {
  const TyloButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = TyloButtonVariant.primary,
    this.loading = false,
    this.fullWidth = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final TyloButtonVariant variant;
  final bool loading;
  final bool fullWidth;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    // A loading button must not fire again.
    final enabled = onPressed != null && !loading;

    final (background, foreground, border) = switch (variant) {
      TyloButtonVariant.primary => (TyloBrand.defaultColor, TyloText.inverse, null),
      TyloButtonVariant.secondary => (Colors.transparent, TyloBrand.defaultColor, TyloBrand.defaultColor),
      TyloButtonVariant.tertiary => (Colors.transparent, TyloBrand.defaultColor, null),
      TyloButtonVariant.danger => (TyloStatus.danger, TyloText.inverse, null),
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: SizedBox(
        width: fullWidth ? double.infinity : null,
        height: 52,
        child: FilledButton(
          onPressed: enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            disabledBackgroundColor: background.withValues(alpha: 0.45),
            disabledForegroundColor: foreground.withValues(alpha: 0.7),
            elevation: 0,
            side: border == null ? null : BorderSide(color: border, width: TyloStroke.md),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TyloRadius.pilled),
            ),
            textStyle: const TextStyle(
              fontSize: TyloFontSize.md,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: loading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[icon!, const SizedBox(width: TyloSpacing.x2xs)],
                    Text(label),
                  ],
                ),
        ),
      ),
    );
  }
}

class TyloTextField extends StatelessWidget {
  const TyloTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.error,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onChanged,
    this.enabled = true,
    this.maxLength,
    this.autofillHints,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? error;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final int? maxLength;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: TyloSpacing.x3xs),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          maxLength: maxLength,
          autofillHints: autofillHints,
          decoration: InputDecoration(
            hintText: hint,
            errorText: error,
            counterText: '',
          ),
        ),
      ],
    );
  }
}

/// Segmented code entry backed by a single field.
///
/// One hidden input rather than one per digit: it keeps platform SMS autofill
/// working, which per-box implementations break, and makes paste behave.
class TyloOtpField extends StatefulWidget {
  const TyloOtpField({
    super.key,
    required this.onCompleted,
    this.length = 6,
    this.error,
  });

  final ValueChanged<String> onCompleted;
  final int length;
  final String? error;

  @override
  State<TyloOtpField> createState() => _TyloOtpFieldState();
}

class _TyloOtpFieldState extends State<TyloOtpField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.text;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: () => _focus.requestFocus(),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(widget.length, (i) {
                  final filled = i < value.length;
                  final active = i == value.length && _focus.hasFocus;
                  return Container(
                    width: 48,
                    height: 56,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: TyloSurface.card,
                      borderRadius: BorderRadius.circular(TyloRadius.md),
                      border: Border.all(
                        color: widget.error != null
                            ? TyloBorder.danger
                            : active
                                ? TyloBorder.focus
                                : TyloBorder.defaultColor,
                        width: active || widget.error != null ? TyloStroke.lg : TyloStroke.md,
                      ),
                    ),
                    child: Text(
                      filled ? value[i] : '',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  );
                }),
              ),
            ),
            // Off-screen rather than invisible — a hidden field cannot hold focus.
            Positioned(
              left: -1000,
              child: SizedBox(
                width: 1,
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: widget.length,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) {
                    setState(() {});
                    if (v.length == widget.length) widget.onCompleted(v);
                  },
                ),
              ),
            ),
          ],
        ),
        if (widget.error != null) ...[
          const SizedBox(height: TyloSpacing.x2xs),
          Text(
            widget.error!,
            style: const TextStyle(color: TyloStatus.danger, fontSize: TyloFontSize.xs),
          ),
        ],
      ],
    );
  }
}

class TyloCard extends StatelessWidget {
  const TyloCard({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(TyloSpacing.md),
      decoration: BoxDecoration(
        color: TyloSurface.card,
        borderRadius: BorderRadius.circular(TyloRadius.lg),
        border: Border.all(color: TyloBorder.defaultColor, width: TyloStroke.md),
      ),
      child: child,
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TyloRadius.lg),
      child: content,
    );
  }
}

enum TyloBadgeTone { neutral, brand, success, warning, danger }

class TyloBadge extends StatelessWidget {
  const TyloBadge({super.key, required this.label, this.tone = TyloBadgeTone.neutral});

  final String label;
  final TyloBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      TyloBadgeTone.neutral => (TyloPalette.neutral00, TyloText.secondary),
      TyloBadgeTone.brand => (TyloBrand.subtle, TyloBrand.defaultColor),
      TyloBadgeTone.success => (TyloPalette.success200, TyloPalette.success800),
      TyloBadgeTone.warning => (TyloPalette.warning25, TyloPalette.warning800),
      TyloBadgeTone.danger => (TyloPalette.error25, TyloPalette.error800),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TyloSpacing.x2xs,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TyloRadius.pilled),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: TyloFontSize.xs,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class TyloDocumentTile extends StatelessWidget {
  const TyloDocumentTile({super.key, required this.document, this.onTap});

  final DocumentState document;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (document.status) {
      DocumentStatus.missing => ('Required', TyloBadgeTone.neutral),
      DocumentStatus.uploaded => ('Uploaded', TyloBadgeTone.brand),
      DocumentStatus.approved => ('Approved', TyloBadgeTone.success),
      DocumentStatus.rejected => ('Action needed', TyloBadgeTone.danger),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.x2xs),
      child: TyloCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(document.type.title,
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 2),
                  Text(document.type.description,
                      style: Theme.of(context).textTheme.bodySmall),
                  // A rejection shows its reason inline: the driver needs to
                  // know why before deciding to re-shoot the photo.
                  if (document.status == DocumentStatus.rejected &&
                      document.rejectionReason != null) ...[
                    const SizedBox(height: TyloSpacing.x3xs),
                    Text(
                      document.rejectionReason!,
                      style: const TextStyle(
                        color: TyloStatus.danger,
                        fontSize: TyloFontSize.xs,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: TyloSpacing.x2xs),
            TyloBadge(label: label, tone: tone),
          ],
        ),
      ),
    );
  }
}

/// Onboarding progress.
///
/// `completed` is separate from `current` because the backend tracks
/// `completedSteps` independently of `nextStep` — a driver who returns to fix
/// step 1 while step 3 is done should see both states honestly.
class TyloStepper extends StatelessWidget {
  const TyloStepper({
    super.key,
    required this.steps,
    required this.current,
    this.completed = const [],
  });

  final List<String> steps;
  final int current;
  final List<int> completed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${current + 1} of ${steps.length}: ${steps[current]}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(steps.length, (i) {
              final active = completed.contains(i) || i == current;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: i == steps.length - 1 ? 0 : 6),
                  decoration: BoxDecoration(
                    color: active ? TyloBrand.defaultColor : TyloPalette.neutral25,
                    borderRadius: BorderRadius.circular(TyloRadius.pilled),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: TyloSpacing.x3xs),
          Text(
            'Step ${current + 1} of ${steps.length} · ${steps[current]}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Page shell with keyboard avoidance and a pinned footer.
///
/// Every form screen in this flow has a keyboard and a pinned primary action,
/// so it belongs here rather than being re-solved per screen.
class TyloScaffold extends StatelessWidget {
  const TyloScaffold({
    super.key,
    required this.child,
    this.title,
    this.footer,
    this.scroll = true,
    this.showBack = true,
    this.actions,
  });

  final Widget child;
  final String? title;
  final Widget? footer;
  final bool scroll;
  final bool showBack;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.all(TyloSpacing.md),
      child: child,
    );

    return Scaffold(
      appBar: title == null && !showBack
          ? null
          : AppBar(
              title: title == null ? null : Text(title!),
              automaticallyImplyLeading: showBack,
              actions: actions,
            ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: scroll ? SingleChildScrollView(child: body) : body),
            if (footer != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(TyloSpacing.md),
                decoration: const BoxDecoration(
                  color: TyloSurface.card,
                  border: Border(
                    top: BorderSide(color: TyloBorder.defaultColor, width: TyloStroke.md),
                  ),
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}
