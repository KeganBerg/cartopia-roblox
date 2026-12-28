// Land for the race places, sculpted with props/sculpt.mjs: mesas, saguaros, far ridges, and the
// nature kit's own rocks, brush and grass (props/nature.json) placed among them.
import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { at, blend, noise, rand, shade, smooth, within } from './sculpt.mjs'

const kit = Object.fromEntries(JSON.parse(readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'nature.json'), 'utf8')).map((a) => [a.name, Object.fromEntries(a.meshes.map((m) => [m.role, m]))]))
export const HAZE = '#d9f2ff'
const one = (list, u) => list[Math.min(list.length - 1, Math.floor(u * list.length))]

export function rocks(sc, M, { look = '#8d9296', near = true, pick = 0, snow = false } = {}) {
  const k = kit[one(['rockA', 'rockB', 'rockC', 'rockD'], pick)]
  sc.stamp(near ? k.stone : k.farstone, `Rock|${look}`, M)
  if (snow) sc.stamp(near ? k.cap : k.farcap, 'Snow|#f4f8fb', M)
}
export function tuft(sc, M, blade, deep, pick = 0) {
  sc.stamp(kit[one(['sprigA', 'sprigB'], pick)].blade, `SmoothPlastic|${pick % 0.5 < 0.25 ? blade : deep}`, M)
}
export function shrub(sc, M, leaf, pick = 0, near = false) {
  const k = kit[one(['shrubA', 'shrubB', 'shrubC'], pick)]
  sc.stamp(near ? k.leaf : k.core, `SmoothPlastic|${leaf}`, M)
}
export function flowers(sc, M, petal, pick = 0) {
  const k = kit[one(['flowerA', 'flowerB'], pick)]
  sc.stamp(k.stem, 'SmoothPlastic|#5f9a3c', M)
  sc.stamp(k.petal, `SmoothPlastic|${petal}`, M)
}

// A ribbed cactus with bent arms, about 17 studs tall. detail 0: for far off.
export function saguaro(sc, M, seed, detail = 1) {
  const r = rand(seed + 3)
  const ribs = 7, seg = detail ? 14 : 6
  const flute = detail ? (a) => 1 + 0.11 * Math.cos(a * ribs) : null
  const skin = `SmoothPlastic|${one(['#5d8a4a', '#54803f', '#668f4c'], r())}`
  const limb = (path, w) => {
    // A round tip: the last points close in on it.
    const n = path.length, tip = path[n - 1], was = path[n - 2]
    const up = tip.map((x, k) => x - was[k]), l = Math.hypot(...up)
    const d = up.map((x) => x / l)
    const pts = [...path], rad = path.map((_, i) => w * (i === 0 ? 0.9 : 1))
    for (const a of detail ? [0.6, 1.2] : [0.9]) { pts.push(tip.map((x, k) => x + d[k] * Math.sin(a) * w)); rad.push(Math.cos(a) * w) }
    sc.tube(skin, pts, rad, seg, M, { wobble: flute, crease: 70 })
  }
  const tall = 12 + r() * 8
  limb(detail ? [[0, 0, 0], [0.1, tall * 0.4, 0], [0, tall, 0.1]] : [[0, 0, 0], [0, tall, 0]], 1.25)
  const arms = r() < 0.2 ? 0 : r() < 0.55 ? 1 : 2
  const turn = r() * 6
  for (let i = 0; i < arms; i++) {
    const a = turn + i * (2.6 + r()), y = tall * (0.32 + r() * 0.22), out = 2.7 + r() * 0.9, up = tall * (0.26 + r() * 0.22)
    const c = Math.cos(a), s = Math.sin(a), p = (o, h) => [c * o, y + h, s * o]
    limb(detail ? [p(0.6, 0), p(out * 0.75, 0.2), p(out, 1.3), p(out, up)] : [p(0.6, 0), p(out, 0.4), p(out, up)], 0.8)
  }
}

// A coconut palm 24 studs tall, leaning toward +x: a ringed trunk that thickens at its foot, and
// a crown of feathered fronds arching out and down, with a bunch of coconuts under it.
export function palm(sc, M, seed = 1) {
  const r = rand(seed + 71), H = 24, lean = 3.4
  const trunk = (t) => [lean * t ** 1.7, H * t, 0.5 * Math.sin(t * 3 + seed)]
  const bark = ['#a08463', '#8c7154'], pts = [], rad = [], n = 15
  for (let i = 0; i <= n; i++) {
    const w = 1.02 - 0.42 * (i / n) + 0.75 * Math.exp(-i * 1.1)
    pts.push(trunk(i / n)); rad.push(w * (i % 2 ? 1.07 : 0.94))
  }
  for (let i = 0; i < n; i++) sc.tube(`Wood|${bark[i % 2]}`, [pts[i], pts[i + 1]], [rad[i] * 0.95, rad[i + 1] * 1.06], 9, M, { crease: 50 })
  const top = trunk(1)
  for (let i = 0; i < 5; i++) { const a = i * 1.3 + seed; sc.lathe([[0.1, -0.75, 'SmoothPlastic|#6b4a2c'], [0.62, -0.35, 'SmoothPlastic|#6b4a2c'], [0.68, 0.1, 'SmoothPlastic|#6b4a2c'], [0.1, 0.75, 'SmoothPlastic|#6b4a2c']], 7, within(M, at(top[0] + Math.cos(a) * 1.05, top[1] - 0.9, top[2] + Math.sin(a) * 1.05)), { crease: 70 }) }
  const greens = ['#4f9440', '#5ea34a', '#458637', '#6bad50'], fronds = 15
  for (let f = 0; f < fronds; f++) {
    // Three tiers: the young ones stand up, the old ones hang.
    const tier = f % 3, a = (f / fronds) * Math.PI * 2 * 2 + r() * 0.3 + seed, long = 11.5 + r() * 2.5 - tier * 0.8
    const rise = [1.05, 0.55, 0.1][tier] + r() * 0.15, fall = [1.5, 1.6, 1.55][tier]
    const c = Math.cos(a), z = Math.sin(a), rib = [], m = 9
    let x = 0.3, y = 0.2
    for (let i = 0; i <= m; i++) { const e = rise - fall * (i / m); rib.push([top[0] + c * x, top[1] + y, top[2] + z * x, e]); x += Math.cos(e) * (long / m); y += Math.sin(e) * (long / m) }
    const V = [], F = [], look = `SmoothPlastic|${greens[Math.floor(r() * 4)]}`
    const on = (u) => { const i = Math.min(m - 1, Math.floor(u)), k = u - i; return [0, 1, 2].map((q) => rib[i][q] + (rib[i + 1][q] - rib[i][q]) * k) }
    for (const side of [-1, 1]) for (let i = 0; i < m; i++) {
      const u = i / m, w = 2.9 * Math.sin(Math.PI * Math.min(1, 0.2 + u * 0.72)) ** 0.8, sweep = 1.1 + u * 0.9, e = rib[i][3]
      const b = on(i + 0.35), v = V.length
      V.push(on(Math.max(0, i - 0.25)), on(Math.min(m, i + 1.15)), [b[0] - z * side * w + c * Math.cos(e) * sweep, b[1] - w * 0.5 + Math.sin(e) * sweep, b[2] + c * side * w + z * Math.cos(e) * sweep])
      const t = side > 0 ? [v, v + 2, v + 1] : [v, v + 1, v + 2]
      F.push({ v: t, l: look }, { v: [...t].reverse(), l: look })
    }
    // (Both faces share corners, so each side is its own mesh to keep its own shading.)
    sc.mesh(V, F.filter((_, i) => i % 2 === 0), 40, M); sc.mesh(V, F.filter((_, i) => i % 2), 40, M)
  }
}

// A sandstone mesa (or a butte: narrow and tall): a skirt of fallen rock, cliffs in coloured beds
// with ledges, a level top. w: its half width in studs, h: its height.
export function mesa(sc, M, { w, h, seed = 1, butte = false, detail = 1, bands = ['#b5663f', '#c67a4b', '#a9583a', '#cd8857', '#bb6c43'] }) {
  const N = noise(seed), seg = detail ? 32 : 18
  const deep = butte ? 0.9 : 0.6 + 0.35 * (seed % 7) / 7
  const foot = 0.3
  // Heights up the side: the skirt, then the beds, each a cliff that steps back to the next.
  const lines = [[0, 1.42], [foot * 0.45, 1.2], [foot, 1.0]]
  const beds = butte ? 5 : 4
  for (let b = 0; b < beds; b++) {
    const y0 = foot + ((1 - foot) * b) / beds, y1 = foot + ((1 - foot) * (b + 1)) / beds
    const k = 0.97 - b * (butte ? 0.07 : 0.035)
    lines.push([y0 + (y1 - y0) * 0.5, k + 0.012, b], [y1 - 0.012, k, b], [y1, k - 0.03, b])
  }
  const outline = (a) => 1 + 0.2 * N(Math.cos(a) * 1.3, 1, Math.sin(a) * 1.3, 2) + (butte ? 0.12 : 0.22) * N(Math.cos(a) * 3.1, 7, Math.sin(a) * 3.1, 2)
  const rings = lines.map(([y, k], i) => Array.from({ length: seg }, (_, s) => {
    const a = (s / seg) * Math.PI * 2
    const cliff = i >= 2
    const crack = cliff ? 0.075 * N(Math.cos(a) * 6.5, 11 + y * 0.8, Math.sin(a) * 6.5, 2) : 0.06 * N(Math.cos(a) * 4, y * 4, Math.sin(a) * 4, 2)
    const q = w * (butte ? 0.55 : 1) * k * (outline(a) + crack)
    const top = i >= lines.length - 2 ? 0.02 * h * N(Math.cos(a) * 3, 5, Math.sin(a) * 3, 1) : 0
    return [Math.cos(a) * q, y * h + top, Math.sin(a) * q * deep]
  }))
  const look = (r) => (r < 2 ? `Sand|${shade(bands[0], 1.12)}` : `Sandstone|${bands[(lines[r + 1][2] ?? 0) % bands.length]}`)
  sc.loft(rings, look, { capTop: `Sand|${shade(bands[3], 1.08)}`, crease: 62 }, M)
}

// A dry bush of bare branches fallen over, silver with age.
export function deadwood(sc, M, seed) {
  const r = rand(seed + 11)
  const look = 'Wood|#a18e79'
  sc.tube(look, [[-5, 0.5, 0], [-2, 0.8, 0.3], [1.5, 0.7, -0.2], [5, 1.4, 0.4]], [0.75, 0.7, 0.55, 0.22], 7, M)
  for (let i = 0; i < 4; i++) {
    const x = -2 + i * 1.7, a = r() * 1.6 + 0.6, l = 2 + r() * 2
    sc.tube(look, [[x, 0.8, 0], [x + l * 0.4, 0.8 + l * 0.35, Math.cos(a) * l * 0.5], [x + l * 0.6, 0.8 + l * 0.8, Math.cos(a) * l]], [0.3, 0.2, 0.06], 5, M)
  }
}

// Hills right round the horizon: folded slopes to an uneven crest. flat: mesa country, the crest
// cut into steps. snow: how high (studs) the snow starts. The colours fade toward the haze.
export function ridge(sc, { r, deep, lo, hi, seed, foot, bands, flat = false, n = 168, cols = 9, snow = null, haze = 0.15, mat = 'Sand', tall = null, sink = 8 }) {
  const N = noise(seed)
  const tint = (c) => blend(c, HAZE, haze)
  const crest = (a) => {
    let v = 0.5 + 0.85 * N(Math.cos(a) * 3.2, 1, Math.sin(a) * 3.2, 4)
    v = Math.min(1, Math.max(0, v))
    if (flat) { const s = v * 4, f = Math.floor(s); v = (f + smooth(0.62, 0.95, s - f)) / 4 }
    // (tall: how much of its height it keeps in that direction, 0 to 1.)
    return (lo + (hi - lo) * v) * (tall ? tall(a) : 1)
  }
  const rows = []
  for (let i = 0; i <= n; i++) {
    const a = ((i % n) / n) * Math.PI * 2, top = crest(a)
    const row = []
    for (let c = 0; c < cols; c++) {
      const u = c / (cols - 1)
      // Up from the foot to the crest at three quarters of the way back, then down behind it.
      let y = flat ? 0.24 * smooth(0, 0.36, u) + 0.32 * smooth(0.36, 0.44, u) + 0.44 * smooth(0.55, 0.64, u) : smooth(-0.15, 0.8, u) * 1.02
      if (u > 0.8) y = 1 - (u - 0.8) * 3
      const fold = N(Math.cos(a) * 14 + u, 3, Math.sin(a) * 14, 3)
      const rr = r + deep * (u + (flat ? 0.06 : 0.11) * fold * (u > 0.05 ? 1 : 0))
      row.push([Math.cos(a) * rr, y * top * (1 + 0.13 * fold * Math.min(1, u * 3)) - sink, Math.sin(a) * rr])
    }
    rows.push(row)
  }
  sc.sheet(rows.map((x) => [...x]), (i, c) => {
    const y = (rows[i][c][1] + rows[i][c + 1][1] + rows[i + 1][c][1] + rows[i + 1][c + 1][1]) / 4
    if (snow !== null) {
      // Rock giving way to snow in a few soft steps.
      const t = Math.round(smooth(snow - 0.17 * hi, snow + 0.17 * hi, y + 0.1 * hi * N((i * 40) / n, 2, (c * 6) / cols, 2)) * 6) / 6
      return `${mat}|${tint(blend(bands[Math.floor((c * 9) / cols) % bands.length], '#f3f6f9', t))}`
    }
    if (c === 0 || (flat && c < 3)) return `${mat}|${tint(foot)}`
    if (flat) return `Sandstone|${tint(bands[Math.min(bands.length - 1, c - 3) % bands.length])}`
    return `${mat}|${tint(bands[Math.min(bands.length - 1, Math.floor((Math.max(0, y + sink) / hi) * bands.length))])}`
  }, flat ? 48 : 72)
}
