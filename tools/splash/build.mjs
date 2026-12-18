// Turns the web game's loading screen art (scripts/splash/build.mjs and public/splash/ in the web
// repo) into images Roblox can show, for the loading screen (src/first/LoadingScreen.luau):
//   - the "Cartopia" wordmark, from the web's own outline (scripts/splash/wordmark.path)
//   - the street behind the car (tools/splash/art, rendered from the web game's own models)
//   - every car's hero render, and its paint layer: the render's own pixels inside the paint mask,
//     which Roblox tints with ImageColor3 the way the web multiplies the player's paint over it
//   - the dark edge the web puts round the screen
//   - the soft round shadow under the car (the web's radial gradient)
//   - a sharper copy of the street for big screens, cut into tiles, as Roblox shows an
//     image at most 1024 pixels on a side (the loading screen lays them over the 1024 one)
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

// The web's inset shadow round the screen (box-shadow: inset 0 0 18vmin rgba(10,16,40,.45)).
function vignetteSvg() {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><defs><filter id="b" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="40"/></filter></defs><rect x="-60" y="-60" width="632" height="632" fill="none" stroke="rgba(10,16,40,.45)" stroke-width="150" filter="url(#b)"/></svg>`
}

// The web's car shadow: radial-gradient(closest-side, rgba(10,14,30,.6), transparent) in an
// ellipse.
function shadowSvg() {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="128"><defs><radialGradient id="g" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#0a0e1e" stop-opacity=".6"/><stop offset="1" stop-color="#0a0e1e" stop-opacity="0"/></radialGradient></defs><ellipse cx="256" cy="64" rx="256" ry="64" fill="url(#g)"/></svg>`
}

const list = []
async function emit(key, image) {
  const png = await image.png({ compressionLevel: 9 }).toBuffer()
  const hash = createHash('sha256').update(png).digest('hex').slice(0, 16)
  const file = `${key}-${hash}.png`
  writeFileSync(join(OUT, file), png)
  list.push({ key, name: `${key}-${hash}`, file })
}

// Cuts a big picture into cols x rows tiles of at most 1024 pixels, each overlapping its
// neighbours by a few pixels so no seam shows. Records where each sits, as shares of the whole.
const tiles = {}
const OVERLAP = 3
async function emitTiles(key, buffer, cols, rows) {
  const { width: W, height: H } = await sharp(buffer).metadata()
  tiles[key] = []
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      const x0 = Math.max(0, Math.floor((c * W) / cols) - OVERLAP)
      const y0 = Math.max(0, Math.floor((r * H) / rows) - OVERLAP)
      const x1 = Math.min(W, Math.ceil(((c + 1) * W) / cols) + OVERLAP)
      const y1 = Math.min(H, Math.ceil(((r + 1) * H) / rows) + OVERLAP)
      const n = r * cols + c + 1
      const tile = sharp(buffer).extract({ left: x0, top: y0, width: x1 - x0, height: y1 - y0 }).resize(1024, 1024, { fit: 'inside', withoutEnlargement: true })
      await emit(`${key}-t${n}`, tile)
      tiles[key].push({ key: `${key}-t${n}`, x: x0 / W, y: y0 / H, w: (x1 - x0) / W, h: (y1 - y0) / H })
    }
  }
}

await emit('wordmark', sharp(Buffer.from(wordmarkSvg())))
await emit('vignette', sharp(Buffer.from(vignetteSvg())))
await emit('shadow', sharp(Buffer.from(shadowSvg())))
// The street behind the player's car (tools/splash/art/street-day.webp, see street.py there):
// once as one picture, and twice the size in four tiles for big screens.
const STREET = join(HERE, 'art/street-day.webp')
// Measured on the render with the Hot Shot in its spot (street.py car) against the one without.
const STREET_CAR = { x: 0.4021, bottom: 0.8496, w: 0.1527 }
await emit('street', sharp(STREET).resize(1024, 1024, { fit: 'inside' }))
await emitTiles('street', await sharp(STREET).png().toBuffer(), 2, 2)
const cars = readdirSync(join(web, 'public/splash'))
  .map((f) => f.match(/^hero-([a-z0-9]+)-mask\.webp$/)?.[1])
  .filter(Boolean)
  .sort()
const size = {}
for (const id of cars) {
  const hero = sharp(join(web, 'public/splash', `hero-${id}.webp`)).ensureAlpha()
  const { data, info } = await hero.clone().raw().toBuffer({ resolveWithObject: true })
  const mask = await sharp(join(web, 'public/splash', `hero-${id}-mask.webp`)).ensureAlpha().resize(info.width, info.height, { fit: 'fill' }).raw().toBuffer()
  const paint = Buffer.alloc(data.length)
  for (let i = 0; i < data.length; i += 4) {
    paint[i] = data[i]
    paint[i + 1] = data[i + 1]
    paint[i + 2] = data[i + 2]
    paint[i + 3] = Math.round((data[i + 3] * mask[i + 3]) / 255)
  }
  size[id] = [info.width, info.height]
  await emit(`car-${id}`, hero)
  await emit(`paint-${id}`, sharp(paint, { raw: { width: info.width, height: info.height, channels: 4 } }))
}
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
// The image inside each uploaded decal, where tools/models/resolve-images.mjs has found it.
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const imageOf = (decal) => (decal ? images[decal] ?? decal : 0)
const id = (key) => imageOf(assets[`splash:${list.find((e) => e.key === key).name}`])
const lines = [
  '--!strict',
  '-- Generated by tools/splash/build.mjs from the web game\'s loading screen art; do not edit.',
  '-- Image ids (0 until tools/models/upload.mjs uploads them; the loading screen then draws its own',
  `-- stand-ins). SEASON is the one baked into Shared.Models.Catalog.`,
  '',
  'return {',
  `\tSEASON = "${season}",`,
  `\twordmark = ${id('wordmark')},`,
  `\tvignette = ${id('vignette')},`,
  `\tshadow = ${id('shadow')},`,
  `\tstreet = ${id('street')},`,
  '\t-- Where the Hot Shot sits in the street picture (shares of its width and height): its middle,',
  '\t-- the bottom of its wheels and its width. Other cars scale against it by their render width.',
  `\tstreetCar = { x = ${STREET_CAR.x}, bottom = ${STREET_CAR.bottom}, w = ${STREET_CAR.w} },`,
  '\tstreetAspect = 16 / 9,',
  '\t-- A sharper copy of the street for big screens: tiles laid over the picture of the same',
  '\t-- name, each at x, y and w by h as shares of the whole.',
  '\ttiles = {',
  ...Object.entries(tiles).map(([k, ts]) => `\t\t["${k}"] = { ${ts.map((t) => `{ id = ${id(t.key)}, x = ${+t.x.toFixed(5)}, y = ${+t.y.toFixed(5)}, w = ${+t.w.toFixed(5)}, h = ${+t.h.toFixed(5)} }`).join(', ')} },`),
  '\t},',
  '\t-- Each car\'s hero render and paint layer, and the render\'s size in pixels.',
  '\tcars = {',
  ...cars.map((c) => `\t\t${c} = { car = ${id(`car-${c}`)}, paint = ${id(`paint-${c}`)}, w = ${size[c][0]}, h = ${size[c][1]} },`),
  '\t},',
  '}',
  '',
]
writeFileSync(join(ROOT, 'src/first/SplashImages.luau'), lines.join('\n'))
console.log(`${list.length} splash images for ${season}, ${list.filter((e) => assets[`splash:${e.name}`]).length} uploaded`)
