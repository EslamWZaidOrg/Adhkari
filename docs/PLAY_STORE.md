# دليل رفع «أذكاري» على Google Play

آخر تحديث: 31 ديسمبر 2026. الإصدار: **1.10.1 (16)**. الحزمة: `app.adhkari.android`.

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

**الوصف القصير** (73 من 80)

```
أذكار الصباح والمساء والمناسبات. تُقرأ بلا إنترنت، بلا إعلانات ولا تتبّع.
```

**الوصف الكامل**

```
أذكاري تطبيق هادئ لقراءة الأذكار: الصباح والمساء والنوم والاستيقاظ وبعد الصلاة، وأبواب للمناسبات. افتحه واضغط "ابدأ"، ويعرض لك ورد الوقت الحالي مباشرة. واجهته فاتحة هادئة، ولك أن تختار الداكنة أو تتبع إعدادات هاتفك.

القراءة
• خط كبير وواضح تختار حجمه بنفسك.
• مساحة عدّ كبيرة تصلها بإبهامك، مع تراجع وتخطٍّ.
• مكانك يُحفظ مع كل عدّة، حتى لو أُغلق التطبيق فجأة.
• بطاقة توثيق مع كل ذكر تعرض مصدره.
• مشاركة الذكر أو نسخه.

على راحتك
• تذكيرات اختيارية، ولا يصلك تذكير بورد أتممته.
• تقويم شهري بسيط لأيام قراءتك وما أتممته من أوراد.
• وضع للحفظ يخفي الكلمات تدريجيًا، مع مواعيد مراجعة متباعدة.
• سبحة بهدف تحدده أنت، مع اختيارات جاهزة من الأذكار وسجل لما سبّحت.
• مواقيت الصلاة واتجاه القبلة لمدينتك أو لمكانك، محسوبة على جهازك، وتذكيرات تتبعها لو أردت.
• التاريخ الهجري، ويمكنك تعديله يومًا أو يومين.
• بحث ومفضلة، وويدجت للشاشة الرئيسية.
• واجهة بالعربية أو الإنجليزية.
• وضع لكبار السن بخط وأزرار أكبر، ودعم لقارئ الشاشة.

المشاركة والأهل
• صور جاهزة للأذكار تشاركها بضغطتين.
• "وردي": اجمع وردك الخاص، وأرسله لأهلك برابط أو رمز QR.
• مكتبة إضافية تحتاج إلى الإنترنت.
• اختياريًا: ذكر قصير يظهر على الشاشة خلال اليوم. يحتاج إلى إذن "الظهور فوق التطبيقات"، وهو مغلق حتى تشغّله بنفسك، وتغلقه متى شئت.

خصوصيتك
• لا إعلانات ولا حساب ولا تتبّع.
• الأذكار والصلاة والقبلة تعمل بلا إنترنت. يُستخدم الإنترنت للمكتبة، ولعدّ مجهول (التثبيت، وفتح التطبيق، والمشاركات) بلا اسم ولا معرّف لجهازك.
• إشعارات الأخبار الفورية لا تصل إلا إذا وافقت عليها، عن طريق خدمة الرسائل من Google، ويمكنك إيقافها.
• بياناتك تبقى على جهازك.
• تحديد المكان اختياري، ويبقى على جهازك، ولا يُرسل لأحد.

نص الآيات من مشروع تنزيل (tanzil.net).
أحاديث الأبواب من موسوعة الأحاديث النبوية (HadeethEnc.com).
```

### English (en-US)

**Name** (23 of 30)

```
Adhkari
```

**Short description** (78 of 80)

```
Morning, evening, sleep and occasion adhkar. Read offline. No ads or tracking.
```

**Full description**

```
Adhkari is a calm app for reading adhkar: morning, evening, sleep, waking up and after prayer, with chapters for occasions. Open it, tap Start, and the wird for the current time is ready. The look is light and quiet, with a dark theme or the theme of your phone if you prefer. The app is in Arabic and English, and the adhkar are in Arabic.

Reading
• Large, clear text in the size you choose.
• A big counting area within reach of your thumb, with undo and skip.
• Your place is saved with every count, even if the app is closed suddenly.
• A documentation card with the source of each dhikr.
• Share or copy a dhikr.

At your own pace
• Optional reminders, and none for a wird you already finished.
• A simple monthly calendar of the days you read and the sets you finished.
• A memorization mode that hides words step by step, with spaced reviews.
• A tasbih counter with a target you set, presets from the adhkar and a log.
• Prayer times and the qibla for your city or your location, worked out on your device, and reminders that can follow them.
• The Hijri date, which you can adjust by a day or two.
• Search, favorites and a home screen widget.
• A senior mode with larger text and buttons, and screen reader support.

Sharing and family
• Ready pictures of adhkar, shared in two taps.
• Build your own wird and send it to your family by a link or a QR code.
• An extra library that needs the internet.
• Optional: a short dhikr that appears on the screen during the day. It needs the "display over other apps" permission, is off until you turn it on, and you can turn it off at any time.

Your privacy
• No ads, no account, no tracking.
• Adhkar, prayer times and the qibla work without the internet. It is used for the library, and for anonymous counts (installs, opens and shares) with no name and no device identifier.
• Instant notifications of news come only if you say yes to them, through Google's messaging service, and you can switch them off.
• Your data stays on your device.
• Location is optional, stays on your device and is not sent to anyone.

Quran text from the Tanzil Project (tanzil.net).
Hadiths of the chapters from HadeethEnc.com.
```

### ملاحظات الإصدار (Release notes)

```
<ar>
الإصدار الأول على Google Play.
</ar>
<en-US>
First release on Google Play.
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
| Content ratings (IARC) | الفئة: All Other App Types. كل أسئلة العنف والجنس واللغة والمخدرات والقمار: لا. تواصل بين المستخدمين داخل التطبيق: لا. مشاركة الموقع مع آخرين: لا. مشتريات: لا. محتوى من الإنترنت: **نعم** (المكتبة) |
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
| `SCHEDULE_EXACT_ALARM` | Optional. Lets prayer-time alerts and reminders chosen by the user arrive on time. The user grants it in system settings; without it alarms are inexact. |
| `SYSTEM_ALERT_WINDOW` | Optional and off by default. Shows a short remembrance (dhikr) card for a few seconds during the day, only if the user turns the feature on and grants the permission. It does not read or capture anything on screen. |
| `POST_NOTIFICATIONS` | Reminders and prayer alerts the user turns on. |

مفيش `ACCESS_BACKGROUND_LOCATION` ولا `USE_EXACT_ALARM` ولا foreground service. (`ACCESS_NETWORK_STATE` و`WAKE_LOCK` جايين من Firebase Cloud Messaging.)

## 5. بناء ملف الرفع (AAB)

**من GitHub (الأسهل):** ادمج الكود في `main`، وبعدين **Actions ← Release ← Run workflow**، ونزّل `adhkari-release`. الأسرار المطلوبة في [RELEASE.md](RELEASE.md).

**على الجهاز:** Flutter **3.50.4** (أقدم منه مش هيشتغل) وملف `android/key.properties`:

```sh
flutter build appbundle --release --flavor prod --dart-define=SUPPORT_EMAIL=<البريد>
```

- من غير `--flavor prod` بتطلع نسخة التجربة، وما تترفعش أبدًا.
- كل رفع جديد محتاج رقم أكبر بعد `+` في `pubspec.yaml`. لو غيّرت اللي قبله غيّر `appVersion` كمان.

## 6. ترتيب الرفع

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
