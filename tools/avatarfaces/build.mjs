// Draws the townspeople's faces and tee prints (client/TownLife's Roblox-style figures): eight
// faces in the blocky-avatar style (dark eyes with a catchlight, a smile, a grin, a wink, rosy
// cheeks...) that sit on the head as a Decal, and four prints for the front of a tee (a star, a
// lightning bolt, a heart and a little car), drawn white so Decal.Color3 tints them.
// All are our own drawings.
// Writes build/avatarfaces/<key>.png and build/avatarfaces/list.json for tools/models/upload.mjs
// ("avatarface:<key>-<hash>"), and src/shared/AvatarFaces.luau with each uploaded id from
// tools/models/assets.json. Run it again after uploading to fill the ids in; until then a face is
// drawn from small parts instead (and tees go without a print).
//
//   node tools/avatarfaces/build.mjs

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/avatarfaces')
mkdirSync(OUT, { recursive: true })

const SIZE = 256
const svgPng = (body) =>
  sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${SIZE}" height="${SIZE}" viewBox="0 0 256 256">${body}</svg>`), { density: 72 })
    .resize(SIZE, SIZE)
    .png({ compressionLevel: 9 })
    .toBuffer()

// ── Faces ────────────────────────────────────────────────────────────────────────────────────
// Roblox lays a face picture over the whole front of the head, so the features keep to the
// middle (eyes about 40% down, the mouth about 62%), where the head's front is flattest.
const INK = '#0d0b0a'
const eye = (x, y, rx = 11, ry = 17) => `<ellipse cx="${x}" cy="${y}" rx="${rx + 3.5}" ry="${ry + 3.5}" fill="#fff" fill-opacity="0.9"/><ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${INK}"/><ellipse cx="${x + 3.5}" cy="${y - 7}" rx="3.6" ry="4.6" fill="#fff"/>`
const eyes = (y = 104, gap = 27) => eye(128 - gap, y) + eye(128 + gap, y)
const closed = (x, y) => `<path d="M${x - 13} ${y + 5} Q${x} ${y - 11} ${x + 13} ${y + 5}" stroke="${INK}" stroke-width="7" fill="none" stroke-linecap="round"/>`
const smile = (w = 30, d = 16, y = 150) => `<path d="M${128 - w} ${y} Q128 ${y + d * 2} ${128 + w} ${y}" stroke="${INK}" stroke-width="7" fill="none" stroke-linecap="round"/>`
const blush = (y = 140) => `<ellipse cx="80" cy="${y}" rx="13" ry="7" fill="#f28b82" opacity="0.75"/><ellipse cx="176" cy="${y}" rx="13" ry="7" fill="#f28b82" opacity="0.75"/>`
const FACES = {
  // The everyday smile.
  smile: eyes() + smile(),
  // A wide open grin, teeth showing.
  grin: eyes() + `<path d="M92 146 Q128 150 164 146 Q160 188 128 188 Q96 188 92 146 Z" fill="${INK}"/><path d="M98 149 Q128 153 158 149 L156 160 Q128 163 100 160 Z" fill="#fff"/><path d="M110 178 Q128 168 146 178 Q138 186 128 186 Q118 186 110 178 Z" fill="#e57373"/>`,
  // Easygoing: eyes half under their lids, a lopsided smile.
  chill: `<g>${eye(101, 106, 11, 14)}${eye(155, 106, 11, 14)}</g><path d="M86 96 L116 96 M140 96 L170 96" stroke="${INK}" stroke-width="7" stroke-linecap="round"/><path d="M104 156 Q132 170 156 148" stroke="${INK}" stroke-width="7" fill="none" stroke-linecap="round"/>`,
  // A wink.
  wink: eye(101, 104) + closed(155, 104) + smile(28, 15),
  // Eyes shut with joy and a big open laugh.
  joy: closed(101, 104) + closed(155, 104) + `<path d="M96 144 Q128 146 160 144 Q156 184 128 184 Q100 184 96 144 Z" fill="${INK}"/><path d="M110 174 Q128 162 146 174 Q138 182 128 182 Q118 182 110 174 Z" fill="#e57373"/>`,
  // Freckles over the cheeks.
  freckle: eyes() + smile(26, 13) + [[78, 132], [88, 140], [72, 142], [168, 132], [178, 140], [184, 130]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.4" fill="#a1674a"/>`).join(''),
  // Confident: raised brows and a sideways smirk.
  cool: eyes(108) + `<path d="M84 82 L116 78 M140 78 L172 82" stroke="${INK}" stroke-width="7" stroke-linecap="round"/><path d="M110 156 Q140 166 160 146" stroke="${INK}" stroke-width="7" fill="none" stroke-linecap="round"/>`,
  // Bashful: rosy cheeks and a small smile.
  shy: eyes() + blush() + smile(18, 10, 154),
}

// ── Tee prints (white, tinted by the game) ────────────────────────────────────────────────────
const WHITE = '#ffffff'
const star = (cx, cy, R, r) => {
  const pts = []
  for (let k = 0; k < 10; k++) {
    const a = -Math.PI / 2 + (k * Math.PI) / 5
    const rr = k % 2 ? r : R
    pts.push(`${(cx + Math.cos(a) * rr).toFixed(1)},${(cy + Math.sin(a) * rr).toFixed(1)}`)
  }
  return pts.join(' ')
}
const TEES = {
  'tee-star': `<polygon points="${star(128, 134, 96, 42)}" fill="${WHITE}" stroke-linejoin="round"/>`,
  'tee-bolt': `<path d="M150 22 L64 142 L118 142 L98 234 L192 106 L136 106 Z" fill="${WHITE}" stroke="${WHITE}" stroke-width="6" stroke-linejoin="round"/>`,
  'tee-heart': `<path d="M128 224 C 44 160 20 116 40 76 C 60 38 108 40 128 78 C 148 40 196 38 216 76 C 236 116 212 160 128 224 Z" fill="${WHITE}"/>`,
  // A little coupe, side on: body, cabin with its windows cut out, two wheels.
  'tee-car': `<mask id="m"><rect width="256" height="256" fill="#fff"/><path d="M102 122 Q114 104 132 104 L143 104 L143 122 Z M153 104 L163 104 Q178 106 188 122 L153 122 Z" fill="#000"/><circle cx="72" cy="172" r="10" fill="#000"/><circle cx="190" cy="172" r="10" fill="#000"/></mask><g mask="url(#m)"><path d="M22 160 Q22 132 50 128 L86 124 Q104 92 132 90 L164 90 Q186 92 204 122 L224 126 Q238 130 238 150 L238 164 Q238 170 230 170 L30 170 Q22 170 22 160 Z" fill="${WHITE}"/><circle cx="72" cy="172" r="25" fill="${WHITE}"/><circle cx="190" cy="172" r="25" fill="${WHITE}"/></g>`,
}

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const list = []
const lines = [
  '--!strict',
  "-- Generated by tools/avatarfaces/build.mjs (the townspeople's faces and tee prints); do not edit.",
  "-- id is 0 until tools/models/upload.mjs uploads it; client/TownLife then draws a face from parts",
  '-- (and leaves the tee plain).',
  '',
  'return {',
]
let uploaded = 0
async function emit(group, table) {
  lines.push(`\t${group} = {`)
  for (const [key, body] of Object.entries(table)) {
    const png = await svgPng(body)
    const hash = createHash('sha1').update(png).digest('hex').slice(0, 8)
    const file = `${key}.png`
    writeFileSync(join(OUT, file), png)
    const name = `${key}-${hash}`
    list.push({ key, name, file })
    const decal = assets[`avatarface:${name}`]
    const id = decal ? images[decal] ?? decal : 0
    if (id) uploaded++
    lines.push(`\t\t${JSON.stringify(key.replace(/^tee-/, ''))} = ${id},`.replace(/"([a-z]+)" =/, '$1 ='))
  }
  lines.push('\t},')
}
await emit('faces', FACES)
await emit('tees', TEES)
lines.push('}', '')
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))
writeFileSync(join(ROOT, 'src/shared/AvatarFaces.luau'), lines.join('\n'))
console.log(`avatar faces: ${list.length} pictures, ${uploaded} uploaded`)
