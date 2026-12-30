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
- Icons: 20 inline, 24 normal, 32 feature. One family: Phosphor, regular weight; the fill variant only for a selected tab and a marked favorite (a bookmark). Every icon is a named `static const` in `lib/app/icons.dart` (nothing else writes `IconData`, so release builds can drop unused glyphs). Arrows and chevrons set `matchTextDirection`. The tasbih beads and the two raised hands are drawn in `lib/app/widgets/glyphs.dart` in the same rounded line. No `hands-praying`, no crosses, skulls or living beings. Material widgets keep their own built-in marks (chip check, drop-down arrow).
- Motion: `fast` 120 ms press, `standard` 200 ms, `slow` 250 ms; curve `easeOutCubic`. The entrance is one fade with an 8px rise, once per screen, at most 6 items with 30 ms between them.
- Gradients: only `heroGradient` (elevated to surface, top to bottom), the three of the time of day (`AppDayGradients`, to the surface) for the hero of the home screen, and `goldGradient` (goldBright to gold, for ornament strokes and progress).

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
| `GeometricPattern({opacity, child})` | a lattice of pointed arches with small dots, line art, 4–6% opacity |
| `Medallion({size, child})` | a calm soft disc with a fine gold ring and content in the middle |
| `AppIconBadge({size})`, `AppMark({size})` | the sign of the app: the open book with rays, with its plate or alone (`app_icon_badge.dart`). No star or rosette stands for the app anywhere |
| `ProgressRing({value, size, stroke, child})` | gold arc on a border track, animated changes |
| `AppEntrance({index, child})` | the entrance motion |
| `GoldDivider()` | short hairline with a small diamond in the middle |
| `AppSearchField({controller, hint, onChanged, clearTooltip})` | rounded search input |

## Screens

**Home.** Each thing appears once, and the app speaks to its user. In order: the header (the icon of the app beside the greeting by the time of day and the name, the settings button, the Hijri and Gregorian dates under them); the hero card of the wird of this hour; one notice, when there is something to say; the prayer card; the picture to share; the card of the user's shares; "today", a ring for every wird there is; and the shortcuts. On a 412x892 screen the button of the wird is there without scrolling. There is no arc and no star on this screen.

The hero card: a calm gradient of the time of day (`AppDayGradients`: warm for the morning, rose for the evening, blue for the night, in both themes), a progress ring with the icon of that time, the name, the count, about how many minutes are left, one line that speaks of where the wird stands (not started by time of day, in the middle, finished, back after days) and one gold button. A finished wird: the ring is full around a check in a gold disc and the button is quiet and outlined. With large text on a small screen the ring gives its place to the button. Nothing moves or sounds.

The notice (`features/home/home_notice.dart`, a pure function): at most one small card, with an icon, one short sentence, one action that opens the right place and a button that closes it. Warnings (notifications blocked, prayer alerts that could be late) come first, have an outline, and closing them is for good. Otherwise, in order: the picture of Thursday or Friday while nothing was shared that day; what the user started (reviews due, their own wird unfinished); the offer of a daily dhikr until answered; and then, taking turns by the day, reminders that are all off, no city, no wird of one's own, and an invitation to send a dhikr. Closing a notice keeps every friendly one away until the next day. It never blames and never promises a reward. Senior mode hears less.

The prayer card: the next prayer large with its time and countdown, the six times in a strip with the next one marked, and at the foot a tonal qibla button beside "all times". Without a city it invites to choose one, and keeps the qibla button.

The picture card ("share today"): the finished picture itself, up to 236 wide, in the chosen look (ivory until another is picked, also in the dark theme), a title, a line that says it is ready, a tonal "send on WhatsApp" button that opens the share sheet, where WhatsApp comes first, and a quiet "another one". Tapping the picture opens the whole dhikr. From Thursday 17:00 until the sunset of Friday (18:00 without a city) it shows the picture of that day, and the title says so. Senior mode has no "another one". Without content there is no card.

The shares card: how many times the user shared today and in all, in large figures, with a warm sentence and a button that sends another dhikr than the one of the picture card. With nothing shared yet there are no figures, only an invitation; a day without shares shows the total alone. No targets, streaks or rankings. Its foot is the app itself:

The daily suggestion of the app: the app icon, a question that changes every day, one gold line and a close button. The whole of it opens the sheet that sends the app. It goes for the day when the app was sent or it was closed, and then the quiet row takes its place. Never in senior mode or on the first day.

The sheet that sends the app ends with one row for the file of the app itself, only when the phone has it whole.

"Today" rings: each opens its wird and says it in full to a screen reader. Under the ring the short name (morning, evening...) and the count; when finished the ring is full, a check in a gold disc replaces the icon and the count becomes "done". Side by side while they fit, three to a line when they do not, and rows with the full names with large text or in senior mode.

Shortcuts: only what has no ring and no button of its own nearby (my wird, the tasbih, best adhkar, supplications from the Quran, the calendar), a two-column grid, one column with large text, on a narrow screen or in senior mode. The list is `homeShortcuts`, one entry each.

**Library.** Beside the title, the "saved" button (a bookmark, with the number of reviews that wait inside it); with large text or on a narrow screen it stands on a line of its own. Search, then filter chips (all, daily, occasions), then cards in a two-column grid with an icon tile, a name and a count: the wirds, then the chapters that are read to be sent on (Quran supplications, istighfar, supplications, dhikr, short hadiths) under their own heading, then the other chapters. One column when the text is large. In a list of adhkar each card shows the whole text, with a bar flush at its foot (`elevated` in dark, `backgroundAlt` in light) for the number of times, today's progress in a wird and the place in the list; only the memorize list stays at three lines. The bar ends with a share button. A verse excerpt has no verse number, and its reference under the text says it is part of a verse. A short hadith shows who recorded it in place of the times. A wird list has one gold button to start or resume, and a card opens the reading at that dhikr.

**Saved** (`/saved`, and `/memorize` which opens its second half). A switch of two halves, favorites and memorizing (one under the other with large text): the favorites as whole cards, and the memorization (today's reviews, what waits for its day, and how to begin). An empty half has a calm icon tile, one sentence and a button to choose a dhikr. Senior mode shows only the favorites until something is being memorized, and no number.

**My wird** (the wird the user builds from the adhkar of the content; nothing can be typed, and short hadiths are not offered). Empty: a medallion, one line and one gold button that opens the picker. The list looks like any wird list, with the user's number of times in each foot bar; a pencil in the app bar opens editing. Editing: an outlined "add" button, then a card for each dhikr with the start of its text, the original number when it was changed, and a foot bar with a drag handle, a stepper (holding a button goes on) and a trash button that offers undo. Senior mode adds up and down buttons; large text puts the stepper on its own line. Screen readers get the move actions of the list. Picker: the app bar, search, the library grouped by wird and chapter, a checkbox on each card (checked and disabled when already in the wird) and one gold button at the foot. It is read with the reading screen of every wird. Wherever a dhikr has its actions, "add to my wird" is one of them ("in my wird" when it is, with an undo in a snack bar, or in place inside a sheet); four actions stand two by two when the words need room. The library has a full-width card for it after the current wird.

**Reading** (session and single dhikr). The text is the only hero. A quiet top bar, thin gold progress, the text, then the counter. The counter is a large round ring button with the number; the whole lower area stays tappable. The closing view shows the book of the app in a soft disc with a gold check, one sentence and the buttons; it grows into place once. Previous, undo and skip are quiet icons with labels; share and the favorite bookmark are in the top bar. A short hadith has one gold share button where the counter would be. Adhkar turn sideways like an Arabic book in both languages (the next one lies to the left, and so does its button), and a completed one moves on by itself. A single dhikr opened from a chapter turns the same way and keeps its counts while the screen is open.

**Prayer** (the third tab, and the same screen pushed from the home screen or a notification). Hero: the city as the button that changes it, both dates, then the next prayer large with its time, a gold line that fills from the prayer before to this one, and the countdown; TalkBack reads it as one sentence. Under it the six times as rows with their bells (after the last prayer, tomorrow's), the next one with a gold edge, a label and bold text. Then a small live compass that says how to turn and opens the qibla (it also says when there is no compass or the city cannot tell), a `ListGroup` to the month and to the prayer alerts, the notes, and the calculation settings. Without a city: an icon, what the screen gives in three lines, the gold "find my location" button and an outlined "choose a city" under it. Where the phone was read, the city button says "your location" over "near ...", and a refresh button stands beside it (under it with large text). The compass listens only while its tab or screen is shown (`features/qibla/compass_listening.dart`, one sensor for all who listen).

**Qibla.** The city button, then one hero card without the pattern: what to do now in large words with a turn mark and a line of calm guidance, and a large dial (`features/qibla/compass_dial.dart`): a round face, ticks every 6 degrees, upright letters for north (gold), east, south and west, a long gold pointer and a gold diamond on the ring for the qibla, and a soft arc for what is left to turn. The dial turns with the phone and is never mirrored; a triangle at the top is where the phone points. Within 5 degrees (until 7, so that it does not flicker) the triangle fills, the ring turns thick gold, the face takes a gold tint, a filled gold disc with a check and the words say so, and there is one light haptic. Under the card the angle from north and the distance. A screen reader hears how far to turn and which way, at most every 4 seconds and in steps of 5 degrees. The dial stands still, north at the top, without a compass sensor and before the first reading. Within 30 km of the Kaaba there is no pointer, because a city does not tell the direction there; within 150 km a note says that it is rough. Low accuracy adds a card above that asks for a figure eight. Movement comes from sensor events only: no animation.

**Finding the location** (`features/prayer/locate.dart`). One gold button, "حدّد مكاني تلقائي": the first thing in the city list, the main action of the invitations of the prayer tab and the qibla. While it searches it shows a spinner; a failure is said in place in one sentence, with a button to the settings screen that can undo it. The city list: the governorates of Egypt with their capitals, the other Egyptian cities, then the rest (nearby first), each part under a heading; rows are at least 64 high.

**Doubtful compass.** With metal near or low accuracy: an outlined warning card with a warning mark, and near the qibla the words say that the direction is not certain; never the filled check, the gold dial or the haptic. By day the dial carries a small sun mark (a disc with rays) where the sun really is, and a card under it says how to compare it with the shadow.

**Monthly timetable.** The month with the previous and next arrows and its Hijri months, then a table of one row for each day: the Gregorian day with the Hijri day under it and the six times without "AM" and "PM". Fajr and maghrib have a faint gold band, gold names and bold figures. Today has a gold edge and the label "today", and the screen opens there. The month and the column names stay while the days scroll. With large text for the width, or in senior mode, each day is a card instead, and today's has a gold edge.

**Tasbih.** A large ring in the middle with the number inside it, tappable as a whole, inside a plain string of beads that counts nothing; progress when there is a target. Presets come from content records that have a repeat greater than one: choosing one shows its text and sets its target. Undo, reset, history with totals for today.

**Memorize, onboarding, about.** The same components.

**Settings.** A short index of `ListGroup`s: each row has an icon tile, a title and what is chosen as subtitle, and opens its page: reading and text size (with the live preview), appearance and language, counting; reminders and prayer times, day and date; backup, about and sources. The senior mode switch stands alone on the index. On a narrow phone with large text the icons give their room to the text.

**Notification center.** At the top the truth about this phone (`status_card.dart`): notifications allowed, exact time allowed and battery saving, each with a check or a fix button; the next three notifications from the plan that is really scheduled; "try now" and "try in one minute" (a real alarm). Then "how many": few, some, many, or "your own" once single switches were changed (`preset_chooser.dart`, `reminder_kinds.dart`). Then three groups with their headings: prayer (alerts before and at each prayer, each with its switch; the after-prayer adhkar), my adhkar (the three wird reminders, my own wird, memorizing reviews), sharing and messages (the note, the pictures, dhikr of the day, Friday). Details are behind a tap. Then stop all (what it did is also said at the top) and help, which ends with the steps for Samsung, Xiaomi, Oppo and Realme, Huawei and Honor.

**Progress.** The month, its legend and numbers, then the last seven days: a thin gold bar for the wirds finished on each day, the number above it, the weekday letter below, today's underlined; each day is one sentence for a screen reader. With nothing finished, one quiet line instead. No streaks and nothing about missed days.

**Asking for reminders.** One list of switches with icon tiles (`ReminderChoices`), all on: the three wirds with their times, the prayers, after the prayers, my wird with the reviews, the dhikr of the day, the pictures, the note, Friday. One gold button turns them on and opens the Android dialog, a quiet "not now" is respected. The second step of the introduction shows it. Who skipped, or updated without having nearly all of them on, gets it once in a bottom sheet over the home screen (once for each `AppSettings.offerVersion`; only an answer counts). With large text or on a short screen the buttons scroll with the list.

**Introduction.** Four steps: the appearance (light is chosen) with the text size, the picture of the day with a button that sends it at once, the reminders, start. The step of the picture is left out when there is nothing to share.

**Our other program** (`features/settings/tilawa_card.dart`). One card in the settings: a picture of the recitation site that is part of the app, what it does, a gold button that opens it in the browser and a quiet one that sends its link.

**Words of the notifications.** The titles and lines of the wird reminders, the Friday reminder and the weekly pictures change with the day in a fixed order (`notification_labels.dart`). They are friendly, never blame and never promise a reward. Prayer alerts stay factual.

**The note from Adhkari** (`message_planner.dart`). Once a day about noon: a dhikr or supplication from the records (not the one of that day's picture or dhikr notification), with a share action, and every third day, while the wird of that hour is not finished, a gentle line that opens it. The book of the app is its large picture.

**How many, and when** (`notification_plan.dart`). The owner asked for many notifications (2026-12-30), which replaces the earlier limit of three a day: with everything on a day can have the two alerts of five prayers, the five after-prayer reminders, the wirds, my wird, the reviews, the note, a picture and three to eight dhikr. No two come at the same minute, and ten minutes are kept between those that are not prayer alerts. From 23:00 to 6:00 only prayer alerts, after-prayer reminders and the wird, my-wird and review reminders at the user's times arrive.

**Blocked notifications.** While reminders are chosen and Android blocks them, the notice of the home screen says so until it is closed, and the notification center says that nothing will arrive.

**Prayer alerts.** A switch for the whole, and in its details one for the alert before the prayer (15 minutes unless 5, 10, 20, 30, 45 or 60 is chosen), one for the alert at its time, a checkbox for each of the five prayers and the city. Both name the prayer and its time. On the prayer times screen each prayer row ends with a bell (ringing and gold when on, struck through and quiet when off); sunrise has none.

**Share picture.** A 1080 wide picture: the dhikr as large as fits, who recorded it, the count, the virtue and a footer with the icon of the app and "the Adhkari app" (`AppIconBadge`). While the app has a public link, the footer also carries its QR code (`features/share/qr_plate.dart`): dark modules on a light plate with a quiet zone in every look, never anything on top of it, with "scan and download" under the name, a fine line between them and the page number under the name too. The chip "download code" hides it; the icon and the name always stay. The footer is small on purpose, so that the dhikr leads: the code is 148 pixels (version 3, lowest error correction, 4 pixels to a module, 4 free modules around it), and it read with two decoders after JPEG at 1080 wide. The user chooses what it shows besides the dhikr; only the line of the app stays in every picture. It is drawn the same whatever the phone's theme, direction or text size, and a Status keeps the top 250 and bottom 300 pixels free of text. Eight looks, each with its own frame (`features/share/share_frames.dart`): ivory and midnight (a thin double gold frame, a ring at each corner with fine curves inside it, a field of dots only outside), sage (light green, a rounded double line with rays spreading from its top and foot), emerald (like the first, heavier, with more curves and rays at top and foot), white (one hairline and larger text), maroon (a pointed arch in a double line, small diamonds around it), dusk blue (an arcade of crossing arches across the top and the bottom) and sand (a fan of fine curves in each corner). The ornament is never the eight-point star, which was the old logo. Nothing decorative is behind the text column; a test draws every frame and checks it. The colors are `AppColors` in `tokens.dart`. Until one is picked the look is ivory in a light app and midnight in a dark one. English readers get the translation under the Arabic. A text that no Status can hold becomes a numbered series ("1 / 3") of as few pages as possible, cut only at the end of a verse, or after punctuation or a line break of the text itself, with who recorded it and the app on every page; if there is no such place it is shared as a post, which grows with the text. Its footer reads from the right: the icon of the app, the name with what to do in the middle, and the QR code exactly as large as the icon, close together in the middle of the picture. Ivory is the first look, in a light and in a dark app.

**Share sheet.** The preview is a pager, one page for each look with the neighbours peeking in; under it the name of the look between previous and next buttons, and dots. A series or a wird adds a strip of its pages. Then the sizes, a quiet "what to show" button that unfolds chips (virtue, narrator, grade, surah and verses, number of times, occasion, translation: only those the dhikr has; the shared text follows them too) and a switch for sending the text with the picture. The virtue is on by itself only while the Status still reads well. Then where to send, in this order: the large gold WhatsApp button with its icon; a row of round icons with names (Telegram, Facebook, Instagram and Messenger when installed, then other apps); and three compact bordered buttons (save, copy text, text only). With none of those apps installed, "other apps" joins the buttons. The icons of apps are the real ones: Android gives the icon of the installed app (`PlatformBridge.appIcon`), so no logo is shipped; the neutral icon stands in only when there is none. On a 412x870 screen all of them show without scrolling. The last look, size and switches are remembered. While pictures are drawn, one at a time and off screen, the button says which one and the others are disabled.

**Invitation to the app.** One quiet row with a gift icon: at the foot of the shares card on the home screen, first in the settings and on the about page. Its sheet is the share sheet (the same looks, sizes and targets, `features/share/picture_sender.dart`) with the picture of `invite_card.dart`: the icon, the name, three short true lines with their icons, and the QR code with "scan and download" when there is a link. The friendly text always goes with the picture. Without a link neither says that the app can be downloaded anywhere. With a public link the icon and the QR code stand side by side at the top, equally large, over the name.

**After a finished wird.** Under everything that ends the reading, one outlined card: a small picture of a short dhikr just read, "send a dhikr to someone you love" and a close button. At most once a day, not in senior mode, not when all was skipped, and it rests after three dismissals in a row.

**Web page** (`site/`). The same tokens (light and dark by the system), type and icon; Arabic first with an English button. In order: the first screen (the icon large in a soft gold light, the name, the promise, one large download button with the version, "always the latest" and the size under it, and on a wide screen a phone picture beside them), how to install in three numbered steps, six features with icon tiles, the screenshots, privacy, one quiet button that sends the address of the page, and last the card of the recitation site with its picture and a button that opens it in a new tab. A wird link shows its card above everything else, and there the download is only a quiet outlined button. The link preview (`preview-book.png`) is midnight with soft gold rays, the icon large, the name and the promise, all inside the middle square, because chats show it small or cropped. No ornament of the old logo anywhere.

**Sharing my wird.** A share button on its screen opens the same sheet: one picture for each dhikr with "in my wird: n times", or the whole wird as text with the app name once at the end. With more than ten adhkar only the text is offered, and the sheet says why.

**The family wird.** The share button of my wird opens a short sheet with two rows: send it ready to open, or send pictures or text (the share sheet). "Ready to open": an optional name (30 characters, not stored), one gold send button, copy the code, a quiet QR button, then what will be sent (the start of each dhikr with its times). The QR code is dark on white with a quiet margin in both themes, never mirrored, and the line under it says honestly how it is read. "Got a wird code?" is a quiet button under the last card of the wird and on the empty screen; its sheet has paste, a field and one gold button.

**A received wird.** One screen for every way in: the book of the app in a soft disc, "someone sent you a wird", the name, how many adhkar and how many are missing, then each dhikr as the app has it, whole, with the sender's times in gold. The buttons stay at the foot: save; or add the new ones (gold) and replace mine (outlined, asks once more). After a tap they become "saved", start and undo. With large text or on a short screen the buttons sit above the adhkar and the medallion gives its room to them. A code that cannot be read says why in one sentence and offers to type another. No wird reminder exists for my wird, so none is offered.

**Welcome card.** A centered dialog in a fine double gold frame with small diamonds at its corners, the book of the app over the title where there is room: the kind of the text in gold, the whole text, its virtue under a small gold label, and one gold button. It fades and grows in once, not at all with reduced motion, and senior mode leaves it only share and done. The home screen shows the same text in a plain card.

**Bottom navigation** (`lib/app/bottom_dock.dart`). A floating dock: `elevated` surface, radius 28, hairline border (with a breath of gold in the dark), a soft shadow, 16 from the sides (8 under 360 wide) and 10 above the system bar, at most 520 wide. The screen runs under it and fades into the background around it. Four tabs (home, adhkar, prayer, tasbih), in senior mode too: outline icon, filled when selected; a gold pill behind the selected tab slides to it in `slow` (not with reduced motion); the label is always there, gold and semi-bold when selected; a light haptic on a change (if haptics are on); a tap on the current tab returns to its root. A `NavigationBar` inside it keeps the spoken "selected, tab x of n". Labels stop growing at 130% (115% on a narrow screen) and the bar grows with them.

Every scrolling tab screen ends its padding with `MediaQuery.paddingOf(context).bottom`, which is the height of the dock. Sheets opened from a tab use `useRootNavigator: true`, so that the dock does not cover them.
