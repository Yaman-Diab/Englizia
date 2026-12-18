# Questions to the teacher («أسئلتك للمدرس»)

Status: **live.** Read on the dev server with a guest (2026-12-14), who may not ask: `test/fixtures/api/app_lesson_student_questions_guest.json`, `app_lesson_student_question_refused.json`, `app_lesson_student_questions_seen.json` and `app_student_questions_empty.json`. A question with its thread is from the document alone (`docs/api/openapi.json`): asking needs a full account (STATUS D-149).
Requirements: student doc §17, with ADR 14: a learner sees only their own questions and the replies to them. The server holds to it; the app has no filter of its own.

## `GET /api/v1/app/lessons/{lessonId}/student-questions`

```json
{
  "canAsk": true,
  "blockedBy": null,
  "ban": null,
  "leftToday": 10,
  "maxLength": 500,
  "unreadCount": 1,
  "items": [
    {
      "id": "01a3…", "lessonId": "01a2…",
      "status": "answered", "positionSeconds": 134,
      "createdAt": "2026-12-10T08:00:00Z", "unread": true, "canFollowUp": true,
      "messages": [
        { "id": "01a3…", "from": "student", "authorName": null, "text": "…", "createdAt": "…" },
        { "id": "01a3…", "from": "teacher", "authorName": "…", "text": "…", "createdAt": "…" }
      ]
    }
  ]
}
```

| Field | The app |
|---|---|
| `canAsk`, `blockedBy` | The field, or a line in its place. A reason the app doesn't know is read as `not_available` |
| `account_not_allowed` | A guest is offered «أنشئ حسابًا لتسأل», which leads to an account. A trial's or a child's account sees no section at all |
| `not_available` | No section, as the track's questions are off, whatever was asked before: it stays in «أسئلتي للمدرس» (the design's row 23) |
| `banned`, `ban.until` | «لا تستطيع أن تسأل حتى …», or «لا تستطيع أن تسأل» where the ban has no end (S §17, the design's row 22) |
| `daily_limit` | «وصلت إلى حد الأسئلة لهذا اليوم»; an answered question still takes a follow-up. The design says «وصلت إلى 10 أسئلة اليوم», but no answer carries the day's limit (`ASSUMPTION(design)`) |
| `leftToday` | «بقي لك 9 أسئلة اليوم» over the field while asking is open, for a new question: a follow-up doesn't count. A guest's answer has `10` with `canAsk: false`. The list is read again after each new question, and says when the day's last one is gone |
| `maxLength` | The field's limit, counted as the server does: trimmed, in UTF-16 units. The count shows from four fifths of it |
| `items` | Shown newest first by `createdAt`, whatever order they come in |
| `status` | A badge in words beside the question: «بانتظار رد المدرس», «أُجيب عنه» or «أخفته الإدارة»; a hidden one also says it takes no message |
| `authorName` | None: the role is the name, «مدرس» or «مسؤول» |
| `canFollowUp` | «اكتب متابعة», under an answered question alone |
| `unread` | «رد جديد», until the sheet with every question is closed |
| `unreadCount` | The number beside «اسأل المدرس», the section's way to every question and the field |

Whether a lesson has questions at all is this answer's, not the lesson's: the section is on a grammar lesson with a video, once the answer is in. One that fails says so, with a retry.

## `POST /api/v1/app/lessons/{lessonId}/student-questions`

`{clientQuestionId, text, positionSeconds}`: the id is made on the phone and the same on every try; `positionSeconds` is where the video was, `null` before it began. Answers with the question as above, its id the server's.

A question shows at once. One that couldn't go stays in the list with «أعد الإرسال» while the lesson is open, and isn't kept after it.

| Answer | The app |
|---|---|
| `403 student_question.account_not_allowed`, `student_question.banned`; `422 student_question.not_available`; `429 student_question.daily_limit` | «لم يُرسل», and the list is read again: it says why in place of the field |
| No connection | «لم يُرسل» |

## `POST /api/v1/app/student-questions/{questionId}/messages`

`{clientMessageId, text}`, one more message on a question with `canFollowUp`. Answers with the whole question. It doesn't count against the day. `409 student_question.waiting` or `student_question.hidden`, and `404 student_question.not_found`, are met as above.

## `POST /api/v1/app/lessons/{lessonId}/student-questions/seen`

No body. Sent when the sheet with every question opens and a reply in it is new.

## `GET /api/v1/app/student-questions?page&pageSize`

«أسئلتي للمدرس» in «أنا»: every question, whatever the lesson, 20 at a time.

```json
{
  "unreadCount": 1,
  "items": [
    { "id": "…", "lessonId": "…", "lessonTitleAr": "…", "text": "…", "status": "answered", "lastMessageAt": "…", "unread": true }
  ],
  "currentPage": 1, "pageSize": 20, "totalItems": 1, "totalPages": 1
}
```

The screen, with no design yet (`ASSUMPTION(design)`, STATUS D-149): a row in «أنا» above the settings, for a full account alone, with «رد جديد» while `unreadCount` isn't 0. It opens a list in the server's order, each with its lesson, its text, how it stands and when it last moved; the next page is asked for near the end. A press opens the question's lesson with its thread, as a teacher's reply does ([notifications.md](notifications.md)), and the list is read again on the way back.

## Questions for the backend team

1. Answered (2026-12-17): a lesson's come newest first (`createdAt`), each one's messages oldest first, and «أسئلتي» by its last move first (`lastMessageAt`), as the app shows them.
2. Answered (2026-12-17): `lessonTitleAr` alone for now, as in the word bank; `lessonTitleEn` can be added if the English app needs it. The app shows a lesson's Arabic title in both languages, as its map does, so it doesn't ask for it now.
