# موقع أذكاري

الموقع اللي على <https://adhkariapp.pages.dev>: صفحة التطبيق (من `site/index.html` نفسها)، ونسختها الإنجليزي، ومواقيت الصلاة لـ27 محافظة، والقبلة، والتاريخ الهجري، والسبحة، وصفحات المميزات. Worker واحد على Cloudflare Pages بيكتب الصفحات، فالمواقيت بتتغير لوحدها كل يوم.

```bash
npm install
npm test          # المواقيت قدام test/core/egypt_reference.dart
npm run build
npm run serve     # http://localhost:8788
npm run check     # كل الصفحات واللينكات والبيانات (أو: node check.mjs https://adhkariapp.pages.dev)
npm run deploy    # محتاج CLOUDFLARE_API_TOKEN و CLOUDFLARE_ACCOUNT_ID
npm run ping      # يبلّغ Bing وغيره بالصفحات (IndexNow)
```

- الدومين وأكواد Google وBing في `config.json`. لما الدومين يتغير، غيّر `origin` وارفع.
- رقم إصدار التطبيق بيتقري لوحده من النسخة المنشورة على GitHub Pages.
- مفيش نص ديني في الموقع لحد ما المراجعة البشرية تخلص. `check.mjs` بينبّه لو لقى نص مشكّل.
- مفيش تقييمات ولا أرقام تنزيل في البيانات، لأن مفيش.

المصادر: أيقونتا الشمس والقمر من Phosphor (رخصة MIT)، و`adhan` 4.4.6 (رخصة MIT)، وخط IBM Plex Sans Arabic مضغوط woff2 من غير تغيير (OFL 1.1).
