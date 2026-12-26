# Handoff, 2026-12-26

For whoever carries on, a person or an AI session with no memory of the talk so far. It holds what the other documents don't: where the branches stand, how the owner works, what comes next and how much it matters. `docs/STATUS.md` stays the source for each item (its `D-…` number is given here); where the two differ, STATUS wins. Delete this file once it is picked up.

**Start by reading**: `CLAUDE.md`, `docs/STATUS.md`, then this file.

## 1. Where the code is

| Repository | Holds |
|---|---|
| `Yaman-Diab/Englizia` (this one, public) | `main` is the last merged work (`9369bb1`, 2026-12-24). **`feat/matching-size` is ahead of it and holds everything below**; it isn't merged into `main` |
| `MohammedSheikhAlard/Englizia` (the team's monorepo, private, the app in `mobile/`) | `master` has the app up to «move a placed word or letter» (pull request 111, merged). Everything on `feat/matching-size` is still missing there |

On `feat/matching-size`, over `main`:

1. The progress bar cheers from three right answers in a row, with the guide's reactions (D-173).
2. The guide asks to stay before a lesson is left or on signing out (D-174), and has bent arms and round hands (D-175).
3. The language changes in one frame (D-176).
4. A light tick on moving to another tab (D-177).
5. The matching question: big cards in the middle of the screen, on a thick edge that goes down under the finger; a right pair throws green sparks, then goes grey. Every question's title is bigger (D-178).
6. The legal texts follow the server's facts on what stays and for how long (D-147).

None of these was run on a real phone: tests and pictures only.

**To bring them to the team's repository**: a new branch from its current `master`, the commits by `git format-patch` from here and `git am --directory=mobile` there, then a pull request the owner opens. `master` refuses a direct push. `mobile/AGENTS.md` exists only there: never overwrite it.

## 2. How the owner works

- **Every report to the owner is in simple Levantine Arabic.** Code, paths and commands stay as they are. Code, comments, commits and docs stay in English.
- **Commit after each logical change; never push or merge without a yes in chat, every time.** No history rewrite.
- Say plainly what was not checked. Never claim an iOS build from Windows.
- Reuse the shared pieces, no copy-paste; motion only from the motion module, sounds only through `SoundPlayer`, haptics only through `AppHaptics`.
- Build everything a sent design shows, whatever version it is tagged with.
- A new package: show its numbers and wait for a yes. Never remove or replace one that is there.
- Never two crash reporters together. `firebase_crashlytics` 6.0.1, `flutter_local_notifications` 22.3.3 and `timezone` 0.11.2 are approved; Crashlytics is to be tried from a Syrian network first.
- The guide is never glad that a learner signs out, and its hands are round, with a thumb.
- No password, key or token is printed, committed or pasted anywhere, and no private email goes in a repository. The dev test account lives only in the git-ignored `.env.test-account` on the owner's computer.
- The dev server is tried with throwaway guests (`POST /api/v1/auth/guest`), deleted afterwards with `POST /api/v1/app/me/deletion`. Never call the Admin API, and change nothing in production.

## 3. What comes next

### Must have before the stores

| What | Who | Item |
|---|---|---|
| The production server: `api.engleazia.com` didn't answer on 2026-12-26. Then `env/prod.json` is filled | Backend, then the app | D-003 |
| The upload key, two copies outside the repository; its fingerprint goes to the backend and to the Google sign-in clients | Owner | D-024, D-110 |
| A Play developer account from a country Google accepts; a new personal one also needs 12 testers for 14 days | Owner | |
| The app's icon and the store's pictures, with the guide's new hands | Designer | D-175 |
| Real lessons and a real placement test: the server has demo content only | Content team | |
| The legal pages approved, with the owner's legal name; the decision on children and the age of 13; the curriculum owner's written permission | Owner, lawyer | D-147 |
| Apple: the developer team, then signing, push and Apple sign-in | Owner | D-166, D-031 |

### Should have before real learners

| What | Who | Item |
|---|---|---|
| One run of `feat/matching-size` on a phone: the matching, the bar, the tab's tick, the language switch. It replaces the trial build with the proposed colours that is on the owner's phone | Owner, app | D-173 to D-178 |
| A notification arriving on an Android phone: the server sends since 2026-12-22, nobody has seen one arrive | App, backend | D-113 |
| The reminders on a phone with the app closed and after a restart | App | D-151 |
| A crash reporter | Owner, app | D-002 |
| The phone's speech engine tried in Syria | Owner | D-063 |

### Good to have

| What | Who | Item |
|---|---|---|
| **An English word says itself when tapped**, in every exercise with words. The owner wants it and asked only for a check so far (section 4); how it spreads to the exercises is to be agreed first | Owner, backend | D-179 |
| The new colours: proposed, not approved. No colour in the source changes before the owner's yes (section 5) | Owner | D-011 |
| The number that starts the cheering (three) | Owner | D-173 |
| Something that shows the app is working after «تسجيل الخروج» is confirmed | App | D-174 |
| The matching: a gentle hint after two mistakes on one word, and the cards coming in one after another. Suggested, not chosen | Owner | |

## 4. The sound of a word: what was found

The live contract was read on 2026-12-26 and is the same as `docs/api/openapi.json`.

- **Come with a sound**: the words of a vocabulary lesson (`wordAudioMediaId`) and their examples, a letter card's words, the word bank (`audioUrl`), the word a picture question asks (`promptAudioMediaId`), spelling, listening, and the sentences to repeat.
- **Come as text alone**: a matching's words (`left[]`), the options of a choice, the cards of filling blanks, ordering words and ordering sentences, a dialogue's lines, translation and correcting a mistake.

So a tap can't say a matching's word today. Two ways, neither started:

1. The server sends a sound for each word (say, a list of the lesson's words with their `audioMediaId`, for every exercise to look in). One voice, works without a connection once downloaded, sounds right; needs the backend's work and the recordings.
2. The phone's own voice reads any English text. No backend work and every exercise at once; the voice differs from phone to phone and some have no English one. It needs a speech package, proposed with its numbers (also D-162).

Suggested: the server's sound where there is one, the phone's voice where there isn't. In a question that asks for the meaning of what is heard, or in a unit's test, saying the word must not give the answer away.

## 5. The proposed colours

Not approved, not in the source. Fill / text / surface for the seven meanings.

| | Light | Dark |
|---|---|---|
| Page, card, raised, highest | `#EFF3F8` `#FBFCFE` `#E8EDF4` `#DEE4ED` | `#121A2A` `#1C263A` `#253147` `#313D57` |
| Border, outline | `#D8DFE9` `#758397` | `#37435E` `#7988A5` |
| Text, second text, button | `#1E293B` `#546175` `#2563EB` | `#E7EBF3` `#AFBACA` `#2E6FEF` |
| Primary | `#3B82F6` `#1D4ED8` `#DEECFF` | `#60A5FA` `#8AB4FF` `#1C355D` |
| Success | `#00A23C` `#077A37` `#DBF2E0` | `#5FD394` `#8BE0B0` `#153E2B` |
| Streak | `#E86300` `#BC3B00` `#FEE5D6` | `#FB923C` `#FDBA74` `#4D2C17` |
| Reward | `#E08600` `#AF4E00` `#FCECCC` | `#FBBF24` `#FCD34D` `#42330F` |
| AI | `#8B5CF6` `#6D28D9` `#EBE7FC` | `#A78BFA` `#C4B5FD` `#392B5C` |
| Error | `#EF4444` `#B91C1C` `#FEE3E1` | `#F28B82` `#F2B8B5` `#522626` |
| Info | `#0099B7` `#09728E` `#D6F0F5` | `#22D3EE` `#67E8F9` `#083C47` |

If approved: the values in `app_palette.dart`, `app_semantic_colors.dart`, `app_theme.dart` and `sea_palette.dart`; progress tracks on `surfaceContainerHighest`, empty rings on `outline`, plain cards' borders on `outlineVariant`; the splash's colours on both platforms; the tests that pin colours; a new ADR.

## 6. What the backend owes

| Importance | What | Asked? | Item |
|---|---|---|---|
| High | The production server's address and its settings | Yes | D-003 |
| High | The try of a notification on a phone, together | Yes | D-113 |
| Medium | A sound for the words that come as text alone (section 4) | **Not yet**: after the owner chooses the way | D-179 |
| Medium | The deletion page shouldn't name Apple as a way to confirm until the app has it. On 2026-12-26 it still does | Yes | D-147 |
| Medium | `support@` named on the legal pages only once the mailbox exists; `system/config` has no support email or WhatsApp yet | Yes | D-147 |
| Medium | A fixed period for the host's weekly copy, for the privacy text | Yes | D-147 |
| Low | The length of the longest right answer with a `gap_typing` in a unit's test | Yes | D-171 |
| Low | A panel account on the dev server to open a lesson's preview, and the preview saying whether its track is a child's | Yes | D-160, D-163 |
| Low | Throwing away an unfinished placement test | Yes | D-121 |

Arrived since: the legal pages answer at `engleazia.com/privacy`, `/terms` and `/delete-account`, their links are in `system/config`, and each has an English page at `/en` after it. Whether the app may add `/en` by itself is to be confirmed.

The backend waits for the upload key's fingerprint and the Apple Team ID (D-024, D-166), both the owner's.

## 7. Checking a change

`flutter analyze --fatal-infos`, `dart format lib test`, `flutter test` (about four minutes). `[E]` lines in the tests' output are expected log lines, not failures. `docs/guides/device-test-checklist.md` is the list for a phone.
