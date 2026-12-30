# 32. The cloud's speech to text, and «قارن» from its recording

Status: Accepted · Date: 2026-12-29 · Extends ADR 13

## Context
The requirements ask for speech to text on the phone or in the cloud as the panel says (FR-A18-01), and for «قارن» to play the learner's own try beside the model (FR-A11-02). The phone's engine gives only text, so nothing could be played back. The backend built the cloud's side (N-24, `POST speech/transcriptions`); every server says `device` today, and the published privacy policy says the voice never leaves the phone. The owner asked for both to be built, the cloud kept off (2026-12-29), and chose `record` 6.2.1 to record (the last version for the Flutter pin; 7.x needs Flutter 3.44).

## Decision
- **One listener for the screens** (`SpeechListener`): `CloudSpeechListener` gives a try to the cloud only when `system/config` says `speechToText.mode: cloud`, the account is a full one (no guest, no trial), home has said the learner is grown (`LearnerAudience`, a child until then), and the try names what it is of (`SpeechTarget`: a `repeat_sentence` question, or a shadowing sentence of a lesson of the server's). Anything else goes to the phone's engine, as before.
- **A cloud try is recorded** (`RecordVoiceRecorder`, mono AAC at 16 kHz in an m4a file in the phone's temporary folder), ends after the same silence once the learner has spoken, goes once to the server, and its file stays until the next try, for «قارن». The folder is emptied at the first try of a run.
- **Failures go to the phone**, as the contract says (§6.13): a refusal that lasts (off, account, child, the day's or month's limit, the day's time used up) sends the rest of the run's tries there; a failure sends them there for two minutes, so a weak network doesn't lose every other sentence. Without a connection a try goes to the phone from the start, as recording it would only lose it. With `cloudFallbackToDevice: false` every try stays the cloud's. A try lost by an engine or the connection says so (`SpeechListener.lost`), never "we didn't hear you".
- **«قارن» plays the recording** when the try has one, for its own length, then the model; with the phone's engine it still only runs the try's levels, as before.

## Consequences
- With every server on `device`, nothing is recorded yet and «قارن» is unchanged for learners (STATUS D-082, D-188).
- Turning the cloud on needs the privacy policy's new text and the learner's consent first. Both are in (2026-12-30): the policy's text in `docs/legal/publish/`, and a sheet before the first try the cloud would hear, its answer kept per account and changed in Settings. `CloudSpeechSettings.read` says `on` only after a yes (D-188).
- The phone's engine and the recorder never run together, as on Android they would fight for the microphone: a try heard on the phone has nothing to play back.
- A shadowing question's own sentences don't go to the cloud: the cubit doesn't know the question's version.
