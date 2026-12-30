# Talk (conversations with a character)

Status: **connected** (`docs/api/openapi.json`, 2026-12-14). The list, a conversation lesson and a written run were tried on the dev server with a throwaway guest, and their answers are fixtures. The assistant is on there since 2026-12-16 (`system/config.aiEnabled.conversation`; the `demo-gen` track's `demo-gen-a1-u01-l05` starts with it). A guest can't use it; an AI conversation was held there on 2026-12-17 with a full test account, and its start, a turn, its end, its read and a turn after the end are fixtures (`app_conversation_*`, and the list with `aiQuota` filled, `app_conversations_ai_quota`).
Requirements: student doc §8.6 (the tab, the intro, the conversation and its states), §16.3 (daily limits, what is never sent to the AI).

A scenario is a **lesson** of `type: conversation`: its id is the lesson's. `server_talk.dart` puts the server's answers in the app's own shape, which the mock's files (`assets/mock/talk/`) have too, and `talk_model.dart` reads both.

The AI is called by the server only. The app sends what the learner said as text (speech is turned into text on the phone, or by the server while it is said, and never kept) and shows the character's reply.

## `GET /api/v1/app/enrollments/{trackId}/conversations`

The tab: the active track's scenarios by unit (`ConversationListDto`). With no track joined the app asks for nothing and the tab is empty.

| Field | What the app does |
|---|---|
| `aiQuota` `{used, limit, left}` | «محادثات ذكية متبقية اليوم: 2 من 3». Null when the learner has no AI conversations (the assistant off, a guest, a child): no line |
| `units[].unitNo`, `titleAr`, `state` | The heading; a `locked` unit's scenarios are locked, «تُفتح في الوحدة 2» |
| `units[].scenarios[].lessonId` | The scenario, opened by its id |
| `titleAr`, `character.name`, `character.avatarUrl`, `missionCount` | The card |
| `best` `{missionsDone, missionCount, finishedAt}` | «2 من 3», ✓ when all are done; null is «جديد» |
| `start` `{mode, reason}` | How it starts **for this learner now**. `ai`: with the assistant. `scripted`, `fallback`: the written dialogue, a scenario's own or the one that stands in for the assistant. `null`: it can't start, and is hidden (S §8.6), unless `reason` is `daily_limit`: then it shows dimmed until tomorrow |

`reason`: `ai_off`, `account_not_allowed`, `kids_mode`, `daily_limit`, `monthly_budget`. A scenario that can't be read is left out, and the rest show. The app keeps the last list, so the tab shows offline.

## `GET /api/v1/app/lessons/{id}`: what a conversation starts from

The lesson with `content.type: conversation` (`ConversationLessonDto`). How it starts now is in the list's `start`, so the app asks for both; a lesson the list doesn't have starts as its `mode` says.

| `content` | What the app does |
|---|---|
| `mode` | `ai` or `scripted`, as the panel wrote it |
| `character` `{name, descriptionAr, avatarMediaId}`, `intro`, `studentRole.textAr`, `missions[] {id, textAr}` | The intro. The role and the tasks are the learner's |
| `openingLine` | An AI conversation's first line. Null in a scripted one |
| `suggestions[]` | «جرّب أن تقول». The same ones stay through the conversation, as a turn's answer brings none |
| `maxTurns` | The learner's turns before an AI conversation ends |
| `fallbackEnabled`, `script[]` | The written dialogue. Its first lines open the conversation |

Every `…MediaId` is found in the lesson's `media`. The script is flat: `{speaker: character | learner, kind, textEn, textAr, audioMediaId, missionId, choices[]}`.

- The character's lines between two of the learner's are all said, one after the other.
- `kind: repeat` is «ردّد»: the words heard show with no score, and any attempt counts. With the microphone refused, or after three tries that heard nothing, «تخطَّ الجملة» lets the sentence go as the learner's line, its mission not done, and the conversation goes on (B-42a's suggestion; `ASSUMPTION(design)`, STATUS D-159).
- `kind: choose` is «اختر ردك»: `choices[] {textEn, audioMediaId, suitable, reply}`, shown in an order of chance. One that isn't `suitable` is answered by its `reply`, then the character says its last line again and the turn stays; it isn't counted wrong (S §8.6).

Not shown, as the design has no place for them: a line's `instruction`, and a learner line's `textAr`.

## `POST /api/v1/app/sync`: a written run

A written conversation runs on the phone, with no request per turn. Once it ends, if anything was said, its run goes in the sync's `conversations` (with `attempts: []`), waiting on the phone while there is no connection:

```json
{ "clientRunId": "…", "lessonVersionId": "…", "mode": "fallback", "missionsDone": ["m1", "m2"], "finishedAt": "2026-12-14T13:00:00.000Z" }
```

`mode` is `scripted`, or `fallback` for one that stood in for the assistant. The answer is `conversations[] {clientRunId, status, best, xp, error}`; the same `clientRunId` again is `duplicate`, which is as good as `accepted`. A waiting run goes before the list is asked for, so the list counts it.

## An AI conversation

| Call | Body | Answer |
|---|---|---|
| `POST /app/conversations` | `{clientSessionId, lessonId, lessonVersionId}` | `201`, or `200` for the same `clientSessionId`: the session (`ConversationSessionDto`). A start with no answer is asked again with the same id, so it counts once against the day |
| `POST /app/conversations/{id}/turns` | `{clientTurnId, text, spoken}` | `ConversationTurnResultDto`: `turn.reply` and `replyAr`, `missions[] {id, done}` (all of them, so a repeated turn changes nothing), `turnsLeft`, `canContinue`. A turn sent again keeps its id |
| `POST /app/conversations/{id}/finish` | `{reason: learner \| ai_unavailable}` | The session with its `summary`. Not called when the server ended it (`canContinue: false`): the session is read instead. Asked again, the same session |
| `GET /app/conversations/{id}` | — | The same session |

Seen on the dev server: the same start or turn again is answered the same, counted once; `aiQuota {used, limit, left}` comes in the list, the session and each turn, filled for a full account (3 a day there); `summary.xp` is `10` in the finish's answer only, `null` when it is asked again or read; a turn after the end is `409 conversation.finished`. A correction's `corrected` ends with a full stop the learner may not have said, which isn't underlined.

- The words while the learner speaks (backend N-39, contract §6.22 (2), tried on the dev server 2026-12-30): a WebSocket at `GET /app/speech/live?conversationId=&codec=mulaw&sampleRate=16000`, signed in as any call.
  - The app sends `start {utteranceId, autoStop, silenceMs}`, the sound in messages of 100 ms at most, and `stop` at the learner's press. The server sends `partial {text}` (the whole text so far; its earlier words may change), `speech_stopped`, and `final {text, remainingSecondsToday}`.
  - A refusal is a usual error before the upgrade, or an `error {code}` for one sentence: `speech.daily_limit`, `speech.monthly_budget`, `speech.cloud_off`, `speech.account_not_allowed` and `speech.kids_mode` give the phone's engine the rest of the run; `speech.live_off` leaves the recording alone; `speech.live_busy` is for that sentence.
  - The spare way: `POST /app/speech/transcriptions` with `conversationId`, the same sound as a WAV of 60 s at most.
  - Read from `system/config`: `conversation` (its absence keeps conversations on the phone) and `conversation.liveTranscription`.
- The voices (backend N-39, on the dev server since 2026-12-30; `docs/guides/kotlin-conversation-contract.md` §6 of the backend): with `system/config`'s `conversation.voice` true, a scenario's sentence the team recorded no sound for plays `GET /app/lessons/{lessonId}/voice-lines/{lineId}?lessonVersionId=` (`intro`, `opening`, `s1`…, a script line's `id`, a choice as `l4-b`, its answer `l4-b-reply`), and the intro says «صوت الشخصية مولَّد بالذكاء الاصطناعي». A turn's `turn.voice.url` is the reply's voice; `turn.suggestions[] {level, textEn, textAr, missionId, voice}` replace the scenario's, an empty list showing none, and no list (a server without N-39) leaving the scenario's. Voices are paths, sent with the sign-in (`ServerVoices`): fetched whole into a file for the run, then played; no sound within 5 s, or any failure, leaves the line as text. `voice_line.unavailable` or `ai.monthly_budget` stops asking for 10 minutes. Without them the reply's text shows alone. Not read: `slowUrl` (no design place), `correction` (nothing is corrected during a conversation, S §8.6), `openingVoices` (the same addresses as the lesson's lines). Ogg Opus on iOS isn't checked (`ASSUMPTION(api)`; STATUS D-187).
- `turn.hint {textAr, starterEn}` is «ساعدني»: what to do now, in Arabic, and the first one to four words of an answer. The button shows only on a turn that has one, never before the first reply; the card stays while the learner speaks and folds with the next reply. A `null` hint, or one with no Arabic, hides it. `ASSUMPTION(design)` (STATUS D-187).
- `summary.corrections[] {original, corrected, concept}` is «لتقول أفضل», three at most. The app finds the words that changed, to underline them (a full stop or mark ending a word isn't a change), and the learner's line each came from. `summary.xp` isn't shown, as the design has no place for it; `summary.today` updates the learner's day.
- A failed turn (`503 ai.provider_failed`, no connection) is «لم يصل الرد» under the learner's line, with «أعد الإرسال»: the same turn goes again, so nothing counts twice. However often a resend fails, it waits for another and the conversation stays (FR-A10-05, over the design's row 13); «إنهاء المحادثة» ends it with what was done.
- `ai.off`, `ai.kids_mode`, `ai.account_not_allowed`, `ai.daily_limit` and `ai.monthly_budget` on a turn mean the assistant can't go on: the character takes its leave with the app's own line, «Sorry, I have to go now. It was great talking to you!» (its Arabic, «آسف، عليّ أن أذهب الآن. سعدتُ كثيرًا بالحديث معك!», is `ASSUMPTION(design)`), and it ends with what was done, its end sent as `ai_unavailable`. `conversation.finished` ends it with no such line, the session read. On the start they show as a line under «ابدأ المحادثة»: none left today, or «المحادثات الذكية غير متاحة الآن».
- A turn's `endReason`, `aiQuota` and `summary` aren't read: `canContinue: false` ends it, and the summary comes from the session read then (STATUS D-134).

## From a unit

A conversation lesson opens its scenario. «انتهيت» goes on to the lesson's own questions, whose end completes it; opened from «تحدّث», it goes back to the tab. When nothing can start it, the lesson goes to its questions at once. Its time counts as a lesson's (docs/api/progress.md).

The level's map says `features.aiConversation` for the whole level, not for each lesson: the ✦ on a conversation lesson follows it, and `system/config`'s `aiEnabled.conversation`, which the map doesn't follow.
