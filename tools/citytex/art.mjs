// Draws the pictures painted on Velora's blank side walls (shared/Metro's wallArt): old painted
// ads, worn through to the brick, and murals. All of them are drawn by art.html in a browser, and
// kept in tools/citytex/art as WebP, so a build needs neither the browser nor the fonts.
//
//   node tools/citytex/art.mjs <dir of the game's fonts as .ttf>     (needs playwright)
import { readFileSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const need = createRequire(join(HERE, '../models/package.json'))
const sharp = need('sharp')
const { chromium } = await import('playwright')
const FONTS = resolve(process.argv[2])
const server = createServer((q, r) => {
  try {
    r.end(readFileSync(q.url === '/' ? join(HERE, 'art.html') : join(FONTS, q.url.slice(1))))
  } catch {
    r.writeHead(404).end()
  }
})
await new Promise((r) => server.listen(0, '127.0.0.1', r))
const browser = await chromium.launch()
const page = await browser.newPage()
await page.goto(`http://127.0.0.1:${server.address().port}/`)
for (const name of await page.evaluate('names')) {
  const png = Buffer.from((await page.evaluate((n) => draw(n), name)).split(',')[1], 'base64')
  writeFileSync(join(HERE, 'art', `${name}.webp`), await sharp(png).webp({ quality: 88, alphaQuality: 90, effort: 6 }).toBuffer())
}
await browser.close()
server.close()
