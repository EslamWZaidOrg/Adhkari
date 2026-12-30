# سيرفر المكتبة ولوحة التحكم

## ده إيه؟

برنامج صغير في فولدر `server/` بيشتغل على Cloudflare، وفيه ٣ حاجات:

- **لوحة تحكم** بتفتحها من الموبايل أو الكمبيوتر، تضيف منها صور ومقالات وتنشرها.
- **مكتبة** التطبيق بيقرا منها المنشور بس (`/v1/library`). من غير حسابات ولا تتبّع للناس.
- **تخزين**: البيانات في D1 والصور في R2.

أي حاجة فيها نص ديني مش بتتنشر غير لما تكتب **المصدر** و**اسم اللي راجع النص** وتعلّم «راجعت النص على مصدره». السيرفر نفسه بيرفض لو ناقص. اللوحة عمرها ما بتكتب أو بتصحّح نص ديني.

## تجربته على الكمبيوتر (من غير حساب)

محتاج Node 22.

```sh
cd server
npm install
npm run dev
```

افتح `http://localhost:8787`. كود الإعداد بيتطبع قدامك. البيانات اللي هتلاقيها تجريبية ومفيهاش أي نص ديني.

الاختبارات: `npm run typecheck` و`npm test` و`npm run e2e` (محتاج `npx playwright install chromium` أول مرة).

## قبل أي رفع (مرة واحدة)

1. اعمل حساب على <https://dash.cloudflare.com/sign-up> وأكّد الإيميل، وفعّل التحقق بخطوتين.
2. فعّل R2: من القايمة **Storage & databases ثم R2**، وكمّل خطوة الاشتراك. **بيطلب وسيلة دفع** حتى لو هتفضل في المجاني ([الخطوات الرسمية](https://developers.cloudflare.com/r2/get-started/)).
3. افتح **Workers & Pages** مرة واحدة واختار اسم الدومين الفرعي `workers.dev` لو طلبه.

قاعدة البيانات والـ bucket مش محتاج تعملهم بإيدك: `npm run deploy` بيعملهم لو مش موجودين، ويطبّق الـ migrations، ويرفع.

## الطريقة الأولى: من لوحة Cloudflare (الأسهل ليك)

1. **Workers & Pages ثم Create ثم Import a repository**، واربط GitHub واختار الريبو.
2. الإعدادات:
   - اسم المشروع: `adhkari-library` (لازم نفس الاسم).
   - **Root directory**: `server`
   - **Build command**: سيبه فاضي.
   - **Deploy command**: `npm run deploy`
3. **API token**: التوكن اللي Cloudflare بيعمله لوحده **مفيهوش صلاحية D1** ([صلاحياته](https://developers.cloudflare.com/workers/ci-cd/builds/configuration/#api-token))، فاعمل توكن بإيدك (الصلاحيات تحت) واختاره هنا.
4. Deploy. بعد ما يخلص هيظهر العنوان، زي `https://adhkari-library.<اسمك>.workers.dev`.
5. اختياري: في **Settings ثم Build ثم Build watch paths** اكتب `server/*` عشان تعديلات التطبيق ما ترفعش السيرفر.

بعد كده أي دمج في `main` فيه تعديل في السيرفر بيترفع لوحده.

## الطريقة التانية: من جلسة Claude

1. اعمل التوكن (تحت).
2. في إعدادات بيئة الجلسة: ضيف **network secret** للمضيف `api.cloudflare.com` (النوع Bearer) وقيمته التوكن. **ما تبعتش التوكن في الشات.**
3. ضيف متغيرين عاديين (مش أسرار): `CLOUDFLARE_ACCOUNT_ID` (رقم الحساب من صفحة Workers & Pages) و`CLOUDFLARE_API_TOKEN=placeholder` (البروكسي بيحط التوكن الحقيقي مكانه).
4. اطلب من Claude: `cd server && npm ci && npm run deploy`.

**تنبيه:** الطريقة دي ما اتجربتش. رفع ملفات اللوحة بيستخدم مفتاح مؤقت في نفس خانة التوكن، وممكن البروكسي يبدّله فيفشل الرفع. لو حصل كده استخدم الطريقة الأولى.

## التوكن وصلاحياته

من **My Profile ثم API Tokens ثم Create Token ثم Custom token**:

| النطاق | الصلاحية |
|---|---|
| Account | Workers Scripts: Edit |
| Account | D1: Edit |
| Account | Workers R2 Storage: Edit |
| Account | Account Settings: Read |
| User | User Details: Read |
| User | Memberships: Read |

حدد حسابك بس، وحط تاريخ انتهاء لو التوكن للجلسة، وامسحه لما تخلص. لو الرفع رفض بسبب صلاحية، الرسالة بتقول أنهي واحدة ناقصة. القايمة دي ما اتجربتش على حساب حقيقي.

## بعد أول رفع

1. **Workers & Pages ثم adhkari-library ثم Settings ثم Variables and Secrets ثم Add**: النوع **Secret**، الاسم `SETUP_TOKEN`، والقيمة كلام عشوائي طويل (١٦ حرف على الأقل، ويفضل من برنامج كلمات السر). Deploy.
2. افتح العنوان، اكتب الكود ده واسم مستخدم وكلمة سر (١٠ حروف على الأقل).
3. الكود بيموت بعد أول حساب. تقدر تمسح الـ Secret.
4. ابعت العنوان (من غير `/` في الآخر) للي بيبني التطبيق عشان يحطه في `LIBRARY_URL`.

## التكلفة وحدود المجاني

الأرقام من الوثائق الرسمية يوم 2026-12-30. راجعها لأنها بتتغير.

| الخدمة | المجاني | المصدر |
|---|---|---|
| Workers | ‏100,000 طلب في اليوم، و10 ms معالجة للطلب | [limits](https://developers.cloudflare.com/workers/platform/limits/) |
| ملفات اللوحة | مجانية من غير حد للطلبات | [static assets](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/) |
| D1 | ‏5 مليون صف قراءة و100 ألف كتابة في اليوم، و500 MB للقاعدة | [pricing](https://developers.cloudflare.com/d1/platform/pricing/)، [limits](https://developers.cloudflare.com/d1/platform/limits/) |
| Durable Objects (تشفير كلمة السر) | ‏100 ألف طلب في اليوم | [pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/) |
| R2 | ‏10 GB تخزين، مليون عملية كتابة و10 مليون قراءة في الشهر، والتحميل مجاني | [pricing](https://developers.cloudflare.com/r2/pricing/) |

- كل فتح للمكتبة في التطبيق وكل صورة بتتحمل = طلب من الـ 100,000. يعني لو الناس كترت ممكن المكتبة تقف لآخر اليوم (بتوقيت UTC). الحل وقتها خطة Workers المدفوعة.
- Workers وD1 في المجاني بيقفوا لما الحد يخلص، ومش بيحاسبوك. **R2 مختلف**: بعد المجاني بيتحاسب على وسيلة الدفع (التخزين ‏0.0185$ للـ GB في الشهر من 2027). السيرفر بيرفض رفع صور بعد 9 GB (`MAX_STORAGE_BYTES` في `wrangler.jsonc`)، وممكن تضيف تنبيه فواتير من **Notifications**.

## النسخ الاحتياطي

- من اللوحة: **المزيد ثم نزّل نسخة كاملة بالصور** (ملف ZIP فيه `data.json` والصور). اعملها كل شهر واحفظها عندك.
- الاسترجاع: **استرجاع من نسخة**. اللي موجود مش بيتغير إلا لو علّمت «استبدل». أي عنصر ديني بياناته اتغيرت عن المراجعة بيرجع مسودة.
- النسخة مفيهاش الحسابات ولا كلمات السر ولا السجل.
- D1 نفسه بيحتفظ بـ 7 أيام في المجاني ([Time Travel](https://developers.cloudflare.com/d1/reference/time-travel/))، للبيانات بس مش الصور.

## لو كلمة السر ضاعت

- لو فيه مدير تاني: يدخل، يشيل حسابك ويعمله من جديد.
- لو لأ: **Storage & databases ثم D1 ثم adhkari-library ثم Console**، ونفّذ:

```sql
DELETE FROM sessions;
DELETE FROM admins;
DELETE FROM attempts;
```

  بعدها غيّر `SETUP_TOKEN` **بقيمة جديدة** (القديمة مش هتشتغل)، وافتح اللوحة واعمل الحساب. المحتوى مش بيتمسح.

## ملاحظات أمان للي هيعدّل الكود

- كلمة السر: PBKDF2-SHA256، ‏6 جولات كل واحدة 100,000 (أقصى حد في Workers)، جوه Durable Object عشان المعالجة المجانية للـ Worker ‏10 ms بس.
- الجلسة 14 يوم في كوكي `HttpOnly Secure SameSite=Strict`، ومتخزنة كبصمة. أي تغيير محتاج نفس الـ Origin وهيدر `X-Adhkari`.
- المحاولات: 5 لنفس الاسم من نفس العنوان، 20 للاسم، 20 للعنوان، كل ربع ساعة. العناوين مش بتتخزن نصًا.
- الصور بتتفحص من البايتات نفسها. SVG والصور اللي فيها EXIF أو متحركة مرفوضة.
