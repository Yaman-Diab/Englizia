# Lessons

Status: **partly live.** On the dev server (docs/api/openapi.json): a lesson (`GET /api/v1/app/lessons/{lessonId}`) and its answers (`POST /api/v1/app/sync`), with six question templates and one lesson type published, a grammar lesson with no video. The app uses both. Real answers: `test/fixtures/api/app_lesson_*.json` and `app_sync_*.json`. Everything else on this page is **proposed** and runs in mock mode only (`assets/mock/lessons/`): the other templates and lesson types, the unit, reports, words, watching, completion and the AI's review.
Requirements: student doc §7.1 (the exercise container), §7.3 (templates), §2 principle 6; server doc §19.2, §19.3 and §20.6. For what is live, the backend's notes B-18 and B-19 (2026-11-19) and its answers of 2026-11-20 are the reference.

## `GET /api/v1/app/lessons/{lessonId}` (live)

The published lesson, whole, with its questions and their keys: «تحقق» has to work offline (S §7.1), and the server marks each answer again when it arrives. Needs a session, a guest's or a member's. It carries a weak `ETag` (`Cache-Control: private, no-cache`), the same in both languages and another for another `X-App-Version`; the app asks with the one it kept, and `304` comes with no body when nothing changed (tried, 2026-12-16; [README.md](README.md#asking-again-with-an-etag)). An answer synced doesn't change a lesson's. A locked lesson answers `200` all the same: the locks are the map's.

```json
{ "id": "…", "versionId": "…", "versionNo": 1, "unitId": "…", "type": "grammar_video",
  "titleAr": "الفعل to be: am وis وare", "titleEn": "To be: am, is, are",
  "objectiveAr": "…", "objectiveEn": null, "minutes": 8, "bookPages": null, "publishedAt": "…",
  "content": { "type": "grammar_video", "withVideo": false, "video": null,
    "ruleCard": { "summaryAr": "…", "forms": [["I", "[am]"], ["he / she / it", "[is]"]],
      "examples": [{ "textEn": "I am a student.", "highlight": [1], "translationAr": "أنا طالب.", "audioMediaId": "…" }] } },
  "questions": [
    { "versionId": "…", "template": "multiple_choice", "instructionAr": "اختر الكلمة المناسبة",
      "instructionIsDefault": true, "instructionAudioMediaId": null, "hintAr": null, "explanationAr": "…", "bookPages": null,
      "body": { "prompt": "He ___ a doctor.", "options": [{ "id": "a", "text": "is" }] },
      "answerKey": { "optionId": "a" } } ],
  "media": { "<id>": { "kind": "audio", "url": "https://…/media/audio/….mp3", "sizeBytes": 9161 } } }
```

| Field | The app |
|---|---|
| `versionId` | The version the learner sees; every answer names it (`lessonVersionId`). A lesson in progress carries on with the version it started on, kept on the phone |
| `versionNo` | The version as a number, for what the app still sends to proposed endpoints |
| `type` | `grammar_video`, `interactive_video`, `interactive_text`, `vocabulary`, `conversation`. All are published and read; a conversation's content is [talk.md](talk.md)'s |
| `titleAr`, `titleEn` | The app shows `titleAr` in both languages for now (D-123) |
| `content.ruleCard` | The rule's summary: `summaryAr`; `forms`, rows whose first cell says who and whose others are joined, the letters between `[` and `]` marked in any cell; `examples`, where `highlight` counts the words of `textEn` from 0, split at its spaces |
| `content.withVideo`, `video` | With no video the exercises are open at once. With one, `video` names it (below); said to have one that isn't there yet (`video: null`), the lesson's content can't be shown, and the page says so |
| `questions[].versionId` | The question's only id; an answer names it (`questionVersionId`) |
| `instructionAr`, `hintAr`, `explanationAr` | Shown as they are, in Arabic, in both app languages |
| `bookPages`, a question's | Its first page, on the badge over the question («كتاب الطالب، صفحة 24»); the server tells no exercise's number |
| `instructionAudioMediaId`, `objectiveAr`, `minutes` | Not shown yet (D-123) |
| `media` | Each file once, by id; a `…MediaId` names one. Its links are public, with no token, and don't run out |

The six templates, each with its `body` and `answerKey`:

| `template` | `body` | `answerKey` | The app's name |
|---|---|---|---|
| `multiple_choice` | `prompt`: a sentence with one `___`, or a question with none («Which one is an animal?», `app_lesson_kids_grammar.json`), shown as written; `options[{id, text}]` | `{optionId}` | `multipleChoice` |
| `picture_choice` | `prompt`, `promptAudioMediaId`, `options[{id, imageMediaId}]` | `{optionId}` | `imageChoice` |
| `listen_choose` | `audioMediaId`, `transcript`, `options[{id, text}]` | `{optionId}` | `listenChoose` |
| `gap_choice` | `sentence` with a `___` for each gap, `gapCount`, `chips[]`: the answers and the extra ones | `{gaps[]}` | `fillChoices` |
| `word_order` | `meaningAr`, `chips[]`: the answer's and the extra ones | `{chips[], alternatives[][]}`, each alternative as its words | `wordOrder` |
| `matching` | `rightKind` (`text` or `image`), `left[]`, `right[{text, imageMediaId}]` | `{pairs[]}`: for each of `left`, the place in `right` of what goes with it | `matching` |

The app puts this lesson in its own shape before reading it (`server_lesson.dart`), so one reader serves it and the mock's lessons. Options are shuffled on the phone by the account's id, the same for this learner on any phone (by the phone's own where no account is known). A question the app can't read is skipped and logged, and a template it doesn't know is left out (question 5). A picture has no text for a screen reader (question 3).

### An interactive text's `content` (live)

From the backend's note B-21 (2026-11-24). Published on the dev server: «يوم في حياة سارة» (`demo-gen-a2-u02-l03`, General English, A2, unit 2, lesson 3), saved as `test/fixtures/api/app_lesson_interactive_text.json`, and a kids' story (`demo-kids-k1-u02-l03`), which the app doesn't read yet (STATUS D-133).

```json
"content": { "type": "interactive_text",
  "media": { "mediaId": "…", "durationMs": 26336 },
  "sentences": [
    { "id": "s5", "speaker": "Mum", "textEn": "Please turn it off before you leave.", "textAr": "من فضلك أطفئه قبل أن تغادر.",
      "startMs": 18467, "endMs": 22319, "imageMediaId": null, "shadowing": true,
      "tokens": [ { "id": "s5t1", "text": "Please", "startMs": 18467, "endMs": 19036 }, "…" ],
      "spans": [ { "id": "sp4", "tokenIds": ["s5t2", "s5t4"], "kind": "phrasal_verb", "lemma": "turn off",
                   "textAr": "يُطفئ", "noteAr": null } ] } ] }
```

| Field | The app |
|---|---|
| `media` | The lesson's one sound, from `media[mediaId].url`, and its length. Every time below is a moment in it; there is no file for a sentence or a span. An interactive video's is its video (below); with none yet (`null`) its content can't be shown, and the page says so |
| `sentences[]` | In their order (1 to 200) |
| `id` | Kept as it is; its form isn't relied on |
| `speaker` | Who says it, over the sentence |
| `textEn` | Not read: the sentence is its `tokens`, each `text` as it is with a space between |
| `textAr` | Its translation. `null`: the sentence offers no «الترجمة», shows no Arabic in any way of showing, and keeps its English in «الترجمة فقط» |
| `startMs`, `endMs` | Not read: a sentence runs from its first word's start to its last word's end, which are the same moments |
| `imageMediaId` | Its picture, from `media`, under the sentence. It has no text of its own, in the data or the panel: it shows its sentence, which a screen reader reads with it, so the picture itself isn't announced |
| `shadowing` | «كرّر بعدي» takes only these sentences. The learner's voice stays on the phone |
| `tokens[]` | `{id, text, startMs, endMs}`, its words in order, punctuation in its word (`leave.`). The word lit is the one whose time holds the sound's moment; between two words, none |
| `spans[]` | What can be pressed (0 to 10 a sentence): `tokenIds` in the sentence's order, side by side or not (`turn … off`), a word in one span at most. `kind`: `word`, `phrasal_verb`, `expression` (the app's `idiom`, «تعبير»). `lemma`, `textAr` (the meaning here) and `noteAr` fill its card. A word of no span opens nothing, and is meant to: a word that needs a meaning is marked by the content team as a span of one word, and no dictionary of single words is planned for v1 |
| A span's sound | From its first word's start to its last word's end, what lies between included (the backend's rule R197) |

Reading, listening, «كرّر بعدي» and opening a span send the server nothing: the lesson completes by its questions, through the sync, as any lesson. So for a lesson of the server's the app sends no `content-done` (proposed, below); a sentence said after it in «كرّر بعدي» is kept as its shadowing (below), which counts for nothing in the lesson. A span's card has its star, which saves the span to the word bank by its id ([practice.md](practice.md)). The lesson's sound isn't kept for offline use (downloads are v1.0, [downloads.md](downloads.md)).

### A vocabulary lesson's `content` (live)

The backend's note N-1c (2026-11-26), read from the dev server's «كلمات المزرعة» (`test/fixtures/api/app_lesson_vocabulary.json`, 2026-12-01): six cards, one with no picture and one whose example has no sound.

```json
{ "type": "vocabulary",
  "items": [ { "id": "01a21920-…", "word": "barn", "pos": "noun", "textAr": "حظيرة",
               "imageMediaId": "…", "wordAudioMediaId": "…", "introAudioMediaId": null,
               "example": { "textEn": "The cows sleep in the barn.", "highlight": [5],
                            "translationAr": "تنام الأبقار في الحظيرة.", "audioMediaId": "…" } } ] }
```

| Field | The app |
|---|---|
| `items[]` | 1 to 20 cards, in their order; the counter is their number. With none the page says the lesson can't be read |
| `id` | The card's, for its star ([practice.md](practice.md)) |
| `pos` | The badge under the word: `noun`, `verb`, `adjective`, `adverb`, `preposition`, `pronoun`, `conjunction`, `phrase`. Null, or another, shows none |
| `textAr` | The meaning, always there |
| `imageMediaId` | The picture; with none the card shows the word's first letter |
| `wordAudioMediaId` | Said as the card shows, and from its button and the review's tile; with none there is no button |
| `example` | «في جملة», or null for a card with none: `textEn`; `highlight`, the places from 0 of its words that are the word, a word being what lies between two spaces («barn.»), up to five or none; `translationAr`, behind «اضغط لترى الترجمة», which isn't offered with none; `audioMediaId`, with no button when null. Its words are lit as it is said by their share of its length, as the server gives them no times |
| `introAudioMediaId` | A child's card only («هذه تفاحة»), played as it shows, before the word: the card's instruction on the kids' screens (below) |

Browsing the cards, the review and their sounds send the server nothing: the lesson completes by its questions (`picture_choice`, `listen_choose`, `matching`), through the sync, as any lesson.

### A lesson's video (live)

The spec of 2026-11-28, the backend's answers of 2026-11-29 (below), and what the dev server answered when tried that day. Two lessons there have a video: the adults' grammar lesson «Video: subject pronouns» (`test/fixtures/api/app_lesson_grammar_video.json`, 13 seconds, Arabic captions, a `presenter`) and the kids' song «Colours song», an `interactive_video` (`app_lesson_interactive_video.json`). No adults' interactive video is published; the song has the same shape.

| Where | Shape | The app |
|---|---|---|
| A grammar lesson | `content.video: {mediaId, posterMediaId, captions: {language, vtt}}` (`LearnerVideoDto`), with `withVideo: true` | The player over the rule. `vtt` is the WebVTT text itself (it starts with `WEBVTT`), not an address, shown as the Arabic captions; one that can't be read gives none. `language` is always `ar` in this version, and `captions: null` is a video without them |
| An interactive video | `content.media: {mediaId, durationMs, posterMediaId}`, then `sentences[]` as a text's, their times in the video | The reader under its video. It has no caption file: a caption over it is the sentence whose `startMs` ≤ t < `endMs`, its `tokens` and its `textAr`; the app shows none over the picture (S §8.4), the reader under it being that |
| `media[mediaId]` | `{kind: "video", url: null, sizeBytes, video: {durationMs, width, height, qualities: [{height, sizeBytes}]}}` | Its length, and the qualities to choose between: the lowest height is «منخفضة», the highest «عالية», the middle one of three or more «متوسطة», each with its size from a megabyte up; one height is no choice. `url` is always null: the address is asked for (next) |
| `posterMediaId` | A picture in `media` | The cover before it plays |

**`GET /api/v1/app/lessons/{lessonId}/video`** gives `{mediaId, url, expiresAt}` (`app_lesson_video_link.json`): an HLS master playlist whose address is signed for the account and runs out after two hours, a setting of the server's (the longest video allowed is 30 minutes). Three renditions (240, 480, 720), each with its sound inside its own MPEG-TS files, finished (`#EXT-X-ENDLIST`) and not sealed; their parts are fetched from the addresses the playlists write, with no token. A lesson with no video answers `404 lesson.no_video`. A locked lesson's content, and so its video, is given to whoever joined its track.

- **When it is asked for:** as the video is first played, then kept until 15 minutes before it runs out. A video that stops playing (the server answers `403` under an address that ran out, as after a phone slept) has its address asked for anew, once, and carries on from the same second; a second stop shows the failed state, whose «إعادة المحاولة» asks anew too. With no address to be had the player shows its failed state.
- **A quality:** the same address plays one quality alone when its last part, `master.m3u8`, is changed for `{height}/index.m3u8` (tried: `240`, `480` and `720` answer, `1080` is `404`). «تلقائية» is the master playlist. The app offers the heights the lesson's `qualities` name, and plays the learner's kept choice.

**The share to watch** is the lesson's own `completion.watchPercent` (N-42), its level's, track's or the panel's setting as the server works it out; without one, `system/config`'s `videoWatchPercent` (80 on the dev server), asked for when a lesson with a video opens and kept with it. The app opens the questions once that share was really watched (S §8.1). For a **grammar lesson that has a video** the server holds to it too: it refuses no answer, but the lesson stays `in_progress` until a position with `watchedPercent` at or over the share arrives, in whichever order (tried: six right answers at 0% left it `in_progress` with no `best`, `test/fixtures/api/app_sync_answers_before_watch.json`; a position of 79% changed nothing; one of 80% answered `completed` with its `best` in that reply's `lessons`, `app_sync_position_completes.json`). What each other lesson waits for is below.

**`GET /api/v1/app/lessons/{lessonId}/resume`** gives where the learner stopped, on any phone: `{run: {runId, lessonVersionId, answeredQuestionVersionIds} | null, position: {lessonVersionId, part: content | questions, itemId, positionMs, savedAt} | null, watch: {percent, reached}}` (`app_lesson_resume_watching.json`, `app_lesson_resume_answering.json`). `run` is the unfinished go at the questions, and is null once the lesson is done. The app asks for it, beside `system/config`, when a lesson of the server's with a video or questions opens: `watch.percent` becomes what was watched, as one stretch from the start, and a `content` position where the video carries on. `watch.reached` means something for a grammar lesson with a video alone; for any other it stays `false` whatever was watched, and the app reads it for none.

**Carrying on from another phone.** A phone with no copy of its own (no question done, no run) carries on with `run.runId` from the first question not in `answeredQuestionVersionIds`, as the backend said (2026-11-29): the server gathers a run's answers by its id, so the rest sent under it complete the lesson. The questions answered there are done and counted neither way on this phone, which knows only its own answers; the end shows the server's `lessons[].best` (`firstTryCorrect` of `questionCount`), which comes in the reply where the lesson's state changes, and the phone's own count when no reply gave it (its answers still waiting, or a lesson completed before, whose later replies carry no `lessons` entry). Its points are this phone's answers' and the completion's. A run of another version than the one opened, or one with every question shown answered, isn't carried: the phone starts its own. The phone that began it carries on from its own copy. The mark of a carried run lasts until its end is given: the session clearing its progress at its end doesn't drop it, and an end asked while its answers still wait takes the best once they have gone; a run this phone starts on its own drops it. A lesson opened with no connection (its copy kept, or downloaded) isn't asked where it stopped, and starts under this phone's own run: questions answered elsewhere are asked again, and nothing is lost. Two phones answering in one run are asked about (question 11). Tried by tests on `app_lesson_resume_answering.json`; carrying a run over wasn't tried on the dev server, which didn't answer on 2026-12-07 (STATUS D-137).

A text's place isn't used yet (STATUS D-137): a reader is to send where the learner left it (`part: content`, `itemId` the sentence, `positionMs` the sound's place, `watchedPercent: 0`), and a phone with no copy to carry on from `resume.position`, for the lesson's current version only.

**The sync's `positions`** keep both, sent with `attempts` (which must be there, even empty): `{lessonVersionId, part, itemId, positionMs, watchedPercent, savedAt}`, answered in `positions[]` by `{lessonVersionId, status, watch: {percent, reached}, error}` (`app_sync_position_accepted.json`, `app_sync_position_rejected.json`).

| Tried | Answer |
|---|---|
| `watchedPercent` left out | `rejected`, `position.invalid` (`watchedPercent: not_null`), on any lesson and part |
| `watchedPercent` over 100, `part` not `content` or `questions` | `rejected`, `position.invalid` |
| `part: questions` with an `itemId` | `rejected`: `itemId` must be null there |
| `part: content` with no `itemId` | `accepted` |
| A lower `watchedPercent` after a higher | `accepted`; `watch.percent` stays the highest, `position` is the latest |
| A lesson with no video (a text), `watchedPercent: 0` | `accepted`: its place is kept too |
| 85%, 90%, 100% on the interactive video | `watch.reached` stays `false`, as meant: it completes by its questions. The spec has `watchedPercent: 0` sent for it; the real share does no harm |
| 79%, then 80%, on the grammar lesson with a video | `reached: false`, then `true` |

The app sends a video's watching as a position (`part: content`, no `itemId`, the second it stopped at, and the share of the video's seconds really watched), now and then while it plays and when it stops; only the latest waits when there is no connection.

**What completes a lesson besides its questions** (N-42, 2026-12-31) is `completion: {condition, watchPercent}` in the lesson. The server asks it only of an `X-App-Version` of `0.6.0` or later, and records what the app sends from any version. The app sends each signal whatever the condition says, and reads `watchPercent` alone.

| `condition` | Lesson | What the app sends |
|---|---|---|
| `watch_video` | A grammar or an interactive video, the kids' song among them | `watchedPercent`, as above. The kids' song counts what it really played, and sends it as the song ends |
| `read_to_end` | An interactive text, the kids' story among them | `contentDone: true`: the end reached by scrolling or by its sound, or «تابع إلى التمارين» pressed; in a story, past its last page |
| `all_cards` | Vocabulary, the kids' words among them | `contentDone: true` once each card was seen; for a child, past the last word |
| `finish_conversation` | A conversation | Nothing more: `POST /app/conversations/{id}/finish` answers `lessonCompleted`, not read, as home and the unit ask for the map again on each return |
| `exercises_only` | The rest | Nothing |

`contentDone` goes as a position: `{lessonVersionId, part: content, itemId: null, positionMs: 0, watchedPercent: 0, contentDone: true, savedAt}`. Sent again it does no harm: the earliest counts. One waits per lesson, as a video's watching does. A position can be what completes its lesson, so its reply's `lessons`, `completedRuns` and points are taken as an answer's are. From the backend's document: none of it was tried on the dev server (STATUS D-193).

**`completedRuns`** in the sync's reply is `[{runId, lessonId, concepts: [{id, nameAr, nameEn}]}]`: the two concepts at most a completed run missed most, for a run played again too, and empty in kids mode or with the mistake bank's screen off. The lesson's end shows their Arabic names under «سنراجعها معك», when the reply came before it.


### Marking on the phone

The server's marking is the one that counts, and the phone marks by the same rules, so the two agree:

| Template | Right when |
|---|---|
| The three choices | The option is the key's |
| `gap_choice` | Each gap holds its key's text, letter for letter: case counts, and nothing is trimmed |
| `word_order` | The cards' words are the key's, or one alternative's, by the rule R45: each card split at its spaces, all punctuation (Unicode `P`) taken out, lower case, and what is left empty dropped. "have to" is two words, and "It's" is "its" |
| `matching` | Every pair is the key's |
| `listen_write`, `gap_typing` | The typed answer matches one of `answerKey.answers` by the rule below, the whole sentence or the gap's word alone |
| `sentence_order` | Each slot holds its sentence, by its text as it came; two sentences alike change places freely |
| `spelling` | The word letter for letter, whatever the case, with no slip forgiven |
| `repeat_sentence` | The words heard, times 100, are at least `speechAcceptPercent` times the sentence's words (5 of 6 at 70%). Short of it the learner tries again, and only a try that passes is sent |
| `shadowing` | The same share, of all its sentences' words together. Sent whatever was heard: each sentence had its tries on its own screen |

### The templates of the app's 0.4.0 (live)

From the backend's notes B-24a and B-24b (2026-11-27), tried on the dev server as version `0.4.0` (2026-11-29): `test/fixtures/api/app_lesson_written_templates.json`, `app_lesson_spelling.json`, `app_lesson_spoken_templates.json`, and what the server said of answers sent (`app_sync_written_typo.json`, `app_sync_spelling.json`, `app_sync_spoken.json`). The server sends none of them to a version under `0.4.0`, which the app's now is ([README.md](README.md)).

| Template | `body` | `answerKey` | The app |
|---|---|---|---|
| `listen_write` | `{audioMediaId, transcript}` | `{answers[], typoTolerance}` (on by default) | «استمع واكتب»: the sound, slower as the same file; the first answer shows to one who got it wrong. Sent as `{text}`, as written, 200 letters at most |
| `gap_typing` | `{sentence, baseWord}`: one `___`; `baseWord` null is no brackets | `{answers[], typoTolerance}` (off by default) | «أكمل الفراغ بالكتابة», the base word in brackets after the gap. Sent as `{text}`, the gap's word alone |
| `sentence_order` | `{sentences[]}`, 3 to 6, in their right order | `{sentences[]}` | The app puts them in the learner's own order. Sent as `{sentences[]}`, each slot's text as it came; another number of them, or a sentence not the question's, is `rejected` (`question.answer_invalid`) |
| `spelling` | `{imageMediaId, audioMediaId, letterCount, letters[]}`: the word's letters and the extra ones, in an order that is the word's own | `{answers[], typoTolerance: false}` | The letters stay in the order they came. A word with no picture is spelled from its sound. Sent as `{text}`, the letters as placed |
| `repeat_sentence` | `{sentence: {source, textEn, textAr, audioMediaId, startMs, endMs, words[]}}` | `{wordCounts[]}` | The sentence's words are its `textEn` split at its spaces. A reader's sentence (`source` set) is a stretch of its lesson's whole sound, played from `startMs` to `endMs`; one written for the question has its own file. Sent as `{heard: [[0, 1, 3]]}`, the places of the words heard, or `{skipped: true}` |
| `shadowing` | `{mode, sentences[]}`, each as above: sentences of the unit's readers, stretches of one sound, each word with its time; `mode` is `repeat_after_me`, `synced` or `no_text` | `{wordCounts[]}` | The question opens the shadowing screens on its own sentences, in the way `mode` names (the learner may change it): each is said as often as wanted, and coming back answers with each sentence's best try. Sent as `{heard: [[0, 1], [0, 2, 3]]}`, a list for each sentence in their order, whatever was heard, or `{skipped: true}`. Right when the words heard of all of them reach `speechAcceptPercent` (17 of 20 at 70%, as the server found). Sentences of more than one sound, or with no times, can't be run: the question is left out (STATUS D-140) |

### The templates of the app's 0.5.0 (from the document)

From `docs/api/openapi.json` (2026-12-14). The dev server's `templateMinVersions` names all five at `0.5.0` (`test/fixtures/api/app_system_config_ai.json`), which the app's version now is, and no lesson of it has one yet: their shapes are the document's, tried by tests only (`test/features/lessons/data/spec_templates.dart`, STATUS D-148).

| Template | `body` | `answerKey` | The app |
|---|---|---|---|
| `translation` | `{sentenceAr}` | `{answers[], typoTolerance}` | «ترجم»: marked as any typed answer. Sent as `{text}`, 200 letters at most |
| `error_correction` | `{words[], options[{id, text}]}` | `{wordIndex, optionId}` | The wrong word, then its correction among the options. Sent as `{wordIndex, optionId}`, right only together |
| `dialogue_completion` | `{character{name, imageMediaId}, lines[{speaker, text}], options[]}`; `speaker` is `character` or `learner` | `{optionId}` | The one `learner` line with no `text` is the one to fill (the backend's note N-15); one with a text shows as already said. Sent as `{optionId}` |
| `reading_comprehension` | `{passage{titleEn?, textEn, audioMediaId?}, items[{prompt, options[], explanationAr?}]}` | `{choices[]}`, an option's id for each item | The text's sound plays and stops by «استمع» and «إيقاف», there only with `audioMediaId`, and nothing in the text is marked as it plays (N-15, the owner). Each item is a step of its own under the text (S §7.3), checked alone; the question's hint and explanation serve an item with none of its own. The choices wait on the phone, through a stop, until each item has one, and go as one answer, `{choices[]}`. To the server it is one question: one item wrong makes it wrong, while the lesson's end counts the steps the learner saw |
| `speak_answer` | `{promptEn, promptAudioMediaId, allowTyping}` | `{modelAnswerEn}`, not shown | Shown only where `system/config`'s `aiEnabled.grading` is true. Where it isn't, each goes as `{skipped: true}` with a run's first answer: the server completes a lesson only when each question of it is answered, and counts a skipped one neither way (tried on the dev server, 2026-12-15: the lesson stays `in_progress` without them, and is `completed` with them, `best.questionCount` 2 of its 4). Judged by `POST …/speak-answers` (below). Sent as `{text, typed}`, 300 letters at most (the backend, 2026-12-17), or `{skipped: true}` |

**A typed answer** is marked by the backend's own rule (their grading document, B-20), written again in `text_answers.dart`. The contract is their cases file, kept as `test/fixtures/grading/text-answers.cases.json` (version 1) and run whole by a test: lower case, an apostrophe only between two letters, anything that isn't a letter or a digit a space; each of 49 short forms equal to its readings both ways (`I'm` = `I am`, `don't` = `do not` = `dont`, never `its`, `were` or `wont`); every answer tried for an exact match before any slip; then one slip (a letter added, dropped, changed, or two changed over) in one word of `typoMinLetters` letters or more, the apostrophe not counted, where the question's `typoTolerance` is on, and never in a unit's test. Dart has no NFKC, which the rule begins with: the app turns full-width letters and joined pairs alone (STATUS D-140).

**How much `gap_typing` lets a learner type** is worked out for each question, as a lesson sends no limit for it: the longest answer the rule above marks right, among all of `answers`, with short forms written out (`didn't go` leaves room for `did not go`) and a letter more where a slip is forgiven (`longestRightAnswer`). Spaces before the answer or doubled in it aren't taken. In a unit's test the answers don't come, and the question's `answerMaxLength` is the limit (N-42); without it the field takes the 200 letters the server does (STATUS D-171).

**The two numbers** come from `system/config` (`typoMinLetters` 5, `speechAcceptPercent` 70 on the dev server; `app_system_config_templates.json`), asked for beside a lesson with questions and kept with it, as are the points a right answer earns (`xpValues`, [progress.md](progress.md)). With none to be had no slip is forgiven on the phone, and a sentence to say, which then can't be judged, is left out.

**The server's `typo`** is in each of the sync's results, `{written, expected}` or null. The app shows its own at once («انتبه للإملاء») and doesn't read the server's: the two follow one rule, and where the server's marking differs the lesson's count takes it as before, with nothing changed on the screen.

**Skipping.** «تخطَّ» on a sentence to say, «تخطَّ الشادوينغ», and «لا أستطيع التحدث الآن» are told to the server as `{skipped: true}`: it takes one as wrong, counts it in no star (`best.questionCount` leaves it out), and the lesson completes. The app counts it for nothing either. Since N-42 it takes a skip of any template in a lesson (it refused all but `repeat_sentence`, `shadowing` and `speak_answer` when tried, 2026-12-30). So a run's first answer goes with a skip of each question the learner isn't shown: the judging off, no `speechAcceptPercent`, a template this version doesn't know, or one that can't be read.

**In a unit's test** the typed templates and spelling come with no key and no `transcript`, the sentences and the letters in the learner's own order, and no slip is forgiven; sentences to say and shadowing never come. The app reads them so, and answers in the same shapes.

## The app's own shape (proposed)

The lesson types the server doesn't have yet come from the mock in this shape, which is also the one the server's lesson is put in. Its fields are those of the content package (server doc §20.6), under the API's rules (`README.md`): camelCase, lower-camel enum values, absolute media URLs. So `instruction_ar` is `instructionAr`, `book_ref` is `bookRef`, `multiple_choice` is `multipleChoice`. The backend sends each new template's shape, answer and marking rule before the app needs it; until then these are the app's guesses.

### Response `200`

The example is `assets/mock/lessons/lesson.json`.

```json
{
  "statusCode": 200,
  "message": "Data retrieved successfully",
  "data": {
    "id": "les_mock",
    "version": 1,
    "exercises": [
      {
        "id": "q1",
        "template": "multipleChoice",
        "instructionAr": "اختر الكلمة المناسبة",
        "prompt": { "en": "She ___ to school every day." },
        "options": [{ "id": "o1", "text": "go" }, { "id": "o2", "text": "goes" }],
        "answer": "o2",
        "hint": { "ar": "انتبه إلى الفاعل she" },
        "explanation": { "ar": "مع he/she/it نضيف s للفعل في المضارع البسيط." },
        "concepts": ["c_present_s"],
        "bookRef": null,
        "reviewOnly": false
      }
    ]
  },
  "error": null,
  "traceId": "0HN7…"
}
```

| Field | Type | Meaning | Used by the app today |
|---|---|---|---|
| `id` | string | The lesson | yes |
| `version` | int | The published version; an attempt counts for the version it was answered on (server doc §19.2) | yes, sent with each answer |
| `xpPerAnswer` | int? | What a right answer earns, from the panel's table (v1.0). None before then: the feedback shows no badge. Proposed: the package has no such field | yes |
| `speechPassPercent` | int | The share of words to hear in `repeatSentence`, after inheritance (server doc §17). Without it such a question is skipped | yes |
| `typoMinLetters` | int | How long a word must be for a slip of one letter (server doc §10.5). Without it none is accepted | yes |
| `explainEnabled` | bool | «اشرح لي» is on. A lesson of the server's has no such field: it comes from `system/config` ([explanations.md](explanations.md)) | yes |
| `exercises[].id` | string | Stable question id | yes |
| `exercises[].template` | string | `multipleChoice`, `imageChoice`, `listenChoose`, `fillChoices`, `wordOrder`, `matching`, `repeatSentence`, `listenWrite`, `fillTyped`, `sentenceOrder`, `spelling`; the rest of §20.6 as they are built. One the app doesn't know is left out | yes |
| `exercises[].instructionAr` | string | The line over the question | yes |
| `exercises[].instructionArAudio` | string? | Required for kids | not yet |
| `exercises[].prompt.en` | string | `multipleChoice`: the sentence with one `___`, or a whole question with none. `fillChoices`: with one `___` per blank. `imageChoice`: the word | yes |
| `exercises[].prompt.audio` | string | `imageChoice`: the word said (optional). `listenChoose`: the clip, which "Slower" plays at 0.75. The other templates: the right sentence said, for the feedback (optional; none hides its button) | yes |
| `exercises[].prompt.transcript` | string | `listenChoose`: what the clip says, for the feedback | yes |
| `exercises[].options[].id` | string | Stable option id | yes |
| `exercises[].options[].text` | string | English text of a text option | yes |
| `exercises[].options[].image` / `.alt` | string | A picture and its Arabic name for screen readers. WebP (S §22) | yes |
| `exercises[].options[].misconception` | string? | The concept a wrong option points to | not yet |
| `exercises[].answer` | string | The right option's id; `wordOrder`: the right sentence | yes |
| `exercises[].blanks[]` | `{answer, alternatives[]}` | `fillChoices`: what each blank takes, in order | yes |
| `exercises[].distractors[]` | `{text, misconception?}` | `fillChoices`, `wordOrder`: the extra cards; `errorCorrection`: the wrong corrections | yes |
| `exercises[].meaningAr` | string | `wordOrder`: what the guide says | yes |
| `exercises[].chips` | string[]? | `wordOrder`: the sentence as cards; with none, split by spaces | yes |
| `exercises[].alternatives` | string[] | `wordOrder`: other right sentences. Compared without case, punctuation or extra spaces | yes |
| `exercises[].source` | `{text, audio}` | `repeatSentence`: the sentence and its sound. The package may point at a sentence of the lesson (`sentence_id`): the server resolves it | yes |
| `exercises[].accepted` | string[] | `listenWrite`, `fillTyped`, `translation`: right answers, compared without case, punctuation or extra spaces (S §7.4). The first is shown to a learner who got it wrong | yes |
| `exercises[].typoTolerance` | bool | `listenWrite`, `fillTyped`, `translation`: accept one wrong letter in a long enough word | yes |
| `exercises[].prompt.baseWord` | string | `fillTyped`: the word in brackets after the blank | yes |
| `exercises[].sentences` | string[] | `sentenceOrder`: in the right order; the app shuffles them | yes |
| `exercises[].word`, `.image`, `.alt` | string | `spelling`: the word, its picture and the picture's Arabic name. The package points at the lesson's vocabulary (`word_ref`): the server resolves it. Proposed | yes |
| `exercises[].distractorLetters` | string[] | `spelling`: the extra letters | yes |
| `exercises[].prompt.ar` | string | `translation`: the sentence to translate | yes |
| `exercises[].prompt.tokens[]` | `{id, text}` | `errorCorrection`: the sentence's words, in order | yes |
| `exercises[].wrongTokenId`, `.correction` | string | `errorCorrection`: the wrong word and what replaces it | yes |
| `exercises[].character` | `{name, avatar?}` | `dialogueCompletion`: with no avatar the app shows the name's first letter | yes |
| `exercises[].lines[]` | `{speaker: "character", text}` or `{speaker: "student", blank: true}` | `dialogueCompletion`: the conversation, with one line for the learner | yes |
| `exercises[].title`, `.passage`, `.audio` | string | `reading`: the text. Server doc §20.6 has `title_ar`, but the design's title is English: proposed, and open | yes |
| `exercises[].questions[]` | `{id, prompt: {en}, options[], answer, hint?, explanation?}` | `reading`, 2 to 5: each is a step of its own, checked alone. `id` is the `questionId` of its answer, so it must be unique in the lesson | yes |
| `exercises[].prompt.en`, `.audio` | string | `speakAnswer`: the question and its sound. `criterion`, `modelAnswer` and `watchedConcepts` stay on the server | yes |
| `exercises[].kind` | string | `matching`: `text` or `image` | yes |
| `exercises[].pairs[]` | `{left, right}` or `{left, rightImage, rightAlt}` | `matching`, 3 to 5 pairs. `left` is the English word, unique in its question, and the pair's id. `rightAlt` is the picture's Arabic name for screen readers (server doc §20.6 has no such field: proposed) | yes |
| `exercises[].hint.ar` | string? | The hint. None hides the button. English words in it are shown strong | yes |
| `exercises[].explanation.ar` | string? | Why, for the feedback after a wrong answer; a paragraph per line | yes |
| `exercises[].reviewOrders` | string[] | `wordOrder`: orders that are neither known right nor plainly wrong, which go to the server to judge (design `Exercise Feedback`). Proposed, and open: see below | yes |
| `exercises[].concepts` | string[] | For the mistakes bank (v0.5) | not yet |
| `exercises[].bookRef` | `{page, exercise}`? | Imaar lessons tied to a book exercise | yes |
| `exercises[].reviewOnly` | bool | For the mistakes bank only: left out of the lesson | yes |

The top of a lesson also says where it sits, so its end can show that offline (design `Lesson Complete`). All proposed, and all optional: what is missing isn't shown.

| Field | Type | Meaning |
|---|---|---|
| `title` | string | The lesson's name |
| `alreadyCompleted` | bool | The learner had finished it before |
| `unit` | `{number, title, lessons: [{id, kind, done}]}` | The unit's chain. `kind`: `vocabulary`, `interactiveVideo`, `grammarVideo`, `interactiveText`, `conversation`, `unitReview` |
| `next` | `{kind, lessonId?, lessonKind?, scenarioId?, title?, unitNumber?}` | What comes after. `kind`: `lesson`, `unitReview`, `unit`. A conversation's `scenarioId` opens its «تحدّث» scenario, as a unit's lesson has it. None at the end of a track |

A grammar lesson also has `content`, and `bookRef` for one tied to a book (design `Grammar Video`, S §8.1). All proposed.

| Field | Type | Meaning |
|---|---|---|
| `content.kind` | string | `grammarVideo` |
| `content.requiredWatchPercent` | int | Of the video really watched, from the panel. Required |
| `content.exercisesOpen` | bool | The server lets the learner on without watching, as when the video is gone for good (S §8.1) |
| `content.questionsEnabled` | bool | By track, level and lesson; never for kids |
| `content.teacher` | `{name, initial?}` | The dev server's `presenter {displayName, initial}`, put in this shape. No picture (the backend's note N-9): the circle shows `initial`, else the name's first letter |
| `content.video` | object? | None: a lesson with no video, whose exercises are open from the start |
| `content.video.id` | string | Changes when the video is replaced: the learner starts it over |
| `content.video.durationSeconds` | int | |
| `content.video.cover` | string? | |
| `content.video.sources[]` | `{quality, url, sizeMb?}` | `quality`: `auto`, `low`, `medium`, `high`. HLS or MP4; the app reopens at the same place when it changes |
| `content.video.captions[]` | `{fromMs, toMs, ar}` | The panel's VTT file, already read, so the phone has no parser to keep |
| `content.summary` | `{ar, table[], examples[]}` | Required. `table[]`: `{left, right: [part]}`. `examples[]`: `{en: [part], ar, audio?}`. A part is `{text, strong?, marked?}` |
| `content.watch` | as below | What the server last heard, from any phone |

A vocabulary lesson has `vocabulary` (design `Vocab Lesson`, S §8.5): its cards, browsed before its exercises. All proposed.

| Field | Type | Meaning |
|---|---|---|
| `vocabulary.words[]` | `{id, word, pos?, ar, image?, audio?, example}` | In order. `pos`: `noun`, `verb`, `adjective`, `adverb`, `phrase`; another shows no badge. With no `image` the card shows the word's first letter. `audio` is said once as the card shows |
| `…example` | `{tokens[], ar, audio?, highlight[]}` | `tokens[]`: `{id, text, startMs?, endMs?}`, punctuation stuck to its word. `highlight`: the ids of the tokens that are the word, several for a phrase. With no times, the mark follows the sound by the tokens' letters |

An interactive text and an interactive video both have `reader` (designs `Interactive Text`, `Interactive Video`, S §8.2–§8.4): the same sentences and spans, with a sound or a video as the time. All proposed.

| Field | Type | Meaning |
|---|---|---|
| `reader.audio` | `{url, durationMs}` | A text's whole sound. Required with no `video` |
| `reader.video` | `{id, durationSeconds, sources[], cover?}` | A video, as in a grammar lesson: replacing it means a new `id`. The word timings are in this video's time |
| `reader.requiredWatchPercent` | int | With `video`: how much really watched completes it, from the panel (default 80, S §7.6). Required |
| `reader.defaultSpeed` | number | With `video`: the speed it opens at, from the panel, as 0.75 for kids. Default 1 |
| `reader.watch` | `{videoId, positionSeconds, watched[]}` | With `video`: as the server last heard, from any phone |
| `reader.sentences[]` | `{id, ar, words[], image?, imageAlt?, speaker?, shadowing?, waveform?}` | In order. `speaker`: shown above the sentence, in every way of showing it. `shadowing`: practised after the text; with none, the text goes on to the exercises | `waveform`: its sound's loudness, 0 to 1, for «قارن»; with none, the words' timings draw it. A video's sentence's `image` is its still for shadowing
| `reader.shadowingMode` | `repeat`, `together` or `hidden` | How shadowing starts, by the learner's level: `repeat` for Pre-A1, A1 and kids, `together` from A2 (S §9). The learner's own choice then stays on the phone. Default `repeat`. The server's lesson carries none: the app picks by the level home shows (`shadowingAt`, FR-A11-01) |
| `reader.sentences[].words[]` | `{id, text, startMs, endMs, gloss?}` | Punctuation stuck to its word (`leave.`). `gloss`: its meaning when it is in no span; with none, pressing it shows nothing, as no AI is asked |
| `reader.spans[]` | `{id, sentenceId, wordIds[], kind, base, ar, note?, noteExample?}` | `kind`: `word`, `phrasalVerb`, `idiom`. Words side by side or not, in one sentence, and no word in two spans. `noteExample[]`: `{text, strong?}`, shown under the note |

`aiReviewEnabled` (top level, bool) says whether the AI may judge in this lesson, by the track's settings and the learner's age: with it off, or absent, the app leaves out `speakAnswer` questions, uncounted (S §16.2). Proposed.

A question the app can't read is skipped and logged, so it can't leave the learner stuck on the lesson; a lesson with no readable question is a failure with a retry.

**Open with the backend team:**
- Judging word orders with AI. The design sends some orders to AI, but S §16 and server doc §19.5 list no such use: they accept saved alternatives only (S §7.3). The app does what the design shows; with no `reviewOrders` nothing is ever sent.
- A reading's title: `title_ar` in the package, English in the design.
- Whether a question the app skipped still counts towards completing the lesson (it must not).
- English instructions and hints: the package has only Arabic, so both app languages show Arabic (S §7.1 says "Arabic instructions"), read right to left.
- The order of options is shuffled on the phone, per account and question (S §7.1), so the server must send them in any order and needs nothing for this.

### A kids' lesson (`kids`)

In kids mode (S §13), a lesson comes with `kids`: its screens in order, the words it teaches, and the guide's recorded lines. Its questions stay in `exercises` as any lesson's, answered and completed the same way (the sync, `complete`); a `question` screen names one by its `id`. Proposed, from designs `Kid Lesson` and `Kid Media`.

```json
"kids": {
  "voice": { "praise": "…/praise.mp3", "tryAgain": "…/try_again.mp3", "leave": "…/leave.mp3", "done": "…/done_six_words.mp3" },
  "words": [{ "word": "apple", "image": "…/apple.svg", "ar": "تفاحة", "audio": "…/apple.mp3" }],
  "steps": [
    { "kind": "word", "id": "k_word", "instructionAudio": "…/in_word.mp3", "word": { "word": "apple", "image": "…", "ar": "تفاحة", "audio": "…" } },
    { "kind": "letter", "id": "k_letter", "instructionAudio": "…", "letter": "A", "video": "…/letter_a.mp4", "videoMs": 4600, "audio": "…/letter_a.mp3", "words": [{ "word": "apple" }, { "word": "ant" }] },
    { "kind": "question", "id": "kq_letter", "instructionAudio": "…/in_choose_letter.mp3" }
  ]
}
```

| Field | Meaning |
|---|---|
| `voice` | «أحسنت!», «حاول مرة أخرى», «تريد أن تخرج؟» and the end's «رائع! تعلّمت ست كلمات جديدة», recorded |
| `words[]` | The lesson's 5 or 6 words, pictured at its end; a matching word alone says itself from here |
| `steps[].instructionAudio` | The screen's Arabic instruction (`instruction_ar_audio`), played by itself; pressing the guide plays it again |
| `kind: word` | «بطاقة الكلمة» (Starter 2): its picture, the word and its voice, said after the instruction |
| `kind: letter` | «بطاقة الحرف» (Starter 1): the capital (the small one is shown beside it), its video and its length in ms in case the player can't tell, its voice, and two words that start with it |
| `kind: question` | One of `exercises`: `listenChoose` with letters (`text`) for «اسمع واختر الحرف», `imageChoice` for «اسمع واختر الصورة», `matching` with pictures for «طابق». No check button: pressing answers. The first answer to each goes through the sync, so the server records a mistake on its concept without a word to the child |
| `kind: story` | «قصة مصوّرة» (S §13.3): `pages[]` of `{image, audio, words[{text, startMs}], marked[]}`. Each page is told with its words lit from `startMs`; a `marked` word (a `words[]` entry, matched by its letters) is underlined and opens its card: picture and voice, no text. The child turns the pages, or lets them turn; past the last, a star |
| `kind: song` | «أنشودة»: `video`, `videoMs`, `pictures[]` drawn over it, and `lines[]` of `{words[{text, startMs}]}` lit with the video's own clock. It opens at 0.75, «عادي» plays at 1; no translation. «غنِّ مرة أخرى» starts it over, «التالي» gives the star |
| `kind: dialogue` | «حوار مكتوب»: `character` (a word: name and picture), `opening`, `closing` and each of `replies[]` `{word, answer, echo}`, every line `{en, audio}`. The child picks a reply by its picture, the character answers, then the child says `echo` (`echoInstructionAudio` asks for it) and any try earns the star before `closing` |
| `kind: speak` | «كرّر بعدي»: a `word`, its model said after the instruction; the child's try is never judged (S §13.2), it earns the star |

The voice isn't sent or kept: the phone's speech engine only tells the app that the child spoke (D-088).

The end shows the stars this run earned, graded on the phone by the keys as the server counts them (B-36, [home.md](home.md)): its questions answered right the first time over all of them, in halves, one star at least; a «كرّر بعدي» isn't a question. Whole stars fill one by one, then the half. Played again, the end shows the new run's, while the map keeps the best. A screen that can't be read is left out; with none, the lesson can't be shown.

**A lesson of the server's** comes with no `kids`: the phone builds it from the lesson (`server_kid_lesson.dart`), for every lesson, and a kids' track opens it (`lessonPath`); no other screen reads it. Read from the dev server's kids' track (`test/fixtures/api/app_map_kids.json` and `app_lesson_kids_*.json`, 2026-12-18):

| The server's | On the kids' screens |
|---|---|
| `grammar_video` with `card: letter` (N-31) | `kind: letter`: `letterCard.upper` and `lower`, its `audioMediaId`, and its 1 to 4 `words[]` (`text`, picture, sound), the letters of each `highlight {start, length}` lit; a word with no picture is left out |
| `vocabulary` | a `kind: word` card for each of `items[]` with a picture, its `introAudioMediaId` said first as the card's instruction, then `wordAudioMediaId` |
| `interactive_text` | `kind: story`: a page for each sentence, its `imageMediaId`, its sound the lesson's `media` from `startMs` to `endMs`, its tokens lit from the page's start; each word of a span opens its card: the page's picture, the span's `textAr`, and the span's stretch of the sound. A text with a sentence unpictured is a learner's, and has no story |
| `interactive_video` | `kind: song`: a line for each sentence, its tokens lit on the video's clock from their `startMs`, the video's `durationMs`, and its `posterMediaId` filling the video's place before it plays. The video has no address in the lesson: it is asked for (`…/video`) as the child presses play, as the learners' player does, at 0.75 first; one that can't be had ends the song. Its watching isn't sent: an interactive video completes by its questions |
| `multiple_choice`, `picture_choice`, `listen_choose`, `matching` | `kind: question`, in the lesson's order, its `instructionAudioMediaId` as its instruction |

The end pictures the letter's words or the lesson's own. The guide has no recorded lines from the server (`voice` empty), and most questions none of their own, so those screens are silent. A question with no sound to ask with shows its words in the kids' letters, with no speaker; a matching in words shows its meanings where the pictures go (`ASSUMPTION(design)`). Not drawn yet, so left out, their questions shown: a rule's card (`card: rule`) and the written dialogue (`conversation`); and a question of any other template, which keeps its lesson from completing (STATUS D-133).

### Errors

The common errors (`README.md`). With an unknown lesson, `404`.

## `GET /api/v1/app/units/{unitId}`

A unit's screen (S §6.2, §13.5, §14): what it teaches and its lessons in the panel's order, however many and of whatever kinds. The phone keeps the last few for offline. The server has no such call: there a unit is read from its level's map ([home.md](home.md)) and put in this shape, which is the app's own, from design `Unit`, and which mock mode serves. Mock: `assets/mock/units/<unitId>.json`.

```json
{
  "id": "unit_gen_a2_03",
  "number": 3,
  "title": "يوم في المزرعة",
  "levelLabel": "A2",
  "cover": "https://…/farm.webp",
  "kidsMode": false,
  "ordered": true,
  "goals": ["تصف يومًا في الريف", "تستخدم المضارع البسيط للعادات"],
  "concepts": [{ "id": "c_present_simple", "name": "المضارع البسيط" }],
  "bookPages": null,
  "titleAudio": null,
  "lockedBy": null,
  "next": { "id": "unit_gen_a2_04", "number": 4, "title": "في السوق" },
  "lessons": [
    { "id": "les_voc", "kind": "vocabulary", "title": "كلمات المزرعة", "minutes": 5, "done": true },
    { "id": "les_chat_box", "kind": "conversation", "title": "الصندوق القابل للكسر", "minutes": 5, "done": false, "scenarioId": "sc_fragile_box" }
  ]
}
```

| Field | Meaning |
|---|---|
| `number`, `title`, `levelLabel` | «الوحدة 3», its title, and the level's short name on the badge («A2», «الصف 7», «Starter 2») |
| `cover` | The unit's cover from the panel, wider than tall; it moves slower than the page as it scrolls |
| `kidsMode` | The effective setting: a grid of picture cards with stars, and no goals or grammar |
| `ordered` | The effective «ترتيب إلزامي» setting proposed for the panel: lessons open one after another; `false` (Emar) opens them all and suggests the first left. Default `true` |
| `goals` | «ستتعلّم أن…», open on the learner's first visit and folded after (kept on the phone) |
| `concepts[].name` | «قواعد الوحدة»: the concepts the unit targets |
| `bookPages` | `{from, to}` in the student's book (Emar), or `null` |
| `titleAudio` | Kids: the unit's name, said by the guide when the screen opens and when it is pressed; none, no speaker. Against the server, the map's `nameAudioUrl` ([home.md](home.md)) |
| `lockedBy` | `{id, number, title}` of the unit to finish first, or `null`: the lessons show locked as a preview, with «أكمل الوحدة 2 لتفتح هذه الوحدة» |
| `next` | The next unit, for «الوحدة التالية» once every lesson is done |
| `lessons[].kind` | One of the lesson kinds of `complete` (`vocabulary`, `interactiveVideo`, `grammarVideo`, `interactiveText`, `conversation`, `unitReview`); another shows with the general icon and opens as exercises. A kids' unit opens each as a kids' lesson, but its `unitReview`, which opens the unit's test as any other |
| `lessons[].minutes` | Its estimated length, from the media and the questions or written in the content |
| `lessons[].page` | Its page in the book (Emar) |
| `lessons[].done`, `starHalves` | Completed, and its best run's stars in halves (kids, 0 to 10, [home.md](home.md)). Against the server, from the map's `best` |
| `lessons[].image`, `audio` | Kids: its card's picture, its kind's icon with none, and its name said when a locked card is pressed. Against the server, the picture is the map's `pictureUrl`, and no name is recorded |
| `lessons[].scenarioId`, `ai` | A conversation lesson is that «تحدّث» scenario, and opens it; `ai` marks it ✦. Against the server the scenario's id is the lesson's, and `ai` is the map's `features.aiConversation` with the panel's switch on ([talk.md](talk.md)) |
| `lessons[].resume` | `{question, share}`: where it stopped on another phone. The phone's own place, and a completion still on its way, come first |

The current lesson is the first not done; `unitReview` waits until every other lesson is done («تُفتح بعد إكمال الدروس»). Offline, only lessons kept on the phone open («يمكنك متابعة ما بدأته فقط»). A lesson that can't be read is left out; with none, the unit can't be shown.

## `POST /api/v1/app/lessons/{lessonId}/answers/review`

Asks the server to judge an order in `reviewOrders`, with `{attemptId, lessonVersion, questionId, answer, hinted}`, while the learner waits. `200` with `{ "correct": true }`. On any failure the learner reads "we'll check it later, and it won't count as wrong", and the server judges it when it can (S §16.3). Proposed.

## `POST /api/v1/app/lessons/{lessonId}/words`

The star. **Live** as `{itemId, saved}`, which a reader of the server's sends ([practice.md](practice.md)). A reader's span and a vocabulary card of the server's both send it. What follows is the app's own earlier shape, which only the mock's lessons still send, kept on the phone and sent like an answer.

```json
{ "spanId": "turnoff", "saved": true, "base": "turn off", "kind": "phrasalVerb", "ar": "...", "note": "...", "sentence": { "en": "...", "ar": "..." } }
```

Saving sends the span whole, so changing it in the panel later doesn't change what was saved (S §8.2). From a video, `sentence` also has `videoId`, `startMs` and `endMs`, the moment to find it again (S §8.4). Taking it back sends `{spanId, saved: false}`.

A vocabulary card sends `wordId` instead of `spanId`, with `base` its word, `kind` its `pos`, and `sentence` its example; taking it back sends `{wordId, saved: false}`.

## Shadowing's bests (live)

The backend's note B-24b (2026-11-27), tried on the dev server (2026-12-01): `test/fixtures/api/app_shadowing_bests.json`, `app_sync_shadowing_practices.json`. The server keeps one row for each learner, lesson and sentence: the most of its words heard (`bestHeard`, the earliest on a tie) and how many the last time (`lastHeard`).

**`GET /api/v1/app/shadowing?lessonId=`** gives a lesson's rows in `items[]`, `{lessonId, sentenceId, wordCount, bestHeard, bestAt, lastHeard, lastAt}`; with no `lessonId`, all the learner's; a lesson with none, an empty list. The app asks for a lesson's as its shadowing opens, and for a shadowing question's as the lesson its sentences are from. A first try here is set against `lastHeard`, for «أفضل من محاولتك السابقة (4 ← 6)», on any phone and after a new install; a row whose `wordCount` isn't the sentence's (the team changed it since) counts for nothing. With none to be had the line simply doesn't show.

**A row is written two ways.** A `shadowing` question's answer writes its sentences' rows by itself, and the reply names them in `shadowingBests`; a `repeat_sentence` writes none. A try outside the questions, in the shadowing after a reader (6.10), goes in the sync's `shadowing` list beside `attempts`:

```json
{ "sentAt": "2026-12-01T16:40:56.000Z", "attempts": [],
  "shadowing": [ { "practiceId": "98a63f98-…", "lessonVersionId": "01a2160b-…", "itemId": "s2",
                   "heard": [0, 1, 2, 3], "practicedAt": "2026-12-01T16:40:36.000Z" } ] }
```

| Field | The app |
|---|---|
| `practiceId` | A UUID made when the sentence is left; the same on every send, and sending it again answers `accepted` with the same row (tried) |
| `lessonVersionId` | The reader's `versionId`, as the learner saw it; a saved sentence's, the version it was saved from |
| `itemId` | The sentence's id (`s2`). A span's id (its sentence, whose row it is kept in) and a vocabulary word's (its example, kept under the word's own id) are taken too: the app sends them for the saved sentences ([practice.md](practice.md)) |
| `heard` | The places from 0 of the sentence's words heard on the sentence's best try of that visit, each once. Nothing said leaves the phone |
| `practicedAt` | The phone's clock, corrected by `sentAt` as an answer's |

Each gets a result, in their order: `{practiceId, status, best, error}`, `best` being the sentence's row after the whole batch. `rejected` is `shadowing.sentence_unknown` (the version has no such sentence), `shadowing.heard_invalid` (a place twice, or outside the sentence), `shadowing.lesson_unknown` (no such version, or a track not joined) or `validation.failed`; one bad try doesn't stop the others. Up to 200 in a batch, beside up to 200 answers. The app sends one sentence's try at a time, as it is left, kept on the phone until it goes; one refused is logged and not sent again. It reads no result: the rows are asked for when shadowing next opens.

## `POST /api/v1/app/lessons/{lessonId}/shadowing`

The app's own earlier call, which only the mock's lessons still send: a sentence's best shadowing, sent once the learner leaves it, kept on the phone and sent like an answer. Proposed; the server's is above.

```json
{ "sentenceId": "s1", "heard": 6, "total": 8 }
```

The server keeps the best for each sentence (S §9), and gives points by its accepted share (default 70%). It is never a mistake. The learner's voice is never sent.

## `POST /api/v1/app/lessons/{lessonId}/content-done`

`{lessonVersion}`, once the end of a text is reached or the last vocabulary card passed, which is what completes them (S §8.3, §8.5). Kept on the phone and sent like an answer, and safe to repeat. Proposed.

## `POST /api/v1/app/lessons/{lessonId}/watch`

How much of the video was really watched, kept on the phone and sent like an answer. Only the latest counts, so a newer one replaces any still waiting. Proposed.

```json
{ "videoId": "vid_1", "lessonVersion": 1, "positionSeconds": 134, "watched": [[0, 120], [200, 214]] }
```

Both a grammar lesson and an interactive video send it. `watched` is `[from, to)` in seconds, counted from what played: moving the bar adds nothing. The server should take the union, and decide completion from it (S §7.6).

## The learner's questions to the teacher

Under a grammar lesson's video: [student-questions.md](student-questions.md).

## `POST /api/v1/app/lessons/{lessonId}/complete`

A lesson of the server's has no such call: the server completes a lesson by its answers and says so in the sync's reply. So its end only waits for its answers to be with the server, then shows the phone's own numbers, which the server's markings have set right as they came; with answers still on the phone it says they are kept, and tries again when the connection returns. Points, the goal and the streak aren't the server's to give yet (STATUS D-123). What follows is proposed, for the mock's lessons.

The last question is done. Sent after the lesson's answers, and returns the official numbers (S §7.6). Proposed.

```json
{ "completionId": "6f1c8f60-0000-4000-8000-000000000002", "lessonVersion": 1, "seconds": 420 }
```

`completionId` is the same on every try, and a repeat must answer the same numbers. When the server can't be reached the completion waits on the phone with the answers, and goes when it can; the screen shows "counted when online", and the numbers reach the learner later (Home).

| Response field | Type | Meaning |
|---|---|---|
| `xp` | int? | Points earned. None: no points shown. A lesson done again follows the server's table |
| `firstTry` | `{right, total}`? | The first answer of each question, without skipped speech questions. None: as the phone counted |
| `seconds` | int? | The lesson's time. None: as the phone counted |
| `pendingReviews` | int? | Questions waiting for AI, not counted as wrong |
| `wordsSaved` | int? | Words this lesson saved; «اعرضها» opens «كلماتي». A server lesson's are its stars in the word bank |
| `concepts` | string[] | Up to two to review, by their Arabic names from the panel |
| `goal` | `{before, now, target}`? | Minutes today. `target` from the panel |
| `streak` | `{before, now}`? | Days in a row |
| `unit`, `next` | as in the lesson | The chain and what comes next, now that this one is done |
| `replay` | bool? | Done before: the title says "reviewed" and the chain stays |

Open with the backend team: what counts as completing a lesson with content before its exercises (S §7.6: 80% of a video and so on) is the server's, and needs the watching reported somewhere; no endpoint exists for that.

## `POST /api/v1/app/speak-answers`

The learner's own words on a `speak_answer` question, judged by the server's AI while they wait: `{sentAt, attempt}`, `attempt` being the sync's own (below), and the answer is the sync's too. Only the words are sent, never a recording. The app holds no AI key (S §16.3). The dev server has the judging on since 2026-12-16 (`aiEnabled.grading`); a guest has none. Three answers were judged there on 2026-12-17 with a full test account (`app_speak_answer_right`, `_off_topic`, `_concepts`): each came back `graded` at once, the right one with a note and 2 points, the two off the question with a note, one with a `betterEn` and one with its `concepts`. The app shows a better form only with an answer (below); one under an answer off the question isn't shown (STATUS D-148).

Its result's `evaluation` is `{state, reason, noteAr, betterEn, concepts[], gradedAt}`; `concepts` isn't read.

| Result | The app |
|---|---|
| `isCorrect: true` | «أجبت عن السؤال», with the note and the better form where they are, and moves on |
| `isCorrect: false` | «لم تجب عن السؤال» with the note: another try or a skip, and the question stays. Another try is another answer of the same run |
| `pending_ai`, or an evaluation still `pending` | "We'll check it later, and it won't count as wrong", and moves on. The server has the answer: its judging is asked for with the sync (`lastSyncAt`) |
| `ungradable`, for `daily_limit` | The day's allowance is over: skipped, uncounted |
| `ungradable` for any other reason, or `rejected` | «تقييم هذه الإجابة غير متاح»: skipped, uncounted |
| Any failure | As `pending_ai` to the learner. The answer is kept and goes through the sync, under the same `clientAttemptId` |

A result judged later comes in the sync's `graded[]`. An in-app notice at the first sync after it is all the backend expects (2026-12-16): no push, no new field. The app doesn't show one yet (STATUS D-148).

## `POST /api/v1/app/sync` (live)

The answers kept on the phone, together. An answer is marked on the phone at «تحقق», kept in a queue under a new id, and sent when the phone can; the server marks it again on the version the learner saw, and keeps it once however often it comes. An answer the server has no shape for is neither kept nor sent, as it would be refused. Nothing of the placement test goes here.

```json
{ "sentAt": "2026-11-20T14:00:05.000Z",
  "attempts": [ { "clientAttemptId": "…", "lessonVersionId": "…", "questionVersionId": "…", "runId": "…",
                  "answer": { "optionId": "a" }, "hintsUsed": 0, "clientCreatedAt": "2026-11-20T14:00:00.000Z" } ] }
```

| Field | The app |
|---|---|
| `clientAttemptId` | A UUID made at «تحقق», the same on every send |
| `lessonVersionId`, `questionVersionId` | The lesson's and the question's `versionId`, as the learner saw them. An old version is always taken, so a changed lesson never empties the queue |
| `runId` | A UUID for one go at the lesson: made with its first answer, kept through a stop, and new once the lesson is finished. The server tells a first try by it |
| `answer` | One field: `{optionId}`, `{gaps[]}` (each card's text as it came), `{chips[]}` (as placed), `{pairs[]}`, and for the later templates `{text}`, `{sentences[]}`, `{heard[[]]}`, `{wordIndex, optionId}`, `{choices[]}`, `{text, typed}` or `{skipped: true}` |
| `hintsUsed` | 0 to 10. The app has one hint a question: 1 when it was opened |
| `clientCreatedAt`, `sentAt` | The phone's clock in UTC, ending in `Z`; the server corrects a wrong clock by `sentAt` |
| `lastSyncAt` | The `serverTime` of the reply before, as the server wrote it, and only while a spoken answer waits for its judging: `graded` then has what was judged since. With no answer to send, one request goes to ask only that. The dev server takes it, and refuses one that isn't a time (`400`, 2026-12-14) |

**A matching.** The app corrects each pair as it is made (S §7.3), so its pairs always end right, while the server marks one whole answer and refuses one where a place is used twice (`question.answer_invalid`, checked on the dev server). So with no mistake the key goes; with one, the word's first wrong try goes as its two pairs changed over, each pair once at most, then the key, one millisecond later in the same run under an id of its own: the server counts the first wrong and gives the second `laterCorrect` (the backend, 2026-12-15; at the same moment it would count the key as the first try). The server orders a run's answers by the corrected time, then their arrival, then their id, so two equal times in one batch fall either way: the app never sends two, and a millisecond apart is enough (the backend, 2026-12-16). The key's marking isn't taken on the phone, where the question stays wrong at the first try. Its sheet says «أكملت المطابقة» either way, and with a mistake names under «أخطأت فيها أول مرة:» each pair missed at the first try, its word and what goes with it (a picture by its name), with the points of `laterCorrect`.

`200`, with one result for each answer, in their order:

```json
{ "attempts": [ { "clientAttemptId": "…", "status": "accepted", "attemptId": "…", "isCorrect": true, "error": null } ],
  "lessons": [ { "lessonId": "…", "state": "completed", "best": { "firstTryCorrect": 6, "questionCount": 6 } } ],
  "units": [], "levels": [], "serverTime": "…" }
```

| `status` | The app |
|---|---|
| `accepted` | Takes it off the phone. Where `isCorrect` differs from the phone's marking, the lesson's count takes the server's, with no word to the learner |
| `duplicate` | The same: the reply carries its first marking |
| `rejected` | Takes it off the phone and logs `error.code`: `validation.failed`, `lesson.version_unknown`, `enrollment.not_found`, `question.version_unknown` or `question.answer_invalid` |
| `pending_ai` | Takes it off the phone, and remembers it: its judging comes in a later reply's `graded[]` (`{clientAttemptId, isCorrect, evaluation}`), and the lesson's count takes it then, or leaves the question out when it can't be judged |
| Any other | Takes it off the phone, keeps its own marking, and logs it |

An answer the reply doesn't mention stays for the next send. `lessons`, `units` and `levels` say what the answers completed and opened; the app doesn't read them, as home and the unit ask the map again when the learner comes back ([home.md](home.md)). Fields it doesn't know are ignored.

When the request fails whole, the server keeps nothing:

| Answer | The app |
|---|---|
| No connection, a timeout, `5xx`, `429`, `409 content.duplicate` | Keeps the answers as they are and tries again by itself after 2, 4, 8, 16… seconds, up to 5 minutes, at a random point in the second half of each wait, or after `Retry-After` when the server gives one |
| `401` | The token is renewed and the request sent again, as everywhere |
| `400 validation.failed` | `details[].field` names what couldn't be read by its place in this request (`attempts[3].clientCreatedAt`): those answers are dropped, logged with the `traceId`, and the rest sent again. When it names anything else (`sentAt`, `attempts`), the request itself is wrong: it is logged, and no answer is sent again until the app restarts; none is thrown away |
| `413 sync.batch_too_large` | The batch is halved |
| `404 user.not_found` | The account was deleted while its token still works: the session ends, and what the phone kept for it goes |

When it is sent: as each answer is checked, when the app opens with a session, when the connection returns, when a lesson ends, and every 3 minutes while the app is open. One send at a time, the oldest answers first, 200 at most in a request.

Each answer is kept under its account's id (`user.id` of the sign-in's `TokenResponse`), apart from the account's other data, so that signing out or in clears neither (the backend's note B-28, 2026-11-23). Only the account in use sends its own: the server keeps an answer for the token's owner, so another learner's waits on the phone until they sign in again. Signing out tries to send first (5 seconds at most), then keeps what is left. A session that ended (`401 auth.refresh_token_invalid`) and a trial account keep theirs too. The phone forgets an account's answers in two cases only: a guest who signs out, as the server deletes its account and answers (B-09), and `404 user.not_found`. An answer kept before answers had an owner goes with whoever is signed in. Nothing goes in the request but `sentAt`, `attempts` and `lastSyncAt`.

## `GET /api/v1/app/preview/lessons/{externalId}` (live)

A lesson as an author last saved it, for a panel account (an admin or a teacher) to see on a phone before it is published: the panel's «معاينة على الهاتف» (the backend's note N-8; design batch 3 of 2026-11-29, rows 12 to 17). Its link is `https://engleazia.com/open/<externalId>`, the lesson's id in the panel (`demo-gen-a1-u03-l02`); the app's route is `/open/:externalId`, open to any account. The link is `LessonDto.previewUrl`, and the domain's `assetlinks.json` is published for the app (the backend, 2026-12-17); an author's account is an `Admin` or a `Teacher`.

- **The answer** is `LessonPreviewDto`: the lesson's shape (above), with no `trackId` and with `preview {savedAt, skippedQuestions[{position, code}]}`. It is read by the lesson's reader, with `system/config`'s numbers as a lesson is, and opens by its `type`, on the kids' screens where its `kidsMode` is true (N-42). `hiddenQuestionCount` isn't read (ADR 24).
- **Nothing of it is kept or sent**: no answer, no progress, no points, no saved word, no report and no «اشرح لي» (`PreviewingLessonRepository`). What the server alone judges isn't judged: a word order waits as judged later, a spoken answer shows the assistant away. Its end shows the run's counts with no points. A video's address is asked as a lesson's is, `GET /app/lessons/{lessonId}/video`, by the lesson's id, which gives a draft none (question 15).
- **The bar** over every screen while it is open: «معاينة: مسودة، لا تُحفظ إجاباتك», «آخر نسخة محفوظة: اليوم 4:43 م» (or its date), and a line for each question left out, «السؤال 3 لم يكتمل», or «لا سؤال مكتمل بعد في هذا الدرس» when none is finished. Back on the link's page, «افتح آخر نسخة محفوظة» asks for it again.
- **Refusals**: an account that isn't the panel's is `403 auth.forbidden`, whether the lesson exists or not (seen on the dev server with the full test account, `test/fixtures/api/app_preview_lesson_forbidden.json`). The page says «هذا الحساب لا يعاين الدروس. ادخل بحساب اللوحة», and «ادخل بحساب آخر» signs a member out first; a guest isn't signed out, as it is the phone's own. Signed out, the call is `401`: the app asks nothing and says to sign in with the panel's account, then open the link again. `404` is «الدرس غير موجود. ربما حُذف أو تغيّر معرّفه».
- **Never seen answering**: the app's accounts on the dev server are learners'. `app_preview_lesson.json` is the document's shape on a real lesson. `position` counts from 1, as the panel numbers questions; a preview never has a `versionId` or `versionNo`, and opens as version 0 (question 15).

## Answered by the backend (2026-11-23)

- A matching sent as its two pairs changed over is right: the server marks the whole `pairs`, a valid swap counts as wrong at the first try, and the mistake goes on the question's concepts. A list short of a pair is `400 question.answer_invalid`.
- `forms`: each row has two or three cells, the same number in every row, and none is a heading. The first is what the team writes, usually who (`I / you / we / they`); `[ ]` marks the letters the rule is about.
- A lesson completes when every question of its version is answered in one `runId`. Since then the server leaves out the questions of a template newer than the app (`hiddenQuestionCount`, by `X-App-Version` against `system/config`'s `templateMinVersions`; [README.md](README.md)), where it had said it would ask for an update (`426`); how a lesson with hidden questions completes isn't said (question 8).
- Word orders are marked by saved alternatives only, with no AI, so `reviewOrders` and `answers/review` aren't needed; nor is `complete`, as the sync completes a lesson and says so in `lessons`.
- The questions to the teacher are private, a learner seeing only theirs and the replies (v1.0).

## Answered by the backend (2026-11-29)

- A lesson's video: its captions, its qualities, how long its address lasts, and when watching completes a grammar lesson, all under "A lesson's video" above and tried on the dev server.
- Carrying on from another phone, and a reader's place: under the resume above. The run is carried on; a text's place isn't yet (STATUS D-137).
- **Hidden questions:** a lesson completes by the questions shown to the version of the app that sent the answers, and `best.questionCount` counts those. A lesson completed stays so after the update (the backend's rule R120). The backend suggested a line in the lesson when `hiddenQuestionCount` is above 0, «حدّث التطبيق لترى 3 تمارين جديدة»; the owner chose instead that an update is asked for by the version policy alone, the reminder on home and the update screen (ADR 24), which the backend agreed to (2026-11-29): `hiddenQuestionCount` stays in the answer, unread. So the app shows no line.
- **Every question hidden** (the backend, 2026-11-29): the lesson comes with `questions: []` and `hiddenQuestionCount` above 0. It doesn't complete in that version, as no answer can be given and none counts (R229), so nothing goes to the sync for it, and in a track taken in order **the lesson after it stays locked** until the learner updates; then its questions come and it completes as any. A unit's test the same: no questions, nothing to hand in (R230). **The server is to change this** (the backend's second answer, 2026-11-29): a lesson of which a version can be shown no question won't be in that version's map at all, the lesson after it opening when the one before is done and the unit completing without it; a unit's test the same (`units[i].test` null); after the update the lesson shows in its place as a new one. No field changes: the map comes without the lesson. That change was merged on 2026-12-01 (the backend, 2026-12-04), and the app has nothing of its own for it. At `0.4.0` no template is hidden by the settings as they are, so no such lesson exists for the app; hiding works again if an admin raises a template's version or a new template comes. The lesson's own call still answers `200` with `hiddenQuestionCount`. Not seen: the dev server has no lesson of new templates only. None such on the dev server at `0.2.0` (tried 2026-11-29: «He plays, she works» sends 1 of 5, «Spell the farm words» 1 of 4).
- **The rest is live on the dev server**, its shapes in Scalar and its notes sent (2026-11-29: the word bank N-5, the written templates B-24a with their marking cases, the spoken ones and shadowing B-24b, the day's review B-35, the vocabulary lesson N-1c, and the mistake bank B-34): the word bank (`GET /app/word-bank`, `POST /app/word-bank/reviews`, `DELETE /app/word-bank/words/{wordId}`, and `POST /app/lessons/{lessonId}/words` with `saved: true/false`), the six templates of `0.4.0` (`listen_write`, `gap_typing`, `sentence_order`, `shadowing`, `repeat_sentence`, `spelling`) with `typo` in the sync's result and `typoMinLetters` in `system/config`, shadowing (`shadowing` in the sync, `GET /app/shadowing?lessonId=`), `GET /app/review/today`, and the vocabulary lesson (`content` of `type: "vocabulary"`). The app reads them all; of the mistake bank, all but its silent concepts (STATUS D-141).

## Answered by the backend (2026-12-15)

- **A matching** is marked whole by its first try, as every question in parts (several gaps, ordering words, a text), which «5 من 6 من أول محاولة», a child's stars and a unit test's share rest on. It isn't counted pair by pair, its words don't go to the mistake bank, which goes by concept, and its result has no pair's own marking. A mistake goes as above, then the key; a unit's test sends one answer, as it does.
- **The templates of `0.5.0`** are on the dev server: General A2, unit 1, lesson 3 has the four written ones (`test/fixtures/api/app_lesson_templates_050.json`), lesson 4 two spoken answers (`app_lesson_speak_answer.json`). `GET /app/lessons/{lessonId}` opens a lesson of a joined track even where the map doesn't show it, from `X-App-Version` 0.5.0.
- **A kids' lesson**: every template that reaches one is drawn in kids' sizes; the owner's to confirm (STATUS D-133).

## Questions for the backend team

1. Answered (2026-11-29): the adults' demo track has a grammar lesson with a video and captions, read and tried (above). No adults' interactive video is published; the kids' song has its shape.
2. Answered (2026-12-18): a picture option's `labelAr` is the panel's alone and never sent to the app, so it can't give the answer away (the backend's decision 6-أ); a picture option is read by its place, «الصورة 1 من 4». Was: what text a picture has for a screen reader.
3. Answered (2026-12-17): a kids' lesson is the letter card (`grammar_video` with `card: letter`, N-31), the story (`interactive_text`), the song (`interactive_video`), the written dialogue (`conversation`, scripted, B-42a) or the words (`vocabulary`); «كرّر بعدي» is a `shadowing` question in `repeat_after_me` mode. Each shape is in Scalar and the notes sent (STATUS D-133).
4. Answered (2026-11-26): a sentence's picture has no text of its own, and a word of no span opens nothing (above).
5. Answered (2026-11-26): in the kids' story (design 13.08) each sentence is a page: its picture, its text and translation, its sound the lesson's from the sentence's `startMs` to its `endMs`, its words lit by their times, its spans the dotted words, and «كرّر بعدي» where `shadowing` is true. A story has 3 to 6 sentences, each with a picture (the server refuses to publish one without). A dotted word's card is the reader's (6.09: the word, its meaning, its kind, the star, its sound cut from the lesson's), with no picture of its own; the page's picture may be used. The big card with a picture for each word is the kids' vocabulary lesson's (13.02). The kids' screens read the story so (above); a page's «كرّر بعدي» isn't drawn yet (STATUS D-133).
6. Answered (2026-12-15), confirmed 2026-12-16: every template in kids' sizes (STATUS D-133). Was: the kids' story's questions are `picture_choice`, `listen_choose`, `matching` and `multiple_choice`. The kids' screens (design `Kid Lesson`) ask by a sound and answer by pictures or by matching; a written gap («The ball is ___ the box.») has no kids' screen. Will kids' lessons keep to the templates those screens show, or is a written question meant for kids too?
7. Answered (the note N-1c): a `vocabulary` lesson's `content` is read (above). The kids' «Fruits» has the same shape, with each word's `introAudioMediaId`, read by the kids' screens (above).
8. Answered (2026-11-29): a lesson with hidden questions completes by those it was sent (above). The app says nothing of them in the lesson (ADR 24).
9. The six templates of `0.4.0`, the word bank, the vocabulary lesson, shadowing's bests, the day's review and the mistake bank are read ([practice.md](practice.md), [home.md](home.md), [concepts.md](concepts.md)); the mistake bank's silent concepts aren't yet (STATUS D-141).
10. Answered (2026-11-29): a lesson whose questions are all hidden doesn't complete, and keeps the next one locked (above). «He plays, she works» was named here by mistake: it sends 1 of its 5 at `0.2.0`.
11. Answered (2026-12-17): each answer has its own `clientAttemptId`, so both are taken, `duplicate` being for the same id alone. A question's first try is the oldest by the corrected `clientCreatedAt`, then the first to arrive. An answer that arrives after its run completed is taken in that run, neither refused nor a new run: the completion stays and `best` is counted again from every answer. Nothing for the app to change (STATUS D-137).
12. Answered (2026-12-15): no, as above. Was (asked 2026-12-13): today one pair wrong at the first try makes the whole question wrong, its points lost and the mistake on the question's concept. Could the server count each pair at its first try (4 of 5 right, points by the share right), and put on the mistake bank only the words missed? The app already sends each word's first wrong try; it would need the pairs' results back in the answer's result (STATUS D-146).
13. Answered (2026-12-17): a `dialogue_completion` always has one `learner` line, its `text` null, and the server publishes no other. A spoken answer's `text` may be 300 letters, a typed one's 200. A unit's test may carry a `reading_comprehension` (one question with `choices`), never a `speak_answer`; the mistake bank gives neither, nor the speaking templates. Was: the templates of `0.5.0` (answered in part by the backend's note N-15: a `dialogue_completion` has one `learner` line with no `text`, the one to fill). How long may a spoken answer's `text` be (the app stops at 200 letters, as for a typed one)? (A lesson completes without its `speak_answer` questions where the judging is off once they go as skipped: tried, 2026-12-15.) And can a unit's test or the mistake bank carry `reading_comprehension` or `speak_answer`? The app asks a test's text whole; a concept whose question is a text is shown with no question, and neither shows a spoken answer (STATUS D-148).
14. Answered (2026-12-17): `___` is optional; the server doesn't stop more than one, though none or one is usual. The app shows it as written.
15. Answered in part (2026-12-18): `skippedQuestions[].position` counts from 1; a preview's `versionId`, `versionNo` and `publishedAt` are always null, a published lesson's too, and each question's `versionId` is its own id; `POST /auth/login` doesn't refuse a panel account; an id of no lesson is `404 lesson.not_found`, and a learner, a guest or a trial account `403 auth.forbidden` (above). `GET /app/lessons/{lessonId}/video` gives published lessons of a joined track alone, so a draft's none. Still open: where the preview gets a draft's video.
16. Answered (N-42): `LessonPreviewDto.kidsMode` is always sent. Was: whose track is a preview's lesson?
17. Answered (N-42): the sync takes `{skipped: true}` for any template in a lesson, counted in no star. Was: a question the app has no screen for left its lesson never completed.
18. Answered (N-42): `completedRuns[].concepts` in the sync's reply. Was: which concepts did the learner get wrong in this lesson?
19. `answerMaxLength` of a `gap_typing` in a unit's test is in the contract (§6.23), but not found in the server's code (2026-12-31). Is it live, and is it in the question's content beside `sentence`, where the app reads it?
