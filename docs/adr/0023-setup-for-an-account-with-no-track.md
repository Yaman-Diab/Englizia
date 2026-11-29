# 23. An account with no track is set up through onboarding

Status: Accepted · Date: 2026-11-29

## Context
Onboarding's answers go to the server with the account they make: a guest, an email account, or a Google account, from "save progress". But Google's sign-in also makes an account on its first time from the **sign-in** screen, where there are no answers. That account has joined no track (`onboardedAt: null`, no enrollments), home needs a track to draw, and the learner was left on home's failed state with only «أعد المحاولة»: seen on a phone against the dev server (2026-11-29). Onboarding's steps were for a learner with no session, so there was no way back to them.

The owner chose (2026-11-29) that such an account goes through onboarding, without "save progress", over a bare choice of track: it then has a goal, a reason and a level as any new account has. He also asked that "save progress"'s «تابع عبر Google» never sends a learner back through steps already answered.

## Decision
- **Home finds it.** With no track joined, home's data source says so in the app's own code (`app.no_track_joined`, never the server's), and `HomeCubit` tells the session (`AppSessionController.requireSetup`). The session only knows after home has asked, so the flag starts false at every open and lives in memory.
- **The router keeps the account in the steps.** A new policy, `RoutePolicy.setup`, opens onboarding's answering steps (who learns, the child, the grade, the reason, the goal, the challenge, the level, the reminder) to a learner with no account, as before, and to a session that needs setting up. While it does, every route of the app, the welcome screen, sign-in and "save progress" lead to the first step; public routes stay open. An account with its track is sent home from the steps, as before.
- **The steps are the same.** The language step is skipped: the account has a language. The first step has nothing behind it, so its back signs the account out, as «تسجيل الخروج» does, for the welcome screen: the only way to another account from there.
- **"Save progress" has no place.** Where it would come next, an account already signed in goes to `FinishSetupPage`, which gives it its answers (`POST /api/v1/app/me/onboarding` with its own token) and waits; a failure offers to try again. Then "preparing", or the kids' welcome, as a new account, with no session to start.
- **«تابع عبر Google» on "save progress"** gives the answers to a Google account that existed with no plan (`user.onboardedAt` null), as it does to a new one, and it goes on to "preparing": the learner never returns to the steps. An account with its plan keeps it and goes home. Answers the server had already (`409`) are no failure, and that account goes home.
- **What the placement test takes** is asked of `system/config` for an account that hasn't joined the track yet, as it is before any account: its own call answers `404 enrollment.not_found` until then.

## Consequences
- A learner is never left on a home that can't be drawn.
- The session's flag isn't kept on the phone: an account with no track sees home's loading for a moment at each open before the steps. Keeping it would need clearing it when another phone sets the account up.
- `FinishSetupPage` and the first step's back have no design (STATUS D-136).
- Unchecked on a phone: the whole way, from Google's sheet to home.
