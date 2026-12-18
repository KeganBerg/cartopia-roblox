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

const N = 512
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

// The ends, course by course: each course a row of knobs of about one size, staggered.
const ends = []
const COURSES = 9
for (let c = 0; c < COURSES; c++) {
  const yc = (c + 0.5) * (N / COURSES)
  // (A whole number of ends to a course, evenly spaced, so it wraps with no seam.)
  const n = 9 + Math.floor(rnd() * 3)
  const pitch = N / n
  const x0 = rnd() * pitch
  for (let k = 0; k < n; k++) {
    const r = pitch / 2 - 0.5 - rnd() * 3
    const kind = rnd()
    ends.push({
      x: x0 + k * pitch + (rnd() - 0.5) * 2, y: yc + (rnd() - 0.5) * 6, r,
      // Double-knuckled (a femur's condyles: two lobes side by side), round, or cut to the hollow.
      lobes: kind < 0.4, hollow: kind > 0.9,
      tone: 0.75 + rnd() * 0.25, warm: rnd(), tilt: (rnd() - 0.5) * 0.6,
    })
  }
}

const buf = Buffer.alloc(N * N * 3)
for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
  // The shadow between the bones: dark, faintly earthy.
  const g = 0.75 + 0.5 * n2(i, j)
  let col = [0.13 * g, 0.105 * g, 0.075 * g]
  let best = null, bestD = 1e9
  for (const e of ends) {
    // (Wrapped distance, so the picture tiles.)
    let dx = i - e.x, dy = j - e.y
    dx -= Math.round(dx / N) * N; dy -= Math.round(dy / N) * N
    if (Math.abs(dx) > 70 || Math.abs(dy) > 70) continue
    const ca = Math.cos(e.tilt), sa = Math.sin(e.tilt)
    const u = dx * ca + dy * sa, v = -dx * sa + dy * ca
    let d
    if (e.lobes) {
      // Two lobes and a notch between them.
      const a = Math.hypot((u - e.r * 0.4) / (e.r * 0.58), v / (e.r * 0.78))
      const b = Math.hypot((u + e.r * 0.4) / (e.r * 0.58), v / (e.r * 0.78))
      d = Math.min(a, b)
    } else {
      d = Math.hypot(u / e.r, v / (e.r * 0.9))
    }
    if (d < 1 && d < bestD) { bestD = d; best = { e, u, v, d } }
  }
  if (best) {
    const { e, u, v, d } = best
    // A knob lit from above-left: bright on the upper side, falling off to a dark rim.
    const nx = u / e.r, ny = v / e.r
    const nz = Math.sqrt(Math.max(0, 1 - Math.min(1, d * d)))
    const light = clamp(0.5 + 0.5 * (-nx * 0.3 - ny * 0.45 + nz * 0.8))
    const rim = 1 - smooth(0.78, 1, d) * 0.55
    const surf = 0.9 + 0.1 * n3(i, j) + 0.08 * (n1(i, j) - 0.5)
    let k = light * rim * surf * e.tone
    // Old ivory, some yellowed, some greyer.
    const base = [0.92 + e.warm * 0.05, 0.85 + e.warm * 0.02, 0.69 - e.warm * 0.08]
    col = base.map((c) => c * k)
    // A cut end: the hollow marrow, a dark ring with a lip.
    if (e.hollow) {
      const h = Math.hypot(u, v) / (e.r * 0.24)
      if (h < 1) col = col.map((c) => c * (0.45 + 0.4 * smooth(0.5, 1, h)))
    }
    // Soot and grime in blotches (from torches), darker low down.
    const dirt = smooth(0.55, 0.85, n1(i * 1.7, j * 1.7)) * 0.35
    col = col.map((c) => c * (1 - dirt))
  }
  const o = (j * N + i) * 3
  for (let q = 0; q < 3; q++) buf[o + q] = Math.round(clamp(col[q]) * 255)
}
const png = await sharp(buf, { raw: { width: N, height: N, channels: 3 } }).png({ compressionLevel: 9 }).toBuffer()
writeFileSync(join(HERE, 'boneends.png'), png)
console.log('wrote tools/models/props/boneends.png')
