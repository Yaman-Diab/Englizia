# Implementation report

What was changed for each issue of [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md), on the branch `feat/api-audit`, from `3f1c0dd`. Paths are under `lib/` unless they say otherwise; a commit's tests and docs are with it.

## I-08, I-09: where notifications go, and their switch (`ccf35ea`)

- **Endpoints:** `PUT` and `DELETE /app/devices/{deviceId}/push-token`, `GET /app/me`, `PUT /app/me/learning`.
- **Why:** the token went to a path the server never had, and «الإشعارات» stayed on the phone.

| File | What |
|---|---|
| `features/notifications/data/datasources/push_token_remote_data_source.dart`, its repository | The server's path; `remove` |
| `features/notifications/data/services/push_token_sync.dart`, `app/app.dart` | Taken back when the phone stops allowing notifications; checked on coming back to the app; sent again when another account was saving it |
| `features/me/data/datasources/profile_remote_data_source.dart`, `profile_model.dart`, `profile_repository_impl.dart` | The switch is read from the account and sent as the server's three kinds together (ADR 16) |

- **Impact:** the server knows where to send and when not to. Nothing is sent yet: it answers `pushAvailable: false`.

## I-10: a child's words (`38cba18`)

- **Endpoint:** `GET /app/word-bank?kids=true`.
- **Why:** a child whose account has another track saw that track's words.

| File | What |
|---|---|
| `features/practice/data/datasources/practice_remote_data_source.dart`, `practice_repository_impl.dart`, `word_bank_model.dart` | The child's side asks with `kids=true` |
| `features/practice/presentation/*/cubit/` | Each screen says which bank is its own |
| `features/me/data/models/profile_model.dart`, `me_page.dart` | «أنا» counts `wordBank.kidsWords` for a child |

- **A correction:** the commit's message says each side "keeps its own copy on the phone". It doesn't: the phone keeps one bank, the last read, and gives it back only to the side it belongs to.

## I-01, I-02: the conversations (`feff942`)

- **Endpoints:** `GET /app/enrollments/{trackId}/conversations`, `POST /app/conversations`, its `turns` and `finish`, `GET /app/conversations/{sessionId}`, the sync's `conversations`.
- **Why:** «تحدّث» asked for paths the server never had, and a conversation lesson lost its conversation.

| File | What |
|---|---|
| `features/talk/data/datasources/talk_remote_data_source.dart`, `data/models/server_talk.dart` (new), `talk_model.dart` | The server's list, lesson and sessions, put in the app's shape |
| `features/talk/data/repositories/talk_repository_impl.dart`, `core/storage/settings_storage_service.dart` | A written run waits on the phone and goes with the sync, under one `clientRunId` |
| `features/talk/presentation/conversation/` | The assistant's failures by their code; the run's time counts |
| `app/router/lesson_paths.dart`, `features/lessons/data/models/server_unit.dart`, `features/home/data/models/server_home.dart` | A conversation lesson opens its conversation, and has ✦ only where the level has the assistant |

- **Impact:** the tab and the lessons work against the server. With the assistant: from the document alone.

## I-03, I-04: the templates of 0.5.0 and spoken answers (`f904299`)

- **Endpoints:** `GET /app/lessons/{lessonId}`, `GET /app/unit-tests/{unitTestId}`, `GET /app/mistake-bank`, `POST /app/sync` (`pending_ai`, `graded`, `lastSyncAt`), `POST /app/speak-answers`.
- **Why:** five of the seventeen templates had no mapping, and a spoken answer was judged on a path the server doesn't have.

| File | What |
|---|---|
| `features/lessons/data/models/server_lesson.dart`, `exercise_model.dart`, `sync_model.dart`, `unit_test_model.dart` | `translation`, `error_correction`, `dialogue_completion`, `reading_comprehension`, `speak_answer`: read, marked and sent |
| `features/lessons/data/datasources/lesson_remote_data_source.dart`, `lesson_repository_impl.dart` | `speakAnswer`; an answer that can't be judged now goes with the sync and is judged later |
| `features/lessons/presentation/exercise/` | Their states, and where judging is off |
| `pubspec.yaml` | `0.5.0+4`: the server leaves the five out for a version under it |

- **Impact:** every template the server has can be shown. No published lesson has one of the five yet.

## I-05: «أبلغ عن مشكلة» (`db84abe`)

- **Endpoint:** `POST /app/content-reports`.
- **Why:** it was hidden, and its two paths were wrong.

| File | What |
|---|---|
| `features/lessons/data/datasources/content_report_remote_data_source.dart`, `data/models/content_report_model.dart`, `data/content_reports.dart` (new) | One call for a lesson's question and a concept's; a queue of its own, as the server takes 20 a day |
| `features/lessons/data/repositories/lesson_repository_impl.dart`, `concept_repository_impl.dart` | The question's version and the learner's answer in the server's shape |
| `features/lessons/presentation/exercise/widgets/session/report_sheet.dart` | No «إجابتي صحيحة أيضًا» on a right answer, which the server refuses |

- **Impact:** tried on the dev server: `201`, then `200` for the same report again.

## I-06, I-13: the questions to the teacher (`5459fb2`)

- **Endpoints:** `GET`, `POST /app/lessons/{lessonId}/student-questions`, its `seen`, `POST /app/student-questions/{questionId}/messages`, `GET /app/student-questions`.
- **Why:** the sheet failed in every grammar lesson, and there was no list.

| File | What |
|---|---|
| `features/lessons/data/datasources/teacher_question_remote_data_source.dart`, `data/models/teacher_question_model.dart` (new), `teacher_question_repository_impl.dart` | Threads of messages, what closes asking, the day's limit, what is unread |
| `features/lessons/presentation/grammar/` | The follow-up, the reasons in place of the field |
| `features/lessons/presentation/questions/` (new), `app/router/`, `features/me/presentation/me/` | «أسئلتي للمدرس», by pages, from «أنا» |

- **Impact:** tried with a guest, who may not ask. The list's screen has no design: built from the app's own parts, `ASSUMPTION(design)`.

## I-07: «اشرح لي» (`2e40b20`)

- **Endpoints:** `POST /app/explanations`, its `rating`, `system/config.aiEnabled.explain`.
- **Why:** the right path with fields the server doesn't take.

| File | What |
|---|---|
| `features/lessons/data/models/explanation_model.dart`, `data/explain_subjects.dart` (new), `explain_repository_impl.dart` | The versions' ids and the answer in the server's shape; `quota_out`; a rating given before |
| `features/lessons/lessons_injection.dart`, `server_lesson.dart`, `concept_remote_data_source.dart` | The button only where the panel has it on, for a member on an adult's track |
| `features/lessons/presentation/explain/` | No «أعد المحاولة» where a retry can't help |

- **Impact:** by the document alone: the dev server has the assistant off.

## I-14, I-11: the password's length and the reminder's words (`8fe77c5`)

- **Endpoints:** `POST /auth/password/reset/check` (`minPasswordLength`), `GET /app/system/config` (`notifications.goalReminder`).
- **Why:** two values the panel sets were the app's own.

| File | What |
|---|---|
| `features/account/data/datasources/account_remote_data_source.dart`, its repository, `domain/entities/new_account.dart`, `presentation/new_password/` | The link says the length; 8 when it doesn't |
| `features/settings/data/datasources/settings_remote_data_source.dart` | The reminder's title and text in both languages take the place of the bundled ones |

- **Impact:** the preview says what the panel says. `streakRisk`, `teacherReply` and `quietHours` are the server's to apply when it sends.

## I-23: a choice with no blank (`52bf960`)

- **Endpoints:** `GET /app/lessons/{lessonId}`, `GET /app/unit-tests/{unitTestId}`, the placement session.
- **Why:** the question was dropped, and its lesson could never be completed. Found by running the app's own data layer over every published lesson of the dev server.

| File | What |
|---|---|
| `features/lessons/data/models/exercise_model.dart`, `domain/entities/exercise.dart`, `domain/services/feedback_content.dart` | A question with no blank, or with more than one, is read as written; its right answer shows alone |
| `core/design_system/widgets/blank_sentence.dart` | No blank is drawn where there is none |
| `features/placement/data/models/placement_models.dart`, `domain/entities/placement_test.dart` | The same in the placement test |

- **Impact:** the 23 published lessons of the three demo tracks that the audit opened are read with every question they have.

## After the backend's answers of 2026-12-15 (I-12, I-24, I-25)

On the branch `fix/backend-answers-1215`.

| File | What | Endpoint |
|---|---|---|
| `features/settings/data/datasources/settings_remote_data_source.dart`, `core/network/api_endpoints.dart` | No settings call: the bundled settings with `system/config`'s in their place | `GET /app/system/config` |
| `features/lessons/data/repositories/lesson_repository_impl.dart` | A run's first answer goes with each spoken question it doesn't show as skipped; a matching with a mistake goes as its first try, then as the key a millisecond later; neither's marking is taken on the phone, their points are | `POST /app/sync` |
| `features/lessons/presentation/exercise/cubit/exercise_cubit.dart` | A matching with a mistake shows `laterCorrect` on its sheet | — |
| `test/fixtures/api/app_lesson_templates_050.json`, `app_lesson_speak_answer.json` | The dev server's two lessons of the five templates, read in tests | `GET /app/lessons/{lessonId}` |

- **Why:** the server completes a lesson only when each question is answered, and gives `laterCorrect` to a right answer after a mistake in the same run; it has no settings call.
- **Impact:** General A2's lesson 4 can be finished while the AI is off; a matching with a mistake earns its point; one call fewer each session.

## A test fixed on the way (`2ab0c41`)

`test/features/onboarding/presentation/kid_welcome_test.dart` raced real timers and failed once in a full run. It runs on the test's clock now. No app code changed.

## What was left as it was

- **No architecture change:** every layer, injection file and cubit stayed where it was; new files are a datasource, models and a page inside their features.
- **Mock mode** keeps its fake datasources (STATUS D-005). None stands in for a failed call against the server.
- **The paths the app proposed and the server never built** (I-21) are reached by the mock's lessons alone.
