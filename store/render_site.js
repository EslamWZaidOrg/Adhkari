// Makes the small files of the web page in site/: the icon, the fonts as they
// are with their license, the app pictures as small WebP files and the preview
// picture of the link. Usage: node store/render_site.js
// (needs Playwright with Chromium, and the pictures of screenshots_test.dart)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const assets = path.join(root, 'site/assets');
const data = (file, type) =>
  `data:${type};base64,${fs.readFileSync(path.join(root, file)).toString('base64')}`;

const fonts = [
  'IBMPlexSansArabic-Regular.ttf',
  'IBMPlexSansArabic-SemiBold.ttf',
  'OFL-ibmplexsansarabic.txt',
];
const shots = {
  home: '1_home',
  session: '2_session',
  library: '3_library',
  prayer: '4_prayer_times',
};

(async () => {
  fs.mkdirSync(assets, { recursive: true });
  for (const file of fonts) {
    fs.copyFileSync(path.join(root, 'assets/fonts', file), path.join(assets, file));
  }
  fs.copyFileSync(path.join(__dirname, 'icon.svg'), path.join(assets, 'icon.svg'));

  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 } });
  for (const [name, file] of Object.entries(shots)) {
    const webp = await page.evaluate(async (src) => {
      const image = new Image();
      image.src = src;
      await image.decode();
      const canvas = document.createElement('canvas');
      canvas.width = 540;
      canvas.height = Math.round((540 * image.height) / image.width);
      const context = canvas.getContext('2d');
      context.imageSmoothingQuality = 'high';
      context.drawImage(image, 0, 0, canvas.width, canvas.height);
      return canvas.toDataURL('image/webp', 0.82);
    }, data(`store/screenshots/${file}.png`, 'image/png'));
    fs.writeFileSync(path.join(assets, `${name}.webp`), Buffer.from(webp.split(',')[1], 'base64'));
  }

  const face = (weight, file) =>
    `@font-face{font-family:P;font-weight:${weight};src:url(${data(`assets/fonts/${file}`, 'font/ttf')})}`;
  const icon = fs.readFileSync(path.join(__dirname, 'icon.svg'), 'utf8');
  await page.setContent(`<style>
    ${face(400, fonts[0])}${face(600, fonts[1])}
    *{margin:0;padding:0}
    body{width:1200px;height:630px;overflow:hidden;direction:rtl;font-family:P;color:#1B222B;
      background:linear-gradient(#FFFDF8,#F7F3EB)}
    .frame{position:absolute;inset:24px;border:2px solid #B08436;border-radius:28px}
    .frame:after{content:"";position:absolute;inset:8px;border:1px solid #E2D9C8;border-radius:22px}
    .words{position:absolute;right:96px;top:0;bottom:0;width:640px;display:flex;
      flex-direction:column;justify-content:center;gap:18px}
    .words>svg{width:152px;height:152px;border-radius:34px;box-shadow:0 0 0 2px #C98F2B}
    h1{font-weight:600;font-size:92px;line-height:1.4;color:#7A5718}
    p{font-size:38px;line-height:1.7}
    small{font-size:30px;color:#575D66}
    img{position:absolute;left:104px;top:72px;width:340px;height:486px;object-fit:cover;
      object-position:top;border-radius:30px;
      border:1px solid #E2D9C8;box-shadow:0 18px 40px rgba(90,60,20,.16)}
  </style>
  <div class="frame"></div>
  <div class="words">${icon}<h1>تطبيق أذكاري</h1><p>مكان هادي لأذكارك</p>
    <small>من غير إعلانات، وشغّال من غير نت</small></div>
  <img src="${data('store/screenshots/1_home.png', 'image/png')}">`);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(root, 'site/preview.png') });
  await browser.close();
})();
