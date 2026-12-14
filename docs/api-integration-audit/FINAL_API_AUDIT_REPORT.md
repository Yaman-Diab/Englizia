# Final API audit report

The app against the dev server's App API document of 2026-12-14, on the branch `feat/api-audit` (from `3f1c0dd`). The counts come from the script that made [API_TRACEABILITY_MATRIX.md](API_TRACEABILITY_MATRIX.md); the issues are in [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md), the changes in [IMPLEMENTATION_REPORT.md](IMPLEMENTATION_REPORT.md).

## The operations

| | When the audit began | Now |
|---|---|---|
| Documented | 77 | 77 |
| Fully integrated | 39 | 64 |
| Partially integrated | 11 | 1 |
| Outdated contract | 1 | 0 |
| Incorrectly integrated | 9 | 0 |
| Not integrated | 17 | 12 |
| Deprecated in the document | 0 | 0 |

- **The partial one:** `GET /app/lessons/{lessonId}`, as a kids' lesson of the server's doesn't open (I-22).
- **The 12 not integrated:** Apple's three (I-17), joining a track (I-18), a child's details (I-16), adding and removing ways in, three calls (I-15), and four that aren't the app's to call or wait for the backend (I-19).

"Fully integrated" means the code and the document agree from the screen to the call. It doesn't say the dev server was seen doing it:

| Of the 65 operations the app calls | |
|---|---|
| Seen answering on the dev server | 43 |
| Seen refusing only: the success is read by the document | 13 |
| No recorded answer | 9 |

**The 22 that couldn't be verified** are marked in the matrix under «Answered»: the sign-up, sign-in and password calls by email, confirming it, the trial code and a guest's upgrade (they need an inbox or a real account, which isn't the audit's to make), sign-out, the assistant's conversations, explanations and judging (off on the dev server), and asking the teacher (a guest may not).

## The issues

| | Found | Fixed | Open |
|---|---|---|---|
| P0 | 0 | 0 | 0 |
| P1 | 12 | 11 | 1 |
| P2 | 8 | 3 | 5 |
| P3 | 3 | — | 3, of which two need nothing |

**Open:**

| Issue | Waits for |
|---|---|
| I-22, kids' lessons of the server's don't open (P1) | The owner: does a child answer a written question on the learners' exercise screen in kids' sizes, or does the content keep to the questions the kids' screens show? STATUS D-133 |
| I-12, `/app/settings` is asked for and answered `404` once a session | The backend's endpoint. STATUS D-125 |
| I-15, the ways into an account; I-16, a child's name and age; I-18, joining another track | A design: what each needs is in [MISSING_APIS.md](MISSING_APIS.md). STATUS D-150, D-090 |
| I-17, Apple | Before iOS. STATUS D-031 |
| I-20, `If-None-Match` | Nothing: the answers are right, only whole each time. STATUS D-124, D-139 |

## Tests and checks

| Check | Result |
|---|---|
| `dart format`, `flutter analyze --fatal-infos` | Clean |
| `flutter test`, the whole suite | 4044 passed, none failed (at `52bf960`) |
| `flutter build apk --debug` with `env/mock.json` | Built |
| The app's own data layer over the dev server's published lessons (a throwaway run, not in the repo) | 23 lessons of the three demo tracks, every question read; before I-23's fix two lessons lost one each |
| The app's reads on the dev server: home, the map, units, «أنا», the word bank and the child's, the mistake bank, the placement test's state, «تحدّث», «أسئلتي», the catalog | All read |
| `flutter build` for iOS, a release build | Not run |
| The screens on a phone against the dev server | **Not run**: no phone in the session |

Every commit that touches `lib/` went through the first three on a copy of exactly what it holds, the last two together:

| Run for | Tests |
|---|---|
| I-08, I-09 (`ccf35ea`) | 3866 passed |
| I-10 (`38cba18`) | 3868 passed |
| I-01, I-02 (`feff942`) | 3903 passed |
| I-03, I-04 (`f904299`) | 3950 passed |
| I-05 (`db84abe`) | 3961 passed |
| I-06, I-13 (`5459fb2`) | First 1 failed of 4022: a test that raced a real timer, fixed in `2ab0c41`. Then 4022 passed |
| I-07 (`2e40b20`) | 4036 passed |
| I-11, I-14 (`8fe77c5`) and I-23 (`52bf960`) | First 1 failed of 4044: an Arabic word written in code, taken out. Then 4044 passed |

## Security, reliability and performance

Nothing above P2 was found; what was checked is at the end of [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md). What this work keeps to:

- No token, key or password is in the source, the fixtures or the log.
- What the server may refuse for good (a report over the day's limit, a run it rejects) never holds back the answers waiting behind it.
- Everything sent twice goes under the same id: a run, a report, a question, a turn.
- The assistant's refusals are told apart by their code, and offer a retry only where one can help.

## What blocks the rest

1. **The assistant is off on the dev server** (`aiEnabled`, all four), and a guest has none: conversations, explanations and judging are by the document alone.
2. **No full test account:** asking the teacher, his reply, a ban, and the calls by email can't be tried with a guest.
3. **No published lesson has one of the five templates of 0.5.0.**
4. **The owner's decision on kids' lessons** (I-22).
5. **Questions for the backend:** 13 and 14 in [lessons.md](../api/lessons.md), two in [student-questions.md](../api/student-questions.md), three in [explanations.md](../api/explanations.md), and when sending starts in [notifications.md](../api/notifications.md).
