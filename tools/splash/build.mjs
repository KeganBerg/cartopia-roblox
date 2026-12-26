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
const SIDE = join(HERE, 'art/side')
const sideCars = JSON.parse(readFileSync(join(SIDE, 'cars.json'), 'utf8'))
const cars = Object.keys(sideCars).filter((c) => existsSync(join(SIDE, 'cars', `${c}.webp`))).sort()
for (const c of cars) await emit(`side-${c}`, sharp(join(SIDE, 'cars', `${c}.webp`)))
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
// The image inside each uploaded decal, where tools/models/resolve-images.mjs has found it.
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const decalOf = (key) => assets[`splash:${list.find((e) => e.key === key).name}`]
const id = (key) => {
  const decal = decalOf(key)
  return decal ? images[decal] ?? decal : 0
}
// Whether every picture is the image's own id (found by resolve-images or in Studio), so the
// client can show them from its first frame without the server looking them up (server/Splash).
const baked = list.every((e) => {
  const decal = decalOf(e.key)
  return decal && images[decal]
})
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
  '\t-- Whether every id below is already the image\'s own (no lookup needed, server/Splash).',
  `\tbaked = ${baked},`,
  `\twordmark = ${id('wordmark')},`,
  `\tglow = ${id('glow')},`,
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
