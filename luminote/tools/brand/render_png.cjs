// Renders NoteX brand SVGs to PNG (Android mipmaps, store icon, splash). Run: node tools/brand/render_png.cjs
const { chromium } = require('playwright');
const fs = require('fs'); const path = require('path');
const root = path.resolve(__dirname, '..', '..');
const design = path.join(root, 'design');
const res = path.join(root, 'android/app/src/main/res');
const svgUrl = (f) => 'data:image/svg+xml;base64,' + Buffer.from(fs.readFileSync(f)).toString('base64');
async function shot(page, html, w, h, out, transparent) {
  await page.setViewportSize({ width: w, height: h });
  await page.setContent(`<html><body style="margin:0;background:${transparent ? 'transparent' : '#0B0820'}">${html}</body></html>`);
  await page.waitForTimeout(150);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  await page.screenshot({ path: out, omitBackground: transparent });
}
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  const fg = svgUrl(path.join(design, 'icons/notex-foreground.svg'));
  for (const [d, s] of [['mdpi', 108], ['hdpi', 162], ['xhdpi', 216], ['xxhdpi', 324], ['xxxhdpi', 432]])
    await shot(p, `<img src="${fg}" width="${s}" height="${s}" style="display:block">`, s, s, path.join(res, `mipmap-${d}/ic_launcher_foreground.png`), true);
  const mark = svgUrl(path.join(design, 'logo-mark.svg'));
  for (const s of [512, 192]) await shot(p, `<img src="${mark}" width="${s}" height="${s}" style="display:block">`, s, s, path.join(design, `icons/notex-icon-${s}.png`), true);
  const logo = svgUrl(path.join(design, 'logo-dark.svg'));
  await shot(p, `<div style="width:1920px;height:1080px;display:grid;place-items:center;background:radial-gradient(120% 90% at 50% 110%,#3A2478 0%,#1A1140 45%,#0B0820 100%)"><img src="${logo}" style="height:300px"></div>`, 1920, 1080, path.join(design, 'splash-1920x1080.png'), false);
  await shot(p, `<img src="${logo}" style="display:block;height:420px">`, 1800, 420, path.join(design, 'logo-1800.png'), true);
  await b.close(); console.log('png ok');
})();
