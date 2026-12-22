# Integration issues

Found by reading each call from the screen to the server's document, and by trying the new ones on the dev server ([API_CONTRACT_CHANGES.md](API_CONTRACT_CHANGES.md)). The lines are those of commit `3f1c0dd`, where the audit began. What was done about each is in [IMPLEMENTATION_REPORT.md](IMPLEMENTATION_REPORT.md).

**P0: none.** Sign-in, refresh, the lessons' answers, the unit test, the placement test, home, «أنا» and the word bank match the document.

## P1

### I-01 «تحدّث» calls paths the server doesn't have

**Fixed** (`feff942`).

- **Where:** `lib/core/network/api_endpoints.dart` (`talk`, `talkScenario`, `talkConversations`, `talkTurns`, `talkEnd`, `talkNotes`), `lib/features/talk/data/`.
- **What happens:** the tab asks `GET /app/talk`, which answers `404 route.not_found`, so it shows an error to every learner.
- **The server's:** `GET /app/enrollments/{trackId}/conversations`, `POST /app/conversations` with its turns and finish, and a written run through the sync's `conversations`.

### I-02 A conversation lesson loses its conversation

**Fixed** (`feff942`).

- **Where:** `lib/features/lessons/data/models/server_lesson.dart` (no case for `content.type: conversation`), `lib/app/router/lesson_paths.dart`.
- **What happens:** the lesson opens straight on its questions; its character, missions and script are never shown. Two are published on the dev server: the first unit of General A1, and a kids' one.

### I-03 Five question templates have no mapping

**Fixed** (`f904299`).

- **Where:** `server_lesson.dart:12` (`_templates`), `sync_model.dart` (`serverAnswerOf`), `pubspec.yaml:5` (`0.4.0`).
- **What happens:** the server leaves them out of a lesson below 0.5.0, so nothing breaks today; a learner simply never gets them. Their screens exist in the app and run on the mock's lessons.

### I-04 A spoken answer is judged on a path the server doesn't have

**Fixed** (`f904299`).

- **Where:** `lib/features/lessons/data/datasources/lesson_remote_data_source.dart` (`answers/spoken-review`), `sync_model.dart:209` (`pending_ai` is read as an unknown status).
- **The server's:** `POST /app/speak-answers`, or the sync's `pending_ai`, then `graded`.

### I-05 «أبلغ عن مشكلة» is hidden, and its paths are wrong

**Fixed** (`db84abe`).

- **Where:** `server_lesson.dart:99` and `server_mistake_bank.dart:20` (`'reports': false`), `lessons/{id}/reports`, `concepts/reports`.
- **The server's:** one call for both, `POST /app/content-reports`, which names the question's version and always takes the learner's answer.

### I-06 «اسأل المعلّم» calls a path the server doesn't have

**Fixed** (`5459fb2`).

- **Where:** `lib/features/lessons/data/datasources/teacher_question_remote_data_source.dart`, `grammar_model.dart`.
- **What happens:** the questions sheet of every grammar lesson fails.
- **The server's:** `lessons/{id}/student-questions`, a thread of messages for each question, with who may ask, the bar, the day's limit, what is unread and the follow-up.

### I-07 «اشرح لي» has the right path and an older contract

**Fixed** (`2e40b20`).

- **Where:** `explain_remote_data_source.dart`, `explanation_model.dart:25`.
- **What differs:** it sends `questionId` and `lessonId` where the server takes `questionVersionId` and `lessonVersionId`; the answer goes in the app's shape, not the server's; it waits for `quotaOut` where the server says `quota_out`. The button doesn't follow `system/config.aiEnabled.explain`.

### I-08 The push token goes to a path the server doesn't have

**Fixed** (`ccf35ea`).

- **Where:** `push_token_remote_data_source.dart` (`PUT /app/me/push-token`).
- **The server's:** `PUT` and `DELETE /app/devices/{deviceId}/push-token`. Nothing takes the address back when notifications are turned off.

### I-09 «الإشعارات» stays on the phone

**Fixed** (`ccf35ea`).

- **Where:** `lib/features/me/data/repositories/profile_repository_impl.dart:84`.
- **What happens:** turning it off doesn't reach the server, which would go on sending, and another phone doesn't follow. `UserDto.notifications` and `UpdateLearningRequest.notifications` exist now.

### I-10 A child gets the account's word bank, not theirs

**Fixed** (`38cba18`).

- **Where:** `lib/features/practice/data/datasources/practice_remote_data_source.dart` (`getBank`).
- **What happens:** «كلماتي» and «العب بكلماتي» ask for the bank without `kids=true`, so a child whose account has another track too sees that track's words among theirs, some with no picture.

### I-24 A lesson with a spoken question never ends while the judging is off

**Fixed** after the backend's answers of 2026-12-15 (IMPLEMENTATION_REPORT.md).

- **Where:** `lib/features/lessons/data/repositories/lesson_repository_impl.dart` (`saveAttempt`), `exercise_model.dart` (`speakAnswer` left out while `aiEnabled.grading` is false).
- **What happens:** the app doesn't show a `speak_answer` the server can't judge, and sent nothing for it, while the server completes a lesson only when each question is answered. On the dev server General A2's lesson 4 stayed `in_progress` with its other two answered.
- **Now:** each goes as `{skipped: true}` with the run's first answer, and the lesson completes (tried there).

### I-23 A choice with no blank is left out, and its lesson never ends

**Fixed** (`52bf960`).

- **Where:** `lib/features/lessons/data/models/exercise_model.dart:797` (`_multipleChoice`), and `lib/features/placement/data/models/placement_models.dart:269`.
- **What happens:** the app asks for one `___` in a `multiple_choice`'s prompt, which the document doesn't. A question with none («Which one is an animal?») was skipped, and the server completes a lesson only when every question of it is answered. In the placement test it was shown with a blank after it. Two kids' lessons on the dev server have one; no adults' lesson does today, and nothing stops an author from writing one.
- **Found** late in the audit, by running the app's own data layer over every published lesson.

### I-22 A kids' lesson of the server's doesn't open

**Open:** the backend answered (2026-12-15): every template drawn in kids' sizes, and called it final (2026-12-17). It waits for the work (STATUS D-133).

### I-26 The goal's reminder and the streak at risk aren't scheduled

**Open:** a new package (STATUS D-151).

- **What happens:** the server sends a teacher's reply only (the backend, 2026-12-15); the other two are the app's to schedule on the phone, and the app schedules nothing. The app's notes had them as the server's.

- **Where:** `lib/features/lessons/data/models/server_lesson.dart` (no `kids` part is made of the server's content), `lesson_paths.dart` (`kidsOf`).
- **What happens:** the kids' track's map shows its lessons, and opening one shows the kids' failed state. The five contents are on the dev server: a grammar video, a story, a song, a vocabulary lesson and, new, a written conversation.
- **Known:** STATUS D-133. It waits for the owner: a kids' lesson has written questions (`multiple_choice`), and no kids' screen is designed for one.

## P2

### I-11 The reminders' words are the app's

**Fixed** (`8fe77c5`).

- **Where:** `lib/features/settings/data/datasources/settings_remote_data_source.dart` (the bundled settings).
- **The server's:** `system/config.notifications`: the goal reminder's title and text in both languages, the streak's, the quiet hours and whether the teacher's reply is sent.

### I-25 A matching with a mistake earns nothing

**Fixed** after the backend's answers of 2026-12-15 (IMPLEMENTATION_REPORT.md).

- **Where:** `lesson_repository_impl.dart`, `exercise_cubit.dart` (`earned`).
- **What happens:** the first wrong try went alone, so the learner got none of `laterCorrect`, which the server gives a right answer after a mistake in the same run.
- **Now:** the key goes after it, its marking not taken on the phone, and the sheet shows the point.

### I-12 Every start asks for settings the server doesn't have

**Fixed** after the backend's answers of 2026-12-15: it won't be built, so the app no longer asks (STATUS D-125).

- **Where:** `settings_remote_data_source.dart` (`GET /app/settings`, answered `404 route.not_found`).
- **What happens:** one wasted call a session, then the bundled settings. Known, STATUS D-125: the backend asked for it until its own arrives.

### I-13 No list of the learner's questions to the teacher

**Fixed** (`5459fb2`).

- **The server's:** `GET /app/student-questions`, by pages, with what is unread.

### I-14 The password's least length is fixed in the app

**Fixed** (`8fe77c5`).

- **Where:** `lib/features/account/domain/entities/new_account.dart:26` (`passwordMinLength = 8`).
- **The server's:** `ResetTokenInfo.minPasswordLength`, for the recovery link alone. No other call says the rule.

### I-15 No way to add or remove a way into the account

**Fixed:** «وسائل الدخول», built from design batch 5's rows 41–43 and batch 6's row 4 (STATUS D-155).

- **The server's:** adding a password, linking Google or Telegram, unlinking, each confirmed by one of the account's ways ([../api/me.md](../api/me.md)).

### I-16 A child's name and age can't be changed

**Open:** design 15.21, in the designer's next batch (STATUS D-150).

- **The server's:** `PUT /app/enrollments/{trackId}/child`. No screen is designed.

### I-17 Apple isn't in the app

**Open:** before iOS (STATUS D-031).

- Sign-in, the guest's upgrade and the link are live; the app has placeholder pages. Decided later, STATUS D-031 (needed for iOS).

### I-18 «انضم» to another track opened a placeholder

**Fixed:** it asks onboarding's own steps, the track's alone, then joins; the server makes it the active one (the backend, 2026-12-15). Tried on the dev server (2026-12-20), not on a phone (STATUS D-090).

- `POST /app/enrollments`, `docs/api/tracks.md`.

## P3

### I-19 Not the app's to call

**Nothing to do** (STATUS D-063, D-134).

- `POST /auth/apple/callback` and `/auth/apple/notifications` are called by Apple; `POST /app/speech/transcriptions` waits for the backend, which keeps `speechToText.mode` at `device`.
- `GET /app/preview/lessons/{externalId}` was listed here as the authors'. **Done:** the design's batch 3 has its screens, and a panel account opens it from the lesson's `/open/` link ([../api/lessons.md](../api/lessons.md)).

### I-20 `If-None-Match` isn't sent

**Fixed:** the map, a lesson, the word bank and the mistake bank are asked for again with the `ETag` kept for the account, and a `304` is answered with that one (ADR 25, [../api/README.md](../api/README.md#asking-again-with-an-etag)). Not run on a phone yet (STATUS D-157).

### I-21 Paths proposed by the app and never built

**Nothing to do** while mock mode stays (STATUS D-005).

- `answers/review`, `content-done`, `shadowing`, `watch`, `complete` and `download` of a lesson. The mock's lessons alone reach them: a lesson of the server's goes through the sync (`LessonRepositoryImpl`). Kept with mock mode, STATUS D-005.

## Checked and sound

- **Tokens** are in the phone's secure storage; nothing secret is in the source or logged: the log is for debug builds and masks tokens, passwords, emails and phone numbers.
- **Refresh:** one for all calls at once, 30 seconds before the end or after a `401`, one retry a call; only a refusal ends the session, never a lost connection.
- **Timeouts** on every call. Nothing is retried in a loop: what waits goes again on the next open or when the connection is back, under the same id.
- **Errors** reach the screens as a `Failure`; no call takes one for success.
- **The day and the streak** of any answer that has them update home (`LearnerDayInterceptor`).
