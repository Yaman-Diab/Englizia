# Legal pages: drafts for a lawyer's review

**Status: drafts. Not reviewed by a lawyer, not approved, not published.** Nothing here may be put on the website or the stores before a lawyer approves it.

The app opens its privacy policy and terms **outside the app**, from the server's settings (`privacyUrl`, `termsUrl`; docs/api/settings.md), and the stores need a deletion page. These files are the text of those pages.

| File | What it is |
|---|---|
| `lawyer-brief.ar.md` | Cover note for the lawyer: the facts the drafts rest on (with the file each came from), the risks to rule on, and what the owner still has to supply |
| `privacy.ar.md`, `privacy.en.md` | Privacy policy, with children's privacy and AI sections (Arabic is the master, English follows it) |
| `terms.ar.md`, `terms.en.md` | Terms of use |
| `delete-account.ar.md`, `delete-account.en.md` | The page Google Play requires for account deletion |
| `store-data-disclosure.md` | Answers for Google Play's Data safety form and Apple's App Privacy labels, from the app's current behaviour |

`publish/` holds the same six pages (privacy, terms, account deletion, in Arabic and English) as clean text with no `[ ]` and no notes: what was missing is worded in general terms, and the legal entity, the governing country and the postal address are left unnamed on purpose. The backend built the pages from it (2026-12-24, `https://engleazia.com/privacy`, `/terms`, `/delete-account`, each with `/en`), and its corrections (what stays after a deletion, how long logs, backups, AI conversations and unused guests are kept) are in these files; the pages themselves weren't up to read yet. They also name Apple among the ways to confirm a deletion, which these files leave out until the app has Apple's sign-in (STATUS D-031). Its facts were checked against the app on 2026-12-22 (Telegram and the code by email, what the phone's speech service does with the voice, the wait before a deletion, a guest's) and are ahead of the drafts above, which a lawyer should read beside it. It is still **unapproved**: a lawyer must review it, and the owner must make true every promise it makes (free and ad-free, no analytics, no marketing notifications, the AI provider not training on our data, the age rules) before it is published.

Conventions in the drafts above: `[ ]` is missing information or a decision; "Note to counsel" blocks are removed before publishing. The facts describe the app as built; a change to what the app or the backend collects, an SDK, or a provider needs these texts and the store forms updated in the same change. What is still open is logged in STATUS D-031 and D-147.
