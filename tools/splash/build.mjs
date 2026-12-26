// Turns the loading screen's art into images Roblox can show (src/first/LoadingScreen.luau):
//   - the "Cartopia" wordmark, from the web's own outline (scripts/splash/wordmark.path)
//   - Main Street side on (the web's public/splash/street-<season>-day, the strip its own loader
//     scrolls) and Meridian's skyline behind it (tools/splash/art/side/skyline-<season>.webp), each
//     cut into tiles across, as Roblox shows an image at most 1024 pixels on a side; the loading
//     screen lays the tiles end to end and scrolls them as one endless strip
//   - every car side on in one sheet (tools/splash/art/side/cars, packed by pack.mjs there): the
//     car in white paint, its paint layer (which Roblox tints with ImageColor3, the way the web
//     multiplies the player's paint over it) and its two near wheels, which turn as it drives
//   - a soft white round glow, tinted into the screen's clouds, sun, car shadow and exhaust
//   - the Hub events' icons for the event strip (drawn, not emoji, which every device draws in a
//     different spot), each cut tight to its shape so the strip can centre them on the title
// Writes build/splash/*.png and build/splash/list.json for tools/models/upload.mjs, and
// src/first/SplashImages.luau with the uploaded ids from tools/models/assets.json
// ("splash:<name>"). Run it again after uploading to fill the ids in.
//
//   node tools/splash/build.mjs <web repo>

import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const web = resolve(process.argv[2] ?? 'web')
const OUT = join(ROOT, 'build/splash')
mkdirSync(OUT, { recursive: true })

const N = '#14213d'
const season = readFileSync(join(ROOT, 'src/shared/Models/Catalog.luau'), 'utf8').match(/Catalog\.SEASON = "(\w+)"/)?.[1] ?? 'summer'

function wordmarkSvg() {
  const path = readFileSync(join(web, 'scripts/splash/wordmark.path'), 'utf8').trim()
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1024" height="${Math.round((1024 * 1150) / 4070)}" viewBox="-70 170 4070 1150"><defs><linearGradient id="g" x1="0" y1="246" x2="0" y2="1195" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#fff8d6"/><stop offset=".45" stop-color="#ffe066"/><stop offset="1" stop-color="#ffaa1a"/></linearGradient><path id="w" d="${path}"/></defs><use xlink:href="#w" y="60" fill="${N}" stroke="${N}" stroke-width="120" stroke-linejoin="round"/><use xlink:href="#w" fill="${N}" stroke="${N}" stroke-width="120" stroke-linejoin="round"/><use xlink:href="#w" fill="url(#g)"/></svg>`
}

// A soft white round glow (a radial gradient to clear): tinted and stretched by the loading screen
// into the clouds, the sun's glow, the car's shadow and its exhaust.
function glowSvg() {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256"><defs><radialGradient id="g" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset=".35" stop-color="#fff" stop-opacity=".78"/><stop offset=".7" stop-color="#fff" stop-opacity=".28"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><rect width="256" height="256" fill="url(#g)"/></svg>`
}

// The Hub events' icons (Shared.HubEvents ids; "balloon" is the Snowball Fight out of winter), on
// the 24-unit grid of tools/icons/build.mjs and in its style (the car and flag are its own).
const EVENT_ICONS = {
  meet: `<path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#a3161c" transform="translate(0 1)"/>
<path d="M3 15.2c0-1.3.7-2.2 1.9-2.5l2.2-.6 2.6-3.3c.5-.6 1.2-.9 2-.9h3.6c.8 0 1.5.4 2 1l2.3 3 1.6.4c1.1.3 1.8 1.2 1.8 2.3v1.8c0 .6-.4 1-1 1H4c-.6 0-1-.4-1-1Z" fill="#ef3e3e"/>
<path d="M8.6 12.1 10.6 9.6c.3-.3.6-.5 1-.5h1.6v3Zm5.8 0v-3h1.3c.4 0 .8.2 1 .5l1.9 2.5Z" fill="#bfe6ff"/>
<path d="M5 13.4h14" stroke="#fff" stroke-opacity=".35" stroke-width=".9" stroke-linecap="round"/>
<circle cx="7.6" cy="17.3" r="2.5" fill="#263238"/><circle cx="7.6" cy="17.3" r="1.1" fill="#cfd8dc"/>
<circle cx="16.6" cy="17.3" r="2.5" fill="#263238"/><circle cx="16.6" cy="17.3" r="1.1" fill="#cfd8dc"/>
<rect x="19.6" y="13.6" width="1.6" height="1.2" rx=".5" fill="#ffe082"/>`,
  race: `<rect x="3.6" y="2" width="2.2" height="16.5" rx="1.1" fill="#455a64"/>
<rect x="5.8" y="3" width="15" height="10.5" rx=".8" fill="#fff" stroke="#263238" stroke-width=".8"/>
<g fill="#263238"><rect x="5.8" y="3" width="3.75" height="3.5"/><rect x="13.3" y="3" width="3.75" height="3.5"/><rect x="9.55" y="6.5" width="3.75" height="3.5"/><rect x="17.05" y="6.5" width="3.75" height="3.5"/><rect x="5.8" y="10" width="3.75" height="3.5"/><rect x="13.3" y="10" width="3.75" height="3.5"/></g>`,
  snow: (() => {
    const arm = (c, w) => `<g stroke="${c}" stroke-width="${w}" stroke-linecap="round" fill="none">${[0, 60, 120, 180, 240, 300].map((a) => `<g transform="rotate(${a} 12 12)"><path d="M12 12V2.6"/><path d="M12 6.2 9.4 3.8M12 6.2l2.6-2.4M12 9.4l-2.2-2M12 9.4l2.2-2"/></g>`).join('')}</g>`
    return `<g transform="translate(0 1)">${arm('#1676d2', 2.6)}</g>${arm('#8fd3ff', 2.2)}<circle cx="12" cy="12" r="2.2" fill="#fff"/>`
  })(),
  balloon: `<path d="M12 18.6c.4 1.2-.9 1.8-.3 2.9.4.8-.4 1.3-.8 1.6" stroke="#90a4ae" stroke-width=".9" fill="none" stroke-linecap="round"/>
<path d="M12 1.6c4.3 0 7.2 3.4 7.2 7.6 0 4.6-3.6 8.9-7.2 8.9S4.8 13.8 4.8 9.2c0-4.2 2.9-7.6 7.2-7.6Z" fill="#0d5fb3" transform="translate(0 1)"/>
<path d="M12 1.6c4.3 0 7.2 3.4 7.2 7.6 0 4.6-3.6 8.9-7.2 8.9S4.8 13.8 4.8 9.2c0-4.2 2.9-7.6 7.2-7.6Z" fill="#35a8ff"/>
<path d="M10.6 18h2.8l-.5 1.4h-1.8Z" fill="#1676d2"/>
<path d="M8.2 5.4a4.6 4.6 0 0 1 3-1.9" stroke="#fff" stroke-opacity=".8" stroke-width="1.4" fill="none" stroke-linecap="round"/><circle cx="7.9" cy="8" r=".9" fill="#fff" opacity=".7"/>`,
}
const ICON_CELL = 128

const list = []
async function emit(key, image) {
  const png = await image.png({ compressionLevel: 9 }).toBuffer()
  const hash = createHash('sha256').update(png).digest('hex').slice(0, 16)
  const file = `${key}-${hash}.png`
  writeFileSync(join(OUT, file), png)
  list.push({ key, name: `${key}-${hash}`, file })
}

// Cuts a strip that repeats end to end into `cols` tiles across, each overlapping the next by a few
// pixels so no seam shows, at most 1024 pixels on a side. Records where each starts and how wide
// it is, as shares of the strip, and the strip's size.
const strips = {}
const OVERLAP = 3
async function emitStrip(key, file, cols) {
  const buffer = await sharp(file).ensureAlpha().png().toBuffer()
  const { width: W, height: H } = await sharp(buffer).metadata()
  strips[key] = { w: W, h: H, tiles: [] }
  for (let c = 0; c < cols; c++) {
    const x0 = Math.floor((c * W) / cols)
    const x1 = Math.min(W, Math.ceil(((c + 1) * W) / cols) + OVERLAP)
    const tile = sharp(buffer).extract({ left: x0, top: 0, width: x1 - x0, height: H }).resize(1024, 1024, { fit: 'inside', withoutEnlargement: true })
    await emit(`${key}-t${c + 1}`, tile)
    strips[key].tiles.push({ key: `${key}-t${c + 1}`, x: x0 / W, w: (x1 - x0) / W })
  }
}

await emit('wordmark', sharp(Buffer.from(wordmarkSvg())))
await emit('glow', sharp(Buffer.from(glowSvg())))
const pick = (dir, name) => (existsSync(join(dir, name(season))) ? join(dir, name(season)) : join(dir, name('winter')))
await emitStrip('street', pick(join(web, 'public/splash'), (s) => `street-${s}-day.webp`), 5)
await emitStrip('skyline', pick(join(HERE, 'art/side'), (s) => `skyline-${s}.webp`), 4)
// The event icons in one sheet, each drawn big, cut tight to its shape, fitted in its cell and
// recorded by that tight box, so its box's middle is its shape's middle.
const eventIcons = {}
{
  const names = Object.keys(EVENT_ICONS)
  const cells = []
  for (const [i, name] of names.entries()) {
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 24 24">${EVENT_ICONS[name]}</svg>`
    const tight = await sharp(Buffer.from(svg)).trim({ threshold: 1 }).png().toBuffer()
    const fit = await sharp(tight).resize(ICON_CELL - 4, ICON_CELL - 4, { fit: 'inside' }).png().toBuffer()
    const { width, height } = await sharp(fit).metadata()
    const x = i * ICON_CELL + Math.floor((ICON_CELL - width) / 2)
    const y = Math.floor((ICON_CELL - height) / 2)
    cells.push({ input: fit, left: x, top: y })
    eventIcons[name] = [x, y, width, height]
  }
  await emit('events', sharp({ create: { width: ICON_CELL * names.length, height: ICON_CELL, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(cells))
}
const SIDE = join(HERE, 'art/side')
const sideCars = JSON.parse(readFileSync(join(SIDE, 'cars.json'), 'utf8'))
const cars = Object.keys(sideCars).filter((c) => existsSync(join(SIDE, 'cars', `${c}.webp`))).sort()
for (const c of cars) await emit(`side-${c}`, sharp(join(SIDE, 'cars', `${c}.webp`)))
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
// The image inside each uploaded decal, where tools/models/resolve-images.mjs has found it.
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
// A redrawn picture not uploaded yet keeps the last upload under its key until a publish uploads it,
// so a publish started from an older commit never shows a blank (2026-12-26: no car, no street).
const decalOf = (key) => {
  const now = assets[`splash:${list.find((e) => e.key === key).name}`]
  if (now) return now
  const before = Object.keys(assets).filter((k) => k.startsWith(`splash:${key}-`) && /^[0-9a-f]{16}$/.test(k.slice(key.length + 8)))
  return before.length ? Math.max(...before.map((k) => assets[k])) : undefined
}
const id = (key) => {
  const decal = decalOf(key)
  return decal ? images[decal] ?? decal : 0
}
// The ids that are still a decal's (their image not found yet, by resolve-images or in Studio): the
// server looks those up as it starts (server/Splash); the client shows the rest from its first frame.
const rawIds = [...new Set(list.map((e) => decalOf(e.key)).filter((d) => d && !images[d]))]
const r = (v) => +v.toFixed(5)
const rect = (b) => `{ ${b.join(', ')} }`
const lines = [
  '--!strict',
  '-- Generated by tools/splash/build.mjs from the loading screen\'s art; do not edit.',
  '-- Image ids (0 until tools/models/upload.mjs uploads them; the loading screen then draws its own',
  '-- stand-ins). SEASON is the one baked into Shared.Models.Catalog.',
  '',
  'return {',
  `\tSEASON = "${season}",`,
  '\t-- The ids below that are a decal\'s, whose image the server must look up (server/Splash).',
  `\traw = {${rawIds.length ? ` ${rawIds.map((d) => `[${d}] = true`).join(', ')} ` : ''}} :: { [number]: boolean },`,
  `\twordmark = ${id('wordmark')},`,
  `\tglow = ${id('glow')},`,
  '\t-- The Hub events\' icons in one sheet, each by its tight { x, y, w, h } box (pixels).',
  `\tevents = { id = ${id('events')}, icons = { ${Object.entries(eventIcons).map(([k, b]) => `${k} = ${rect(b)}`).join(', ')} } },`,
  '\t-- Strips that repeat end to end: their size in pixels, and their tiles left to right, each',
  '\t-- starting x and w across (shares of the strip\'s width).',
  ...Object.entries(strips).map(([k, st]) => `\t${k} = { w = ${st.w}, h = ${st.h}, tiles = { ${st.tiles.map((t) => `{ id = ${id(t.key)}, x = ${r(t.x)}, w = ${r(t.w)} }`).join(', ')} } },`),
  '\t-- Each car side on, in one sheet: the car (white paint), its paint layer and its two near',
  '\t-- wheels, as { x, y, w, h } boxes in the sheet (pixels), each wheel\'s centre on the car (cx, cy)',
  '\t-- and the wheels\' radius. The car\'s box size is its size on screen at scale 1.',
  '\tcars = {',
  ...cars.map((c) => {
    const m = sideCars[c]
    const wh = m.wheels.map((w) => `{ rect = ${rect(w.rect)}, cx = ${w.x}, cy = ${w.y} }`).join(', ')
    return `\t\t${c} = { sheet = ${id(`side-${c}`)}, car = ${rect(m.car)}, paint = ${rect(m.paint)}, wheels = { ${wh} }, r = ${m.r} },`
  }),
  '\t},',
  '}',
  '',
]
writeFileSync(join(ROOT, 'src/first/SplashImages.luau'), lines.join('\n'))
console.log(`${list.length} splash images for ${season}, ${list.filter((e) => assets[`splash:${e.name}`]).length} uploaded`)
