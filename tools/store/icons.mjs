// Draws the square icons Roblox shows on the Store's Developer Products (the gem packs): in the
// purchase prompt, and in the Creator Dashboard. Each is the in-game Gems card's stage (client/Bank:
// blue, or gold for the "Most popular" / "Best value" packs), its soft light rays and its pile of
// gems (Bank's PILES, one more gem for each bigger pack), in the HUD's gem (tools/icons/build.mjs
// "bucks") with a bold navy outline so it reads at the prompt's small size. No numbers: how many gems
// a pack gives grows with the player's level (packGrant), so the pile says it instead.
// Writes store/icons/<pack id>.png (512 x 512). tools/products/sync.mjs uploads them.
//
//   node tools/store/icons.mjs        (needs Playwright; CHROMIUM= points at a browser)

import { mkdirSync, readFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { execSync } from 'node:child_process'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT = join(ROOT, 'store/icons')
mkdirSync(OUT, { recursive: true })

let playwright
try {
  playwright = createRequire(import.meta.url)('playwright')
} catch {
  const globalRoot = execSync('npm root -g').toString().trim()
  playwright = createRequire(join(globalRoot, 'x.js'))('playwright')
}

const N = '#14213d'
// The gem packs, in Bank order, and which carry a tag (drawn gold, like their in-game card).
const luau = readFileSync(join(ROOT, 'src/shared/Game/bucksPacks.luau'), 'utf8')
const blocks = [...luau.slice(0, luau.indexOf('RETIRED_PACKS')).matchAll(/\{([^{}]*)\}/g)].map((m) => m[1])
const field = (b, k) => new RegExp(`\\b${k} = "?([^",\\n]+)"?`).exec(b)?.[1]
const GEMS = blocks.filter((b) => field(b, 'id') && field(b, 'bucks') && !field(b, 'car')).map((b) => ({ id: field(b, 'id'), tag: field(b, 'tag') }))

// client/Bank PILES: x, y offsets (in a 70-px gem's units) and a size per gem.
const PILES = [
  [[0, 0, 1]],
  [[-24, 4, 0.85], [24, 4, 0.85]],
  [[-30, 10, 0.75], [30, 10, 0.75], [0, -4, 0.95]],
  [[-36, -10, 0.7], [36, -10, 0.7], [-18, 12, 0.85], [18, 12, 0.85]],
  [[-42, 0, 0.65], [42, 0, 0.65], [-22, -14, 0.75], [22, -14, 0.75], [0, 12, 0.95]],
  [[-46, 10, 0.65], [46, 10, 0.65], [-26, -12, 0.7], [26, -12, 0.7], [0, -22, 0.75], [-16, 16, 0.85], [16, 16, 0.85]],
  // Bigger piles, only used by the Gem Stacks (8 steps).
  [[-58, 14, 0.62], [58, 14, 0.62], [-38, -10, 0.66], [38, -10, 0.66], [-18, -28, 0.7], [18, -28, 0.7], [-20, 16, 0.85], [20, 16, 0.85], [0, -4, 0.8]],
  [[-66, 18, 0.6], [66, 18, 0.6], [-46, -6, 0.64], [46, -6, 0.64], [-24, -28, 0.68], [24, -28, 0.68], [0, -44, 0.66], [-30, 18, 0.8], [30, 18, 0.8], [0, -6, 0.82], [0, 24, 0.9]],
]

// The HUD gem (24-unit grid), outlined in navy and dropped onto a navy shadow.
const GEM = (x, y, s, z) => `<svg style="position:absolute;left:${x - s / 2}px;top:${y - s / 2}px;width:${s}px;height:${s}px;z-index:${z};overflow:visible;filter:drop-shadow(0 ${s * 0.05}px 0 ${N}) drop-shadow(0 ${s * 0.1}px ${s * 0.08}px rgba(20,33,61,.35))" viewBox="0 0 24 24">
<path d="M7 3.5h10l5 6.2L12 21.8 2 9.7Z" fill="none" stroke="${N}" stroke-width="2.2" stroke-linejoin="round"/>
<path d="M7 3.5h10l5 6.2L12 21.8 2 9.7Z" fill="#35a8ff"/>
<path d="M7 3.5h10l5 6.2H2Z" fill="#8fd3ff"/>
<path d="M12 21.8 2 9.7h7.5Z" fill="#2b8fe6"/>
<path d="m7 3.5 2.5 6.2L12 3.5l2.5 6.2L17 3.5M2 9.7h20M9.5 9.7 12 21.8l2.5-12.1" fill="none" stroke="#1676d2" stroke-width=".7" stroke-linejoin="round"/>
<path d="M8 5h2.3l-1.4 3.4L7 6.3Z" fill="#fff" opacity=".85"/>
</svg>`

// A soft four-point sparkle.
const star = (x, y, s) => `<svg style="position:absolute;left:${x - s / 2}px;top:${y - s / 2}px;width:${s}px;height:${s}px;z-index:40;filter:drop-shadow(0 0 ${s * 0.15}px rgba(255,255,255,.9))" viewBox="0 0 20 20"><path d="M10 0C11 7 13 9 20 10 13 11 11 13 10 20 9 13 7 11 0 10 7 9 9 7 10 0Z" fill="#fff"/></svg>`

function icon(i, gold, label) {
  const [top, bottom] = gold ? ['#ffe27a', '#ff8f00'] : ['#9ee0ff', '#1e5fbf']
  const glow = gold ? 'rgba(255,250,220,.95)' : 'rgba(230,248,255,.95)'
  const spots = PILES[Math.min(i, PILES.length) - 1]
  // One scale for every pack, so a bigger pack is a bigger pile; centred a touch low.
  const x0 = Math.min(...spots.map(([x, , s]) => x - 35 * s)), x1 = Math.max(...spots.map(([x, , s]) => x + 35 * s))
  const y0 = Math.min(...spots.map(([, y, s]) => y - 35 * s)), y1 = Math.max(...spots.map(([, y, s]) => y + 35 * s))
  // With a gem count along the bottom (Gem Stacks), the pile is a little smaller and higher.
  const k = label ? 2.3 : 3
  const cy = label ? 196 : 268
  const gems = spots.map(([x, y, s], n) => GEM(256 + (x - (x0 + x1) / 2) * k, cy + (y - (y0 + y1) / 2) * k, 70 * s * k * 1.05, 10 + n)).join('')
  const sparkles = i >= 3 ? star(392, 118, 54) + star(122, 150, 34) + (i >= 5 && !label ? star(410, 372, 30) : '') : star(380, 130, 40)
  const count = label ? `<div class="n" style="font-size:${label.length > 3 ? 104 : 124}px">${label}</div>` : ''
  return `<!doctype html><html><head>${label ? '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&display=block">' : ''}<style>
html,body{margin:0;width:512px;height:512px;overflow:hidden}
.n{position:absolute;left:0;right:0;top:${label && label.length > 3 ? 330 : 318}px;text-align:center;z-index:30;font-family:'Luckiest Guy';line-height:1;color:#fff;
  -webkit-text-stroke:20px ${N};paint-order:stroke fill;text-shadow:0 9px 0 ${N};letter-spacing:3px}
.bg{position:absolute;inset:0;background:radial-gradient(circle at 50% 42%, ${glow} 0%, transparent 46%), linear-gradient(${top}, ${bottom})}
.rays{position:absolute;left:-256px;top:-256px;width:1024px;height:1024px;transform:translateY(-20px);
  background:repeating-conic-gradient(from 0deg at 50% 50%, rgba(255,255,255,.22) 0deg 9deg, rgba(255,255,255,0) 13deg 23deg, rgba(255,255,255,.22) 27deg 36deg);
  -webkit-mask:radial-gradient(circle at 50% 50%, #000 0%, rgba(0,0,0,.6) 22%, transparent 48%);filter:blur(3px)}
.gloss{position:absolute;left:0;right:0;top:0;height:140px;background:linear-gradient(rgba(255,255,255,.35), rgba(255,255,255,0))}
.vig{position:absolute;inset:0;box-shadow:inset 0 0 90px rgba(20,33,61,.35)}
</style></head><body><div class="bg"></div><div class="rays"></div><div class="gloss"></div><div class="vig"></div>${gems}${sparkles}${count}</body></html>`
}

// Boosts (thread "Sell boosts and sort the Store into categories"): a big 2X on the boost's colour,
// what it doubles (a coin, an XP star, or both), and a chip along the bottom for how long it lasts
// (an infinity sign for the forever passes). Everything sits inside the middle circle, since Roblox
// shows Game Pass pictures cropped round.
const COIN = `<circle cx="12" cy="12.8" r="10.5" fill="#b86e00"/><circle cx="12" cy="11.6" r="10.5" fill="#ffc533"/><circle cx="12" cy="11.6" r="7.6" fill="#ffd95c" stroke="#e8a20c" stroke-width="1.4"/><path d="M12.9 6.8v1a3 3 0 0 1 2.3 1.6l-1.5.8a1.6 1.6 0 0 0-1.6-.9c-.8 0-1.3.4-1.3.9 0 .6.6.8 1.7 1.1 1.7.4 3 1 3 2.7 0 1.3-1 2.3-2.6 2.5v1h-1.6v-1a3.2 3.2 0 0 1-2.6-1.8l1.5-.8a1.8 1.8 0 0 0 1.8 1.1c.9 0 1.4-.4 1.4-1s-.6-.8-1.8-1.1c-1.5-.4-2.8-1-2.8-2.6 0-1.2.9-2.2 2.4-2.5v-1Z" fill="#a35f00"/>`
const STAR = `<path d="m12 1.6 3.1 6.4 7 1-5.1 4.9 1.3 7L12 17.6l-6.3 3.3 1.3-7-5.1-4.9 7-1Z" fill="#00838f" transform="translate(0 1.2)"/><path d="m12 1.6 3.1 6.4 7 1-5.1 4.9 1.3 7L12 17.6l-6.3 3.3 1.3-7-5.1-4.9 7-1Z" fill="#4dd0e1" stroke="#00acc1" stroke-width=".8" stroke-linejoin="round"/><text x="12" y="14.6" text-anchor="middle" font-family="Luckiest Guy" font-size="6.4" fill="#fff" stroke="${N}" stroke-width="1.1" paint-order="stroke">XP</text>`
const sym = (art, x, y, s, z = 5) => `<svg style="position:absolute;left:${x - s / 2}px;top:${y - s / 2}px;width:${s}px;height:${s}px;z-index:${z};overflow:visible;filter:drop-shadow(0 ${s * 0.04}px 0 ${N}) drop-shadow(0 0 ${s * 0.02}px ${N}) drop-shadow(0 0 ${s * 0.02}px ${N})" viewBox="0 0 24 24">${art}</svg>`
export const BOOSTS = [
  { id: 'boost-coins-30', look: 'coins', bg: ['#ffe27a', '#f0a000'], chip: '30m' },
  { id: 'boost-xp-30', look: 'xp', bg: ['#8ae8ff', '#1e8fd8'], chip: '30m' },
  { id: 'boost-coins-120', look: 'coins', bg: ['#ffc070', '#ff6d00'], chip: '2h' },
  { id: 'boost-mega-120', look: 'both', bg: ['#e7a6ff', '#6a1fd8'], chip: '2h' },
  { id: 'pass-coins-forever', look: 'coins', bg: ['#ffe27a', '#f0a000'], chip: '∞', forever: true },
  { id: 'pass-xp-forever', look: 'xp', bg: ['#8ae8ff', '#1e8fd8'], chip: '∞', forever: true },
]
function boost(b) {
  const [top, bottom] = b.bg
  const art = b.look === 'both' ? sym(COIN, 168, 150, 190, 4) + sym(STAR, 344, 150, 190, 5) : sym(b.look === 'xp' ? STAR : COIN, 256, 140, 230)
  const chipBg = b.forever ? 'linear-gradient(#b67cff,#6a1fd8)' : 'linear-gradient(#ffffff,#dfe8f5)'
  const chipFg = b.forever ? '#fff' : N
  return `<!doctype html><html><head><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&display=block"><style>
html,body{margin:0;width:512px;height:512px;overflow:hidden;font-family:'Luckiest Guy'}
.bg{position:absolute;inset:0;background:radial-gradient(circle at 50% 40%, rgba(255,255,255,.85) 0%, rgba(255,255,255,0) 50%), linear-gradient(${top}, ${bottom})}
.rays{position:absolute;left:-256px;top:-256px;width:1024px;height:1024px;transform:translateY(-40px);
  background:repeating-conic-gradient(from 0deg at 50% 50%, rgba(255,255,255,.25) 0deg 9deg, rgba(255,255,255,0) 13deg 23deg, rgba(255,255,255,.25) 27deg 36deg);
  -webkit-mask:radial-gradient(circle at 50% 50%, #000 0%, rgba(0,0,0,.6) 22%, transparent 48%);filter:blur(3px)}
.vig{position:absolute;inset:0;box-shadow:inset 0 0 90px rgba(20,33,61,.35)}
.x{position:absolute;left:0;right:0;top:236px;text-align:center;z-index:20;font-size:150px;line-height:1;color:#fff;
  -webkit-text-stroke:22px ${N};paint-order:stroke fill;text-shadow:0 10px 0 ${N};transform:rotate(-6deg);letter-spacing:4px}
.chip{position:absolute;left:50%;transform:translateX(-50%);top:404px;height:70px;min-width:140px;padding:0 26px;box-sizing:border-box;border-radius:36px;z-index:30;
  background:${chipBg};border:7px solid ${N};box-shadow:0 7px 0 ${N};display:flex;align-items:center;justify-content:center;font-size:${b.forever ? 64 : 48}px;color:${chipFg};padding-top:${b.forever ? 0 : 8}px}
</style></head><body><div class="bg"></div><div class="rays"></div><div class="vig"></div>${art}<div class="x">2X</div><div class="chip">${b.chip}</div></body></html>`
}

// Gem Stacks (src/shared/GemStacks.luau, thread "Sell boosts and sort the Store into categories"):
// a growing pile with the gem count on it, gold for the two biggest.
export const STACKS = [
  ['gems-10', '15'], ['gems-20', '32'], ['gems-50', '85'], ['gems-100', '180'],
  ['gems-200', '380'], ['gems-500', '950'], ['gems-1000', '2,000'], ['gems-2000', '4,200'],
].map(([id, label]) => ({ id, label }))

const browser = await playwright.chromium.launch({ executablePath: process.env.CHROMIUM || undefined })
try {
  const page = await browser.newPage({ viewport: { width: 512, height: 512 } })
  for (const [n, p] of GEMS.entries()) {
    await page.setContent(icon(n + 1, !!p.tag))
    await page.screenshot({ path: join(OUT, `${p.id}.png`) })
    console.log(`store/icons/${p.id}.png`)
  }
  for (const [n, g] of STACKS.entries()) {
    await page.setContent(icon(n + 1, n >= 6, g.label), { waitUntil: 'networkidle' })
    await page.evaluate(() => document.fonts.ready)
    await page.screenshot({ path: join(OUT, `${g.id}.png`) })
    console.log(`store/icons/${g.id}.png`)
  }
  for (const b of BOOSTS) {
    await page.setContent(boost(b), { waitUntil: 'networkidle' })
    await page.evaluate(() => document.fonts.ready)
    await page.screenshot({ path: join(OUT, `${b.id}.png`) })
    console.log(`store/icons/${b.id}.png`)
  }
} finally {
  await browser.close()
}
