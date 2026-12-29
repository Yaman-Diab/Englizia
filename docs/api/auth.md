# Accounts and sessions

Status: **live** on the dev server (docs/api/openapi.json): register, login, refresh, logout, Google and Apple sign-in, the guest account and its upgrades, onboarding's answers, password recovery, the password change and the email's confirmation; the app uses all but Apple's. The real answers the app was checked against are in `test/fixtures/api/auth_*.json` and `app_*.json`.
Decision: guest mode is back by the owner's decision (2026-10-27, ADR 10), as a **server-side guest account** (`accountType: "guest"`). This reverses student doc §4.3 ("no guest mode") and server doc §26's table row ("no guest accounts"); both documents need updating.

Every session's `user.accountType` (`standard`, `guest`) says whose it is; the app keeps it with the tokens.

## `POST /api/v1/auth/guest`

Creates the anonymous guest account of this phone when the learner chooses «متابعة كضيف» on "save progress". Sent without a token. `CreateGuestRequest { deviceId, platform, displayName }`: the app sends the id the server gave this phone (null the first time), its `DevicePlatform`, and no name (the server names it «متعلّم»). Answer `201` with a `TokenResponse` whose user is `accountType: "guest"` (`test/fixtures/api/auth_guest_created.json`). The onboarding answers follow at once (below). The guest can learn like any learner, but has no credentials until it is upgraded.

## `POST /api/v1/app/me/onboarding`

Onboarding's answers for a new account, sent right after it is made, whichever way: a guest, an email account from "save progress", or a Google account the sign-in made (`isNewUser: true`) from "save progress". Sent with the **new account's own token**, as its session hasn't started on the phone yet. An account already signed in that never took them (one a sign-in made) sends them with its token at the end of onboarding's steps, in "save progress"'s place (ADR 23). `OnboardingRequest`:

| Field | From the app |
|---|---|
| `uiLanguage` | The app's language, `ar` or `en` |
| `timeZone` | The phone's zone by its IANA name (`Asia/Damascus`), read through `flutter_timezone`. When the phone names none the server would take (`GMT+03:00`), its offset as an `Etc/GMT` zone (`Etc/GMT-3` for UTC+3; `UTC` when the offset has minutes). STATUS D-043 |
| `learnerKind` | `adult`, `child` or `school_student`, from "who will learn" |
| `trackId` | The track the audience leads to |
| `start`, `levelId` | By the track's `entryMode`, as the server refuses any other (`422 enrollment.start_invalid`, `details[].code` `not_allowed` or `required`; the backend's answers of 2026-11-23, §2.1). `placement`: `start` is `placement` for the test or `beginner` for «ابدأ من البداية دون اختبار», and no `levelId`: the server starts at the first published level. `grade_choice`: no `start`, and the grade's `levelId`. `direct`: neither. Fields a track doesn't take are left out, not sent as `null`; so is `child` without a child. The same rules hold for `POST /api/v1/app/enrollments` |
| `child` | `{name, age}` on the child path, else null; the name up to 40 characters (the backend's note N-26) |
| `learningReasons` | The reasons chosen, as the server names them |
| `dailyGoalMinutes`, `streakGoalDays` | The goal and the streak challenge |
| `reminderTime` | `"HH:mm:ss"`, phone time, or null for none |

Answers `200 OnboardingResultDto { user, enrollment }`; the app doesn't read it yet. If the answers fail, a retry of the same way sends only them and makes no second account (by email, for the same address only: another one typed registers anew); a `409 onboarding.already_done` is taken as answered already, as the backend confirms.

## Upgrading a guest

The guest account becomes a member's **in place**: same account, progress, points and streak. Both are sent with the guest's own session, which carries on as the member's (the answer is the account, `UserDto`, not new tokens).

- `POST /api/v1/auth/guest/upgrade/email` `{ email, password, displayName }`, from "create an account" on «أنا»'s guest card. `409 auth.email_taken` says the email has an account (the app says so and offers sign-in).
- `POST /api/v1/auth/guest/upgrade/google` `{ idToken }`, when a guest signs in with Google. `409 auth.external_login_conflict` means that Google account has an account already: the app then signs in to it with the same token (`POST /api/v1/auth/google`), leaving the guest behind.
- `409 auth.not_guest` (a login is there already) is taken as upgraded: a retry after a lost answer.
- `POST /api/v1/auth/guest/upgrade/apple` exists too; Apple's sign-in isn't built.

## `POST /api/v1/auth/password/forgot`

Step 1 of password recovery (S §5.2): `ForgotPasswordRequest { "email": "user@example.com" }`, sent without a token. The server mails a link to set a new password (valid one hour, once) **if** the email has an account, and answers the same way either way (`202`, empty `data`), so no screen can tell which emails are registered. An address that isn't one is a `400 validation.failed` on `email`. It limits requests per email and per device; the app treats `429` as sent too. Other errors (connection, server) show a retry.

"Check your email" sends the same request again after a growing wait the app keeps (1, 2, then 5 minutes, S §5.2), so the server's own limit should allow at least that. The link must open the app directly (App Links and Universal Links, not Firebase Dynamic Links, which are shut down).

Status: **live**, used (the mock always sends).

## The link in the recovery email

`https://engleazia.com/reset-password?token=<token>&email=<email>` opens the app's "set a new password" screen (S §5.2), which shows the email while the token is checked, and hands it to "forgot your password" when the link has expired. A link without a token counts as expired; without an email the screen only leaves that line out. Host and path are the backend's (2026-12-17; `android/app/src/main/AndroidManifest.xml`, STATUS D-024): `engleazia.com` is served by it, with `/.well-known/assetlinks.json` for `com.engleazia.app` and the debug key, and a simple page for a phone without the app, or a computer. The release key's fingerprint is still to be added; iOS's apple-app-site-association waits for the Apple Team ID, and answers 404 until then.

## `POST /api/v1/auth/password/reset/check`

`CheckResetTokenRequest { "token": "..." }`, sent without a session token, when the screen opens and before the field shows. `200` with `ResetTokenInfo { email, purpose, minPasswordLength }` for a good link; the app shows the link's own email and doesn't read this one, and the field's rule is `minPasswordLength` (8 when it doesn't come). Nothing says the rule to the other forms, creating an account and changing the password: they keep to 8, the server's own (`minimum_length`). A link expired, used already or unknown is one answer for all three: `400` with `auth.reset_token_invalid` (`test/fixtures/api/auth_link_invalid.json`), which the app reads as an expired link wherever it comes, not as a form error (`FailureMapper`).

Status: **live**, used (the mock: any token but `expired` is good, and `expired` answers as the server does).

## `POST /api/v1/auth/password/reset`

`ResetPasswordRequest { "token", "newPassword", "deviceId", "platform" }`, sent without a session token. The token works once. Success ends the account's other sessions and answers with a `TokenResponse`, the session that signs the learner in on this phone; a `200` with no tokens means the password changed but no session started, and the learner signs in by hand. `400 auth.reset_token_invalid` as above, `400 validation.failed` naming `newPassword` for a password the server refuses (`test/fixtures/api/auth_password_reset_validation_failed.json`).

Status: **live**, used (the mock answers like register; the token `offline` fails with no connection, and `no-session` answers with no tokens).

## Confirming the email

The first link goes out by itself when an account is made with an email (S §5.3). The app reads the state from `GET /api/v1/app/me` (live: `email`, `emailVerified`), when home opens and on coming back to the app, so confirming on another device is noticed. It shows nothing with no `email` or with `emailVerified: true`, so **accounts from Google and Apple must arrive with `emailVerified: true`**. `UserDto.authMethods` says how an account signs in; «وسائل الدخول» and «أكّد أنك صاحب الحساب» read it ([me.md](me.md)).

The link is `https://engleazia.com/verify-email?token=<token>`, valid and opening the app like the recovery link (STATUS D-024). All three below are **live**, used:

- `POST /api/v1/auth/email/verify`: `VerifyEmailRequest { "token": "..." }`, sent without a session, as the phone may be signed out. `200`, or `400 auth.email_link_invalid` for a link expired, used, replaced or unknown, read as the recovery's `auth.reset_token_invalid` is (`test/fixtures/api/auth_email_verify_link_invalid.json`).
- `POST /api/v1/auth/email/resend`: with the session, no body. Sends the link again (`202`). The app waits 1, 2, then 5 minutes between tries, so the server's limit should allow that; `429` counts as sent. `409` is likely an email confirmed already, which the next read of `/app/me` shows.
- `PUT /api/v1/auth/email`: `ChangeEmailRequest { "newEmail": "..." }`, with the session. Corrects the address and sends a link there (`202`). `409` when it has an account, `400` (`validation.failed`) when refused.

Questions for the backend team: whether correcting the email will ask for the password again after some time (it would need a step the design doesn't draw, STATUS D-052), and whether the 3 days a hidden reminder stays hidden should be a setting of the panel.

## `POST /api/v1/auth/google` and `POST /api/v1/auth/apple`

Both are live; the app uses Google's (ADR 20), Apple's isn't built. Both answer with a `TokenResponse` whose `isNewUser` says the sign-in made the account.

**Google.** `GoogleSignInRequest { idToken, deviceId, platform }`, sent without the session's token. The `idToken` comes from Google's sheet on the phone and is made for the server's own OAuth client (a "Web application" client, `GOOGLE_SERVER_CLIENT_ID` in the env files): the token's `aud` is that client, so **the server must check tokens against the same client ID**, from the same Google Cloud project as the Android and iOS clients. `deviceId` and `platform` are as for sign-in.

| Answer | Meaning | The app |
|---|---|---|
| `200 TokenResponse` | Signed in; `isNewUser: true` when this made the account; `user.onboardedAt` null when it never took onboarding's answers | From "save progress": a new account, and one that existed with no plan, take the answers and go on to "preparing"; one with its plan goes home. From sign-in: home, which leads an account with no track through onboarding's steps (ADR 23) |
| `400 validation.failed` | No `idToken` (`details`: `idToken`, `not_empty`). Real answer: `test/fixtures/api/auth_google_validation_failed.json` | A general message; the app never sends an empty one |
| `401 auth.google_token_invalid` | The token failed Google's checks, or was made for another client. Real answer: `test/fixtures/api/auth_google_token_invalid.json` | «تعذّر الدخول بهذه الطريقة», with a retry |
| `403 auth.account_disabled` | The account was disabled from the dashboard | «هذا الحساب موقوف», no retry |
| `409 auth.email_taken` | The email has an account and Google did not verify the email, so the two are not joined | «لهذا البريد حساب», no retry |
| `409 auth.external_login_conflict` | The email's account is linked to another Google account | Says so, no retry |
| `429 rate_limit.exceeded` | Too many requests | The general wait message, with a retry |

The `403` and `409` answers are from the document, not yet seen on the dev server. No real Google token has reached the dev server from the app yet (STATUS D-110).

**Apple.** `AppleSignInRequest { identityToken, authorizationCode, nonce, givenName, familyName, deviceId, platform }`, with `POST /api/v1/auth/apple/callback` for the web flow Android needs. A refused token is `401 auth.apple_token_invalid`.

## Without a password: a code by email, and Telegram (N-33)

Two ways that, like Google, sign in or make the account in one step; their `TokenResponse` is read as Google's (`isNewUser`, `user.onboardedAt`), and "save progress"'s answers follow a new account the same way. Each is offered only while `system/config`'s `signIn` (`SignInMethodsValue { password, emailCode, google, apple, telegram, guest }`) has it on; a way left out of an answer keeps what the app offered before (`SignInWays.fallback`: all but the two new ones). A way turned off since is refused with `422 auth.sign_in_method_off` (real answer: `test/fixtures/api/auth_email_code_method_off.json`); the app reads the ways again. The dev server has both **off** (`test/fixtures/api/app_system_config_sign_in.json`), so their successes were never seen: the app follows the document's shapes (`EmailCodeSentDto`, `TelegramStartDto`, `TelegramCheckDto`).

**A code by email.** `POST /api/v1/auth/email-code/send` `{ email, purpose: "sign_in" }` without a session → `202 { resendAfterSeconds, expiresAt }`; then `POST /api/v1/auth/email-code/verify` `{ email, code, displayName, deviceId, platform }` → `200 TokenResponse`. The code lasts 15 minutes; asking again within 5 sends the same code.

| Answer | Meaning | The app |
|---|---|---|
| `400 validation.failed` | Not an address (`details`: `email`). Real answer: `test/fixtures/api/auth_email_code_validation_failed.json` | Under the email field |
| `400 auth.email_domain_invalid` | The address's domain takes no mail | Under the email field |
| `400 auth.email_code_invalid` | The code is wrong, or ended (its time, or the fifth wrong try). Real answer: `test/fixtures/api/auth_email_code_invalid.json` | «الرمز غير صحيح» under the boxes; after the fifth, or once `expiresAt` passed, «انتهى الرمز، اطلب رمزًا جديدًا» (the app counts the five itself, as the answer doesn't tell the two apart: question 3) |
| `429 auth.resend_too_soon` | Asked again before `resendAfterSeconds`, with `Retry-After` | The resend waits the server's time |
| `429 auth.code_daily_limit` | Today's codes for the address are used | «طلبت رموزًا كثيرة اليوم، جرّب غدًا» |

**Telegram.** `POST /api/v1/auth/telegram/start` `{ phone, purpose: "sign_in" }` without a session, the number as `+` and 8 to 15 digits → `201 { code, link, secret, expiresAt, checkAfterSeconds }`. The app opens `link` (the bot), where the learner taps «📱 شارك رقمي», and asks every `checkAfterSeconds`, and again when it comes back to the front: `POST /api/v1/auth/telegram/check` `{ secret, displayName, deviceId, platform }` → `{ status, session }`, `status` one of `waiting` (ask again until `expiresAt`), `verified` (`session` is the `TokenResponse`), `mismatch` (the number shared isn't the one typed), `expired`, and `used` (the document's, not the note's: taken as ended, as is a status the app doesn't know). The `secret` lives in the repository's memory only, never in a screen's state, storage or a log. `400 validation.failed` with the code `phone_format` names the number (`test/fixtures/api/auth_telegram_validation_failed.json`); `400 auth.telegram_secret_invalid` is an unknown or ended request (`test/fixtures/api/auth_telegram_secret_invalid.json`), shown as ended; `429 auth.telegram_daily_limit` is the number's five tries of the day.

**A guest.** With the guest's own session, the code is asked for with `purpose: "guest_upgrade"` and checked by `POST /api/v1/auth/guest/upgrade/email-code` `{ email, code, displayName }`; Telegram's request begins with `purpose: "guest_upgrade"`, and once shared `POST /api/v1/auth/guest/upgrade/telegram` `{ secret }` makes the guest a member. Both answer `UserDto`, the guest's session carrying on. As for Google, an email or a number that has an account is signed in to instead, leaving the guest behind (no merge, below): an email is refused as soon as the code is asked for (`email-code/send` answers `409 auth.email_taken`), and the app asks again to sign in; a number only at the upgrade (`POST /auth/guest/upgrade/telegram` answers `409 auth.external_login_conflict`, after the number was shared), where the app says so and offers a new request to sign in (question 2). A guest's request, once shared, is `verified` with no session, and the upgrade takes its secret (question 4). A guest's `purpose: "link"` is refused `403 account.not_allowed` (`test/fixtures/api/auth_telegram_link_not_allowed.json`).

**To link or confirm.** With a member's session: a code to the account's own email with `purpose: "confirm"` (a guest's is refused `403 account.not_allowed`, `test/fixtures/api/auth_email_code_confirm_not_allowed.json`), sent as `confirm.emailCode`; a Telegram request with `purpose: "link"` or `"confirm"`, asked as above until `verified`, which brings no session; its `secret` is then handed once to the change it goes with (`{secret}` to link, `confirm.telegramSecret` to confirm) and forgotten ([me.md](me.md)).

## `POST /api/v1/auth/login`: too many tries

Two `429` answers, each with `Retry-After` in seconds (the backend, 2026-12-16). The button counts the wait down, and the screen never tries again by itself.

| Answer | Meaning | The app |
|---|---|---|
| `429 auth.locked_out` | Five wrong passwords for the account: locked five minutes | «أُقفل الدخول مؤقتًا. حاول بعد 5 دقائق، أو استعد كلمة المرور.» |
| `429 rate_limit.exceeded` | Over 30 sign-in requests a minute from one address, at times under a minute | «محاولات كثيرة. حاول بعد 40 ثانية.», the wait in seconds under a minute |

## `POST /api/v1/auth/logout`

Live (docs/api/openapi.json): `{refreshToken}`, sent without the access token. The app calls it on sign-out and never waits on it: signing out works offline, and a failure only means the server forgets the session later. Signing out as a guest loses the account; the app warns first («ستفقد تقدّمك لأنه غير محفوظ في حساب»).

## A suspended account

From the backend's note B-37a (2026-12-03): an admin can suspend an account from the panel (A16.08), and restore it. No request, field or code is new; what each account meets differs.

| Account | Sign-in (`login`, `google`, `apple`) | `POST /api/v1/auth/refresh` | The app |
|---|---|---|---|
| A member | `403 auth.account_disabled` | `401 auth.refresh_token_invalid`: every session was closed | Signed out as for any ended session; sign-in then opens «حسابك موقوف» |
| A guest | none: a guest never signs in | `403 auth.account_disabled`, and the refresh token **stays good** | Keeps the tokens, which are the guest's only way back, and is kept on «حسابك موقوف» |

A living access token works for its 15 minutes at most. Once restored, a member signs in again and a guest carries on with the same refresh token.

The app's side: on a guest's `403 auth.account_disabled` from the refresh, `AuthInterceptor` keeps the tokens and raises `AccountSuspension`; the request that asked ends with that `403`, and so does every later one of the account's, without reaching the server. The guard keeps the guest on the screen, which shows `supportWhatsapp` and `supportEmail` from `system/config` (read without the account) and «تحقّق مرة أخرى», which sends one request of the account's own (`GET /api/v1/app/me`) to learn whether the server lets it in again. The suspension is kept for the run only, so the next open asks again. Any other `403` of a guest's refresh, and any of a member's, ends the session as before.

Not seen on the dev server: suspending is the panel's, and the app never calls the Admin API. The `403` in the tests is in the server's envelope, written from the note (STATUS D-144). The note adds that an account both suspended and waiting to be deleted is still deleted on its date, and that signing in during the wait answers `403` and doesn't cancel the deletion.

## A trial account: `POST /api/v1/auth/trial`

From the backend's answers of 2026-11-26 and the designer's batch 3 (2026-11-29, rows 8 and 9, in words; the screens aren't drawn). The dev server's refusal of a code that isn't one: `test/fixtures/api/auth_trial_code_invalid.json` (`400 auth.trial_code_invalid`), and of an empty one: `auth_trial_validation_failed.json` (`400 validation.failed`, `code: not_empty`). No real code was tried: codes are made in the panel.

- **What for:** trying the placement test before it is opened to everyone. An admin prints codes such as `PT-UYRK`, a teacher hands them to learners they know, then compares each result with the level they expected, in the panel. It isn't a school's account.
- **In the app:** a link under «ليس لديك حساب؟ أنشئ حسابًا» on sign-in (4.01), and a new screen «رمز التجربة» (the designer's changes, batch 3, rows 8 and 9).
- **What it sees:** what any learner sees: onboarding, the placement test, then the whole track, until the code ends.
- **After 14 days:** the refresh answers `401 auth.refresh_token_invalid`, and the app is to open «رمز التجربة», not sign-in; signing in with the code answers `422 auth.trial_code_expired`. Its answers and progress stay on the server for the report, but the learner doesn't come back to them, and they don't move to another account.
- **No upgrade:** the guest's upgrade requests answer `409 auth.not_guest`. With `accountType: "trial"` the app is to hide «أنشئ حسابًا» and every offer to upgrade; whoever wants a full account makes a new one.
- **One phone:** the code is bound to the phone, so `deviceId` is kept and always sent. Signing out doesn't delete a trial account, unlike a guest: the same code on the same phone returns to it.

The app's side:

- **The way in:** «عندي رمز تجربة» under «ليس لديك حساب؟ أنشئ حسابًا» on sign-in opens «رمز التجربة» (`/sign-in/trial-code`, open without a full account, as sign-in is): the code, «اسمك (اختياري)» and «ادخل».
- **The code** is sent without spaces and in capitals, so `pt-uyrk` and `PT UYRK` are `PT-UYRK`, as printed. The server folds them itself too: case, spaces, dashes, a left-out `PT` and Arabic-Indic digits (the backend's code, 2026-12-18).
- **The name:** the one typed, else «متعلّم» (`Learner` in the English app), as the design says, sent as `displayName` (`ASSUMPTION(api)`: the server keeps it as given; it isn't known whether it names one sent empty).
- **Refusals,** under the code's field: `400 auth.trial_code_invalid` or `validation.failed` «الرمز غير صحيح. تأكد من الورقة المطبوعة»; `409` «هذا الرمز مستعمل على هاتف آخر. اطلب من مدرسك»; `422 auth.trial_code_expired` «انتهت مدة هذا الرمز». `403 auth.account_disabled` opens the suspended screen, as sign-in does; anything else is the usual band with a retry.
- **After it:** the tokens are kept as a trial's (`AccountKind.trial`); to the routes it is a member, so it sees no offer of an account, and «أنا» and the settings say «حساب تجربة» in place of the email, with no «أنشئ حسابًا». The account has joined no track, so home sends it through onboarding's steps, then the placement test (ADR 23).
- **The end:** when the server refuses the trial's refresh, the session ends as any other, and the guard opens «رمز التجربة» in place of welcome, for this run (`AppSessionController.trialEnded`); signing out by hand goes to welcome.

## Answered by the backend (2026-11-26)

1. **An unused guest is kept 90 days.** A daily job deletes a guest made 90 days ago whose phone wasn't seen in those days; a phone is seen at each sign-in and refresh, so a guest who opens the app is never deleted. A guest's session lasts 60 days, as any other. Deleting takes its progress and enrollments.
2. **No merge** (decision of 2026-11-16): a guest's progress isn't merged into an account that exists, and upgrading to an email or a Google account that has one answers `409`. The app's way stands: the guest is left, and sign-in offered. The app tells the learner first that the guest's progress won't move, and once they sign in sends `POST /api/v1/auth/logout` with the guest's refresh token, so it is deleted at once and not after 90 days; a learner who stays the guest ends the other account's new session the same way.
3. **`Etc/GMT-3` is accepted:** any IANA name .NET knows, else `400 validation.failed` with the code `time_zone` (`UTC+3` and `GMT+03:00` are refused). The phone's own zone (`Asia/Damascus`) is better, with `Etc/GMT±N` only as a fallback: a fixed offset starts the day, and the streak, an hour wrong for half the year where clocks change. The app sends it so (above).
4. **Deleting an account that signs in with Google:** `POST /api/v1/app/me/deletion` takes a fresh `idToken` (`identityToken` for Apple), checked to be the same account's and recent. Signing in during the wait cancels the deletion, and its answer says so (`deletionCancelled`) ([me.md](me.md)).

## Questions for the backend team

1. Answered (2026-12-17): Telegram is on on the dev server, with a bot of its own for it (another for production); the app opens the `link` of `POST /auth/telegram/start` and names no bot. The email's code stays off there (`signIn.emailCode: false`) until the mailbox that sends the codes is ready. Was: turn `emailCode` and `telegram` on there, with a test bot.
2. Answered (2026-12-18): an email that has an account is refused at the send (`email-code/send` with `guest_upgrade` answers `409 auth.email_taken`, confirmed or not); a number isn't refused at `telegram/start`, only at `POST /auth/guest/upgrade/telegram` with `409 auth.external_login_conflict`, after the number was shared (above). Was: refused when the code is asked for, or only at the upgrade?
3. Answered (2026-12-18): no code of its own. A wrong, ended, used or revoked code is `400 auth.email_code_invalid`; the fifth wrong try ends it; a code lasts 15 minutes, a send within 5 sends the same one, sends are 60 seconds apart and 8 a day for an address. So the app counts the five itself (above).
4. Answered (2026-12-18): for any purpose but `sign_in`, `check` is `{status: verified, session: null}` once shared, and the upgrade takes the secret; a request used before it ends is `400 auth.telegram_secret_invalid`, and after its end its status is `expired` (above).
 The backend asks the app's side for: the release key's SHA-256 (and Play App Signing's, if used), beside the debug key's it has; the Apple Team ID; and whether the beta is a separate app (`com.engleazia.app.beta`) or the same one (its note N-8, §6, and 2026-12-17). The owner's to answer (RELEASE.md).
