# Notifications

Status: **the phone's address is live** (`PUT` and `DELETE` below, in `docs/api/openapi.json`); **the dev server sends** since 2026-12-22 (`push-check` passed, `pushAvailable: true`, `teacherReply.enabled: true`); not yet seen reaching a phone (STATUS D-115). The server drops a phone's token only when FCM answers `UNREGISTERED`, never on a bare `404`, which means a wrong project or address. The app receives notifications through Firebase Cloud Messaging (ADR 21): Firebase project `engleazia`, the same Google Cloud project as Google sign-in.

## `PUT` and `DELETE /api/v1/app/devices/{deviceId}/push-token`

Where this account's notifications go on this phone. `deviceId` is the id the server gave the phone with its session (`TokenResponse.deviceId`).

```json
{ "fcmToken": "<FCM registration token>" }
```

Answer: `200` with `DevicePushDto { deviceId, platform, pushAvailable }` (`test/fixtures/api/app_push_token.json`), which the app doesn't read: `pushAvailable` says whether the server sends at all.

- **Sent** once an account is on the phone and the phone allows notifications, and again when the token changes or another account signs in. A failure is tried again on the next open, on coming back to the app, at a sign-in or an allowance.
- **Taken back** (`DELETE`) when the phone was told and no longer allows notifications.
- Signing out needs no call: the server stops with the device's session (the backend, 2026-12-04).
- The token is an FCM **registration token**, which FCM's HTTP v1 API sends to (`message.token`), 1 to 512 characters.

| Refusal | The app |
|---|---|
| `409 content.duplicate` | Another account saved the same token at that moment: sent once more |
| `404 device.not_found`, `422 device.push_not_supported` | Logged; tried again as any failure |

Which kinds the server sends is the account's, not the phone's: `notifications` of `PUT /api/v1/app/me/learning` ([me.md](me.md)).

## What the server sends

An FCM message with a `notification` (title and body, shown by the phone while the app is closed or in the background) and `data`:

| `data.type` | Other `data` | When (S §20) | The app's tap |
|---|---|---|---|
| `teacher_reply` | `questionId`, `lessonId` | A teacher answered the learner's question | The lesson's grammar page with its questions open; without `lessonId`, home |
| `report_fixed` | `lessonId`, left out (not null) when the question was a review's | A question the learner reported was fixed | The lesson's exercises; without `lessonId`, the mistake bank |

- The title and body are the panel's words (S §20) in the learner's language. **They never quote the question or the reply** (design "Notifications" 01): not on the lock screen, not in the app. The app has its own words per kind when a message has none.
- The `data` is final (the backend, 2026-12-16). Each kind collapses: a teacher's replies by question, a fix by the question reported, not by report. On Android each goes on the channel named as its `type`, which the app makes on opening.
- A `type` the app doesn't know is shown by the phone and opens the app, nothing more.
- The server sends these two only, and keeps `quietHours` for them itself (the backend, 2026-12-15).
- Android: a `notification` message is shown by the phone when the app isn't open, with the app's icon. While the app is open, the app shows its own banner instead (iOS too: the app asks the phone not to show it then).

## What the phone schedules

The daily goal's reminder and the streak at risk are the app's own notifications, and the server sends neither (the backend, 2026-12-15, their contract §6.20). Built as ADR 27 says: `ReminderPlan` plans each day apart, and `ReminderScheduler` plans again on every open, when an answer says the learner's day anew, when the preferences are saved and when the language changes. A trial account has none.

| Kind | When | Words | Not when |
|---|---|---|---|
| The goal's reminder | The learner's reminder time | `system/config`'s `notifications.goalReminder` | Today's goal is reached (`quietHours` don't hold it back: the learner chose the time, the backend 2026-12-16) |
| The streak at risk | Midnight, the learner's, less `streakRisk.hoursBefore` | `streakRisk`'s own | The day's goal is reached, `streak.current` is 0, or it falls inside `quietHours` |

The places in the words: `{الدقائق}` / `{minutes}` is the day's goal (`today.goalMinutes`, a child's own in a kids' track, else the account's), `{الساعات}` / `{hours}` is `hoursBefore`, `{الأيام}` / `{days}` is `streak.current`. The requirements (S §20) send a warning that falls in quiet hours at their start instead; the backend's contract drops it, and the app follows the contract (STATUS D-151).

A tap on either opens home, then the next lesson as its bubble opens it.

## Questions for the backend team

1. Answered (2026-12-15): sending starts once a key of the project's service account is on the server; `pushAvailable` and `teacherReply.enabled` turn true then, with nothing to change in the app.
2. Send by registration token through FCM HTTP v1, with a service account of its own that can only send: `engleazia-push@engleazia.iam.gserviceaccount.com`, whose one role is Firebase Cloud Messaging API Admin, in place of the Admin SDK's (the backend agreed, 2026-12-17). Made 2026-12-22 in the project `engleazia`, which the app's owner's account holds, with no key; the backend's developer is a Viewer of the project and may make that account's keys, so its key is made for the server and never goes through a chat or a repository. The backend tries it with `push-check` (STATUS D-113).
3. Answered (2026-12-16): the `data` above is final, `lessonId` with every `teacher_reply`.
4. iOS needs an APNs key uploaded to the Firebase project before anything reaches an iPhone (STATUS D-113).
