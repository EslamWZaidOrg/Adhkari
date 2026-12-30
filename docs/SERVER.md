# سيرفر المكتبة ولوحة التحكم

## ده إيه؟

برنامج صغير في فولدر `server/` بيشتغل على Cloudflare، وفيه ٣ حاجات:

- **لوحة تحكم** بتفتحها من الموبايل أو الكمبيوتر، تضيف منها صور ومقالات وتنشرها.
- **مكتبة** التطبيق بيقرا منها المنشور بس (`/v1/library`). من غير حسابات ولا تتبّع للناس.
- **تخزين**: البيانات في D1 والصور في Workers KV. **كله مجاني ومن غير أي بطاقة دفع.**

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

## الرفع من الموبايل أو المتصفح (الطريقة الأساسية)

مش محتاج تكتب كود ولا تعمل أي مفتاح. محتاج إيميل وحساب GitHub.

1. **اعمل حساب Cloudflare**: افتح <https://dash.cloudflare.com/sign-up>، اكتب الإيميل وكلمة سر، ودوس **Sign up** (اشترك)، وأكّد الإيميل من الرسالة. لو سألك عن خطة اختار **Free** (المجانية). مفيش بطاقة.
2. **افتح لينك الرفع** (Claude هيبعتهولك جاهز)، وشكله:
   `https://deploy.workers.cloudflare.com/?url=https://github.com/<اسم-حسابك>/Adhkari/tree/main/server`
3. دوس **Connect GitHub** (اربط GitHub) ووافق، لو طلب.
4. في الصفحة اللي هتظهر سيب كل حاجة زي ما هي (ما تغيرش الأسماء)، ودوس **Create and deploy** (أنشئ وارفع). استنى كام دقيقة.
5. **كود الإعداد**: بعد ما يخلص، افتح سجل الرفع: **Workers & Pages** ثم **adhkari-library** ثم **Deployments** ثم آخر build ثم **View logs** (أو **Build log**). دوّر في آخره على سطر `SETUP CODE` وانسخ الكود. **ما تبعتوش لحد ولا في أي شات.**
6. **افتح اللوحة**: العنوان مكتوب في صفحة المشروع (زرار **Visit**)، وشكله `https://adhkari-library.<اسمك>.workers.dev`. الزق الكود، واختار اسم مستخدم وكلمة سر (١٠ حروف على الأقل)، ودوس **إنشاء الحساب**. الكود بيموت بعدها.
7. ابعت لـ Claude **العنوان بس** (من غير `/` في الآخر) عشان يحطه في التطبيق (`LIBRARY_URL`).

أسماء الأزرار من وثائق Cloudflare وممكن تتغير شوية، والطريقة دي ما اتجربتش على حساب حقيقي.

**لو مفيش سطر `SETUP CODE`**: اعمل الكود بنفسك. خلي مدير كلمات السر في موبايلك يقترح كلمة طويلة (١٦ حرف على الأقل). بعدين **Workers & Pages** ثم **adhkari-library** ثم **Settings** ثم **Variables and Secrets** ثم **Add**: النوع **Secret**، الاسم `SETUP_TOKEN`، الزق الكلمة في **Value**، ودوس **Deploy**. الكود بيتكتب هناك بس، مش في شات ولا في الكود.

### تحديث السيرفر بعدين

زرار الرفع بيعمل **نسخة** من فولدر السيرفر في GitHub بتاعك، فتعديلات المشروع الأصلي مش بتوصلها لوحدها. عشان توصل لوحدها استخدم الطريقة التانية (مرة واحدة). المحتوى مش بيضيع طول ما أسماء القاعدة والتخزين ما اتغيرتش.

## طريقة تانية: ربط المشروع الأصلي (تحديث تلقائي)

1. **My Profile** ثم **API Tokens** ثم **Create Token** ثم **Custom token**، بالصلاحيات اللي تحت. ده لازم لأن التوكن التلقائي [مفيهوش صلاحية D1](https://developers.cloudflare.com/workers/ci-cd/builds/configuration/#api-token).
2. **Workers & Pages** ثم **Create** ثم **Import a repository**، واختار الريبو. اسم المشروع `adhkari-library`، و**Root directory**: `server`، و**Build command** فاضي، و**Deploy command**: `npm run deploy`، و**API token**: اللي عملته. (لو المشروع موجود من الطريقة الأولى: **Settings** ثم **Build**، افصل النسخة واربط الأصلي بنفس القيم.)
3. اختياري: **Build watch paths** = `server/*`.

بعدها أي دمج في `main` فيه تعديل في السيرفر بيترفع لوحده. كود الإعداد بيظهر في سجل الرفع زي فوق.

## طريقة تالتة: من جلسة Claude (اللي اترفع بيها أول مرة)

محتاجة **network secret** للمضيف `api.cloudflare.com` في إعدادات بيئة الجلسة (النوع Bearer) وقيمته التوكن (**ما تبعتوش في الشات**). بعدين:

```sh
cd server && npm ci
CLOUDFLARE_API_TOKEN=placeholder CLOUDFLARE_ACCOUNT_ID=<رقم الحساب> EMBED_DASHBOARD=1 npm run deploy
```

`EMBED_DASHBOARD=1` بيحط ملفات اللوحة جوه السيرفر نفسه (`scripts/embed.mjs`)، لأن رفعها لوحدها بيستخدم مفتاح مؤقت في نفس خانة التوكن والبروكسي بيبدّله. بالطريقة دي كود الإعداد **مش بيتعمل ولا بيتطبع**، فضيفه بإيدك زي «لو مفيش سطر `SETUP CODE`».

العنوان الحالي: <https://adhkari-library.adhkari-app.workers.dev>

## صلاحيات التوكن (للطريقة التانية والتالتة بس)

| النطاق | الصلاحية |
|---|---|
| Account | Workers Scripts: Edit |
| Account | D1: Edit |
| Account | Workers KV Storage: Edit |
| Account | Account Settings: Read |
| User | User Details: Read |
| User | Memberships: Read |

قالب **Edit Cloudflare Workers** ومعاه **D1: Edit** اتجرّب وكفّى. لو الرفع رفض بسبب صلاحية، الرسالة بتقول أنهي واحدة ناقصة.

## التكلفة وحدود المجاني

**صفر جنيه ومن غير بطاقة.** لما أي حد يخلص، الخدمة بتقف مؤقتًا ومفيش فاتورة. الأرقام من الوثائق الرسمية يوم 2026-12-30، وراجعها لأنها بتتغير.

| الخدمة | المجاني | المصدر |
|---|---|---|
| Workers | ‏100,000 طلب في اليوم، و10 ms معالجة للطلب | [limits](https://developers.cloudflare.com/workers/platform/limits/) |
| ملفات اللوحة | مجانية من غير حد للطلبات | [static assets](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/) |
| Workers KV (الصور) | ‏1 GB تخزين، 100,000 قراءة و1,000 كتابة و1,000 مسح في اليوم، والملف لحد 25 MB | [limits](https://developers.cloudflare.com/kv/platform/limits/)، [pricing](https://developers.cloudflare.com/kv/platform/pricing/) |
| D1 | ‏5 مليون صف قراءة و100 ألف كتابة في اليوم، و500 MB للقاعدة | [pricing](https://developers.cloudflare.com/d1/platform/pricing/)، [limits](https://developers.cloudflare.com/d1/platform/limits/) |
| Durable Objects (تشفير كلمة السر) | ‏100,000 طلب في اليوم | [pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/) |

- **المساحة**: السيرفر بيوقف الرفع عند حوالي 950 MB ويقولك. اللوحة بتصغّر الصورة لحوالي 400 KB والمصغرة 60 KB، يعني حوالي ألفين صورة.
- **الرفع**: كل صورة ملفين، يعني حوالي 500 صورة في اليوم.
- **الناس**: كل فتح للمكتبة وكل صورة بتتحمل = طلب من الـ 100,000 في اليوم (بتوقيت UTC). لو خلصوا المكتبة بتقف لآخر اليوم. التطبيق بيحتفظ بالصور اللي نزلها.
- ذاكرة Cloudflare المؤقتة (Cache API) اللي بتوفر القراءات [مش بتشتغل على عنوان `workers.dev`](https://developers.cloudflare.com/workers/runtime-apis/cache/)، بتشتغل لو ربطت دومين خاص.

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

  بعدها امسح `SETUP_TOKEN` من **Variables and Secrets** وأعد الرفع (**Retry build**) فيطلع كود جديد في السجل، أو اكتب هناك قيمة **جديدة** بنفسك (القديمة مش هتشتغل). وافتح اللوحة واعمل الحساب. المحتوى مش بيتمسح.

## ملاحظات للي هيعدّل الكود

- كلمة السر: PBKDF2-SHA256، ‏6 جولات كل واحدة 100,000 (أقصى حد في Workers)، جوه Durable Object عشان المعالجة المجانية للـ Worker ‏10 ms بس.
- الجلسة 14 يوم في كوكي `HttpOnly Secure SameSite=Strict`، ومتخزنة كبصمة. أي تغيير محتاج نفس الـ Origin وهيدر `X-Adhkari`.
- المحاولات: 5 لنفس الاسم من نفس العنوان، 20 للاسم، 20 للعنوان، كل ربع ساعة. العناوين مش بتتخزن نصًا.
- الصور بتتفحص من البايتات نفسها. SVG والصور اللي فيها EXIF أو متحركة مرفوضة.
- الصور ورا واجهة `MediaStore` (`src/media_store.ts`). KV هو الأساسي، وتخزين R2 اختياري بسطر في `wrangler.jsonc` (محتاج بطاقة).
- البصمة (SHA-256) بتتفحص في السيرفر، وللملفات الكبيرة جوه الـ Durable Object.
