# Adhkari

Arabic-first, offline adhkar app for Android (Flutter). Full spec: `docs/SPEC.md`. Read the relevant section before starting a phase.

For the iOS port and the App Store release, read `docs/IOS.md` first.

Talk to the user in simple Egyptian Arabic. Code, comments, file names and commit messages are in English.

## Rules that must not be broken

1. Never write religious text from memory: no verse, hadith, dhikr, virtue, repeat count or hadith grade. All of it comes from a source file in `content/raw/` through an import script. If something is missing, leave the field empty and log it in `docs/CONTENT_TODO.md`.
2. Never correct religious text yourself. Log doubts for human review.
3. Production builds contain only human-reviewed content (`review_status = approved`). Never set `approved` yourself. Exception by the owner for the first release: `_includeUnreviewed` in `tool/bundle_content.dart` (see `docs/DECISIONS.md`).
4. No ads, login or tracking. The only counting is the anonymous daily totals the owner asked for (`lib/features/stats/usage_counts.dart`): no identifier of any kind, and the privacy texts say so.
5. No code, data, audio or fonts without a clear license. Record each one in `docs/SOURCES.md`.
6. Never commit signing keys or passwords.
7. Never say something works unless you ran it. State what you could not test.

## Workflow

- Work one phase at a time (spec section 9). Stop at the end of each phase until the user says "كمّل".
- Never merge into `main` without the user's approval.
- Record technical decisions in `docs/DECISIONS.md`.

## Commands

Flutter version: see `FLUTTER_VERSION` in `.github/workflows/ci.yml`.

```sh
flutter pub get        # also regenerates lib/l10n/generated
dart run tool/bundle_content.dart dev   # needed once before "flutter test"
flutter run                             # "dev" flavor, shows unreviewed content
flutter build apk --release --flavor dev
flutter build apk --release --flavor prod   # fails without approved content
```

Before every commit:

```sh
dart format lib test tool store
flutter analyze
dart run tool/validate_content.dart
flutter test
TZ=Africa/Cairo flutter test test/core   # daylight saving time
```

After changing a table in `lib/core/database.dart`: raise `schemaVersion`, add a migration, then `dart run build_runner build`.
After an intended visual change: `flutter test --update-goldens test/golden`, then look at the images.

## Content pipeline

`content/raw/` → `tool/import_content.dart` → `content/adhkar.json` → `tool/export_review.dart` → human reviewer → `tool/import_review.dart`. Steps are in `docs/REVIEW.md`.

- Adhkar from hadiths are cut out by `content/hadith_adhkar.json`, which names only their first and last words (`tool/extract_hadeethenc.dart` copies the needed rows into `content/raw/hadeethenc/`).
- Translations have their own sheet and approval (`translation_en` in each record).
- Never edit `content/adhkar.json` or `docs/CONTENT_TODO.md` by hand. Reviewer questions and verse references live in `content/import_rules.json`.
- Run `tool/import_review.dart` only on a file the user says a human reviewer filled in.

## Conventions

- `lib/core` has no UI. Rules that need tests are pure functions: `day_logic`, `wird_planner`, `reminder_planner`, `review_schedule`, `session_state`.
- Get the time from `clockProvider`, never `DateTime.now()` in features.
- After changing anything reminders or the widget depend on, call `syncProvider`.
- `WirdWidgetProvider.kt` repeats the rules of `AppSettings.boundsAt` and `DayBounds`. Change both together.
- Use `settings.boundsAt(now)` and `settings.dayKeyAt(now)`, not `settings.bounds`: the prayer times of the chosen city move them.
- Import Material from `package:material_ui/material_ui.dart`, not `package:flutter/material.dart` (deprecated).
- In widget tests, `tester.pageBack()` does not find the `material_ui` back button. Tap `find.byType(BackButton)`.
- The look of every screen follows `docs/DESIGN.md`. Colors (`context.colors`), spacing, durations and font names come from `lib/app/tokens.dart`, shared components from `lib/app/widgets/`.
- UI strings live in `lib/l10n/app_ar.arb` and `app_en.arb`. Add every string to both.
- Religious text is Arabic in both languages: give it an explicit text direction.
- Use directional insets and alignments (`EdgeInsetsDirectional`, `AlignmentDirectional`).
