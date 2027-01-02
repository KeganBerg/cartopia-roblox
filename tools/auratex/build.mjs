// Draws the Lucky Roll auras' particle pictures (client/Auras), so each aura looks like its name:
// maple leaves and cherry petals that tumble as they fall (4x4 flipbooks) here, and the stars, flames,
// lightning, feathers, coins, rings on the ground and light beams in particles.mjs; also the smoke,
// storm and race menu pictures below. Nearly all are drawn white or grey so the game tints them
// (ParticleEmitter.Color); the bubble keeps its own colours.
// Writes build/auratex/<name>.png and build/auratex/list.json for tools/models/upload.mjs
// ("auratex:<name>-<hash>"), and src/shared/AuraTextures.luau with each uploaded id from
// tools/models/assets.json. Run it again after uploading to fill the ids in; until then the game
// draws Roblox's own sparkle/glow pictures instead.
//
//   node tools/auratex/build.mjs

import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { particles } from './particles.mjs'
import { scenes } from './scenes.mjs'
import { garage } from './garage.mjs'
import { wet } from './wet.mjs'
import { lava } from './lava.mjs'
import { road } from './road.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/auratex')
mkdirSync(OUT, { recursive: true })

const svgPng = (svg, size) => sharp(Buffer.from(svg), { density: 72 }).resize(size, size).png({ compressionLevel: 9 }).toBuffer()
// A picture from a function of (x, y) in -1..1 giving [r, g, b, a] in 0..1.
const pixels = (size, f) => {
  const buf = Buffer.alloc(size * size * 4)
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
    const [r, g, b, a] = f(((i + 0.5) / size) * 2 - 1, ((j + 0.5) / size) * 2 - 1)
    const o = (j * size + i) * 4
    buf[o] = Math.round(Math.min(1, Math.max(0, r)) * 255)
    buf[o + 1] = Math.round(Math.min(1, Math.max(0, g)) * 255)
    buf[o + 2] = Math.round(Math.min(1, Math.max(0, b)) * 255)
    buf[o + 3] = Math.round(Math.min(1, Math.max(0, a)) * 255)
  }
  return sharp(buf, { raw: { width: size, height: size, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
}
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
const gauss = (x, w) => Math.exp(-(x / w) * (x / w))
let seed = 11
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

// ── Shapes (in a 100-unit box, stem or base at the bottom) ──────────────────────────────────
// A maple leaf: five pointed lobes, a serrated edge, a notch where the stem meets it.
function maple() {
  const pts = []
  for (let k = 0; k < 360; k++) {
    const t = (k / 360) * Math.PI * 2
    const phi = t // 0 = straight up
    const lobe = Math.pow(Math.abs(Math.cos(2.5 * phi)), 1.5)
    const top = 0.82 + 0.18 * Math.cos(phi)
    const saw = 1 + 0.12 * (Math.abs(((k * 18) / 360) % 1 - 0.5) * 2 - 0.5)
    const r = 44 * (0.4 + 0.6 * lobe) * top * saw
    pts.push([50 + Math.sin(phi) * r, 56 - Math.cos(phi) * r])
  }
  return `M${pts.map((p) => p.map((v) => v.toFixed(2)).join(' ')).join('L')}Z`
}
const MAPLE = maple()
const MAPLE_VEINS = [0, 72, -72, 144, -144].map((d) => {
  const a = (d * Math.PI) / 180, r = d === 0 ? 40 : Math.abs(d) === 72 ? 36 : 22
  return `M50 58 L${(50 + Math.sin(a) * r).toFixed(1)} ${(56 - Math.cos(a) * r).toFixed(1)}`
}).join(' ')
// A cherry petal: wide, with the little notch at its tip.
const PETAL = 'M50 94 C26 78 14 46 24 24 C30 12 40 8 46 12 L50 20 L54 12 C60 8 70 12 76 24 C86 46 74 78 50 94 Z'

// One frame of a flat shape tumbling as it falls: turned `a` round its long axis (squashed
// sideways, the back paler), and rocked a little.
function tumbleFrame(kind, a) {
  const c = Math.cos(a)
  const sx = Math.sign(c || 1) * Math.max(0.08, Math.abs(c))
  const back = c < 0
  const rock = Math.sin(a) * 18
  const id = `g${Math.round(a * 1000)}`
  if (kind === 'leaf') {
    const [c0, c1, vein] = back ? ['#f4f4f4', '#c4c4c4', '#d8d8d8'] : ['#ffffff', '#a8a8a8', '#6e6e6e']
    return `<g transform="translate(128 128) rotate(${rock.toFixed(1)}) scale(${(sx * 2.3).toFixed(3)} 2.3) translate(-50 -54)">
<defs><radialGradient id="${id}" cx="50" cy="52" r="46" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${c0}"/><stop offset=".7" stop-color="${c0}" stop-opacity="1"/><stop offset="1" stop-color="${c1}"/></radialGradient></defs>
<path d="M50 58 L50 96" stroke="#7a7a7a" stroke-width="3" stroke-linecap="round"/>
<path d="${MAPLE}" fill="url(#${id})" stroke="${c1}" stroke-width="1.2" stroke-linejoin="round"/>
<path d="${MAPLE_VEINS}" stroke="${vein}" stroke-width="1.6" stroke-linecap="round" fill="none" opacity=".8"/></g>`
  }
  const [c0, c1] = back ? ['#ffffff', '#dcdcdc'] : ['#ffffff', '#b4b4b4']
  return `<g transform="translate(128 128) rotate(${rock.toFixed(1)}) scale(${(sx * 2.3).toFixed(3)} 2.3) translate(-50 -52)">
<defs><linearGradient id="${id}" x1="0" y1="12" x2="0" y2="94" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${c0}"/><stop offset=".55" stop-color="${c0}"/><stop offset="1" stop-color="${c1}"/></linearGradient></defs>
<path d="${PETAL}" fill="url(#${id})" stroke="${c1}" stroke-width="1" stroke-linejoin="round"/>
<path d="M50 88 L50 40" stroke="${c1}" stroke-width="1.2" opacity=".6"/></g>`
}
// 16 frames in a 4x4 grid (1024 px, 256 a frame), for FlipbookLayout Grid4x4.
async function tumble(kind) {
  const layers = []
  for (let k = 0; k < 16; k++) {
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">${tumbleFrame(kind, (k / 16) * Math.PI * 2)}</svg>`
    layers.push({ input: await svgPng(svg, 256), left: (k % 4) * 256, top: Math.floor(k / 4) * 256 })
  }
  return sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(layers).png({ compressionLevel: 9 }).toBuffer()
}

// Time Slip's clock (client/Auras): the dial, twelve batons (the quarters doubled) between two fine
// rings with a tick for each minute, and a hand to turn over it. The same seen from either side, so
// it reads right however the game lays it on the ground.
const glowing = (body) => `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-50 -50 100 100">
<defs><filter id="b" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="1.3"/></filter></defs>
<g fill="none" stroke="#ffffff" stroke-linecap="round"><g opacity=".6" filter="url(#b)">${body}</g>${body}</g></svg>`
function clockDial() {
  let s = '<circle r="46" stroke-width="1.5"/><circle r="43.6" stroke-width=".5"/><circle r="27" stroke-width=".6"/>'
  for (let i = 0; i < 60; i++) {
    const at = `transform="rotate(${i * 6})"`
    if (i % 15 === 0) s += `<g ${at}><path d="M-1.9 -41 V-30.5 M1.9 -41 V-30.5" stroke-width="2.2"/></g>`
    else if (i % 5 === 0) s += `<path d="M0 -41 V-32.5" stroke-width="2.2" ${at}/>`
    else s += `<path d="M0 -41.6 V-39.6" stroke-width=".7" ${at}/>`
  }
  return glowing(s)
}
// (Turning about the picture's middle. The hour's is short and broad, the minute's long and fine.)
const clockHand = (long, wide) => glowing(`<path d="M0 7 L${-wide} -${long * 0.3} L0 -${long} L${wide} -${long * 0.3} Z" fill="#ffffff" stroke-width=".8" stroke-linejoin="round"/><circle r="${wide * 1.15}" fill="#ffffff" stroke-width=".6"/>`)

// Layered noise for the clouds and smoke below.
function noise2(seedOff) {
  const N = 64, g = []
  seed = 97 + seedOff
  for (let i = 0; i < N * N; i++) g.push(rnd())
  const at = (i, j) => g[((j % N) + N) % N * N + (((i % N) + N) % N)]
  return (x, y) => {
    const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j
    const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
    const a = at(i, j) + (at(i + 1, j) - at(i, j)) * sx
    const b = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * sx
    return a + (b - a) * sy
  }
}
// A railway signal's lens (Night Signal): a dark rim, stepped rings of glass bright in the middle,
// a highlight on top. Greys, so the game's tint colours the glass and keeps the rim dark.
function lens() {
  let rings = ''
  for (const [r, o] of [[32, 0.4], [24, 0.32], [16, 0.25]]) rings += `<circle r="${r}" fill="none" stroke="#8a8a8a" stroke-width="1.6" opacity="${o}"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="-50 -50 100 100">
<defs><radialGradient id="g"><stop offset="0" stop-color="#ffffff"/><stop offset=".6" stop-color="#ffffff"/><stop offset="1" stop-color="#cfcfcf"/></radialGradient><filter id="b"><feGaussianBlur stdDeviation="2.4"/></filter></defs>
<circle r="46" fill="#26282a"/><circle r="43" fill="none" stroke="#6f7376" stroke-width="1.6"/><circle r="38" fill="url(#g)"/>${rings}
<ellipse cx="-9" cy="-20" rx="16" ry="7" fill="#ffffff" opacity=".95" transform="rotate(-20 -9 -20)" filter="url(#b)"/></svg>`
}

// A ring of railway track from above (Night Signal): two rails, thirty sleepers, soft at the edges.
function rails() {
  let ties = ''
  for (let i = 0; i < 30; i++) ties += `<rect x="-1.5" y="-47" width="3" height="16" rx="1" transform="rotate(${i * 12})"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-50 -50 100 100">
<g fill="#6b6259">${ties}</g><g fill="none"><circle r="43.2" stroke="#8d969b" stroke-width="2.2"/><circle r="34.8" stroke="#8d969b" stroke-width="2.2"/><circle r="43.2" stroke="#ffffff" stroke-width=".9"/><circle r="34.8" stroke="#ffffff" stroke-width=".9"/></g></svg>`
}

// A hex bolt, head up, its shank threaded (Free Fall): greys, so the game's tint keeps its shading.
function bolt() {
  let threads = ''
  for (let i = 0; i < 6; i++) threads += `<path d="M-8 ${(-4 + i * 6.4).toFixed(1)} L8 ${(-1 + i * 6.4).toFixed(1)}"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-50 -50 100 100">
<defs><linearGradient id="s" x1="0" x2="1"><stop offset="0" stop-color="#8c8c8c"/><stop offset=".35" stop-color="#ffffff"/><stop offset="1" stop-color="#7a7a7a"/></linearGradient></defs>
<path d="M-8 -10 L8 -10 L8 34 Q8 38 4 38 L-4 38 Q-8 38 -8 34 Z" fill="url(#s)"/><g stroke="#6a6a6a" stroke-width="2.2">${threads}</g>
<path d="M-22 -26 Q-22 -31 -17 -31 L17 -31 Q22 -31 22 -26 L22 -13 Q22 -9 17 -9 L-17 -9 Q-22 -9 -22 -13 Z" fill="url(#s)"/>
<path d="M-8 -31 L-8 -9 M9 -31 L9 -9" stroke="#8a8a8a" stroke-width="1.8"/><path d="M-18 -28 L18 -28" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" opacity=".8"/></svg>`
}

// A chip of broken rock (Free Fall): three facets, lit from the upper left.
function pebble() {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-50 -50 100 100">
<path d="M-30 6 L-19 -21 L6 -30 L28 -13 L31 9 L12 28 L-14 25 Z" fill="#9a9a9a" stroke="#9a9a9a" stroke-width="3" stroke-linejoin="round"/>
<path d="M-19 -21 L6 -30 L28 -13 L4 -5 Z" fill="#ffffff"/><path d="M-30 6 L-19 -21 L4 -5 L-6 12 Z" fill="#d4d4d4"/><path d="M28 -13 L31 9 L12 28 L-6 12 L4 -5 Z" fill="#a6a6a6"/><path d="M-30 6 L-6 12 L12 28 L-14 25 Z" fill="#7c7c7c"/></svg>`
}

// A shoal of little lantern fish seen from over them, swimming up the picture (Lantern Tide: the
// rings round the body wear it, so its two ends join). The same either side of the middle, because a
// ring's far half is seen the other way up. Each: a deep teal back lit along its spine, spots of
// light down its sides, fins like a breath of glass, and an amber lantern out in front.
const lanternfish = (alone) => () => {
  const shoal = [[128, 150, 1.05, 5], [82, 352, 0.72, -7], [170, 470, 0.8, 6], [118, 668, 1, -4], [176, 846, 0.66, 5], [70, 920, 0.6, -5]]
  const all = alone ? [[108, 150, 1.12, 42]] : shoal, tall = alone ? 256 : 1024
  const one = ([x, y, s, turn]) => `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s})">
<g fill="#7ff5ea" opacity=".5"><path d="M-14 -10C-40 -14 -52 6 -46 22C-34 10 -22 8 -14 10Z"/><path d="M14 -10C40 -14 52 6 46 22C34 10 22 8 14 10Z"/><path d="M0 58C-6 74 -22 92 -30 104C-14 102 -4 94 0 84C4 94 14 102 30 104C22 92 6 74 0 58Z"/></g>
<path d="M0 -62C17 -54 24 -30 20 -4C17 22 8 48 0 72C-8 48 -17 22 -20 -4C-24 -30 -17 -54 0 -62Z" fill="url(#back)" stroke="#a8fff5" stroke-width="2.5"/>
<path d="M0 -44V58" stroke="#d8fffa" stroke-width="4" stroke-linecap="round" opacity=".85"/>
<g fill="#eafffc">${[-30, -14, 2, 18, 34].map((q, i) => `<circle cx="${-13 + i * 1.7}" cy="${q}" r="2.6"/><circle cx="${13 - i * 1.7}" cy="${q}" r="2.6"/>`).join('')}</g>
<circle cx="-10" cy="-42" r="4.6" fill="#06222c"/><circle cx="10" cy="-42" r="4.6" fill="#06222c"/>
<path d="M0 -60V-88" stroke="#ffd58a" stroke-width="3"/><circle cy="-94" r="30" fill="url(#lamp)"/><circle cy="-94" r="9.5" fill="#fff6dc"/></g>`
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="${tall}" viewBox="0 0 256 ${tall}">
<defs><linearGradient id="back" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#35c9c4"/><stop offset=".5" stop-color="#128a9c"/><stop offset="1" stop-color="#0c5a78"/></linearGradient>
<radialGradient id="lamp"><stop offset="0" stop-color="#ffcf6b" stop-opacity=".95"/><stop offset=".4" stop-color="#ffb23a" stop-opacity=".45"/><stop offset="1" stop-color="#ffb23a" stop-opacity="0"/></radialGradient>
<filter id="b" x="-20%" y="-5%" width="140%" height="110%"><feGaussianBlur stdDeviation="9"/></filter></defs>
<g opacity=".55" filter="url(#b)">${all.map(one).join('')}</g>${all.map(one).join('')}</svg>`
  return sharp(Buffer.from(svg), { density: 72 }).resize(256, tall).png({ compressionLevel: 9 }).toBuffer()
}

// ── The prize cards' rarity backgrounds (client/RarityBg) ─────────────────────────────────────
// White, so the game tints them each rarity's colour. Every edge is soft (no hard lines), the
// alpha is dithered so the faint outer glow never bands, and each picture fades to nothing well
// inside its square, so a card's rounded corners never show a cut-off edge.
const dithered = (size, f) => {
  let s = 7
  const r = () => (s = (s * 16807) % 2147483647) / 2147483647
  return pixels(size, (x, y) => {
    const [cr, cg, cb, a] = f(x, y)
    return [cr, cg, cb, a + (r() - 0.5) / 255]
  })
}
// A sunburst: soft rays out of a bright middle, fading out towards the rim.
const raysOf = (n, sharp, twist) => () => dithered(512, (x, y) => {
  const d = Math.hypot(x, y)
  const ang = Math.atan2(y, x) + twist * d
  const ray = Math.pow(0.5 + 0.5 * Math.cos(n * ang), sharp)
  const radial = smooth(0, 0.16, d) * (1 - smooth(0.5, 0.97, d)) ** 1.3
  return [1, 1, 1, Math.min(1, ray * radial * 0.95 + 0.25 * gauss(d, 0.22))]
})
// The Searchlight aura's sweep: a beam of light lying on the ground from the middle outward, its far
// end thrown through a barred window.
const lampSweep = () => dithered(512, (x, y) => {
  const d = Math.hypot(x, y)
  const a = Math.atan2(x, -y) / 0.3
  const side = 1 - smooth(0.62, 1, Math.abs(a))
  const along = smooth(0.05, 0.16, d) * (1 - smooth(0.9, 0.98, d)) * (0.62 + 0.38 * smooth(0.45, 0.7, d))
  const barred = smooth(0.5, 0.56, d)
  const bar = Math.min(1, [-0.66, -0.22, 0.22, 0.66].reduce((s, b) => s + gauss(a - b, 0.075), 0) + gauss(d - 0.72, 0.017) + gauss(d - 0.53, 0.014))
  return [1, 1, 1, Math.min(1, side * along * (1 - 0.9 * bar * barred) + 0.7 * gauss(d, 0.07))]
})
// One of its beams in the sky: straight and even all the way along, a bright core in a soft cone.
const towerBeam = () => dithered(128, (x) => [1, 1, 1, Math.min(1, (0.55 * gauss(x, 0.2) + 0.55 * gauss(x, 0.5)) * (1 - smooth(0.7, 0.98, Math.abs(x))))])
// Cracks opening in the ground, lit from under (Gem Vein): nine run out from the middle, forking and
// thinning, each a bright line in a soft glow; clusters of small cut stones sit at some of the ends.
function gemCracks() {
  let seed = 1928
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const lines = [], gems = []
  const run = (x, y, a, len, w, depth) => {
    let n = Math.max(2, Math.round(len / 6))
    const pts = [[x, y]]
    for (let i = 0; i < n; i++) {
      a += (i % 2 ? 1 : -1) * (0.2 + rnd() * 0.45)
      x += Math.cos(a) * len / n; y += Math.sin(a) * len / n
      pts.push([x, y])
      if (depth < 2 && i > 0 && rnd() < 0.5) run(x, y, a + (rnd() < 0.5 ? -1 : 1) * (0.6 + rnd() * 0.5), len * (0.3 + rnd() * 0.2), w * 0.6, depth + 1)
    }
    // (Drawn as a spike: wide at its start, a point at its end.)
    const left = [], right = []
    pts.forEach(([px, py], i) => {
      const [qx, qy] = pts[Math.min(i + 1, pts.length - 1)], [ox, oy] = pts[Math.max(i - 1, 0)]
      const l = Math.hypot(qx - ox, qy - oy) || 1, k = (w * (1 - i / (pts.length - 1)) + 0.12) / 2
      left.push([px - (qy - oy) / l * k, py + (qx - ox) / l * k]); right.unshift([px + (qy - oy) / l * k, py - (qx - ox) / l * k])
    })
    lines.push(`M${[...left, ...right].map((p) => p.map((v) => v.toFixed(2)).join(' ')).join('L')}Z`)
    if (depth === 0 || rnd() < 0.3) gems.push([x, y, 0.7 + rnd() * 0.5, rnd() * 360])
  }
  for (let i = 0; i < 9; i++) run(0, 0, (i / 9) * Math.PI * 2 + (rnd() - 0.5) * 0.25, i % 2 ? 27 + rnd() * 5 : 37 + rnd() * 5, i % 2 ? 1.7 : 2.3, 0)
  const d = lines.join('')
  const stone = ([x, y, s, r]) => `<g transform="translate(${x.toFixed(2)} ${y.toFixed(2)}) rotate(${r.toFixed(0)}) scale(${s.toFixed(2)})"><path d="M-3 0L-1.4 -3.2L1.6 -3L3 .2L1.2 3.2L-1.8 2.8Z" fill="#cfcfcf"/><path d="M-1.4 -3.2L1.6 -3L0 0Z" fill="#fff"/><path d="M-3 0L-1.4 -3.2L0 0Z" fill="#e6e6e6"/><path d="M3 .2L1.2 3.2L0 0Z" fill="#a8a8a8"/></g>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-50 -50 100 100"><defs><filter id="a" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.2"/></filter><filter id="b" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation=".7"/></filter></defs>
<path d="${d}" fill="#fff" stroke="#fff" stroke-width="2.4" filter="url(#a)" opacity=".5"/><path d="${d}" fill="#fff" stroke="#fff" stroke-width=".7" filter="url(#b)" opacity=".8"/><path d="${d}" fill="#fff"/>${gems.map(stone).join('')}</svg>`
}
// A cut stone standing on its point: table, crown and pavilion facets, each a grey of its own, so it
// takes the aura's colours.
function cutGem() {
  const f = (d, c) => `<path d="${d}" fill="${c}" stroke="${c}" stroke-width=".5" stroke-linejoin="round"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-50 -50 100 100">
${f('M-20 -32L20 -32L10 -18L-10 -18Z', '#fff')}${f('M-20 -32L-36 -12L-10 -18Z', '#dcdcdc')}${f('M20 -32L36 -12L10 -18Z', '#c2c2c2')}
${f('M-36 -12L-10 -18L-14 -4Z', '#f4f4f4')}${f('M36 -12L10 -18L14 -4Z', '#9c9c9c')}${f('M-10 -18L10 -18L14 -4L-14 -4Z', '#ececec')}
${f('M-36 -12L-14 -4L0 40Z', '#bdbdbd')}${f('M-14 -4L14 -4L0 40Z', '#dadada')}${f('M14 -4L36 -12L0 40Z', '#8a8a8a')}
<path d="M-20 -32L20 -32L36 -12L0 40L-36 -12Z" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round" opacity=".9"/><path d="M-27 -14L-19 -25" stroke="#fff" stroke-width="3" stroke-linecap="round"/></svg>`
}
// The Night Parade aura's little car, from the side, with the ribbon of light it leaves: greys, so it takes
// the aura's colours.
function toyCar() {
  const wheel = (x) => `<circle cx="${x}" cy="13" r="9" fill="#7d7d7d"/><circle cx="${x}" cy="13" r="5" fill="#fff"/><circle cx="${x}" cy="13" r="1.8" fill="#7d7d7d"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-50 -50 100 100"><defs><linearGradient id="t"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#fff" stop-opacity=".9"/></linearGradient></defs>
<path d="M-48 16C-40 6 -34 3 -24 3L-24 11C-34 10 -40 11 -48 16Z" fill="url(#t)"/>
<path d="M-27 12C-30 3 -25 -3 -17 -4L-12 -5C-9 -15 -3 -19 6 -19C14 -19 18 -14 21 -6L32 -4C40 -2 43 4 42 12Z" fill="#fff"/>
<path d="M-7 -6C-5 -12 -1 -15 4 -15L4 -6ZM7 -15C12 -14 14 -11 16 -6L7 -6Z" fill="#8c8c8c"/>
<path d="M-26 5L41 5" stroke="#cfcfcf" stroke-width="2"/><circle cx="39" cy="1" r="3.4" fill="#fff"/>${wheel(-13)}${wheel(27)}</svg>`
}
// A round glow: bright in the middle, gone well before the edge.
const glow = () => dithered(256, (x, y) => {
  const d = Math.hypot(x, y)
  return [1, 1, 1, Math.min(1, (0.75 * gauss(d, 0.38) + 0.35 * gauss(d, 0.7)) * (1 - smooth(0.62, 0.98, d)))]
})

// ── Station 13's prize card: the Line Zero tunnel (client/SceneBg) ─────────────────────────────
// Three pictures of one round tunnel seen down its middle, all to the same measure: the tunnel is 1
// from its middle to its wall, the track bed lies 0.5 below the middle. The walls and rails run on
// past that (out to VIEW), so the game can cut a piece that fills the whole card. The walls are blurred along the way they rush past, so only what runs the
// tunnel's whole length shows (tiles, cables, rails); the ribs, lamps and sleepers that stream by
// are the game's own (the rib is here, once, and the game draws it at each distance).
const BED = 0.5
const VIEW = 1.3
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t)
const band = (a, b, soft, x) => smooth(a - soft, a + soft, x) * (1 - smooth(b - soft, b + soft, x))
const tunnelWalls = () => {
  const n = noise2(41)
  return pixels(1024, (x0, y0) => {
    const x = x0 * VIEW, y = y0 * VIEW
    const d = Math.max(1e-4, Math.hypot(x, y))
    const onBed = smooth(BED - 0.012, BED + 0.012, y / d)
    // Up the wall: -30 where it meets the bed, 0 level with the middle, 90 overhead.
    const up = (Math.atan2(-y, Math.abs(x)) * 180) / Math.PI
    const grain = n(up * 0.9 + 20, 3) * 0.6 + n(up * 2.7 + 20, 9) * 0.4
    // Bottle green tiles, a cream line, cream tiles gone brown towards the roof, two cables.
    let wall = mix([0.05, 0.24, 0.19], [0.42, 0.36, 0.27], smooth(-1, 1, up))
    wall = mix(wall, [0.8, 0.72, 0.54], band(-3.2, 1.2, 0.8, up))
    wall = mix(wall, [0.15, 0.13, 0.13], smooth(30, 74, up) * 0.85)
    for (const at of [27, 32]) {
      wall = mix(wall, [0.07, 0.07, 0.09], band(at - 1.2, at + 1.2, 0.6, up))
      wall = mix(wall, [0.5, 0.45, 0.36], band(at + 0.5, at + 1, 0.4, up) * 0.5)
    }
    wall = wall.map((v) => v * (0.78 + 0.42 * grain))
    // The bed: u is how far across, from the middle of the track.
    const u = Math.abs((x / Math.max(1e-4, y)) * BED)
    const stones = n(u * 26 + 5, 17) * 0.5 + n(u * 9 + 5, 23) * 0.5
    let bed = [0.17, 0.13, 0.11].map((v) => v * (0.6 + 0.8 * stones))
    bed = mix(bed, [0.33, 0.3, 0.27], band(0.7, 0.9, 0.012, u))
    // Lit by the lamps along the walls, going dark with distance.
    const lamp = 0.62 + 0.75 * gauss(up - 16, 26)
    const col = mix(wall.map((v) => v * lamp), bed, y > 0 ? onBed : 0)
    const far = 0.12 + 0.88 * smooth(0.02, 0.62, d)
    // (A grain of noise, so the dark parts never band.)
    const speck = (rnd() - 0.5) / 160
    return [...col.map((v) => v * far + speck), 1]
  })
}
// The two rails, over the sleepers: steel, lit along the top.
const tunnelRails = () => dithered(1024, (x0, y0) => {
  const x = x0 * VIEW, y = y0 * VIEW
  if (y <= 0.002) return [1, 1, 1, 0]
  const u = Math.abs((x / y) * BED)
  const soft = Math.max(0.006, 0.0016 / y)
  const steel = band(0.33, 0.395, soft, u)
  const top = band(0.345, 0.372, soft, u)
  const v = 0.26 + 0.62 * top
  return [v, v, v * 1.04, steel * smooth(0.03, 0.2, y)]
})
// One iron rib round the wall, open at the bottom where the bed is, lit on the lamps' side.
const tunnelRib = () => dithered(1024, (x, y) => {
  const d = Math.hypot(x, y)
  const up = (Math.atan2(-y, Math.abs(x)) * 180) / Math.PI
  const iron = band(0.885, 0.965, 0.009, d)
  const edge = band(0.89, 0.904, 0.006, d)
  const lit = 0.45 + 0.8 * gauss(up - 16, 24)
  const v = (0.2 + 0.42 * edge) * lit
  return [v * 1.12, v * 1.02, v * 0.88, iron * smooth(-31, -28, up)]
})

// ── Drift smoke (client/DriftFx) ──────────────────────────────────────────────────────────────
// Roblox has no real volume smoke, so each puff is a picture of one: a lumpy cloud lit from
// above, its underside in its own shadow (light marched through the cloud's own thickness), so a
// pile of them reads as a thick, rounded bank of smoke rather than flat grey discs. Drawn grey on
// white so the game tints it (ParticleEmitter.Color) and the world's light shades it
// (LightInfluence). Every edge melts away well inside its square, so no puff shows a cut corner.
const fbmOf = (n) => (x, y, oct = 5) => {
  let v = 0, amp = 0.5, f = 1, sum = 0
  for (let o = 0; o < oct; o++) { v += amp * n(x * f, y * f); sum += amp; amp *= 0.5; f *= 2.03 }
  return v / sum
}
// One puff picture (size px) at age t (0 a new dense puff, 1 thin and wispy as it goes).
function puffPixels(size, t, opts) {
  const { lumps, contrast, peak, seedOff, lift, fade } = opts
  const n = fbmOf(noise2(seedOff))
  const w = fbmOf(noise2(seedOff + 5))
  const D = new Float32Array(size * size)
  const grow = 1 + 0.18 * t
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
    const x = ((i + 0.5) / size) * 2 - 1, y = ((j + 0.5) / size) * 2 - 1
    let body = 0
    for (const [lx, ly, lr] of lumps) body = Math.max(body, gauss(Math.hypot(x - lx * grow, y + lift - ly * grow), lr * grow))
    // Billowing detail that rolls over as it ages (domain warped noise, shifted with t).
    const wx = x * 2.2 + 1.6 * (w(x * 1.7 + 3, y * 1.7 + t * 0.9) - 0.5)
    const wy = y * 2.2 + 1.6 * (w(x * 1.7 - t * 0.7, y * 1.7 + 7) - 0.5)
    const detail = n(wx * 1.8 + 11, wy * 1.8 + 5 - t * 1.3)
    const c = Math.min(1, Math.max(0, (detail - 0.5) * 1.4 + 0.5))
    let d = body * (0.6 + 0.75 * c)
    // (Gone by 0.9 of the way to the edge: a flipbook's frames sit side by side, and mipmapping
    // would otherwise bleed one frame's rim into the next as a hard line.)
    d *= 1 - smooth(0.5, 0.9, Math.hypot(x, y))
    // Sat high in its square and see-through at the bottom: a puff low on the road is cut by it in a
    // hard straight line (Roblox particles don't fade into what they touch), so the cloud is drawn
    // above the particle's middle and whatever of it dips below the road is already clear.
    d *= 1 - smooth(fade[0], fade[1], y)
    D[j * size + i] = d
  }
  const at = (i, j) => (i < 0 || j < 0 || i >= size || j >= size) ? 0 : D[j * size + i]
  const buf = Buffer.alloc(size * size * 4)
  const lo = 0.1 + 0.25 * t, hi = lo + 0.6
  let s = 23 + seedOff
  const r = () => (s = (s * 16807) % 2147483647) / 2147483647
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
    const d = D[j * size + i]
    // Light from above and a touch to the left: how much cloud lies between here and the sky.
    let depth = 0
    for (let k = 1; k <= 16; k++) depth += at(Math.round(i - k * size * 0.006), Math.round(j - k * size * 0.02))
    const lit = Math.exp(-depth * 0.13)
    // Thin edges glow with light passing through; the thick middle stays a soft grey.
    const shade = (1 - contrast + contrast * lit) * (0.92 + 0.08 * (1 - smooth(0.3, 0.9, d)))
    const a = smooth(lo, hi, d) * peak * (1 - 0.45 * t) + (r() - 0.5) / 255
    const o = (j * size + i) * 4
    const g = Math.round(Math.min(1, shade) * 255)
    buf[o] = g; buf[o + 1] = g; buf[o + 2] = Math.min(255, g + 3)
    buf[o + 3] = Math.round(Math.min(1, Math.max(0, a)) * 255)
  }
  return sharp(buf, { raw: { width: size, height: size, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
}
// Lumps of one puff: a rounded heap, fuller at the bottom, like smoke rolling off a tyre.
function lumpsOf(seedBase, count) {
  seed = seedBase
  const out = [[0, 0.06, 0.62]]
  for (let k = 0; k < count; k++) {
    const a = rnd() * Math.PI * 2, d = 0.25 + rnd() * 0.3
    out.push([Math.cos(a) * d, Math.sin(a) * d * 0.8 + 0.04, 0.3 + rnd() * 0.14])
  }
  return out
}
// The thick billows: 16 frames (4x4, 256 px each) of one puff ageing, played once over each
// particle's life (FlipbookMode OneShot): dense and rounded, then rolling open, then wisps.
async function smokeBillow() {
  const lumps = lumpsOf(301, 8)
  const layers = []
  for (let k = 0; k < 16; k++) {
    layers.push({ input: await puffPixels(256, k / 15, { lumps, contrast: 0.5, peak: 1, seedOff: 40, lift: 0.14, fade: [0.1, 0.65] }), left: (k % 4) * 256, top: Math.floor(k / 4) * 256 })
  }
  return sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(layers).png({ compressionLevel: 9 }).toBuffer()
}
// An aura's puff of smoke or cloud: the same ageing billow, but whole and round, sat in the middle of
// its square (it hangs in the air, no road cuts it).
async function puff() {
  const lumps = lumpsOf(733, 7).map(([x, y, r]) => [x * 0.9, y * 0.85, r * 0.86])
  const layers = await Promise.all(Array.from({ length: 16 }, async (_, k) => ({ input: await puffPixels(256, k / 15, { lumps, contrast: 0.28, peak: 1, seedOff: 80, lift: 0, fade: [2, 3] }), left: (k % 4) * 256, top: Math.floor(k / 4) * 256 })))
  return sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(layers).png({ compressionLevel: 9 }).toBuffer()
}
// The lingering haze the billows leave hanging: one broad, softer, lower-contrast cloud.
const smokeHaze = () => puffPixels(256, 0.35, { lumps: lumpsOf(517, 6).map(([x, y, r]) => [x * 1.1, y * 0.7, r * 1.05]), contrast: 0.3, peak: 0.75, seedOff: 60, lift: 0.3, fade: [-0.3, 0.25] })

// ── The tornado (client/Storms) ───────────────────────────────────────────────────────────────
// The funnel is a stack of camera-facing Beams, and Roblox lays a picture down a beam (its top at
// Attachment0, its bottom at Attachment1). So these are worked out with x along the beam (it tiles)
// and y across it, and downBeam turns them. Drawn grey on white; the game tints them.
const downBeam = (size, fn) => pixels(size, (x, y) => fn(y, x))

// Noise that repeats every px across and py down (whole numbers).
const tileNoise = (off, px, py) => {
  const N = 64, g = []
  seed = 97 + off
  for (let i = 0; i < N * N; i++) g.push(rnd())
  const mod = (a, m) => ((a % m) + m) % m
  const at = (i, j) => g[mod(j, py) % N * N + (mod(i, px) % N)]
  return (x, y) => {
    const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j
    const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
    const a = at(i, j) + (at(i + 1, j) - at(i, j)) * sx
    const b = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * sx
    return a + (b - a) * sy
  }
}
const tileFbm = (off, px, py, oct = 5) => {
  const ns = Array.from({ length: oct }, (_, o) => tileNoise(off + o * 7, px * 2 ** o, py * 2 ** o))
  return (x, y) => {
    let v = 0, amp = 0.5, sum = 0
    for (let o = 0; o < oct; o++) { v += amp * ns[o](x * px * 2 ** o, y * py * 2 ** o); sum += amp; amp *= 0.55 }
    return v / sum
  }
}
// The funnel's body: a turning column of cloud seen side on. Its bands wind round it (wider spaced
// in the middle, bunching at the sides, as on anything round), it's darker down its sides, and its
// edges are torn and soft.
const stormFunnel = () => {
  const bands = tileFbm(700, 1, 5, 4), fine = tileFbm(760, 2, 12, 4), edge = tileFbm(800, 2, 3, 4), lumps = tileFbm(840, 2, 6, 5)
  return downBeam(512, (x, y) => {
    const u = (x + 1) / 2
    const th = Math.asin(Math.max(-1, Math.min(1, y / 0.94))) / Math.PI + 0.5 // round the near side, 0..1
    const turn = th * 0.9 + u // (a whole turn of slant each tile)
    const b = bands(u, turn), f = fine(u, turn)
    // (Cloud boiling in the bands, so they read as cloud and not as brush strokes.)
    const l = lumps(u + th * 0.35, th * 1.2 + 0.15 * b)
    const v = smooth(0.3, 0.7, b * 0.32 + f * 0.08 + l * 0.6)
    const round = 0.66 + 0.34 * Math.sqrt(Math.max(0, 1 - y * y))
    const light = 1 - 0.1 * y // (a touch brighter on one side)
    const g = (0.46 + 0.54 * v) * round * light
    const e = 0.82 + 0.17 * (edge(u, y > 0 ? 0.25 : 0.75) - 0.5) * 2.4
    const a = 1 - smooth(e - 0.2, e, Math.abs(y))
    return [g, g, g * 1.01, a]
  })
}
// Wisps of cloud and dust streaming round outside it.
const stormSwirl = () => {
  const bands = tileFbm(900, 1, 5, 5), gap = tileFbm(960, 1, 3, 3)
  return downBeam(512, (x, y) => {
    const u = (x + 1) / 2
    const th = Math.asin(Math.max(-1, Math.min(1, y / 0.98))) / Math.PI + 0.5
    const turn = th * 0.7 + u
    const v = smooth(0.42, 0.68, bands(u, turn)) * smooth(0.25, 0.55, gap(u, th * 0.8))
    const g = 0.78 + 0.22 * v
    const a = v * (1 - smooth(0.4, 0.95, Math.abs(y)))
    return [g, g, g, Math.min(1, a * 1.1)]
  })
}
// The storm cloud from below: arms of cloud winding in to the middle, lumpy, lighter in the gaps,
// melting away before its square's edge.
const stormCloud = () => {
  const lump = fbmOf(noise2(1100)), warp = fbmOf(noise2(1160))
  return pixels(1024, (x, y) => {
    const d = Math.hypot(x, y), a0 = Math.atan2(y, x)
    const wind = a0 + 2.6 * Math.log(d + 0.16)
    const cx = Math.cos(wind) * d, cy = Math.sin(wind) * d
    const w = warp(cx * 3 + 9, cy * 3 + 4, 4)
    const arms = 0.5 + 0.5 * Math.sin(3 * wind + 5 * (w - 0.5))
    const l = lump(cx * 5 + 20 + w, cy * 5 + 20, 6)
    // (Lumps the wind hasn't smeared, over the arms: a boiling base, not a painted spiral.)
    const m = lump(x * 7 + 3 + 0.8 * w, y * 7 + 3 - 0.8 * w, 6)
    const v = smooth(0.24, 0.76, 0.2 * arms * smooth(0.05, 0.3, d) + 0.3 * l + 0.5 * m)
    const g = 0.5 + 0.5 * v
    const rim = 0.88 + 0.26 * (0.5 * l + 0.5 * m - 0.5)
    const al = (1 - smooth(rim - 0.36, rim, d)) * 0.96
    return [g, g * 1.005, g * 1.02, al]
  })
}
// The storm seen from the side: a thunderhead heaped up on a dark flat base, lit from above, its
// anvil trailing off both ways. x along it, y up it (its base at the bottom).
const stormBank = async () => {
  const W = 1024, H = 512
  const n = fbmOf(noise2(1300))
  seed = 4711
  // Billows, the far ones first: each a ball of cloud lit from above and to the left, its edge
  // broken up, laid over the ones behind it. Highest in the middle; the base cut off flat.
  const lumps = []
  for (let k = 0; k < 150; k++) {
    const x = (rnd() * 2 - 1) * 1.62, tall = 0.62 * Math.exp(-((x / 0.9) ** 2)) + 0.16
    const f = k / 150 // (0 the back, tallest .. 1 the front, along the base)
    const r = (0.1 + rnd() * 0.13) * (1 - 0.4 * Math.abs(x) / 1.62)
    lumps.push([x, 0.1 + tall * (1 - f) * (0.7 + 0.3 * rnd()), r, f])
  }
  const G = new Float32Array(W * H), A = new Float32Array(W * H)
  for (const [lx, ly, lr, f] of lumps) {
    const i0 = Math.max(0, Math.floor((lx - lr * 1.5 + 2) / 4 * W)), i1 = Math.min(W - 1, Math.ceil((lx + lr * 1.5 + 2) / 4 * W))
    const jOf = (y) => (1.05 - y) / 1.15 * H
    const j0 = Math.max(0, Math.floor(jOf(ly + lr * 1.5))), j1 = Math.min(H - 1, Math.ceil(jOf(ly - lr * 1.5)))
    for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
      const x = ((i + 0.5) / W) * 4 - 2, y = 1.05 - (j + 0.5) / H * 1.15
      const e = n(x * 9 + 40, y * 9 + 40 + f * 3, 5) - 0.5
      const dx = (x - lx) / lr, dy = (y - ly) / lr, d = Math.hypot(dx, dy) - e * 0.9
      if (d >= 1.1) continue
      const a = 1 - smooth(0.62, 1.08, d)
      const light = 0.5 + 0.34 * dy - 0.16 * dx + 0.5 * e
      const g = (0.36 + 0.5 * smooth(-0.1, 1.05, light)) * (0.62 + 0.38 * smooth(0.02, 0.6, y))
      const o = j * W + i
      G[o] = G[o] + (g - G[o]) * (A[o] > 0.01 ? a : 1)
      A[o] = a + A[o] * (1 - a)
    }
  }
  const buf = Buffer.alloc(W * H * 4)
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const o = j * W + i, x = ((i + 0.5) / W) * 4 - 2, y = 1.05 - (j + 0.5) / H * 1.15
    const cut = smooth(0, 0.14, y + 0.08 * (n(x * 4, 3) - 0.5)) * (1 - smooth(1.5, 1.92, Math.abs(x)))
    const v = Math.round(Math.min(1, G[o] * 1.12) * 255)
    buf[o * 4] = v; buf[o * 4 + 1] = v; buf[o * 4 + 2] = Math.min(255, v + 3); buf[o * 4 + 3] = Math.round(A[o] * cut * 255)
  }
  return sharp(buf, { raw: { width: W, height: H, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
}
// Rain hanging under the storm, far off: soft streaks (x runs down it), thick and thin.
const stormRain = () => {
  const thick = tileFbm(1200, 1, 5, 4), fine = tileFbm(1260, 2, 40, 3)
  return downBeam(512, (x, y) => {
    const u = (x + 1) / 2, v = (y + 1) / 2
    const k = 0.35 + 0.65 * smooth(0.25, 0.75, thick(u, v)), f = 0.6 + 0.4 * fine(u, v)
    return [1, 1, 1, k * f * (1 - smooth(0.45, 0.98, Math.abs(y)))]
  })
}

// Coast to Coast's weather (client/CoastFall), many to a picture so a few hundred particles make a
// downpour: rain as thin streaks bright at the foot, snow as soft flakes, and one drop's splash.
const spots = (seed) => { let v = seed; const r = () => (v = (v * 16807) % 2147483647) / 2147483647; for (let i = 0; i < 9; i++) r(); return r }
const svg512 = (body, defs = '') => sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><defs>${defs}</defs>${body}</svg>`)).png({ compressionLevel: 9 }).toBuffer()
// (Thinning out towards every side, so no picture's square ever shows in the crowd.)
const loose = (r) => { const a = r() * Math.PI * 2, d = 225 * r() ** 0.8; return [256 + Math.cos(a) * d, 256 + Math.sin(a) * d] }
const coastRain = () => {
  const r = spots(4021), at = []
  let body = ''
  while (at.length < 15) {
    const [x, mid] = loose(r), long = 90 + 120 * r(), wide = 3.2 + 3.2 * r(), y = Math.min(Math.max(mid - long / 2, 6), 500 - long)
    if (!at.every((a) => Math.abs(a - x) > 9)) continue
    at.push(x)
    body += `<path d="M${x.toFixed(1)} ${y.toFixed(1)}L${(x + wide / 2).toFixed(1)} ${(y + long * 0.94).toFixed(1)}Q${x.toFixed(1)} ${(y + long * 1.02).toFixed(1)} ${(x - wide / 2).toFixed(1)} ${(y + long * 0.94).toFixed(1)}Z" fill="url(#s)" opacity="${(0.6 + 0.4 * r()).toFixed(2)}"/>`
  }
  return svg512(body, '<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".7"/><stop offset="1" stop-color="#fff"/></linearGradient>')
}
const coastSnow = () => {
  const r = spots(977), at = []
  while (at.length < 17) {
    const [x, y] = loose(r), size = 4.5 + 8 * r() ** 2
    if (at.every(([a, b, c]) => Math.hypot(a - x, b - y) > c + size + 22)) at.push([x, y, size])
  }
  return svg512(at.map(([x, y, size]) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${(size * 1.25).toFixed(1)}" fill="url(#f)"/>`).join(''), '<radialGradient id="f"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#fff" stop-opacity=".92"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>')
}
// A low soft burst of spray with a few drops thrown off it, its foot on the picture's foot.
const coastSplash = () => {
  const r = spots(61)
  let body = '<ellipse cx="256" cy="452" rx="150" ry="30" fill="#fff" opacity=".5" filter="url(#b)"/><path d="M130 452Q170 380 176 300Q214 372 236 392Q250 320 262 236Q282 330 294 388Q326 360 346 292Q348 380 384 452Z" fill="#fff" opacity=".55" filter="url(#b)"/>'
  for (let i = 0; i < 9; i++) {
    const a = (i / 8 - 0.5) * 2, far = 190 + 150 * r()
    body += `<ellipse cx="${(256 + Math.sin(a) * far).toFixed(1)}" cy="${(456 - Math.cos(a) * far).toFixed(1)}" rx="${(8 + 6 * r()).toFixed(1)}" ry="${(12 + 8 * r()).toFixed(1)}" fill="#fff" opacity=".9"/>`
  }
  return svg512(body, '<filter id="b" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="9"/></filter>')
}

// The glow round a stroke of lightning: bright down the middle, all along it.
const stormGlow = () => downBeam(128, (x, y) => [1, 1, 1, Math.min(1, gauss(y, 0.12) + 0.45 * gauss(y, 0.42)) * (1 - smooth(0.8, 1, Math.abs(y)))])

// A tyre's track in the snow (client/SnowTracks), lying along a Trail: x along it (it tiles) and y
// across. Two shoulders of slanted lugs and a ribbed middle pressed blue-grey, and the snow pushed up
// white on either side.
const tyreTrack = () => {
  const grain = tileFbm(1720, 6, 6, 4), edge = tileFbm(1790, 7, 2, 3)
  return downBeam(256, (x, y) => {
    const u = (x + 1) / 2, v = (y + 1) / 2, w = Math.abs(y) + 0.07 * (edge(u, v) - 0.5), g = grain(u, v) - 0.5
    const tri = (t) => Math.abs((((t % 1) + 1) % 1) * 2 - 1) // 0 to 1 and back, once a lug
    const lug = smooth(0.38, 0.58, tri(u * 8 + Math.abs(y) * 1.6 + (y > 0 ? 0.5 : 0))) * smooth(0.24, 0.3, w)
    const rib = smooth(0.35, 0.6, tri(u * 16 + 0.25)) * (1 - smooth(0.17, 0.22, w)) * smooth(0.03, 0.06, w)
    const deep = 1 - smooth(0.58, 0.66, w), press = deep * (0.42 + 0.5 * Math.max(lug, rib) + 0.25 * g)
    const lip = smooth(0.58, 0.72, w) * (1 - smooth(0.74, 0.97, w)) * (0.7 + 0.6 * g)
    const shade = [0.66, 0.75, 0.85], white = [0.98, 0.99, 1], k = deep
    return [...shade.map((s, i) => white[i] + (s - white[i]) * Math.min(1, k * (0.55 + press * 0.6))), Math.max(deep * (0.55 + 0.45 * press), lip * 0.85)]
  })
}

// ── Exhaust flame (client/Exhaust) ────────────────────────────────────────────────────────────
// A tongue of fire shot out of a pipe, lying down a beam: the pipe at the top, the tip at the bottom.
// Tight at the mouth, swelling, then torn into licks that thin away. White where it's hottest (down
// the middle, by the pipe), greyer towards its edges, so a tint reads as hot inside and deep outside.
const backfire = () => pixels(512, (x, y) => {
  const h = (y + 0.94) / 1.86 // 0 at the pipe, 1 at the tip
  if (h <= 0 || h >= 1) return [1, 1, 1, 0]
  const sway = 0.2 * h * Math.sin(h * 7.3 + 0.6) * h
  const wide = 0.13 + 0.4 * smooth(0, 0.3, h) * (1 - 0.86 * smooth(0.3, 1, h))
  const q = Math.abs(x - sway) / wide
  // Licks drawn out along the way it's going: tight across, long down.
  const torn = (fireNoise(x * 4.2 + 7, h * 1.7) - 0.5) * 1.7 + (fireNoise(x * 9.5 + 31, h * 3.4 + 9) - 0.5) * 0.9
  const heat = 1 - q + torn * smooth(0.04, 0.6, h) * 1.05 - 0.5 * smooth(0.55, 1, h)
  const a = smooth(0, 0.42, heat) * smooth(0, 0.035, h) * (1 - smooth(0.86, 1, h)) * (1 - smooth(0.8, 0.97, Math.abs(x)))
  const g = 0.5 + 0.5 * smooth(0.18, 0.8, heat - 0.35 * h)
  return [g, g, g, a]
})
// The same fire looking down the pipe: a hot heart, licks thrown out raggedly all round it and torn away.
const backflare = () => pixels(256, (x, y) => {
  const d = Math.hypot(x, y), t = Math.atan2(y, x)
  // (Noise read round a circle, so it joins up.)
  const lick = fireNoise(Math.cos(t) * 1.5 + 11 + x * 0.9, Math.sin(t) * 1.5 + 5 + y * 0.9) * 0.55 + fireNoise(Math.cos(t) * 3.4 + 31 - d, Math.sin(t) * 3.4 + 17 + d) * 0.45
  const reach = 0.62 + 0.42 * smooth(0.3, 0.72, lick)
  const heat = 1 - d / reach
  const inside = heat + 0.5 * (fireNoise(x * 3.3 + 40, y * 3.3 + 8) - 0.5)
  const a = smooth(0, 0.5, heat) * (1 - smooth(0.8, 0.98, d))
  const g = 0.5 + 0.5 * smooth(0.3, 0.75, inside)
  return [g, g, g, a]
})
// Smooth noise, a few layers deep (0..1).
function fireNoise(x, y) {
  const at = (i, j) => { const v = Math.sin(i * 127.1 + j * 311.7) * 43758.5453; return v - Math.floor(v) }
  let v = 0, amp = 0.55, sum = 0
  for (let o = 0; o < 4; o++) {
    const i = Math.floor(x), j = Math.floor(y), u = x - i, w = y - j
    const s = u * u * (3 - 2 * u), t = w * w * (3 - 2 * w)
    v += amp * ((at(i, j) * (1 - s) + at(i + 1, j) * s) * (1 - t) + (at(i, j + 1) * (1 - s) + at(i + 1, j + 1) * s) * t)
    sum += amp; amp *= 0.5; x = x * 2 + 17.3; y = y * 2 + 5.1
  }
  return v / sum
}

// ── Heat haze (client/HeatHaze) ───────────────────────────────────────────────────────────────
// The mirage low over a hot road: long thin slivers of bright sky that run together, soft above and
// below (x runs along the beam and tiles; y across it), so stacked bands read as one shimmering pool.
const hazeRoad = () => {
  const long = tileFbm(1400, 5, 4, 3), fine = tileFbm(1460, 11, 9, 3), pool = tileFbm(1540, 3, 1, 2), sway = tileFbm(1500, 4, 1, 2)
  return downBeam(512, (x, y) => {
    const u = (x + 1) / 2, w = y + 0.3 * (sway(u, 0.25) - 0.5), v = (w + 1) / 2
    const s = smooth(0.32, 0.72, 0.65 * long(u, v) + 0.35 * fine(u, v))
    // (Pools with gaps between them, pinching out at their ends: never one ruled line across.)
    // (Well filled in: at first it was a fifth as full, and nobody could see it. Studio, 2026-12-26.)
    const p = 0.45 + 0.55 * smooth(0.3, 0.62, pool(u, 0.5)), wide = 0.4 + 0.55 * p
    return [1, 1, 1, (0.5 + 0.5 * s) * p * (1 - smooth(0.25 * p, wide, Math.abs(w))) * (1 - smooth(0.75, 1, Math.abs(y)))]
  })
}
// A breath of rising hot air: a few soft wavering strands, gone well before the picture's edge.
const hazeAir = () => {
  const strand = fbmOf(noise2(1600)), warp = fbmOf(noise2(1660))
  return dithered(256, (x, y) => {
    const wx = x + 0.34 * (warp(y * 2.1 + 9, x * 0.8 + 3, 3) - 0.5)
    const s = smooth(0.3, 0.66, strand(wx * 9 + 20, y * 1.3 + 20 + wx * 0.6, 2)) * (0.7 + 0.3 * strand(x * 3 + 5, y * 3 + 5, 2))
    const d = Math.hypot(x * 1.15, y)
    return [1, 1, 1, (0.14 + 0.86 * s) * (1 - smooth(0.2, 0.94, d))]
  })
}

// Ground fog (client/GroundFog, client/FogLight): four billows on one sheet, each its own shape. Broad and
// soft, thick in the middle and melting right away; only slow swells in them (fine wisps read as smoke
// up close, and as smears when they're drawn big).
const fogBank = () => {
  const cells = [0, 1, 2, 3].map((k) => ({ warp: fbmOf(noise2(2100 + k * 40)), body: fbmOf(noise2(2110 + k * 40)) }))
  return dithered(1024, (X, Y) => {
    const cx = X < 0 ? 0 : 1, cy = Y < 0 ? 0 : 1, { warp, body } = cells[cy * 2 + cx]
    const x = X * 2 + 1 - 2 * cx, y = Y * 2 + 1 - 2 * cy, d = Math.hypot(x, y)
    const wx = x + 0.5 * (warp(x * 1.1 + 9, y * 1.1 + 4, 2) - 0.5), wy = y + 0.5 * (warp(x * 1.1 + 40, y * 1.1 + 21, 2) - 0.5)
    const b = body(wx * 1.5 + 20, wy * 1.6 + 13, 3)
    const a = (1 - smooth(0.12, 0.95, d + 0.5 * (b - 0.5))) * (0.55 + 0.45 * smooth(0.3, 0.7, b))
    // (Lit from above: its upper side a little paler.)
    const g = 0.93 + 0.22 * (b - body(wx * 1.5 + 20, (wy - 0.2) * 1.6 + 13, 3)) - 0.05 * y
    return [g, g, g, a * (1 - smooth(0.8, 0.97, Math.max(Math.abs(x), Math.abs(y))))]
  })
}

// A puff of storm cloud for particles: lumpy and thin, thickest in the middle, its edge melting right
// away (smokehaze has a lit rim, which reads as bubbles when they're this big).
const stormPuff = () => {
  const n = fbmOf(noise2(1500))
  return pixels(256, (x, y) => {
    const l = n(x * 2.2 + 11, y * 2.2 + 7, 5), m = n(x * 4.5 + 31, y * 4.5 + 3, 4)
    const d = Math.hypot(x, y) + 0.55 * (l - 0.5)
    const g = 0.72 + 0.28 * smooth(0.3, 0.7, 0.6 * l + 0.4 * m - 0.12 * y)
    return [g, g, g * 1.01, 0.85 * (1 - smooth(0.05, 0.85, d)) * (0.55 + 0.45 * smooth(0.3, 0.65, m)) * (1 - smooth(0.8, 0.98, Math.hypot(x, y)))]
  })
}

// ── The floor under a car's picture (client/CarStand: the race menu's cars) ──────────────────
// The ground a parked car stands on, seen as Thumb.pose sees the car (26 degrees of view, 11
// degrees down, its nose 34 degrees to the left): its shadow, dark under the sills and soft all
// round, and for a race a painted grid slot round it in a pool of light. The picture's window is the car's
// footprint (from tyre to tyre) times STAND_W by STAND_H, so the game fits it under any car.
const STAND_W = 2.4, STAND_H = 4
const standView = (() => {
  const yaw = (-34 * Math.PI) / 180, pitch = (11 * Math.PI) / 180, dist = 14.5, at = [0, 0.75, 0]
  const dir = [Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch)]
  const f = dir.map((v) => -v)
  const l = Math.hypot(f[2], f[0])
  const right = [-f[2] / l, 0, f[0] / l]
  const up = [right[1] * f[2] - right[2] * f[1], right[2] * f[0] - right[0] * f[2], right[0] * f[1] - right[1] * f[0]]
  const from = at.map((v, i) => v + dir[i] * dist)
  const see = (x, z) => {
    const v = [x - from[0], -from[1], z - from[2]]
    const d = v[0] * f[0] + v[1] * f[1] + v[2] * f[2]
    return [(v[0] * right[0] + v[1] * right[1] + v[2] * right[2]) / d, (v[0] * up[0] + v[1] * up[1] + v[2] * up[2]) / d]
  }
  const c = [see(1, 1.8), see(-1, 1.8), see(1, -1.8), see(-1, -1.8)]
  const xs = c.map((p) => p[0]), ys = c.map((p) => p[1])
  const mid = [(Math.min(...xs) + Math.max(...xs)) / 2, (Math.min(...ys) + Math.max(...ys)) / 2]
  const half = [((Math.max(...xs) - Math.min(...xs)) / 2) * STAND_W, ((Math.max(...ys) - Math.min(...ys)) / 2) * STAND_H]
  // The spot on the ground at (x, y) of the picture (-1..1, y down), or null above the horizon.
  return (x, y) => {
    const px = mid[0] + x * half[0], py = mid[1] - y * half[1]
    const d = [0, 1, 2].map((i) => f[i] + right[i] * px + up[i] * py)
    if (d[1] > -0.002) return null
    const t = -from[1] / d[1]
    return [from[0] + d[0] * t, from[2] + d[2] * t]
  }
})()
const standShade = (gx, gz) => {
  // How far outside the car's outline (a rounded box).
  const qx = Math.abs(gx) - 0.62, qz = Math.abs(gz) - 1.62
  const out = Math.hypot(Math.max(qx, 0), Math.max(qz, 0)) + Math.min(Math.max(qx, qz), 0) - 0.34
  return Math.min(1, 0.9 * (1 - smooth(-0.3, 0.3, out)) + 0.42 * (1 - smooth(-0.2, 1.15, out)))
}
// The picture never ends in an edge: it fades out round its rim.
const standRim = (x, y) => (1 - smooth(0.72, 0.99, Math.abs(x))) * (1 - smooth(0.68, 0.99, Math.abs(y)))
const carShade = () => dithered(512, (x, y) => {
  const g = standView(x, y)
  return [0.02, 0.027, 0.05, g ? standShade(...g) * standRim(x, y) * 0.8 : 0]
})
const gridSlot = (turn) => () => dithered(1024, (x0, y) => {
  const x = x0 * turn
  let c = 0, a = 0
  for (let k = 0; k < 9; k++) {
    const g = standView(x + (((k % 3) - 1) / 3) * (2 / 1024), y + ((Math.floor(k / 3) - 1) / 3) * (2 / 1024))
    if (!g) continue
    const [gx, gz] = g
    const ax = Math.abs(gx)
    const bar = ax < 1.46 && gz > 2.4 && gz < 2.58 ? 1 : 0
    const side = ax > 1.31 && ax < 1.46 && gz <= 2.5 ? smooth(-2.4, 1.2, gz) : 0
    const paint = Math.max(bar, side) * 0.85
    const pool = 0.34 * (1 - smooth(0, 1, Math.hypot(x, y) / 0.96))
    const white = paint + pool * (1 - paint)
    const dark = standShade(gx, gz) * 0.85
    // The shadow falls over the paint.
    c += white * (1 - dark)
    a += dark + white * (1 - dark)
  }
  c /= 9
  a /= 9
  const rim = standRim(x, y)
  const v = a > 0 ? c / a : 1
  return [v, v, v + (1 - v) * 0.04, a * rim]
})

// grid: frames per side, for a flipbook.
const TEXTURES = [
  { key: 'leaf', grid: 4, make: () => tumble('leaf') },
  { key: 'petal', grid: 4, make: () => tumble('petal') },
  // Everything else the auras throw (particles.mjs).
  ...Object.entries(particles(sharp)).map(([key, t]) => ({ key, ...t })),
  { key: 'puff', grid: 4, make: puff },
  { key: 'lampsweep', make: lampSweep },
  { key: 'towerbeam', make: towerBeam },
  { key: 'clockdial', make: () => svgPng(clockDial(), 512) },
  { key: 'lens', make: () => svgPng(lens(), 128) },
  { key: 'rails', make: () => svgPng(rails(), 512) },
  { key: 'lanternfish', make: lanternfish(false) },
  { key: 'lanternfishone', make: lanternfish(true) }, // (one, for its button)
  { key: 'clockhour', make: () => svgPng(clockHand(25, 2.7), 512) },
  { key: 'clockminute', make: () => svgPng(clockHand(38, 1.7), 512) },
  { key: 'gemcracks', make: () => svgPng(gemCracks(), 1024) },
  { key: 'cutgem', make: () => svgPng(cutGem(), 256) },
  { key: 'toycar', make: () => svgPng(toyCar(), 256) },
  { key: 'bolt', make: () => svgPng(bolt(), 256) },
  { key: 'pebble', make: () => svgPng(pebble(), 256) },
  { key: 'rays', make: raysOf(12, 1.6, 0) },
  { key: 'raysfine', make: raysOf(20, 4, 0.3) },
  { key: 'glow', make: glow },
  { key: 'tunnelwalls', make: tunnelWalls },
  { key: 'tunnelrails', make: tunnelRails },
  { key: 'tunnelrib', make: tunnelRib },
  // The other secrets' moving scenes (scenes.mjs).
  ...Object.entries(scenes({ sharp, svgPng, pixels, dithered, smooth, gauss, noise2, band, mix, BED, VIEW })).map(([key, make]) => ({ key, make })),
  ...Object.entries(garage({ sharp })).map(([key, make]) => ({ key, make })),
  { key: 'smoke', grid: 4, make: smokeBillow },
  { key: 'smokehaze', make: smokeHaze },
  { key: 'tyretrack', make: tyreTrack },
  { key: 'hazeroad', make: hazeRoad },
  { key: 'hazeair', make: hazeAir },
  { key: 'fogbank', make: fogBank },
  { key: 'backfire', make: backfire },
  { key: 'backflare', make: backflare },
  { key: 'stormfunnel', make: stormFunnel },
  { key: 'stormswirl', make: stormSwirl },
  { key: 'stormcloud', make: stormCloud },
  { key: 'stormrain', make: stormRain },
  { key: 'coastrain', make: coastRain },
  { key: 'coastsnow', make: coastSnow },
  { key: 'coastsplash', make: coastSplash },
  { key: 'stormbank', make: stormBank },
  { key: 'stormglow', make: stormGlow },
  { key: 'stormpuff', make: stormPuff },
  { key: 'carshade', make: carShade },
  // Puddles, spray and rain on car glass (wet.mjs).
  ...Object.entries(wet({ pixels, downBeam, tileFbm, fbmOf, noise2, smooth })).map(([key, make]) => ({ key, make })),
  // Flowing lava and the shade at the foot of a wall (lava.mjs).
  ...Object.entries(lava({ pixels, tileFbm, smooth })).map(([key, make]) => ({ key, make })),
  // A town road's wear, and what lies in its gutter (road.mjs, laid by shared/RoadDetail).
  ...Object.entries(road({ sharp, tileFbm, fbmOf, noise2, smooth })).map(([key, make]) => ({ key, make })),
  // (Shown twice as wide as it's tall: half the height is all it needs.)
  { key: 'gridslot', make: async () => sharp(await gridSlot(1)()).resize(1024, 512, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer() },
  { key: 'gridslotr', make: async () => sharp(await gridSlot(-1)()).resize(1024, 512, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer() },
  // The race places, photographed by places.mjs (client/RaceMenu's cards).
  ...readdirSync(join(HERE, 'art')).filter((f) => /^place_\w+\.webp$/.test(f)).sort()
    .map((f) => ({ key: f.slice(0, -5), make: () => sharp(join(HERE, 'art', f)).png({ compressionLevel: 9 }).toBuffer() })),
]

const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const list = []
const lines = [
  '--!strict',
  '-- Generated by tools/auratex/build.mjs (the auras\' particle pictures); do not edit.',
  '-- id is 0 until tools/models/upload.mjs uploads it; client/Auras then draws Roblox\'s own',
  '-- pictures instead. grid: frames per side of a flipbook (FlipbookLayout Grid4x4).',
  '',
  'return {',
]
let uploaded = 0
for (const t of TEXTURES) {
  if (process.env.ONLY && !t.key.startsWith(process.env.ONLY)) continue // (just looking: see below)
  const png = await t.make()
  const hash = createHash('sha1').update(png).digest('hex').slice(0, 8)
  const file = `${t.key}.png`
  writeFileSync(join(OUT, file), png)
  const name = `${t.key}-${hash}`
  list.push({ key: t.key, name, file })
  const decal = assets[`auratex:${name}`]
  const id = decal ? images[decal] ?? decal : 0
  if (id) uploaded++
  lines.push(`\t${t.key} = { id = ${id}${t.grid ? `, grid = ${t.grid}` : ''} },`)
}
lines.push('}', '')
if (process.env.ONLY) process.exit(0) // (pictures drawn to look at; the lists are left as they are)
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))
writeFileSync(join(ROOT, 'src/shared/AuraTextures.luau'), lines.join('\n'))
console.log(`${TEXTURES.length} aura pictures, ${uploaded} uploaded`)
