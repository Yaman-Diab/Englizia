# Store data disclosures (draft)

> **Draft for legal review.** The answers to give in Google Play's *Data safety* form and Apple's *App Privacy* ("nutrition label") questionnaire, derived from the app's current behaviour. They must match the Privacy Policy exactly; a mismatch is a store-policy violation. Items marked `[confirm]` depend on a backend or owner answer. Re-fill the forms whenever the app or the backend adds an SDK, a field, or a provider.

Source of the facts: `pubspec.yaml` (SDKs), `docs/api/` (what is sent), `docs/product/student-app-requirements.md` §7.5, §13.6, §16, ADRs 10, 13, 14, 16, 22.

## Third-party SDKs in the app that touch data
| SDK | What it does | Data touched |
|---|---|---|
| `firebase_core`, `firebase_messaging` | Push notifications (FCM) | FCM registration token, installation ID |
| `google_sign_in` | Sign in with Google | Google account identifier, email, name (token sent to our server) |
| Sign in with Apple (iOS) [not built yet] | Sign in with Apple | Apple identifier, email, name |
| `speech_to_text` | The phone's own speech engine | Audio, processed by Google/Apple; not sent to us |
| `flutter_local_notifications` | The reminders, scheduled and shown on the phone | None leaves the phone |
| `permission_handler`, `package_info_plus`, `connectivity_plus`, `flutter_timezone`, `video_player`, `just_audio`, `share_plus` | Permissions, version, connectivity, time zone, playback, share sheet | Device and app version, time zone |

No analytics SDK, no advertising SDK, no crash-reporting SDK is present. `[confirm before each release]`

## Google Play — Data safety

**Data collected and/or shared:**
| Data type (Play's category) | Collected | Shared with third parties | Optional? | Purpose | Notes |
|---|---|---|---|---|---|
| Personal info → **Name** | Yes | No ¹ | Yes (nickname) | App functionality, Account management | Display name |
| Personal info → **Email address** | Yes | No ¹ | Yes (guest/trial need none) | Account management, App functionality | |
| Personal info → **User IDs** | Yes | No ¹ | No | Account management, App functionality | Account number, Google/Apple ID |
| App activity → **App interactions** | Yes | No ¹ | No | App functionality, Analytics (aggregate, de-identified) | Progress, answers, points, streaks |
| App activity → **Other user-generated content** | Yes | No ¹ | Yes | App functionality | Questions to the teacher, problem reports, AI-chat text. Reports stay after the account is deleted, with no name or email; AI-chat text goes 30 days after the chat starts |
| App info and performance → **Diagnostics** | Yes | No ¹ | No | App functionality, Security | Server logs (IP address and account identifier, kept 14 days), app version, platform |
| Device or other IDs → **Device or other IDs** | Yes | No ¹ | No | App functionality, Account management | Server-assigned device ID; FCM token |
| Audio → **Voice or sound recordings** | By default **processed on device only; not collected**. When the panel turns on cloud speech to text (STATUS D-188): **collected, processed ephemerally** (Google's "processed ephemerally" box; Apple: Audio Data, App Functionality, not linked to tracking), adults with their consent only | No ¹ (the provider processes it for us) | Yes (consent screen, withdrawable) | App functionality | Converted to text by the OS engine; with cloud speech to text, a repeat or shadowing try's recording, and a conversation's sentence while it is said, go to our server and the provider and aren't stored. For conversation and "Speak and answer" the **text** is sent (declared under user-generated content) |
| Location, Contacts, Photos/Videos, Files, Health, Financial, Messages (SMS/email) | **No** | — | — | — | `[confirm]` |

¹ Declare "No" for sharing when the recipient is a **service provider processing on our behalf** (hosting, FCM, the AI provider, the email provider) under Play's definition. The lawyer to confirm that each such provider's contract qualifies; otherwise answer "Yes".

**Security practices:** data is **encrypted in transit** (HTTPS) · users **can request deletion** (in app and at the web URL) · **independent security review:** no `[confirm]`.

**Data deletion:** in-app path and `https://engleazia.com/delete-account` (a Play requirement).

**Families / Designed for Children:** the children's track makes the app subject to Google Play's Families Policy. Declare target age groups accurately (children's track 5–9, plus adults and school students). Children's mode has no ads, no AI, no analytics SDK, and no data beyond the child's nickname and age. `[counsel to confirm the audience declaration]`

## Apple — App Privacy ("nutrition label")

**Data used to track you:** **None.**

**Data linked to you** (collected, linked to identity):
| Apple category → type | Purposes |
|---|---|
| Contact Info → Name; Email Address | App Functionality |
| Identifiers → User ID; Device ID | App Functionality |
| Usage Data → Product Interaction | App Functionality; Analytics (first-party, aggregate) |
| User Content → Other User Content | App Functionality |
| Diagnostics → Other Diagnostic Data | App Functionality |

**Data not collected:** location, contacts, photos/videos, browsing history, search history, purchases, financial info, health & fitness, sensitive info. Audio data is **not collected** while cloud speech to text is off (speech is converted on the phone and not sent); turning it on changes the Audio row above before release. `[confirm]`

**Apple requirements to meet before submission**
- **5.1.1(v) Account deletion in the app** — built (see `docs/api/me.md`); the web page also exists.
- **Sign in with Apple (4.8)** — required because Google sign-in is offered; **not built yet** (STATUS D-031).
- **Kids Category / 1.3 and 5.1.4** — a parental gate before external links and settings exists; no third-party analytics or ads in children's mode.
- **Privacy policy URL** in the app's metadata and inside the app.
- **Permission strings** (microphone, notifications) must state the purpose; the microphone text is "we need the microphone to hear your pronunciation; the recording stays on your phone until your next try so you can hear it, then it is deleted" (Info.plist, since the cloud speech change).

## Items for the owner or backend to answer before filling the forms
1. Is any analytics/crash tool planned? (Changes both forms.)
2. Does the AI provider contract forbid training on our data and qualify as a processor?
3. Where are the servers and backups? (Logs are kept 14 days, database backups 7, and the host keeps a weekly copy whose cycle it hasn't said: the backend, 2026-12-24.)
4. Is the leaderboard (after launch) enabled? It shares display name and points with other learners.
5. Will recordings ever be stored (the panel's option for adults) or cloud recognition enabled?
