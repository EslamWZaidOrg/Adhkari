# النشر خطوة بخطوة

## قبل أي حاجة

بناء نسخة المتجر **بيفشل عن قصد** لحد ما الحاجات دي تخلص:

- [ ] مراجع مؤهل يملى ملف المراجعة ويعتمد الأذكار. الخطوات في [REVIEW.md](REVIEW.md).
- [ ] مفتاح الرفع والأسرار متضافين (تحت).
- [ ] بريد الدعم لزر "بلّغ عن خطأ". البريد ده هيبان لأي حد يستخدم الزر، فالأحسن يكون بريد مخصص للتطبيق.

## 1. اعمل مفتاح الرفع (مرة واحدة)

على جهازك، ولازم يكون عليه Java:

```sh
keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

- هيسألك عن كلمة سر. اختار كلمة قوية واحفظها في مدير كلمات سر.
- احفظ نسخة من `upload.jks` في مكان آمن برّه المستودع.
- ما تبعتش الملف ولا كلمة السر لأي حد، ولا في الشات.

## 2. حوّل المفتاح لنص

| النظام | الأمر |
|---|---|
| Linux | `base64 -w 0 upload.jks > upload.txt` |
| macOS | `base64 -i upload.jks -o upload.txt` |
| Windows (PowerShell) | `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\upload.jks")) \| Set-Content upload.txt` |

امسح `upload.txt` بعد الخطوة الجاية.

## 3. ضيف الأسرار في GitHub

من صفحة المستودع: **Settings ← Secrets and variables ← Actions ← New repository secret**

| الاسم | القيمة |
|---|---|
| `UPLOAD_KEYSTORE_BASE64` | محتوى `upload.txt` |
| `UPLOAD_KEYSTORE_PASSWORD` | كلمة سر المفتاح |
| `UPLOAD_KEY_ALIAS` | `upload` |
| `UPLOAD_KEY_PASSWORD` | نفس كلمة السر، إلا لو اخترت غيرها |
| `SUPPORT_EMAIL` | بريد الدعم |

## 4. ابنِ النسخة

1. ارفع رقم الإصدار في `pubspec.yaml`. الرقم بعد `+` لازم يزيد مع كل رفع للمتجر. لو غيّرت الجزء اللي قبله، غيّر `appVersion` في `lib/core/app_info.dart` كمان.
2. **Actions ← Release ← Run workflow**. الزر بيظهر بعد دمج الملف في `main`.
3. نزّل `adhkari-release`. جواه ملف AAB للمتجر، وملف APK تجرّبه على موبايلك الأول.

## 5. Google Play

1. اعمل تطبيق جديد: اللغة الافتراضية العربية، تطبيق مجاني.
2. وافق على **Play App Signing**. كده لو مفتاح الرفع ضاع، Google تقدر تبدّله.
3. الصور والنصوص من `store/`:
   - `icon-512.png` و`feature-graphic.png`
   - `listing/ar.md` و`listing/en.md`
   - `screenshots/`. اللقطات الحالية من نسخة التجربة وعليها "لم يُراجع"، فلازم تتاخد من جديد بعد اعتماد المحتوى.
4. سياسة الخصوصية: حط رابط `assets/legal/privacy_ar.txt` على GitHub بعد الدمج في `main`.
5. **Data safety:** الإجابات في [DATA_SAFETY.md](DATA_SAFETY.md).
6. ارفع الـ AAB على **Internal testing** الأول. حسابات المطورين الشخصية الجديدة ممكن Google تطلب منها فترة اختبار مغلق قبل النشر العام، والشروط الحالية بتظهرلك في Play Console.

## جرّب بنفسك قبل النشر

حاجات محتاجة موبايل حقيقي:

- [ ] التذكير بيوصل والشاشة مقفولة، وبعد إعادة تشغيل الموبايل.
- [ ] "فكّرني بعد نص ساعة".
- [ ] الويدجت على الشاشة الرئيسية، فاتح وداكن.
- [ ] TalkBack في جلسة كاملة.
- [ ] العد بأزرار الصوت، والاهتزاز.
- [ ] حفظ نسخة احتياطية وإرجاعها.
