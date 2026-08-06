import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../models/app_config.dart';
import '../../router.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// The app's front door.
///
/// A photograph under a white sheet, as the design draws it: the sheet carries
/// everything interactive and the image only has to survive being behind a
/// wordmark, so it is cropped rather than fitted.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  bool get _valid =>
      _email.text.trim().isNotEmpty && _password.text.isNotEmpty;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final state = AppScope.read(context);

    try {
      final verified = await state.auth.signIn(
        email: _email.text.trim(),
        password: _password.text,
      );

      // The router takes over from here — it reads the server's view of the
      // application and decides which stack the driver belongs in.
      await state.onSignedIn();

      if (!verified && mounted) {
        context.go(Routes.verifyEmail, extra: _email.text.trim());
      }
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
    final media = MediaQuery.of(context);
    final legal = AppScope.of(context).config?.legal ?? Legal.fallback;
    final imageHeight = media.size.height * 0.40;

    return Scaffold(
      body: Stack(
        children: [
          SizedBox(
            height: imageHeight,
            width: double.infinity,
            child: Image.asset(
              'assets/images/login_background.png',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [TyloPalette.primaryBase, TyloPalette.primary900],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: imageHeight,
            width: double.infinity,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB31A1A2E), Color(0x33000000)],
                ),
              ),
            ),
          ),

          Column(
            children: [
              const SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: TyloSpacing.lg),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: _LanguagePill(),
                      ),
                      SizedBox(height: TyloSpacing.lg),
                      TyloLogo(height: 56),
                      SizedBox(height: TyloSpacing.lg),
                    ],
                  ),
                ),
              ),

              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: TyloSurface.card,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(TyloRadius.x4xl),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        TyloSpacing.lg,
                        TyloSpacing.x2xl,
                        TyloSpacing.lg,
                        TyloSpacing.lg,
                      ),
                      child: Column(
                        children: [
                          TyloTextField(
                            label: 'Email',
                            controller: _email,
                            hint: 'Enter your email',
                            prefixIcon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: TyloSpacing.md),
                          TyloTextField(
                            label: 'Password',
                            controller: _password,
                            hint: 'Enter your password',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscure: true,
                            autofillHints: const [AutofillHints.password],
                            onChanged: (_) => setState(() {}),
                          ),

                          if (_error != null) ...[
                            const SizedBox(height: TyloSpacing.md),
                            TyloErrorNotice(message: _error!),
                          ],

                          const SizedBox(height: TyloSpacing.lg),
                          TyloButton(
                            label: 'Sign In',
                            loading: _busy,
                            onPressed: _valid ? _signIn : null,
                          ),

                          const SizedBox(height: TyloSpacing.md),
                          const _OrDivider(),
                          const SizedBox(height: TyloSpacing.md),

                          // Apple sits above Google deliberately: Apple's rules
                          // require Sign in with Apple wherever another social
                          // provider is offered, and reviewers look for it.
                          TyloButton(
                            label: 'Continue with Apple',
                            variant: TyloButtonVariant.secondary,
                            icon: const Icon(Icons.apple),
                            trailingChevron: true,
                            onPressed: () => _social('apple'),
                          ),
                          const SizedBox(height: TyloSpacing.x2xs),
                          TyloButton(
                            label: 'Continue with Google',
                            variant: TyloButtonVariant.secondary,
                            icon: const _GoogleMark(),
                            trailingChevron: true,
                            onPressed: () => _social('google'),
                          ),

                          const SizedBox(height: TyloSpacing.lg),
                          TyloButton(
                            label: 'Create Account',
                            variant: TyloButtonVariant.dark,
                            onPressed: () => context.push(Routes.signUp),
                          ),

                          const SizedBox(height: TyloSpacing.md),
                          Text.rich(
                            TextSpan(
                              style: TyloType.caption,
                              children: [
                                const TextSpan(
                                  text: 'By continuing, you agree to our ',
                                ),
                                TextSpan(
                                  text: 'Terms & Conditions',
                                  style: _linkStyle,
                                  recognizer: _termsTap
                                    ..onTap = () => _open(legal.termsUrl),
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  style: _linkStyle,
                                  recognizer: _privacyTap
                                    ..onTap = () => _open(legal.privacyUrl),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  TextStyle get _linkStyle => TyloType.caption.copyWith(
        color: TyloBrand.defaultColor,
        fontWeight: FontWeight.w600,
        decoration: TextDecoration.underline,
        decorationColor: TyloBrand.defaultColor,
      );

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
          .then((_) {}, onError: (_) {});

  /// The provider SDKs are not wired yet — they need the Apple and Google
  /// client identifiers, which come with the client's developer accounts. The
  /// server side is finished and verifies whatever token arrives, so this is
  /// the only piece left.
  void _social(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: TyloPalette.neutral1000,
        content: Text(
          'Available once the $provider developer account is connected.',
          style: TyloType.body.copyWith(color: TyloText.inverse),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: TyloElevation.hairline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TyloSpacing.xs),
          child: Text('or continue with', style: TyloType.body),
        ),
        const Expanded(child: Divider(color: TyloElevation.hairline)),
      ],
    );
  }
}

/// Google's mark, drawn rather than shipped as an asset.
///
/// Their brand guidelines require the four-colour G and forbid recolouring it;
/// four arcs reproduce it without adding a binary to the bundle for one glyph.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.24;
    final inset = rect.deflate(stroke / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Arcs run clockwise from the right, matching the mark's colour order.
    const arcs = <(double, double, Color)>[
      (-0.35, 1.15, Color(0xFFEA4335)), // red, upper right through top
      (0.80, 1.30, Color(0xFFFBBC05)), // yellow, left
      (2.10, 1.20, Color(0xFF34A853)), // green, bottom
      (-1.05, 0.70, Color(0xFF4285F4)), // blue, right
    ];

    for (final (start, sweep, colour) in arcs) {
      canvas.drawArc(inset, start, sweep, false, paint..color = colour);
    }

    // The blue bar into the centre that closes the G.
    canvas.drawLine(
      Offset(size.width * 0.52, size.height / 2),
      Offset(size.width - stroke / 2, size.height / 2),
      paint
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke * 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _GooglePainter oldDelegate) => false;
}

/// Language selector.
///
/// Present because the design shows it and because the driver population in
/// Miami-Dade is heavily bilingual. It is deliberately inert for now — the app
/// ships English only, and offering a switch that changes nothing is worse
/// than showing the current language as a fact.
class _LanguagePill extends StatelessWidget {
  const _LanguagePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TyloSpacing.xs,
        vertical: TyloSpacing.x3xs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TyloRadius.pilled),
        border: Border.all(color: Colors.white70),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.language_rounded, size: 18, color: TyloText.inverse),
          const SizedBox(width: TyloSpacing.x3xs),
          Text(
            'English',
            style: TyloType.bodyStrong.copyWith(color: TyloText.inverse),
          ),
        ],
      ),
    );
  }
}
