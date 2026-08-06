import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/tylo_widgets.dart';

/// Value-proposition carousel.
///
/// This is the App Store Guideline 4.2 defence. A pre-registration app that is
/// only a signup form reads as "minimum functionality" to a reviewer, so the
/// app has to communicate standalone value before asking for anything.
///
/// The photograph carries the top half and the copy sits on a sheet that
/// overlaps it. Three screens of centred text on a grey background is what made
/// the first pass read as a prototype — a driver deciding whether to hand over
/// their licence needs the app to look like a company.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.savings_outlined,
      title: 'Keep 100% of your fare',
      body:
          'TYLO drivers pay a simple weekly or monthly membership and keep every dollar of the fare. No per-ride commission, ever.',
    ),
    (
      icon: Icons.confirmation_number_outlined,
      title: 'Reserve your place now',
      body:
          'Pre-register before launch to secure your position on the driver waitlist and be first to go online in Miami-Dade and Broward.',
    ),
    (
      icon: Icons.groups_outlined,
      title: 'Invite drivers, move up',
      body:
          'Share your referral code with other drivers. Every driver who joins with your code moves you up the list.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _slides.length - 1;
    final media = MediaQuery.of(context);

    // The photo is a backdrop, not content: it holds a fixed share of the
    // screen so the sheet below keeps the same resting position on every
    // device rather than sliding around with the aspect ratio.
    final imageHeight = media.size.height * 0.46;

    return Scaffold(
      body: Stack(
        children: [
          SizedBox(
            height: imageHeight,
            width: double.infinity,
            child: Image.asset(
              'assets/images/login_background.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              excludeFromSemantics: true,
              // The screen still has to work if the asset fails to decode.
              errorBuilder: (_, __, ___) => const DecoratedBox(
                decoration: BoxDecoration(gradient: _brandWash),
              ),
            ),
          ),

          // Darkens the top so the white wordmark holds against the city lights,
          // and warms the join where the sheet meets the photograph.
          SizedBox(
            height: imageHeight,
            width: double.infinity,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x991A1A2E), Color(0x33000000), Color(0x00000000)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),

          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TyloSpacing.x2xl,
                    TyloSpacing.md,
                    TyloSpacing.x2xl,
                    0,
                  ),
                  child: Row(
                    children: [
                      const TyloLogo(height: 30),
                      const Spacer(),
                      TextButton(
                        onPressed: () => context.push(Routes.signIn),
                        style: TextButton.styleFrom(
                          foregroundColor: TyloText.inverse,
                          textStyle: TyloType.bodyStrong,
                        ),
                        child: const Text('Log in'),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              // Overlaps the photograph so the two layers read as one surface.
              Container(
                decoration: const BoxDecoration(
                  color: TyloElevation.page,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(TyloRadius.x4xl),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1F1A1A2E),
                      blurRadius: 24,
                      offset: Offset(0, -8),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      TyloSpacing.x2xl,
                      TyloSpacing.x2xl,
                      TyloSpacing.x2xl,
                      TyloSpacing.md,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The pager needs a bounded height, but the copy inside
                        // it grows with the platform text-scale setting. The
                        // box is sized for the longest slide at default scale
                        // and each slide scrolls inside it, so a driver with
                        // large type set gets a scrollable slide rather than a
                        // clipped one.
                        SizedBox(
                          height: 210,
                          child: PageView.builder(
                            controller: _controller,
                            onPageChanged: (i) => setState(() => _page = i),
                            itemCount: _slides.length,
                            itemBuilder: (context, i) {
                              final slide = _slides[i];
                              return SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TyloIconChip(icon: slide.icon, size: 48),
                                    const SizedBox(height: TyloSpacing.md),
                                    Text(slide.title, style: TyloType.title),
                                    const SizedBox(height: TyloSpacing.x2xs),
                                    Text(slide.body, style: TyloType.body),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: TyloSpacing.md),
                        Row(
                          children: List.generate(_slides.length, (i) {
                            final active = i == _page;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.only(right: 6),
                              width: active ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? TyloBrand.defaultColor
                                    : TyloBrand.disabled,
                                borderRadius:
                                    BorderRadius.circular(TyloRadius.pilled),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: TyloSpacing.lg),
                        TyloButton(
                          label: isLast ? 'Get started' : 'Next',
                          onPressed: () {
                            if (isLast) {
                              // Eligibility first: a driver who cannot qualify
                              // should find out before filling in a form.
                              context.push(Routes.requirements);
                            } else {
                              _controller.nextPage(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                        ),
                        const SizedBox(height: TyloSpacing.x3xs),
                        TextButton(
                          onPressed: () => context.push(
                            isLast ? Routes.membership : Routes.requirements,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: TyloText.secondary,
                            textStyle: TyloType.bodyStrong,
                          ),
                          child: Text(
                            isLast ? 'See membership pricing' : 'Skip',
                          ),
                        ),
                      ],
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
}

/// Stands in for the photograph if the asset cannot be decoded.
const _brandWash = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [TyloPalette.primaryBase, TyloPalette.primary900],
);
