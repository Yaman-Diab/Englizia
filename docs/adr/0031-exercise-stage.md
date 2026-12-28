# 31. A question on a stage of its own, and what the guide says around it

Status: Accepted · Date: 2026-12-29 · Extends ADR 11

## Context
The owner found the exercises far from the learner's eye: small words at the top, small options, and an empty middle (2026-12-29, with pictures of the Kotlin version). They asked for bigger questions without crowding, a guide that says something at each answer, a held piece that can be put anywhere in a sentence, a mark on the last question, a livelier microphone, a page for the lesson's mistakes, and a guide that notices a learner gone still.

## Decision
- **The question is on a stage** (`QuestionScene`): a card of sky and sea with the question big in its middle. It takes the height the answers leave, up to `QuestionScene.maxHeight`, and in what its own content leaves the guide stands on an island; with too little there is only the sea. The longer the sentence, the smaller its letters, so the answers stay on the screen. `FillColumn` shares the height; a body only says what is on the stage and what is under it (`SceneQuestion`). A text to read, matching and ordering sentences have no stage: they need the room.
- **Answers are keys**: options, word cards and letters stand on a thick edge and go down under the finger (`PressDown`). Short options are tiles side by side, long ones rows. The placement test has the same stage and keys, with no verdict and a quiet guide.
- **The guide says a line with each verdict**, in the feedback's sheet, its words lighting up at the pace of speech (`SpokenLine`): six for right, six for wrong, by the question's place, so two in a row are never the same. There is one guide on the screen: the stage's goes down as the sheet's comes up. Nothing judged says nothing.
- **A held piece goes where it is let go** (`DragPiece`, `DropPlace`): in ordering words, ordering sentences and spelling, a long press lifts it, the places open for it, and let go elsewhere it goes back. A tap does what it did.
- **The last question** raises a flag at the bar's end, with a line under it and a light touch.
- **The mistakes come before the result** (`SittingPart`): after the last question a lesson with wrong answers offers to go over them now, only them, or later. The review is practice alone: nothing is sent, counted or earned, and leaving it is the lesson's end. The mistake bank needs nothing from it, as the server fills it from the answers already sent. The lesson's place on the phone is kept until its end.
- **A learner gone still** (`IdleWatch`) hears a calm line, then once more what can help: the hint when there is one unopened (its button beats), the sound again, or just to try. Twice a question at most, never aloud, and not while a clip plays, the microphone is on, another page or app is in front, or a screen reader is.
- **Speaking** has one big button with rings, and while it listens the time and the voice's own wave. It stays blue: requirements §7.5 keep the colour of a mistake out of speaking.

## Consequences
- The times, the words and the drawings are `ASSUMPTION(design)`: no designer's file has them (STATUS D-185).
- The guide has no recorded voice; its words light up by an estimated length. A recorded line would give `SpokenLine` its own length (D-186).
- A unit's test and the concepts' review share the stage and the keys; the test has no verdict, last-question mark or idle word, as it is a test.
