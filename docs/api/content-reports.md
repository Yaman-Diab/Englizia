# Reports on a question («أبلغ عن مشكلة»)

Status: **live.** Tried on the dev server with a guest (2026-12-14): `test/fixtures/api/app_content_report_created.json` and `app_content_report_repeated.json`.
Requirements: student doc §18.

## `POST /api/v1/app/content-reports`

One call for a lesson's question and for the mistake bank's. A new report is `201`, the same `clientReportId` again `200` with the first one.

```json
{
  "clientReportId": "6f1c8f60-0000-4000-8000-000000000001",
  "reason": "audio_problem",
  "questionVersionId": "01a1f2b0-…",
  "lessonVersionId": "01a1f2ae-…",
  "answer": { "optionId": "b" }
}
```

| Field | The app |
|---|---|
| `clientReportId` | Made when the learner sends it, the same on every try |
| `reason` | `answer_also_correct`, `audio_problem`, `question_error`, `translation_inaccurate` or `other`: the sheet's five |
| `questionVersionId` | The question's version the learner saw |
| `lessonVersionId` or `conceptId` | The lesson's version for a lesson's question, the concept for the mistake bank's, a silent one at a lesson's end too: one of the two, never both |
| `answer` | Always there, as the sync takes it ([lessons.md](lessons.md)) |

The app's version and platform are in every request's headers. Nothing of the answer (`{id, reason, createdAt}`) is read.

**«إجابتي صحيحة أيضًا»** isn't offered on an answer marked right: the server refuses it there (`422 content_report.reason_not_allowed`).

**A text's question** is one step of a question whose answer is the whole text's. A report on it waits on the phone until each of the text's questions has its choice, then goes with them all. A lesson started over before that lets it go with the choices.

## Waiting and refusals

Reports wait on the phone in a list of their own (`ContentReports`), apart from the answers, and go when the app can: as one is made, when the app opens, when the connection returns, every 3 minutes, and before signing out.

| Answer | The app |
|---|---|
| `429 content_report.daily_limit` (20 a day) | Tries none before `Retry-After`, the learner's next midnight. One the learner makes then isn't kept (they are told to send it tomorrow); those that waited from before stay. No answer waits behind them |
| `403 content_report.account_not_allowed`: a trial or a team's account | Drops it, and logs it. A trial account isn't offered the button |
| `400`, `404`, `409`, `410`, `422` | Drops it, and logs it, so it can't hold back the rest |
| Any other failure | Keeps it for the next time |

## What the learner sees

Once «إرسال» is tapped, the report goes at once, after any waiting before it, and a line over the feedback sheet says what became of it, for a moment:

| Became | The line |
|---|---|
| Taken (`201`, `200`) | «وصلنا بلاغك، شكرًا. سنخبرك حين نصحّحه.» (the design's row 52) |
| Kept on the phone: no connection, a failure to try again, or a text's question waiting for the rest | «حفظنا بلاغك، وسنرسله حين نستطيع. شكرًا.» (`ASSUMPTION(design)`) |
| The day's limit | «وصلت إلى 20 بلاغًا اليوم. أرسل غدًا.», the number from `system/config`'s `contentReportsPerDay` (N-42); not known, «وصلت إلى حدّ البلاغات اليوم. أرسل غدًا.» |
| Refused for good | «تعذّر إرسال هذا البلاغ.» (`ASSUMPTION(design)`) |

The thanks promises word of the fix: the push `report_fixed` (N-28), whose tap opens the lesson's exercises, or the mistake bank ([notifications.md](notifications.md)).

## Questions for the backend team

1. Answered (N-42) by `system/config`'s `contentReportsPerDay`. Was: may the `429 content_report.daily_limit` say the day's limit (`details.limit`, say), so the app can say «وصلت إلى 20 بلاغًا اليوم» as the design does?
