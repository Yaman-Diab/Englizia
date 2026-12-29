/// Route paths: kebab-case, sub-screens nested under their parent.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const home = '/';

  /// The dev page: theme, language, the mocks' scenarios (reached from home
  /// in mock mode only).
  static const foundation = '/dev';
  static const welcome = '/welcome';
  static const onboardingLanguage = '/onboarding/language';
  static const onboardingAudience = '/onboarding/audience';
  static const onboardingTrack = '/onboarding/track';
  static const onboardingChildProfile = '/onboarding/child-profile';
  static const onboardingGrade = '/onboarding/grade';
  static const onboardingReason = '/onboarding/reason';
  static const onboardingGoal = '/onboarding/goal';
  static const onboardingChallenge = '/onboarding/challenge';
  static const onboardingLevel = '/onboarding/level';
  static const onboardingReminder = '/onboarding/reminder';
  static const onboardingSaveProgress = '/onboarding/save-progress';

  /// In "save progress"'s place for an account already signed in.
  static const onboardingFinishSetup = '/onboarding/finish-setup';
  static const onboardingPlacement = '/onboarding/placement-test';
  static const placementQuestions = '/onboarding/placement-test/questions';
  static const placementResult = '/onboarding/placement-test/result';
  static const onboardingPreparing = '/onboarding/preparing';
  static const onboardingKidWelcome = '/onboarding/kid-welcome';
  static const signIn = '/sign-in';
  static const accountSuspended = '/account-suspended';
  static const signInWithProvider = '/sign-in/provider';
  static const trialCode = '/sign-in/trial-code';

  /// «أدخل الرمز»: the code sent by email (N-33); opened with its
  /// `EmailCodeArgs`.
  static const emailCode = '/sign-in/email-code';

  /// Telegram's screens (N-33); opened with `TelegramArgs`, or none from
  /// sign-in.
  static const telegram = '/sign-in/telegram';
  static const forgotPassword = '/forgot-password';
  static const forgotPasswordSent = '/forgot-password/sent';

  /// The path of the link in a recovery email (docs/api/auth.md).
  static const newPassword = '/reset-password';
  static const passwordChanged = '/reset-password/done';

  static const unit = '/units/:unitId';
  static const levelComplete = '/level-complete';
  static const celebration = '/celebration';
  static const lessonGrammar = '/lessons/:lessonId/grammar';
  static const lessonText = '/lessons/:lessonId/text';
  static const lessonVideo = '/lessons/:lessonId/video';
  static const lessonVocabulary = '/lessons/:lessonId/vocabulary';
  static const lessonShadowing = '/lessons/:lessonId/shadowing';
  static const lessonExercises = '/lessons/:lessonId/exercises';

  /// A shadowing question's sentences; the question travels as `extra`.
  static const lessonShadowingQuestion =
      '/lessons/:lessonId/exercises/shadowing';
  static const unitTest = '/unit-tests/:testId';
  static const lessonKids = '/lessons/:lessonId/kids';
  static const lessonComplete = '/lessons/:lessonId/complete';

  /// Screens a lesson's end leads to, not built yet.
  static const savedWords = '/words';
  static const practice = '/practice';
  static const practiceReview = '/practice/review';
  static const practiceConcepts = '/practice/concepts';
  static const practiceConceptSession = '/practice/concepts/session';
  static const practiceSentences = '/practice/sentences';
  static const talk = '/talk';
  static const kidsWords = '/kids/words';
  static const kidsReview = '/kids/words/review';
  static const talkScenario = '/talk/scenarios/:scenarioId';
  static const me = '/me';
  static const meSettings = '/me/settings';
  static const meSettingsPassword = '/me/settings/password';
  static const meSettingsDelete = '/me/settings/delete';

  /// «وسائل الدخول» (12.04), and Telegram's screens to link a number or to
  /// confirm a change, opened with `TelegramArgs`.
  static const meSignInMethods = '/me/settings/sign-in-methods';
  static const meTelegram = '/me/settings/telegram';
  static const accountDeleted = '/account-deleted';
  static const meSettingsDownloads = '/me/settings/downloads';
  static const meSettingsLicenses = '/me/settings/licenses';

  /// Joining another track: its questions, opened with their
  /// `OnboardingPath`, then the joining itself.
  static const meJoin = '/me/join';
  static const meJoinChild = '/me/join/child';
  static const meJoinGrade = '/me/join/grade';
  static const meJoinLevel = '/me/join/level';
  static const meQuestions = '/me/questions';

  /// «نذكّرك بدرسك؟», once after the first lesson (design "Notifications").
  static const notificationPrompt = '/notifications/prompt';

  static String unitOf(String unitId) => '/units/$unitId';

  static String grammarOf(String lessonId) => '/lessons/$lessonId/grammar';

  static String textOf(String lessonId) => '/lessons/$lessonId/text';

  static String videoOf(String lessonId) => '/lessons/$lessonId/video';

  static String kidsOf(String lessonId) => '/lessons/$lessonId/kids';

  static String vocabularyOf(String lessonId) =>
      '/lessons/$lessonId/vocabulary';

  static String shadowingOf(String lessonId) => '/lessons/$lessonId/shadowing';

  static String shadowingQuestionOf(String lessonId) =>
      '/lessons/$lessonId/exercises/shadowing';

  /// A scenario; opened as a unit's lesson, [lessonId] goes on to its
  /// exercises after the conversation.
  static String talkScenarioOf(String scenarioId, {String? lessonId}) =>
      '/talk/scenarios/$scenarioId${lessonId == null ? '' : '?lesson=$lessonId'}';

  static String exercisesOf(String lessonId) => '/lessons/$lessonId/exercises';

  static String unitTestOf(String testId) => '/unit-tests/$testId';

  static String completeOf(String lessonId) => '/lessons/$lessonId/complete';

  /// The path of the link that confirms an email (docs/api/auth.md).
  static const verifyEmail = '/verify-email';

  /// A lesson's preview link, by the lesson's id in the panel (N-8).
  static const lessonPreview = '/open/:externalId';

  static String lessonPreviewOf(String externalId) =>
      '/open/${Uri.encodeComponent(externalId)}';
  static const signUp = '/sign-up';
  static const signUpWithProvider = '/sign-up/provider';
  static const legalTerms = '/legal/terms';
  static const legalPrivacy = '/legal/privacy';
}
