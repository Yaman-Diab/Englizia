import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/core/router/route_policy.dart';

/// Route pattern → access policy. The single source of truth for access
/// control; buttons may only mirror it. Unlisted routes need a guest or
/// member session.
const routePolicies = <String, RoutePolicy>{
  AppRoutes.splash: RoutePolicy.public,
  AppRoutes.welcome: RoutePolicy.signedOutOnly,
  AppRoutes.onboardingLanguage: RoutePolicy.signedOutOnly,
  // The steps a learner answers: also open to an account signed in with no
  // track yet, which they set up (ADR 23).
  AppRoutes.onboardingAudience: RoutePolicy.setup,
  AppRoutes.onboardingTrack: RoutePolicy.setup,
  AppRoutes.onboardingChildProfile: RoutePolicy.setup,
  AppRoutes.onboardingGrade: RoutePolicy.setup,
  AppRoutes.onboardingReason: RoutePolicy.setup,
  AppRoutes.onboardingGoal: RoutePolicy.setup,
  AppRoutes.onboardingChallenge: RoutePolicy.setup,
  AppRoutes.onboardingLevel: RoutePolicy.setup,
  AppRoutes.onboardingReminder: RoutePolicy.setup,
  AppRoutes.onboardingSaveProgress: RoutePolicy.signedOutOnly,
  // It ends the setting up itself, so it must stay open when that does.
  AppRoutes.onboardingFinishSetup: RoutePolicy.public,
  // Starts the session itself, so it must stay open when the session does.
  AppRoutes.onboardingPreparing: RoutePolicy.public,
  AppRoutes.onboardingKidWelcome: RoutePolicy.public,
  AppRoutes.signIn: RoutePolicy.withoutAccount,
  // A suspended guest is kept on it by the guard; a suspended member comes
  // from sign-in, signed out.
  AppRoutes.accountSuspended: RoutePolicy.public,
  // Opened as the session ends, so it must stay open when it has.
  AppRoutes.accountDeleted: RoutePolicy.public,
  AppRoutes.signInWithProvider: RoutePolicy.withoutAccount,
  AppRoutes.trialCode: RoutePolicy.withoutAccount,
  AppRoutes.emailCode: RoutePolicy.withoutAccount,
  AppRoutes.telegram: RoutePolicy.withoutAccount,
  // A recovery link can open these on a phone that is signed in.
  AppRoutes.forgotPassword: RoutePolicy.public,
  AppRoutes.forgotPasswordSent: RoutePolicy.public,
  AppRoutes.newPassword: RoutePolicy.public,
  AppRoutes.passwordChanged: RoutePolicy.public,
  // A link can open it on a phone signed out, or signed in as anyone.
  AppRoutes.verifyEmail: RoutePolicy.public,
  // Opened by a panel account, which has joined no track and is never sent
  // through onboarding's steps from it; the page says what it needs.
  AppRoutes.lessonPreview: RoutePolicy.public,
  AppRoutes.signUp: RoutePolicy.withoutAccount,
  AppRoutes.signUpWithProvider: RoutePolicy.withoutAccount,
  AppRoutes.legalTerms: RoutePolicy.public,
  AppRoutes.legalPrivacy: RoutePolicy.public,
};

RoutePolicy policyFor(String routePattern) =>
    routePolicies[routePattern] ?? RoutePolicy.requiresSession;
