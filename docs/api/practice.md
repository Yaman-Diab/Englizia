# Practice: the word bank

Status: **live** for the bank, its reviews, deleting a word and the star (the backend's note N-5, 2026-11-27; tried on the dev server 2026-11-29). A child's «كلماتي» is live too (`?kids=true`, tried 2026-12-14).
Requirements: student doc §10 (the «تدرّب» tab, the bank and its boxes, the review, «كلماتي»), §6 (the tab's badge), §21 (working offline).

One bank per learner across all their tracks (§10.2). Words reach it through the star, from a reader's span or a vocabulary card. The app keeps the last bank on the phone, so the tab opens and a review runs offline; answers and deletions wait there, in order, and go when they can.

## The star: `POST /api/v1/app/lessons/{lessonId}/words`

```json
{ "itemId": "sp4", "saved": true }
```

`itemId` is the lesson's own id for what is saved: a span's (`content.sentences[].spans[].id`) or a vocabulary card's (`content.items[].id`). The server copies the word from the lesson's published version, so the card is a picture of that day and later changes to the lesson don't touch it.

| Sent | Answer |
|---|---|
| `saved: true` | `200`, the card (below), in box 1, due tomorrow (`test/fixtures/api/app_word_saved.json`, `app_word_saved_span.json`). Sent again, the same card, its box unchanged |
| `saved: false` | `200`, `data: null`, also for a word that wasn't in the bank |
| An item the lesson doesn't have, or a lesson that is neither a reader nor vocabulary | `404 word_bank.item_not_found` (`app_word_item_not_found.json`) |
| A track not joined, a lesson hidden or not published | `404 lesson.not_found` |
| `itemId` empty or over 40 letters, `saved` missing | `400 validation.failed` |

A word deleted and saved again starts anew: box 1, due tomorrow, a new copy of the lesson.

**The app:** a star on a reader's span or a vocabulary card of a lesson of the server's waits on the phone and goes when it can. Either request is harmless to repeat, so only the last one wanted for an item waits. A lesson's answer doesn't say which of its items are saved: that is read from the bank, each card naming its `source.lessonId` and `source.itemId`. The app keeps those by lesson each time the bank comes, and a lesson's stars are that, with what the learner did since that hasn't been sent. A `404` drops the star, and it shows unsaved again. The card the star answers with isn't used: «تدرّب» reads the bank when it opens.

## `GET /api/v1/app/word-bank`

The whole bank in one answer, the last saved first (`test/fixtures/api/app_word_bank.json`, `app_word_bank_empty.json`).

```json
{ "today": "2026-11-29",
  "counts": { "words": 6, "dueToday": 0, "learning": 6, "mastered": 0, "boxes": [6, 0, 0, 0, 0] },
  "words": [
    { "id": "01a228fa-…", "source": { "kind": "span", "lessonId": "01a2160b-…", "lessonVersionId": "01a2160b-…", "itemId": "sp4", "lessonTitleAr": "يوم في حياة سارة" },
      "text": "turn off", "pos": null, "spanKind": "phrasal_verb", "textAr": "يُطفئ", "noteAr": null,
      "imageUrl": null, "audioUrl": null,
      "sentence": { "textEn": "Please turn it off before you leave.", "highlight": [1, 3], "textAr": "من فضلك أطفئه قبل أن تغادر.",
                    "audioUrl": "https://…/lesson.mp3", "startMs": 18467, "endMs": 22319 },
      "box": 1, "dueOn": "2026-11-30", "due": false, "savedAt": "2026-11-29T20:23:48.327Z", "lastReviewedAt": null } ] }
```

| Field | The app |
|---|---|
| `today`, `counts`, `due` | Not read. The phone counts its own words, by its own day, so the numbers hold with no connection: what is due is every card whose `dueOn` isn't after today. The two agree while the phone's time zone is the account's, which the app sends as the phone's own ([auth.md](auth.md)). «تتعلّمها» in «كلماتي» is a card of boxes 1 to 4 and «ثابتة» one of the fifth, as `counts.learning` and `counts.mastered` are (the server's rule R218; the owner, 2026-12-01) |
| `id` | The card's, for a review and a deletion |
| `source` | `kind` is `vocabulary` or `span`. `lessonTitleAr` is «من: يوم في المزرعة»; `lessonId` and `itemId` give the lesson its star; `lessonVersionId` is what a try at saying its sentence is sent under |
| `text` | The word, or a span's base form («turn off», and «big» for a sentence's «bigger») |
| `pos`, `spanKind` | The badge: a vocabulary word's `pos` (`noun`, `verb`, `adjective`, `adverb`…), or a span's `word`, `phrasal_verb`, `expression` («تعبير»). Another shows none |
| `textAr`, `noteAr` | The meaning; either may be null. `noteAr` is the content team's note on a span («bigger صيغة المقارنة من big.»), mostly null: shown on the card's back (9.03) and in the word's details (9.06) in the reader's grey box (6.04), under the meaning and the kind and over the sentence, and nowhere when null. Neither screen draws it yet; the backend is asking the designer to |
| `imageUrl`, `audioUrl` | The word's picture and sound. A span has no sound of its own, and a picture only from a kids' story. With no picture the card shows the word's first letter |
| `sentence` | The example, or the span's sentence; `highlight` counts its words from 0, a word being what lies between two spaces. A vocabulary word's `audioUrl` is the example alone. A span's is its **lesson's whole sound**, played from `startMs` to `endMs`. A span of an interactive video has none |
| `box`, `dueOn` | 1 to 5, and the learner's day it is next due, a date with no time |

It comes with an `ETag`, and `If-None-Match` answers `304` when nothing changed (tried); the app asks with the one it kept ([README.md](README.md#asking-again-with-an-etag)): when «تدرّب» opens, when home's «راجع» does, and when «كلماتي» opens from a lesson, after the lesson's own items (a star just saved among them) have gone. A new day changes it, as what is due is counted on `today`.

### A child's «كلماتي» (S §13.4)

`GET /api/v1/app/word-bank?kids=true`: the words of the kids' tracks alone, in the same shape (`test/fixtures/api/app_word_bank_kids.json`). Without `kids`, or with `false`, the bank is the whole account's, the child's words among them. A kids' card has no star: finishing the lesson puts its words in the bank (seen: the six of «الفواكه», in the first box and due the next day). So a sync that says a lesson is `completed` (`lessons[].state`) has the child's bank read again, where it is the one kept, with its own `ETag` (`?kids=true` has another): what «كلماتي» shows first, and offline, has the lesson's words. The app keeps one of the two banks on the phone and never shows one for the other; the child's doesn't touch what the lessons' stars are read from.

The words are filtered by the lesson they came from (N-27): «الكل», then a chip for each `source.lessonId`, named by its `lessonTitleAr` and shown by its first word's picture as the list has it, in the order the lessons were done. The list is the newest first, so the chips read it from its end (`WordBank.lessons`). A child's game takes the words due, the longest waiting first, ten at most, the app's own rule by the contract and not a setting (question 5); with none due the child plays with those coming soonest, and its answers send nothing, as «راجع على أي حال». The server's has no voice lines, so the guide's lines don't show. On the mock (`assets/mock/practice/kid_word_bank.json`), from design `Kid Media`: words with no sentence, each with its lesson's `source {title, lessonId}`, the newest lesson's first, and `kidsVoice` (`{words, empty, review, done}`, the guide's recorded lines). The mock's bank for an adult (`word_bank.json`) is in that same shape, which is also how the app keeps any bank on the phone: `sessionSize`, `conceptsDue`, and words of `{id, base, kind, ar, sentence {en, ar, highlight, audio, startMs, endMs}, image, audio, source {title, lessonId, itemId, versionId}, video, box, dueAt}`.

## The saved sentences (S §9, §10.1)

«تدرّب على نطق جملك المحفوظة» says the bank's own sentences on the shadowing screens; nothing else is asked for. `source.lessonVersionId` came for it (tried on the dev server with a test guest, 2026-12-22: `test/fixtures/api/app_word_bank_versions.json`, `app_sync_saved_sentences.json`, `app_shadowing_bests_saved.json`).

| What | From |
|---|---|
| The sentences | Each word's `sentence` that has an `audioUrl`, the last saved first; two words of one sentence give it once. A sentence with no sound (a video's span, some examples) is left out, and the row's number counts the rest. With none the row doesn't show |
| The model's sound | `audioUrl` from `startMs` to `endMs`; with neither, the whole file, as long as it turns out to be. Its words come with no times, so they are lit by their letters' share |
| Where it's from | `lessonTitleAr` («من: يوم في حياة سارة») |
| A try | The sync's `shadowing` ([lessons.md](lessons.md#shadowings-bests-live)) with `source.lessonVersionId` and `source.itemId`, `heard` counting the words between spaces. A card kept from before the field came has no version: it is practised, and its try isn't sent |
| The earlier try | `GET /api/v1/app/shadowing` with no `lessonId`. A vocabulary word's row has the word's id; a span's has its sentence's, which the card doesn't name (question 7) |

## A review, on the phone

A review is every card due, the longest waiting first, the fifth box's among them when their 30 days are up. It runs with no connection, from the bank last kept. Each «عرفتها» or «لم أعرفها» moves the card at once by the server's own rule, and waits to be sent:

| Pressed | Box | Next day |
|---|---|---|
| «عرفتها» | The next; the fifth stays | Today and the new box's days (1, 3, 7, 14, 30) |
| «لم أعرفها» | The first | Tomorrow |

**«راجع على أي حال»** (S §10.1), with nothing due, is practice alone, as the backend means it (2026-12-01): a card moves only on its day (R217, R218), as reviewing early does nothing for the boxes and would carry a word to the fifth in a day. So those cards keep their box and day, nothing is sent (the server would answer `word_bank.not_due` to each), each answer's line says when the card really comes («تراها بعد 3 أيام»), and the end says how many were seen, with no counts of words up or back (9.04). 9.01 draws no empty state with the button: the backend keeps it and is asking the designer for one.

## `POST /api/v1/app/word-bank/reviews`

```json
{ "sentAt": "2026-11-28T08:06:50.159Z",
  "reviews": [ { "reviewId": "ce26e9bb-…", "wordId": "01a21c0b-…", "known": true, "reviewedAt": "2026-11-28T08:03:50.159Z" } ] }
```

Up to 200 in a request, the oldest first; more is `413 word_bank.batch_too_large`, and the app halves the batch. `reviewId` is made once, at the press, and makes sending it again harmless. `reviewedAt` and `sentAt` are the phone's clock; the server corrects a wrong one by their difference (tried: a phone a day ahead was still told `word_bank.not_due`).

`200`, with one result for each, in their order (`test/fixtures/api/app_word_bank_reviews_rejected.json`; `app_word_bank_reviews_note.json` is the note's own example of answers taken, as no card was due on the day the dev server was tried):

| `status` | Meaning | The app |
|---|---|---|
| `accepted` | Kept. `word: {wordId, box, dueOn}` is where the card now stands | Puts the card there, and takes the answer off the phone |
| `duplicate` | Kept before, its first reply lost. `word` as it stands now, or null if deleted since | The same |
| `rejected` | Not kept: `word_bank.not_due` (answered on another phone, or twice in a day), `word_bank.word_not_found` (deleted, or not the learner's), `validation.failed` | Takes it off the phone, and doesn't send it again |

The whole request is refused only when it can't be read (`400 validation.failed`, naming `sentAt`, `reviews` or a `reviewId`): nothing is kept, and the app drops the first of them and tries the rest. A result the reply leaves out stays for the next send. The bank is read again when «تدرّب» is next shown.

## `DELETE /api/v1/app/word-bank/words/{wordId}`

«احذف من بنك الكلمات» (§10.4): `200`, `data: null`, also for a word already gone. An answer still waiting for it comes back `rejected`. Its lesson's star goes out with it.

## The profile

`GET /api/v1/app/me/profile` has `wordsSaved` and `wordBank {words, due}`, always written: one number for the words in the bank, and what is due today ([me.md](me.md)).

## Refusals

`400`, `404`, `409`, `410` and `422` to a deletion or a star drop it, so it can't hold back the rest. Any other failure leaves it waiting.

## Questions for the backend team

1. Answered (2026-12-01): «راجع على أي حال» counts nothing and sends nothing (above).
2. Answered (2026-12-01): «تتعلّمها» is boxes 1 to 4 and «ثابتة» the fifth, by the server's rule; the owner took it, and S §10.4 says so now. The backend asked which file had «the first two boxes»: the student app's requirements, §10.4.
3. Answered (2026-12-01): `noteAr` shows in the reader's grey box on 9.03 and 9.06 (above).
4. Answered (2026-12-18): a child's words are filtered by their lesson, not a unit, with no units' names or pictures (N-27); the whole bank (no `kids`, or `kids=false`) holds the child's words too, by the contract's rule R434, and `kids=true` only the words saved in kids mode (above).
5. Answered (2026-12-18): a child's game is the app's own rule by the contract, not a setting: the words due, the oldest `dueOn` first, ten at most a session; with none due the child plays for fun and nothing is sent (above).
6. Answered and live (2026-12-22): shadowing the saved sentences uses the word bank itself (above, «The saved sentences»).
7. Open: a saved span's card doesn't name its sentence, while the server keeps its tries under the sentence's id (`sp2` is sent, the row is `s2`). So «أفضل من محاولتك السابقة» can't be told on a span's first try. Proposed: the sentence's id on the card (`sentence.id`).
