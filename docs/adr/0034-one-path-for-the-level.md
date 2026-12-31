# 34. The whole level on one path

Status: Accepted, extended by ADR 36 to every level · Date: 2026-12-30 · Overrides ADR 30's bars and ADR 33's land for each unit

## Context
ADR 30 drew only the lessons of today's unit and of the locked ones after it; a finished unit was a bar, and ADR 33 gave every unit a ground of its own colour. The owner's word (2026-12-30): a level is its units and a unit is its lessons, so home shows all of them one after another, with what isn't reached locked, and the path's end says the move to the next level; no unit shut in its own place.

## Decision
- **One unbroken path.** Every unit's lessons are stops of it. The winding carries on from one unit to the next, and the trail joins them; it is whole where the learner has been and faint ahead. Under it is one ground (`LandPalette.meadow`), which moves with the path.
- **A unit is a sign on the path** (`UnitSign`): its number and name, with a check, a book or a lock. It opens the unit, or a locked one's preview. The blue head goes on naming the unit being learned.
- **Every stop answers a touch**: a done lesson of any unit can be done again; a locked unit's says which unit it waits for.
- **The path ends at a gate** (`LevelGate`): «المستوى التالي: B1», locked while units are left, and «انتقل إلى B1» once the level is finished, where home then opens. A level with nothing after it ends at a flag. The gate says the finished level, so the day's sheet doesn't.
- **Home still opens on today's lesson.** The rest is above and below it, with the back button to return.

## Consequences
- `HomeUnit.lessons` holds every unit's lessons for a grown learner; the server's map has them already. A child's home, whose islands show one unit, keeps only the current one's.
- The page search finds the lesson in any unit.
- The gate and the signs are `ASSUMPTION(design)`: they aren't in the approved pictures.
