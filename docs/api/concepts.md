# Concepts to strengthen (the mistakes' bank)

Status: **live** for the bank and its answers (the backend's note B-34, 2026-11-29; tried on the dev server 2026-12-01). Mock mode runs on the app's own shape (`assets/mock/practice/concepts.json`). Reporting a question is proposed: the server takes no report yet, for a lesson's either.
Requirements: student doc §11 (rules and screens), §10.1 (the row in «تدرّب» and its count in the tab's badge).

A wrong answer in a lesson or a unit's test puts its **concept** in the bank, never the question, by the server alone: the app asks for nothing. The concept is due the next day at the first of five stations. The backend's rule (2026-12-04, its SRS FR-A13-03): right at station 1 to 4 moves to the next after 3, 7, 14 and 30 days, and right at the fifth masters it; wrong stays at 1 from 1, goes back to 1 from 2 and 3, to 2 from 4 and to 3 from 5, and always comes back the **next day** (10.06's «تعود إليه غدًا»). A mistake in a lesson on a concept already in the bank moves it back by the same table, once a day, and a mastered one returns to station 1. Days are the learner's own, by their time zone. The server keeps the stations and the days; the app moves a concept on the phone at once by the same rule, in the bank it keeps too (out of `due`, into `later` with its day or into `mastered`), and takes the server's word when it next reads the bank. An answer given while a read was on its way is laid over that read's answer. The bank is kept on the phone, so the list opens and a session runs offline; answers and reports wait there, in order.

## `GET /api/v1/app/mistake-bank`

Any session, a guest's too. Its questions are only of templates the `X-App-Version` sent shows, as a lesson's. Real answers: `test/fixtures/api/app_mistake_bank.json` (two concepts due, from a unit's test) and `app_mistake_bank_later.json` (the same after both were answered).

```json
{ "today": "2026-12-01",
  "stations": { "days": [1, 3, 7, 14, 30], "wrongBackTo": [1, 1, 1, 2, 3] },
  "counts": { "dueToday": 2, "later": 0, "mastered": 0 },
  "due": [ { "conceptId": "01a1f24f-…", "trackId": "01a1f24f-…", "nameAr": "a وan", "nameEn": "A and an",
      "descriptionAr": null, "example": { "textEn": "It is an apple.", "highlight": null },
      "station": 1, "stationsDone": 0, "errorCount": 1, "dueOn": "2026-11-27",
      "lastMistake": { "text": null, "from": "اختبار الوحدة", "on": "2026-11-26" },
      "question": { "versionId": "01a1f24f-…", "template": "multiple_choice", "instructionAr": "اختر الكلمة المناسبة",
        "explanationAr": "…", "body": { "prompt": "This is ___ orange.", "options": [ { "id": "a", "text": "an" }, { "id": "b", "text": "a" } ] },
        "answerKey": { "optionId": "a" } } } ],
  "later": [ { "conceptId": "…", "nameAr": "ضمائر الفاعل", "nameEn": "Subject pronouns", "stationsDone": 0, "errorCount": 2, "dueOn": "2026-12-02" } ],
  "mastered": [ { "conceptId": "…", "nameAr": "…", "nameEn": "…", "masteredOn": "2026-11-20" } ],
  "silent": [], "media": {} }
```

It is put in the app's own shape first (`server_mistake_bank.dart`), which the mock's has and the copy on the phone keeps:

| Field | The app |
|---|---|
| `stations` | The rule a concept moves by on the phone: a right answer at station n waits `days[n]` for the next (3 days after the first), the fifth masters it; a wrong one goes back to station `wrongBackTo[n-1]` and comes back the next day. The stations drawn show `days` |
| `due[]` | 10.01's «للمراجعة اليوم», in the order they came (the most mistakes first), and the session's concepts |
| `nameAr`, `nameEn` | The concept's names |
| `descriptionAr` | 10.02's explanation; null shows none |
| `example` | 10.02's right example; `highlight`'s places (from 0, a word being what lies between two spaces) show strong. Null, or no places, shows it plain |
| `stationsDone` | The stations passed, the dots of 10.01 and the track of 10.02. `station` (the current one) is `stationsDone + 1` and isn't read |
| `errorCount` | «تكرر 3 مرات», from 2 |
| `lastMistake` | «أين أخطأت»: `text`, struck through, is what the learner chose or wrote, null for a picture or a matching, which shows only where; `from` is the lesson's title, «اختبار الوحدة» or «مراجعة». `on` isn't read |
| `question` | Today's question, in a lesson's own shape ([lessons.md](lessons.md)), its files in `media`: the lessons' own body and feedback, marked on the phone by `answerKey`, and offline. Its options are shuffled by a seed of its own, so they stay put. A concept with no question, or one of a template the app can't show, shows its card alone, with «المفهوم التالي» for «جرّب سؤالًا جديدًا» |
| `later[]` | «لاحقًا · 2», each with when it comes (`dueOn`) |
| `mastered[]` | «أتقنت 7 مفاهيم», by name |
| `trackId`, `dueOn` of a due one, `counts`, `today`, `masteredOn` | Not read: the lists give the counts, and the server what is due. `counts.dueToday` is always the number of `due`, one with no question included (the backend, 2026-12-04), and the same number as the day's review's `concepts.due` |
| `silent[]` | Added to the end of a lesson (below) |

It comes with an `ETag`, and `If-None-Match` answers `304` with no body when nothing changed (tried); the app asks for it whole each time. It is asked for as «تدرّب» opens (for its row), as the list opens, and as it comes back from a session, after the answers waiting are sent. The row shows whatever the active track: the server leaves out of `due` and `counts` every concept of a track with the bank's screens off (the backend, 2026-12-04).

**«اشرح لي»** under a wrong answer isn't offered: it is to follow `aiEnabled.explain` of `system/config`, false until the AI is built (the backend, 2026-12-04), and the explanation's own call isn't on the server ([explanations.md](explanations.md)). The card has no «أجبت صحيحًا قبل 30 يومًا» line: the final screens don't have it, and the owner took it out (2026-12-04), so the bank needs no day of a right answer.

**Silent concepts.** A child's, or one of a track whose map has `features.errorBankUi: false`, never shows: not on 9.01, 10.01, the counts or «راجع اليوم». When due, it comes in `silent` (`{conceptId, trackId, station, question}`, up to two a read). The app asks for the bank as a lesson opens, in the background, and once the lesson's own questions are done it adds the silent questions of the lesson's track, as the bank kept has them, before the lesson's end:

- No card and no station: the question with the lessons' own body and feedback, «اشرح لي» left out, as the question isn't the lesson's.
- No place in the lesson: the progress bar counts the lesson's questions and stays full; the lesson's counts, its stars and what completes it leave them out, and nothing goes to `attempts`.
- Its answer goes in `reviews` with its `conceptId`, as a concept's, its hint counted if opened, and the question leaves the bank kept on the phone, so no lesson asks it again before the server's next word. Skipped, or left by leaving the lesson, it stays due: the server sends it again in the next read (up to two, the most mistakes first), perhaps with another question another day (the backend, 2026-12-04).
- The lesson's track is its own `trackId`, which the backend is adding to `GET /app/lessons/{id}` (2026-12-04) and the app reads when there; until then it is the track whose map the lesson opens from, the active one, as the backend says.

A child's lessons don't open from the server yet (STATUS D-133), so a child's silent questions wait for them (STATUS D-141).

## Answers: `POST /api/v1/app/sync`'s `reviews`

Beside `attempts` (empty, when there are only these), up to 200, as the app sends them (`test/fixtures/api/app_sync_mistake_reviews.json`):

```json
{ "sentAt": "2026-12-01T19:20:00.000Z", "attempts": [],
  "reviews": [ { "clientAttemptId": "a365a625-…", "conceptId": "01a1f24f-…", "questionVersionId": "01a1f24f-…",
                 "answer": { "optionId": "a" }, "hintsUsed": 0, "clientCreatedAt": "2026-12-01T19:19:00.000Z" } ] }
```

| Field | The app |
|---|---|
| `clientAttemptId` | A UUID made at «التالي», the same on every send; sending it again answers `duplicate` with the concept as it is (tried, `app_sync_mistake_repeat.json`) |
| `conceptId`, `questionVersionId` | The concept, and its question's `versionId` |
| `answer` | As a lesson's answer to that template (`serverAnswerOf`): `{optionId}`, `{gaps}`, `{chips}`, `{text}`… |
| `hintsUsed` | 0: a concept's question opens no hint |
| `clientCreatedAt` | The phone's clock, corrected by `sentAt` as a lesson's |

Each gets a result in their order, `{clientAttemptId, status, attemptId, isCorrect, typo, concept, error}`, `concept` being its state after the answer (`{status, station, stationsDone, dueOn, errorCount, masteredOn}`), and the reply's `concepts` lists every concept the batch changed. Tried:

| `status` / `error.code` | When | The app |
|---|---|---|
| `accepted` | Taken: right moved it a station (due 3 days later), wrong kept it at the first and due the next day, `errorCount` up | Drops it from the phone |
| `duplicate` | Sent before | Drops it |
| `rejected` `mistake_bank.not_due` | A second answer in a day (on another phone, or after it moved) | Drops it and logs it |
| `rejected` `mistake_bank.concept_not_found` | Not in the learner's bank | Drops it and logs it |
| `rejected` `mistake_bank.question_not_for_concept`, `question.answer_invalid`, `question.version_unknown`, `validation.failed` | What was sent doesn't fit | Drops it and logs it |

`413 sync.batch_too_large` halves the batch. The app takes no result's `concept`: the bank is read again as the list next opens, and the server's word replaces the phone's. An answer here never counts in a lesson, its stars or its completion. An answer kept by an earlier version of the app, in the shape it once proposed, is let go.

## `POST /api/v1/app/concepts/reports`

«أبلغ عن مشكلة» on a concept's question: `{reportId, conceptId, questionId, reason}`, `reason` as in a lesson's report. Proposed, the mock's alone: the server has no such call and no task for one yet, so against it the button is hidden, as the backend asks (2026-12-04), until reports are built with the panel's page for them.

## Refusals

`400`, `404`, `409`, `410` and `422` to a whole batch or a report drop the first of them, so it can't hold back the rest. Any other failure leaves them waiting.
