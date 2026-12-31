# Home: the «تعلّم» tab

Status: **live in part.** The server has no call for home. In its place the app reads five live ones (docs/api/openapi.json) and puts them in the shape below, which the mock still serves whole (`assets/mock/home/`: the general track, Emar, and a child's with `env/mock_kids.json`, with the design's frames as scenarios on the dev page): the account (`GET /api/v1/app/me`), the joined tracks (`GET /api/v1/app/enrollments`), the active track's map (`GET /api/v1/app/enrollments/{trackId}/map`), today with its week (`GET /api/v1/app/progress/summary`, [progress.md](progress.md)) and what is due for review (`GET /api/v1/app/review/today`). Real answers: `test/fixtures/api/app_map_*.json`, `app_enrollments_one.json`, `app_me_guest.json` and `app_review_today*.json`. So against it home draws its ring with today's minutes, the flame with the streak, its one-time cards (a freeze used, the streak broken), and the review box and «تدرّب»'s badge. `welcomeBack` is the app's own to work out, from the summary's `lastActiveOn` ([progress.md](progress.md)).
Requirements: student doc §6.1 (home), §6.2 (units), §3.1–§3.2 (tracks), §5.3 (email reminder), §12.3 (level check), §13.5 (kids), §14 (Emar), §15 (streak, freezes), §21 (offline). Design `Home Archipelago`.

## What the server has (live)

### `GET /api/v1/app/enrollments/{trackId}/map`

The track's level as the learner has it: its units, their lessons, and what is open. Needs a session; a track not joined is `404 enrollment.not_found`. It carries a weak `ETag`, the same in both languages, and `If-None-Match` answers `304` with no body when nothing changed (tried, 2026-12-16): the app asks with the one it kept, and an answer changes it (a sync did). How the app keeps them is in [README.md](README.md#asking-again-with-an-etag).

```json
{ "trackId": "…", "levelLabel": "level", "unlockMode": "sequential", "kidsMode": false,
  "features": { "aiConversation": false, "comments": false, "leaderboard": false, "errorBankUi": false },
  "level": { "id": "…", "nameAr": "A1 المبتدئ", "nameEn": "A1 Beginner", "cefrCode": "a1", "gradeNumber": null, "taglineAr": null },
  "nextLessonId": "…", "unitCount": 2,
  "units": [ { "id": "…", "titleAr": "التعريف بالنفس", "titleEn": "About me", "coverUrl": "https://…webp",
      "objectives": [{ "ar": "…", "en": "…" }], "concepts": [{ "nameAr": "…", "nameEn": "…" }], "bookPages": null,
      "lessonCount": 2, "minutes": 15, "state": "unlocked", "test": null,
      "lessons": [ { "id": "…", "versionId": "…", "versionNo": 1, "type": "grammar_video", "titleAr": "…", "titleEn": "…",
          "minutes": 8, "bookPages": null, "state": "completed", "best": { "firstTryCorrect": 6, "questionCount": 6 } } ] } ] }
```

`unlockMode` is `sequential` or `all_open`; a unit's `state` is `locked`, `unlocked` or `completed`; a lesson's is `locked`, `available`, `in_progress` or `completed`.

### How home is put together

One read of the tracks, then the account, the active track's map, the progress summary and the day's review together (`server_home.dart`):

| From | In the app's shape |
|---|---|
| `GET /app/me`: `displayName`, `emailVerified`, `accountType`, `authMethods` | `learner.name`, `emailVerified`, `signIn`: `guest` for a guest account (its `authMethods` is empty), else `email` with `password` among `authMethods`, then `google`, then `apple`, then `telegram`, then `email_code` |
| `GET /app/me/profile`: `lessonsDone` | `learner.lessonsDone`: every lesson finished, in every level and track (the backend, 2026-12-04). If that call fails, this level's completed lessons from the map stand in |
| `GET /app/enrollments` `items[]` | `enrollments[]`: the track's id stands for the enrollment's too, as the server names an enrollment by its track; `track.nameAr`, the level's names, `unitNo`, `unitCount`, `isActive`. The active one's cover is its unit's, the others' their track's |
| An enrollment's `track.onboardingAudience` | `audience`: `adult`, `child` or `school_student`. An enrollment without it is read from its `child`, its track's `kidsMode` and `levelLabel` |
| `unlockMode` | `enrollment.ordered`: false for `all_open` |
| `level`, `nextLevel` | `level.id`; `label` is its CEFR code (`A1`, `Pre-A1`), or its name when it has none; `name` is `nameAr` without that code in front; `cefr`. `level.completed` once every unit is `completed`. `level.next` is `nextLevel`, the first level published after this one, named the same way; none after the last |
| `units[].state` | `completed` is `done`; `unlocked` is `current` for the unit that holds `nextLessonId` (else the first unlocked one) and `open` for any other; `locked` is `locked`, named after the unit before it in a track that opens in order |
| `units[].lessons[]` | Every unit's `lessons[]` (ADR 34; in a child's track the current unit's alone), and a locked unit's `preview`: `type` as the app's `kind`, `titleAr`, `minutes`, `bookPages.from` as `page`, `done` for `state: completed`. Where a lesson stopped is the phone's own |
| `units[].test` | The unit's last stone, a `unitReview` done once `passed`, which opens the test; home's counts and preview leave it out ([unit-tests.md](unit-tests.md)) |
| `levelCheck` | `cards.levelSuggestion`, as the server sends it: «انتقل / ابقَ» ([unit-tests.md](unit-tests.md)) |
| `GET /app/placement?trackId=`, asked only while the enrollment's `placementPending` | `cards.placement.estimatedMinutes`, from `test.estimatedSeconds` without and with the deciding stage; home shows without the card if that call fails |
| `GET /app/progress/summary` | `week`: its days' whole minutes and frozen days, today among them, against the goal; `streak`, and `events` from its `lastEvent`; a child's `stars` from `points.total` ([progress.md](progress.md)). Home shows the frame with no ring and no flame if that call fails. Not asked when a reply (a sync's, a word review's, a unit test's result) has said `today` and `streak` since home last showed them: the last summary is moved on to them |
| `GET /app/review/today` | `review`, below; home shows without it if that call fails |

With no track joined there is no home to draw: the account is led through onboarding's steps, and given its answers (ADR 23).

### `GET /api/v1/app/review/today`

The backend's note B-35 (2026-11-28), tried on the dev server (2026-12-01) with four guests: `test/fixtures/api/app_review_today.json` (4 words and 2 concepts), `app_review_today_concepts.json` (concepts alone) and `app_review_today_none.json` (a child's, nothing). Any session, a guest's too; no `ETag`; `401` without a token.

```json
{ "today": "2026-12-01", "words": { "due": 4 }, "concepts": { "due": 2 }, "total": 6, "minutes": 3 }
```

`words.due` is the word bank's `counts.dueToday` (the same that day, tried), `concepts.due` the mistake bank's, `total` their sum, and `minutes` the server's: 15 seconds a word and 40 a concept, rounded up. The app writes the line itself, with Arabic's plurals: «راجع اليوم · 4 كلمات، نحو دقيقة».

**What the app shows:** the words and the concepts due, «4 كلمات و2 مفاهيم، نحو 3 دقائق», and their sum on «تدرّب»'s badge. Nothing due is no box and no badge. A child has no box (the map's `kidsMode`). The box and the badge follow the review alone, whatever the week and the streak. «راجع» opens a review of the word bank, built on the phone from the bank it asks for first (`GET /app/word-bank`; the one kept serves after two seconds, or with no connection), with no call of its own; with concepts alone due it opens their list ([concepts.md](concepts.md)). `ASSUMPTION(design)`: the backend's note has «راجع» open «تدرّب» itself.

**When:** with home, so as home opens, when the app comes back, at a new day and back from a page over it. Everything still on the phone is sent first (learning time, the word bank's and the mistake bank's answers, the lessons' answers), so what was just done is counted. Offline, the home last kept shows its review.

**A child's stars** (B-36) come from `lessons[].best`, the lesson's best run (`firstTryCorrect` of `questionCount`, the questions this version showed; a spoken one skipped is in neither), counted in halves with whole numbers as the server does: a finished lesson earns `max(2, (20 × firstTryCorrect + questionCount) ~/ (2 × questionCount))`, one to five stars (7 of 10 is three and a half, 1 of 4 one and a half); one not finished earns none. A unit's are its lessons' halves added up over the lessons on its map, the test not among them, whole halves (`KidStars`, `core/progress/kid_stars.dart`). They show on the kids' map and unit screen only, as `starHalves`, a half drawn as the star's start half (STATUS D-164). The map shows the server's best after a sync; the lesson's end shows the run just played, graded on the phone ([lessons.md](lessons.md)). A `completed` lesson always has a `best` of at least one question (question 6); the app's fallbacks, five stars for `questionCount: 0` and one for no `best`, never run.

**A child's map speaks and shows pictures** (N-32): `units[].nameAudioUrl` is the unit's name said by the guide (home's banner, which has no speaker without one, and the unit screen's), `units[].lessons[].pictureUrl` a lesson's picture (its stone, its card on the unit screen, and «درسك التالي», which is `nextLessonId`'s). Both are public addresses or null, read in kids' tracks only (`kidsMode`), though the server sends them for every track; a lesson with none shows its kind's icon (`ASSUMPTION(design)` for its size, STATUS D-165). Lessons' names have no recording, and a unit no picture but its cover. Read from the dev server's kids' track (`app_map_kids.json`).

`features.aiConversation` marks the level's conversation lessons ✦, unless the panel's own switch is off (`system/config`'s `aiEnabled.conversation`, [settings.md](settings.md)) ([talk.md](talk.md)). `features.explain` and `features.speakAnswer` (N-42) turn «اشرح لي» and the judging of spoken answers off for the map's lessons, beside the panel's own switches (`LevelFeatures`): each map read, home's or a unit's, tells the lessons, and one no map named keeps the panel's word. Not used yet: the other `features`, `lessons[].versionId`, `taglineAr`, and the English names of the level and the lessons (STATUS D-124).

### A unit's screen

**The track's other levels** (ADR 36, D-194): the map is of the learner's current level alone. The app keeps each level's last map on the phone (`LevelMaps`) and shows it over today's, everything in it open: the server opens and counts a lesson of an earlier level (its `LessonContentService` and `ProgressRecorder`, read 2026-12-30). A unit of such a level is read from the kept map too. Asked of the backend, names open:

- the track's levels in order in the map, each with its id, names, `cefrCode` and whether it is behind, current or locked;
- the map of an earlier level by its id, the learner's progress in it included, also for one who started after it.

The server has no call for one unit either: its screen is read from the same map (`unitFromMap`), in the shape of `GET /units/{id}` in [lessons.md](lessons.md). Its number is its place in the level; `objectives` are «ستتعلّم أن…» and `concepts` «قواعد الوحدة», in Arabic; the unit that locks it and the next one are its neighbours. The app remembers which track held the last unit, and asks for the active one again when a unit isn't there.

## The app's own shape: `GET /api/v1/app/home` (mock mode)

One call draws the tab for the **active** enrollment: the learner, the level's units in order, the current unit's lessons, today against the goal, what is due for review, and the cards and one-time notices to show. Needs a session (guest or member). The phone keeps the last response and shows it at once, then refreshes (S §6.1, §21).

A part the server leaves out isn't shown, as in [me.md](me.md): no `week` gives the v0.1 frame (no ring, minutes or page search); no `streak` gives no flame; no `review` gives no box and no badge.

### Response `200`

```json
{
  "statusCode": 200,
  "message": "Data retrieved successfully",
  "data": {
    "learner": {
      "name": "Learner",
      "lessonsDone": 14,
      "welcomeBack": false,
      "emailVerified": false,
      "signIn": "email",
      "stars": null,
      "greetingAudio": null
    },
    "enrollment": {
      "id": "enr_general",
      "trackId": "trk_general",
      "title": "الإنجليزية العامة",
      "audience": "self",
      "kidsMode": false,
      "ordered": true,
      "levelLabel": "level"
    },
    "enrollments": [
      { "enrollmentId": "enr_general", "trackId": "trk_general", "title": "الإنجليزية العامة", "audience": "self", "levelId": "lvl_gen_a2", "levelLabel": "A2", "levelName": "ما قبل المتوسط", "unit": 3, "units": 8, "unitCover": "https://…/farm.webp", "active": true }
    ],
    "level": {
      "id": "lvl_gen_a2",
      "label": "A2",
      "name": "ما قبل المتوسط",
      "cefr": "a2",
      "completed": false,
      "next": { "id": "lvl_gen_b1", "label": "B1", "name": "المتوسط", "cefr": "b1" }
    },
    "units": [
      { "id": "unit_gen_a2_02", "number": 2, "title": { "ar": "عائلتي", "en": "My family" }, "cover": "https://…/home.webp", "status": "done" },
      {
        "id": "unit_gen_a2_03", "number": 3, "title": { "ar": "يوم في المزرعة", "en": "A day on the farm" }, "cover": "https://…/farm.webp", "status": "current",
        "lessons": [
          { "id": "les_voc", "kind": "vocabulary", "title": "كلمات المزرعة", "minutes": 5, "done": true },
          { "id": "les_it", "kind": "interactiveText", "title": "يوم في حياة سارة", "minutes": 7, "done": false, "resume": { "question": 3, "questions": 6, "share": 0.5 } },
          { "id": "les_chat_box", "kind": "conversation", "title": "الصندوق القابل للكسر", "minutes": 5, "done": false, "ai": true, "scenarioId": "sc_fragile_box" },
          { "id": "les_mock", "kind": "unitReview", "title": "مراجعة الوحدة", "minutes": 10, "done": false, "levelCheck": false }
        ]
      },
      {
        "id": "unit_gen_a2_04", "number": 4, "title": { "ar": "في السوق", "en": "At the market" }, "cover": "https://…/market.webp", "status": "locked",
        "lockedBy": { "id": "unit_gen_a2_03", "number": 3 },
        "preview": {
          "goal": "تسأل عن الأسعار وتشتري ما تحتاجه",
          "lessons": [{ "kind": "vocabulary", "title": "كلمات السوق", "minutes": 5 }]
        }
      }
    ],
    "week": {
      "goalMinutes": 10,
      "today": 3,
      "days": [{ "date": "2026-10-31", "minutes": 14 }, { "date": "2026-11-01", "frozen": true }, { "date": "2026-11-03", "minutes": 7 }, { "date": "2026-11-04" }]
    },
    "streak": { "current": 7, "longest": 12, "freezes": 2, "maxFreezes": 3, "freezesPerWeek": 1, "nextFreezeWeekday": 6 },
    "review": { "wordsDue": 12, "conceptsDue": 3, "minutes": 5 },
    "cards": { "levelCheck": null, "placement": null },
    "events": []
  },
  "error": null,
  "traceId": "…"
}
```

Other frames, as deltas:
- **First day:** `learner.lessonsDone: 0`; unit 1 `current` with every lesson `done: false`, its last lesson `"levelCheck": true` («فحص المستوى»); today's minutes 0; `streak.current` 0; no `review`.
- **Back after a while:** `learner.welcomeBack: true`; `streak.current: 0`; `review` present (the review becomes the path's first station).
- **Level completed:** every unit `done`, none `current`; `level.completed: true`.
- **Cards:** `cards.levelCheck: { "lessonId": "les_mock" }`; `cards.placement: { "estimatedMinutes": { "min": 12, "max": 15 } }`.
- **One-time notices:** `events: [{ "id": "ev_frz_20261102", "kind": "freezeUsed", "on": "2026-11-02", "streak": 7, "freezesLeft": 1 }]` or `[{ "id": "ev_brk_20261103", "kind": "streakBroken", "on": "2026-11-03", "streak": 7 }]`.
- **Emar:** `enrollment { "audience": "schoolStudent", "ordered": false, "levelLabel": "grade" }`, `level { "label": "الصف 7", "name": "الصف السابع", "cefr": null, "next": { "label": "الصف 8", "name": "الصف الثامن" } }`; units after the current one `open` (no `lockedBy`/`preview`), each with `"bookPages": { "from": 30, "to": 41 }`; lessons with `page`.
- **Kids:** `enrollment { "audience": "child", "kidsMode": true }`, `level { "label": "Starter 2", "name": "المواضيع" }`, `learner.stars: 14`; units with both titles, `starHalves` (0–10) and `titleAudio`; lessons with an English `title`, `image`, `audio`, `starHalves`; no `review`, `cards` or `events`.

### Fields

| Field | Meaning |
|---|---|
| `learner.name` | The greeting uses its first word: «مساء الخير، أحمد» |
| `learner.lessonsDone` | `0` is the first day; from `1` the email reminder may show |
| `learner.welcomeBack` | No activity for three days or more, by the learner's day (the server decides) |
| `learner.emailVerified`, `signIn` | `email`, `google`, `apple`, `telegram`, `email_code` or `guest` (new here). The reminder itself comes from the account's state on the phone |
| `learner.stars` | Kids: the stars earned in all |
| `learner.greetingAudio` | Kids: what «استمع» in the header plays; null plays nothing |
| `enrollment.id`, `trackId`, `title` | The active track: the capsule, the switch strip. Before a first home has come, the capsule reads the profile's active track ([me.md](me.md)) |
| `enrollment.audience` | `self`, `child`, `schoolStudent`: the sea's family |
| `enrollment.kidsMode` | The kids' layout |
| `enrollment.ordered` | `false`: nothing locked, «الدرس المقترح», open islands (Emar) |
| `enrollment.levelLabel` | `level`, `grade` or `book`: «المستوى التالي: B1» or «الصف التالي: الصف 8»; unknown reads as `level` |
| `enrollments[]` | Every joined track, exactly as `tracks[]` in [me.md](me.md) |
| `level.id`, `label`, `name` | «A2، ما قبل المتوسط»; a grade shows its `name` |
| `level.cefr` | `preA1` … `c1` or null: the level's sea; unknown reads as null (the general sea) |
| `level.completed` | The path's gate opens («أكملت مستوى A2», «انتقل إلى B1»), and home opens at it until the next level starts; a child's horizon and card |
| `level.next` | `{id, label, name, cefr}` or null at the track's last level (the path ends at a flag). «انتقل إلى B1» sends `PUT /api/v1/app/enrollments/{trackId}/level {levelId}` ([me.md](me.md)) |
| `units[]` | Every unit of the level, in order |
| `units[].title` | `{ar, en}`; `en` shows beside `ar` for kids only. A plain string is read as the Arabic title |
| `units[].cover` | The island's medal (a circle cut from the cover) |
| `units[].status` | `done`, `current`, `open` or `locked`; unknown reads as `locked`. A `current` unit whose lessons can't be read shows as `open` |
| `units[].bookPages` | `{from, to}`: Emar's sub-line, banner and page search |
| `units[].starHalves` | Kids: the unit's stars in halves, 0–10 (7 is three and a half): its lessons' over all of them |
| `units[].titleAudio` | Kids: the guide says the unit's name; none, no speaker. Against the server, the map's `nameAudioUrl` |
| `units[].lockedBy` | `{id, number}`: «تُفتح بعد الوحدة 3» |
| `units[].preview` | Locked units only: `{goal, lessons[{kind, title, minutes}]}` for the preview sheet, without fetching the unit |
| `units[].lessons[]` | Every unit's lessons, as in [lessons.md](lessons.md) `GET /units/{id}`; a child's home needs only the current unit's |
| `…lessons[].ai` | An AI conversation: ✦ and «محادثة ذكية» |
| `…lessons[].levelCheck` | The unit review is the level check (S §12.3): a gate instead of the lighthouse |
| `…lessons[].resume` | `{question, questions, share}`: «تابع من حيث توقفت», «السؤال 3 من 6»; `questions` is new to the lesson's `resume` |
| `week` | As in [me.md](me.md): the Saturday-to-Friday week, today's minutes (`days[today].minutes`), the goal, the day start. Once the learner's day passes `today`'s date, the phone moves «today» to the day of that date when it is in the week, or to none (no minutes) when it isn't, until the next answer |
| `streak` | As in [me.md](me.md), plus `freezesPerWeek` (0–3, from the panel): «يُضاف واحد كل أسبوع»; 0 hides the line, and a missing one reads as 1 (docs/STATUS.md D-096) |
| `review.wordsDue`, `conceptsDue`, `minutes` | «راجع اليوم: 12 كلمة و3 مفاهيم، نحو 5 دقائق» and «تدرّب»'s badge on home; `conceptsDue` absent while the mistakes' bank is off. Against the server this is made from `GET /app/review/today` (above), whose words due are the word bank's and concepts the mistake bank's; the two mocks disagree (docs/STATUS.md D-103) |
| `cards.levelCheck` | `{lessonId}` while the level check is available and not taken: «ابدأ الفحص» opens that lesson |
| `cards.placement` | `{estimatedMinutes {min, max}}` while the placement test is put off: «اختبر مستواك» |
| `events[]` | `{id, kind, on, streak, freezesLeft?}`, `kind` `freezeUsed` or `streakBroken`; unknown kinds are skipped. Shown once, then remembered on the phone (the last 20 ids) |

Not in the payload on purpose: the lesson's content (`GET /lessons/{id}`, preloaded for «تابع»), the full unit (`GET /units/{id}` when an island opens), the word bank, the effective settings (`GET /settings`).

### What the app decides itself

The greeting's hours («صباح الخير» until 12:00) are an app rule (docs/STATUS.md D-096). The streak is at risk from `system/config`'s `notifications.streakRisk.hoursBefore` before the day ends, read with the conversations' switch, as the phone's warning rings then ([notifications.md](notifications.md)); while it can't be read, from 18:00. The learner's day starts at midnight on their clock, for the streak, the days learned and the opening's once-a-day: the server has no setting for it (the backend's answers of 2026-11-23, §3); a `week.dayStart` the mock sends is still read. The one-card-at-a-time priority (a one-time notice, the level done, the email, the level check, the deferred test) is the design's, applied by `HomeRules.notices`.

### The next level

On a track that isn't chosen by grade the server moves the learner to the next published level by itself once the last unit is done, says so in the sync's reply (`levels: [{trackId, fromLevelId, toLevelId}]`), and refuses the change (`PUT …/level` answers `422 enrollment.grade_change_not_allowed`); with the next level not published yet, the learner stays at the one completed and moves on the first `GET /app/enrollments` after it is. On a grade track (Emar) the learner doesn't move alone: «الصف الثامن» sends `PUT /api/v1/app/enrollments/{trackId}/level` with `nextLevel.id`. So «ابدأ B1» sends the change, and when the server refuses it that way only asks for home again.

**«أكملت المستوى»** (N-14, the designer's batch 2, row 12) opens over home after a return that finished a level, once its islands have shown the unit done. Home tells it from the map before and after (`HomeRules.levelEnd`), not from the sync's `levels`, which the lessons' side keeps to itself:

| Before → after the return | The screen |
|---|---|
| The next level now (`nextLevel.id` of before), on a track not chosen by grade, from a level with only its last unit left | «أكملت A1! أنت الآن في A2», «ابدأ A2» back to home |
| The same level, `completed` now, nothing after it | «أكملت A1، والمستوى التالي قريبًا», «عُد إلى الخريطة» (`ASSUMPTION(api)`: the map doesn't tell a level not published yet from a track's last) |
| The same level, `completed` now, with a next one, not by grade | As the first: the server's move hasn't reached the map yet |
| A grade, `completed` now | «أكملت الصف السابع», «انتقل إلى الصف الثامن» (the `PUT …/level` above) and «ابقَ في الصف السابع»; at the last grade, «عُد إلى الخريطة» alone |

A level that was already `completed` before was celebrated then, and a change of grade is the learner's own: neither opens it. The home card «أكملت مستوى A2» stays as it was.

Back from a lesson, the app waits 2 s for this endpoint before celebrating what the phone knows (a completion still on its way counts); an answer that comes later is shown without a celebration.

### Errors

The common errors (`README.md`). Offline, the phone shows what it kept with «لا يوجد اتصال. الدروس المحمّلة تعمل.».

## Switching track

`PUT /api/v1/app/enrollments/{trackId}/active` ([me.md](me.md)), then home again: the tracks, and the new active one's map.

## Questions for the backend team

1. Answered (2026-12-04): today, the week, the streak with its freezes and the one-time notices are all in `GET /app/progress/summary` ([progress.md](progress.md)); the day's review in its own call (B-35).
2. Answered (2026-12-04): `lessonsDone` in `GET /app/me/profile` is every lesson finished, in every level and track.
3. Answered (2026-12-18): yes, `GET /api/v1/app/lessons/{lessonId}/resume` gives `{run, position, watch}` on any phone, which the lessons read ([lessons.md](lessons.md)). Was: a lesson `in_progress`: is where it stopped kept, for another phone?
4. Answered (B-33b, 2026-11-24): a unit's `test` is its unit test's state ([unit-tests.md](unit-tests.md)).
5. Answered (2026-12-04), none of it in the map now: `welcomeBack` has no field and is the app's to work out; a conversation is a lesson of `type: conversation` among the unit's ([talk.md](talk.md)); a child's stars for a lesson are its `best` in the map (`firstTryCorrect` of `questionCount`) and their total `points.total`; a unit's spoken name (14.20) and a lesson's picture (14.17) came later as `nameAudioUrl` and `pictureUrl` (N-32, above).
6. Answered (2026-12-18): neither comes. The server's database holds a `completed` lesson always with a `best` of at least one question, and no lesson is published with none; a run with every first try missed is 0 of N, one star. The app's five for no question and one for no `best` stay as fallbacks that never run (above). Was: how many stars for `best.questionCount` 0, or a `completed` lesson with `best` null?
