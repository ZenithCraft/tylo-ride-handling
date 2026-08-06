import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../models/preregistration.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

/// Shared primitives.
///
/// The vocabulary here is deliberately the same as the main driver app's:
/// a white card on a near-white page, a lavender icon chip, a row that pairs a
/// label with its value, and a single deep-purple action. Pre-registration is
/// the first thing a driver sees of TYLO, so it should not look like a
/// different product from the app they get at launch.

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
        style: TyloType.hero.copyWith(
          fontSize: height,
          height: 1,
          color: tint ?? TyloText.inverse,
        ),
      ),
    );
  }
}

enum TyloButtonVariant {
  primary,

  /// White pill with a hairline — "Continue with Apple", "Take Selfie",
  /// "Open my email". Carries an icon well because the fill is neutral.
  secondary,

  /// Text only, no fill.
  tertiary,

  /// Near-black pill. Used once per screen at most, for the action that is an
  /// alternative to the primary rather than a lesser version of it — "Create
  /// Account" beneath "Sign In".
  dark,

  danger,
}

/// The single action a screen is asking for.
class TyloButton extends StatefulWidget {
  const TyloButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = TyloButtonVariant.primary,
    this.loading = false,
    this.fullWidth = true,
    this.icon,
    this.trailingChevron = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final TyloButtonVariant variant;
  final bool loading;
  final bool fullWidth;
  final Widget? icon;

  /// Pins a chevron to the right edge, as the provider buttons do. It sits
  /// outside the centred label rather than after it, so "Continue with Apple"
  /// and "Continue with Google" keep their text on the same axis despite
  /// different widths.
  final bool trailingChevron;

  @override
  State<TyloButton> createState() => _TyloButtonState();
}

class _TyloButtonState extends State<TyloButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    // A loading button must not fire again.
    final enabled = widget.onPressed != null && !widget.loading;

    final (background, foreground, border) = switch (widget.variant) {
      TyloButtonVariant.primary => (
          TyloBrand.defaultColor,
          TyloText.inverse,
          null,
        ),
      // Neutral fill and a hairline, not a brand outline: these sit in a stack
      // with the primary action and must not compete with it.
      TyloButtonVariant.secondary => (
          TyloSurface.card,
          TyloText.primary,
          TyloElevation.hairline,
        ),
      TyloButtonVariant.tertiary => (
          Colors.transparent,
          TyloBrand.defaultColor,
          null,
        ),
      TyloButtonVariant.dark => (
          TyloPalette.neutral1000,
          TyloText.inverse,
          null,
        ),
      TyloButtonVariant.danger => (
          TyloStatus.danger,
          TyloText.inverse,
          null,
        ),
    };

    final filled = widget.variant == TyloButtonVariant.primary ||
        widget.variant == TyloButtonVariant.dark ||
        widget.variant == TyloButtonVariant.danger;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                // Confirms the tap registered before any async work starts.
                HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: widget.fullWidth ? double.infinity : null,
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: TyloSpacing.x2xl),
            decoration: BoxDecoration(
              color: enabled ? background : _disabledFill(background),
              borderRadius: BorderRadius.circular(TyloRadius.pilled),
              border: border == null
                  ? null
                  : Border.all(
                      color: enabled ? border : TyloElevation.hairline,
                      width: TyloStroke.md,
                    ),
              // Only the filled variants lift. An outlined button that casts a
              // shadow reads as a card someone forgot to fill in.
              boxShadow: filled && enabled && !_pressed
                  ? [
                      BoxShadow(
                        color: background.withValues(alpha: 0.30),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: widget.loading
                        ? SizedBox(
                            key: const ValueKey('loading'),
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: enabled ? foreground : TyloText.tertiary,
                            ),
                          )
                        : Row(
                            key: const ValueKey('label'),
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (widget.icon != null) ...[
                                IconTheme(
                                  data: IconThemeData(
                                    size: 22,
                                    color:
                                        enabled ? foreground : TyloText.tertiary,
                                  ),
                                  child: widget.icon!,
                                ),
                                const SizedBox(width: TyloSpacing.xs),
                              ],
                              Flexible(
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TyloType.button.copyWith(
                                    color:
                                        enabled ? foreground : TyloText.tertiary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                if (widget.trailingChevron && !widget.loading)
                  Positioned(
                    right: 0,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: enabled ? TyloText.tertiary : TyloElevation.hairline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _disabledFill(Color background) =>
      background == Colors.transparent ? Colors.transparent : TyloPalette.neutral00;
}

/// A rounded-square icon tile.
///
/// The main app's most repeated element: it gives every row an anchor at a
/// fixed left edge, which is what lets a list of unrelated things still scan as
/// a single column.
class TyloIconChip extends StatelessWidget {
  const TyloIconChip({
    super.key,
    required this.icon,
    this.background,
    this.foreground,
    this.size = 44,
  });

  final IconData icon;
  final Color? background;
  final Color? foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? TyloBrand.subtle,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(
        icon,
        size: size * 0.48,
        color: foreground ?? TyloBrand.defaultColor,
      ),
    );
  }
}

/// The label above a group of cards.
class TyloSectionLabel extends StatelessWidget {
  const TyloSectionLabel(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: TyloSpacing.x4xs,
        bottom: TyloSpacing.x2xs,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TyloType.sectionLabel)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A raised surface.
///
/// A hairline plus a low, downward shadow — not one or the other. The border
/// alone reads as a wireframe; the shadow alone loses the card's edge against
/// white content inside it.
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

  /// Outlines the card in brand colour and tints its fill — for the
  /// recommended plan, or a card that needs the driver's attention.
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
        duration: const Duration(milliseconds: 140),
        width: double.infinity,
        padding: widget.padding ?? const EdgeInsets.all(TyloSpacing.md),
        decoration: BoxDecoration(
          color: widget.highlighted ? TyloBrand.subtle : TyloSurface.card,
          borderRadius: BorderRadius.circular(TyloRadius.xl),
          border: Border.all(
            color: widget.highlighted
                ? TyloBrand.defaultColor
                : TyloElevation.hairline,
            width: widget.highlighted ? TyloStroke.lg : TyloStroke.md,
          ),
          boxShadow: widget.highlighted
              ? null
              : (_pressed ? TyloElevation.cardPressed : TyloElevation.card),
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

/// A card whose children are rows separated by hairlines.
///
/// Padding lives on the rows rather than the card so a divider can run the full
/// width minus the icon gutter, which is how the main app's list cards are
/// drawn.
class TyloListCard extends StatelessWidget {
  const TyloListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          const Padding(
            padding: EdgeInsets.only(left: 44 + TyloSpacing.xs + TyloSpacing.md),
            child: Divider(height: TyloStroke.md),
          ),
        );
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: TyloSurface.card,
        borderRadius: BorderRadius.circular(TyloRadius.xl),
        border: Border.all(color: TyloElevation.hairline),
        boxShadow: TyloElevation.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TyloRadius.xl),
        child: Column(children: rows),
      ),
    );
  }
}

/// One row of a [TyloListCard].
class TyloListRow extends StatelessWidget {
  const TyloListRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.iconBackground,
    this.iconForeground,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconBackground;
  final Color? iconForeground;

  /// Destructive rows carry the danger colour on the label, not just the icon —
  /// the icon alone is too easy to miss at a glance.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.all(TyloSpacing.md),
      child: Row(
        children: [
          TyloIconChip(
            icon: icon,
            background: iconBackground ??
                (danger ? TyloPalette.error25.withValues(alpha: 0.35) : null),
            foreground: iconForeground ?? (danger ? TyloStatus.danger : null),
          ),
          const SizedBox(width: TyloSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TyloType.cardTitle.copyWith(
                    color: danger ? TyloStatus.danger : TyloText.primary,
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(height: 2),
                  Text(value!, style: TyloType.body),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: TyloSpacing.x2xs),
            trailing!,
          ] else if (onTap != null) ...[
            const SizedBox(width: TyloSpacing.x2xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: TyloText.tertiary,
              size: 22,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return row;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: row,
      ),
    );
  }
}

/// Labelled pill input.
///
/// Stateful only so the clear affordance can appear and disappear with the
/// text: the design puts an × on every filled field, and a form of six fields
/// is tedious to correct without one.
class TyloTextField extends StatefulWidget {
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
    this.prefixIcon,
    this.obscure = false,
    this.clearable = true,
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
  final IconData? prefixIcon;

  /// Password entry. Adds the eye toggle and suppresses the clear button —
  /// two icons in the same corner is the sort of thing that looks fine in a
  /// mockup and is unusable on a phone.
  final bool obscure;

  final bool clearable;

  @override
  State<TyloTextField> createState() => _TyloTextFieldState();
}

class _TyloTextFieldState extends State<TyloTextField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    // Only dispose a controller this widget created; one passed in belongs to
    // the screen and is disposed there.
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: TyloSpacing.x2xs,
            bottom: TyloSpacing.x3xs,
          ),
          child: Text(widget.label, style: TyloType.sectionLabel),
        ),
        TextField(
          controller: _controller,
          enabled: widget.enabled,
          obscureText: _hidden,
          keyboardType: widget.keyboardType,
          textCapitalization: widget.textCapitalization,
          inputFormatters: widget.inputFormatters,
          onChanged: widget.onChanged,
          maxLength: widget.maxLength,
          autofillHints: widget.autofillHints,
          style: TyloType.cardTitle.copyWith(fontSize: 15),
          cursorColor: TyloBrand.defaultColor,
          decoration: InputDecoration(
            hintText: widget.hint,
            errorText: widget.error,
            counterText: '',
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon, size: 20, color: TyloText.tertiary),
            suffixIcon: _suffix(hasText),
          ),
        ),
      ],
    );
  }

  Widget? _suffix(bool hasText) {
    if (widget.obscure) {
      return IconButton(
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: TyloText.tertiary,
        ),
        tooltip: _hidden ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _hidden = !_hidden),
      );
    }

    if (!widget.clearable || !hasText || !widget.enabled) return null;

    return IconButton(
      icon: const Icon(Icons.close_rounded, size: 18, color: TyloText.tertiary),
      tooltip: 'Clear',
      onPressed: () {
        _controller.clear();
        widget.onChanged?.call('');
      },
    );
  }
}

/// Camera-or-library chooser.
///
/// Shared by the licence step and the vehicle-documents step so the two ask in
/// the same words — a driver photographs four documents in one sitting and
/// should not meet two different sheets doing it.
Future<ImageSource?> showTyloImageSourceSheet(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: TyloSurface.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(TyloRadius.x3xl)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TyloSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: TyloSpacing.xs),
              decoration: BoxDecoration(
                color: TyloElevation.hairline,
                borderRadius: BorderRadius.circular(TyloRadius.pilled),
              ),
            ),
            ListTile(
              leading: const TyloIconChip(icon: Icons.photo_camera_outlined),
              title: Text('Take a photo', style: TyloType.cardTitle),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const TyloIconChip(icon: Icons.photo_library_outlined),
              title: Text('Choose from library', style: TyloType.cardTitle),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The bordered card the design wraps a form's fields in.
///
/// It is what turns six stacked pills into one object. Without it a long form
/// reads as a list of unrelated controls floating on the page.
class TyloFieldGroup extends StatelessWidget {
  const TyloFieldGroup({super.key, required this.children, this.spacing = TyloSpacing.md});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TyloSpacing.md),
      decoration: BoxDecoration(
        color: TyloSurface.card,
        borderRadius: BorderRadius.circular(TyloRadius.x2xl),
        border: Border.all(color: TyloElevation.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: spacing),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Labelled select, styled to match [TyloTextField].
///
/// A bare `DropdownButtonFormField` inherits Material's own metrics and sits a
/// few pixels shorter than the text fields either side of it, which is enough
/// to make a stacked form look misaligned without it being obvious why.
class TyloDropdown<T> extends StatelessWidget {
  const TyloDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.value,
    this.hint,
    this.prefixIcon,
    this.loading = false,
  });

  final String label;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final T? value;
  final String? hint;
  final IconData? prefixIcon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: TyloSpacing.x4xs,
            bottom: TyloSpacing.x3xs,
          ),
          child: Text(label, style: TyloType.sectionLabel),
        ),
        if (loading)
          const TyloSkeleton(height: 58, radius: TyloRadius.lg)
        else
          DropdownButtonFormField<T>(
            initialValue: value,
            items: items,
            onChanged: onChanged,
            isExpanded: true,
            borderRadius: BorderRadius.circular(TyloRadius.lg),
            dropdownColor: TyloSurface.card,
            style: TyloType.cardTitle.copyWith(fontSize: 15),
            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                color: TyloText.tertiary),
            hint: hint == null
                ? null
                : Text(hint!, style: TyloType.body.copyWith(color: TyloText.tertiary)),
            decoration: InputDecoration(
              prefixIcon: prefixIcon == null
                  ? null
                  : Icon(prefixIcon, size: 20, color: TyloText.tertiary),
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
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.text;
    final invalid = widget.error != null;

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
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 48,
                    height: 58,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: filled ? TyloBrand.subtle : TyloSurface.card,
                      borderRadius: BorderRadius.circular(TyloRadius.lg),
                      border: Border.all(
                        color: invalid
                            ? TyloBorder.danger
                            : active
                                ? TyloBorder.focus
                                : filled
                                    ? TyloBrand.disabled
                                    : TyloElevation.hairline,
                        width: active || invalid ? TyloStroke.lg : TyloStroke.md,
                      ),
                    ),
                    child: Text(
                      filled ? value[i] : '',
                      style: TyloType.code,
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
        if (invalid) ...[
          const SizedBox(height: TyloSpacing.xs),
          Text(
            widget.error!,
            textAlign: TextAlign.center,
            style: TyloType.caption.copyWith(color: TyloStatus.danger),
          ),
        ],
      ],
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
      opacity: Tween(begin: 0.4, end: 0.9).animate(_controller),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: TyloElevation.hairline,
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
        color: TyloPalette.error25.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(TyloRadius.lg),
        border: Border.all(
          color: TyloPalette.error25.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 20, color: TyloStatus.danger),
          const SizedBox(width: TyloSpacing.x2xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TyloType.body.copyWith(color: TyloPalette.error900),
                ),
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: TyloStatus.danger,
                      textStyle: TyloType.bodyStrong,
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
        Text(title, style: TyloType.title),
        if (subtitle != null) ...[
          const SizedBox(height: TyloSpacing.x2xs),
          Text(subtitle!, style: TyloType.body),
        ],
        const SizedBox(height: TyloSpacing.x2xl),
      ],
    );
  }
}

enum TyloBadgeTone { neutral, brand, success, warning, danger }

class TyloBadge extends StatelessWidget {
  const TyloBadge({
    super.key,
    required this.label,
    this.tone = TyloBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final TyloBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      TyloBadgeTone.neutral => (TyloPalette.neutral00, TyloText.secondary),
      TyloBadgeTone.brand => (TyloBrand.subtle, TyloBrand.defaultColor),
      TyloBadgeTone.success => (
          TyloPalette.success25.withValues(alpha: 0.45),
          TyloPalette.success900,
        ),
      TyloBadgeTone.warning => (
          TyloPalette.warning25.withValues(alpha: 0.45),
          TyloPalette.warning900,
        ),
      TyloBadgeTone.danger => (
          TyloPalette.error25.withValues(alpha: 0.35),
          TyloPalette.error900,
        ),
    };

    return Container(
      padding: EdgeInsets.only(
        left: icon == null ? TyloSpacing.x2xs : TyloSpacing.x3xs,
        right: TyloSpacing.x2xs,
        top: 5,
        bottom: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TyloRadius.pilled),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(label, style: TyloType.badge.copyWith(color: foreground)),
        ],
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

    final (chipBackground, chipForeground) = switch (document.status) {
      DocumentStatus.missing => (TyloPalette.neutral00, TyloText.tertiary),
      DocumentStatus.uploaded => (TyloBrand.subtle, TyloBrand.defaultColor),
      DocumentStatus.approved => (
          TyloPalette.success25.withValues(alpha: 0.4),
          TyloPalette.success800,
        ),
      DocumentStatus.rejected => (
          TyloPalette.error25.withValues(alpha: 0.3),
          TyloStatus.danger,
        ),
    };

    final icon = switch (document.type) {
      DocumentType.license => Icons.badge_outlined,
      DocumentType.insurance => Icons.verified_user_outlined,
      DocumentType.registration => Icons.directions_car_outlined,
      DocumentType.inspection => Icons.build_outlined,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: TyloSpacing.xs),
      child: TyloCard(
        onTap: uploading ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TyloIconChip(
                  icon: icon,
                  background: chipBackground,
                  foreground: chipForeground,
                ),
                const SizedBox(width: TyloSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(document.type.title, style: TyloType.cardTitle),
                      const SizedBox(height: 2),
                      Text(document.type.description, style: TyloType.caption),
                      // A rejection shows its reason inline: the driver needs
                      // to know why before deciding to re-shoot the photo.
                      if (document.status == DocumentStatus.rejected &&
                          document.rejectionReason != null) ...[
                        const SizedBox(height: TyloSpacing.x3xs),
                        Text(
                          document.rejectionReason!,
                          style:
                              TyloType.caption.copyWith(color: TyloStatus.danger),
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
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                else
                  TyloBadge(label: label, tone: tone),
              ],
            ),
            // Progress stays under the row it belongs to, so the driver can
            // see which document is being sent and keeps their place in the
            // list.
            if (uploading) ...[
              const SizedBox(height: TyloSpacing.xs),
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(TyloRadius.pilled),
                child: const LinearProgressIndicator(
                  minHeight: 5,
                  backgroundColor: TyloElevation.hairline,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Step 3 of 6", pinned to the bottom of the screen above a hairline.
///
/// The design puts progress at the foot rather than the head, and states it in
/// words rather than as a bar. It reads as a footnote — which is right: the
/// count reassures a driver that the form ends, without competing with the
/// question actually being asked.
class TyloStepCounter extends StatelessWidget {
  const TyloStepCounter({super.key, required this.position, required this.total});

  /// 1-based, and counts the intro screen — so the first form is step 2.
  final int position;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $position of $total',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.only(top: TyloSpacing.xs, bottom: TyloSpacing.x2xs),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: TyloElevation.hairline)),
        ),
        child: Text(
          'Step $position of $total',
          textAlign: TextAlign.center,
          style: TyloType.body,
        ),
      ),
    );
  }
}

/// Page shell with keyboard avoidance and a pinned footer.
///
/// Every form screen in this flow has a keyboard and a pinned primary action,
/// so it belongs here rather than being re-solved per screen.
///
/// The title is centred with the back arrow floating at the left, over a
/// hairline — the app-bar treatment the design uses on every step of the flow.
/// Centring survives a long title because the arrow is positioned rather than
/// laid out in the row.
class TyloScaffold extends StatelessWidget {
  const TyloScaffold({
    super.key,
    required this.child,
    this.title,
    this.footer,
    this.scroll = true,
    this.showBack = true,
    this.actions,
    this.stepCounter,
  });

  final Widget child;
  final String? title;
  final Widget? footer;
  final bool scroll;
  final bool showBack;
  final List<Widget>? actions;

  /// Sits below the footer, against the bottom edge.
  final Widget? stepCounter;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final hasHeader = (showBack && canPop) || title != null || actions != null;

    // The arrow is positioned rather than laid out, so the title stays on the
    // screen's centre line however long it is and whether or not a back
    // control is present.
    final header = !hasHeader
        ? const SizedBox.shrink()
        : Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: TyloSpacing.x2xs,
              vertical: TyloSpacing.x2xs,
            ),
            decoration: BoxDecoration(
              border: title == null
                  ? null
                  : const Border(
                      bottom: BorderSide(color: TyloElevation.hairline),
                    ),
            ),
            child: SizedBox(
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TyloSpacing.x4xl,
                      ),
                      child: Text(
                        title!,
                        style: TyloType.cardTitle.copyWith(fontSize: 17),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (showBack && canPop)
                    Positioned(
                      left: 0,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: TyloText.primary,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  if (actions != null)
                    Positioned(
                      right: 0,
                      child: Row(mainAxisSize: MainAxisSize.min, children: actions!),
                    ),
                ],
              ),
            ),
          );

    final body = Padding(
      padding: const EdgeInsets.fromLTRB(
        TyloSpacing.md,
        TyloSpacing.x2xs,
        TyloSpacing.md,
        TyloSpacing.x2xl,
      ),
      child: child,
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(
              child: scroll
                  ? SingleChildScrollView(
                      // Room for the footer to float over without clipping the
                      // last element of the page.
                      padding: EdgeInsets.only(
                        bottom: footer == null ? 0 : TyloSpacing.x4xl,
                      ),
                      child: body,
                    )
                  : body,
            ),
            if (footer != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  TyloSpacing.md,
                  TyloSpacing.xs,
                  TyloSpacing.md,
                  TyloSpacing.md,
                ),
                // A fade rather than a rule: content scrolling under the action
                // should dissolve into it, not stop at a line.
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00F7F7F9), TyloElevation.page],
                    stops: [0, 0.35],
                  ),
                ),
                child: footer,
              ),
            if (stepCounter != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: TyloSpacing.md),
                child: stepCounter,
              ),
          ],
        ),
      ),
    );
  }
}
