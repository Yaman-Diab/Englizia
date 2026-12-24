# The first run on a real phone

What the tests and the dev server can't show: real video, the microphone and the phone's speech engine, the phone's own alarms and notifications, lessons kept with no connection, the screen's protection, and how the app looks and feels on a phone. Each item names the STATUS rows it settles; once its results are back, those rows are updated (a pass closes what it checked, a fail becomes a fix or a row of its own).

Android only for now: iOS waits for a Mac and the Apple team (D-008, D-166).

## Before you start

- **The phone:** note its model, its Android version, whether it has Google Play services, and the network: a Syrian SIM or Wi-Fi, with no VPN first. An item that fails on the network is tried again with a VPN, and both results are noted. A mid-range or older phone shows more than a new one.
- **The build**, made on this machine, as Google's sign-in knows this machine's signing key (RELEASE.md):
  - with the app's log, the phone on USB with USB debugging on:
    ```
    flutter run --dart-define-from-file=env/dev.json
    ```
  - and once more at the end, as a release build (speed, and what shrinking the code may break):
    ```
    flutter build apk --release --target-platform android-arm64 --dart-define-from-file=env/dev.json
    ```
    then install `build/app/outputs/flutter-apk/app-release.apk`.
- **Accounts:** a new guest (onboarding's «لاحقًا»), and a full account. No password or code goes in the notes.
- **When something fails:** a screen recording of it (but a lesson's video records black: that is item 6), the time, and the log's lines around it when the phone is on USB.
- Fill in the table at the end and send it back.

## 1. The riskiest first

### Video (D-074, D-135)
1. On Wi-Fi, open a grammar lesson's video: it starts within a few seconds. Seek, double tap, captions, speed, and each quality (240, 480, 720).
2. Let it play for three minutes without touching the phone: the screen stays on.
3. Full screen: the picture turns sideways while the app stays upright (hold the phone turned to the left). Open the speed's sheet there, close it with the phone's back, then leave the full screen.
4. Take a call during the video (from another phone): it pauses, and plays on from the same place.
5. On mobile data or a weak network: the slow state or a lower quality, never a picture frozen with no word.

### The video's protection (D-106)
6. While a lesson's video shows, take a screenshot and start a screen recording: the screenshot is refused or black, and the recording is black where the lesson is. Elsewhere in the app a screenshot works.

### The microphone and the phone's speech engine (D-063, D-069)
7. «كرّر الجملة» and shadowing: allow the microphone, say the sentence, and note how many of its words were caught right. On a Syrian network with no VPN, then with one.
8. Say a long answer with a short pause in its middle: note whether it is cut at the pause.
9. Refuse the microphone: the app offers its settings and the skip, and nothing breaks.
10. On a phone without Google Play services (some Huawei), if there is one: note what speaking an answer does.

### Downloads (D-119, ADR 22)
11. Download one lesson with a video, then «نزّل الوحدة» for a unit: the ring fills, and «التنزيلات» lists them with their sizes.
12. Turn on airplane mode, close the app, open it: the downloaded lesson opens and its video plays; one not downloaded says it needs a connection.
13. Answer a few questions with no connection, then connect again: home's minutes and points catch up.
14. Delete a download: «التنزيلات» no longer has it, and its lesson offers the download again.

### The phone's own reminders (D-151, ADR 27)
15. Set the reminder time five minutes ahead in the settings, then close the app (swipe it away): the reminder comes, maybe up to about fifteen minutes late (Android's inexact alarms). Tapping it opens home and its next lesson.
16. Set it again, and restart the phone before it is due: it still comes.
17. With a streak, and today's goal not reached: the streak's warning comes the panel's `hoursBefore` before midnight (21:00 on the dev server), and home shows the streak at risk from the same hour.
18. In Android's settings for the app's notifications: the channels' names are in the app's language; and the small icon is the app's bell, not a white square.

### The server's notifications (D-113, D-115), once the new Firebase project and the backend's key are in place
19. Android 13 or later: the notifications' permission is asked for once, at the reminders' prompt. Android 12: nothing is asked.
20. Ask the teacher a question in a lesson and have it answered from the panel: with the app open, the banner drops in (not during a lesson or a test); in the background and closed, the phone shows it; a tap opens the lesson's questions.
21. Report a question, and have it fixed from the panel: a tap opens its lesson's exercises.
22. Turn notifications off in the settings: nothing more comes, the reminders included.

## 2. Account and setup

23. A new install: the welcome, onboarding's steps in Arabic, then again in English after deleting the app's data; «لاحقًا» makes a guest (ADR 10).
24. Google sign-in on a Syrian network, with no VPN and with one (D-111); close Google's sheet halfway: nothing breaks.
25. Sign up with an email, confirm it, sign out, sign in again. The email's link opens the browser instead of the app until the store's key is known (D-024): note what it does.
26. A guest makes a full account: its progress stays.
27. Delete an account, a guest's and a full one: «حُذف حسابك» shows, with the day the deletion ends for a full account (signing in before it cancels it) and no day for a guest, and «العودة إلى البداية» leads to the welcome.
28. Settings: «تراخيص البرامج مفتوحة المصدر» lists the packages and the fonts; the privacy policy and the terms open, the panel's pages in the browser or, with none set, the app's own (D-147).

## 3. Learning

29. The placement test, from its start to its result.
30. Home: the islands, «تابع», and their motion: note anything that stutters on this phone (D-099).
31. One lesson of each kind to its end:
    - a grammar video;
    - an interactive video;
    - an interactive text, whose sound marks each word as it is said (D-132);
    - vocabulary, its cards and the star that saves a word (D-081);
    - a conversation, if the panel has it on;
    - and the exercises: choosing, a picture, listening, the blanks, the order, the pairs.
32. A unit's test, the level check, «الوحدة التالية», and joining another track.
33. «تدرّب»: a review of the word bank, and the mistake bank (D-085).
34. «اشرح لي», if the panel has it on (D-060).
35. The sounds of a right and a wrong answer; they go quiet while a lesson's clip plays (D-050).

## 4. Kids

36. A kids' track (or `env/mock_kids.json` if the dev server has none): the bigger sizes, the Andika font, the guide saying each instruction, a lesson to its end and its stars (D-133).
37. Spelling: each letter fades into its place with a ping that rises a note per place until the word is full; a letter taken back leaves with a soft knock.
38. A child's home never shows the streak at risk.

## 5. Looks and the system

39. Arabic and English, light and the phone's dark mode, and the phone's largest text size: nothing cut off or overlapping.
40. A small phone (about 320dp wide), if there is one. A tablet, if there is one: turn it, and the app stays upright (Android 16 and an iPad above all); every screen is a column in the middle, with nothing cut or stretched (D-170).
41. The back button or gesture on each screen goes back one step, and leaves the app from home. On Android 14 or later, note the back gesture's peek (D-007).
42. The opening: Android 12's splash with the icon, then the app (D-108).
43. Leave the app in the background for ten minutes or more and come back: the same screen, still signed in.
44. Airplane mode on home and in a lesson: a clear word and a retry, never a spinner with no end.
45. «شارك التطبيق» opens the phone's share sheet (D-118).

## Results

| Item | Pass / fail / blocked | Phone, Android, network | Notes |
|---|---|---|---|
| 1 | | | |
