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

Conventions in the texts: `[ ]` is missing information or a decision; "Note to counsel" blocks are removed before publishing. The facts describe the app as built; a change to what the app or the backend collects, an SDK, or a provider needs these texts and the store forms updated in the same change. What is still open is logged in STATUS D-031 and D-147.
