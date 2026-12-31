# Backend API contract

Backend: **.NET** (ASP.NET Core) REST API, separate team. Per `docs/product/dashboard-server-requirements.md` §19.1 the backend delivers an **OpenAPI document with every release** (app and control panel share it), plus a JSON Schema for the lesson package with v0.1.

- **Dev server:** `https://api-dev.engleazia.com` (`env/dev.json`). Interactive docs at `/scalar/#app-api`, the document itself at `/openapi/app.json`.
- **[`openapi.json`](openapi.json)** is the committed copy of the dev server's App API document (`https://api-dev.engleazia.com/openapi/app.json`), never the Admin API's (`/openapi/admin.json`, the control panel's `/api/v1/admin/*`); replace it with every release and reconcile this folder, the fake data sources and the fixtures against it.
- Everything the document does not cover is an assumption, tagged in code as `// ASSUMPTION(api): ...` (`grep -rn "ASSUMPTION(api)" lib` lists them).
- Real responses are saved, sanitized, under `test/fixtures/api/<endpoint>_<case>.json` and parsed in tests (`test/helpers/api_fixtures.dart`).

## Conventions

| Topic | Contract | Status |
|---|---|---|
| JSON casing | camelCase | confirmed |
| Base path | Account endpoints under `/api/v1/auth/...`; everything the signed-in app reads under `/api/v1/app/...` (`/app/me`, `/app/system/ping`). The app's proposed endpoints follow the same split | confirmed (prefix) / proposed (new paths) |
| Server time | Some bodies carry `serverTime` (the ping, the sync, a unit test's result). The app keeps how far the phone's clock is from it (`ServerClock`) and counts the server's waits on it, asking the ping before a wait is shown. An answer's `Date` header only stands in until then: the contract doesn't promise it ([unit-tests.md](unit-tests.md)) | confirmed |
| The app's version | The server sends a lesson's and a unit test's questions by `X-App-Version`: each template has a least version (`system/config`'s `templateMinVersions`: the first six `0.2.0`, the six after them `0.4.0`, the last five `0.5.0`), a question of a template the app is too old for is left out, and `hiddenQuestionCount` says how many were. The app's version (`pubspec.yaml`) is therefore the version whose templates it reads from the server, `0.5.0`, all seventeen: a version under `0.4.0` gets none of that version's six (tried on the dev server, 2026-11-29), and at `0.1.0` every lesson came with no questions. A test holds the version to the templates read: it must reach each one's least version, and stay under that of any the server adds. A lesson says nothing of what it hides: `latestVersion` and `minSupportedVersion` ask for the update (ADR 24) | confirmed |
| Envelope | Every response, success or failure, is `{statusCode, message, data, error, traceId}`; `ApiClient` unwraps `data` | confirmed |
| Errors | `error: {code, details}`, `details: [{field, code, message}]` or null. The app keys its behavior on `error.code` and shows its own Arabic text; `message` is only logged. Field names are normalized by the app (`$.Email` / `request.Email` / `Email` → `email`). ProblemDetails (RFC 9457) is still parsed as a fallback | confirmed |
| Error codes | Dotted lower-case: `validation.failed` (400, with `details` codes such as `not_empty`, `email`, `minimum_length`), `auth.unauthenticated` (401, no access token), `auth.refresh_token_invalid` (401 from refresh), `auth.invalid_credentials` (401 from login), `auth.reset_token_invalid` (400 for a recovery link expired, used, replaced or unknown) and `auth.email_link_invalid` (the same for the link that confirms an email), `auth.google_token_invalid` (401 from Google sign-in), `auth.email_taken` and `auth.external_login_conflict` (409), `auth.account_disabled` (403), `auth.current_password_invalid` (400 from the password change). The OpenAPI document now lists every endpoint's codes in its response descriptions; the app keys on these and reads the rest by status: `auth.locked_out` and `rate_limit.exceeded` (429 with `Retry-After`), `auth.token_expired` and `auth.token_invalid` (401, after which the app refreshes once), `auth.refresh_token_reused` (401 from refresh), `auth.password_not_set`, `auth.email_already_confirmed` and `auth.resend_too_soon`. Constants in `lib/core/network/api_error_codes.dart`; real answers in `test/fixtures/api/` | confirmed for the ones with a fixture; the rest are from the document |
| Auth | JWT Bearer access token with `expiresIn` seconds, plus a refresh token with `refreshTokenExpiresAt`, both in `TokenResponse`. The app refreshes 30 s before the access token expires and once more on a 401, sharing one refresh call; a 400/401/403 from refresh signs the user out | confirmed |
| Devices | Login and register take `deviceId` (null on the first login; the server returns one in `TokenResponse`, which the app keeps on the phone, through sign-outs, and sends back) and `platform` (`DevicePlatform`: `android`, `ios`, `web`; `lib/core/session/device_platform.dart`) | confirmed |
| User | `UserDto {id (uuid), userName, email?, displayName, emailVerified, roles[], authMethods[], timeZone, uiLanguage (ar\|en)}`, changed through `PUT /api/v1/app/me`. `authMethods` says how the account signs in: read for the ways to confirm its deletion ([me.md](me.md)). `TokenResponse.isNewUser` says a sign-in made the account, and `deletionCancelled` that it cancelled the account's deletion | confirmed |
| Rate limiting | `429` with `Retry-After` in seconds, always sent (the backend, 2026-12-16); the app waits it out and never retries by itself | confirmed by the backend, not yet seen on the dev server |
| Localization | The app sends `Accept-Language` (`ar` / `en`); `message` is English only and doesn't follow it. The app shows its own text by `error.code` | confirmed |
| App gate | `system/config` gives each platform's least allowed version and its latest, and every `/app/` call below the least answers `426 app.update_required` ([settings.md](settings.md)) | confirmed |
| Effective settings | The server returns settings after inheritance (global → track → level → lesson); the app reads them on open and caches them; no setting is hardcoded in the app (§19.2, student §2 principle 6) | in part: `system/config` has the goals, the challenges, the percentages and the assistant's switches; the rest the panel doesn't edit, and stays the app's (the backend, 2026-12-15; [settings.md](settings.md)) |
| Times | A full ISO-8601 UTC instant with three decimals (`2026-11-23T12:13:59.529Z`), shown in the learner's time zone; a time of day is `HH:mm:ss`. The learner's day starts at midnight on their clock, with no setting | confirmed |

The server's rules for every response (the backend's answers of 2026-11-23, §3): enum values are snake_case (`school_student`, `interactive_video`, `picture_choice`, `quota_out`); a field with no value is written as `null`, except in `GET /app/me/profile`, which leaves it out; a success with no data is `200` with `data: null`, never `204`, deleting included; a list is always `data.items`, never a bare array; a breaking change is `/api/v2` or a forced update (`426`), and a new field never breaks. The app's proposed contracts were written before these and use lower-camel enums in places: each will take the server's form when its task comes, as the backend announces its shape. Ids are strings, media URLs absolute, an unknown enum value is treated as the least privileged one, and bilingual text is `{ "ar": "…", "en": "…" }`.

### Envelope examples (real responses)

Success (`test/fixtures/api/system_ping_ok.json`):

```json
{ "statusCode": 200, "message": "…", "data": { "status": "ok", "serverTime": "2026-10-28T09:00:00Z" }, "error": null, "traceId": "…" }
```

Validation failure (`test/fixtures/api/auth_login_validation_failed.json`):

```json
{
  "statusCode": 400,
  "message": "One or more fields are invalid.",
  "data": null,
  "error": {
    "code": "validation.failed",
    "details": [
      { "field": "email", "code": "not_empty", "message": "'Email' must not be empty." }
    ]
  },
  "traceId": "…"
}
```

## Endpoint contracts

One file per endpoint group, with request, response and example; the matching mock data and test fixture use the same JSON.

| Contract | Used by | Data in the app |
|---|---|---|
| [`openapi.json`](openapi.json) | The App API as the dev server gave it on 2026-12-15: auth, the guest and its upgrades, signing in with a code by email or Telegram's bot (N-33), `/app/me`, onboarding, `system/config`, tracks, enrollments and the track's map, the placement test, a lesson with its video link and where it stopped, sync, a unit's test and the level check, the profile, ping, the word bank, the day's review, shadowing, the mistake bank, learning time, the progress summary with the streak, and deleting an account (`POST /app/me/deletion`, not read yet) | live, the endpoints below marked used |
| [`tracks.md`](tracks.md) | Onboarding "who will learn", the grade step, "preparing" (first unit), «أنا»'s tracks and grades | live, units mock |
| [`placement.md`](placement.md) | Onboarding "how much English do you know?", "preparing", the placement test's intro, questions and result | live |
| [`lessons.md`](lessons.md) | A lesson, its questions and their answers: the server's lesson and the sync are live; the other templates and lesson types, the unit and what a lesson reports besides are proposed | live in part |
| [`unit-tests.md`](unit-tests.md) | A unit's test from the map's last stone, its start, questions and result, and the level suggested after the first unit's test | live, tried on the dev server |
| [`auth.md`](auth.md) | Accounts: sign-up and sign-in, password recovery, the email's confirmation, Google and Apple, "save progress"'s guest account and its upgrades (ADR 10), onboarding's answers | live |
| [`progress.md`](progress.md) | Learning time sent through the sync, today and the week against the goal, the streak with its freezes and one-time notices, points | live; no backend note on learning time yet |
| [`concepts.md`](concepts.md) | «مفاهيم للتقوية»: the mistake bank, its list and a session of new questions, their answers through the sync | live |
| [`content-reports.md`](content-reports.md) | «أبلغ عن مشكلة» on a question, a lesson's or the mistake bank's | live |
| [`explanations.md`](explanations.md) | «اشرح لي» under a wrong answer, in a lesson or a concept's session | live; seen with a full test account (2026-12-17) |
| [`talk.md`](talk.md) | «تحدّث»: the active track's scenarios, a conversation lesson, a written run through the sync, an AI conversation's turns and summary | live; an AI conversation seen with a full test account (2026-12-17) |
| [`practice.md`](practice.md) | The «تدرّب» tab, a review of the word bank, «كلماتي», the star | live; a child's «كلماتي» on the mock |
| [`me.md`](me.md) | «أنا» and the settings: the profile, its name, the active track and the grade, the goal and the reminder, the password and deleting the account | live, the profile mock; the deletion seen on the dev server for a guest only |
| [`home.md`](home.md) | The «تعلّم» tab and a unit's screen: put together from the account, the joined tracks, the active track's map, today with its week and streak, and the day's review | live; `welcomeBack` the app's to work out |
| [`notifications.md`](notifications.md) | Notifications: the push token, what the server sends, what the phone schedules and what a tap opens (ADR 21, 27) | the address live; the sending not yet |
| [`downloads.md`](downloads.md) | Lessons downloaded to open with no connection: what a download asks for, and how long it opens (ADR 22) | live calls; not tried on a phone |
| [`settings.md`](settings.md) | Onboarding reminder step (reminder times, the reminder's text), the splash's version gate, later every screen that reads a setting | mock |

## Headers sent on every request

`Accept: application/json` · `Accept-Language: ar|en` · `X-App-Version: <semver>` · `X-Platform: android|ios` · `Authorization: Bearer <token>` (unless the request opts out). The document declares only `Authorization`; the other headers are the app's, for the app gate and localization. `X-App-Version` is the three numbers with no build number, which is all the server compares (the backend, 2026-12-17). Refresh also sends the expired access token as `Authorization`, which the server does not require.

## Asking again with an ETag

The level's map, a lesson, the word bank (each of its two) and the mistake bank come with a weak `ETag` and `Cache-Control: private, no-cache`; `If-None-Match` with it answers `304` with no body while the answer is the same (tried on the dev server, 2026-12-16; ADR 25). The `ETag` follows the body: the same in Arabic and English, as the bodies are, and another for another `X-App-Version`. `ApiClient.get(…, conditional: true)` keeps each answer with its `ETag` (`core/network/etag_cache.dart`), by account, path and query, and answers a `304` with it. Nothing is kept without an account or for a request with a token of its own, an answer that comes after the account changed isn't kept, and they are cleared with the account's data.

## Endpoints

| Endpoint | Method | Body | Response `data` | Status |
|---|---|---|---|---|
| `/api/v1/auth/register` | POST | `RegisterRequest {email, password, displayName, deviceId, platform}` | `TokenResponse` (201); 409 when the email has an account | live, used (email sign-up) |
| `/api/v1/auth/login` | POST | `LoginRequest {email, password, deviceId, platform}` | `TokenResponse`; 401 for wrong credentials, 429 for too many tries | live, used (sign-in) |
| `/api/v1/auth/refresh` | POST | `RefreshRequest {refreshToken}` | `TokenResponse`; `401 auth.refresh_token_invalid` ends the session; `403 auth.account_disabled` for a suspended guest keeps it ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/logout` | POST | `LogoutRequest {refreshToken}` | — | live, used (sign-out, never waited on) |
| `/api/v1/app/me` | GET | — | `UserDto`; the goal and the reminder ([me.md](me.md)) | live, used |
| `/api/v1/app/me` | PUT | `UpdateMeRequest {displayName, timeZone, uiLanguage}` | `UserDto` | live, used (the name) |
| `/api/v1/app/me/learning` | PUT | `UpdateLearningRequest {dailyGoalMinutes, reminderTime, notifications {goalReminder, streakRisk, teacherReply}}` | `UserDto` ([me.md](me.md)) | live, used |
| `/api/v1/app/me/deletion` | POST | `DeleteAccountRequest`: one of `password`, `google {idToken}`, `apple {…}`; `{}` for a guest | `AccountDeletionDto {status, requestedAt, deletesAt, source, channel}` ([me.md](me.md)) | live, used; seen on the dev server for a guest |
| `/api/v1/app/enrollments/{trackId}/active` | PUT | — | the enrollments ([me.md](me.md)) | live, used |
| `/api/v1/app/enrollments/{trackId}/level` | PUT | `ChangeLevelRequest {levelId}` | `EnrollmentDto` ([me.md](me.md)) | live, used |
| `/api/v1/app/system/ping` | GET | — | `PingResponse {status, serverTime}` | live, used: the server's time, before a unit test's wait is counted |
| `/api/v1/app/tracks` | GET | — (a session) | `{items: TrackCatalogItemDto[]}`, each with its levels ([tracks.md](tracks.md)) | live, used |
| `/api/v1/app/lessons/{id}` | GET | `If-None-Match` | `{id, versionId, versionNo, type, content, questions[], media}`, with keys ([lessons.md](lessons.md)); `304` | live, used, with `If-None-Match` |
| `/api/v1/app/lessons/{id}/video` | GET | — | `LessonVideoLinkDto {mediaId, url, expiresAt}`: the lesson's video, by a link that runs out | live, used: asked for when a lesson's video plays ([lessons.md](lessons.md)) |
| `/api/v1/app/lessons/{id}/resume` | GET | — | `LessonResumeDto {run {runId, lessonVersionId, answeredQuestionVersionIds}, position {lessonVersionId, part: content \| questions, itemId, positionMs, savedAt}, watch {percent, reached}}`: where the learner stopped, from any phone | live, used for a video's watching and to carry on a run begun on another phone; a text's place isn't ([lessons.md](lessons.md)) |
| `/api/v1/app/word-bank` | GET | `?kids=true` for a child's words alone, `If-None-Match` | `WordBankDto {today, counts {words, dueToday, learning, mastered, boxes[]}, words[]}`; `304` | live, used: «تدرّب» and a child's «كلماتي» ([practice.md](practice.md)), with `If-None-Match` |
| `/api/v1/app/lessons/{id}/words` | POST | `SaveWordRequest {itemId, saved}` | `SavedWordDto`; `404 lesson.not_found`, `word_bank.item_not_found` | live, used: the star on a reader's span and on a vocabulary card ([practice.md](practice.md)) |
| `/api/v1/app/word-bank/reviews` | POST | `{sentAt, reviews: [{reviewId, wordId, known, reviewedAt}]}` | one result for each (`accepted`, `duplicate`, `rejected`) with the word's new box and day, `today`, `streak` and `serverTime`; `413 word_bank.batch_too_large` | live, used: a review's answers, together; its day and streak are read ([progress.md](progress.md)) |
| `/api/v1/app/word-bank/words/{wordId}` | DELETE | — | — | live, used: «احذف من بنك الكلمات» |
| `/api/v1/app/progress/summary` | GET | — | `ProgressSummaryDto {today, week {weekStart, goalMinutes, goalMetDays, days[]}, points, streak}` ([progress.md](progress.md)) | live, used: home's ring, week, flame and one-time cards; not asked again while a later reply's `today` and `streak` stand for it |
| `/api/v1/app/review/today` | GET | — | `ReviewTodayDto {today, words {due}, concepts {due}, total, minutes}` | live, used: home's review box and «تدرّب»'s badge ([home.md](home.md)) |
| `/api/v1/app/shadowing` | GET | `?lessonId=` | each sentence's best: `{lessonId, sentenceId, wordCount, bestHeard, bestAt, lastHeard, lastAt}` | live, used: what a first try at a sentence is set against ([lessons.md](lessons.md)) |
| `/api/v1/app/lessons/{id}/answers/review` | POST | `{attemptId, lessonVersion, questionId, answer, hinted}` | `{correct}` ([lessons.md](lessons.md)) | proposed, mock; not needed on the server: word orders take saved alternatives only |
| `/api/v1/app/lessons/{id}/words` | POST | `{wordId, saved, base?, kind?, ar?, sentence?}` | none: a vocabulary card's star, on the mock's lesson ([lessons.md](lessons.md)) | proposed; the server's is above |
| `/api/v1/app/mistake-bank` | GET | `If-None-Match` | `MistakeBankDto {today, stations, counts, due[] with their questions and keys, later[], mastered[], silent[], media}` ([concepts.md](concepts.md)); `304` | live, used, with `If-None-Match`; `silent` at a lesson's end |
| `/api/v1/app/explanations` | POST | `{questionVersionId, lessonVersionId or conceptId, answer}` | the explanation and the explanations left today, or `quota_out` ([explanations.md](explanations.md)) | live, used, seen |
| `/api/v1/app/explanations/{id}/rating` | POST | `{helpful}` | `{explanationId, helpful}`; the other thumb after one is `409 explanation.already_rated` | live, used, seen |
| `/api/v1/app/enrollments/{trackId}/conversations` | GET | — | `ConversationListDto {aiQuota, units[].scenarios[]}`: the scenarios by unit, how each starts now, and the AI conversations left today ([talk.md](talk.md)) | live, used |
| `/api/v1/app/conversations` | POST | `{clientSessionId, lessonId, lessonVersionId}` | `ConversationSessionDto`; counts against today's limit, once for the same id | live, used, seen |
| `/api/v1/app/conversations/{id}/turns` | POST | `{clientTurnId, text, spoken}` | `ConversationTurnResultDto`: the reply, every task with whether it is done, the turns left; safe to repeat | live, used, seen |
| `/api/v1/app/conversations/{id}/finish` | POST | `{reason: learner or ai_unavailable}` | the session with its `summary` | live, used, seen |
| `/api/v1/app/conversations/{id}` | GET | — | the session, with its `summary` once it ended | live, used when the server ended it; seen |
| `/api/v1/app/lessons/{id}/shadowing` | POST | `{sentenceId, heard, total}` | none | proposed, the mock's lessons alone; the server's is the sync's `shadowing` ([lessons.md](lessons.md)) |
| `/api/v1/app/lessons/{id}/content-done` | POST | `{lessonVersion}` | none; safe to repeat | proposed, the mock's lessons alone; the server's is `contentDone` in the sync's `positions` ([lessons.md](lessons.md)) |
| `/api/v1/app/lessons/{id}/watch` | POST | `{videoId, lessonVersion, positionSeconds, watched}` | none; only the latest counts | proposed, the mock's lessons alone; the server's is `watchedPercent` in the sync's `positions` |
| `/api/v1/app/lessons/{id}/student-questions` | GET | — | `LessonQuestionsDto`: whether the learner may ask here and why not, **only their own** questions with each one's messages, and how many replies are new ([student-questions.md](student-questions.md), ADR 14) | live, used |
| `/api/v1/app/lessons/{id}/student-questions` | POST | `{clientQuestionId, text, positionSeconds}` | The question; safe to repeat; `429 student_question.daily_limit` | live, used; from the document (a guest may not ask) |
| `/api/v1/app/lessons/{id}/student-questions/seen` | POST | — | `{unreadCount}`, not read | live, used |
| `/api/v1/app/student-questions/{id}/messages` | POST | `{clientMessageId, text}`, once the question is answered | The question; safe to repeat | live, used; from the document |
| `/api/v1/app/student-questions` | GET | `?page&pageSize` | `MyQuestionsDto`: every question of the learner's, whatever the lesson | live, used |
| `/api/v1/app/lessons/{id}/complete` | POST | `{completionId, lessonVersion, seconds}` | The official numbers ([lessons.md](lessons.md)) | proposed, mock lessons only; not needed on the server: the sync completes a lesson |
| `/api/v1/app/speak-answers` | POST | `{sentAt, attempt}`, the sync's own attempt | the sync's answer, its result with an `evaluation` ([lessons.md](lessons.md)) | used; seen judging with a full test account (2026-12-17) |
| `/api/v1/app/content-reports` | POST | `{clientReportId, reason, questionVersionId, lessonVersionId or conceptId, answer}` | `201`, or `200` for one sent again, not read; `429 content_report.daily_limit` with `Retry-After` ([content-reports.md](content-reports.md)) | live, used |
| `/api/v1/app/sync` | POST | `{sentAt, attempts: [], positions: [{lessonVersionId, part, itemId, positionMs, watchedPercent, contentDone?, savedAt}]}` for a video's watching and a text or its cards seen to the end, and `{sentAt, attempts: [{clientAttemptId, lessonVersionId, questionVersionId, runId, answer, hintsUsed, clientCreatedAt}], lastSyncAt?}`; the mistake bank's answers as `reviews: [{clientAttemptId, conceptId, questionVersionId, answer, hintsUsed, clientCreatedAt}]` ([concepts.md](concepts.md)); learning time as `activity: [{clientActivityId, kind, seconds, endedAt}]` ([progress.md](progress.md)) | one result for each answer (`accepted`, `duplicate`, `pending_ai` or `rejected`), what they completed, and the spoken answers judged since `lastSyncAt` (`graded`); safe to repeat ([lessons.md](lessons.md)) | live, used; `pending_ai` and `graded` from the document |
| `/api/v1/app/unit-tests/{id}` | GET | — | `UnitTestAppDto`: the state and the questions with no key, in this learner's order; `422 unit_test.locked` before the unit's lessons are done ([unit-tests.md](unit-tests.md)) | live, used |
| `/api/v1/app/unit-tests/{id}/submissions` | POST | `{clientSubmissionId, versionId, answers: [{questionVersionId, answer}]}` | `UnitTestResultDto`; `422 unit_test.retry_not_yet` with `Retry-After`; safe to repeat ([unit-tests.md](unit-tests.md)) | live, used |
| `/api/v1/app/level-checks/{id}/choose` | POST | `{move}` | `EnrollmentDto`, not read; `422 level_check.already_chosen` or `level_check.closed`, `404 level_check.not_found` ([unit-tests.md](unit-tests.md)) | live, used |
| `/api/v1/app/placement?trackId=` | GET | — | the state: `available`, `in_progress`, `result`, `done` or `unavailable`, with the test, the session and the result ([placement.md](placement.md)) | live, used |
| `/api/v1/app/placement/sessions` | POST | `{trackId}` | the session at its stage, with its questions ([placement.md](placement.md)) | live, used |
| `/api/v1/app/placement/sessions/{id}` | GET | — | the session ([placement.md](placement.md)) | live, used |
| `/api/v1/app/placement/sessions/{id}/stages/{n}` | POST | `{answers: [{questionId, optionId} or {questionId, dontKnow}]}` | the session as it now stands; safe to repeat ([placement.md](placement.md)) | live, used |
| `/api/v1/app/placement/sessions/{id}/choose` | POST | `{trackId, choice: result or lower}` | `EnrollmentDto` ([placement.md](placement.md)) | live, used |
| `/api/v1/app/enrollments` | GET | — | the learner's enrollments; the placement test takes the active one's track | live, used |
| `/api/v1/app/enrollments/{trackId}/map` | GET | `If-None-Match` | the level's units and their lessons, with what is done and open ([home.md](home.md)); `304` | live, used, with `If-None-Match` |
| `/api/v1/app/settings` | GET | — | effective settings by section ([settings.md](settings.md)) | won't be built (the backend, 2026-12-15); the app doesn't ask |
| `/api/v1/app/system/config` | GET | — (no session) | `SystemConfigDto`: versions, links, goals, AI switches, onboarding's tracks, each template's least version, the typing, speech and video numbers, the goals and streak challenges with their names, and the points' values ([settings.md](settings.md)) | live, versions, links, onboarding's tracks, the placement test's facts, the goals and the streak challenges used |
| `/api/v1/auth/guest` | POST | `CreateGuestRequest {deviceId, platform, displayName}`, no session | `TokenResponse`, `accountType: "guest"` ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/trial` | POST | `TrialSignInRequest {code, deviceId, platform, displayName}`, no session | `TokenResponse` of an account with `accountType: "trial"` (`standard`, `guest` and `trial` are the types). `400 auth.trial_code_invalid`, `403 auth.account_disabled`, `409 auth.trial_code_in_use` (the code is bound to another device; the teacher asks the admin to free it), `422 auth.trial_code_expired` (14 days after the code was made), `429` | live, used by «رمز التجربة» (docs/api/auth.md); no real code tried |
| `/api/v1/app/preview/lessons/{externalId}` | GET | — | `LessonPreviewDto`: a lesson in the shape of the lesson's call, with `kidsMode` and `preview {savedAt, skippedQuestions}`; `403 auth.forbidden` to a learner ([lessons.md](lessons.md)) | live, used by the `/open/` link, for a panel account; seen refusing only |
| `/api/v1/app/me/onboarding` | POST | `OnboardingRequest`, with the new account's token | `OnboardingResultDto` ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/password/forgot` | POST | `ForgotPasswordRequest {email}` | `202`, the same whether or not the email has an account ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/password/reset/check` | POST | `CheckResetTokenRequest {token}` | `ResetTokenInfo {email, purpose, minPasswordLength}`; `400 auth.reset_token_invalid` for a link expired, used or unknown ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/password/reset` | POST | `ResetPasswordRequest {token, newPassword, deviceId, platform}` | `TokenResponse`; `400 auth.reset_token_invalid` as above, `400 validation.failed` for a refused password ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/password/change` | POST | `ChangePasswordRequest {currentPassword, newPassword, deviceId, platform}` | `TokenResponse`, the session this phone keeps ([me.md](me.md)) | live, used |
| `/api/v1/auth/email/verify` | POST | `VerifyEmailRequest {token}` | none; `400 auth.email_link_invalid` for a link expired, used or unknown ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/email/resend` | POST | — | `202`; `409`, `429` ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/email` | PUT | `ChangeEmailRequest {newEmail}` | `202`; `409` when it has an account ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/google` | POST | `GoogleSignInRequest {idToken, deviceId, platform}` | `TokenResponse` with `isNewUser`; `401 auth.google_token_invalid`, `403 auth.account_disabled`, `409 auth.email_taken` or `auth.external_login_conflict` ([auth.md](auth.md)) | live, used (no real token sent yet, STATUS D-110) |
| `/api/v1/auth/apple` | POST | `AppleSignInRequest {identityToken, authorizationCode, nonce, givenName, familyName, deviceId, platform}` | `TokenResponse` | live, not used |
| `/api/v1/app/devices/{deviceId}/push-token` | PUT | `SetPushTokenRequest {fcmToken}` | `DevicePushDto {deviceId, platform, pushAvailable}` ([notifications.md](notifications.md)) | live, used |
| `/api/v1/app/devices/{deviceId}/push-token` | DELETE | — | none ([notifications.md](notifications.md)) | live, used when the phone's permission goes |
| `/api/v1/auth/guest/upgrade/email` | POST | `{email, password, displayName}`, with the guest's session | `UserDto`; the session carries on ([auth.md](auth.md)) | live, used |
| `/api/v1/auth/guest/upgrade/google` | POST | `{idToken}`, with the guest's session | `UserDto`; `409 auth.external_login_conflict` signs in to that account instead ([auth.md](auth.md)) | live, used |
| `/api/v1/app/enrollments` | POST | `JoinTrackRequest {trackId, start, levelId, child}` | `EnrollmentDto` | live, used by «انضم» ([tracks.md](tracks.md)) |
| `/api/v1/app/enrollments/{trackId}/child` | PUT | `ChildRequest {name, age}` | `EnrollmentDto` | live, not used: no screen (STATUS D-150) |
| `/api/v1/app/me/password` | POST | `{newPassword, confirm}` | `UserDto` ([me.md](me.md)) | live, used («أضف كلمة مرور»); a guest's `403` seen, a member's answer not yet (STATUS D-155) |
| `/api/v1/app/me/sign-in-methods/google`, `…/telegram`, `…/{provider}/unlink` | POST | `{idToken, confirm}`, `{secret, confirm}`, `{confirm}` | `UserDto` ([me.md](me.md)) | live, used («وسائل الدخول»); a guest's `403` seen, a member's answer not yet (STATUS D-155); `…/apple` waits for D-031 |
| `/api/v1/app/speech/transcriptions` | POST | multipart, a recording | the words heard | built, used only when `speechToText.mode` is `cloud`, as the dev server says (ADR 32, STATUS D-188); with `conversationId`, the spare way of a conversation's live words (ADR 35) |
| `/api/v1/app/speech/live` | WebSocket | the learner's sound while they speak (N-39) | the words so far, then the last ones | built, for an AI conversation when `conversation.liveTranscription` is true; tried on the dev server ([talk.md](talk.md), ADR 35, STATUS D-191) |

## Requests to raise with the backend team

Paste-ready; each item names what the app needs and why.

1. **Guest account (ADR 10).** Answered: `POST /api/v1/auth/guest` and the upgrades by email, Google and Apple are live ([auth.md](auth.md)).
2. **Google and Apple for a guest.** Answered: `POST /api/v1/auth/guest/upgrade/google` and `/apple`.
   **Google's client.** The server must check the `idToken`'s audience against the "Web application" client of the app's Google Cloud project ([auth.md](auth.md)); the app's owner sends its ID.
3. **Onboarding answers with account creation.** Answered: `POST /api/v1/app/me/onboarding`, sent with the new account's token right after it is made ([auth.md](auth.md)).
4. **Content and settings endpoints.** Answered (2026-12-15): no settings call, as `system/config` has what the panel sets. Was: under `/api/v1/app/` and in the same envelope: `GET /app/settings` (effective settings after inheritance). Contracts in [tracks.md](tracks.md), [placement.md](placement.md), [settings.md](settings.md); the settings call must work **without a token**, because onboarding reads them before an account exists.
5. **Time zone as an IANA name.** Answered: an `Etc/GMT` zone is accepted, and a city (`Asia/Damascus`, the default) is better; the app still sends the phone's offset (STATUS D-043). Was: (`Asia/Damascus`), as `UserDto.timeZone` suggests: confirm the format and accept it at account creation, so the day start and reminders follow daylight-saving changes (the app sends a UTC offset today, STATUS D-043).
6. **The password policy.** Answered: a password is 8 to 128 characters, a name 1 to 100, an email up to 256. Was: in the OpenAPI document: any name length limit as `minLength`/`maxLength` (the password's 8 shows only in register's answer), and the `details` codes beyond `not_empty`. The codes per endpoint are there now, in each response's description; as an `enum` or an extension field they could be checked by a test.
7. **`Retry-After` on 429.** Answered (the backend, 2026-12-16): `auth.locked_out` is five wrong passwords for the account, locked five minutes; `rate_limit.exceeded` is over 30 sign-in requests a minute from one address. Both always carry `Retry-After` in seconds, at times under a minute, which the app counts down; sign-in says the lock with the way to a new password, and the other as too many tries. Not yet seen on the dev server.
8. **Refresh semantics.** Answered: `400`, `401` and `403` from refresh end the session, `429` and `5xx` are passing. The refresh token changes on every refresh, so the new one is always kept; one used again after 60 seconds revokes all the device's tokens (`auth.refresh_token_reused`). Refresh doesn't read `Authorization`. Was: Confirm that 400/401/403 from refresh always mean the session is over (the app signs out on them) and anything else is transient; whether the refresh token rotates on every call (the app stores the new one when it comes back); and whether refresh should accept the expired access token header or ignore it.
9. **The links in the emails open the app.** Answered in part (2026-12-17): `engleazia.com` is the backend's, its `assetlinks.json` names `com.engleazia.app` with the debug key, for `/verify-email`, `/reset-password` and `/open/`, and a phone without the app sees a page. Waiting: the release key's SHA-256 (and Play App Signing's) and the Apple Team ID, whose file answers 404 until then (STATUS D-024). Was: Recovery and confirmation are live; their links (`https://engleazia.com/reset-password?token=…&email=…`, `/verify-email?token=…`) need `assetlinks.json` and apple-app-site-association on that host, and the Apple relay domain registered so they reach hidden Apple emails (S §5.1).
10. **The password change's refusals.** Answered by the document: a wrong current password is `400 auth.current_password_invalid`, an account with no password `409 auth.password_not_set`, five wrong tries `429 auth.locked_out`. The app keys on the first; it has not been seen on the dev server yet.
11. **The confirmation link's code.** Answered: a bad `/auth/email/verify` token is now `auth.email_link_invalid` (`test/fixtures/api/auth_email_verify_link_invalid.json`), which the app reads as an expired link, like the recovery's. Please announce a code's change before it reaches the dev server: this one made the expired-link screen show a form error until the app followed.
12. **App gate.** Answered: `GET /api/v1/app/system/config` carries the versions and the store page, and every `/app/` call refuses a version below the minimum with `426 app.update_required`; the app follows both.
13. **Localize `message` and `details[].message` via `Accept-Language`.** Answered: no; `message` stays English, and the app never shows it.
14. **Attempts** accept a client-generated id so resending never duplicates an attempt or XP. Answered for lesson questions: `clientAttemptId` in `POST /api/v1/app/sync` ([lessons.md](lessons.md)) (student requirements §2 principle 4, §7.1, §21; server requirements §19.3).
15. **Versioning.** Answered: the path stays `/api/v1`; a new field never breaks; a breaking change is `/api/v2` or a forced update (`426`).
16. **Lesson content.** Answered: the package format is the content team's; the app reads only `GET /api/v1/app/lessons/{id}` ([lessons.md](lessons.md)). Was: follows the lesson package format in `docs/product/dashboard-server-requirements.md` §20 (timings in ms, stable string ids), with its JSON Schema in v0.1.
