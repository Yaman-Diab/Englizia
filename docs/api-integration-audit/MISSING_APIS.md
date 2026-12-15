# Missing APIs

What the server offers and the app didn't use when the audit began, with what each needs. Issues are in [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md).

| API | What it does | Feature | A screen in the app? | What it needs | Recommendation |
|---|---|---|---|---|---|
| The conversations (6 calls and the sync's `conversations`) | «تحدّث» and a unit's conversation | talk, lessons | Yes, both | New datasource and mapping, a queue for the runs; the same cubits and screens | **Done** (P1) |
| `POST /app/content-reports` | A problem in a question | lessons | Yes, hidden | One path for two, the version's id, the answer always | **Done** (P1) |
| `student-questions` (5 calls) | The learner's questions to the teacher | lessons | The sheet; no list | Threads, states, follow-up; a page for the list | **Done** (P1), the list with it (P2) |
| `POST /app/explanations`, its rating | Why an answer is wrong | lessons | Yes | The request's and the answer's fields, the switch in `system/config` | **Done** (P1) |
| `POST /app/speak-answers` and `graded` | A spoken answer, judged | lessons | Yes | With its template | **Done** (P1) |
| The five templates | More kinds of question | lessons | Yes, all five | Mappings, answers, version 0.5.0 | **Done** (P1) |
| `PUT`, `DELETE …/push-token` | Where notifications go | notifications | None needed | The path, and taking it back | **Done** (P1) |
| `notifications` of the account | The one switch (ADR 16) | me | Yes | All three fields together | **Done** (P1) |
| `GET /app/word-bank?kids=true` | A child's words | practice | Yes | The query | **Done** (P1) |
| `system/config.notifications` | The reminders' words | settings | Yes | Read in place of the bundled ones | **Done** (P2) |
| `ResetTokenInfo.minPasswordLength` | The new password's rule | account | Yes | One field | **Done** (P2) |
| `POST /app/me/password`, the sign-in methods | Adding and removing ways in | me | No | A design: the confirmation by password or Google, the last way in, the errors | Wait for a design (P2) |
| `PUT /app/enrollments/{trackId}/child` | A child's name and age | me | No | A design: where a parent changes it, behind what gate | Wait for a design (P2) |
| `POST /app/enrollments` | Joining another track | tracks, me | A placeholder | A design for each kind of entry | Wait for a design (P2) |
| Apple: sign-in, the guest's upgrade, the link | Apple accounts | account | Placeholders | An Apple developer account, the owner's word (STATUS D-031) | Before iOS |
| `POST /app/speech/transcriptions` | Speech to text in the cloud | core | No | The backend keeps it off (STATUS D-063) | Don't build yet |
| `GET /app/preview/lessons/{externalId}` | An author's draft | — | No | — | Never: not for learners |
| `POST /auth/apple/callback`, `/notifications` | Apple's own calls | — | No | — | Never: not the app's |

## What the three without a screen need

Proposed here and not built: the contract says what can be done, not where it shows.

### The ways into an account (`POST /app/me/password`, `/app/me/sign-in-methods/…`)

- **Where:** the settings' account section, where the sign-in method shows today: a row for each way in (email and password, Google, Apple), each with its state and «أضف» or «أزل».
- **Every step asks who it is** first (`confirm`): the password, or Google's own sheet, no older than 10 minutes. The same sheet as deleting the account's.
- **Adding a password** needs an email on the account (`422 account.no_email`).
- **Removing** the last way in is refused (`422 account.last_sign_in_method`): its button shows dimmed with the reason.
- **Its errors:** the Google account is another learner's (`409 auth.external_login_conflict`), a wrong password (`400 auth.current_password_invalid`), five of them (`429 auth.locked_out` with `Retry-After`).
- **Not for** a guest, who upgrades instead, nor a trial account (`403 account.not_allowed`).

### A child's name and age (`PUT /app/enrollments/{trackId}/child`)

- **Where:** the child's «أنا», behind the parents' gate it has (`showParentGate`); the two fields of onboarding's step, filled with what is there.
- **Answered** (the backend, 2026-12-15): both change at any time, the age 5 to 9; it changes nothing but what is shown. Its design is 15.21, in the designer's next batch.

### Joining another track (`POST /app/enrollments`)

- **Where:** «انضم» in «أضف مسارًا», which opens a placeholder today.
- **By the track's `entryMode`,** with onboarding's own steps: `direct` joins at once, `grade_choice` asks for the grade, `placement` asks «من البداية» or the test. A kids' track asks for the child's name and age first.
- **After it:** the new track is the active one (the server's, 2026-12-15), and the app's home, map and talk already follow the active one.
