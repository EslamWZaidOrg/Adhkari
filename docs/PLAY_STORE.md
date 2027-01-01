# دليل رفع «أذكاري» على Google Play

آخر تحديث: 1 يناير 2027. الإصدار: **2.0.0 (17)**. الحزمة: `app.adhkari.android`.

## 0. قبل أي رفع: حاجات لازم تخلص

| # | المطلوب | ليه | مين |
|---|---|---|---|
| 1 | **مراجعة الأذكار واعتمادها** ([REVIEW.md](REVIEW.md)) | كل السجلات (389) لسه `pending`، وبناء نسخة المتجر بيفشل عن قصد. 18 منها محجوبة لشك في التشكيل أو الدرجة ([CONTENT_CHECK.md](CONTENT_CHECK.md)) | مراجع مؤهل |
| 2 | **بريد دعم** مخصص للتطبيق (تم: ahmedsaeed2515@gmail.com) | Google بتطلبه في صفحة المتجر، وزر «بلّغ عن خطأ» محتاجه، وسياسة الخصوصية لازم يبقى فيها وسيلة تواصل | صاحب المشروع |
| 3 | (تم) إضافة البريد في `assets/legal/privacy_ar.txt` و`privacy_en.txt` ثم نشر الموقع | البريد ظاهر في الصفحة المنشورة، ويدخل التطبيق مع البناء الجاي | بعد (2) |
| 4 | **مفتاح الرفع** وأسراره على GitHub ([RELEASE.md](RELEASE.md)) | من غيره الملف بيتوقّع بمفتاح تجريبي والمتجر بيرفضه | صاحب المشروع |
| 5 | **حساب مطور** Google Play (25 دولار مرة واحدة) وتوثيق الهوية | | صاحب المشروع |
| 6 | تأكيد إن أداة الذكاء الاصطناعي اللي ولّدت صورة الأيقونة الأصلية بتسمح بالاستخدام التجاري | مكتوبة «لسه محتاج تأكيد» في [SOURCES.md](SOURCES.md) | صاحب المشروع |

> **حساب شخصي جديد؟** Google بتطلب اختبارًا مغلقًا بـ**12 مختبِر على الأقل لمدة 14 يومًا متواصلة** قبل النشر العام
> ([الشروط](https://support.google.com/googleplay/android-developer/answer/14151465)). جهّز الإيميلات من دلوقتي. حساب المؤسسة مش عليه الشرط ده حسب المتاح.

## 1. إنشاء التطبيق

| الحقل | القيمة |
|---|---|
| اسم التطبيق | أذكاري |
| اللغة الافتراضية | العربية (ar) |
| تطبيق أم لعبة | تطبيق |
| مجاني أم مدفوع | مجاني (ما ينفعش يتحول لمدفوع بعدين) |
| Play App Signing | وافق |
| الفئة | الكتب والمراجع (Books & Reference) |
| بريد التواصل (إلزامي) | ahmedsaeed2515@gmail.com |
| الموقع | `https://adhkariapp.pages.dev/` |
| الهاتف | اختياري، وبيظهر للناس |
| سياسة الخصوصية | `https://adhkariapp.pages.dev/privacy/` |

## 2. نصوص صفحة المتجر

المصدر: `store/listing/ar.md` و`en.md`. لو عدّلت هنا عدّل هناك.

### العربية

**الاسم** (24 من 30)

```
أذكاري
```

**الوصف القصير** (58 من 80)

```
أذكار وقرآن ومواقيت الصلاة والأذان. بلا إعلانات ولا تتبّع.
```

**الوصف الكامل**

```
أذكاري تطبيق هادئ ليومك: الأذكار والقرآن والصلاة في مكان واحد، بلا إعلانات ولا حساب ولا تتبّع. واجهته فاتحة هادئة، ولك أن تختار الداكنة أو تتبع إعدادات هاتفك.

الأذكار
• الصباح والمساء والنوم والاستيقاظ وبعد الصلاة، وأبواب للمناسبات.
• اضغط "ابدأ" ويعرض لك ورد الوقت الحالي مباشرة.
• خط كبير تختار حجمه، ومساحة عدّ كبيرة، ومكانك يُحفظ مع كل عدّة.
• بطاقة توثيق مع كل ذكر تعرض مصدره.

القرآن الكريم
• المصحف كامل بعرض الصفحات أو متصلًا أو آية آية، بلا إنترنت.
• فهرس للسور والأجزاء، وبحث، وعلامات، و"كمّل القراءة" من حيث وقفت.
• التفسير الميسر لكل آية.
• حفظ الآيات مع مراجعة متباعدة.
• النص بتنسيق التطبيق، وليس صورة من المصحف المطبوع.

الاستماع
• تلاوات برواية حفص عن عاصم لقرّاء كثيرين من موقع mp3quran.net.
• تتلوّن الآية المقروءة في التلاوات التي لها توقيت، ويمكنك تكرارها للحفظ.
• التلاوات تحتاج إلى الإنترنت، إلا السور التي نزّلتها على هاتفك.

الختمة
• خطة على أيام أو دقائق كل يوم، ولو فاتك يوم يتوزع الباقي على ما بعده.
• ختمة للعائلة: قسّم الأجزاء وأرسل لكل واحد جزءه برابط، بلا حساب.

الصلاة
• مواقيت الصلاة واتجاه القبلة لمدينتك أو لمكانك، محسوبة على جهازك.
• أذان كامل وقت كل صلاة، شغّال من البداية: يظهر بعد اختيار مدينتك والسماح بالإشعارات، ويُسمع والهاتف صامت. يمكنك اختيار نغمة قصيرة أو إيقافه.
• ذكر قصير يُقال بصوت على مدار اليوم، شغّال من البداية ويمكنك إيقافه.
• إشعار هادئ على شاشة القفل، إن أردت.

رمضان والجمعة
• بطاقة في وقتها، وتذكير بالسحور والمغرب، وتذكير قبل مغرب الجمعة، وكلها اختيارية.
• التاريخ الهجري، ويمكنك تعديله يومًا أو يومين.

المشاركة والأهل
• أرسل ذكرًا برابط يفتحه في التطبيق، ويردّ عليك من وصله أنه قرأه.
• صور جاهزة للأذكار، و"وردي": اجمع وردك وأرسله لأهلك برابط أو رمز QR.

على راحتك
• تذكيرات اختيارية، وسبحة، وحفظ للأذكار، وتقويم لأيام قراءتك، وويدجت.
• وضع لكبار السن، ودعم لقارئ الشاشة، وواجهة بالعربية أو الإنجليزية.
• مكتبة إضافية تحتاج إلى الإنترنت.
• اختياريًا: ذكر قصير على الشاشة، يحتاج إلى إذن "الظهور فوق التطبيقات".

خصوصيتك
• لا إعلانات ولا حساب ولا تتبّع، وبياناتك تبقى على جهازك.
• الأذكار ونص القرآن والتفسير والصلاة والقبلة تعمل بلا إنترنت. يُستخدم الإنترنت للتلاوات، والمكتبة، وأخبار التطبيق، ولعدّ مجهول (التثبيت، وفتح التطبيق، والمشاركات) بلا اسم ولا معرّف لجهازك.
• إشعارات الأخبار الفورية تصل إذا سمحت للتطبيق بالإشعارات، عن طريق خدمة الرسائل من Google، ويمكنك إيقافها من التطبيق.
• تحديد المكان اختياري، ويبقى على جهازك، ولا يُرسل لأحد.

نص القرآن من مشروع تنزيل (tanzil.net)، والتفسير الميسر من QuranEnc.com.
أحاديث الأبواب من موسوعة الأحاديث النبوية (HadeethEnc.com).
```

### English (en-US)

**Name** (23 of 30)

```
Adhkari
```

**Short description** (71 of 80)

```
Adhkar, Quran, prayer times and adhan. No ads, no account, no tracking.
```

**Full description**

```
Adhkari is a calm app for your day: adhkar, the Quran and prayer in one place, with no ads, no account and no tracking. The look is light and quiet, with a dark theme or the theme of your phone if you prefer. The app is in Arabic and English; the adhkar and the Quran are in Arabic.

Adhkar
• Morning, evening, sleep, waking up and after prayer, with chapters for occasions.
• Tap Start and the wird for the current time is ready.
• Large text in the size you choose, a big counting area, and your place saved with every count.
• A documentation card with the source of each dhikr.

The Quran
• The whole Quran as pages, as flowing text or verse by verse, without the internet.
• Surahs and juz, search, bookmarks, and "continue reading" from where you stopped.
• The Muyassar tafsir (in Arabic) for every verse.
• Memorize verses with spaced reviews.
• The text is laid out by the app; these are not images of a printed mushaf.

Listening
• Recitations of Hafs from Asim by many reciters, from the website mp3quran.net.
• The verse being recited is highlighted where the recitation has timings, and you can repeat it to memorize.
• Recitations need the internet, except the surahs you downloaded to your phone.

Khatma
• A plan by days or by minutes a day. Miss a day and what is left spreads over the days to come.
• A family khatma: divide the juz and send each person their part as a link, without accounts.

Prayer
• Prayer times and the qibla for your city or your location, worked out on your device.
• A full adhan at every prayer, on from the start: it sounds once you chose your city and allowed notifications, also on a silent phone. You can choose a short tone or switch it off.
• A short spoken dhikr through the day, on from the start; you can switch it off.
• A quiet notification on the lock screen, if you want it.

Ramadan and Friday
• A card in its time, reminders for suhoor and maghrib, and one before maghrib on Friday, all optional.
• The Hijri date, which you can adjust by a day or two.

Sharing and family
• Send a dhikr as a link that opens in the app, and get a reply that it was read.
• Ready pictures of adhkar, and your own wird sent to your family by a link or a QR code.

At your own pace
• Optional reminders, a tasbih counter, memorizing adhkar, a calendar of your days and a widget.
• A senior mode and screen reader support.
• An extra library that needs the internet.
• Optional: a short dhikr on the screen, which needs the "display over other apps" permission.

Your privacy
• No ads, no account, no tracking. Your data stays on your device.
• Adhkar, the Quran text and tafsir, prayer times and the qibla work without the internet. It is used for recitations, the library, the news of the app, and anonymous counts (installs, opens and shares) with no name and no device identifier.
• Instant notifications of news arrive if you allow the app's notifications, through Google's messaging service, and you can switch them off in the app.
• Location is optional, stays on your device and is not sent to anyone.

Quran text from the Tanzil Project (tanzil.net), Muyassar tafsir from QuranEnc.com.
Hadiths of the chapters from HadeethEnc.com.
```

### ملاحظات الإصدار (Release notes)

انسخ الكتلة كلها في خانة Release notes (500 حرف لكل لغة بالكتير):

```
<ar>
الجديد في الإصدار 2:
• القرآن الكريم كامل مع التفسير الميسر، بلا إنترنت.
• تلاوات لقرّاء كثيرين (تحتاج إلى الإنترنت أو تنزّلها).
• ختمة لك، وختمة للعائلة برابط.
• أذان كامل وقت الصلاة.
• رمضان والجمعة: بطاقات وتذكيرات.
• أرسل ذكرًا لمن تحب برابط يفتحه في التطبيق.
</ar>
<en-US>
New in version 2:
• The whole Quran with the Muyassar tafsir, offline.
• Recitations by many reciters (online, or download them).
• A khatma plan, and a family khatma by links.
• A full adhan at prayer time.
• Ramadan and Friday: cards and reminders.
• Send a dhikr to someone you love as a link that opens in the app.
</en-US>
```

## 3. الصور

| الخانة | الملف | المواصفة |
|---|---|---|
| App icon | `store/icon-512.png` | 512×512، PNG 32-bit |
| Feature graphic | `store/feature-graphic.png` | 1024×500، من غير شفافية |
| Phone screenshots (2 إلى 8) | `store/screenshots/1_home.png` … `8_dark.png` | 1080×1920، من غير شفافية |
| Tablet | اختياري، مش موجود حاليًا | |

نص بديل مقترح للقطات (بالترتيب): الشاشة الرئيسية وورد الصباح · قراءة ذكر مع زر العد · أقسام الأذكار · مواقيت الصلاة · السبحة · وضع الحفظ · تقويم أيام القراءة · الوضع الداكن.

**مهم:** اللقطات الحالية فيها نص من محتوى التجربة اللي لسه ما اتراجعش. بعد الاعتماد خدها من جديد:

```sh
TZ=Africa/Cairo flutter test --update-goldens store/screenshots_test.dart
node store/flatten_png.mjs store/screenshots
```

جملة «أهدأ مكان في موبايلك» في صورة الغلاف فيها صيغة تفضيل، وإرشادات Google بتنصح بتجنبها. لو اترفضت الصورة غيّر الجملة في `store/render.js`.

## 4. قسم App content

| النموذج | الإجابة |
|---|---|
| Privacy policy | `https://adhkariapp.pages.dev/privacy/` |
| Ads | لا، مفيش إعلانات |
| App access | كل الوظائف متاحة من غير تسجيل دخول |
| Content ratings (IARC) | الفئة: All Other App Types. كل أسئلة العنف والجنس واللغة والمخدرات والقمار: لا. تواصل بين المستخدمين داخل التطبيق: لا. مشاركة الموقع مع آخرين: لا. مشتريات: لا. محتوى من الإنترنت: **نعم** (المكتبة والتلاوات) |
| Target audience | **13–15 و16–17 و18+**. اختيار أعمار أقل من 13 يدخّلك في سياسة العائلات ومتطلبات زيادة |
| News app | لا |
| Government app | لا |
| Financial features | لا شيء |
| Health | لا شيء |
| Advertising ID | التطبيق مش بيستخدمه |

### Data safety

| السؤال | الإجابة |
|---|---|
| هل التطبيق بيجمع أو بيشارك بيانات؟ | **نعم** |
| مشفرة أثناء النقل؟ | نعم |
| إنشاء حساب؟ | لا يوجد حسابات |
| طريقة لطلب حذف البيانات؟ | لا (إجماليات يومية من غير معرّف؛ رقم الإشعارات بيتمسح بقفل «الأخبار الفورية» أو مسح التطبيق) |
| نوع البيانات | **App activity → App interactions**، و**Device or other IDs** (رقم الإشعارات: اختياري، للغرض App functionality، شوف `docs/DATA_SAFETY.md`) |
| Collected / Shared | مجموعة: نعم. متشاركة: لا |
| Processed ephemerally | لا |
| اختياري أم إلزامي | إلزامي (مفيش زر لإيقافه) |
| الغرض | Analytics |

- **الموقع:** بيتعالج على الجهاز ومش بيخرج منه، فمش «collected» ولا «shared».
- **IP:** الخادم ومزود الاستضافة بيشوفوه وقت الطلب ومش بنخزنه. لو فعّلت سجلات أو تحليلات على Cloudflare راجع الإجابة.

### الأذونات (لو Console سأل)

| الإذن | التبرير بالإنجليزي |
|---|---|
| `ACCESS_FINE_LOCATION` / `COARSE` | Optional. Read only in the foreground after the user taps "find my location", to compute prayer times and the qibla direction on the device. Never sent off the device. |
| `SCHEDULE_EXACT_ALARM` | Optional. Lets the adhan, prayer-time alerts, the spoken dhikr and reminders arrive on time. The first run explains it and opens the system page, where the user grants it; without it alarms are inexact. |
| `SYSTEM_ALERT_WINDOW` | Optional and off by default. Shows a short remembrance (dhikr) card for a few seconds during the day, only if the user turns the feature on and grants the permission. It does not read or capture anything on screen. |
| `POST_NOTIFICATIONS` | Reminders and prayer alerts the user turns on. |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Plays audio the user asked for: the adhan at the time of a prayer the user chose, Quran recitations the user started, and a short spoken dhikr or prayer time the user turned on. Each shows a notification. (التفاصيل تحت) |
| `WAKE_LOCK` | Keeps the phone awake while the adhan or a recitation is playing (also used by Firebase Cloud Messaging). |

مفيش `ACCESS_BACKGROUND_LOCATION` ولا `USE_EXACT_ALARM` ولا `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`: التطبيق بيفتح صفحة الإعدادات بتاعة النظام بس. (`ACCESS_NETWORK_STATE` و`com.google.android.c2dm.permission.RECEIVE` جايين من Firebase Cloud Messaging.)

### إعلان الخدمة الأمامية (Foreground service permissions) — جديد في 2.0.0

Google مش هتقبل الإصدار من غيره. الخطوات:

1. افتح Play Console، واختار التطبيق.
2. من القايمة: **Policy and programs ← App content** (محتوى التطبيق).
3. هتلاقي **Foreground service permissions**. دوس **Start** أو **Manage**.
4. عند **Media playback** (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`) علّم على الاختيار الخاص بتشغيل الصوت أو الوسائط في الخلفية.
5. في خانة الوصف الصق النص ده زي ما هو (إنجليزي):

```
The app uses a media playback foreground service for three things. The user can switch each of them off.
1) Adhan: the full call to prayer at the five prayers. It is on for a new install and the first run shows its switch; somebody who updates is asked first. It needs the user's city and the permission for notifications, and can be changed per prayer. At the prayer time an alarm starts the service, which plays the recording (about a minute or two) and shows a notification with a Stop button. It sounds as an alarm, also when the phone is on silent or vibrate unless the user turns that off in the app, and never during a call.
2) Quran recitation: the user taps play on a recitation. It keeps playing when the screen is off or the app is in the background, with a media notification to pause, skip or close it.
3) Spoken reminder: a short spoken dhikr through the day, every hour from 9 to 21 unless changed, and a spoken prayer time if chosen. An alarm starts the service, which speaks for a few seconds with a notification and ends by itself. The spoken dhikr is on for a new install, with its switch on the first-run screen, and off after an update until the user turns it on. It stays quiet when the phone is silent, on do not disturb or in a call.
The service stops when the sound ends or the user stops it.
```

6. لو سأل «إيه اللي يحصل لو الشغل اتأجل أو اتقطع» الصق:

```
If deferred, the adhan or the spoken reminder would not be heard at its time. If interrupted, the adhan, the reminder or the recitation the user is listening to would stop in the middle.
```

7. **الفيديو:** Google بتطلب لينك فيديو يوري الاستخدام. صوّر شاشة الموبايل (بالصوت) وارفعه على YouTube كـ **Unlisted** وحط اللينك:
   - افتح التطبيق، شغّل تلاوة، اخرج للشاشة الرئيسية، ونزّل شريط الإشعارات ووري أزرار التشغيل والإغلاق.
   - للأذان: اختار «أذان كامل» لصلاة، وسجّل وقت ميعادها الإشعار وهو شغال، ودوس «إيقاف».
   - للتشغيل من البداية: ثبّت التطبيق من جديد وسجّل صفحة «خلّي الأذان والذكر شغالين دايمًا» بالمفتاحين.
   - للذكر المنطوق: من إعدادات الإشعارات افتح «ذكر بصوت»، ودوس «جرّبه دلوقتي»، ووري الإشعار وهو بيتنطق.
8. دوس **Save**، وبعدين ابعت التغييرات للمراجعة مع الإصدار.


## 5. بناء ملف الرفع (AAB)

**من GitHub (الأسهل):** ادمج الكود في `main`، وبعدين **Actions ← Release ← Run workflow**، ونزّل `adhkari-release`. الأسرار المطلوبة في [RELEASE.md](RELEASE.md).

**على الجهاز:** Flutter **3.50.4** (أقدم منه مش هيشتغل) وملف `android/key.properties`:

```sh
flutter build appbundle --release --flavor prod --dart-define=SUPPORT_EMAIL=<البريد>
```

- من غير `--flavor prod` بتطلع نسخة التجربة، وما تترفعش أبدًا.
- كل رفع جديد محتاج رقم أكبر بعد `+` في `pubspec.yaml`. لو غيّرت اللي قبله غيّر `appVersion` كمان.

## 6. ترتيب الرفع

**الموقع مع الإصدار 2.0.0:** وانت بتبعت الإصدار للمراجعة انشر الموقع (`npm run deploy` من `site/web/`)، عشان سياسة الخصوصية المنشورة تبقى هي الجديدة. الموقع مكتوب فيه إن الجديد على أندرويد الأول. لما نسخة الآيفون توصلها المميزات دي، شيل الجملة دي من `site/`.

1. Internal testing: ارفع الـ AAB وجرّبه على موبايل حقيقي.
2. راجع Pre-launch report.
3. Closed testing (الـ12 مختبِر لمدة 14 يوم لو الحساب شخصي جديد).
4. اطلب Production access.
5. Production بإطلاق تدريجي (مثلًا 20% ثم 100%).

### تجربة على موبايل حقيقي قبل الرفع

- [ ] تذكير بيوصل والشاشة مقفولة، وبعد إعادة تشغيل الموبايل.
- [ ] تنبيه صلاة في ميعاده بعد السماح بـ«المنبهات والتذكيرات».
- [ ] «ذكر على الشاشة» بيظهر وبيختفي.
- [ ] تحديد المكان، والقبلة بالبوصلة.
- [ ] الويدجت فاتح وداكن.
- [ ] TalkBack في جلسة كاملة، وخط النظام على أكبر حجم.
- [ ] إرسال «وردي» لموبايل تاني بالرابط وبالـ QR.
- [ ] مفيش تعليق أو انهيار على Android 7 أو 8 وعلى Android 15 أو 16.

## 7. بعد النشر

1. `site/app.js`: حط رابط المتجر في `STORE_URL`. من ساعتها الموقع يبطل يوزّع نسخة التجربة، وزر «افتحه في أذكاري» يستهدف الحزمة النهائية.
2. `site/web/pages.mjs`: غيّر الكلام اللي بيقول إن التطبيق لسه مش على المتجر وإن النسخة تجريبية.
3. `node store/render_site.js`، وبعدها `npm run build && npm run deploy` من `site/web/`.
4. `lib/core/app_link.dart`: الصور المشاركة لسه بتشاور على صفحة GitHub. لو عايزها تشاور على `adhkariapp.pages.dev` غيّرها في الإصدار التالي.

## 8. Apple App Store

**التطبيق حاليًا أندرويد بس** (مفيش مجلد `ios/`)، فمش ممكن يترفع على App Store بالكود ده. المطلوب:

- جهاز Mac، واشتراك Apple Developer (99 دولار في السنة).
- إنشاء مشروع iOS وإعادة كتابة الأجزاء المكتوبة بـ Kotlin: المكان، البوصلة، المشاركة، الويدجت، استقبال الروابط، وشغل الخلفية.
- «ذكر على الشاشة» فوق التطبيقات مش مسموح على iOS، فيتشال.
- iOS بيسمح بـ64 إشعارًا مجدولًا بس، فخطة التذكيرات (مئات) لازم يتعاد تصميمها.
