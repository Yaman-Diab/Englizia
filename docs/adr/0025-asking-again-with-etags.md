# 25. Answers asked for again with their ETag

Status: Accepted · Date: 2026-12-16

## Context
The level's map, a lesson, the word bank and the mistake bank come with a weak `ETag` and `Cache-Control: private, no-cache`, and `If-None-Match` answers `304` with no body while the answer is the same. The backend advised using it early (2026-12-16). The map is read on every visit to home, a unit or the grade list, and a lesson each time it opens; the downloads to come (batch 8) need a `304` to keep a lesson. Tried on the dev server with a throwaway guest (2026-12-16): the `ETag` follows the body, which is the same in Arabic and English and another for another `X-App-Version`, and a sync changes the map's.

What the phone keeps of an account is in `SharedPreferences` (ADR 12), which loads whole at startup: fine for five lessons, not for every answer seen.

## Decision
- **`ApiClient.get(…, conditional: true)`** for those four GETs: the answer kept is asked for again with its `ETag`, and a `304` is answered with it. A `304` to nothing asked is the server's error.
- **Kept by account, path and query** (`EtagCache`, `core/network/etag_cache.dart`), not by language: the bodies are the same in Arabic and English (seen on the dev server, 2026-12-16), the server's `ETag` isn't made from the language, and its `Vary` names `Accept-Encoding` alone (the backend's contract, §6.4.1). The account is the session's; with none, or a request with a token of its own, nothing is kept or asked, and an answer that comes after the account changed isn't kept. The store is cleared with the account's data (`AppSessionController.onClearing`).
- **Files in the app's cache folder** (`FileEtagCache`), one per answer, named by its SHA-256, the hundred used last kept. The system may empty it, which costs only whole answers; it isn't the support folder, where the downloads are kept (ADR 22). A failure to read or write is only a miss.
- **No new package**: `path_provider` and `cryptography` are already the app's.

## Consequences
- An unchanged map or lesson costs a request with no body. What the app does with an answer doesn't change: the kept body goes through the same parsing.
- The lessons kept for offline (ADR 12) stay as they are: this store is for asking again, not for opening with no connection.
- A child's words are read again after a sync that completed a lesson, cheaply, as a `304` when the lesson added none (docs/api/practice.md).
- Another GET that comes with an `ETag` needs only `conditional: true`.
