# Learning time, today and the week, and points

Status: **live** on the dev server, read from its App API document (`openapi.json`) and its own answers (tried 2026-12-03 and 2026-12-04 with test guests). The backend's two answers of 2026-12-04 cover it all: the summary and the streak, and then what counts as learning time, its days, the points and a child's goal.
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
| `endedAt` | When the stretch ended, by the server's clock as the phone last heard it. The server corrects it by the phone's clock (`endedAt + (arrival − sentAt)`), never past its arrival, so one in the future counts as now. Arriving within 48 hours of it, a stretch counts on its own day, by the learner's time zone; later, on the day it arrived. None is too old: the id keeps it from counting twice |

Each gets a result in their order, `{clientActivityId, status, error}`, `status` being `accepted`, `duplicate` or `rejected`; every one is final, so the app drops what was answered for. The reply's `today` (below) is the day after them. `413 sync.batch_too_large` halves the batch: 200 at most in each list of a sync by itself (`attempts`, `activity`, `reviews`), and more in any one refuses the whole request.

**What counts** (the backend, 2026-12-04): every learning page, while it is the one in front with the app on the screen (`LearningTimed`, in the router). A page that covers it stops its clock; a sheet over it doesn't; the app leaving the screen does. **Idle time doesn't count:** 60 seconds with no touch stop the count there, unless a video or a sound is playing or the learner's voice is being recorded; the next touch starts it again. So a paused video with no touch stops counting after a minute. The app knows a video, a clip or the microphone is on by the hold each takes on the app's sounds (`SoundPlayer.held`). Typing on the phone's keyboard isn't a touch on the page: an answer typed for more than a minute without touching the page would stop the count, which no question's length reaches. By page:

| Page | `kind` |
|---|---|
| A lesson's content and questions: the grammar video, the reader (text, video), the vocabulary cards, the exercises, a shadowing question, a kids' lesson | `lesson` |
| «كرّر بعدي» after a reader | `shadowing` |
| A review of the word bank | `word_review` |
| A session of «مفاهيم للتقوية» | `mistake_bank` |
| A unit's test | `unit_test` |
| The placement test's questions | `placement` |

A stretch is said as its page starts to leave, kept on the phone, and sent at once or when the connection is back; signing out sends what waits first. Not counted: the lesson's end, the lists («تدرّب», the concepts' list, «كلماتي») and a child's «العب بكلماتي» (not on the server). A conversation with the AI will be a lesson of `type: conversation`, its time `kind: lesson`, once it is built.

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
| `streak.lastEvent` | `{type, localDate, count, brokenLength}`, `type` being `freeze_used` or `broken`: home's one-time card, known by its `type` and `localDate` (the app's id for it is `type:localDate`), remembered on the phone once shown and never shown again. A streak broken says `brokenLength`, the streak lost (`current` is then 0). A freeze used says the streak kept, which is `current`: `count` is the frozen days in a row, not its length, and isn't read. Another `type` is skipped. It comes the day after a whole day with the goal unmet, following a streak of a day or more, and goes once a goal is met after it. Not seen on the dev server, where every guest's is null: read from the backend's answers |
| `lastActiveOn` | Coming (the backend, 2026-12-04): the last day **before today** with learning time or points, or null. «رجعت بعد غياب» is three days or more between it and `today.localDate` (S §6.1), read when it is there |

Home asks for it with its other calls, and shows without it when it fails (the frame with no ring). Before it asks, it sends the time and the review answers still on the phone, so a lesson just left is counted. The same `today` comes in every sync reply, in a word-bank review's and in a unit test's result; the app reads none of those (question 5).

**The profile** (`GET /api/v1/app/me/profile`, [me.md](me.md)) carries the same `week`, `points` and `streak` (`test/fixtures/api/app_me_profile_week.json`, `app_me_profile_streak.json`), which «أنا» shows as its week's card, its points and its streak with the freezes.

**The streak** came on 2026-12-04, in the summary, the profile, and every reply that can move it (`POST /app/sync`, a word-bank review's, a unit test's result). The app reads the summary's and the profile's; the replies' aren't read (question 5), as home asks the summary again whenever it returns.

## Points (XP)

The server gives them: `xp` on each answer's result and on a completed lesson in the sync reply, on a unit test's result, `today.xp`, each day's `xp`, and `points {total, week}`. `system/config` has their values (`xpValues`: a first-try right answer 2, a later one 1, a lesson done 5, a shadowing sentence 1, a word review 1, a concept mastered 5, a conversation 10).

**A lesson's end** shows the points of its run (the backend, 2026-12-04; `test/fixtures/api/app_sync_points_first.json`, `app_sync_points_again.json`): the sum of `attempts[].xp` of the run's answers (2 right at the first try, 1 after a mistake or a hint, 0 wrong) and `lessons[].xp`, which is the completion's alone (5) and comes only in the batch that completed the lesson for the first time. Done again under a new `runId`, the answers earn again and the completion doesn't: tried, 11 the first time and 6 the second. The app adds them up as each reply comes, kept on the phone with the run so closing the app loses none, and the end shows the sum. «أنا» reads the profile's `points`.

## `system/config`'s goals

`dailyGoalOptions[{minutes, labelAr, isDefault}]`, `streakGoalOptions[{days, labelAr, isDefault}]`, `kidsDailyGoalMinutes`, `xpValues`, `supportEmail`, `deleteAccountUrl` (`test/fixtures/api/app_system_config_goals.json`). The first two are read ([settings.md](settings.md)); `labelEn` is coming beside `labelAr`, and is read when there.

**A child's goal** is `kidsDailyGoalMinutes` (5 or 7, the panel's), with no choice in onboarding (1.08) or the settings (12.04): the settings show no goal row for a child's track. Onboarding must still send a `dailyGoalMinutes`, so a child's goes as the goals' default, which the server doesn't use for their day.

## Questions for the backend team

All answered (2026-12-04), above: what counts and idle time, the AI's conversation, `endedAt`'s day, the batch's size, a lesson's points, a child's goal, `labelEn`, the streak and its event, `lastActiveOn`.

Still open: `today` and `streak` come in each reply, and the backend says the flame can follow them with no second call; the app asks the summary again as home returns instead.
