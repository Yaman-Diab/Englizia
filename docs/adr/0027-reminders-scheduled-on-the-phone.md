# 27. The reminders are scheduled on the phone

Status: Accepted · Date: 2026-12-20

## Context
The daily goal's reminder and the streak at risk are the app's to show: the server sends neither (the backend, 2026-12-15, their contract §6.20), only the words and hours in `system/config`. Both depend on the day: no reminder once today's goal is reached, no warning with no streak. The phone shows a scheduled notification without asking the app first, and a daily repeat can't skip one day.

## Decision
- **`flutter_local_notifications` 22.3.3** schedules them (with `timezone`, which it needs), approved by the owner (2026-12-18). Firebase stays the one way the server's notifications come (ADR 21).
- **One notification a day, not a repeat**: thirty days of the goal's reminder, and the streak's for the first day that could break it. `ReminderPlan` (pure) makes the plan; `ReminderScheduler` makes it again on every open, when the server says the day anew, when the preferences are saved and when the language changes, and touches the phone only when the plan differs.
- **Whose**: a guest, a child and a member have them; a trial account and a phone with no account none. The one switch (ADR 16) clears both.
- **What isn't known changes nothing**: with the account or the panel's rules unread, what is scheduled stands.
- **Quiet hours** drop a streak warning that falls inside them, as the backend's contract says, and never hold back the reminder at the learner's own time.
- **Inexact alarms**: Android may be some minutes late. An exact one needs a permission Google Play keeps for clocks and calendars.
- **Android's channels** are one a kind, by its `type`, and the server's kinds (`teacher_reply`, `report_fixed`) are made with them.

## Consequences
- A learner away for thirty days is reminded no more until the app opens.
- A goal reached on another phone is known here at the next open, so a reminder may ring once for a goal already met.
- While the app is open the phone itself shows a reminder, during a lesson too: it can't ask the app first.
- Android needs core library desugaring and the plugin's receivers; iOS needs the notification centre's delegate set in `AppDelegate.swift`, written without a Mac (STATUS D-008).
