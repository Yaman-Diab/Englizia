# 26. iOS 15 is the minimum

Status: Accepted · Date: 2026-12-18

## Context
The requirements set iOS 13 (S §22), and the Xcode project's deployment target was 13.0. The app's Firebase plugins, `firebase_core` 5.1.0 and `firebase_messaging` 17.0.1, build on Firebase's iOS SDK, which needs iOS 15: CocoaPods refuses a lower target. Every other plugin with iOS code needs 13.0 or less (read from each one's podspec and `Package.swift` at the locked versions; `docs/audit/IOS_15_MIGRATION_PLAN.md`).

## Decision
- **iOS 15.0 is the minimum** (the owner, 2026-12-18): `IPHONEOS_DEPLOYMENT_TARGET = 15.0` in the Runner's three configurations, and `platform :ios, '15.0'` in `ios/Podfile`. Firebase isn't held back to an older release to reach older phones.
- **`ios/Podfile` is in the repository**, Flutter 3.41.6's own with the platform set and `permission_handler`'s macros for the permissions the app asks for (microphone, speech recognition, notifications); under CocoaPods a permission not named there is never asked for. `Debug.xcconfig` and `Release.xcconfig` include the Pods' files, as Flutter writes them.
- **`remote-notification`** is the app's background mode, so a notification reaches `firebase_messaging` while the app is in the background.

## Consequences
- Every iPhone that runs iOS 13 or 14 (the 6s and later, the first SE) can update to iOS 15; only a phone left un-updated below 15 can't install the app.
- Nothing has been built for iOS yet: these files were written on Windows and need one build on a Mac, or a macOS job in CI, before they are known to work (STATUS D-008).
- What needs the Apple team is apart (STATUS D-166): the entitlements (push, Sign in with Apple, associated domains), signing and the APNs key.
