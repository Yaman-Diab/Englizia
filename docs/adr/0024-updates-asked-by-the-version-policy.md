# 24. An update is asked for by the version policy alone

Status: Accepted · Date: 2026-11-29

## Context
The server leaves out of a lesson the questions of a template newer than the app (`templateMinVersions` against `X-App-Version`) and says how many in `hiddenQuestionCount`. Such a lesson completes by the questions it was sent. The backend suggested (2026-11-29) a line in the lesson, «حدّث التطبيق لترى 3 تمارين جديدة», with the store's address.

The app already has two ways to ask for an update, both read from `system/config`: a reminder on home once a day while `latestVersion` is newer than the app (design App Update 03), and the update screen, with no way past it, below `minSupportedVersion` (ADR 19, `426 app.update_required`).

Questions are hidden only from a version older than the one that reads their template, so a newer one is in the stores and the reminder is due anyway. The line would say why, in one lesson; it would need repeating wherever hidden content shows next (a unit's test, the review, the word bank). And it would be wrong while the app's version is held below the dev server's templates on purpose (STATUS D-134), with no newer version to update to; the reminder can't be, as it shows only when `latestVersion` names one.

## Decision
The owner chose (2026-11-29) that the app asks for an update through the version policy alone:
- **No line in a lesson.** A lesson with hidden questions shows those it was sent and says nothing of the rest. `hiddenQuestionCount` isn't read.
- **A release with new templates raises the numbers**: `latestVersion` the day it is in the stores, so the reminder starts; `minSupportedVersion` after a grace period the owner sets, so hidden content has an end (RELEASE.md).
- **A lesson all of whose questions are hidden** is the server's to keep from a version that can't complete it: the backend agreed (2026-11-29) to leave it, and a unit's test of that kind, out of that version's map (docs/api/lessons.md; STATUS D-138 until it does).
- **The numbers are raised on the server, by the backend, for each platform**: the owner tells them the day a version is in each store and how long the grace is. A change reaches the app within a minute, in `system/config`.

## Consequences
- No new code, text or design: the reminder and the update screen are built and tested.
- Any template or feature to come is covered the same way, from two numbers in the panel, with no app release.
- A learner who puts off the update meets lessons with fewer questions until the minimum is raised. A child never sees the reminder (design App Update 03), so for a child only the minimum ends it.
- `latestVersion` must be raised at each release, or a learner on an older version is told nothing.
- If learners are seen putting updates off, the same reminder may show after a lesson with hidden questions, rather than at its daily time: the same sheet and the same condition, with no new text.
