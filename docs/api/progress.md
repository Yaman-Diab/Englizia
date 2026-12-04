# Learning time, today and the week, and points

Status: **live** on the dev server, read from its App API document (`openapi.json`) and its own answers (tried 2026-12-03 and 2026-12-04 with test guests). The backend's answers of 2026-12-04 cover the summary and the streak; **no note covers learning time yet**: what the document and the answers don't say of it is assumed, and listed under the questions below.
Requirements: student doc §6.1 (today against the goal, the ring), §15 (the daily goal, the streak), §19.1 («أنا»: points, the week).

The server adds up the time a learner spends learning, by their day, against their daily goal. The app measures the time and sends it; the server's sums come back for home's ring and «أنا»'s week. Points (XP) are the server's own, given with each answer.

## Learning time: `POST /api/v1/app/sync`'s `activity`

Beside `attempts` (empty, when there is only this), as the app sends it (`test/fixtures/api/app_sync_activity.json`):

```json
{ "sentAt": "2026-12-03T04:44:04.000Z", "attempts": [],
  "activity": [ { "clientActivityId": "db0e2751-…", "kind": "word_review", "seconds": 95, "endedAt": "2026-12-03T04:43:54.000Z" } ] }
```

| Field | The app |
|---|---|
| `clientActivityId` | A UUID made when the stretch ends, the same on every send; sending it again answers `duplicate`, and counts once (tried) |
| `kind` | `lesson`, `word_review`, `mistake_bank`, `shadowing`, `unit_test` or `placement`; any other is refused, the answer naming these six |
| `seconds` | 1 to 3600; 0, less, or more is refused (`validation.failed`, `seconds: inclusive_between`). A longer stretch goes as several, each with its own id; less than a second isn't sent |
| `endedAt` | When the stretch ended, by the server's clock as the phone last heard it |

Each gets a result in their order, `{clientActivityId, status, error}`, `status` being `accepted`, `duplicate` or `rejected`; every one is final, so the app drops what was answered for. The reply's `today` (below) is the day after them. `413 sync.batch_too_large` halves the batch (200 at most go together).

**What counts** (`ASSUMPTION(api)`, question 1): the time a learning page is the one in front with the app on the screen (`LearningTimed`, in the router). A page that covers it stops its clock; a sheet over it doesn't; the app leaving the screen does. By page:

| Page | `kind` |
|---|---|
| A lesson's content and questions: the grammar video, the reader (text, video), the vocabulary cards, the exercises, a shadowing question, a kids' lesson | `lesson` |
| «كرّر بعدي» after a reader | `shadowing` |
| A review of the word bank | `word_review` |
| A session of «مفاهيم للتقوية» | `mistake_bank` |
| A unit's test | `unit_test` |
| The placement test's questions | `placement` |

A stretch is said as its page starts to leave, kept on the phone, and sent at once or when the connection is back; signing out sends what waits first. Not counted: the lesson's end, the lists («تدرّب», the concepts' list, «كلماتي»), a conversation with the AI (the server has no kind for it) and a child's «العب بكلماتي» (not on the server).

## Today and the week: `GET /api/v1/app/progress/summary`

Any session. Real answers: `test/fixtures/api/app_progress_summary.json` (40 seconds one day, 3816 the next, its goal met), `app_progress_summary_empty.json`, and `app_progress_summary_streak.json` (with the streak, 2026-12-04).

```json
{ "today": { "localDate": "2026-12-03", "learningSeconds": 3816, "goalMinutes": 10, "goalMet": true, "xp": 0 },
  "week": { "weekStart": "2026-11-28", "goalMinutes": 10, "goalMetDays": 1,
            "days": [ { "localDate": "2026-11-28", "learningSeconds": 0, "goalMinutes": null, "goalMet": false, "xp": 0 }, "…seven, Saturday to Friday" ] },
  "points": { "total": 0, "week": 0 },
  "streak": { "current": 1, "longest": 1, "freezes": { "available": 1, "max": 3, "nextGrantOn": "2026-12-05" }, "lastEvent": null } }
```

| Field | The app |
|---|---|
| `week.days[]` | Home's and «أنا»'s week, in the app's own shape (`server_week.dart`): each day's `localDate`, its whole minutes (`learningSeconds` over 60, never rounded up, so a goal shows met when its seconds are) and whether a freeze kept it (`frozen`). The day starts at 00:00 in the learner's time zone |
| `today.localDate` | Which of the week's days is today. The profile says none, so there today is the phone's own date |
| `week.goalMinutes` | The daily goal the ring is drawn against |
| `today.learningSeconds`, `goalMinutes`, `goalMet`, `xp`; a day's `goalMinutes`, `goalMet`, `xp`; `goalMetDays`, `weekStart` | Not read: the week's days give them |
| `points` | A child's stars on home are `points.total` (the backend, 2026-12-04); else «أنا» reads the profile's |
| `streak.current`, `longest` | The flame's count, and the longest streak |
| `streak.freezes` | `available` of `max` freezes, and the weekday of `nextGrantOn` for «يُضاف واحد…». Not shown in kids mode |
| `streak.lastEvent` | `{type, localDate, count, brokenLength}`, `type` being `freeze_used` or `broken`: home's one-time card, known by its `type` and `localDate` (the app's id for it is `type:localDate`), remembered on the phone once shown and never shown again. Its number is `brokenLength` for a streak broken, `count` for a freeze used. Another `type` is skipped. Not seen on the dev server, where every guest's is null: read from the backend's answer |

Home asks for it with its other calls, and shows without it when it fails (the frame with no ring). Before it asks, it sends the time and the review answers still on the phone, so a lesson just left is counted. The same `today` comes in every sync reply, in a word-bank review's and in a unit test's result; the app reads none of those (question 5).

**The profile** (`GET /api/v1/app/me/profile`, [me.md](me.md)) carries the same `week`, `points` and `streak` (`test/fixtures/api/app_me_profile_week.json`, `app_me_profile_streak.json`), which «أنا» shows as its week's card, its points and its streak with the freezes.

**The streak** came on 2026-12-04, in the summary, the profile, and every reply that can move it (`POST /app/sync`, a word-bank review's, a unit test's result). The app reads the summary's and the profile's; the replies' aren't read (question 5), as home asks the summary again whenever it returns.

## Points (XP)

The server gives them: `xp` on each answer's result and on a completed lesson in the sync reply, on a unit test's result, `today.xp`, each day's `xp`, and `points {total, week}`. `system/config` has their values (`xpValues`: a first-try right answer 2, a later one 1, a lesson done 5, a shadowing sentence 1, a word review 1, a concept mastered 5, a conversation 10). The app reads the profile's `points` alone: a lesson's end doesn't show its points yet (STATUS D-142).

## `system/config`'s goals

`dailyGoalOptions[{minutes, labelAr, isDefault}]`, `streakGoalOptions[{days, labelAr, isDefault}]`, `kidsDailyGoalMinutes`, `xpValues`, `supportEmail`, `deleteAccountUrl` (`test/fixtures/api/app_system_config_goals.json`). The first two are read ([settings.md](settings.md)).

## Questions for the backend team

1. What counts as learning time? The app counts the time a learning page is in front with the app on the screen, a paused video or an idle learner included. Should idle time be left out, and is there a kind for the AI's conversation?
2. Answered (2026-12-04): the streak, its freezes and its last one-time notice are in `streak`, in the summary and beside it (above).
3. A stretch whose `endedAt` is a week old, or two hours ahead, was taken, and the week-old one was added to **today**. Which day does a stretch count on, and how old may it be?
4. Is 200 the most `activity` in a batch, as for `attempts`?
5. `today` and `streak` in each reply: the backend says the flame can follow them with no second call (2026-12-04). The app asks the summary again as home returns instead; reading the replies would save that call.
6. A lesson's points for its end screen: is `lessons[].xp` in the sync reply the lesson's whole (its answers' and its completion's), and is it given again when the lesson is answered a second time?
7. `kidsDailyGoalMinutes`: is a child's goal fixed at it, with no choice in a child's onboarding and settings?
