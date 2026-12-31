# 36. The whole track on one path

Status: Accepted · Date: 2026-12-31 · Extends ADR 34, which had one level on the path

## Context
The owner's word (2026-12-31): a learner in A2 finds A1 on the same path and can go back to it. Whatever level they are in, every level before it can be reached, and every one after it says it is locked.

The server gives the map of the learner's current level alone, with the name of the next (`docs/api/home.md`). It opens and counts a lesson of an earlier level all the same: `LessonContentService` asks only that the track was joined, and progress is counted by the lesson's own level.

## Decision
- **Earlier levels are over today's on the path**, with every unit's lessons, none locked: done, or open for a learner who started after them. **Later levels are under the next level's gate**, each a sign that says which level's units open it.
- **A level begins at a sign** (`LevelSign`): green behind the learner, blue where they are, grey with a lock ahead. With no earlier level known, today's has no sign: the path starts at its first unit as before.
- **Today's level is the path's fixed point** (`CustomScrollView.center`): what is over it is built as it is reached, and never moves today's lesson. Home still opens on that lesson; the back button returns to it.
- **The units' list** (from the blue head) has today's level first, then the ones before it, then the locked ones.
- **The phone keeps each level's last map** (`LevelMaps`), cleared with the account, until the server lists the earlier levels. A level is "before" only when its map names the next one, so a level left by a placement test isn't shown as behind.
- **A child's home stays the islands of one level** (ADR 17).

## Consequences
- A learner placed straight in A2, or on a new phone, doesn't see A1, and only the next level shows locked, until the server says more (D-194). `HomeSnapshot.later` is ready for it.
- `HomeSnapshot.units` and `level` stay today's: what changed since the last visit, the end of a level and the page search don't look at the others.
- The signs are `ASSUMPTION(design)`: they aren't in the approved pictures.
