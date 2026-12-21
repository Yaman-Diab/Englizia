# Release

## Before the first build that leaves your machine
- [x] Application ID / bundle ID: `com.engleazia.app` (Android `namespace` and `applicationId`, iOS
      `PRODUCT_BUNDLE_IDENTIFIER`). It cannot change after the first store upload.
- [ ] App icon and splash generated from one source (`flutter_launcher_icons`, `flutter_native_splash`).
- [ ] Crash reporter chosen and wired into `AppLogger.reporter` (provider must work for users in Syria).
- [ ] `env/prod.json` has the real `BASE_URL`.
- [ ] The first run on a real phone, item by item (`docs/guides/device-test-checklist.md`), its results back in `docs/STATUS.md`.

## Google sign-in (once, then per signing key)
In the app's Google Cloud project (one project for every client):
1. Google Auth Platform → Branding (name, support email, logo, links to the privacy policy and the terms),
   Audience: External, and **In production** before testers outside the test list sign in. Data access:
   `openid`, `email`, `profile` only.
2. Clients:
   - **Web application** (no redirect URIs): its ID is `GOOGLE_SERVER_CLIENT_ID` in `env/<env>.json`, and the
     backend checks tokens against the same ID. Its secret is not needed anywhere.
   The project is `engleazia`; the Web, iOS and one debug-key Android client exist (STATUS D-110).
   - **Android**, package `com.engleazia.app`, one client per signing key's SHA-1: each developer's debug key
     (`cd android && ./gradlew signingReport`), the upload key, and Play App Signing's key (Play Console → App
     integrity, after the first upload). A missing one makes Google's sheet close as if it were canceled.
   - **iOS**, bundle ID `com.engleazia.app`: its ID is `GOOGLE_IOS_CLIENT_ID`, and its reversed ID
     (`com.googleusercontent.apps.…`) goes in `ios/Runner/Info.plist` as a `CFBundleURLTypes` URL scheme.
3. Sign in on a phone against each environment's server before a build leaves your machine.

## Notifications (once per environment)
The Firebase project is `engleazia` (ADR 21). Each environment's `env/<env>.json` needs `FIREBASE_PROJECT_ID`,
`FIREBASE_SENDER_ID` and each platform's `FIREBASE_*_APP_ID` and `FIREBASE_*_API_KEY` (Project settings → Your apps;
the keys under Google Cloud → Credentials, "auto created by Firebase"). For iOS: an APNs key in Project settings →
Cloud Messaging, and the Push Notifications capability with Background Modes → Remote notifications in Xcode.

## Android signing (once)
1. Create an upload keystore **outside the repo** and back it up off-machine:
   ```
   keytool -genkey -v -keystore C:/keys/engleazia-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy `android/key.properties.example` to `android/key.properties` (gitignored) and fill it in.
3. Enroll in Play App Signing on the first upload.

Without `key.properties`, a release APK is signed with the debug key (fine locally, for `flutter run --release`), and `flutter build appbundle --release` stops with an error instead of making a bundle the Play Store would refuse.

## iOS (needs a Mac — do one build in week one)
- The minimum is iOS 15 (ADR 26): `IPHONEOS_DEPLOYMENT_TARGET` and `ios/Podfile` say 15.0. Don't lower either; Firebase's iOS SDK refuses it.
- First build: `flutter build ios --no-codesign --dart-define-from-file=env/dev.json`, then commit what `pod install` changed (`Podfile.lock`, the project file).
- Capabilities, with the Apple team (STATUS D-166): Push Notifications, Sign in with Apple, Associated Domains (`applinks:engleazia.com`), and the APNs key in Firebase.
- Localized home-screen name: add `InfoPlist.strings` to the Runner target in Xcode with
  `CFBundleDisplayName = "إنجليزيا";` (ar) and `"Engleazia"` (en). `CFBundleLocalizations` is already set.
- Check every permission purpose string (microphone for shadowing/conversation from v0.4).

## Build
Bump `version:` in `pubspec.yaml` (`X.Y.Z+N`, N increases on every distributed build), then:
```
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env/prod.json
flutter build ipa --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env/prod.json
```
- Android leaves `assets/mock/` out unless `APP_ENV=mock`; iOS still carries it (STATUS D-168).
- Upload `build/symbols` to the crash reporter.
- Tag the commit: `git tag vX.Y.Z` and move `Unreleased` entries in `CHANGELOG.md` under the new version.

## After the stores publish it (ADR 24)
- [ ] Tell the backend the day this version is in each store: they raise `latestVersion` on the server, for `android` and `ios` apart, and the app has it within a minute: older versions get the reminder on home. Nothing else tells a learner, and the server hides from an older version the questions of templates this one added.
- [ ] When the release added templates (`templateMinVersions`) or anything an older version can't show: tell the backend the grace period the owner sets, after which they raise `minSupportedVersion` to it, so the update screen ends the hidden content. Children never see the reminder, only this.

## Store compliance (before the first public upload)
- [ ] In-app account deletion (v1.0) + web deletion URL for Play.
- [ ] Privacy Policy and Terms reachable in-app and before sign-up.
- [ ] Accurate, localized purpose strings for every permission.
- [ ] Play Data safety form matches what is actually collected.
- [x] Open-source licenses screen: «تراخيص البرامج مفتوحة المصدر» in the settings (Flutter's `LicensePage`).
- [ ] Written permission from the Emar series rights holder before publishing that track.
