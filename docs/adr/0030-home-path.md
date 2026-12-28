# 30. Home as a path for a grown learner

Status: Accepted · Date: 2026-12-29 · Overrides ADR 17 for grown learners

## Context
ADR 17 draws «تعلّم» as an archipelago. After more was put on its islands (D-182) the owner found them still too complicated, and the customer wasn't content with them (2026-12-29). Three simpler homes were drawn; the owner chose the first, the path.

## Decision
- **One path, unit under unit** (`PathPage`). A unit is its bar and its lessons as big round stops on a winding line. Only today's unit and the locked ones whose lessons the server gives draw a path; the others are their bars. The bar stays at the top while its lessons are in view.
- **One thing to do.** The current lesson alone has a ring, its name under it and «تابع» over it, which opens the lesson at once. Any stop, the current one too, opens a card under itself when tapped: what it is, and «أعد», «ابدأ» or what it waits for. A review that comes first is a stop of its own before the lesson.
- **The top says less.** One line holds the level, the streak and today's minutes. The greeting is left for the first day and a return after a while; the streak at risk, the notices and what is due for review keep a place under that line, which never takes more than a share of the screen.
- **The guide is beside the path**, on a small island in the track's colour, and wonders beside the next locked unit.
- **Behaviour is shared, drawing isn't.** `HomeFlows` holds what both homes do (the opening, the return from a lesson, switching tracks, the levels' ends); `ArchipelagoPage` and `PathPage` draw it. `HomePage` chooses by `kidsMode`: a child keeps the islands.
- **Pure geometry and motion**: `UnitPathGeometry` places the stops for any width, count and text size, from the start edge, so both directions use the same numbers; `PathMotion` gives a `PathFrame` for a time.

## Consequences
- The archipelago still knows how to draw a grown learner's track, unused, until the child's home is settled (STATUS D-184).
- The shapes and times are `ASSUMPTION(design)`: they follow the picture the owner chose, not a designer's file.
