import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'models/preregistration.dart';
import 'screens/account/account_screen.dart';
import 'screens/account/delete_account_screen.dart';
import 'screens/auth/create_account_screen.dart';
import 'screens/auth/otp_screen.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/verify_email_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/info/earnings_screen.dart';
import 'screens/info/membership_screen.dart';
import 'screens/info/requirements_screen.dart';
import 'screens/onboarding/documents_screen.dart';
import 'screens/onboarding/get_started_screen.dart';
import 'screens/onboarding/licence_screen.dart';
import 'screens/onboarding/personal_info_screen.dart';
import 'screens/onboarding/under_review_screen.dart';
import 'screens/onboarding/vehicle_info_screen.dart';
import 'screens/onboarding/verification_screen.dart';
import 'screens/push_opt_in_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/upgrade_screen.dart';
import 'screens/waitlist/referral_screen.dart';
import 'screens/waitlist/waitlist_screen.dart';
import 'state/app_state.dart';

abstract final class Routes {
  static const splash = '/';
  static const upgrade = '/upgrade';

  static const welcome = '/welcome';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const otp = '/otp';
  static const verifyEmail = '/verify-email';
  static const emailVerified = '/email-verified';

  static const membership = '/membership';
  static const earnings = '/earnings';
  static const requirements = '/requirements';

  /// Step 1 of 6. Owns no server state — it is the pitch, not a form.
  static const getStarted = '/onboarding/get-started';
  static const personalInfo = '/onboarding/personal-info';
  static const licence = '/onboarding/licence';
  static const vehicleInfo = '/onboarding/vehicle';
  static const documents = '/onboarding/documents';
  static const verification = '/onboarding/verification';

  /// Shown after submitting, before the waitlist becomes the home screen.
  static const underReview = '/under-review';

  static const pushOptIn = '/push-opt-in';
  static const waitlist = '/waitlist';
  static const referral = '/referral';
  static const account = '/account';
  static const deleteAccount = '/account/delete';
}

/// Routing is driven by server state, not by navigation history.
///
/// [_redirect] is the single place that decides where a driver belongs. Drivers
/// abandon onboarding constantly and come back days later from a push
/// notification; if resume position lived in client state they would land in
/// the wrong step or start over.
GoRouter buildRouter(AppState state) {
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: state,
    redirect: (context, routerState) => _redirect(state, routerState.matchedLocation),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: Routes.upgrade, builder: (_, __) => const UpgradeScreen()),

      // The splash hands over with a 600ms ease-in cross-fade, matching the
      // transition in the design. Only this route overrides the default
      // platform transition — everywhere else should feel native.
      GoRoute(
        path: Routes.welcome,
        pageBuilder: (_, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 600),
          child: const WelcomeScreen(),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeIn),
            child: child,
          ),
        ),
      ),
      GoRoute(path: Routes.signIn, builder: (_, __) => const SignInScreen()),
      GoRoute(path: Routes.signUp, builder: (_, __) => const CreateAccountScreen()),
      GoRoute(
        path: Routes.verifyEmail,
        builder: (_, s) => VerifyEmailScreen(email: s.extra as String? ?? ''),
      ),
      GoRoute(
        path: Routes.emailVerified,
        builder: (_, __) => const EmailVerifiedScreen(),
      ),
      GoRoute(path: Routes.membership, builder: (_, __) => const MembershipScreen()),
      GoRoute(path: Routes.earnings, builder: (_, __) => const EarningsScreen()),
      GoRoute(path: Routes.requirements, builder: (_, __) => const RequirementsScreen()),
      GoRoute(
        path: Routes.otp,
        builder: (_, s) {
          final extra = s.extra as Map<String, dynamic>? ?? const {};
          return OtpScreen(
            channel: extra['channel'] as String? ?? 'phone',
            destination: extra['destination'] as String? ?? '',
            referralCode: extra['referralCode'] as String?,
          );
        },
      ),

      GoRoute(path: Routes.getStarted, builder: (_, __) => const GetStartedScreen()),
      GoRoute(path: Routes.personalInfo, builder: (_, __) => const PersonalInfoScreen()),
      GoRoute(path: Routes.licence, builder: (_, __) => const LicenceScreen()),
      GoRoute(path: Routes.vehicleInfo, builder: (_, __) => const VehicleInfoScreen()),
      GoRoute(path: Routes.documents, builder: (_, __) => const DocumentsScreen()),
      GoRoute(path: Routes.verification, builder: (_, __) => const VerificationScreen()),
      GoRoute(path: Routes.underReview, builder: (_, __) => const UnderReviewScreen()),

      GoRoute(path: Routes.pushOptIn, builder: (_, __) => const PushOptInScreen()),
      GoRoute(path: Routes.waitlist, builder: (_, __) => const WaitlistScreen()),
      GoRoute(path: Routes.referral, builder: (_, __) => const ReferralScreen()),
      GoRoute(path: Routes.account, builder: (_, __) => const AccountScreen()),
      GoRoute(path: Routes.deleteAccount, builder: (_, __) => const DeleteAccountScreen()),
    ],
  );
}

/// Pricing, earnings and eligibility. Reachable whether or not the driver has
/// signed in — they are the reason someone signs up in the first place.
const _informational = {
  Routes.membership,
  Routes.earnings,
  Routes.requirements,
};

String? _redirect(AppState state, String location) {
  // An unsupported client can do nothing useful, so this outranks everything.
  if (state.upgradeRequired) {
    return location == Routes.upgrade ? null : Routes.upgrade;
  }

  switch (state.phase) {
    case SessionPhase.starting:
      return location == Routes.splash ? null : Routes.splash;

    case SessionPhase.signedOut:
      const authRoutes = {
        Routes.welcome,
        Routes.signIn,
        Routes.signUp,
        Routes.otp,
        // A verification link may be opened on a device with no session; the
        // screen consumes the token and then asks the driver to sign in.
        Routes.emailVerified,
        ..._informational,
      };
      return authRoutes.contains(location) ? null : Routes.welcome;

    case SessionPhase.signedIn:
      final app = state.application;
      // Signed in but the application has not loaded yet — hold on splash
      // rather than flashing a screen with no data.
      if (app == null) return location == Routes.splash ? null : Routes.splash;

      if (app.isDraft) {
        return _onboardingRedirect(app, location);
      }

      // A rejected document hands the application back to the driver.
      if (app.hasRejectedDocuments && location == Routes.waitlist) {
        return Routes.documents;
      }

      const postSubmit = {
        ..._informational,
        Routes.pushOptIn,
        Routes.waitlist,
        Routes.referral,
        Routes.account,
        Routes.deleteAccount,
        Routes.documents,
      };
      return postSubmit.contains(location) ? null : Routes.waitlist;
  }
}

/// Keeps a draft application inside the onboarding stack, at or before the
/// furthest step the server has recorded. Completed steps stay reachable
/// backwards so a driver can correct an earlier answer.
String? _onboardingRedirect(PreregistrationState app, String location) {
  const order = [
    Routes.getStarted,
    Routes.personalInfo,
    Routes.licence,
    Routes.vehicleInfo,
    Routes.documents,
    Routes.verification,
  ];

  final target = switch (app.nextStep) {
    OnboardingStep.personalInfo || null => Routes.personalInfo,
    OnboardingStep.license => Routes.licence,
    OnboardingStep.vehicleInfo => Routes.vehicleInfo,
    OnboardingStep.documents => Routes.documents,
    OnboardingStep.verification => Routes.verification,
  };

  // Account and its deletion screen must stay reachable mid-onboarding —
  // App Store 5.1.1(v) does not exempt a half-finished signup.
  if (location == Routes.account || location == Routes.deleteAccount) return null;

  // Email verification runs alongside onboarding rather than gating it: the
  // driver is already signed in, and blocking the form behind a link would
  // strand anyone who mistyped their address.
  if (location == Routes.verifyEmail || location == Routes.emailVerified) {
    return null;
  }

  final currentIndex = order.indexOf(location);
  if (currentIndex == -1) return target;

  // Allow anywhere up to the furthest recorded step; push forward otherwise.
  return currentIndex <= order.indexOf(target) ? null : target;
}
