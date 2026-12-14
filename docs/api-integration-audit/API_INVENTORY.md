# API inventory

Made by script from the dev server's App API document (`https://api-dev.engleazia.com/openapi/app.json`), read on 2026-12-14 and committed as [`docs/api/openapi.json`](../api/openapi.json), which has every schema in full.

**73 paths, 77 operations, 24 tags, 370 schemas.** 22 operations are new since the copy the app was built on; 0 are marked deprecated; none was removed.

## What every call shares

- **Base URL:** the environment's (`env/*.json`); paths below come after `/api/v1`.
- **Auth:** «Bearer» is `Authorization: Bearer <accessToken>` (JWT). «None» is a public call.
- **Headers the app sends on every call:** `Accept-Language`, `X-App-Version`, `X-Platform` (`lib/core/network/app_headers_interceptor.dart`). The document doesn't list them; `X-App-Version` decides which lessons' questions are sent and the `426`.
- **Answer:** `{statusCode, message, data, error, traceId}`. The table names what `data` holds.
- **Errors:** every one is `ApiResponseOfObject`, with `error.code` and `error.details[] {field, code, message}`. The codes are in no schema but in each answer's description, gathered under [Error codes](#error-codes).
- **Files:** one upload (`POST /app/speech/transcriptions`, multipart); no download call. Media come as plain addresses in `media`.
- **Pages:** one paginated call (`GET /app/student-questions`); every other list comes whole.
- A numeric field's type is `integer or string` in the document; the server has only been seen to send numbers.
- `?` after a type: it may be null.

## Operations

### Auth

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /auth/register` | None | — | `RegisterRequest` | 201 `TokenResponse?` | 400, 409, 429, 500 |  |
| `POST /auth/login` | None | — | `LoginRequest` | 200 `TokenResponse?` | 400, 401, 403, 429, 500 |  |
| `POST /auth/google` | None | — | `GoogleSignInRequest` | 200 `TokenResponse?` | 400, 401, 403, 409, 429, 500 |  |
| `POST /auth/apple` | None | — | `AppleSignInRequest` | 200 `TokenResponse?` | 400, 401, 403, 409, 429, 500 |  |
| `POST /auth/guest` | None | — | `CreateGuestRequest` | 201 `TokenResponse?` | 400, 429, 500 |  |
| `POST /auth/trial` | None | — | `TrialSignInRequest` | 200 `TokenResponse?` | 400, 403, 409, 422, 429, 500 |  |
| `POST /auth/guest/upgrade/email` | Bearer | — | `UpgradeGuestWithEmailRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 429, 500 |  |
| `POST /auth/guest/upgrade/google` | Bearer | — | `UpgradeGuestWithGoogleRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 429, 500 |  |
| `POST /auth/guest/upgrade/apple` | Bearer | — | `UpgradeGuestWithAppleRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 429, 500 |  |
| `POST /auth/apple/callback` | None | — | `{code, id_token, state, user, error}` (application/x-www-form-urlencoded) | 303 `—` | 400, 429, 500, 503 |  |
| `POST /auth/apple/notifications` | None | — | `AppleNotificationRequest` | 200 `—` | 400, 429, 500 |  |
| `POST /auth/refresh` | None | — | `RefreshRequest?` | 200 `TokenResponse?` | 400, 401, 403, 429, 500 |  |
| `POST /auth/logout` | None | — | `LogoutRequest?` | 200 `—` | 400, 403, 429, 500 |  |
| `POST /auth/email/resend` | Bearer | — | — | 202 `—` | 401, 403, 404, 409, 429, 500 |  |
| `POST /auth/email/verify` | None | — | `VerifyEmailRequest` | 200 `—` | 400, 403, 429, 500 |  |
| `PUT /auth/email` | Bearer | — | `ChangeEmailRequest` | 202 `—` | 400, 401, 403, 404, 409, 429, 500 |  |
| `POST /auth/password/forgot` | None | — | `ForgotPasswordRequest` | 202 `—` | 400, 429, 500 |  |
| `POST /auth/password/reset/check` | None | — | `CheckResetTokenRequest` | 200 `ResetTokenInfo?` | 400, 403, 429, 500 |  |
| `POST /auth/password/reset` | None | — | `ResetPasswordRequest` | 200 `TokenResponse?` | 400, 403, 429, 500 |  |
| `POST /auth/password/change` | Bearer | — | `ChangePasswordRequest` | 200 `TokenResponse?` | 400, 401, 403, 404, 409, 429, 500 |  |

### ContentReportApp

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/content-reports` | Bearer | — | `CreateContentReportRequest` | 200/201 `ContentReportAppDto?` | 400, 401, 403, 404, 422, 429, 500 | new |

### ConversationSessions

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/conversations` | Bearer | — | `StartConversationRequest` | 200/201 `ConversationSessionDto?` | 400, 401, 403, 404, 422, 429, 500 | new |
| `GET /app/conversations/{sessionId}` | Bearer | `sessionId` (path) | — | 200 `ConversationSessionDto?` | 400, 401, 404, 500 | new |
| `POST /app/conversations/{sessionId}/turns` | Bearer | `sessionId` (path) | `ConversationTurnRequest` | 200 `ConversationTurnResultDto?` | 400, 401, 403, 404, 409, 422, 429, 500, 503 | new |
| `POST /app/conversations/{sessionId}/finish` | Bearer | `sessionId` (path) | `FinishConversationRequest?` | 200 `ConversationSessionDto?` | 400, 401, 404, 500 | new |

### Devices

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `PUT /app/devices/{deviceId}/push-token` | Bearer | `deviceId` (path) | `SetPushTokenRequest` | 200 `DevicePushDto?` | 400, 401, 404, 409, 422, 500 | new |
| `DELETE /app/devices/{deviceId}/push-token` | Bearer | `deviceId` (path) | — | 200 `—` | 400, 401, 500 | new |

### Enrollments

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/enrollments` | Bearer | — | — | 200 `ListDataOfEnrollmentDto?` | 400, 401, 500 |  |
| `POST /app/enrollments` | Bearer | — | `JoinTrackRequest` | 201 `EnrollmentDto?` | 400, 401, 404, 409, 422, 500 |  |
| `PUT /app/enrollments/{trackId}/active` | Bearer | `trackId` (path) | — | 200 `ListDataOfEnrollmentDto?` | 400, 401, 404, 500 |  |
| `PUT /app/enrollments/{trackId}/level` | Bearer | `trackId` (path) | `ChangeLevelRequest` | 200 `EnrollmentDto?` | 400, 401, 404, 422, 500 |  |
| `PUT /app/enrollments/{trackId}/child` | Bearer | `trackId` (path) | `ChildRequest` | 200 `EnrollmentDto?` | 400, 401, 404, 422, 500 | new |
| `GET /app/enrollments/{trackId}/map` | Bearer | `trackId` (path), `If-None-Match` (header, optional) | — | 200/304 `LevelMapDto?` | 400, 401, 404, 500 |  |
| `GET /app/enrollments/{trackId}/conversations` | Bearer | `trackId` (path) | — | 200 `ConversationListDto?` | 400, 401, 404, 500 | new |

### Explanations

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/explanations` | Bearer | — | `ExplainRequest` | 200 `ExplainResultDto?` | 400, 401, 403, 404, 422, 429, 500, 503 | new |
| `POST /app/explanations/{explanationId}/rating` | Bearer | `explanationId` (path) | `RateExplanationRequest` | 200 `ExplanationRatingDto?` | 400, 401, 404, 409, 500 | new |

### LessonContent

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/lessons/{lessonId}` | Bearer | `lessonId` (path), `If-None-Match` (header, optional) | — | 200/304 `LessonContentDto?` | 400, 401, 404, 500 |  |
| `GET /app/lessons/{lessonId}/resume` | Bearer | `lessonId` (path) | — | 200 `LessonResumeDto?` | 400, 401, 404, 500 |  |
| `GET /app/lessons/{lessonId}/video` | Bearer | `lessonId` (path) | — | 200 `LessonVideoLinkDto?` | 400, 401, 404, 500 |  |

### LessonPreview

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/preview/lessons/{externalId}` | Bearer | `externalId` (path) | — | 200 `LessonPreviewDto?` | 400, 401, 403, 404, 500 |  |

### LevelChecks

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/level-checks/{checkId}/choose` | Bearer | `checkId` (path) | `ChooseLevelCheckRequest` | 200 `EnrollmentDto?` | 400, 401, 404, 422, 500 |  |

### Me

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/me` | Bearer | — | — | 200 `UserDto?` | 400, 401, 500 |  |
| `PUT /app/me` | Bearer | — | `UpdateMeRequest` | 200 `UserDto?` | 400, 401, 500 |  |
| `GET /app/me/profile` | Bearer | — | — | 200 `ProfileDto?` | 400, 401, 404, 500 |  |
| `PUT /app/me/learning` | Bearer | — | `UpdateLearningRequest` | 200 `UserDto?` | 400, 401, 404, 422, 500 |  |
| `POST /app/me/onboarding` | Bearer | — | `OnboardingRequest` | 200 `OnboardingResultDto?` | 400, 401, 404, 409, 422, 500 |  |
| `POST /app/me/deletion` | Bearer | — | `DeleteAccountRequest` | 200 `AccountDeletionDto?` | 400, 401, 403, 404, 429, 500 |  |

### MistakeBank

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/mistake-bank` | Bearer | `If-None-Match` (header, optional) | — | 200/304 `MistakeBankDto?` | 400, 401, 404, 500 |  |

### PlacementTest

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/placement` | Bearer | `trackId` (query, optional) | — | 200 `PlacementStateDto?` | 400, 401, 404, 500 |  |
| `POST /app/placement/sessions` | Bearer | — | `StartPlacementRequest` | 200/201 `PlacementSessionDto?` | 400, 401, 404, 409, 422, 500 |  |
| `GET /app/placement/sessions/{sessionId}` | Bearer | `sessionId` (path) | — | 200 `PlacementSessionDto?` | 400, 401, 404, 500 |  |
| `POST /app/placement/sessions/{sessionId}/stages/{stage}` | Bearer | `sessionId` (path), `stage` (path) | `SubmitPlacementStageRequest` | 200 `PlacementSessionDto?` | 400, 401, 404, 409, 500 |  |
| `POST /app/placement/sessions/{sessionId}/choose` | Bearer | `sessionId` (path) | `ChoosePlacementLevelRequest` | 200 `EnrollmentDto?` | 400, 401, 404, 409, 422, 500 |  |

### Progress

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/progress/summary` | Bearer | — | — | 200 `ProgressSummaryDto?` | 400, 401, 404, 500 |  |

### ReviewToday

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/review/today` | Bearer | — | — | 200 `ReviewTodayDto?` | 400, 401, 404, 500 |  |

### Shadowing

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/shadowing` | Bearer | `lessonId` (query, optional) | — | 200 `ListDataOfShadowingBestDto?` | 400, 401, 500 |  |

### SignInMethods

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/me/sign-in-methods/google` | Bearer | — | `LinkGoogleRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 429, 500 | new |
| `POST /app/me/sign-in-methods/apple` | Bearer | — | `LinkAppleRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 429, 500 | new |
| `POST /app/me/sign-in-methods/{provider}/unlink` | Bearer | `provider` (path) | `UnlinkSignInMethodRequest` | 200 `UserDto?` | 400, 401, 403, 404, 422, 429, 500 | new |
| `POST /app/me/password` | Bearer | — | `AddPasswordRequest` | 200 `UserDto?` | 400, 401, 403, 404, 409, 422, 429, 500 | new |

### SpeakAnswers

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/speak-answers` | Bearer | — | `SpeakAnswerRequest` | 200 `SyncResponseDto?` | 400, 401, 404, 409, 422, 500 | new |

### Speech

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/speech/transcriptions` | Bearer | — | `{audio, durationMs, lessonVersionId, questionVersionId, itemId}` (multipart/form-data) | 200 `SpeechTranscriptionDto?` | 400, 401, 403, 404, 413, 422, 429, 500, 503 | new |

### StudentQuestionsApp

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/lessons/{lessonId}/student-questions` | Bearer | `lessonId` (path) | — | 200 `LessonQuestionsDto?` | 400, 401, 404, 500 | new |
| `POST /app/lessons/{lessonId}/student-questions` | Bearer | `lessonId` (path) | `AskQuestionRequest` | 200/201 `StudentQuestionItemDto?` | 400, 401, 403, 404, 422, 429, 500 | new |
| `POST /app/student-questions/{questionId}/messages` | Bearer | `questionId` (path) | `FollowUpRequest` | 200 `StudentQuestionItemDto?` | 400, 401, 403, 404, 409, 422, 500 | new |
| `POST /app/lessons/{lessonId}/student-questions/seen` | Bearer | `lessonId` (path) | — | 200 `UnreadDto?` | 400, 401, 404, 500 | new |
| `GET /app/student-questions` | Bearer | `page` (query, optional), `pageSize` (query, optional), `skip` (query, optional) | — | 200 `MyQuestionsDto?` | 400, 401, 404, 500 | new |

### Sync

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `POST /app/sync` | Bearer | — | `SyncRequest` | 200 `SyncResponseDto?` | 400, 401, 404, 409, 413, 500 |  |

### System

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/system/ping` | None | — | — | 200 `PingResponse?` | 400, 401, 500 |  |
| `GET /app/system/config` | None | — | — | 200 `SystemConfigDto?` | 400, 401, 500 |  |

### TrackCatalog

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/tracks` | Bearer | — | — | 200 `ListDataOfTrackCatalogItemDto?` | 400, 401, 500 |  |

### UnitTestApp

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/unit-tests/{unitTestId}` | Bearer | `unitTestId` (path) | — | 200 `UnitTestAppDto?` | 400, 401, 404, 422, 500 |  |
| `POST /app/unit-tests/{unitTestId}/submissions` | Bearer | `unitTestId` (path) | `SubmitUnitTestRequest` | 200 `UnitTestResultDto?` | 400, 401, 404, 422, 500 |  |

### WordBank

| Operation | Auth | Parameters | Body | Answer | Errors | New |
|---|---|---|---|---|---|---|
| `GET /app/word-bank` | Bearer | `If-None-Match` (header, optional), `kids` (query, optional) | — | 200/304 `WordBankDto?` | 400, 401, 404, 500 |  |
| `POST /app/lessons/{lessonId}/words` | Bearer | `lessonId` (path) | `SaveWordRequest` | 200 `SavedWordDto?` | 400, 401, 404, 500 |  |
| `DELETE /app/word-bank/words/{wordId}` | Bearer | `wordId` (path) | — | 200 `—` | 400, 401, 500 |  |
| `POST /app/word-bank/reviews` | Bearer | — | `WordReviewsRequest` | 200 `WordReviewsResponseDto?` | 400, 401, 404, 413, 500 |  |

## Bodies of the requests

A field with no «optional» is in the schema's `required`.

| Schema | Fields |
|---|---|
| `RegisterRequest` | `email`: string; `password`: string; `displayName`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `LoginRequest` | `email`: string; `password`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `GoogleSignInRequest` | `idToken`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `AppleSignInRequest` | `identityToken`: string; `authorizationCode`: string; `nonce`: string; `givenName`: string?; `familyName`: string?; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `CreateGuestRequest` | `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web); `displayName`: string? |
| `TrialSignInRequest` | `code`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web); `displayName`: string? |
| `UpgradeGuestWithEmailRequest` | `email`: string; `password`: string; `displayName`: string? |
| `UpgradeGuestWithGoogleRequest` | `idToken`: string |
| `UpgradeGuestWithAppleRequest` | `identityToken`: string; `authorizationCode`: string; `nonce`: string; `givenName`: string?; `familyName`: string? |
| `AppleNotificationRequest` | `payload`: string |
| `RefreshRequest` | `refreshToken`: string? |
| `LogoutRequest` | `refreshToken`: string? |
| `VerifyEmailRequest` | `token`: string |
| `ChangeEmailRequest` | `newEmail`: string |
| `ForgotPasswordRequest` | `email`: string |
| `CheckResetTokenRequest` | `token`: string |
| `ResetPasswordRequest` | `token`: string; `newPassword`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `ChangePasswordRequest` | `currentPassword`: string; `newPassword`: string; `deviceId`: string?; `platform`: DevicePlatform? (android, ios, web) |
| `CreateContentReportRequest` | `clientReportId`: uuid?; `reason`: ReportReason? (answer_also_correct, audio_problem, question_error, translation_inaccurate, other); `questionVersionId`: uuid?; `lessonVersionId`: uuid?; `conceptId`: uuid?; `answer`: AttemptAnswerRequest? |
| `StartConversationRequest` | `clientSessionId`: uuid?; `lessonId`: uuid?; `lessonVersionId`: uuid? |
| `ConversationTurnRequest` | `clientTurnId`: uuid?; `text`: string?; `spoken`: boolean? |
| `FinishConversationRequest` | `reason`: ConversationFinishReason? (learner, ai_unavailable) |
| `SetPushTokenRequest` | `fcmToken`: string? |
| `JoinTrackRequest` | `trackId`: uuid?; `start`: LevelStart? (beginner, placement); `levelId`: uuid?; `child`: ChildRequest? |
| `ChangeLevelRequest` | `levelId`: uuid? |
| `ChildRequest` | `name`: string?; `age`: integer? |
| `ExplainRequest` | `questionVersionId`: uuid?; `lessonVersionId`: uuid?; `conceptId`: uuid?; `answer`: AttemptAnswerRequest? |
| `RateExplanationRequest` | `helpful`: boolean? |
| `ChooseLevelCheckRequest` | `move`: boolean? |
| `UpdateMeRequest` | `displayName`: string; `timeZone`: string; `uiLanguage`: UiLanguage? (ar, en) |
| `UpdateLearningRequest` | `dailyGoalMinutes`: integer?; `reminderTime`: time?; `notifications` (optional): NotificationPrefsRequest? |
| `OnboardingRequest` | `uiLanguage`: UiLanguage? (ar, en); `timeZone`: string; `learnerKind`: LearnerKind? (adult, child, school_student); `trackId`: uuid?; `start`: LevelStart? (beginner, placement); `levelId`: uuid?; `child`: ChildRequest?; `learningReasons`: LearningReason[]?; `dailyGoalMinutes`: integer?; `streakGoalDays`: integer?; `reminderTime`: time? |
| `DeleteAccountRequest` | `password`: string?; `google`: GoogleReauth?; `apple`: AppleReauth? |
| `StartPlacementRequest` | `trackId`: uuid? |
| `SubmitPlacementStageRequest` | `answers`: PlacementAnswerRequest[]? |
| `ChoosePlacementLevelRequest` | `trackId`: uuid?; `choice`: PlacementChoice? (result, lower) |
| `LinkGoogleRequest` | `idToken`: string; `confirm`: ConfirmRequest? |
| `LinkAppleRequest` | `identityToken`: string; `authorizationCode`: string; `nonce`: string; `confirm`: ConfirmRequest? |
| `UnlinkSignInMethodRequest` | `confirm`: ConfirmRequest? |
| `AddPasswordRequest` | `newPassword`: string; `confirm`: ConfirmRequest? |
| `SpeakAnswerRequest` | `sentAt`: date-time?; `attempt`: SyncAttemptRequest? |
| `AskQuestionRequest` | `clientQuestionId`: uuid?; `text`: string?; `positionSeconds`: integer? |
| `FollowUpRequest` | `clientMessageId`: uuid?; `text`: string? |
| `SyncRequest` | `sentAt`: date-time?; `attempts`: SyncAttemptRequest[]?; `shadowing` (optional): ShadowingPracticeRequest[]?; `positions` (optional): SyncPositionRequest[]?; `reviews` (optional): SyncReviewRequest[]?; `activity` (optional): SyncActivityRequest[]?; `conversations` (optional): SyncConversationRequest[]?; `lastSyncAt` (optional): string? |
| `SubmitUnitTestRequest` | `clientSubmissionId`: uuid?; `versionId`: uuid?; `answers`: UnitTestAnswerRequest[]? |
| `SaveWordRequest` | `itemId`: string?; `saved`: boolean? |
| `WordReviewsRequest` | `sentAt`: date-time?; `reviews`: WordReviewRequest[]? |
| `AttemptAnswerRequest` | `optionId`: string?; `gaps`: string[]?; `chips`: string[]?; `pairs`: integer[]?; `text` (optional): string?; `sentences` (optional): string[]?; `heard` (optional): integer[][]?; `skipped` (optional): boolean?; `wordIndex` (optional): integer?; `choices` (optional): string[]?; `typed` (optional): boolean? |
| `NotificationPrefsRequest` | `goalReminder`: boolean?; `streakRisk`: boolean?; `teacherReply`: boolean? |
| `GoogleReauth` | `idToken`: string |
| `AppleReauth` | `identityToken`: string; `authorizationCode`: string; `nonce`: string |
| `PlacementAnswerRequest` | `questionId`: uuid?; `optionId`: string?; `dontKnow`: boolean? |
| `ConfirmRequest` | `password`: string?; `google`: GoogleReauth?; `apple`: AppleReauth? |
| `SyncAttemptRequest` | `clientAttemptId`: uuid?; `lessonVersionId`: uuid?; `questionVersionId`: uuid?; `runId`: uuid?; `answer`: AttemptAnswerRequest?; `hintsUsed`: integer?; `clientCreatedAt`: date-time? |
| `ShadowingPracticeRequest` | `practiceId`: uuid?; `lessonVersionId`: uuid?; `itemId`: string?; `heard`: integer[]?; `practicedAt`: date-time? |
| `SyncPositionRequest` | `lessonVersionId`: uuid?; `part`: string?; `itemId`: string?; `positionMs`: integer?; `watchedPercent`: integer?; `savedAt`: date-time? |
| `SyncReviewRequest` | `clientAttemptId`: uuid?; `conceptId`: uuid?; `questionVersionId`: uuid?; `answer`: AttemptAnswerRequest?; `hintsUsed`: integer?; `clientCreatedAt`: date-time? |
| `SyncActivityRequest` | `clientActivityId`: uuid?; `kind`: string?; `seconds`: integer?; `endedAt`: date-time? |
| `SyncConversationRequest` | `clientRunId`: uuid?; `lessonVersionId`: uuid?; `mode`: string?; `missionsDone`: string[]?; `finishedAt`: date-time? |
| `UnitTestAnswerRequest` | `questionVersionId`: uuid?; `answer`: AttemptAnswerRequest? |
| `WordReviewRequest` | `reviewId`: uuid; `wordId`: uuid?; `known`: boolean?; `reviewedAt`: date-time? |

## Error codes

As the document's descriptions give them. An operation not listed has only the status codes above.

| Operation | Codes |
|---|---|
| `POST /auth/register` | 400: `validation.failed`; 409: `auth.email_taken`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/login` | 400: `validation.failed`; 401: `auth.invalid_credentials`; 403: `auth.account_disabled`; 429: `auth.locked_out`, `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/google` | 400: `validation.failed`; 401: `auth.google_token_invalid`; 403: `auth.account_disabled`, `auth.invitation_pending`; 409: `auth.email_taken`, `auth.external_login_conflict`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/apple` | 400: `validation.failed`; 401: `auth.apple_token_invalid`; 403: `auth.account_disabled`, `auth.invitation_pending`; 409: `auth.email_taken`, `auth.external_login_conflict`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/guest` | 400: `validation.failed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/trial` | 400: `auth.trial_code_invalid`, `validation.failed`; 403: `auth.account_disabled`; 409: `auth.trial_code_in_use`; 422: `auth.trial_code_expired`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/guest/upgrade/email` | 400: `validation.failed`; 401: `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.not_guest`, `auth.email_taken`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/guest/upgrade/google` | 400: `validation.failed`; 401: `auth.google_token_invalid`, `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.not_guest`, `auth.external_login_conflict`, `auth.email_taken`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/guest/upgrade/apple` | 400: `validation.failed`; 401: `auth.apple_token_invalid`, `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.not_guest`, `auth.external_login_conflict`, `auth.email_taken`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/apple/callback` | 400: `validation.failed`; 429: `rate_limit.exceeded`; 500: `server.unexpected`; 503: `auth.apple_not_configured` |
| `POST /auth/apple/notifications` | 400: `auth.apple_notification_invalid`, `validation.failed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/refresh` | 400: `validation.failed`; 401: `auth.refresh_token_invalid`, `auth.refresh_token_reused`; 403: `auth.account_disabled`, `auth.origin_not_allowed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/logout` | 400: `validation.failed`; 403: `auth.origin_not_allowed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/email/resend` | 401: `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.email_already_confirmed`; 429: `auth.resend_too_soon`, `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/email/verify` | 400: `auth.email_link_invalid`, `validation.failed`; 403: `auth.account_disabled`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `PUT /auth/email` | 400: `validation.failed`; 401: `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.email_taken`, `auth.email_already_confirmed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/password/forgot` | 400: `validation.failed`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/password/reset/check` | 400: `auth.reset_token_invalid`, `validation.failed`; 403: `auth.account_disabled`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/password/reset` | 400: `auth.reset_token_invalid`, `auth.password_too_weak`, `validation.failed`; 403: `auth.account_disabled`; 429: `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /auth/password/change` | 400: `auth.current_password_invalid`, `auth.password_too_weak`, `validation.failed`; 401: `auth.unauthenticated`, `auth.token_expired`, `auth.token_invalid`; 403: `auth.account_disabled`; 404: `user.not_found`; 409: `auth.password_not_set`; 429: `auth.locked_out`, `rate_limit.exceeded`; 500: `server.unexpected` |
| `POST /app/content-reports` | 400: `validation.failed`, `question.answer_invalid`; 403: `content_report.account_not_allowed`, `auth.account_disabled`; 404: `user.not_found`, `lesson.version_unknown`, `enrollment.not_found`, `question.version_unknown`, `mistake_bank.concept_not_found`; 422: `content_report.reason_not_allowed`, `mistake_bank.question_not_for_concept`; 429: `content_report.daily_limit` |
| `POST /app/conversations` | 400: `validation.failed`; 403: `ai.account_not_allowed`; 404: `lesson.not_found`, `lesson.version_unknown`; 422: `conversation.not_ai`, `ai.kids_mode`, `ai.off`; 429: `ai.daily_limit`, `ai.monthly_budget` |
| `GET /app/conversations/{sessionId}` | 404: `conversation.session_not_found` |
| `POST /app/conversations/{sessionId}/turns` | 400: `validation.failed`; 403: `ai.account_not_allowed`; 404: `conversation.session_not_found`; 409: `conversation.finished`, `conversation.turn_conflict`; 422: `ai.kids_mode`, `ai.off`; 429: `ai.daily_limit`, `ai.monthly_budget`; 503: `ai.provider_failed` |
| `POST /app/conversations/{sessionId}/finish` | 400: `validation.failed`; 404: `conversation.session_not_found` |
| `PUT /app/devices/{deviceId}/push-token` | 400: `validation.failed`; 404: `device.not_found`; 409: `content.duplicate`; 422: `device.push_not_supported` |
| `POST /app/explanations` | 400: `validation.failed`, `question.answer_invalid`; 403: `ai.account_not_allowed`; 404: `lesson.version_unknown`, `enrollment.not_found`, `question.version_unknown`, `mistake_bank.concept_not_found`, `user.not_found`; 422: `explanation.not_available`, `explanation.answer_correct`, `mistake_bank.question_not_for_concept`, `ai.off`, `ai.kids_mode`; 429: `ai.monthly_budget`; 503: `ai.provider_failed` |
| `POST /app/explanations/{explanationId}/rating` | 400: `validation.failed`; 404: `explanation.not_found`; 409: `explanation.already_rated` |
| `POST /app/me/deletion` | 400: `account.reauth_required`, `account.reauth_invalid`, `auth.current_password_invalid`, `validation.failed`; 403: `account.deletion_not_allowed`; 404: `user.not_found`; 429: `auth.locked_out`, `rate_limit.exceeded` |
| `GET /app/mistake-bank` | 404: `user.not_found` |
| `GET /app/progress/summary` | 404: `user.not_found` |
| `GET /app/review/today` | 404: `user.not_found` |
| `POST /app/me/sign-in-methods/google` | 400: `account.reauth_required`, `account.reauth_invalid`, `auth.current_password_invalid`, `validation.failed`, `auth.google_token_invalid`; 403: `account.not_allowed`, `auth.account_disabled`; 404: `user.not_found`; 409: `auth.external_login_conflict`; 429: `auth.locked_out`, `rate_limit.exceeded` |
| `POST /app/me/sign-in-methods/apple` | 400: `account.reauth_required`, `account.reauth_invalid`, `auth.current_password_invalid`, `validation.failed`, `auth.apple_token_invalid`; 403: `account.not_allowed`, `auth.account_disabled`; 404: `user.not_found`; 409: `auth.external_login_conflict`; 429: `auth.locked_out`, `rate_limit.exceeded` |
| `POST /app/me/sign-in-methods/{provider}/unlink` | 400: `account.reauth_required`, `account.reauth_invalid`, `auth.current_password_invalid`, `validation.failed`; 403: `account.not_allowed`, `auth.account_disabled`; 404: `user.not_found`; 422: `account.last_sign_in_method`; 429: `auth.locked_out`, `rate_limit.exceeded` |
| `POST /app/me/password` | 400: `account.reauth_required`, `account.reauth_invalid`, `auth.current_password_invalid`, `validation.failed`; 403: `account.not_allowed`, `auth.account_disabled`; 404: `user.not_found`; 409: `account.password_exists`; 422: `account.no_email`; 429: `auth.locked_out`, `rate_limit.exceeded` |
| `POST /app/speech/transcriptions` | 400: `validation.failed`, `speech.audio_format`; 403: `speech.account_not_allowed`; 404: `lesson.not_found`, `question.not_found`, `shadowing.sentence_unknown`, `user.not_found`; 413: `speech.audio_too_large`, `request.too_large`; 422: `speech.cloud_off`, `speech.not_speaking`, `speech.kids_mode`; 429: `speech.daily_limit`, `speech.monthly_budget`, `rate_limit.exceeded`; 503: `speech.provider_failed` |
| `GET /app/lessons/{lessonId}/student-questions` | 404: `lesson.not_found`, `user.not_found` |
| `POST /app/lessons/{lessonId}/student-questions` | 400: `validation.failed`; 403: `student_question.account_not_allowed`, `student_question.banned`, `auth.account_disabled`; 404: `lesson.not_found`, `user.not_found`; 422: `student_question.not_available`; 429: `student_question.daily_limit` |
| `POST /app/student-questions/{questionId}/messages` | 400: `validation.failed`; 403: `student_question.account_not_allowed`, `student_question.banned`, `auth.account_disabled`; 404: `student_question.not_found`, `lesson.not_found`, `user.not_found`; 409: `student_question.hidden`, `student_question.waiting`; 422: `student_question.not_available` |
| `POST /app/lessons/{lessonId}/student-questions/seen` | 404: `lesson.not_found`, `user.not_found` |
| `GET /app/student-questions` | 404: `user.not_found` |
| `GET /app/word-bank` | 400: `validation.failed`; 404: `user.not_found` |
| `POST /app/lessons/{lessonId}/words` | 400: `validation.failed`; 404: `lesson.not_found`, `word_bank.item_not_found`, `user.not_found` |
| `POST /app/word-bank/reviews` | 400: `validation.failed`; 404: `user.not_found`; 413: `word_bank.batch_too_large` |
