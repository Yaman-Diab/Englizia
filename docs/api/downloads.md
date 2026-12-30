# Downloads

Status: **on the server's live calls; not tried on a phone.** The dev server's own lesson, playlists, key and parts were read on 2026-12-20: they come as written here. There is no call of its own for downloads: a lesson, its video's address and `system/config` are all it takes (the backend, N-30 of 2026-12-14, and its answers of 2026-12-16). Mock mode downloads made-up files for its own lessons (STATUS D-119).
Decision: ADR 22 (the owner, 2026-11-18), which overrides student doc §21.

A learner downloads a lesson, or a unit's lessons, to open with no connection. The app keeps the files sealed in its own folder and plays them itself. The server isn't told what a phone keeps, and limits neither lessons nor devices.

## What a download asks for

| Call | For |
|---|---|
| `GET /api/v1/app/lessons/{id}`, with `If-None-Match` ([lessons.md](lessons.md)) | The lesson, which is what opens offline, and its files: every entry of `media` with its `url` and `sizeBytes`. Its video has no `url`: its size is that of the quality chosen among `video.qualities` |
| `GET /api/v1/app/system/config` | `videoDownloadDays` (30; 1 to 90 in the panel), and the numbers a lesson is marked by, kept with it |
| `GET /api/v1/app/lessons/{id}/video` | The video's address, `master.m3u8`, signed for this learner for two hours |

**Files** have public addresses that don't run out: a changed file is a new one at another address. They are fetched from their host without the account's token.

**Video.** The app keeps one quality of those the master playlist names: the lowest, or the one of the height chosen in «التنزيلات» (the player's own three, lessons.md). A download goes on in the quality it began in.
- Each quality's parts come sealed with `AES-128`, by one key for the whole video, `key.bin` beside the playlists under the same signature. The parts are kept as they came, and the key sealed by the vault.
- The IV is read from the playlist's `#EXT-X-KEY`.
- A `403` on the way means that the address ran out: a new one is asked for, and the rest goes on from the part it stopped at. An address that brings nothing new ends the try.
- The video is known on the phone by its `mediaId`, as its address changes each time.
- A live stream, parts of a file (`BYTERANGE`), `SAMPLE-AES` and DRM can't be kept: that lesson's download fails, and it stays a stream. One from before N-30, not sealed, is sealed by the phone.

## How long it opens

`videoDownloadDays` from the last time the server was asked, for the whole lesson and not only its video, as the owner decided (ADR 22). Once a day, as the phone is connected, the app asks for the lesson again with its `ETag` (FR-A20-03):

| Answer | The app |
|---|---|
| `304`, or a lesson whose files are all on the phone | Keeps the download, for as many days again |
| `200` with other files | Fetches what is missing |
| `404 lesson.not_found`, `403` | Removes the download |
| Anything else | Leaves it as it is until the server answers |

A change of the days in the panel takes hold at each download's next renewal.

## The app's own

Wi-Fi only until the learner turns it off, the lowest quality until they choose, a download paused where it is until they go on with it (FR-A20-01), the size shown before a unit's download, and 200 MB left free on the phone.

## Questions for the backend team

None open. Answered: no call for a lesson's or a unit's files, no limits, nothing told of what a phone keeps, and no DRM (D12).
