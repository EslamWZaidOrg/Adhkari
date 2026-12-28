# المصادر والتراخيص

## الخطوط

مأخوذة كما هي من `github.com/google/fonts` بتاريخ 2026-12-27 (commit `d50d12f162efc7bde4ce60f64b03949c56c9f317`). نص كل رخصة موجود جنب الخط في `assets/fonts/` ومرفق داخل التطبيق.

| الخط | الاستخدام | الرخصة |
|---|---|---|
| IBM Plex Sans Arabic | الواجهة | SIL OFL 1.1 |
| Amiri | الأذكار | SIL OFL 1.1 |
| Amiri Quran | الآيات | SIL OFL 1.1 |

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
| drift_dev و build_runner (تطوير فقط) | توليد كود قاعدة البيانات | MIT و BSD-3-Clause |
| desugar_jdk_libs (أندرويد) | مطلوبة لحزمة التذكيرات | GPL-2.0 with Classpath Exception |
| crypto (تطوير فقط) | بصمات المحتوى | BSD-3-Clause |
| flutter_lints (تطوير فقط) | قواعد فحص الكود | BSD-3-Clause |

## المحتوى الديني

الملفات الأصلية محفوظة في `content/raw/` كما نُزّلت، وبصماتها في `content/raw/sources.json`.

| المصدر | الإصدار | الرخصة أو الشروط | الاستخدام |
|---|---|---|---|
| [Morning-And-Evening-Adhkar-DB](https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB) | commit `39d422f` | MIT | مسودة أذكار الصباح والمساء. روابط الصوت لا تُستورد. |
| [Tanzil Project](https://tanzil.net) | Uthmani 1.1 | CC BY 3.0، بدون تعديل النص، مع ذكر المصدر ورابط tanzil.net | نص كل الآيات |
| [HadeethEnc.com](https://hadeethenc.com/ar) | v1.9.0 (2026-12-23) | النقل بلا تعديل، مع ذكر المصدر ورقم الإصدار، وبلا إعلانات غير لائقة | 28 حديثًا مشابهًا تظهر للمراجع فقط، ولا تدخل التطبيق |

نص حقوق Tanzil معروض كاملًا داخل التطبيق في شاشة المصادر، ونسخته في `assets/legal/tanzil.txt`.

## الأيقونة وصور المتجر

مرسومة لهذا المشروع في `store/icon.svg`، وتُولَّد ملفات PNG منها بـ `store/render.js`. أيقونات الواجهة من Material Icons (Apache-2.0) المرفقة مع Flutter.
