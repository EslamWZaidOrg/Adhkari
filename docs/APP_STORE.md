# App Store page (draft)

Check every claim against the iOS build before submitting. Remove what was hidden.

## App information

| Field | Value |
|---|---|
| Name (30) | أذكاري / Adhkari |
| Bundle ID | `app.adhkari.ios` (to be confirmed) |
| SKU | `adhkari-ios` |
| Primary language | Arabic |
| Primary category | Reference |
| Secondary category | Books |
| Price | Free, no in-app purchases |
| Support URL | https://adhkariapp.pages.dev/ (see `docs/IOS.md`, step 5) |
| Privacy policy | https://adhkariapp.pages.dev/privacy/ |
| Contact | ahmedsaeed2515@gmail.com |

The account also has to declare its **EU trader status** (Digital Services Act) before new apps can be
distributed in the EU. Only the account holder or an admin can do it.

## Arabic

Subtitle (30): `أذكار الصباح والمساء بلا نت`

Keywords (100): `أذكار,الصباح,المساء,دعاء,أدعية,سبحة,قبلة,مواقيت,الصلاة,ورد,تسبيح,النوم`

Description:

```
أذكاري تطبيق هادئ لقراءة الأذكار: الصباح والمساء والنوم والاستيقاظ وبعد الصلاة، وأبواب للمناسبات. افتحه واضغط "ابدأ"، ويعرض لك ورد الوقت الحالي مباشرة.

القراءة
• خط كبير وواضح تختار حجمه بنفسك.
• مساحة عدّ كبيرة تصلها بإبهامك، مع تراجع وتخطٍّ.
• مكانك يُحفظ مع كل عدّة.
• بطاقة توثيق مع كل ذكر تعرض مصدره.

على راحتك
• تذكيرات اختيارية، ولا يصلك تذكير بورد أتممته.
• تقويم شهري لأيام قراءتك.
• وضع للحفظ مع مواعيد مراجعة متباعدة.
• سبحة بهدف تحدده أنت.
• مواقيت الصلاة واتجاه القبلة، محسوبة على جهازك.
• التاريخ الهجري، وبحث ومفضلة.
• وضع لكبار السن ودعم لقارئ الشاشة.

خصوصيتك
• لا إعلانات ولا حساب ولا تتبّع.
• الأذكار والصلاة والقبلة تعمل بلا إنترنت. يُستخدم الإنترنت للمكتبة، ولعدّ مجهول بلا اسم ولا معرّف لجهازك.

نص الآيات من مشروع تنزيل (tanzil.net).
أحاديث الأبواب من موسوعة الأحاديث النبوية (HadeethEnc.com).
```

## English

Subtitle (30): `Morning and evening adhkar`

Keywords (100): `adhkar,azkar,dhikr,dua,muslim,prayer times,qibla,tasbih,islam,morning,evening`

Description:

```
Adhkari is a calm app for reading adhkar: morning, evening, sleep, waking up and after prayer, with chapters for occasions. Open it, tap Start, and the wird for the current time is ready. The adhkar are in Arabic.

• Large, clear text in the size you choose.
• A big counting area, with undo and skip.
• The source of each dhikr.
• Optional reminders, a monthly calendar and a memorization mode.
• A tasbih counter, prayer times and the qibla, worked out on your device.
• Search, favorites, senior mode and screen reader support.

No ads, account or tracking. Reading, prayer times and the qibla work offline. The internet is used for the library and for anonymous counting, with no name or device identifier. Notifications of news, if you allow them, come through Apple and Google.

Quran text from Tanzil (tanzil.net). Hadith from HadeethEnc.com.
```

## App privacy

- Data collected: **Usage Data → Product Interaction**, for Analytics, **not linked** to the user,
  **not used for tracking** (`lib/features/stats/usage_counts.dart`).
- **Identifiers → Device ID**, for App Functionality, **not linked**, **not used for tracking**: the
  number Apple and Google give the phone for notifications, only while notifications are allowed.
  "Instant news" is on by default and can be switched off in the app. Our server never receives it (`lib/features/push/`).
- Location is used on the device only and is not sent: not "collected".
- No account, so no account deletion requirement.

## Age rating

No violence, sexual content, profanity, drugs, gambling, user-to-user communication or purchases.
The library shows content from the internet that the developer publishes; answer that question truthfully.

## Screenshots

iPhone 6.9" (1320×2868 or 1290×2796), from the iOS build itself, at least three: home, a session,
prayer times. Do not reuse the Android screenshots.

## Notes for App Review

```
No sign-in is needed. All reading features work offline. Location is optional and only used on the device
to work out prayer times and the qibla direction. Notifications are optional local reminders.
```
