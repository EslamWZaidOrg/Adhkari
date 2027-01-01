# Version 2 plan: Quran, adhan, seasons and sharing

Approved by the owner on 2027-01-01. All work happens on `feature/quran`, never on `main`. The version Apple is reviewing (`ios/app-store`) is not touched.

## The idea

One calm place for the day of a Muslim: adhkar, prayer and the Quran know each other. What sets the app apart:

- No ads, accounts or tracking, and everything that can work offline does.
- It continues where you stopped, with one tap, from the home screen.
- People carry it to each other: a dhikr, a wird, or a part of a family khatma travels as a link, and the answer comes back as a link.
- It never blames. A missed day spreads over the days that are left. No streaks, points or rankings.

## Rules for every feature

- `CLAUDE.md` and `docs/DESIGN.md` hold. Quran text comes only from `content/raw/tanzil/`, unchanged, with its source named.
- One clear action on each screen. A feature nobody asked for stays quiet: nothing new notifies until the user turns it on.
- Both languages, 200% text on 320x568, senior mode, screen readers, light and dark.
- Android and iPhone both work, or the feature is hidden where it cannot.
- Every pure rule has tests. Every screen has a widget test, and joins `accessibility_test.dart`.

## Work packages

| Id | What | Needs |
|---|---|---|
| A | Sharing: "open in the app" link for one dhikr beside WhatsApp, a kinder message with the sender's name, and the answer "I read it" | - |
| B | Quran core: full text, index of surahs, reader, last place, bookmarks, search, home card, tab. Database version 3 with every table of this plan | - |
| C | Seasons: Friday and Ramadan, by the Hijri date with the user's correction; home card, countdown to iftar and to fajr | - |
| D | Adhan: full adhan for the chosen prayers, preview and volume; the lock screen on Android as an optional quiet notification | adhan files |
| E | Licenses: recitations, tafsir, recorded adhkar. Findings only | - |
| F | Khatma: a plan by days or minutes, today's part, redistribution, reminder, widget | B |
| G | Tafsir by tapping a verse | B, E |
| H | Listening: reciters, repeat for memorizing, download a surah | B, E |
| I | Family khatma by links, without accounts | A, F |
| J | Memorizing verses with the spaced reviews that exist; "how many minutes do you have?" for the Quran; surah al-Kahf on Friday | B, C, F |
| K | Juz, hizb and page index | Tanzil metadata |
| M | Control panel: messages to the app, remote switches, the Hijri correction, a live overview | - |
| L | Review of everything: accessibility, performance, privacy texts, sources, store texts, trial APK | all |

Packages without a dependency run side by side, each in its own worktree. They are merged one by one into `feature/quran`, and the whole test suite passes before the next step starts.

## Order of release

Google Play first, then the App Store. The owner stopped the iPhone builds on 2027-01-01: do not start one until they ask. The iPhone code is still written and kept in step, but it is not compiled meanwhile.

## Not in this plan

- A page that looks exactly like the printed Madinah mushaf: its fonts and pages need a written permission.
- Hearing the user and marking mistakes: it needs a server and the microphone.
- Recorded adhkar, until there is a recording with a clear license or a written permission.
