# iPhone version: status

Branch `ios/app-store` on `EslamWZaidOrg/Adhkari`. Not merged into `main`.
Bundle ID `app.adhkari.ios` (widget: `app.adhkari.ios.widget`), iPhone only, iOS 15 or later.

## What was verified, and how

All on GitHub Actions (`.github/workflows/ci.yml`), Flutter 3.50.4:

- Format, analyze, content validation, tests (also with `TZ=Africa/Cairo`) and golden tests, on Linux.
- Android trial APK builds and passes `tool/check_network.sh`.
- The production iPhone app builds for a device (unsigned) and contains the widget, both privacy
  manifests, both notification sounds and the production content.
- On an iPhone simulator, `tool/screenshot_tour.dart` opens 14 screens in Arabic, light theme, and the
  app reports no missing channel or failed start. The screenshots are the `ios-screenshots` artifact.

**Nothing has been tried on a real iPhone.** A simulator cannot show whether these work:

- notifications arriving (with the app closed), their sounds, and the snooze and start buttons
- location and the qibla compass
- the home screen widget (it compiles and is inside the app, but was never placed on a screen)
- sharing, saving a picture to Photos, saving and opening files
- `adhkari://` links from another app
- vibration, keeping the screen on
- VoiceOver, the largest text size, English and the dark theme (not in the screenshots)

## What is different from Android

- **Reminders stop after some days without opening the app.** An iPhone keeps 64 pending
  notifications. The app schedules the soonest 56 and plans again on each start. There is no background
  refresh in this version. The app says this in the reminder help.
- Prayer alerts are marked time sensitive, but the app does not have that entitlement, so a Focus mode
  may hold them back.
- Hidden, because iOS does not allow them: dhikr over other apps, the pinned notification, counting with
  the volume buttons, sharing straight to a chosen app, sharing the app file, library news
  notifications, and the battery and exact alarm guidance.
- The privacy text is its own file (`assets/legal/privacy_*_ios.txt`) and speaks of iCloud backup.
- Invitations and shared pictures lead to the App Store page. "Send my wird" has no web page link on iOS.

## Uploading

A push to `ios/testflight` builds, signs in Apple's cloud with the repository secrets and uploads to
App Store Connect. The build number is the number of the workflow run.

## Still open before submitting for review

1. Install from TestFlight on a real iPhone and go through the list above.
2. Replace the App Store Connect API key: the private key appeared in a chat on 2027-01-01. Create a new
   one, update `ASC_KEY_ID` and `ASC_KEY_P8`, and revoke the old one.
3. Store listing, screenshots, privacy answers, age rating, support and privacy URLs. The website offers
   the Android file, so think twice before using it as the support URL (guideline 2.3.10).
4. The icon: commercial terms of the AI tool that made the first version are still unconfirmed
   (`docs/SOURCES.md`).
5. 40 adhkar are in the production content without review, by the owner's decision (`docs/DECISIONS.md`).
6. The Quran card in Settings opens another website of the owner in the browser. App Review may ask
   about it.
