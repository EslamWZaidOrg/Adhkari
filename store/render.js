// Renders the launcher and store PNG files from icon.svg.
// Usage: node store/render.js   (needs Playwright with Chromium)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const res = path.join(root, 'android/app/src/main/res');
const svg = fs.readFileSync(path.join(__dirname, 'icon.svg'), 'utf8');
const fontFace = (weight, file) => {
  const data = fs.readFileSync(path.join(root, 'assets/fonts', file)).toString('base64');
  return `@font-face{font-family:P;font-weight:${weight};src:url(data:font/ttf;base64,${data})}`;
};

// A lattice of pointed arches, as in lib/app/widgets/geometric_pattern.dart: two lines that
// wave against each other in every tile.
const lattice = `<svg class="lattice" width="1024" height="500">
  <defs><pattern id="arches" width="80" height="80" patternUnits="userSpaceOnUse" x="12" y="0">
    <g fill="none" stroke="#B08436" stroke-width="1">
      <path d="M0,0C0,18 20,22 20,40C20,58 0,62 0,80"/>
      <path d="M40,0C40,18 20,22 20,40C20,58 40,62 40,80"/>
      <path d="M40,0C40,18 60,22 60,40C60,58 40,62 40,80"/>
      <path d="M80,0C80,18 60,22 60,40C60,58 80,62 80,80"/>
    </g>
  </pattern></defs>
  <rect width="1024" height="500" fill="url(#arches)"/>
</svg>`;

const feature = `<div class="art">
  ${lattice}
  <div class="row">
    ${svg}
    <div class="words">
      <h1>أذكاري</h1>
      <div class="rule"><i></i><b></b><i></i></div>
      <p>أهدأ مكان في موبايلك</p>
    </div>
  </div>
</div>`;

const featureStyle = `
  ${fontFace(500, 'IBMPlexSansArabic-Medium.ttf')}
  ${fontFace(600, 'IBMPlexSansArabic-SemiBold.ttf')}
  .art{direction:rtl;position:relative;width:1024px;height:500px;background:linear-gradient(#FFFDF8,#F7F3EB)}
  .lattice{position:absolute;inset:0;opacity:.28;
    -webkit-mask-image:radial-gradient(ellipse 62% 75% at 50% 50%,transparent 45%,#000 100%)}
  .row{position:relative;height:100%;display:flex;align-items:center;justify-content:center;gap:52px}
  .row>svg{width:290px;height:290px;border-radius:64px;box-shadow:0 0 0 3px #C98F2B,0 18px 40px rgba(90,60,20,.18)}
  .words{display:flex;flex-direction:column;align-items:center}
  h1{font:600 124px/1.3 P;color:#1B222B}
  p{font:500 34px/1.6 P;color:#7A5718;margin-top:16px}
  .rule{display:flex;align-items:center;gap:14px;width:100%;margin-top:30px}
  .rule i{flex:1;height:1px;background:#B08436;opacity:.6}
  .rule b{width:7px;height:7px;background:#B08436;transform:rotate(45deg)}`;

(async () => {
  const browser = await chromium.launch();
  const render = async (file, width, height, body, style) => {
    const page = await browser.newPage({ viewport: { width, height } });
    await page.setContent(`<style>*{margin:0;padding:0}body{width:${width}px;height:${height}px;overflow:hidden}${style}</style>${body}`);
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: file, omitBackground: true });
    await page.close();
  };
  const full = 'body>svg{display:block;width:100%;height:100%}';
  const sizes = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  for (const [density, size] of Object.entries(sizes)) {
    await render(path.join(res, `mipmap-${density}/ic_launcher.png`), size, size, svg,
      `${full}body>svg{border-radius:22%}`);
  }
  // The picture beside the words of the daily note.
  await render(path.join(res, 'drawable-nodpi/ic_message_large.png'), 192, 192, svg,
    `${full}body>svg{border-radius:22%}`);
  await render(path.join(__dirname, 'icon-512.png'), 512, 512, svg, full);
  await render(path.join(__dirname, 'feature-graphic.png'), 1024, 500, feature, featureStyle);
  await browser.close();
})();
