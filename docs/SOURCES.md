# المصادر والتراخيص

## الخطوط

مأخوذة كما هي من `github.com/google/fonts` بتاريخ 2026-12-27 (commit `d50d12f162efc7bde4ce60f64b03949c56c9f317`). نص كل رخصة موجود جنب الخط في `assets/fonts/` ومرفق داخل التطبيق.

| الخط | الاستخدام | الرخصة |
|---|---|---|
| IBM Plex Sans Arabic | الواجهة | SIL OFL 1.1 |
| Amiri | الأذكار | SIL OFL 1.1 |
| Amiri Quran | الآيات | SIL OFL 1.1 |

## الأصوات

`adhkar_tone.wav` و`prayer_tone.wav` في `android/app/src/main/res/raw/`: نغمات جيبية مولّدة بكود اتكتب للمشروع، من غير أي تسجيل أو عيّنة من برّه.

### تسجيلات الأذان

| الملف في التطبيق | التسجيل الأصلي | الترخيص | sha256 للأصل |
|---|---|---|---|
| `adhan_aaqib` | [The Adhan - Muslim Call to Prayer - Aaqib Azeez.mp3](https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3) (86 ث) | CC0 1.0 | `0faa59e2028bbb2f60a670b53ec89ffcf628f3c195b43fb41d9bdbc99000c1b3` |

اللي رفعه على Wikimedia Commons (المستخدم Atcovi) هو اللي نشره برخصة CC0 وكتب اسم القارئ Aaqib Azeez. **لسه محتاجين نطلب تأكيد من القارئ نفسه.**

التعديل بـ ffmpeg: قناة واحدة، وتسوية العلو (`loudnorm=I=-16:TP=-1.5`)، وAAC بمعدل 64k (`.m4a`). ولإشعار الآيفون (حده ٣٠ ثانية) نسخة `.caf` (IMA4، 22050 هرتز) مقطوعة عند وقفة طبيعية (٢٧٫٥ ث) مع تلاشي ٠٫٦ ثانية.

**لسه محدش سمع التسجيل.** صاحب المشروع لازم يسمعه كامل قبل النشر. ومش معمول له تسمية «أذان فجر».

**لإضافة تسجيل:** سطر في `PrayerSound.recordings` في `lib/core/settings.dart`، وملف `adhan_<name>.m4a` في `android/app/src/main/res/raw/`. وللآيفون نفس الملف و`adhan_<name>.caf` (أقل من ٣٠ ث) في `ios/Runner/Sounds/` ومعاهم إضافتهم في مشروع Xcode. وصف هنا برخصته. `test/tool/adhan_files_test.dart` بيتأكد إن مفيش ملف ناقص.

## تلاوات القرآن (mp3quran.net)

صفحة الموقع <https://www.mp3quran.net/ar/privacy> بتقول إن أي زائر أو مطوّر يقدر يستخدم موادهم. اتسجّل يوم 2027-01-01.

| اللي بنستخدمه | منين | ملاحظات |
|---|---|---|
| قائمة القرّاء والقراءات (`content/raw/mp3quran/readings.json`) | `api/v3/reciters` (عربي وإنجليزي) و`api/v3/ayat_timing/reads` | حفص عن عاصم بس، والأسماء زي ما الموقع كاتبها. اتاخدت يوم 2027-01-01 وبيولّدها `tool/import_mp3quran.dart`. |
| توقيت الآيات | `api/v3/ayat_timing` | بيتطلب وقت التشغيل أو التنزيل، ومش جوه التطبيق. عيّنتين صغيرتين للاختبارات في `test/fixtures/mp3quran/`. |
| ملفات الصوت | `cdn.mp3quran.net` | بتتشغّل أو بتتنزّل لما المستخدم يطلب. مفيش صوت جوه التطبيق، ومابنعيدش استضافته. |

التطبيق بيذكر الموقع واسم القارئ وقت الاستماع.

## صور القرّاء

في `assets/reciters/` من Wikimedia Commons، كل واحدة برخصتها المذكورة على صفحتها. كلها متقصوصة ومتصغّرة (192×192 WebP)، والنسخ المقصوصة بنفس رخصة الأصل. البيانات دي نفسها في `assets/reciters/sources.json`، والتطبيق بيعرضها في «صور القراء» جوه المصادر. رقم الملف هو رقم القارئ (`reciter`) في `readings.json`.

| الملف | المصدر | صاحب الصورة | الرخصة | sha1 للأصل |
|---|---|---|---|---|
| `51.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Abdul_Basit_Abd_us-Samad_in_South_Africa_in_1966_(3)_(cropped).jpg) | Unknown | Public domain | `c3705942002a939d0f6428284026d61b312b9172` |
| `123.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Mishary_Rashid_Alafasy_portrait_blue_background.jpg) | Mishary Rashid Alafasy (copyright owner; photographer's permission obtained) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `dda900d22268abea23841470ba624366116c0d54` |
| `217.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Bandar_Baleela.jpg) | محبين يحيى الزعبي | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0) | `4d0d770eb87039e58495f457ef4b5e29d9ea27a6` |
| `92.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Yasser_Al-Dosari_(cropped).jpg) | MAL MALDIVE | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `6b48b9e0c04632e779cd47aaa2f98fa78f57bcd0` |
| `30.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Saad_al_Ghamdi.jpg) | الشيخ هيثم الدخين | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `622a5651fcff2a427b31e7b9a8486c792edcd735` |
| `62.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Abdullah_Al_Juhany_(Cropped).png) | الشيخ هيثم الدخين | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `fd6712e92516c3988aa083b063b7f2ad693fecc8` |
| `112.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Elminshwey.jpg) | Unknown | Public domain | `3dfef6c9ecc702b47e930ed58020de6f45e90d1e` |
| `102.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Maher_Al_Mueaqly.png) | وليد أيوب | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0) | `199fb84c817b6294a8207144533ceef17689622d` |
| `125.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Mostafa_Ismaeel.jpg) | Riad Shehata | Public domain | `bc8c036ae1d30e9cec3c24e8bdb8cbab9018f164` |
| `86.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg) | Ayman dhū alghiná | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `0c35aa8f804461532a2df74e1b99504c556c1e07` |
| `31.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Saud_Shuraim_doing_the_Khutbah.png) | Sobi2203 | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | `2fa4a4e3795bf6f2debf683e97f97aeea12f29b3` |
| `54.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:Abdul-Rahman_Al-Sudais_(Cropped,_2011).jpg) | Prime Minister's Office | [GODL-India](https://data.gov.in/sites/default/files/Gazette_Notification_OGDL.pdf) | `a7f6875f8e36919c24bc3a8f540f1baa356afc13` |
| `121.webp` | [صفحة الصورة](https://commons.wikimedia.org/wiki/File:President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_(cropped).jpg) | Unknown | Public domain | `9bd254069960fe9820ca7a6a058b12ae4a0261ea` |

الحصري (118) والعجمي (5) مالقيناش ليهم صورة حرة، فبيظهر أول حرف من اسمهم. الرخصة دي على الصورة نفسها، ومش معناها موافقة الشخص على استخدامها كإعلان.

## الأيقونات

[Phosphor Icons](https://phosphoricons.com): الحزمة `@phosphor-icons/web` الإصدار 2.1.2، رخصة MIT (نصها في `assets/fonts/MIT-phosphor.txt` ومرفق داخل التطبيق). مأخوذة من `https://registry.npmjs.org/@phosphor-icons/web/-/web-2.1.2.tgz` (sha256 `40e3096099ca818c047979cece6a3764944d5200c67b64092f7bcd8bcd1d2b08`). استُخدم ملفان كما هما: `src/regular/Phosphor.ttf` و`src/fill/Phosphor-Fill.ttf`. حزمة `phosphor_flutter` غير مستخدمة.

أيقونتا السبحة واليدين المرفوعتين مرسومتان بالكود لهذا المشروع في `lib/app/widgets/glyphs.dart`.

## الحزم

| الحزمة | الاستخدام | الرخصة |
|---|---|---|
| flutter_riverpod | إدارة الحالة | MIT |
| go_router | التنقل | BSD-3-Clause |
| material_ui | عناصر الواجهة | BSD-3-Clause |
| intl | النصوص والأرقام | BSD-3-Clause |
| drift و drift_flutter | قاعدة بيانات التقدم | MIT |
| flutter_local_notifications | التذكيرات | BSD-3-Clause |
| timezone | وقت التذكير | BSD-2-Clause |
| home_widget | الويدجت | BSD-3-Clause |
| adhan_dart | حساب مواقيت الصلاة | MIT |
| qr (Kevin Moore) | حساب مربعات كود QR للورد وللتحميل، على الجهاز | BSD-3-Clause |
| hijri | التاريخ الهجري (تقويم أم القرى) | BSD-2-Clause |
| drift_dev و build_runner (تطوير فقط) | توليد كود قاعدة البيانات | MIT و BSD-3-Clause |
| desugar_jdk_libs (أندرويد) | مطلوبة لحزمة التذكيرات | GPL-2.0 with Classpath Exception |
| androidx.core (أندرويد، `FileProvider`) | تسليم صورة المشاركة للتطبيقات. تأتي مع إضافات Flutter الموجودة | Apache-2.0 |
| crypto | بصمات المحتوى، وفحص صور المكتبة وأسماء ملفاتها المحفوظة | BSD-3-Clause |
| flutter_lints (تطوير فقط) | قواعد فحص الكود | BSD-3-Clause |

## المحتوى الديني

الملفات الأصلية محفوظة في `content/raw/` كما نُزّلت، وبصماتها في `content/raw/sources.json`.

| المصدر | الإصدار | الرخصة أو الشروط | الاستخدام |
|---|---|---|---|
| [Morning-And-Evening-Adhkar-DB](https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB) | commit `39d422f` | MIT | مسودة أذكار الصباح والمساء (`ar.json`) وترجمتها الإنجليزية (`en.json`). روابط الصوت لا تُستورد، ولا ترجمة معاني الآيات لأن الملف لا يذكر مترجمها. |
| [QuranEnc.com](https://quranenc.com) (التفسير الميسر) | V1.0.1 (2026-11-09)، نُزّل 2027-01-01 | إعادة النشر بلا تعديل، مع ذكر QuranEnc.com ورقم الإصدار، والتحديث مع الإصدارات الأحدث، وإبلاغهم بأي خطأ | `quranenc/arabic_moyassar.json`: رقم السورة والآية ونص التفسير كما هو، بـ `tool/extract_quranenc.dart`. نص الآيات عندهم لا يُؤخذ (النص من Tanzil). |
| [Tanzil Project](https://tanzil.net) | Uthmani 1.1 | CC BY 3.0، بدون تعديل النص، مع ذكر المصدر ورابط tanzil.net | نص كل الآيات. في «أدعية من القرآن» (`content/quran_duas.json`) يُعرض أحيانًا جزء متصل من الآية بحروفه، ويُعلَّم «جزء من الآية». بلا ترجمة. وفي تبويب «القرآن» النص كله آية آية، متعبّأ في `assets/content/quran.txt` ومعاه إشعار الحقوق (`tool/src/quran_bundle.dart`). |
| [Tanzil Project](https://tanzil.net/docs/quran_metadata) | `quran-data.xml` 1.0، اتنزّل 2027-01-01 من `https://tanzil.net/res/text/metadata/quran-data.xml` | CC BY 3.0 (مكتوبة في الملف) | أسماء السور بالحروف اللاتينية ومعناها ومكية/مدنية، وبدايات الأجزاء وأرباع الأحزاب وصفحات مصحف المدينة، ومواضع السجدات. |
| [HadeethEnc.com](https://hadeethenc.com/ar) | العربي v1.9.0 (2026-12-23)، الإنجليزي v1.25.0 (2026-05-10) | النقل بلا تعديل، مع ذكر المصدر ورقم الإصدار، وبلا إعلانات غير لائقة | `adhkar-ar.csv` و`adhkar-en.csv`: صفوف الأحاديث التي يُقتطع منها الأذكار و«الأحاديث القصيرة» داخل التطبيق (حسب `content/hadith_adhkar.json`). `ar-subset.csv`: أحاديث مشابهة لأذكار الصباح والمساء تظهر للمراجع فقط. |

**صفحة كل صلاة:** `content/prayer_guide.json` فيه أرقام بس (آية، أو رقم حديث)، و`tool/src/prayer_guide.dart` بينقل النص كما هو من Tanzil وQuranEnc وHadeethEnc 1.9.0 وقت البناء (`tool/bundle_content.dart`): نص الحديث ودرجته وتخريجه و«الشرح» كاملين. درجة صحيح أو حسن بس. السطر المختصر (زي عدد الركعات) مقطوع بنصه من الحديث أو شرحه أو فوائده، بأول كلمة وآخر كلمة، ومش متألّف. عناوين خطوات صفة الصلاة عناوين واجهة، وترتيبها اختيارنا ومحتاج مراجعة. كله لسه مستني مراجعة. اللي مالوش مصدر (عدد ركعات فرض الفجر والعصر والعشاء صريحًا، وفضل خاص للظهر والمغرب) ما بيتعرضش.

نص حقوق Tanzil معروض كاملًا داخل التطبيق في شاشة المصادر، ونسخته في `assets/legal/tanzil.txt`.

## المدن

`assets/cities.tsv` (7295 مدينة) مُولَّد بـ `tool/build_cities.dart` من [Natural Earth](https://www.naturalearthdata.com) 5.1، ملكية عامة، بتاريخ 2026-12-28. الملفات الأصلية كبيرة فلم تُحفظ هنا:

| الملف | sha256 |
|---|---|
| `naturalearth.s3.amazonaws.com/10m_cultural/ne_10m_populated_places.zip` | `cd149186f03d2603e0410da399b980a4357d0ac32d3a2305a49ed3dffcc41d7b` |
| `naturalearth.s3.amazonaws.com/50m_cultural/ne_50m_admin_0_countries.zip` | `5fed433373581fa648920435f937d95f2d3c0200e067409c6478dcdf1b853139` |

السكربت يصلح أسماء عربية قليلة خاطئة في المصدر، ويعرض القدس من غير اسم دولة.

## الأيقونة وصور المتجر

مرسومة بالكود لهذا المشروع، من غير أي ملفات صور منزّلة:

- الأيقونة في `store/icon.svg`: كتاب مفتوح فوقه خمسة أشعة. صاحب المشروع ولّد الصورة الأصلية بأداة ذكاء اصطناعي واختارها، وبعدها اترسمت من جديد كمسارات بالكود. اسم الأداة وشروط استخدام صورها تجاريًا: **لسه محتاج تأكيد من صاحب المشروع** قبل النشر على المتجر. نفس المسارات في `android/app/src/main/res/drawable/` (الأيقونة وشاشة التشغيل والإشعارات) وفي `lib/app/widgets/app_icon_badge.dart`.
- `store/render.js` يولّد من الأيقونة ملفات PNG وصورة المتجر `store/feature-graphic.png`. شبكة النجوم في خلفيتها مرسومة داخل السكربت، وخطها IBM Plex Sans Arabic المذكور فوق.

أيقونات الواجهة من Material Icons (Apache-2.0) المرفقة مع Flutter.

## صفحة التطبيق (`site/`)

مرسومة بالكود لهذا المشروع. فيها نسخ من `store/icon.svg` ومن خطي IBM Plex Sans Arabic (Regular وSemiBold) كما هما مع رخصتهما (SIL OFL 1.1)، وصور صغيرة من `store/screenshots/`، ونسخة من `assets/images/tilawa.webp` (كارت برنامج التلاوة). يولّدها `store/render_site.js` ومعها صورة المعاينة `site/preview-book.png`. رسومات الأيقونات جوه `site/index.html` هي أشكال من Phosphor (MIT، الإصدار 2.1.2 المذكور فوق). لا شعارات ولا طلبات خارجية.

## الموقع (`site/web/`)

| المصدر | الاستخدام | الرخصة |
|---|---|---|
| [adhan](https://github.com/batoulapps/adhan-js) 4.4.6 | حساب المواقيت | MIT |
| esbuild 0.28.2 (بناء فقط) | تجميع ملف الـ Worker | MIT |
| `@phosphor-icons/core` 2.1.1 | أيقونتا الشمس والقمر | MIT |

خطا IBM Plex Sans Arabic في `static/` هما نفس ملفات `site/assets/` مضغوطين woff2 من غير تغيير في الحروف (SIL OFL 1.1). أماكن المدن في `places.json` من `assets/cities.tsv`، والصور من `store/`.

## كارت برنامج التلاوة

`assets/images/tilawa.webp`: لقطة من أعلى الشاشة الرئيسية لموقع <https://quran-tilawa-xi.vercel.app/>، وهو موقع صاحب المشروع وبطلبه، متاخدة يوم 2026-12-29 بعد إخفاء زرار «علّمني». مفيش فيها آيات. التطبيق بيفتح الموقع في المتصفح بس، ومش بيحمّل منه حاجة.

## سيرفر المكتبة (`server/`)

مفيش أي حزمة بتتشحن للمستخدم: الـ Worker واللوحة مكتوبين من غير مكتبات. الحزم دي للتطوير والاختبار والرفع بس، ونسخها مثبتة في `server/package-lock.json` (فيه حزم غير مباشرة منها برخص MPL-2.0 وLGPL-3.0 لأدوات التشغيل المحلي، ومش بتتوزع).

| الحزمة | الإصدار | الرخصة |
|---|---|---|
| wrangler | 4.177.0 | MIT أو Apache-2.0 |
| @cloudflare/vitest-plugin | 1.13.2 | MIT |
| @cloudflare/workers-types | 5.20261227.1 | MIT أو Apache-2.0 |
| vitest و@vitest/runner و@vitest/snapshot | 4.1.12 | MIT |
| typescript | 6.0.3 | Apache-2.0 |
| @playwright/test | 1.63.0 | Apache-2.0 |

ملفات `server/public/assets/`: نسخ كما هي من خطي IBM Plex Sans Arabic وAmiri (SIL OFL 1.1، ونص الرخصتين جنبهم)، و`icon.svg` من `site/assets/`، و`icons.svg` فيه أشكال من Phosphor 2.1.2 (MIT، ونص الرخصة جنبه).

## شارات المتجرين في الموقع

| الملف | المصدر | شروط الاستخدام |
|---|---|---|
| `site/assets/google-play-ar.png` | https://play.google.com/intl/en_us/badges/ | علامة تجارية لـ Google، تُستخدم كما هي حسب قواعد شارة Google Play |
| `site/assets/app-store-ar.svg` | https://tools.applemediaservices.com | علامة تجارية لـ Apple، تُستخدم كما هي حسب إرشادات App Store Marketing |

نُزّلا في 2027-01-01 من غير أي تعديل.
