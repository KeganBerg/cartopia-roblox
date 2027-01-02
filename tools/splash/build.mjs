// Turns the loading screen's art into images Roblox can show (src/first/LoadingScreen.luau):
//   - the "Cartopia" wordmark, from the web's own outline (scripts/splash/wordmark.path)
//   - Velora's avenue, one picture per season (tools/splash/art/street/street-<season>.webp), cut
//     into tiles, as Roblox shows an image at most 1024 pixels on a side
//   - every car as it stands in that street, in one sheet each (tools/splash/art/street/cars, packed
//     by pack.py there): the car with its shadow and reflection, and its paint layer, drawn white,
//     which Roblox tints with ImageColor3
//   - a soft white round glow, tinted into the screen's snow
//   - the Hub events' icons for the event strip (drawn, not emoji, which every device draws in a
//     different spot), each cut tight to its shape so the strip can centre them on the title
// Writes build/splash/*.png and build/splash/list.json for tools/models/upload.mjs, and
// src/first/SplashImages.luau with the uploaded ids from tools/models/assets.json
// ("splash:<name>"). Run it again after uploading to fill the ids in.
//
//   node tools/splash/build.mjs <web repo>

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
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
// into its snow.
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

// Cuts the street into 2 by 2 tiles, each reaching a few pixels into the next so no seam shows, at
// most 1024 pixels on a side. Records where each lies, as shares of the picture, and its size.
const OVERLAP = 3
async function emitScene(name, file) {
  const scene = { tiles: [] }
  const W = 2 * (1024 - OVERLAP)
  const buffer = await sharp(file).resize({ width: W }).removeAlpha().png().toBuffer()
  const { height: H } = await sharp(buffer).metadata()
  Object.assign(scene, { w: W, h: H })
  const [cw, ch] = [W / 2, Math.ceil(H / 2)]
  for (let i = 0; i < 4; i++) {
    const [left, top] = [(i % 2) * cw, Math.floor(i / 2) * ch]
    const [width, height] = [Math.min(cw + OVERLAP, W - left), Math.min(ch + OVERLAP, H - top)]
    await emit(`${name}-t${i + 1}`, sharp(buffer).extract({ left, top, width, height }))
    scene.tiles.push({ key: `${name}-t${i + 1}`, x: left / W, y: top / H, w: width / W, h: height / H })
  }
  return scene
}

await emit('wordmark', sharp(Buffer.from(wordmarkSvg())))
await emit('glow', sharp(Buffer.from(glowSvg())))
const ART = join(HERE, 'art/street')
const scene = await emitScene('scene', join(ART, `street-${season}.webp`))
// The street dressed up, over the season it was drawn for (LoadingScreen's tilesFor says when).
const holidays = {}
for (const [name, over] of [['halloween', 'fall'], ['december', 'winter']]) holidays[name] = { season: over, ...(await emitScene(name, join(ART, `street-${name}.webp`))) }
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
const pieces = JSON.parse(readFileSync(join(ART, 'cars.json'), 'utf8'))
const cars = Object.keys(pieces).sort()
for (const c of cars) await emit(`car-${c}`, sharp(join(ART, 'cars', `${c}.webp`)))
const more = JSON.parse(readFileSync(join(ART, 'more.json'), 'utf8'))
for (const c of cars) if (more[c]) await emit(`more-${c}`, sharp(join(ART, 'more', `${c}.webp`)))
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
const tiles = (s) => `{ ${s.tiles.map((t) => `{ id = ${id(t.key)}, x = ${r(t.x)}, y = ${r(t.y)}, w = ${r(t.w)}, h = ${r(t.h)} }`).join(', ')} }`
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
  '\t-- The street: its size in pixels and its tiles, each lying at x, y and w by h big (shares of it).',
  `\tscene = { w = ${scene.w}, h = ${scene.h}, tiles = ${tiles(scene)} },`,
  '\t-- The same street dressed up, and the season it was drawn over.',
  '\tholidays = {',
  ...Object.entries(holidays).map(([k, h]) => `\t\t${k} = { season = "${h.season}", tiles = ${tiles(h)} },`),
  '\t},',
  '\t-- Each car in one sheet: itself with its shadow and reflection (base) and its white paint',
  '\t-- layer, each a { x, y, w, h } box in the sheet (rect, pixels) and where it lies in the street',
  '\t-- (at, shares of it).',
  '\tcars = {',
  ...cars.map((c) => {
    const piece = (p) => `{ rect = ${rect(p.rect)}, at = ${rect(p.at)} }`
    return `\t\t${c} = { sheet = ${id(`car-${c}`)}, base = ${piece(pieces[c].base)}, paint = ${piece(pieces[c].paint)} },`
  }),
  '\t},',
  '\t-- Each car\'s second sheet: its headlights\' light, and the car parked at the left (L) and the',
  '\t-- right (R) kerb.',
  '\tmore = {',
  ...cars.filter((c) => more[c]).map((c) => `\t\t${c} = { sheet = ${id(`more-${c}`)}, ${Object.entries(more[c]).map(([k, p]) => `${k} = { rect = ${rect(p.rect)}, at = ${rect(p.at)} }`).join(', ')} },`),
  '\t},',
  '}',
  '',
]
writeFileSync(join(ROOT, 'src/first/SplashImages.luau'), lines.join('\n'))
console.log(`${list.length} splash images for ${season}, ${list.filter((e) => assets[`splash:${e.name}`]).length} uploaded`)
