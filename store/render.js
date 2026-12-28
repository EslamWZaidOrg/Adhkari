// Renders the launcher and store PNG files from icon.svg.
// Usage: node store/render.js   (needs Playwright with Chromium)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const res = path.join(root, 'android/app/src/main/res');
const svg = fs.readFileSync(path.join(__dirname, 'icon.svg'), 'utf8');
const font = fs.readFileSync(path.join(root, 'assets/fonts/IBMPlexSansArabic-SemiBold.ttf')).toString('base64');

(async () => {
  const browser = await chromium.launch();
  const render = async (file, width, height, body, style = '') => {
    const page = await browser.newPage({ viewport: { width, height } });
    await page.setContent(`<style>*{margin:0}body{width:${width}px;height:${height}px;overflow:hidden}${style}</style>${body}`);
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: file, omitBackground: true });
    await page.close();
  };
  const sizes = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  for (const [density, size] of Object.entries(sizes)) {
    await render(path.join(res, `mipmap-${density}/ic_launcher.png`), size, size, svg,
      'svg{display:block;width:100%;height:100%;border-radius:22%}');
  }
  await render(path.join(__dirname, 'icon-512.png'), 512, 512, svg, 'svg{display:block;width:100%;height:100%}');
  await render(path.join(__dirname, 'feature-graphic.png'), 1024, 500,
    `<div>${svg.replace(/<rect[^>]*>/, '')}<h1>أذكاري</h1></div>`,
    `@font-face{font-family:P;src:url(data:font/ttf;base64,${font})}
     div{direction:rtl;background:#1F6177;width:1024px;height:500px;display:flex;align-items:center;justify-content:center;gap:40px}
     svg{width:300px;height:300px}h1{font:600 130px P;color:#fff}`);
  await browser.close();
})();
