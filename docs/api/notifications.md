# Notifications

Status: **the phone's address is live** (`PUT` and `DELETE` below, in `docs/api/openapi.json`); **the sending isn't**: the dev server answers `pushAvailable: false`. The app receives notifications through Firebase Cloud Messaging (ADR 21): Firebase project `engleazia`, the same Google Cloud project as Google sign-in.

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
| `daily_goal` | — | At the learner's reminder time | Home, then the next lesson as its bubble opens it |
| `streak` | — | Hours before the day ends, with a streak and the goal not reached | As `daily_goal` |

- The title and body are the panel's words (S §20) in the learner's language. **They never quote the question or the reply** (design "Notifications" 01): not on the lock screen, not in the app. The app has its own words per kind when a message has none.
- A `type` the app doesn't know is shown by the phone and opens the app, nothing more (a report fixed, until it has a screen).
- Quiet hours (S §20), the hour of the streak's warning and the words of each reminder are the server's (`system/config.notifications`, [settings.md](settings.md)): the app shows what arrives.
- Android: a `notification` message is shown by the phone when the app isn't open, with the app's icon. While the app is open, the app shows its own banner instead (iOS too: the app asks the phone not to show it then).

## Questions for the backend team

1. Answered: the endpoints above. When does the sending start on the dev server?
2. Send by registration token through FCM HTTP v1, with the project's service account (`firebase-adminsdk-fbsvc@engleazia.iam.gserviceaccount.com`, made with the Firebase project; its key is the backend's to create and keep).
3. Confirm the `data` above, `lessonId` with every `teacher_reply` especially: without it the tap can only open home, and the learner finds the reply in «أنا», under «أسئلتي للمدرس».
4. iOS needs an APNs key uploaded to the Firebase project before anything reaches an iPhone (STATUS D-113).
