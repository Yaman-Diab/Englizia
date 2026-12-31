# 33. The redesign: one land, thick keys, drawings of our own

Status: Accepted · Date: 2026-12-30 · Extends ADR 7, 8, 30 and 31

## Context
The owner asked for a new look, not new colours on the old one, and approved the third set of pictures (2026-12-30): brighter blue, green, orange, amber and violet, big round shapes that stand on an edge, and cartoon drawings of our own. Three conditions came with it: the animations of the streak being lit, the freeze and a medal won stay; nothing is removed from a screen; ease of use comes before decoration.

## Decision
- **Colours keep their meanings** (`AppSemanticColors`), on new hues. Each tone has two more roles: `strong`, a block with white words on it (at least 4.5:1, except streak and reward, which carry only icons and big numbers), and `edge`, what it stands on.
- **What can be pressed stands on an edge** and goes down under the finger (`PressDown`): buttons, answers, stops, cards that open something (`RaisedCard`). What can't be pressed has a 2 px outline and no edge.
- **A screen opens with a coloured head** (`HeroHead`, `HeroPill`, `HeroIconBox`) in the tone of its tab: blue to learn, green to practise, violet to talk.
- **The account screens** open with the sea (`SeaBand`), the title in white and the guide on its island, with the form on a sheet under it; a screen that celebrates or prepares (a level test's intro and result, "preparing", a new password) stands on the lessons' sky (`SceneBackdrop`).
- **The land** (`LandPalette`) is one drawing in several places: home's path runs over it, and a question stands on it. Scenery only: no text sits on it but the learner's own.
- **Drawings are ours** (`Drawing`, `assets/illustrations/`), written by `tool/illustrations/export.mjs` from the sources beside it: no licence to keep, small files, and one hand in all of them.
- **Home**: the unit being learned is in the blue head, a piece of line for each lesson; the lesson to do now, what the day says, the review and the email to confirm are in a sheet at the bottom (`DaySheet`), no taller than a share of the screen. ADR 30's path, its moves and its rules stay.
- **A review's card has two sides** (`FlipCard`; owner, 2026-12-31): the word in white on a blue block, its meaning on white under the word's green head, the next cards lying under it, on the questions' hills with the guide (`QuestionScene.card`).
- **The day's ring is amber on the blue head**: the one amber that isn't points, as the owner approved it.

## Consequences
- The token values are pinned in `theme_test.dart`, which also keeps the contrast rules.
- Kids' screens take the same tokens and shapes at their own sizes; their islands (ADR 17) stay. A child's lessons keep their layout until they get a redesign of their own (owner, 2026-12-30; D-189).
- Tablet, English and small screens weren't in the pictures: they follow the same parts, `ASSUMPTION(design)`.
