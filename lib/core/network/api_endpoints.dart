/// Backend paths, one line each. Contract status lives in docs/api/.
abstract final class ApiEndpoints {
  // Confirmed in docs/api/openapi.json.
  static const refreshToken = '/api/v1/auth/refresh';
  // Confirmed in docs/api/openapi.json.
  static const register = '/api/v1/auth/register';
  // Confirmed in docs/api/openapi.json.
  static const login = '/api/v1/auth/login';
  // Confirmed in docs/api/openapi.json.
  static const logout = '/api/v1/auth/logout';
  // Confirmed in docs/api/openapi.json.
  static const googleSignIn = '/api/v1/auth/google';
  // Confirmed in docs/api/openapi.json.
  static const guestAccount = '/api/v1/auth/guest';
  // Confirmed in docs/api/openapi.json.
  static const trialSignIn = '/api/v1/auth/trial';
  // Confirmed in docs/api/openapi.json.
  static const upgradeGuestWithEmail = '/api/v1/auth/guest/upgrade/email';
  // Confirmed in docs/api/openapi.json.
  static const upgradeGuestWithGoogle = '/api/v1/auth/guest/upgrade/google';
  // Confirmed in docs/api/openapi.json: a code sent by email (N-33).
  static const emailCodeSend = '/api/v1/auth/email-code/send';
  // Confirmed in docs/api/openapi.json.
  static const emailCodeVerify = '/api/v1/auth/email-code/verify';
  // Confirmed in docs/api/openapi.json.
  static const upgradeGuestWithEmailCode =
      '/api/v1/auth/guest/upgrade/email-code';
  // Confirmed in docs/api/openapi.json: Telegram's bot (N-33).
  static const telegramStart = '/api/v1/auth/telegram/start';
  // Confirmed in docs/api/openapi.json.
  static const telegramCheck = '/api/v1/auth/telegram/check';
  // Confirmed in docs/api/openapi.json.
  static const upgradeGuestWithTelegram = '/api/v1/auth/guest/upgrade/telegram';
  // Confirmed in docs/api/openapi.json.
  static const onboarding = '/api/v1/app/me/onboarding';
  // Confirmed in docs/api/openapi.json.
  static const forgotPassword = '/api/v1/auth/password/forgot';
  // Confirmed in docs/api/openapi.json.
  static const verifyPasswordLink = '/api/v1/auth/password/reset/check';
  // Confirmed in docs/api/openapi.json.
  static const resetPassword = '/api/v1/auth/password/reset';

  // Confirmed in docs/api/openapi.json.
  static const me = '/api/v1/app/me';

  // Confirmed in docs/api/openapi.json: «حذف الحساب».
  static const accountDeletion = '/api/v1/app/me/deletion';

  // Confirmed in docs/api/openapi.json: «وسائل الدخول» (N-13, N-33).
  static const addPassword = '/api/v1/app/me/password';

  static String linkSignInMethod(String provider) =>
      '/api/v1/app/me/sign-in-methods/$provider';

  static String unlinkSignInMethod(String provider) =>
      '/api/v1/app/me/sign-in-methods/$provider/unlink';

  // Confirmed in docs/api/openapi.json (docs/api/me.md).
  static const profile = '/api/v1/app/me/profile';

  // Confirmed in docs/api/openapi.json: the goal and the reminder.
  static const learning = '/api/v1/app/me/learning';

  // Confirmed in docs/api/openapi.json: `PUT` and `DELETE`.
  static String pushToken(String deviceId) =>
      '/api/v1/app/devices/$deviceId/push-token';

  // Confirmed in docs/api/openapi.json.
  static const changePassword = '/api/v1/auth/password/change';
  // Confirmed in docs/api/openapi.json.
  static const emailResend = '/api/v1/auth/email/resend';
  // Confirmed in docs/api/openapi.json.
  static const emailChange = '/api/v1/auth/email';
  // Confirmed in docs/api/openapi.json.
  static const emailVerify = '/api/v1/auth/email/verify';

  // Confirmed in docs/api/openapi.json; a member's, with a session.
  static const tracks = '/api/v1/app/tracks';
  // Confirmed in docs/api/openapi.json: the learner's enrollments.
  static const enrollments = '/api/v1/app/enrollments';
  // Confirmed in docs/api/openapi.json: `?trackId=`.
  static const placement = '/api/v1/app/placement';
  // Confirmed in docs/api/openapi.json.
  static const placementSessions = '/api/v1/app/placement/sessions';
  // Confirmed in docs/api/openapi.json; answered without a session.
  static const systemConfig = '/api/v1/app/system/config';

  /// The cloud's speech to text (N-24): a recording of a spoken try.
  static const speechTranscriptions = '/api/v1/app/speech/transcriptions';

  /// The learner's words while they speak, a WebSocket (N-39).
  static const speechLive = '/api/v1/app/speech/live';

  /// The server's time (`serverTime`), which its waits are counted on.
  /// Confirmed in docs/api/openapi.json.
  static const systemPing = '/api/v1/app/system/ping';

  // Confirmed in docs/api/openapi.json.
  static String placementSession(String sessionId) =>
      '/api/v1/app/placement/sessions/$sessionId';

  // Confirmed in docs/api/openapi.json.
  static String placementStage(String sessionId, int stage) =>
      '/api/v1/app/placement/sessions/$sessionId/stages/$stage';

  // Confirmed in docs/api/openapi.json.
  static String placementChoose(String sessionId) =>
      '/api/v1/app/placement/sessions/$sessionId/choose';

  // Confirmed in docs/api/openapi.json: an enrollment is its track's.
  static String activeEnrollment(String trackId) =>
      '/api/v1/app/enrollments/$trackId/active';

  /// A kids' track's child: their name and age (N-26).
  static String enrollmentChild(String trackId) =>
      '/api/v1/app/enrollments/$trackId/child';

  /// The track's level as the learner has it: its units, their lessons, and
  /// what is open. Confirmed in docs/api/openapi.json.
  static String levelMap(String trackId) =>
      '/api/v1/app/enrollments/$trackId/map';

  // Confirmed in docs/api/openapi.json.
  static String enrollmentLevel(String trackId) =>
      '/api/v1/app/enrollments/$trackId/level';

  // Confirmed in docs/api/openapi.json.
  static String lesson(String lessonId) => '/api/v1/app/lessons/$lessonId';

  /// A lesson as an author last saved it, for a panel account; its id is the
  /// panel's own (`externalId`). Confirmed in docs/api/openapi.json.
  static String lessonPreview(String externalId) =>
      '/api/v1/app/preview/lessons/${Uri.encodeComponent(externalId)}';

  /// The address a lesson's video plays from, for a while. Confirmed in
  /// docs/api/openapi.json, as the next.
  static String lessonVideo(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/video';

  /// Where the learner stopped in a lesson, on any phone.
  static String lessonResume(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/resume';

  /// A unit's test, its questions with no keys. Confirmed in
  /// docs/api/openapi.json, as the next two.
  static String unitTest(String testId) => '/api/v1/app/unit-tests/$testId';

  /// The whole test, sent at once.
  static String unitTestSubmissions(String testId) =>
      '/api/v1/app/unit-tests/$testId/submissions';

  /// «انتقل» or «ابقَ» on the level the server suggests.
  static String levelCheckChoice(String checkId) =>
      '/api/v1/app/level-checks/$checkId/choose';

  /// The answers kept on the phone, in batches. Confirmed in
  /// docs/api/openapi.json.
  static const sync = '/api/v1/app/sync';

  /// One spoken answer, judged while the learner waits. Its reply is the
  /// sync's.
  static const speakAnswers = '/api/v1/app/speak-answers';

  // ASSUMPTION(api): docs/api/lessons.md.
  static String lessonAnswerReview(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/answers/review';

  static String lessonWords(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/words';

  static String lessonContentDone(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/content-done';

  static String lessonShadowing(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/shadowing';

  /// A learner's best and last shadowing of each sentence, by `lessonId`.
  static const shadowingBests = '/api/v1/app/shadowing';

  static const wordBank = '/api/v1/app/word-bank';

  static const wordBankReviews = '/api/v1/app/word-bank/reviews';

  /// Today against the goal, the week day by day, and the points.
  static const progressSummary = '/api/v1/app/progress/summary';

  /// What is due for review today, for home's box and «تدرّب»'s badge.
  static const reviewToday = '/api/v1/app/review/today';

  static String wordBankWord(String wordId) =>
      '/api/v1/app/word-bank/words/$wordId';

  /// «مفاهيم للتقوية»: the bank, today's questions with their keys. Its
  /// answers go through [sync].
  static const mistakeBank = '/api/v1/app/mistake-bank';

  /// «أبلغ عن مشكلة», from a lesson or the mistake bank.
  static const contentReports = '/api/v1/app/content-reports';

  // Confirmed in docs/api/openapi.json (docs/api/explanations.md).
  static const explanations = '/api/v1/app/explanations';

  static String explanationRating(String explanationId) =>
      '/api/v1/app/explanations/$explanationId/rating';

  /// «تحدّث»: the track's scenarios by unit. Confirmed in
  /// docs/api/openapi.json, as the next four.
  static String conversationList(String trackId) =>
      '/api/v1/app/enrollments/$trackId/conversations';

  /// An AI conversation; a written one's runs go through [sync].
  static const conversations = '/api/v1/app/conversations';

  static String conversation(String sessionId) =>
      '/api/v1/app/conversations/$sessionId';

  /// A sentence of a scenario in the server's voice (N-39); `lineId` is
  /// `intro`, `opening`, `s1`, a script line's id, `l4-b` or `l4-b-reply`.
  static String voiceLine(String lessonId, String versionId, String lineId) =>
      '/api/v1/app/lessons/$lessonId/voice-lines/'
      '${Uri.encodeComponent(lineId)}?lessonVersionId=$versionId';

  static String conversationTurns(String sessionId) =>
      '/api/v1/app/conversations/$sessionId/turns';

  static String conversationFinish(String sessionId) =>
      '/api/v1/app/conversations/$sessionId/finish';

  static const studentQuestions = '/api/v1/app/student-questions';

  static String questionMessages(String questionId) =>
      '$studentQuestions/$questionId/messages';

  static String lessonQuestions(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/student-questions';

  static String lessonQuestionsSeen(String lessonId) =>
      '${lessonQuestions(lessonId)}/seen';

  // ASSUMPTION(api): docs/api/lessons.md.
  static String lessonWatch(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/watch';

  static String lessonCompletion(String lessonId) =>
      '/api/v1/app/lessons/$lessonId/complete';
}
