// Draws the Catacombs' stacked-bone picture (shared/Catacombs boneWall: the faces of the bone
// banks, Kegan 2026-12-18 "bones need a detail pass"): courses of long bones seen end-on, the way
// the Paris ossuary's walls are stacked. Round and double-knuckled ends in old ivory, each shaded
// as a knob, some cut through to the hollow; deep shadow between them, a little grime. Tiles
// seamlessly both ways. Writes tools/models/props/boneends.png (kept in the repo; build.mjs lists
// it in props.json for upload as Catalog.TEXTURES.cata_boneends).
//
//   node tools/models/props/draw.mjs

import { writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')

const N = 1024
let seed = 7
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }

// Value noise that wraps at N (for grime and the bone's surface).
function noise(cells, s) {
  const g = Array.from({ length: cells * cells }, () => rnd())
  return (x, y) => {
    const fx = (x / N) * cells, fy = (y / N) * cells
    const x0 = Math.floor(fx), y0 = Math.floor(fy)
    const tx = fx - x0, ty = fy - y0
    const at = (i, j) => g[((j % cells + cells) % cells) * cells + ((i % cells + cells) % cells)]
    const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
    return (at(x0, y0) * (1 - sx) + at(x0 + 1, y0) * sx) * (1 - sy) + (at(x0, y0 + 1) * (1 - sx) + at(x0 + 1, y0 + 1) * sx) * sy
  }
}
const n1 = noise(8), n2 = noise(32), n3 = noise(48)

// The ends, course by course, packed tight the way the ossuary's builders stacked them: each course
// a run of ends of mixed sizes touching or overlapping their neighbours, the course wandering up
// and down a little; behind and between them, the deeper bones' ends, smaller and in shadow, so
// the gaps read as more bones, not as black. (Kegan, 2026-12-21: the first picture, rows of evenly
// spaced dots on black, glowing yellow, "don't look that good".)
const ends = []
let y = 0
const rows = []
while (y < N - 30) {
  const rAvg = 30 + rnd() * 14
  rows.push({ y: y + rAvg, rAvg })
  y += rAvg * 1.72
}
// (Rows stretched to fill the height exactly, so the picture wraps top to bottom.)
const stretch = N / y
for (const row of rows) {
  const yc = row.y * stretch
  const list = []
  let x = 0
  while (x < N) {
    const r = row.rAvg * (0.72 + rnd() * 0.5)
    list.push({ x: x + r, r })
    x += r * 2 - 2 - rnd() * 6
  }
  const k = N / x // (a whole run round, so it wraps left to right)
  const wave = rnd() * Math.PI * 2
  for (const e of list) {
    const kind = rnd()
    ends.push({
      x: e.x * k, y: yc + Math.sin((e.x * k / N) * Math.PI * 2 * 2 + wave) * 5 + (rnd() - 0.5) * 7, r: e.r * Math.min(1.08, k),
      lobes: kind < 0.38, hollow: kind > 0.94, broken: false,
      tone: 0.72 + rnd() * 0.28, warm: rnd(), tilt: (rnd() - 0.5) * 0.7, front: true, z: rnd() * 4,
    })
  }
}
// The deeper ends, between and behind.
for (let k = 0; k < 1400; k++) {
  ends.push({ x: rnd() * N, y: rnd() * N, r: 9 + rnd() * 12, lobes: rnd() < 0.3, hollow: false, broken: false,
    tone: 0.5 + rnd() * 0.18, warm: rnd(), tilt: (rnd() - 0.5) * 1.2, front: false, z: -40 + rnd() * 4 })
}

// Each pixel: the end nearest the eye there (its bulge counts, so neighbours meet in a natural
// crease), its colour, and how much it overhangs (for the shadow it throws on what's behind).
const zbuf = new Float32Array(N * N).fill(-1e9)
const col3 = new Float32Array(N * N * 3)
const front = new Float32Array(N * N)
for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
  // Soil and dark between everything.
  const g = 0.7 + 0.5 * n2(i, j)
  const o = j * N + i
  col3[o * 3] = 0.075 * g; col3[o * 3 + 1] = 0.062 * g; col3[o * 3 + 2] = 0.048 * g
}
for (const e of ends) {
  const R = Math.ceil(e.r * 1.05) + 1
  const ca = Math.cos(e.tilt), sa = Math.sin(e.tilt)
  for (let dj = -R; dj <= R; dj++) for (let di = -R; di <= R; di++) {
    const u = di * ca + dj * sa, v = -di * sa + dj * ca
    let d
    if (e.lobes) {
      const a = Math.hypot((u - e.r * 0.38) / (e.r * 0.6), v / (e.r * 0.8))
      const b = Math.hypot((u + e.r * 0.38) / (e.r * 0.6), v / (e.r * 0.8))
      d = Math.min(a, b)
    } else {
      d = Math.hypot(u / e.r, v / (e.r * 0.92))
    }
    if (d >= 1) continue
    const nz = Math.sqrt(Math.max(0, 1 - d * d))
    const zz = e.z + nz * e.r * 0.5
    const i = ((Math.round(e.x) + di) % N + N) % N, j = ((Math.round(e.y) + dj) % N + N) % N
    const o = j * N + i
    if (zz <= zbuf[o]) continue
    zbuf[o] = zz
    // A knob lit from above-left, its rim falling off into the crease.
    const nx = u / e.r, ny = v / e.r
    const light = clamp(0.42 + 0.58 * (-nx * 0.32 - ny * 0.5 + nz * 0.75))
    const rim = 1 - smooth(0.7, 1, d) * 0.6
    // Old bone: porous, pitted, worn; greyed ivory, a few browner, never bright yellow.
    const pores = 1 - smooth(0.6, 0.85, n3(i * 3.1, j * 3.1)) * 0.08
    const surf = (0.9 + 0.12 * (n1(i, j) - 0.5)) * pores
    let k = light * rim * surf * e.tone
    const base = [0.78 + e.warm * 0.05, 0.73 + e.warm * 0.02, 0.62 - e.warm * 0.07]
    let c = base.map((q) => q * k)
    if (e.hollow) {
      const h = Math.hypot(u, v) / (e.r * 0.26)
      if (h < 1) c = c.map((q) => q * (0.45 + 0.5 * smooth(0.3, 1, h)))
    }
    // Grime in blotches, and soot.
    const dirt = smooth(0.45, 0.9, n1(i, j)) * 0.28
    c = c.map((q) => q * (1 - dirt))
    col3[o * 3] = c[0]; col3[o * 3 + 1] = c[1]; col3[o * 3 + 2] = c[2]
    front[o] = e.front ? 1 : 0
  }
}
// The front ends' shadow on the deeper ones (down and to the right, soft).
const blurred = await sharp(Buffer.from(front.map((f) => f * 255)), { raw: { width: N, height: N, channels: 1 } }).blur(7).raw().toBuffer()
const buf = Buffer.alloc(N * N * 3)
for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
  const o = j * N + i
  let sh = 1
  if (!front[o]) {
    const si = ((i - 5) % N + N) % N, sj = ((j - 7) % N + N) % N
    sh = 1 - (blurred[sj * N + si] / 255) * 0.5
  }
  for (let q = 0; q < 3; q++) buf[o * 3 + q] = Math.round(clamp(col3[o * 3 + q] * sh) * 255)
}
const png = await sharp(buf, { raw: { width: N, height: N, channels: 3 } }).png({ compressionLevel: 9 }).toBuffer()
writeFileSync(join(HERE, 'boneends.png'), png)
console.log('wrote tools/models/props/boneends.png')
