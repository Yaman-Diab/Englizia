# API contract changes

The dev server's document of 2026-12-14 against the copy the app was built on (`git show 3f1c0dd:docs/api/openapi.json`). Compared by script, operation by operation and field by field.

| | Before | Now |
|---|---|---|
| Paths | 53 | 73 |
| Operations | 55 | 77 |
| Schemas | 263 | 370 |

- **Added:** 22 operations, 107 schemas.
- **Removed or deprecated:** none.
- **Changed methods, paths or auth:** none.
- **Changed required fields of a request:** none. Every addition to a request the app already sends is optional, so the calls of an older app stay valid.

## New operations

| Operation | What it is for |
|---|---|
| `POST /app/content-reports` | «أبلغ عن مشكلة» on a question, a lesson's or a concept's |
| `GET /app/enrollments/{trackId}/conversations` | «تحدّث»: the track's conversations by unit, and how each would start |
| `POST /app/conversations`, `GET …/{sessionId}`, `POST …/turns`, `POST …/finish` | A conversation with the AI, and its summary |
| `PUT` and `DELETE /app/devices/{deviceId}/push-token` | Where this phone's notifications go |
| `PUT /app/enrollments/{trackId}/child` | A child's name and age |
| `POST /app/explanations`, `POST …/{explanationId}/rating` | «اشرح لي» |
| `GET` and `POST /app/lessons/{lessonId}/student-questions`, `POST …/seen`, `GET /app/student-questions`, `POST /app/student-questions/{questionId}/messages` | «اسأل المعلّم» |
| `POST /app/me/password`, `POST /app/me/sign-in-methods/google`, `…/apple`, `…/{provider}/unlink` | The ways into an account |
| `POST /app/speak-answers` | A spoken answer judged at once |
| `POST /app/speech/transcriptions` | Speech to text in the cloud |

## Changed operation

| Operation | Change |
|---|---|
| `GET /app/word-bank` | A new optional `kids` query: the words of the kids' tracks alone. Without it the bank is the whole account's, the child's words among them |

## Changed schemas

| Schema | Change | What it means for the app |
|---|---|---|
| `QuestionTemplate` | five more: `translation`, `error_correction`, `dialogue_completion`, `reading_comprehension`, `speak_answer` | The server sends them from `X-App-Version` 0.5.0 (`system/config.templateMinVersions`); below it they are left out of a lesson |
| `LearnerQuestionDto`, `UnitTestQuestionDto` | `body` and `answerKey` take the five templates' shapes | New mappings |
| `AttemptAnswerRequest` | `choices[]`, `typed`, `wordIndex` | The answers of a reading, a spoken answer and an error correction |
| `AttemptResultStatus` | `pending_ai` | A spoken answer waiting for the AI: kept, neither right nor wrong yet |
| `AttemptResultDto` | `evaluation` | The AI's judgement of a spoken answer |
| `SyncRequest` | `conversations[]`, `lastSyncAt` | A written conversation's run; since when to send the judgements that came later |
| `SyncResponseDto` | `conversations[]`, `graded[]` | Their results |
| `LessonContentDto` | `content` may be a `ConversationLessonDto`, and is never null now; `trackId` | A conversation is a lesson of its own |
| `SystemConfigDto` | `notifications {goalReminder, streakRisk, teacherReply, quietHours}` | The reminders' words and hours |
| `UserDto`, `UpdateLearningRequest` | `notifications {goalReminder, streakRisk, teacherReply}` | The switch «الإشعارات» has a place on the server |
| `ResetTokenInfo` | `minPasswordLength` | The new password's rule |
| `ProfileWordBankDto` | `kidsWords`, `kidsDue` | A child's counts |
| `ProgressSummaryDto` | `lastActiveOn` | Read already (`home`), now in the document |
| `DailyGoalOption`, `StreakGoalOption` | `labelEn` | Read already, now in the document |
| `SpeechToTextSettings` | `cloudDailyMinutes` | For the cloud's transcription, not used |

## The new templates' shapes

| Template | `body` | `answerKey` | Answer |
|---|---|---|---|
| `translation` | `{sentenceAr}` | `{answers[], typoTolerance}` | `{text}` |
| `error_correction` | `{words[], options[{id, text}]}` | `{wordIndex, optionId}` | `{wordIndex, optionId}` |
| `dialogue_completion` | `{character {name, imageMediaId}, lines[{speaker: character or learner, text}], options[]}` | `{optionId}` | `{optionId}` |
| `reading_comprehension` | `{passage {titleEn, textEn, audioMediaId}, items[{prompt, options[], explanationAr}]}` | `{choices[]}` | `{choices[]}`, one answer for the whole question |
| `speak_answer` | `{promptEn, promptAudioMediaId, allowTyping}` | `{modelAnswerEn}` | `{text, typed}` |

Two lessons of the dev server have them (General A2, unit 1, lessons 3 and 4), which the backend named on 2026-12-15: the audit had read only the lessons the maps show. The app reads both with every question (`test/fixtures/api/app_lesson_templates_050.json`, `app_lesson_speak_answer.json`).

## Seen on the dev server

Tried on 2026-12-14 with throwaway guest accounts, each deleted afterwards. Nothing else on the server was touched.

| Call | Answer |
|---|---|
| A written conversation's run through the sync | `accepted`, with `best` and 10 points for the first full run; the same `clientRunId` again is `duplicate` with no points |
| The same run with `mode: scripted` on an AI lesson | `rejected`, `conversation.mode_invalid`: an AI lesson's written stand-in goes as `fallback` |
| `mode: ai` | `rejected`, `validation.failed`: only `scripted` and `fallback` go through the sync |
| A mission that isn't the lesson's | `rejected`, `conversation.mission_unknown` |
| The questions of a conversation lesson, all answered | the lesson becomes `completed`; its run alone doesn't complete it |
| `POST /app/conversations`, `POST /app/explanations` | `422 ai.off`: the AI is off on the dev server, all four of `system/config.aiEnabled` |
| `GET …/conversations` | `aiQuota: null`; the AI lesson starts as `fallback` with the reason `ai_off` |
| `POST /app/content-reports` | `201`; the same `clientReportId` again `200` with the same report |
| «إجابتي صحيحة أيضًا» on a right answer | `422 content_report.reason_not_allowed` |
| A report with no answer | `400`: an answer is always asked for |
| `PUT` then `DELETE …/push-token` | `200` both; `pushAvailable: false`: the server doesn't send yet |
| The push token of another device | `404 device.not_found` |
| `PUT /app/me/learning` with `notifications` | kept; the same call with no `notifications` leaves them as they were |
| `PUT …/child` | `200` with the enrollment |
| A kids' vocabulary lesson finished, then `GET /app/word-bank?kids=true` | its six words are in the bank by themselves; the same six are in the whole bank, and `wordBank.kidsWords` counts them |
| A new account's `notifications` | all three on |
| `GET …/student-questions` as a guest | `canAsk: false`, `blockedBy: account_not_allowed`; asking is `403 student_question.account_not_allowed` |
| `POST …/seen` | `200 {unreadCount: 0}` with a body or without |
| The password and the sign-in methods, as a guest | `403 account.not_allowed` |
| `POST /app/speak-answers` with a choice question | `422 attempt.not_speak_answer` |
| `POST /app/me/onboarding`, then the same again | `200`, then `409 onboarding.already_done` |
| `PUT …/level`, from one grade to another | `200` with the enrollment |
| A lesson's other questions answered and its spoken ones not, the judging off (2026-12-15) | `in_progress`; the spoken ones sent as `{skipped: true}` complete it, `best.questionCount` 2 |
