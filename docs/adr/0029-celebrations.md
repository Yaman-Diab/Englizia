# 29. Celebrations: a screen of its own for a streak, a freeze and a medal

Status: Accepted · Date: 2026-12-29

## Context
A day added to the streak, a streak kept by a freeze and a new medal were told in passing: a small flame on the lesson's end, a card on home, and nothing at all for a medal. The owner sent a video of another app's streak screen (2026-12-29) and asked for the same behaviour for the three, each with its own motion and its own sounds.

## Decision
- **One feature, one screen**: `features/celebrations`. `CelebrationPage` takes a list of `Celebration` (`StreakGrew`, `StreakFrozen`, `MedalWon`) and plays them one after another.
- **One choreography, three subjects.** `Beat` (`celebration_timeline.dart`) holds every time: the subject waits grey over yesterday's number, gathers itself, leaps with ribbons around it, falls as the digits that change roll, lands with a shock ring as the number takes its colour, shoots up and settles; then the words, the week with its day's coin, and the button. It leaves by gathering itself again and going out. The streak is a flame, the freeze is the same flame closed in ice, the medal is a blank disc that flips and opens its hexagon's rim and its ribbons.
- **Drawn by us**, with `CustomPainter` on one timeline: no animation package, no file, nothing taken from the other app's artwork. `FlameShapes` are outlines with the same points, so one turns into another.
- **It can be played with.** A touch anywhere hurries it to its end; then a touch on the subject makes the flame flare, the ice ring and shiver, the medal flip.
- **Sounds follow the beats** (ADR 9): each kind has a rise, a landing and a touch, and the week's coin its own. Hurried, the rise and the coin aren't heard.
- **When.** After a lesson's end, on the way out and before the reminders' prompt: the streak when that lesson reached the day's goal, then each new medal. `Celebrations` asks for the fresh profile as soon as the server has answered the lesson, and never holds the learner longer than its `patience`. A freeze plays over home once, after the day's opening; its card stays until closed, silent.
- **A medal is new** when it is past the last one told on this phone (`account.medals_told`), or, the first time, past what the profile kept from before the lesson had. With neither known nothing is told, so an update never replays old medals.
- **A child** gets medals alone: their screens show no streak or freeze to lose.
- **Reduce motion** shows the end at once and still, with the landing's sound. A screen reader hears one sentence.

## Consequences
- The server doesn't say when a medal was won: a phone that signs in anew takes what is won by then as told, and a second phone tells its own.
- A goal reached anywhere but in a lesson (a review, a talk), or in a lesson that ends with no connection, has no streak screen; home's flame still turns over.
- The timing and the looks are `ASSUMPTION(design)` until the designer draws them (STATUS D-183).
