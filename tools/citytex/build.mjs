// Draws the city buildings' window pictures (client/Facades.dress): what each style of building
// (shared/Facades.STYLES) looks like from across the street or across the city, one tile of 4 windows
// across and 8 floors up (16 by 16 for the lit windows at night). They're drawn from the very pieces the game builds up close
// (tools/citytex/pieces.luau), looked at straight on, so the windows, sills, balconies, blinds and
// furniture stand where the real ones will when you come near.
//
//   day    what stands in the wall: glass with the sky in it, frames, sills and rooms. Clear where
//          the wall is, but for its shadows, so the building's own colour and brick or stone shows.
//   night  the lit windows alone, with a little of their light spilling on the wall round them
//
// Writes build/citytex/<style>-<day|night>.png and build/citytex/list.json for
// tools/models/upload.mjs ("citytex:<name>-<hash>"), and src/shared/CityTextures.luau with each
// uploaded id from tools/models/assets.json. Run it again after uploading to fill the ids in; until
// then the buildings wear the web game's plain windows.
//
//   node tools/citytex/build.mjs          (needs luau on PATH)

import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/citytex')
mkdirSync(OUT, { recursive: true })

// Drawn PX pixels a window across and a floor up (half that at night); the pictures are half what is
// drawn.
let PX = 256, M = PX * 8, H = 0

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))
const mod = (a, n) => ((a % n) + n) % n
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255)
const hash = (x, y, s) => { let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(s, 1274126177); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
// Smooth noise, 0 to 1, wrapping every nx by ny cells.
const noise = (u, v, nx, ny, s) => {
  const x = u * nx, y = v * ny, i = Math.floor(x), j = Math.floor(y), e = (t) => t * t * (3 - 2 * t), a = e(x - i), b = e(y - j)
  const g = (p, q) => hash(mod(p, nx), mod(q, ny), s)
  return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b
}
// A box blur that wraps at the picture's edges (so do the tiles).
function blur(src, n, m, r) {
  const mid = new Float32Array(src.length), out = new Float32Array(src.length), k = 1 / (2 * r + 1)
  for (let y = 0; y < m; y++) { let s = 0; for (let x = -r; x <= r; x++) s += src[y * n + mod(x, n)]; for (let x = 0; x < n; x++) { mid[y * n + x] = s * k; s += src[y * n + mod(x + r + 1, n)] - src[y * n + mod(x - r, n)] } }
  for (let x = 0; x < n; x++) { let s = 0; for (let y = -r; y <= r; y++) s += mid[mod(y, m) * n + x]; for (let y = 0; y < m; y++) { out[y * n + x] = s * k; s += mid[mod(y + r + 1, m) * n + x] - mid[mod(y - r, m) * n + x] } }
  return out
}

const world = JSON.parse(execFileSync('luau', [join(HERE, 'pieces.luau')], { encoding: 'utf8', maxBuffer: 1 << 28 }))

function draw(rows, number, kind) {
  const across = kind === 'day' ? world.across : world.glowAcross
  PX = kind === 'day' ? 256 : 128; H = kind === 'day' ? world.h : world.glowH; M = Math.round(H / world.cell) * PX
  const N = PX * across, px = M / H
  const pieces = rows.map(([n, x, y, z, w, h, d, c, t, k, lit, s, m]) => ({ n, x, y, z, w, h, d, c: rgb(c), t, k, lit: lit && rgb(lit), ball: s === 'Ball', m, front: z + d / 2 }))
  // (A wall behind it all: hair-thin gaps are left between some pieces at a face's foot and top.)
  pieces.push({ n: 'Wall', x: world.glowAcross * world.cell / 2, y: H / 2, z: 3.5, w: world.glowAcross * world.cell, h: H, d: 0, c: [1, 1, 1], k: 0.7, front: -1 })
  pieces.sort((a, b) => a.front - b.front)
  const top = new Int32Array(N * M).fill(-1), height = new Float32Array(N * M), panes = [] // (see-through ones, over the rest)
  pieces.forEach((p, i) => {
    if (p.t != null) { panes.push(p); return }
    const x0 = Math.max(0, Math.round((p.x - p.w / 2) * px)), x1 = Math.min(N, Math.round((p.x + p.w / 2) * px))
    const y0 = Math.max(0, Math.round((H - p.y - p.h / 2) * px)), y1 = Math.min(M, Math.round((H - p.y + p.h / 2) * px))
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
      if (p.ball) { const a = (2 * (x - x0 + 0.5)) / (x1 - x0) - 1, b = (2 * (y - y0 + 0.5)) / (y1 - y0) - 1; if (a * a + b * b > 1) continue }
      top[y * N + x] = i; height[y * N + x] = p.front
    }
  })
  // Light from the upper left: what stands out throws a soft shadow down and to the right, and the
  // corners set back are a little darker.
  if (kind === 'night') return night(pieces, top, N)
  const shade = new Float32Array(N * M)
  const around = blur(blur(height, N, M, 14), N, M, 14)
  const STEPS = 22
  for (let y = 0; y < M; y++) for (let x = 0; x < N; x++) {
    const i = y * N + x, h0 = height[i]
    let dark = 0
    for (let s = 1; s <= STEPS; s++) {
      const r = s * 3, up = height[mod(y - r, M) * N + mod(x - Math.round(r * 0.55), N)] - h0
      dark = Math.max(dark, clamp((up * px - r * 1.05) / 14))
    }
    const ao = clamp((around[i] - h0) * 0.16, 0, 0.35)
    shade[i] = (1 - 0.5 * dark) * (1 - ao)
    // A bright upper edge and a dark lower one where the wall steps.
    const above = height[mod(y - 2, M) * N + x], below = height[mod(y + 2, M) * N + x]
    shade[i] *= 1 + 0.1 * clamp(h0 - above, 0, 1) - 0.16 * clamp(h0 - below, 0, 1)
  }
  // The glass, per pixel: which pane is over it.
  const over = new Int32Array(N * M).fill(-1)
  panes.forEach((p, i) => {
    const x0 = Math.max(0, Math.round((p.x - p.w / 2) * px)), x1 = Math.min(N, Math.round((p.x + p.w / 2) * px))
    const y0 = Math.max(0, Math.round((H - p.y - p.h / 2) * px)), y1 = Math.min(M, Math.round((H - p.y + p.h / 2) * px))
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) if (p.front > height[y * N + x]) over[y * N + x] = i
  })
  const day = new Float32Array(N * M * 4)
  const cellX = PX, cellY = PX
  for (let y = 0; y < M; y++) for (let x = 0; x < N; x++) {
    const i = y * N + x, p = pieces[top[i]], o = i * 4, sh = shade[i]
    if (p.k != null && over[i] < 0) {
      // The wall: only its shadow (and where it catches the light).
      const k = p.k * sh
      const v = k > 1 ? 1 : 0
      day[o] = day[o + 1] = day[o + 2] = v
      day[o + 3] = k > 1 ? clamp((k - 1) * 1.5) : 1 - k
      continue
    }
    let c = p.c.map((v) => v * sh * (p.k ?? 1))
    // (Blinds a little darker than up close: white squares all over a tower read as a chequerboard.)
    if (p.n === 'Blind') c = c.map((v) => v * 0.72)
    if (p.m === 'Glass') {
      // Dark glass over a floor's edge: a little sky in it.
      const g = 0.12 + 0.16 * noise(x / N, y / M, 5, 9, number + 3)
      c = [c[0] * (1 - g) + 0.62 * g, c[1] * (1 - g) + 0.76 * g, c[2] * (1 - g) + 0.9 * g]
    }
    const pane = over[i] >= 0 ? panes[over[i]] : null
    if (pane) {
      c = c.map((v, k) => v * pane.t + pane.c[k] * sh * (1 - pane.t))
      if (pane.n === 'Glass') {
        // The sky in the glass: paler toward each pane's top, with soft clouds across the building,
        // and no two panes quite flat with each other.
        const cx = Math.floor(x / cellX), cy = Math.floor(y / cellY), fy = (y % cellY) / cellY
        const tilt = hash(cx, cy, number * 7 + 1) - 0.5
        const cloud = clamp((noise(x / N + tilt * 0.06, y / M + tilt * 0.05, 3, 4, number) * 0.65 + noise(x / N + tilt * 0.06, y / M, 7, 11, number + 9) * 0.35 - 0.4) * 2.6)
        const g = clamp((0.2 + 0.26 * (1 - fy) + 0.34 * cloud + tilt * 0.14) * (0.5 + 1.4 * SHINE[number]))
        const sky = [0.5 + 0.34 * cloud, 0.68 + 0.22 * cloud, 0.88 + 0.08 * cloud]
        c = c.map((v, k) => v * (1 - g) + sky[k] * g * sh)
      }
    }
    for (let k = 0; k < 3; k++) day[o + k] = clamp(c[k])
    day[o + 3] = 1
  }
  return day
}

// Night: what glows in the lit rooms, and what stands in front of it.
function night(pieces, top, N) {
  const across = N / PX, cellX = PX, cellY = PX, glow = [0, 1, 2, 3].map(() => new Float32Array(N * M))
  const litAt = new Uint8Array(across * (M / PX))
  for (const p of pieces) if (p.n === 'Room' && p.lit) { const a = Math.floor(p.x / world.cell), b = Math.floor((H - p.y) / world.cell); if (a >= 0 && a < across && b >= 0 && b < M / PX) litAt[b * across + a] = 1 }
  for (let y = 0; y < M; y++) for (let x = 0; x < N; x++) {
    const i = y * N + x, p = pieces[top[i]], cell = Math.floor(y / cellY) * across + Math.floor(x / cellX)
    if (p.front > 3.25 || !litAt[cell] || p.n === 'Frame') continue
    // (Brighter toward the ceiling, where its lamp is.)
    const fy = (y % cellY) / cellY, up = 1.06 - 0.3 * fy
    const c = p.lit ?? p.c.map((v) => v * 0.42)
    for (let k = 0; k < 3; k++) glow[k][i] = clamp(c[k] * up)
    glow[3][i] = 1
  }
  const soft = glow.map((g) => blur(blur(g, N, M, 10), N, M, 10))
  const out = new Float32Array(N * M * 4)
  for (let i = 0; i < N * M; i++) {
    if (glow[3][i]) { for (let k = 0; k < 4; k++) out[i * 4 + k] = glow[k][i]; continue }
    const a = soft[3][i], wall = pieces[top[i]].front > 3.25
    if (a > 0.01) { for (let k = 0; k < 3; k++) out[i * 4 + k] = clamp(soft[k][i] / a); out[i * 4 + 3] = a * (wall ? 0.34 : 0) }
    else for (let k = 0; k < 3; k++) out[i * 4 + k] = 1
  }
  return out
}

// (Shrunk by hand with its colours weighed by how solid they are, so no dark fringe.)
async function png(src, by) {
  const N = src.length / 4 / M, n = N / by, m = M / by, out = Buffer.alloc(n * m * 4)
  for (let y = 0; y < m; y++) for (let x = 0; x < n; x++) {
    let r = 0, g = 0, b = 0, a = 0
    for (let j = 0; j < by; j++) for (let i = 0; i < by; i++) { const o = ((y * by + j) * N + x * by + i) * 4, w = src[o + 3]; r += src[o] * w; g += src[o + 1] * w; b += src[o + 2] * w; a += w }
    const o = (y * n + x) * 4, k = a > 0 ? 255 / a : 0
    out[o] = Math.round(r * k); out[o + 1] = Math.round(g * k); out[o + 2] = Math.round(b * k); out[o + 3] = Math.round((a / (by * by)) * 255)
  }
  return sharp(out, { raw: { width: n, height: m, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
}

const names = Object.keys(world.styles)
const SHINE = names.map((n) => world.shine[n])
const assets = JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8'))
const IMAGES = join(ROOT, 'tools/models/images.json')
const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
const list = []
let uploaded = 0
const lines = [
  '--!strict',
  "-- Generated by tools/citytex/build.mjs (the city buildings' window pictures); do not edit.",
  '-- One pair per style of building (shared/Facades.STYLES). image is 0 until tools/models/upload.mjs',
  "-- uploads it; client/Facades then puts up the web game's plain windows instead.",
  '',
  'return {',
]
for (const [k, style] of names.entries()) {
  const row = []
  for (const [kind, by] of [['day', 2], ['night', 2]]) {
    const data = await png(draw(world.styles[style], k, kind), by)
    const key = `${style}-${kind}`, name = `${key}-${createHash('sha1').update(data).digest('hex').slice(0, 8)}`
    writeFileSync(join(OUT, `${key}.png`), data)
    list.push({ key, name, file: `${key}.png` })
    const decal = assets[`citytex:${name}`], id = decal ? (images[decal] ?? decal) : 0
    if (id) uploaded++
    row.push(`${kind} = { image = ${id}, name = "${name}" }`)
  }
  lines.push(`\t${style} = { ${row.join(', ')} },`)
}
lines.push('} :: { [string]: { day: { image: number, name: string }, night: { image: number, name: string } } }', '')
// The ads and murals painted on blank side walls (tools/citytex/art, drawn by art.mjs): uploaded with
// the rest, listed in src/shared/WallArt.luau with each one's shape (across by up).
const art = [
  '--!strict',
  '-- Generated by tools/citytex/build.mjs (the ads and murals on side walls); do not edit.',
  '-- shape is how wide each is for its height. image is 0 until tools/models/upload.mjs uploads it;',
  '-- the wall stays plain then.',
  '',
  'return {',
]
for (const file of readdirSync(join(HERE, 'art')).sort()) {
  const key = file.replace('.webp', ''), from = readFileSync(join(HERE, 'art', file))
  const pic = sharp(from), { width, height } = await pic.metadata()
  // (Named by the kept file, not the PNG: that may come out differently on another machine.)
  const name = `${key}-${createHash('sha1').update(from).digest('hex').slice(0, 8)}`
  writeFileSync(join(OUT, `${key}.png`), await pic.png({ compressionLevel: 9 }).toBuffer())
  list.push({ key, name, file: `${key}.png` })
  const decal = assets[`citytex:${name}`], id = decal ? (images[decal] ?? decal) : 0
  if (id) uploaded++
  art.push(`\t["${key}"] = { image = ${id}, name = "${name}", shape = ${(width / height).toFixed(3)} },`)
}
art.push('} :: { [string]: { image: number, name: string, shape: number } }', '')
writeFileSync(join(ROOT, 'src/shared/WallArt.luau'), art.join('\n'))
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))
writeFileSync(join(ROOT, 'src/shared/CityTextures.luau'), lines.join('\n'))
console.log(`${list.length} city pictures, ${uploaded} uploaded`)
