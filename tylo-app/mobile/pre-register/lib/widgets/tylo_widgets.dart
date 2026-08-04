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
          onPressed: enabled
              ? () {
                  // Confirms the tap registered before any async work starts.
                  HapticFeedback.lightImpact();
                  onPressed!();
                }
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            disabledBackgroundColor: background == Colors.transparent
                ? Colors.transparent
                : TyloPalette.neutral25,
            disabledForegroundColor: TyloText.tertiary,
            elevation: 0,
            side: border == null
                ? null
                : BorderSide(
                    color: enabled ? border : TyloBorder.defaultColor,
                    width: TyloStroke.md,
                  ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TyloRadius.pilled),
            ),
            textStyle: const TextStyle(
              fontSize: TyloFontSize.md,
              fontWeight: FontWeight.w600,
            ),
          ).copyWith(
            // A visible pressed state on a filled button needs an explicit
            // overlay — the default ripple is nearly invisible on brand purple.
            overlayColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.pressed)
                  ? Colors.black.withValues(alpha: 0.12)
                  : null,
            ),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: loading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 20,
                    height: 20,
                    child:
                        CircularProgressIndicator(strokeWidth: 2, color: foreground),
                  )
                : Row(
                    key: const ValueKey('label'),
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[icon!, const SizedBox(width: TyloSpacing.x2xs)],
                      Text(label),
                    ],
                  ),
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

/// A raised surface.
///
/// Elevation comes from the design file's `Shadows/Full` effect style rather
/// than a border. A 1px outline on every card is what makes an interface read
/// as a wireframe; a soft shadow on an off-white background separates the
/// surface without drawing a box around it.
class TyloCard extends StatefulWidget {
  const TyloCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets? padding;

  /// Outlines the card in brand colour — for the recommended plan, or a card
  /// that needs the driver's attention.
  final bool highlighted;

  @override
  State<TyloCard> createState() => _TyloCardState();
}

class _TyloCardState extends State<TyloCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;

    final content = AnimatedScale(
      // A small give on press. Without it a tappable card feels inert, which
      // is most of what separates a polished app from a prototype.
      scale: _pressed ? 0.985 : 1,
      duration: const Duration(milliseconds: 90),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: double.infinity,
        padding: widget.padding ?? const EdgeInsets.all(TyloSpacing.md),
        decoration: BoxDecoration(
          color: TyloSurface.card,
          borderRadius: BorderRadius.circular(TyloRadius.lg),
          border: widget.highlighted
              ? Border.all(color: TyloBrand.defaultColor, width: TyloStroke.lg)
              : null,
          boxShadow: _pressed ? null : TyloShadow.full,
        ),
        child: widget.child,
      ),
    );

    if (!interactive) return content;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap!();
      },
      child: Semantics(button: true, child: content),
    );
  }
}

/// Loading placeholder shaped like the content it replaces.
///
/// A spinner tells the driver to wait; a skeleton tells them what is coming
/// and keeps the layout from jumping when it arrives.
class TyloSkeleton extends StatefulWidget {
  const TyloSkeleton({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = TyloRadius.sm,
  });

  final double height;
  final double width;
  final double radius;

  @override
  State<TyloSkeleton> createState() => _TyloSkeletonState();
}

class _TyloSkeletonState extends State<TyloSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_controller),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: TyloPalette.neutral25,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Inline failure with a way out.
///
/// Raw red text is the other wireframe tell — and worse, it leaves the driver
/// with nothing to do. Every failure in this app is retryable.
class TyloErrorNotice extends StatelessWidget {
  const TyloErrorNotice({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TyloSpacing.xs),
      decoration: BoxDecoration(
        color: TyloPalette.error25.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(TyloRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 20, color: TyloStatus.danger),
          const SizedBox(width: TyloSpacing.x2xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message, style: Theme.of(context).textTheme.bodyLarge),
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Try again'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen title and supporting line, with consistent rhythm.
class TyloHeading extends StatelessWidget {
  const TyloHeading({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.displayLarge),
        if (subtitle != null) ...[
          const SizedBox(height: TyloSpacing.x2xs),
          Text(subtitle!, style: Theme.of(context).textTheme.bodyLarge),
        ],
        const SizedBox(height: TyloSpacing.x2xl),
      ],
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
  const TyloDocumentTile({
    super.key,
    required this.document,
    this.onTap,
    this.uploading = false,
  });

  final DocumentState document;
  final VoidCallback? onTap;

  /// Shows progress in place. Replacing the row with a bare bar loses the
  /// driver's place in the list and hides which document is being sent.
  final bool uploading;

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
        onTap: uploading ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                      // A rejection shows its reason inline: the driver needs
                      // to know why before deciding to re-shoot the photo.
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
                if (uploading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  TyloBadge(label: label, tone: tone),
              ],
            ),
            // Progress stays under the row it belongs to, so the driver can
            // see which document is being sent and keeps their place in the
            // list.
            if (uploading) ...[
              const SizedBox(height: TyloSpacing.x2xs),
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(TyloRadius.pilled)),
                child: LinearProgressIndicator(minHeight: 4),
              ),
            ],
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
