# 35. The learner's words while they speak

Status: Accepted · Date: 2026-12-30 · Extends ADR 32 to AI conversations

## Context
In an AI conversation the learner speaks sentences of their own, so what was heard can't be checked against a text, and the phone's engine alone was used. The backend's N-39 turns a conversation's speech into text while it is said, over a WebSocket (contract §6.22 (2)), with the whole recording (§6.13 with `conversationId`) as its spare way. The owner asked for it on 2026-12-30.

## Decision
- **One connection for a conversation** (`SocketLiveSpeech`), opened at the first sentence, not with the screen, as the server closes a quiet one; it closes with the screen.
- **The upgrade goes through `ApiClient`** (`openSocket`, `UpgradeAdapter`). `WebSocket.connect` hides a refusal's code and knows nothing of the session's renewal; asked through Dio, a refusal is an `ApiException` and a dead access token is renewed as in any call.
- **The sound goes as μ-law, 16 kHz**: half of PCM's bytes, encoded in a few lines with no package, and the best quality the server takes at that size.
- **The learner never says a sentence twice for the network.** The sound is kept in memory until its last words come. When the line breaks, or live words aren't given, the same sound goes whole as a WAV; if that fails too, the words so far are the draft. A refusal that lasts (the day's minutes, the budget, the account) gives the phone's engine the sentence at once.
- **The words are a draft.** They show in the learner's bubble (`LiveBubble`) as they are said, then the last words take their place with «أعد» and «أرسل». Nothing is sent unread (S §8.6).
- **The consent is asked again.** The first sheet spoke of the exercises alone, so its yes isn't one to conversations: the answer has a new key, and the sheet, the setting and the privacy policy name both.
- The phone's engine shows its words as they come too, so a guest, a trial and a learner who said no see the same screen.

## Consequences
- A sentence may be 60 s long, the server's limit; exercises stay at 30 s.
- A conversation's sound is never a file: «قارن» is for exercises.
- A child never has it: a child has no AI conversation.
- `LiveBubble` is `ASSUMPTION(design)`: no screen draws it.
