# Explanations («اشرح لي»)

Status: **connected** (`docs/api/openapi.json`, 2026-12-14). The dev server has the AI on since 2026-12-16 (`aiEnabled.explain`) and explains nothing to a guest; it was asked with a full test account on 2026-12-17, and its answers are fixtures: a choice and a word order explained, the same question asked again, a rating and the other thumb after it (`app_explanation_*`). Asked again, the question gets the same explanation with its rating, and no more of the day's are used (STATUS D-060). Mock mode answers from `assets/mock/lessons/explanations.json`.
Requirements: student doc §7.2 (the feedback after a wrong answer), §16.3 (daily limits, the AI called by the server only).

«✦ اشرح لي» explains this learner's mistake, in under 20 seconds of reading. It shows under a wrong answer, in a lesson or a concept's session ([concepts.md](concepts.md)), when all of these hold:

- `aiEnabled.explain` of `system/config` is true ([settings.md](settings.md)). A lesson asks for it as it opens and keeps it; the mistake bank once a run. Not known, it is off.
- The account is a full one: the server refuses a guest and a trial account (`ai.account_not_allowed`).
- The active track isn't a child's (`ai.kids_mode`).
- The question can be explained: not a speaking one, `speak_answer` included (`explanation.not_available`, the backend, 2026-12-17), and not one of a text's. The server explains a text whole: with its answer wrong, all its `choices` are sent and «السبب» and «مثال آخر» come back alone, `yours` and `right` empty (2026-12-17). The app offers it under a wrong answer to a text's last question, when each of its questions has a choice: the request names the text (`questionVersionId`) and its answer is the text's whole, `{choices}` as the sync sends it. A text's earlier questions offer none (`ASSUMPTION(design)`, STATUS D-161). A silent concept's question at a lesson's end has none either.

## `POST /api/v1/app/explanations`

```json
{
  "questionVersionId": "01a2…",
  "lessonVersionId": "01a2…",
  "answer": { "optionId": "a" }
}
```

`lessonVersionId` for a lesson's question, `conceptId` for one of the mistake bank's: exactly one of them. `answer` is the learner's wrong answer in the sync's shape ([lessons.md](lessons.md), `serverAnswerOf`).

```json
{
  "status": "ready",
  "explanation": {
    "id": "0193…",
    "yours": [{ "text": "She", "wrong": false }, { "text": "go", "wrong": true }],
    "right": [{ "text": "She", "fixed": false }, { "text": "goes", "fixed": true }],
    "whyAr": "الفاعل She مفرد غائب، ومعه نضيف s إلى الفعل في المضارع البسيط.",
    "example": { "en": "My brother plays football on Fridays.", "ar": "يلعب أخي كرة القدم أيام الجمعة." },
    "helpful": null
  },
  "left": 4
}
```

| Field | Meaning |
|---|---|
| `status` | `ready`, or `quota_out` with no `explanation` when today's are used up: «استخدمت شروحات اليوم. تتجدد غدًا.», with the lesson's own explanation. The app still asks the next time: an explanation the server kept is free (FR-A18-02), so only it can say |
| `yours[]`, `right[]` | «إجابتك» and «الصحيح», word by word: `wrong` words struck through, `fixed` ones strong in green. Both empty where there is no sentence to show; only «السبب» and «مثال آخر» are left |
| `whyAr` | «السبب», in Arabic |
| `example` | «مثال آخر» and its translation. The design gives it a voice, and the server will send none (2026-12-17): the button shows only with an `audioUrl`, so it stays hidden until the phone's own voice says it (STATUS D-162) |
| `helpful` | What this learner said of it before: «شكرًا» then shows instead of the thumbs |
| `left` | «شروحات متبقية اليوم: 4». The panel sets the day's limit |

The app keeps the explanations it was given while it runs: the same answer asked about again shows at once and counts nothing.

| Refused with | The app |
|---|---|
| no connection, `503 ai.provider_failed`, `5xx` | «تعذّر الشرح الآن» with «إعادة المحاولة», and the lesson's own explanation under it. Nothing is counted |
| `403`, `404`, `422` (`ai.off`, `ai.kids_mode`, `explanation.*`, `mistake_bank.question_not_for_concept`), `429 ai.monthly_budget`, `400` | The same without «إعادة المحاولة»: the answer would be the same |

## `POST /api/v1/app/explanations/{explanationId}/rating`

«هل ساعدك الشرح؟»: `{ "helpful": true }`, answered `{explanationId, helpful}`; the same one again is taken, the other is refused (`409 explanation.already_rated`) and the first stays. A rating that doesn't arrive is logged, and the thumbs are there again when the explanation is opened again.

## Questions for the backend

1. Answered (2026-12-17): no voice from the server; the phone's, if the app takes a speech package, else the button stays hidden.
2. Answered (2026-12-17): no, the text is explained whole (above).
3. Answered (2026-12-17): yes, `speak_answer` is `422 explanation.not_available` too.
