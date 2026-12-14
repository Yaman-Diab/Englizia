# Missing APIs

What the server offers and the app didn't use when the audit began, with what each needs. Issues are in [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md).

| API | What it does | Feature | A screen in the app? | What it needs | Recommendation |
|---|---|---|---|---|---|
| The conversations (6 calls and the sync's `conversations`) | «تحدّث» and a unit's conversation | talk, lessons | Yes, both | New datasource and mapping, a queue for the runs; the same cubits and screens | **Do now** (P1) |
| `POST /app/content-reports` | A problem in a question | lessons | Yes, hidden | One path for two, the version's id, the answer always | **Do now** (P1) |
| `student-questions` (5 calls) | The learner's questions to the teacher | lessons | The sheet; no list | Threads, states, follow-up; a page for the list | **Do now** (P1), the list with it (P2) |
| `POST /app/explanations`, its rating | Why an answer is wrong | lessons | Yes | The request's and the answer's fields, the switch in `system/config` | **Do now** (P1) |
| `POST /app/speak-answers` and `graded` | A spoken answer, judged | lessons | Yes | With its template | **Do now** (P1) |
| The five templates | More kinds of question | lessons | Yes, all five | Mappings, answers, version 0.5.0 | **Do now** (P1) |
| `PUT`, `DELETE …/push-token` | Where notifications go | notifications | None needed | The path, and taking it back | **Do now** (P1) |
| `notifications` of the account | The one switch (ADR 16) | me | Yes | All three fields together | **Do now** (P1) |
| `GET /app/word-bank?kids=true` | A child's words | practice | Yes | The query | **Do now** (P1) |
| `system/config.notifications` | The reminders' words | settings | Yes | Read in place of the bundled ones | **Do now** (P2) |
| `ResetTokenInfo.minPasswordLength` | The new password's rule | account | Yes | One field | **Do now** (P2) |
| `POST /app/me/password`, the sign-in methods | Adding and removing ways in | me | No | A design: the confirmation by password or Google, the last way in, the errors | Wait for a design (P2) |
| `PUT /app/enrollments/{trackId}/child` | A child's name and age | me | No | A design: where a parent changes it, behind what gate | Wait for a design (P2) |
| `POST /app/enrollments` | Joining another track | tracks, me | A placeholder | A design for each kind of entry | Wait for a design (P2) |
| Apple: sign-in, the guest's upgrade, the link | Apple accounts | account | Placeholders | An Apple developer account, the owner's word (STATUS D-031) | Before iOS |
| `POST /app/speech/transcriptions` | Speech to text in the cloud | core | No | The backend keeps it off (STATUS D-063) | Don't build yet |
| `GET /app/preview/lessons/{externalId}` | An author's draft | — | No | — | Never: not for learners |
| `POST /auth/apple/callback`, `/notifications` | Apple's own calls | — | No | — | Never: not the app's |
