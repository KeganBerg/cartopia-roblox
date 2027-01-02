// The crews' emblems (src/shared/CrewEmblems.luau, in its order) as round door badges, for cars in crew colours
// (shared/Models/Trim): node tools/models/props/emblems.mjs writes emblem_<n>.png. All but the
// tyre are Noto Color Emoji's (SIL Open Font License).
import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const { chromium } = createRequire(import.meta.url)('playwright')
const HERE = dirname(fileURLToPath(import.meta.url))
const EMBLEMS = ['🏁', '🔥', '⚡', '🦅', '🐺', '💀', '👑', '🚀', '🐉', '⭐', '🏎️', '🛞', '🦁', '🦈', '🐍', '💎', '🦂', '🌪️', '🔱', '🦍']
const browser = await chromium.launch()
const page = await browser.newPage({ viewport: { width: 256, height: 256 } })
for (const [i, e] of EMBLEMS.entries()) {
  await page.setContent(`<canvas id=c width=256 height=256></canvas><style>body{margin:0;background:transparent}</style>`)
  await page.evaluate((e) => {
    // (The glyph measured by its own pixels, so each sits dead centre at the same size.)
    const a = new OffscreenCanvas(400, 400), x = a.getContext('2d', { willReadFrequently: true })
    x.font = '220px "Noto Color Emoji"'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(e, 200, 200)
    const d = x.getImageData(0, 0, 400, 400).data
    let x0 = 400, x1 = 0, y0 = 400, y1 = 0
    for (let q = 0; q < 160000; q++) if (d[q * 4 + 3] > 20) { const u = q % 400, v = (q / 400) | 0; x0 = Math.min(x0, u); x1 = Math.max(x1, u); y0 = Math.min(y0, v); y1 = Math.max(y1, v) }
    const g = document.getElementById('c').getContext('2d'), w = x1 - x0 + 1, h = y1 - y0 + 1, s = 2 * 84 / Math.hypot(w, h) * 1.12
    const disc = (r, c) => { g.fillStyle = c; g.beginPath(); g.arc(128, 128, r, 0, 7); g.fill() }
    disc(127, '#15171c'); disc(117, '#ffffff')
    g.imageSmoothingQuality = 'high'
    if (e === '🛞') {
      // (Noto's is a wagon wheel: a road tyre on a five-spoke rim instead.)
      disc(92, '#23262c'); disc(86, '#33373f'); disc(60, '#1b1d22'); disc(56, '#d5dbe2'); disc(49, '#3a3f48')
      g.strokeStyle = '#23262c'; g.lineWidth = 5
      for (let k = 0; k < 36; k++) { const q = (k / 36) * 2 * Math.PI; g.beginPath(); g.moveTo(128 + 92 * Math.cos(q), 128 + 92 * Math.sin(q)); g.lineTo(128 + 81 * Math.cos(q + 0.06), 128 + 81 * Math.sin(q + 0.06)); g.stroke() }
      for (let k = 0; k < 5; k++) {
        g.save(); g.translate(128, 128); g.rotate((k / 5) * 2 * Math.PI)
        const f = g.createLinearGradient(-12, 0, 12, 0); f.addColorStop(0, '#aeb6c0'); f.addColorStop(0.5, '#f4f7fa'); f.addColorStop(1, '#aeb6c0')
        g.fillStyle = f; g.beginPath(); g.moveTo(-9, -6); g.lineTo(-13, -53); g.lineTo(13, -53); g.lineTo(9, -6); g.fill(); g.restore()
      }
      disc(15, '#e8edf2'); disc(8, '#c62828')
      return
    }
    g.drawImage(a, x0, y0, w, h, 128 - w * s / 2, 128 - h * s / 2, w * s, h * s)
  }, e)
  await page.screenshot({ path: join(HERE, `emblem_${i + 1}.png`), omitBackground: true })
}
await browser.close()
