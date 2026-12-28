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

// An eight-fold star lattice: in every tile two squares, joined to the next tile by short lines.
const lattice = `<svg class="lattice" width="1024" height="500">
  <defs><pattern id="stars" width="100" height="100" patternUnits="userSpaceOnUse" x="12" y="0">
    <path fill="none" stroke="#E9C58D" stroke-width="1" d="M25.3,25.3H74.7V74.7H25.3ZM50,15.1L84.9,50L50,84.9L15.1,50ZM0,50H15.1M84.9,50H100M50,0V15.1M50,84.9V100M0,0L25.3,25.3M100,0L74.7,25.3M0,100L25.3,74.7M100,100L74.7,74.7"/>
  </pattern></defs>
  <rect width="1024" height="500" fill="url(#stars)"/>
</svg>`;

const feature = `<div class="art">
  ${lattice}
  <div class="row">
    ${svg.replace(/<rect[^>]*>/, '')}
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
  .art{direction:rtl;position:relative;width:1024px;height:500px;background:linear-gradient(#202832,#10151C)}
  .lattice{position:absolute;inset:0;opacity:.13;
    -webkit-mask-image:radial-gradient(ellipse 62% 75% at 50% 50%,transparent 45%,#000 100%)}
  .row{position:relative;height:100%;display:flex;align-items:center;justify-content:center;gap:52px}
  .row>svg{width:330px;height:330px}
  .words{display:flex;flex-direction:column;align-items:center}
  h1{font:600 124px/1.3 P;color:#F5F1E9}
  p{font:500 34px/1.6 P;color:#D5AD70;margin-top:16px}
  .rule{display:flex;align-items:center;gap:14px;width:100%;margin-top:30px}
  .rule i{flex:1;height:1px;background:#D5AD70;opacity:.45}
  .rule b{width:7px;height:7px;background:#E9C58D;transform:rotate(45deg)}`;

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
  await render(path.join(__dirname, 'icon-512.png'), 512, 512, svg, full);
  await render(path.join(__dirname, 'feature-graphic.png'), 1024, 500, feature, featureStyle);
  await browser.close();
})();
