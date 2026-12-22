# Privacy Policy — Engleazia

> **Draft for legal review — not an approved text and must not be published before a lawyer approves it.**
> Anything in `[ ]` is missing information or a decision for the owner or the lawyer. Every "Note to counsel" is removed before publishing. The facts in the text come from the app's requirements and the backend's documents (see `lawyer-brief.ar.md` for the source of each).

**Last updated:** [date] · **Version:** [no.] · **Effective:** [date]

---

## 1. Who we are and what this policy covers

**Engleazia** (the "App") helps Arabic speakers learn English: for children, for general English (levels A1 to B2), and for students of the [name of school curriculum] from grade 1 to the baccalaureate. It runs on Android and iPhone/iPad.

The service is provided by **[full legal name of the owner]**, a [type of entity and country of registration, registration no.], at [address] ("**we**", "**us**"). We are the "controller" of the personal data of the App's users.

This policy explains what we collect, why, who we share it with, how long we keep it, and your rights. It applies to the App, our website [https://engleazia.com] and the account-deletion page.

> **Note to counsel:** The controller, the registered entity and its country decide the applicable law and the compliance items (section 15). Please settle these first.

## 2. Short summary (not a substitute for the full text)

- We collect what is needed to run lessons and keep your progress: your name (or nickname), your email if you register with one, your answers, results, points and saved words.
- **We do not sell your data, show ads, or use your data for personalised advertising.** [owner to confirm]
- **Your voice recording is not stored.** It is turned into text on your phone and then discarded. For repeat-after-me exercises nothing leaves the phone except counts of words heard.
- **Children:** Children's mode has no AI, no messaging with the teacher, no leaderboard, no ads, and no keyboard in the first stage. Every setting and every external link sits behind a parent gate. (Section 9)
- Some features use **artificial intelligence** through our server: smart conversation, "Explain it to me" and "Speak and answer". What you type or say in them is sent to an AI provider so it can reply. Adults only. (Section 6)
- You can **delete your account from the app**. Your personal data is deleted after a short wait that signing back in cancels. (Section 11)

## 3. Data we collect

### 3.1 Account data
| Data | When | Notes |
|---|---|---|
| Display name (your name or a nickname) | When you create any account | Optional for a trial account. We do not ask for your real name. |
| Email and password | When you register with email | We never store the password itself, only a **cryptographic hash**. |
| Your Google account ID (and the email and name tied to it) | When you choose "Continue with Google" | We receive an identity token from Google to verify you, not your Google password. |
| Apple ID identifier and email (or a private relay email) and name | When you choose "Continue with Apple" (iOS) | [when the feature is enabled] |
| Guest account | When you choose "Continue as guest" | An anonymous account tied to your phone, with no email or password. |
| Trial code | When you sign in with a trial code from a teacher or our team | Binds the account to your phone for [14 days]. |
| Account number | Automatically | An internal ID shown in "Me" to help support. |

### 3.2 Device and technical data
- A **device ID** assigned by our server, the **platform** (Android/iOS), the **app version**, interface language and **time zone** (to work out "your day" and streaks).
- **IP address** and technical server logs (time of request, trace ID, result) for security and fault diagnosis. [log retention: ●]
- A **push-notification token (FCM)** if you allow notifications. (Section 8)
- To our knowledge today the App contains **no behavioural-analytics or advertising-tracking tool**. [development team to confirm, and to update this line if one is added]
- [Crash-reporting tools: none at present / ●]

### 3.3 Learning data
- **Onboarding answers:** your learning goal, challenge, starting level, and the grade or track you chose.
- **Placement test:** your answers, result and date.
- **Progress:** lessons and exercises completed, your answers and attempts (and whether you used a hint), points (XP), streaks and freezes, your daily goal and study time, and video watch positions.
- **My words and review:** words you saved, how well you know them and when they are due, and the "mistake bank" (concepts you got wrong).
- **Your questions to the teacher:** the text of questions you write under a grammar video, the video position when you wrote it, and the teacher's replies. **They are private:** no other learner ever sees them.
- **Reports:** if you report a problem with a question we keep the reason and any note you write.
- **Downloaded lessons:** stored on your phone only, encrypted inside the app's folder (section 12).

### 3.4 Microphone and speech
- We ask for microphone permission **only** at your first speaking exercise, after a sheet explaining why.
- In **repeat and shadowing** exercises your voice is converted to text by **your phone's own speech-recognition engine** (Google's service on Android, Apple's on iOS). **We do not store or send the audio or its text to our server.** The phone counts how many words were heard out of the total and sends only those two numbers.
- In **smart conversation** and **"Speak and answer"** (adults): your voice is converted to text on the phone, then **the text is sent** (you can correct it first) to our server and on to the AI provider. **The audio itself is not sent or stored.**
- Your phone's speech service may process audio under Google's or Apple's own privacy policy, and on some phones may need an internet connection. We do not control that.
- [If cloud recognition is enabled later: the audio is sent to [●] and deleted as soon as it is converted. The setting is locked for children. **This paragraph must be updated, with explicit consent, before enabling.**]

> **Note to counsel:** The backend's settings allow, in future, an option that keeps adults' recordings and a cloud recognition mode. The wording above describes the current state (on-device, nothing stored). Any change needs notice and fresh consent.

### 3.5 What we do not collect
We do not collect your location, your contacts, your photos, your files, an advertising ID, or health or financial data. [confirm]

## 4. Why we use your data (and the legal basis)

| Purpose | Legal basis (for users in the EU/UK and similar regimes) |
|---|---|
| Creating your account, signing you in, saving progress | Performance of a contract (the Terms) |
| Delivering lessons, marking, points and spaced review | Performance of a contract |
| Setting your level and tailoring content | Contract / legitimate interest in suitable teaching |
| AI-based features | Contract, and your consent when you first use the feature [where the law requires] |
| Notifications (reminders and teacher replies) | **Your consent** through the system permission, withdrawable at any time |
| Security, abuse prevention and diagnosing faults | Our legitimate interest in protecting the service |
| Support and answering your queries | Contract / legitimate interest |
| Aggregate, de-identified statistics to improve content | Legitimate interest (after removing identity) |
| Legal compliance and answering authorities | Legal obligation |
| Children's data | **Parental consent** (section 9) |

We make no **automated decision** about you with a legal or similarly significant effect. The placement-test result is an **educational suggestion** you can change; it is not used to judge you.

## 5. Marking, points and AI: transparency

- **Marking and points are calculated on our server** from your recorded answers; each attempt is sent with a unique ID.
- We do not call a speaking-exercise result a "pronunciation score": we only measure how many words the engine caught.

## 6. Artificial intelligence

Three AI-based features are offered, **for adults only**, and can be switched off per track or level:
1. **Smart conversation:** you talk with a character in a scenario; what you type or say (as text) is sent so it can reply and correct your mistakes.
2. **"Explain it to me":** an Arabic explanation of a mistake. The question and your wrong answer are sent. **The explanation is stored on our server per (question, wrong answer) and shown to other learners**, and is not linked to your name.
3. **"Speak and answer":** your answer is assessed against the question's criteria; the text of your answer is sent.
4. In the background, **generating questions for the mistake bank** from your level and the words of units you reached, not from your personal data.

- The AI provider is called **from our server only**, never from your phone, and we do not send it your name or email. [backend to confirm]
- Provider: **[provider name ●]**, which under our contract may not use what we send to train its models. [confirm in the contract]
- AI replies may be inaccurate. They are a learning aid, not a final reference (see the Terms).
- Each feature has a **daily limit** per learner.
- **There is no AI in children's mode.**

## 7. Who we share your data with

We do not sell or rent your data. We share it only with:

**A. Service providers processing on our behalf (processors):**
| Provider | Purpose | Data |
|---|---|---|
| [cloud hosting provider ●] — location: [●] | Hosting the server and database | All account and learning data |
| Google (Firebase Cloud Messaging) | Delivering notifications | Device token, notification text |
| Google | Sign in with Google | Identity token |
| Apple | Sign in with Apple (iOS) | Identity token |
| [AI provider ●] | Conversation, "Explain it to me", "Speak and answer" | The text sent, without identity |
| [email provider ●] | Email-confirmation and password-reset messages | Email address, message text |
| Google/Apple (your phone's speech engine) | Turning audio into text | Audio, under their policies, outside our control |

**B. Our team:** administrators and teachers see in the control panel what their work needs (your progress, your questions to the teacher, your placement result), limited to the units assigned to them, and their activity is logged.

**C. Authorities:** where the law or a court order requires, or to protect our rights or our users' safety.

**D. A merger or sale:** if our service passes to another entity it will be bound by this policy, and we will tell you before any material change.

**E. WhatsApp:** if you contact support by WhatsApp, your message is also subject to WhatsApp/Meta's policy.

**Leaderboard (after launch):** if the weekly leaderboard is switched on, your **display name and points** will be visible to other learners on your track and level. It will not be enabled for children or for early curriculum grades, and we will let you hide your name. [later decision]

## 8. Notifications
- Notifications are **all or nothing**: one switch in Settings, no choice by type. They include study reminders and teacher replies.
- We send no marketing notifications. [confirm]
- We ask for the system permission before sending; you can withdraw it in Settings or in your phone's settings. When you sign out we stop sending to that device.

## 9. Children's privacy

> **Note to counsel (essential):** This section deals with COPPA (US, under 13), GDPR art. 8 (digital age of consent 13–16 by country), the UK Age Appropriate Design Code (under 18), Google Play's Families policies and Apple's rules (Kids category 1.3, and 5.1.4). **A gap to settle:** "children's mode" applies to the children's track (ages 5–9) and to curriculum grades 1–3, but students in grades 4–6 (about 9–11 years old) use the normal mode and may register themselves, as may teenagers. Do we require a minimum age, or parental consent for under 13/16, and how do we verify it?

### 9.1 Who registers the child
- The "My child" track is **created by the parent** on their phone: they enter the **child's name (or a nickname)** and age (5 to 9) and confirm they are the child's parent or guardian. **We do not ask for the child's email, full name or photo.** The name is shown to the child inside the App only.
- [documented parental-consent mechanism: ●]

### 9.2 What is different in children's mode
- **No AI**, no free-form chat, no questions to a teacher, no leaderboard, no ads, no purchases.
- **No keyboard** in the first stage (letters).
- **The child's voice is turned into text on the phone and then discarded**; nothing is stored or sent except the exercise result. No one can switch this deletion off for children.
- **Parent gate:** before every setting and every external link (WhatsApp, the policy, the Terms) a question appears that needs reading numbers in words (for example "type the number: forty-seven"), different each time.
- The child sees no streak counter or time pressure, and sees stars, not points.
- We collect no more from a child than the lesson needs.

### 9.3 A parent's rights
A parent may at any time: see their child's data, correct it, ask for all of it to be deleted (from the App or by writing to us), and refuse further collection. We do not make a child's participation depend on giving more data than necessary.

### 9.4 If we learn we collected a child's data without consent
We will delete it once confirmed. Write to [privacy email].

## 10. How long we keep data

| Category | Period |
|---|---|
| Your account and progress | While your account exists |
| After a deletion request | A wait of [7 days, adjustable 3–30], then **your personal data is deleted** |
| Your attempts after deletion | Kept **de-identified** for statistics, with no name, email or identifier that could re-link them to you |
| Guest account | It has no credentials, so whoever signs out loses access. [whether the server deletes abandoned guest accounts, and when: ●] |
| Trial account | Valid [14 days]; its answers and progress stay on the server for our report and the learner does not return to them [retention ●] |
| Suspended account | Data is kept; if it is pending deletion it is deleted on schedule |
| Technical server logs | [●] |
| Backups | [●] |
| Invoice/contract data [if any] | [statutory period ●] |

> **Note to counsel:** Periods in [ ] were not settled in the project's documents (except the deletion wait and the de-identification). Please set them under the applicable law.

## 11. Deleting your account
- In the App: Me → Settings → **Delete account**. A first step shows what will be deleted (your progress in all tracks, your saved words, your test results), then a second step confirms with your password (or Google/Apple confirmation).
- **The wait:** the account is deleted after [7] days. **Signing back in during the wait cancels the deletion.**
- On the web: [https://engleazia.com/delete-account], or by email [support@engleazia.com] from the account's email, or through support's WhatsApp.
- **What is deleted:** all your personal data. **What remains:** your de-identified attempts for statistics (section 10).
- A suspended account that is pending deletion is deleted on schedule and signing in does not cancel it.
- Details are on the "Delete account" page.

## 12. Security
- All communication with our server is encrypted (HTTPS/TLS).
- Passwords are stored in a non-reversible hashed form. Sign-in tokens are kept in the phone's **secure storage**.
- Downloaded lessons are stored **encrypted** inside the app's folder and no other app can read them.
- Lesson video is **protected from screen capture** on Android, and is hidden and paused during screen recording or mirroring on iOS.
- Repeated sign-in attempts are rate-limited.
- No method is perfectly secure. If a breach affects you we will tell you and the competent authorities within the time the law sets [72 hours for authorities where GDPR applies].

## 13. Your rights
Depending on your country you may: **access** your data and get a copy, **correct** it, **delete** it, **restrict** its processing, **port** it in a readable format, **object** to processing based on our legitimate interest, **withdraw consent** at any time without retroactive effect, and **complain** to the competent data-protection authority.
How: in the App (deletion and name changes), or write to [privacy@engleazia.com]. We answer within [30 days]. We may ask you to prove your identity. We charge no fee except for an excessive or repeated request.

## 14. Transfers outside your country
Your data may be processed in countries other than yours (where our hosting and AI providers are: [●]). When we move data out of the EU/UK we use appropriate safeguards such as standard contractual clauses [or adequacy decisions]. [detail ●]

## 15. Regional disclosures

> **Note to counsel:** To be completed for the target markets. The core audience speaks Arabic, including users in Syria (sanctions and provider availability need review — see the counsel brief).

- **EU/UK:** [EU/UK representative if required ●] · [Data Protection Officer if required ●] · legal bases in section 4 · rights in section 13.
- **California (CCPA/CPRA):** we do not sell or "share" personal information for cross-context behavioural advertising. Rights to know, delete, correct and non-discrimination. [confirm applicability]
- **Saudi Arabia (PDPL), UAE (PDPL), Jordan and others:** [notice, consent and transfer duties ●]
- **Syria:** [●]

## 16. Changes to this policy
We may update it. For a material change we will notify you inside the App a reasonable time before it takes effect [30 days], and ask for your consent if the law requires. The date of the last update is at the top.

## 17. Contact
- Privacy officer: [name], [privacy@engleazia.com]
- General support: [support@engleazia.com]; support WhatsApp: [support number, default +963 ●]
- Postal address: [●]
- Competent data-protection authority: [name and website ●]
