// Makes the small files of the web page in site/: the icon, the fonts as they
// are with their license, the picture of the recitation site, the app pictures
// as small WebP files and the preview picture of the link. It also copies the
// version of pubspec.yaml into site/app.js. Usage: node store/render_site.js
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
  fs.copyFileSync(path.join(root, 'assets/images/tilawa.webp'), path.join(assets, 'tilawa.webp'));

  const [, version] = /^version: *([0-9.]+)/m.exec(fs.readFileSync(path.join(root, 'pubspec.yaml'), 'utf8'));
  const script = path.join(root, 'site/app.js');
  fs.writeFileSync(script, fs.readFileSync(script, 'utf8')
    .replace(/^const VERSION = '[^']*';/m, `const VERSION = '${version}';`));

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
  // WhatsApp shows the preview small, and often only the square in its middle
  // (x 285 to 915): everything that must be read is inside it, and large.
  // Rays behind the mark, spreading upwards and to the sides as its own do.
  const point = (angle) => `${600 + 900 * Math.cos(angle)} ${230 - 900 * Math.sin(angle)}`;
  const rays = Array.from({ length: 13 }, (_, i) => {
    const angle = (i * Math.PI) / 12;
    return `<path d="M600 230L${point(angle - 0.022)}L${point(angle + 0.022)}Z"/>`;
  }).join('');
  await page.setContent(`<style>
    ${face(400, fonts[0])}${face(600, fonts[1])}
    *{margin:0;padding:0}
    body{width:1200px;height:630px;overflow:hidden;direction:rtl;font-family:P;text-align:center;
      background:radial-gradient(ellipse 620px 430px at 600px 205px,#1C3054,#0D1626)}
    .rays{position:absolute;left:0;top:0;fill:url(#fade)}
    .frame{position:absolute;inset:22px;border:2px solid #D5AD70;border-radius:28px}
    .frame:after{content:"";position:absolute;inset:8px;border:1px solid rgba(213,173,112,.4);border-radius:20px}
    .column{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;padding-top:56px}
    .column>svg{width:290px;height:290px;border-radius:70px;
      box-shadow:0 0 0 4px #D5AD70,0 0 70px rgba(233,197,141,.45)}
    h1{font-weight:600;font-size:96px;line-height:1.45;color:#F5F1E9;margin-top:14px;white-space:nowrap}
    p{font-weight:600;font-size:50px;line-height:1.6;color:#E9C58D;white-space:nowrap}
  </style>
  <svg class="rays" width="1200" height="630"><defs>
    <radialGradient id="fade" gradientUnits="userSpaceOnUse" cx="600" cy="230" r="520">
      <stop offset=".2" stop-color="#E9C58D" stop-opacity=".2"/>
      <stop offset="1" stop-color="#E9C58D" stop-opacity="0"/>
    </radialGradient></defs>${rays}</svg>
  <div class="frame"></div>
  <div class="column">${icon}<h1>تطبيق أذكاري</h1><p>مكان هادي لأذكارك</p></div>`);
  await page.evaluate(() => document.fonts.ready);
  // The browser dithers gradients, which makes the file heavy. Rounding each
  // color to a step of five takes the noise away and keeps it under 300 KB.
  const shot = await page.screenshot();
  const png = await page.evaluate(async (src) => {
    const image = new Image();
    image.src = src;
    await image.decode();
    const canvas = document.createElement('canvas');
    canvas.width = image.width;
    canvas.height = image.height;
    const context = canvas.getContext('2d');
    context.drawImage(image, 0, 0);
    const pixels = context.getImageData(0, 0, canvas.width, canvas.height);
    for (let i = 0; i < pixels.data.length; i++) {
      if (i % 4 !== 3) pixels.data[i] = Math.min(255, Math.round(pixels.data[i] / 5) * 5);
    }
    context.putImageData(pixels, 0, 0);
    return canvas.toDataURL('image/png');
  }, `data:image/png;base64,${shot.toString('base64')}`);
  // The first page named its picture preview.png: whoever still asks for that
  // address gets the new picture too.
  for (const name of ['preview-book.png', 'preview.png']) {
    fs.writeFileSync(path.join(root, 'site', name), Buffer.from(png.split(',')[1], 'base64'));
  }
  await browser.close();
})();
