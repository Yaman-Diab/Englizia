# Effective settings

Status: **not built, and won't be** (the backend, 2026-12-15): what the panel sets is in `GET /api/v1/app/system/config` (below), and what it doesn't edit (the challenge's question) stays the app's. The app asks for no settings: it reads the bundled ones (`assets/settings/effective.json`, in every build), with the goals and the streak challenges `system/config` offers in the bundled ones' place (`dailyGoalOptions`, `streakGoalOptions`: their values, Arabic names and default; `labelEn` is coming, and until then the bundled option of the same value lends its English name), and its reminder times and lesson length likewise (N-42): onboarding's goal, challenge and reminder and the settings' goal and reminder run on them, as the backend asks. The bundled `downloads` group is left out against the server, which has no call for a lesson's files: downloads are off there ([downloads.md](downloads.md)). Mock mode serves the same file. `system/config` below is live.
Requirements: server doc §17.1 (inheritance and reading), §17.7 (motivation), §17.8 (notifications), §19.2 ("the app reads the effective settings on open and caches them"; the app versions); student doc §4.2 (reminder step) and §20.

## `GET /api/v1/app/settings`

The shape the app proposed, kept as the bundled file's own: the server won't serve it.

The global settings after inheritance, as the app needs them before any track is chosen. Available without a token, since onboarding runs before sign-up. Grouped by the panel's sections; each app version reads the groups it knows and ignores the rest, so the response grows with each version (§19.2). Track, level and lesson values arrive with those resources (`docs/api/tracks.md`).

### Response `200`

```json
{
  "statusCode": 200,
  "message": "Data retrieved successfully",
  "data": {
    "motivation": {
      "dailyGoalOptions": [
        { "minutes": 5, "label": { "ar": "مريح", "en": "Easy" } },
        { "minutes": 10, "label": { "ar": "قياسي", "en": "Standard" } },
        { "minutes": 15, "label": { "ar": "جاد", "en": "Serious" } },
        { "minutes": 20, "label": { "ar": "مكثّف", "en": "Intensive" } }
      ],
      "defaultDailyGoal": 10,
      "averageLessonMinutes": 10,
      "challengeOptions": [
        { "days": 7, "label": { "ar": "جيد", "en": "Good" } },
        { "days": 14, "label": { "ar": "رائع", "en": "Great" } },
        { "days": 30, "label": { "ar": "مذهل", "en": "Amazing" } },
        { "days": 40, "label": { "ar": "مثالي", "en": "Perfect" } }
      ],
      "defaultChallenge": 7,
      "challengeQuestion": { "ar": "من يحدد هدفًا يستمر أكثر. كم يومًا تتحدى نفسك؟", "en": "People who set a goal stick with it longer. How many days will you challenge yourself?" }
    },
    "notifications": {
      "reminderTimes": [
        { "slot": "morning", "time": "08:00" },
        { "slot": "noon", "time": "13:00" },
        { "slot": "evening", "time": "20:00" }
      ],
      "defaultReminderSlot": "evening",
      "dailyReminder": {
        "enabled": true,
        "title": { "ar": "حان وقت درسك اليومي", "en": "Time for your daily lesson" },
        "body": { "ar": "{minutes} دقائق فقط وتحافظ على أيامك المتتالية", "en": "Just {minutes} minutes keeps your streak going" }
      }
    }
  },
  "error": null,
  "traceId": "0HN7…"
}
```

| Field | Type | Meaning | Used by the app today |
|---|---|---|---|
| `motivation.dailyGoalOptions[]` | `{minutes, label}`, four of them | The goal choices and the panel's word for each (§17.7: «مريح», «قياسي», «جاد», «مكثّف»); the app sorts them by minutes | yes (the goal step) |
| `motivation.defaultDailyGoal` | int (minutes) | The preselected goal; when it is not among the options the first one is used | yes |
| `motivation.averageLessonMinutes` | int (minutes), optional | How long an average lesson takes, so the goal step can say "≈ درس ونصف يوميًا" (10 minutes → one lesson). Against the server it is `system/config`'s (N-42). Without it the preview shows the weekly total only | yes |
| `motivation.challengeOptions[]` | `{days, label}`, four of them | The streak challenge lengths and the panel's word for each (§17.7); the app sorts them by days | yes (the challenge step) |
| `motivation.defaultChallenge` | int (days) | The preselected length; when it is not among the options the first one is used | yes |
| `motivation.challengeQuestion` | bilingual text | The guide's question on the challenge step, as edited in the panel (§17.7) | yes |
| `motivation.medals` | `{streakDays[], lessons[], words[], points[]}`, optional | How many of each earn a medal in «أنا»; the app sorts them, and an empty list has no medals of its kind. **The app's own** (STATUS D-180): the panel has no such setting | no: without it there are no medals |
| `notifications.reminderTimes[].slot` | `morning` \| `noon` \| `evening` | Which preset this is; the app names and draws it | yes |
| `notifications.reminderTimes[].time` | `"HH:mm"` (or `"HH:mm:ss"`), 24-hour, phone time | The preset's time (§17.8). Against the server the three and the default are `system/config`'s `reminderTimes` | yes |
| `notifications.defaultReminderSlot` | slot | The preselected time (§17.8: evening) | yes |
| `notifications.dailyReminder.enabled` | bool | Whether the daily reminder is on | not yet |
| `notifications.dailyReminder.title` / `.body` | bilingual text | The reminder's text as edited in the panel; `{minutes}` is the learner's daily goal | yes (the preview). Against the server it is `system/config`'s `notifications.goalReminder` (below) |
The app's versions are not here: they come from `GET /api/v1/app/system/config` (below).

An unknown slot, a malformed time, or a goal or challenge option without its number or label is skipped. A response without any usable time, the reminder text, any goal or challenge option, their defaults or the challenge question is rejected.

### Errors

The common errors (`docs/api/README.md`).

## `GET /api/v1/app/system/config`

All who read it go through `SystemConfig` (`core/config`): one request for them all, the answer kept on the phone for when the server can't be reached, and asked again behind the screens once it is ten minutes old (FR-A1-04). The version check and the sign-in's ways ask for it at once.

Live (docs/api/openapi.json `SystemConfigDto`), answered **without a session** and for the platform the `X-Platform` header names. Real answers: `test/fixtures/api/app_system_config.json` (before any track was published) and `app_system_config_with_tracks.json` (2026-11-28, with the templates' versions); mock: `assets/mock/settings/system_config.json`.

| Field | Meaning | Used by the app today |
|---|---|---|
| `minSupportedVersion` | An older installed version stops at the update screen, with no way past it (student doc §4.1) | yes (the splash) |
| `latestVersion` | An older one gets a reminder on home, once a day for each version (the panel's «أحدث نسخة في المتجر»; optional while `minSupportedVersion` isn't above the app's): with the update screen, the only way the app asks for an update, hidden questions included (ADR 24) | yes |
| `storeUrl` | The app's store page. Android opens Google Play's app first and this page after it; iOS opens this page only. «شارك التطبيق» shares it too | yes |
| `onboarding` | The tracks each audience of "who will learn" leads to, with their levels ([tracks.md](tracks.md)) | yes |
| `dailyGoalOptions` | The goals: `{minutes, labelAr, isDefault}` («مريح» 5, «قياسي» 10 the default, «جاد» 15, «مكثّف» 20; `test/fixtures/api/app_system_config_goals.json`) | yes: the goal step and the settings' goal |
| `averageLessonMinutes` | How long an average lesson takes (N-42) | yes, in the bundled one's place |
| `reminderTimes` | `{morning, noon, evening, default}`: three `HH:mm:ss` and the slot chosen first (N-42) | yes, in the bundled ones' place, all three or none |
| `accountDeletionDays` | How many days a deleted account can come back (7; N-42) | yes: the deletion's warning ([me.md](me.md)) |
| `contentReportsPerDay` | How many problem reports a day are taken (20; N-42) | yes: said once they are used up ([content-reports.md](content-reports.md)) |
| `streakGoalOptions` | The streak challenges: `{days, labelAr, isDefault}` (7 the default, 14, 30, 40) | yes: onboarding's challenge step; its question's text is the bundled one |
| `kidsDailyGoalMinutes` | A child's daily goal (5 or 7), which the server applies itself | not read: the server counts a child's day by it ([progress.md](progress.md)) |
| `xpValues` | What each deed earns in points | `firstTryCorrect` and `laterCorrect` are read beside a lesson, for the badge on a right answer; the rest aren't: the server gives those points itself ([progress.md](progress.md)) |
| `supportEmail` | Support's email (the backend's note B-26); null on the dev server until the panel has one | yes: the settings' «راسلنا عبر البريد» opens the phone's mail app on it, and the row is hidden with none. Anything but one address is left out |
| `deleteAccountUrl` | The web page an account is deleted from without the app (B-26); null on the dev server | not read: the app deletes an account from its own settings, and no screen links to the page |
| `supportWhatsapp` | Support's WhatsApp number; «أنا» and the settings open it, before the profile's own | yes |
| `privacyUrl`, `termsUrl` | The legal pages, opened outside the app; an `https` one only, else the app's placeholder page | yes |
| `placementTest` | What the placement test takes (`{versionNo, listenCount, questionCount, estimatedSeconds}`), before any account; `null` with none published ([placement.md](placement.md)) | yes: onboarding's "how much English" step |
| `aiEnabled` | The AI features' switches: `explain`, `grading`, `examples`, `conversation`; all false on the dev server | `explain`: «اشرح لي» ([explanations.md](explanations.md)). `grading`: spoken answers ([lessons.md](lessons.md)). `conversation`: off, no lesson on home or a unit is marked ✦, whatever the level's map says; not known, the map's word stands. Each scenario says for itself whether it is open ([talk.md](talk.md)). `examples` has no screen in the app |
| `notifications` | The notifications as the panel words them: `goalReminder {enabled, titleAr, bodyAr, titleEn, bodyEn}`, `streakRisk` (with `hoursBefore`), `teacherReply {enabled}`, `quietHours {enabled, from, to}` (`test/fixtures/api/app_system_config_ai.json`) | `goalReminder`'s texts: the reminder's preview in onboarding and the settings. The goal's place is `{الدقائق}` in the Arabic text and `{minutes}` in the English one. With `streakRisk` and `quietHours`, what the phone's reminders are scheduled from, and `streakRisk.hoursBefore` when home shows the streak at risk ([home.md](home.md)); `teacherReply` isn't read, as the server sends it ([notifications.md](notifications.md)) |
| `templateMinVersions` | Each question template's least app version; a question of one the app is too old for is left out of a lesson ([README.md](README.md), the app's version) | not read: the app's own version decides what it is sent |
| `videoWatchPercent` | The share of a lesson's video to watch before its questions | yes: read when a lesson with a video opens ([lessons.md](lessons.md)) |
| `signIn` | The ways into an account the panel has on: `{password, emailCode, google, apple, telegram, guest}` (N-33; `test/fixtures/api/app_system_config_sign_in.json`: the dev server has `emailCode`, `apple` and `telegram` off) | yes: "save progress", create an account and sign in offer only the ways on ([auth.md](auth.md)). A way left out keeps what the app offered before |
| `videoDownloadDays` | How many days a downloaded lesson opens with no connection before the server is asked again | yes ([downloads.md](downloads.md)) |
| `typoMinLetters`, `speechAcceptPercent`, `speechToText {mode: device \| cloud, cloudFallbackToDevice, deleteRecording}` | The numbers of v0.4's typed and spoken answers | `typoMinLetters` and `speechAcceptPercent`: yes, asked for beside a lesson that needs one ([lessons.md](lessons.md)). `speechToText`: yes since ADR 32 (`CloudSpeechSettings`): `mode: cloud` sends a full grown account's `repeat_sentence` and shadowing tries, and its AI conversations' sentences (`conversation.liveTranscription`, ADR 35), to the cloud, `cloudFallbackToDevice` decides what a failure does; `deleteRecording` and `cloudDailyMinutes` aren't read, as the server keeps no sound and says what is left. Before that the phone's own engine was used whatever it said. The backend's decision (2026-12-08): it stays so, `mode` is always `device` on every server, and the app builds no side for the cloud (`POST /api/v1/app/speech/transcriptions`, their note N-24) until trials on phones in Syria find the phone's engine weak; then it is built on the contract's §6.13. The app would send the recording to the server alone, never to a provider, so the provider's choice (the owner's, none yet) changes nothing in it. The limits are the panel's: `cloudDailyMinutes` (A20.10, 3 by default) and `ai_monthly_budget_usd` (A20.08, $50), whose reach answers `speech.monthly_budget` |

A version that isn't a release number (a build `+12` or a tag `-beta` is ignored) or a link that isn't `https` is left out alone, so it decides nothing. The phone keeps the three, so an open without a connection still stops a version too old to run (ADR 19).

**The server enforces the minimum itself**: every `/api/v1/app/` call carrying an `X-App-Version` below `minSupportedVersion` answers `426 app.update_required` (`test/fixtures/api/app_update_required.json`; the auth calls don't). The app shows the update screen on it, whenever it comes.

## Questions for the backend team

1. Answered (2026-12-15): no settings call; `system/config` has what the panel sets.
2. Answered by `system/config` (2026-12-14): the reminder's text has `{الدقائق}` in Arabic and `{minutes}` in English.
3. Answered (N-42): a lesson's length is `averageLessonMinutes`. The weekly total is minutes × 7.
4. Times are phone-local "HH:mm" (the learner's time zone), not UTC instants. Confirm, and how the chosen time is sent back with the account (§4.3).
5. Answered in part by the dev server's `system/config` (2026-12-03): the goals and the streak challenges are there with their Arabic names and default. Their English names came beside them (`labelEn`, seen 2026-12-06: `test/fixtures/api/app_system_config_labels_en.json`). Still asked: a lesson's length, the challenge's question and the reminder times. Until then those three come from the settings bundled with the app.
6. «شارك التطبيق» shares `storeUrl`, which is this platform's store only. Could `system/config` carry one link for both stores (a web page that sends each phone to its own)?
7. «حذف الحساب» says the account waits «عدة أيام». Could `system/config` carry the number of days before a member's account is deleted, so the learner reads it before asking (FR-A21-04, STATUS D-190)?
