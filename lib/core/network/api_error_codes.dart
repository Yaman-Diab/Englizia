/// Stable error codes the server sends in `error.code` (docs/api/README.md).
/// The app chooses its own text by code, never shows the server's message.
abstract final class ApiErrorCodes {
  /// 400: one or more fields are invalid; see `error.details`.
  static const validationFailed = 'validation.failed';

  /// 401: the request needs a signed-in session.
  static const unauthenticated = 'auth.unauthenticated';

  /// 401 from the refresh endpoint: the refresh token is invalid, expired
  /// or revoked; the session is over.
  static const refreshTokenInvalid = 'auth.refresh_token_invalid';

  /// 400 from a recovery link's token: expired, used already, replaced by a
  /// newer one or unknown, one answer for all.
  static const linkInvalid = 'auth.reset_token_invalid';

  /// 400 from the link that confirms an email, for the same reasons.
  static const emailLinkInvalid = 'auth.email_link_invalid';

  /// 400 from the password change: the current password is wrong. Not a
  /// 401, as the session still stands.
  static const currentPasswordInvalid = 'auth.current_password_invalid';

  /// 429 from sign-in: five wrong passwords lock the account five minutes;
  /// `Retry-After` says what is left (the backend, 2026-12-16).
  static const lockedOut = 'auth.locked_out';

  /// 429: over 30 sign-in requests a minute from one address; `Retry-After`
  /// says how long, at times under a minute (the backend, 2026-12-16).
  static const rateLimitExceeded = 'rate_limit.exceeded';

  /// 400 from the account's deletion: no proof was sent, or one that isn't
  /// the account's. How the account signs in is read again.
  static const reauthRequired = 'account.reauth_required';

  /// 400 from the account's deletion: Google's or Apple's token is too old
  /// or another account's. Signing in to it again gives a new one.
  static const reauthInvalid = 'account.reauth_invalid';

  /// 403 from the account's deletion: a team's or a trial account, which
  /// isn't deleted from the app.
  static const deletionNotAllowed = 'account.deletion_not_allowed';

  /// 401 from Google sign-in: the ID token failed Google's checks, or was
  /// made for another client than the server's.
  static const googleTokenInvalid = 'auth.google_token_invalid';

  /// 409: the email has an account. From Google sign-in, one Google did not
  /// verify, so the two are not joined.
  static const emailTaken = 'auth.email_taken';

  /// 409 from Google sign-in: the email's account is linked to another
  /// Google account.
  static const externalLoginConflict = 'auth.external_login_conflict';

  /// 426 from any `/app/` call: this app's version is below the server's
  /// minimum (`X-App-Version`).
  static const updateRequired = 'app.update_required';

  /// 409 from a guest's upgrade: the account has a login already, so it
  /// was upgraded (a retry after a lost answer).
  static const notGuest = 'auth.not_guest';

  /// 400 from a trial code's sign-in: no such code.
  static const trialCodeInvalid = 'auth.trial_code_invalid';

  /// 409 from a trial code's sign-in: the code is bound to another phone;
  /// the teacher asks the admin to free it.
  static const trialCodeInUse = 'auth.trial_code_in_use';

  /// 422 from a trial code's sign-in: its 14 days are over.
  static const trialCodeExpired = 'auth.trial_code_expired';

  /// 403: the account was disabled from the dashboard.
  static const accountDisabled = 'auth.account_disabled';

  /// 409 from a placement stage: not the session's current one (sent twice,
  /// or the session is over). Read the session and go on from it.
  static const placementStageNotCurrent = 'placement.stage_not_current';

  /// 409 from «اختر»: an older session than the account's latest result.
  static const placementSessionNotLatest = 'placement.session_not_latest';

  /// 409 from «ابدأ الاختبار»: the 30 days since the last result aren't over.
  static const placementRetakeNotYet = 'placement.retake_not_yet';

  /// 422 from a level's change: the track moves to its next level by
  /// itself; only a grade is chosen.
  static const gradeChangeNotAllowed = 'enrollment.grade_change_not_allowed';

  /// `404`: the account hasn't joined the track asked about.
  static const enrollmentNotFound = 'enrollment.not_found';

  /// 422 from a unit test's submission: a failed try's wait isn't over;
  /// `Retry-After` says how long.
  static const unitTestRetryNotYet = 'unit_test.retry_not_yet';

  /// 422 from a unit test: the unit is locked, or a lesson isn't done on the
  /// server yet (its answers may still be on the phone).
  static const unitTestLocked = 'unit_test.locked';

  /// The app's own, never the server's: an account that has joined no track,
  /// which home finds when the enrollments come empty.
  static const noTrackJoined = 'app.no_track_joined';

  /// `422`: a level check answered before, or closed (the learner left the
  /// level, or the level suggested is no longer published); `404`: unknown.
  static const levelCheckAlreadyChosen = 'level_check.already_chosen';
  static const levelCheckClosed = 'level_check.closed';
  static const levelCheckNotFound = 'level_check.not_found';

  /// 409 from the push token: another account saved the same one at that
  /// moment; sent again, it is taken.
  static const contentDuplicate = 'content.duplicate';

  /// 404: no such endpoint on this server.
  static const routeNotFound = 'route.not_found';

  /// 404 from any call of the account's own: it was deleted, or waits to
  /// be, while its access token still works.
  static const userNotFound = 'user.not_found';

  /// 422 from the AI calls: the assistant was turned off.
  static const aiOff = 'ai.off';

  /// 422: no AI for a child (NFR-05).
  static const aiKidsMode = 'ai.kids_mode';

  /// 403: a guest or a trial account has no AI.
  static const aiAccountNotAllowed = 'ai.account_not_allowed';

  /// 429: today's AI conversations are used up.
  static const aiDailyLimit = 'ai.daily_limit';

  /// 429: the month's AI budget is spent, for everyone.
  static const aiMonthlyBudget = 'ai.monthly_budget';

  /// 409 from a turn: the conversation ended; read its summary.
  static const conversationFinished = 'conversation.finished';

  /// 403 from a report: a trial or a team's account, which sends none.
  static const contentReportNotAllowed = 'content_report.account_not_allowed';

  /// 413 from the sync: more answers than one request may carry.
  static const syncBatchTooLarge = 'sync.batch_too_large';

  /// 413 from the word bank's reviews: more than one request may carry.
  static const wordBankBatchTooLarge = 'word_bank.batch_too_large';

  /// 422: the control panel turned this way of signing in off
  /// (`system/config`'s `signIn`, N-33).
  static const signInMethodOff = 'auth.sign_in_method_off';

  /// 400 from sending an email code: the address's domain takes no mail.
  static const emailDomainInvalid = 'auth.email_domain_invalid';

  /// 400 from checking an email code: wrong, or ended (its time is over, or
  /// it was the fifth wrong try).
  static const emailCodeInvalid = 'auth.email_code_invalid';

  /// 429 from sending a code or a link again too soon, with `Retry-After`.
  static const resendTooSoon = 'auth.resend_too_soon';

  /// 429 from sending an email code: today's codes for the address are used.
  static const codeDailyLimit = 'auth.code_daily_limit';

  /// 429 from starting a Telegram sign-in: today's tries for the number are
  /// used.
  static const telegramDailyLimit = 'auth.telegram_daily_limit';

  /// 400 from a Telegram sign-in's secret: unknown, ended or used.
  static const telegramSecretInvalid = 'auth.telegram_secret_invalid';

  /// 403: a guest's or a trial's account has no sign-in methods to change.
  static const accountNotAllowed = 'account.not_allowed';

  /// 422 from unlinking a way in: it is the account's only one.
  static const lastSignInMethod = 'account.last_sign_in_method';

  /// 409 from adding a password: the account has one.
  static const passwordExists = 'account.password_exists';

  /// 422 from adding a password: the account has no email to go with it.
  static const noEmail = 'account.no_email';
}
