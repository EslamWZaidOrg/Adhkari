# Adhkari design system: "Midnight & Gold"

Requested by the owner on 2026-12-28. Replaces the colors and the visual idea in `docs/SPEC.md` section 5. This file is the contract: every screen follows it, and nobody invents a second style.

## Feeling

Calm, editorial, expensive. Deep midnight surfaces, thin borders, a lot of air, one strong thing per screen, and gold used like jewellery. If a decoration competes with the Arabic text, remove it.

Never: photos or drawings of people, mosques or Kaaba; calligraphy of divine names, verses or adhkar as an image; emoji; confetti; glass blur; purple gradients; gold fills larger than one button; a card inside a card; fake data, or a control that does nothing.

## Hard rules that stay

- All rules in `CLAUDE.md`. No religious text in code, tests or ARB files: it only comes from `content/`.
- **No audio controls.** There is no audio with a clear license, so a play button would be fake.
- Text contrast is 4.5:1 or more on every surface it sits on (`test/app/tokens_test.dart`). `textMuted` is for icons, dividers and disabled things only, never for text that must be read.
- Touch targets are 48 or more. Everything works at 200% text on a 320x568 screen, in both languages and in senior mode.
- Meaning never depends on color alone.
- Nothing decorative sits behind dhikr text or verses.
- Decorations are wrapped in `ExcludeSemantics`, painted in a `RepaintBoundary`, and never animate on their own.
- All motion stops when `MediaQuery.disableAnimationsOf(context)` is true. No endless animation anywhere (it also breaks `pumpAndSettle`).

## Tokens (`lib/app/tokens.dart`, read through `context.colors`)

| Token | Dark | Light |
|---|---|---|
| background | `#10151C` | `#F7F3EB` |
| backgroundAlt | `#171E27` | `#EFE9DD` |
| surface | `#171E27` | `#FFFDF8` |
| elevated | `#202832` | `#FFFFFF` |
| gold (actions, active, text) | `#D5AD70` | `#7A5718` |
| goldBright (highlights, ornament) | `#E9C58D` | `#B08436` |
| text | `#F5F1E9` | `#1B222B` |
| textSecondary | `#A5A6AA` | `#575D66` |
| textMuted (not for text) | `#747C86` | `#8A8F96` |
| border | `#303640` | `#E2D9C8` |
| onGold | `#10151C` | `#FFFFFF` |

The accent no longer changes with the time of day. Light is the default theme since 1.6.0 (the owner's choice); the launch screen is ivory to match. Dark and "follow the system" stay one tap away.

- Spacing: 4, 8, 12, 16, 20 (screen margin), 24, 32, 48.
- Radius: `small` 12 (chips, icon tiles), `medium` 18 (buttons, inputs), `large` 24 (cards), `sheet` 28.
- Shadow: `soft` (blur 24, y 8, black 24% in dark, warm brown 8% in light) for the hero card and the counter only. Everything else uses a 1px border.
- Icons: 20 inline, 24 normal, 32 feature. One family: Phosphor, regular weight; the fill variant only for a selected tab and a marked favorite. Every icon is a named `static const` in `lib/app/icons.dart` (nothing else writes `IconData`, so release builds can drop unused glyphs). Arrows and chevrons set `matchTextDirection`. The tasbih beads and the two raised hands are drawn in `lib/app/widgets/glyphs.dart` in the same rounded line. No `hands-praying`, no crosses, skulls or living beings. Material widgets keep their own built-in marks (chip check, drop-down arrow).
- Motion: `fast` 120 ms press, `standard` 200 ms, `slow` 250 ms; curve `easeOutCubic`. The entrance is one fade with an 8px rise, once per screen, at most 6 items with 30 ms between them.
- Gradients: only `heroGradient` (elevated to surface, top to bottom) and `goldGradient` (goldBright to gold, for ornament strokes and progress).

## Type (IBM Plex Sans Arabic for the interface)

display 40/600 (counters, countdown, tabular figures), headline 24/600, title 18/600, body 16/400 at height 1.6, label 14/500, caption 13/500. Dhikr text is Amiri, verses are Amiri Quran, sizes from the settings. No letter spacing on Arabic.

## Shared components (`lib/app/widgets/`)

| Widget | Use |
|---|---|
| `AppCard({child, onTap, padding, variant})` | variants `plain`, `hero` (gradient, soft shadow, optional pattern), `outlined` |
| `SectionHeader(text, {trailing})` | section titles, `Semantics(header: true)` |
| `IconTile(icon, {glyph, selected, size})` | rounded square (radius 30% of its side) with a soft gold tint fading downwards, a gold hairline and a gold icon; selected: stronger tint and a full 1.5 gold edge |
| `TasbihGlyph`, `DuaGlyph({filled, size, color})` | the two drawn icons, styled by the `IconTheme` |
| `ListGroup({children})` | settings-style group: one card, rows with inset dividers |
| `NavRow({icon, title, subtitle, trailing, onTap})` | a row inside `ListGroup` or alone |
| `GeometricPattern({opacity, child})` | a lattice of pointed arches with small dots, line art, 4–6% opacity (the same file keeps `eightPointStar` for the share frames) |
| `StarMedallion({size, child})` | a calm soft disc with a fine gold ring and content in the middle; the name is old, there is no star in it |
| `AppIconBadge({size})`, `AppMark({size})` | the sign of the app: the open book with rays, with its plate or alone (`app_icon_badge.dart`). No star or rosette stands for the app anywhere |
| `ProgressRing({value, size, stroke, child})` | gold arc on a border track, animated changes |
| `AppEntrance({index, child})` | the entrance motion |
| `GoldDivider()` | short hairline with a small diamond in the middle |
| `AppSearchField({controller, hint, onChanged, clearTooltip})` | rounded search input |

## Screens

**Home.** Each thing appears once. In order: the header (app name, a greeting by the time of day, Hijri and Gregorian dates, settings button); the notice about notifications, when there is one; the hero card (a low horizon arc over a faint pattern, the current wird, its size or progress, one gold button); the next prayer card (name, time, countdown, the six times in a strip with the next one marked; without a city it invites to choose one); the card of the picture to share; "today", a ring for every wird there is; the shortcuts; and a quiet offer of daily notifications until it is answered. On a 412x870 screen the prayer card and the picture card are visible without scrolling, and "today" starts under them.

A finished current wird: the arc is complete in gold, a check in a gold disc, the sentence that it is done and a quiet outlined button. Nothing moves or sounds.

The picture card ("share today"): a small view of the finished picture (the share card itself, in the look, size and details chosen last), a title, a line that says it is ready, one outlined button that opens the share sheet and a quiet "another one". Tapping the picture opens the whole dhikr. From Thursday 17:00 until the sunset of Friday (18:00 without a city) it shows the picture of that day, and the title says so. With large text or on a narrow screen the title, the picture and the buttons stand under one another; senior mode has a larger picture and only the button. The welcome card shows the same text. Without content there is no card.

The daily suggestion of the app: one compact card under the picture card with the app icon, a question that changes every day, one gold line and a close button. The whole card opens the sheet that sends the app. It goes for the day when the app was sent or it was closed, and then the quiet row at the end of the screen takes its place. Never in senior mode or on the first day.

The sheet that sends the app ends with one row for the file of the app itself, only when the phone has it whole.

"Today" rings: each opens its wird and says it in full to a screen reader. Under the ring the short name (morning, evening...) and the count; when finished the ring is full, a check in a gold disc replaces the icon and the count becomes "done". Side by side while they fit, three to a line when they do not, and rows with the full names with large text or in senior mode.

Shortcuts: only what has no ring and no tab of its own nearby (my wird, the qibla, the tasbih, best adhkar, supplications from the Quran, the calendar), a two-column grid, one column with large text, on a narrow screen or in senior mode. The list is `homeShortcuts`, one entry each.

**Library.** Search, then filter chips (all, daily, occasions, favorites), then cards in a two-column grid with an icon tile, a name and a count: the wirds, then the chapters that are read to be sent on (Quran supplications, istighfar, supplications, dhikr, short hadiths) under their own heading, then the other chapters. One column when the text is large. In a list of adhkar each card shows the whole text, with a bar flush at its foot (`elevated` in dark, `backgroundAlt` in light) for the number of times, today's progress in a wird and the place in the list; only the memorize list stays at three lines. The bar ends with a share button. A verse excerpt has no verse number, and its reference under the text says it is part of a verse. A short hadith shows who recorded it in place of the times. A wird list has one gold button to start or resume, and a card opens the reading at that dhikr.

**My wird** (the wird the user builds from the adhkar of the content; nothing can be typed, and short hadiths are not offered). Empty: a medallion, one line and one gold button that opens the picker. The list looks like any wird list, with the user's number of times in each foot bar; a pencil in the app bar opens editing. Editing: an outlined "add" button, then a card for each dhikr with the start of its text, the original number when it was changed, and a foot bar with a drag handle, a stepper (holding a button goes on) and a trash button that offers undo. Senior mode adds up and down buttons; large text puts the stepper on its own line. Screen readers get the move actions of the list. Picker: the app bar, search, the library grouped by wird and chapter, a checkbox on each card (checked and disabled when already in the wird) and one gold button at the foot. It is read with the reading screen of every wird. Wherever a dhikr has its actions, "add to my wird" is one of them ("in my wird" when it is, with an undo in a snack bar, or in place inside a sheet); four actions stand two by two when the words need room. The library has a full-width card for it after the current wird.

**Reading** (session and single dhikr). The text is the only hero. A quiet top bar, thin gold progress, the text, then the counter. The counter is a large round ring button with the number; the whole lower area stays tappable. The closing view shows the book of the app in a soft disc with a gold check, one sentence and the buttons; it grows into place once. Previous, undo and skip are quiet icons with labels; share and the favorite star are in the top bar. A short hadith has one gold share button where the counter would be. Adhkar turn sideways like an Arabic book in both languages (the next one lies to the left, and so does its button), and a completed one moves on by itself. A single dhikr opened from a chapter turns the same way and keeps its counts while the screen is open.

**Prayer times.** Hero: city, both dates, next prayer in a medallion with the countdown. The six times as rows, the next one with a gold edge, a label and bold text. Then two rows in a `ListGroup`, to the qibla and to the month, the notes, and the calculation settings in a `ListGroup`.

**Qibla.** One hero card without the pattern: the city with its edit button, the compass, one line that says what to do, and the distance. The compass is the star of the app as a dial (`features/qibla/compass_dial.dart`): ticks every 6 degrees, upright letters for north (gold), east, south and west, two turned squares, the bearing from north in the middle, and a gold diamond on the ring with a line to it for the qibla. The dial turns with the phone and is never mirrored; a triangle at the top is where the phone points. Within 5 degrees (until 7, so that it does not flicker) the triangle fills, the ring turns thick gold, the line under it shows a filled gold disc with a check and says so, and there is one light haptic. A screen reader hears how far to turn and which way, at most every 4 seconds and in steps of 5 degrees. The dial stands still, north at the top, without a compass sensor and before the first reading. Within 30 km of the Kaaba there is no marker, because a city does not tell the direction there; within 150 km a note says that it is rough. Low accuracy adds a card above that asks for a figure eight. Movement comes from sensor events only: no animation.

**Monthly timetable.** The month with the previous and next arrows and its Hijri months, then a table of one row for each day: the Gregorian day with the Hijri day under it and the six times without "AM" and "PM". Fajr and maghrib have a faint gold band, gold names and bold figures. Today has a gold edge and the label "today", and the screen opens there. The month and the column names stay while the days scroll. With large text for the width, or in senior mode, each day is a card instead, and today's has a gold edge.

**Tasbih.** A large ring in the middle with the number inside it, tappable as a whole, inside a plain string of beads that counts nothing; progress when there is a target. Presets come from content records that have a repeat greater than one: choosing one shows its text and sets its target. Undo, reset, history with totals for today.

**Memorize, onboarding, about.** The same components.

**Settings.** A short index of `ListGroup`s: each row has an icon tile, a title and what is chosen as subtitle, and opens its page: reading and text size (with the live preview), appearance and language, counting; reminders and prayer times, day and date; backup, about and sources. The senior mode switch stands alone on the index. On a narrow phone with large text the icons give their room to the text.

**Notification center.** One card for each section, with its switch and a short summary. The details appear only when it is on and opened with "details"; turning a section on opens it. Order: the permission (and the exact alarm card when it matters), prayer alerts, the three wird reminders in one card (a switch and time each, a pencil to change the time), the note from Adhkari (a switch and its time), the Thursday and Friday pictures in a card of the same rows, dhikr of the day, Friday, stop all (what it did is also said at the top), then help.

**Progress.** The month, its legend and numbers, then the last seven days: a thin gold bar for the wirds finished on each day, the number above it, the weekday letter below, today's underlined; each day is one sentence for a screen reader. With nothing finished, one quiet line instead. No streaks and nothing about missed days.

**Asking for reminders.** One list of switches with icon tiles (`ReminderChoices`): the three wirds with their times, the dhikr of the day, the note from Adhkari, the Thursday and Friday pictures, the prayer times. The second step of the introduction shows it with one gold button that turns them on and opens the Android dialog directly, and a quiet "not now". Who skipped, or updated, gets the same list once in a bottom sheet over the home screen, before the welcome card, which waits for the next time. With large text or on a short screen the buttons scroll with the list.

**Introduction.** Four steps: the appearance (light is chosen) with the text size, the picture of the day with a button that sends it at once, the reminders, start. The step of the picture is left out when there is nothing to share.

**Our other program** (`features/settings/tilawa_card.dart`). One card in the settings: a picture of the recitation site that is part of the app, what it does, a gold button that opens it in the browser and a quiet one that sends its link.

**Words of the notifications.** The titles and lines of the wird reminders, the Friday reminder and the weekly pictures change with the day in a fixed order (`notification_labels.dart`). They are friendly, never blame and never promise a reward. Prayer alerts stay factual.

**The note from Adhkari** (`message_planner.dart`). Once a day about noon: a dhikr or supplication from the records (not the one of that day's picture or dhikr notification), with a share action, and every third day, while the wird of that hour is not finished, a gentle line that opens it. It keeps an hour away from every other notification and moves for that, at most four hours; with no free time the day is skipped. On from the start for who allows notifications, with its own switch and time, and silent after "stop all". The book of the app is its large picture. By default a day has at most three notifications beyond the wird reminders and the prayer alerts: one dhikr, the note and the picture.

**Blocked notifications.** While reminders are chosen and Android blocks them, the home screen has one dismissible line under its header, and the notification center says that nothing will arrive.

**Prayer alerts.** The first section of the notification center: a switch, and in its details how long before, one checkbox for each of the five prayers and the city. On the prayer times screen each prayer row ends with a bell (ringing and gold when on, struck through and quiet when off); sunrise has none.

**Share picture.** A 1080 wide picture: the dhikr as large as fits, who recorded it, the count, the virtue and a footer with the icon of the app and "the Adhkari app" (`AppIconBadge`). While the app has a public link, the footer also carries its QR code (`features/share/qr_plate.dart`): dark modules on a light plate with a quiet zone in every look, never anything on top of it, with "scan and download" under the name, a fine line between them and the page number under the name too. The chip "download code" hides it; the icon and the name always stay. The user chooses what it shows besides the dhikr; only the line of the app stays in every picture. It is drawn the same whatever the phone's theme, direction or text size, and a Status keeps the top 250 and bottom 300 pixels free of text. Seven looks, each with its own frame (`features/share/share_frames.dart`): midnight and ivory (a thin double gold frame with a rosette at each corner, the lattice only outside it), emerald (the same, heavier), white (one hairline and larger text), maroon (a pointed geometric arch in a double line, small diamonds around it), dusk blue (a band of eight-fold tiles across the top and the bottom) and sand (a lattice screen in each corner). Nothing decorative is behind the text column; a test draws every frame and checks it. The colors are `AppColors` in `tokens.dart`. Until one is picked the look is ivory in a light app and midnight in a dark one. English readers get the translation under the Arabic. A text that no Status can hold becomes a numbered series ("1 / 3") of as few pages as possible, cut only at the end of a verse, or after punctuation or a line break of the text itself, with who recorded it and the app on every page; if there is no such place it is shared as a post, which grows with the text. Its footer reads from the right: the icon of the app, the name with what to do in the middle, and the QR code exactly as large as the icon. Ivory is the first look, in a light and in a dark app.

**Share sheet.** The preview is a pager, one page for each look with the neighbours peeking in; under it the name of the look between previous and next buttons, and dots. A series or a wird adds a strip of its pages. Then the sizes, a quiet "what to show" button that unfolds chips (virtue, narrator, grade, surah and verses, number of times, occasion, translation: only those the dhikr has; the shared text follows them too) and a switch for sending the text with the picture. The virtue is on by itself only while the Status still reads well, the one gold WhatsApp button, and compact bordered buttons: Telegram, Facebook, Instagram and Messenger when installed (neutral icons, no logos), save, copy text, other apps, text only. On a 412x870 screen all of them show without scrolling. The last look, size and switches are remembered. While pictures are drawn, one at a time and off screen, the button says which one and the others are disabled.

**Invitation to the app.** One quiet row with a gift icon: last on the home screen, first in the settings and on the about page. Its sheet is the share sheet (the same looks, sizes and targets, `features/share/picture_sender.dart`) with the picture of `invite_card.dart`: the icon large, the name, three short true lines with their icons, and the QR code with "scan and download" when there is a link. The friendly text always goes with the picture. Without a link neither says that the app can be downloaded anywhere. With a public link the icon and the QR code stand side by side at the top, equally large, over the name.

**After a finished wird.** Under everything that ends the reading, one outlined card: a small picture of a short dhikr just read, "send a dhikr to someone you love" and a close button. At most once a day, not in senior mode, not when all was skipped, and it rests after three dismissals in a row.

**Web page** (`site/`). The same tokens (light and dark by the system), type and icon; Arabic first with an English button. A wird link shows its card above everything else.

**Sharing my wird.** A share button on its screen opens the same sheet: one picture for each dhikr with "in my wird: n times", or the whole wird as text with the app name once at the end. With more than ten adhkar only the text is offered, and the sheet says why.

**The family wird.** The share button of my wird opens a short sheet with two rows: send it ready to open, or send pictures or text (the share sheet). "Ready to open": an optional name (30 characters, not stored), one gold send button, copy the code, a quiet QR button, then what will be sent (the start of each dhikr with its times). The QR code is dark on white with a quiet margin in both themes, never mirrored, and the line under it says honestly how it is read. "Got a wird code?" is a quiet button under the last card of the wird and on the empty screen; its sheet has paste, a field and one gold button.

**A received wird.** One screen for every way in: the book of the app in a soft disc, "someone sent you a wird", the name, how many adhkar and how many are missing, then each dhikr as the app has it, whole, with the sender's times in gold. The buttons stay at the foot: save; or add the new ones (gold) and replace mine (outlined, asks once more). After a tap they become "saved", start and undo. With large text or on a short screen the buttons sit above the adhkar and the medallion gives its room to them. A code that cannot be read says why in one sentence and offers to type another. No wird reminder exists for my wird, so none is offered.

**Welcome card.** A centered dialog in a fine double gold frame with small diamonds at its corners, the book of the app over the title where there is room: the kind of the text in gold, the whole text, its virtue under a small gold label, and one gold button. It fades and grows in once, not at all with reduced motion, and senior mode leaves it only share and done. The home screen shows the same text in a plain card.

**Bottom navigation** (`lib/app/bottom_dock.dart`). A floating dock: `elevated` surface, radius 28, hairline border (with a breath of gold in the dark), a soft shadow, 16 from the sides (8 under 360 wide) and 10 above the system bar, at most 520 wide. The screen runs under it and fades into the background around it. Four tabs, three in senior mode: outline icon, filled when selected; a gold pill behind the selected tab slides to it in `slow` (not with reduced motion); the label is always there, gold and semi-bold when selected; a light haptic on a change (if haptics are on); a tap on the current tab returns to its root. A `NavigationBar` inside it keeps the spoken "selected, tab x of n". Labels stop growing at 130% (115% on a narrow screen) and the bar grows with them.

Every scrolling tab screen ends its padding with `MediaQuery.paddingOf(context).bottom`, which is the height of the dock. Sheets opened from a tab use `useRootNavigator: true`, so that the dock does not cover them.
