import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router.dart';
import '../../theme/tokens.dart';
import '../../widgets/tylo_widgets.dart';

/// Value-proposition carousel.
///
/// This is the App Store Guideline 4.2 defence. A pre-registration app that is
/// only a signup form reads as "minimum functionality" to a reviewer, so the
/// app has to communicate standalone value before asking for anything.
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
      title: 'Keep 100% of your fare',
      body:
          'TYLO drivers pay a simple weekly or monthly membership and keep every dollar of the fare. No per-ride commission, ever.',
    ),
    (
      title: 'Reserve your place now',
      body:
          'Pre-register before launch to secure your position on the driver waitlist and be first to go online in Miami-Dade and Broward.',
    ),
    (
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

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: _slides.length,
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.all(TyloSpacing.x2xl),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Same height as the type it replaced. Light surface,
                        // so the dark cut of the wordmark.
                        const TyloLogo(
                          height: TyloFontSize.x2xl,
                          variant: TyloLogoVariant.dark,
                        ),
                        const SizedBox(height: TyloSpacing.x4xl),
                        Text(slide.title,
                            style: Theme.of(context).textTheme.displayLarge),
                        const SizedBox(height: TyloSpacing.md),
                        Text(slide.body,
                            style: Theme.of(context).textTheme.bodyLarge),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) {
                final active = i == _page;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active ? TyloBrand.defaultColor : TyloPalette.neutral25,
                    borderRadius: BorderRadius.circular(TyloRadius.pilled),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.all(TyloSpacing.md),
              child: Column(
                children: [
                  TyloButton(
                    label: isLast ? 'Get started' : 'Next',
                    onPressed: () {
                      if (isLast) {
                        // Eligibility first: a driver who cannot qualify should
                        // find out before filling in a form.
                        context.push(Routes.requirements);
                      } else {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                  if (isLast)
                    TextButton(
                      onPressed: () => context.push(Routes.membership),
                      child: const Text('See membership pricing'),
                    )
                  else
                    TextButton(
                      onPressed: () => context.push(Routes.requirements),
                      child: const Text('Skip'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
