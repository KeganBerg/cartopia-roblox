// Models the rough things of two secrets underground as real 3D meshes: Frostfall Cavern's rock
// faces, crystals, icicles, frozen falls and fish, and the brickwork, junk and ironwork of the
// sewer under Velora. They used to be flat slabs, crossed blocks and wedges. Every shape is worked
// out here from a seed, faceted where it's broken stone or ice and smooth where water shaped it.
//
//   node tools/models/props/caves.mjs
//
// Writes tools/models/props/caves.json (build.mjs adds each as "caves:<name>", uploaded with the
// other meshes) and src/shared/CaveShapes.luau (each one's box, for shared/IceCave and
// shared/Sewer: a piece naming one is stretched to the piece's own size, client/BoneMeshes).
// y is up; a wall piece's front faces -z, as a part's Front does.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const random = (seed) => {
  let s = (seed * 7919 + 13) % 2147483647
  for (let i = 0; i < 5; i++) s = (s * 16807) % 2147483647
  return () => (s = (s * 16807) % 2147483647) / 2147483647
}
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k]
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const unit = (a) => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l] }
const r4 = (x) => Math.round(x * 10000) / 10000
// A turn about z, then x, then y.
const turn = (p, x, y, z) => {
  let [a, b, c] = p
  ;[a, b] = [a * Math.cos(z) - b * Math.sin(z), a * Math.sin(z) + b * Math.cos(z)]
  ;[b, c] = [b * Math.cos(x) - c * Math.sin(x), b * Math.sin(x) + c * Math.cos(x)]
  ;[a, c] = [a * Math.cos(y) + c * Math.sin(y), -a * Math.sin(y) + c * Math.cos(y)]
  return [a, b, c]
}
// Smooth noise over a plane, -1 to 1.
const noise = (seed) => {
  const at = (i, j) => {
    let h = Math.imul(i, 374761393) ^ Math.imul(j, 668265263) ^ Math.imul(seed, 1274126177)
    h = Math.imul(h ^ (h >>> 13), 1274126177)
    return (((h ^ (h >>> 16)) >>> 0) / 4294967295) * 2 - 1
  }
  const ease = (t) => t * t * (3 - 2 * t)
  return (x, y) => {
    const i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j)
    const top = at(i, j) + (at(i + 1, j) - at(i, j)) * u, low = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * u
    return top + (low - top) * v
  }
}

class Shape {
  pos = []; nrm = []; idx = []
  // One flat face (its corners anticlockwise seen from outside).
  flat(...p) {
    const n = unit(cross(sub(p[1], p[0]), sub(p[2], p[0]))), at = this.pos.length / 3
    for (const q of p) { this.pos.push(...q.map(r4)); this.nrm.push(...n.map((x) => Math.round(x * 1000) / 1000)) }
    for (let k = 1; k + 1 < p.length; k++) this.idx.push(at, at + k, at + k + 1)
  }
  // A skin over rows of points (each row as long as the next), its corners' light shared. Seen from
  // outside, rows run up and points run to the right. round: each row closes on itself.
  skin(rows, round) {
    const at = this.pos.length / 3, w = rows[0].length, sum = rows.map((r) => r.map(() => [0, 0, 0])), tris = []
    for (let j = 0; j + 1 < rows.length; j++) for (let i = 0; i < (round ? w : w - 1); i++) {
      const k = (i + 1) % w
      for (const t of [[[j, i], [j, k], [j + 1, k]], [[j, i], [j + 1, k], [j + 1, i]]]) {
        const [a, b, c] = t.map(([y, x]) => rows[y][x]), n = cross(sub(b, a), sub(c, a))
        if (Math.hypot(...n) < 1e-9) continue
        for (const [y, x] of t) sum[y][x] = add(sum[y][x], n)
        tris.push(t)
      }
    }
    rows.forEach((r, j) => r.forEach((p, i) => { this.pos.push(...p.map(r4)); this.nrm.push(...unit(sum[j][i]).map((x) => Math.round(x * 1000) / 1000)) }))
    for (const t of tris) this.idx.push(...t.map(([y, x]) => at + y * w + x))
  }
  // A box w x h x d about c, turned, its corners knocked about by up to `worn`. back: false leaves
  // out the face against the wall (+z).
  box(c, [w, h, d], [x, y, z] = [0, 0, 0], worn = 0, rnd = () => 0.5, back = true) {
    const v = []
    for (const k of [-1, 1]) for (const j of [-1, 1]) for (const i of [-1, 1]) v.push(add(c, turn([i * w / 2 + (rnd() - 0.5) * worn, j * h / 2 + (rnd() - 0.5) * worn, k * d / 2 + (rnd() - 0.5) * worn], x, y, z)))
    for (const f of [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]].filter((_, k) => back || k !== 1)) this.flat(...f.map((k) => v[k]))
  }
}
const ring = (n, r, y, cx = 0, cz = 0) => Array.from({ length: n }, (_, k) => { const a = -(k / n) * Math.PI * 2; return [cx + r * Math.cos(a), y, cz + r * Math.sin(a)] })

// ---- Ice --------------------------------------------------------------------------------------

// One crystal: six uneven sides, narrower at the foot, cut to an off-centre point.
function crystal(out, rnd, h, w, place = (p) => p) {
  const sides = Array.from({ length: 6 }, (_, k) => ({ a: -(k + (rnd() - 0.5) * 0.45) / 6 * Math.PI * 2, r: w / 2 * (0.82 + rnd() * 0.3), top: h * (0.66 + rnd() * 0.16) }))
  const tip = place([(rnd() - 0.5) * w * 0.4, h, (rnd() - 0.5) * w * 0.4])
  const at = (s, y, k) => place([Math.cos(s.a) * s.r * k, y, Math.sin(s.a) * s.r * k])
  sides.forEach((s, k) => {
    const t = sides[(k + 1) % 6]
    out.flat(at(s, 0, 0.78), at(t, 0, 0.78), at(t, h * 0.3, 1), at(s, h * 0.3, 1))
    out.flat(at(s, h * 0.3, 1), at(t, h * 0.3, 1), at(t, t.top, 0.92))
    out.flat(at(s, h * 0.3, 1), at(t, t.top, 0.92), at(s, s.top, 0.92))
    out.flat(at(s, s.top, 0.92), at(t, t.top, 0.92), tip)
  })
}
const one = (seed) => { const o = new Shape(); crystal(o, random(seed), 4, 1); return o }
// A cluster from one root: a big one, and smaller ones fanned out round it.
function cluster(seed, n) {
  const o = new Shape(), rnd = random(seed)
  for (let k = 0; k < n; k++) {
    const big = k === 0, yaw = k * 2.4 + rnd(), lean = big ? 0.08 : 0.35 + rnd() * 0.5, h = big ? 4 : 1.3 + rnd() * 1.8, w = big ? 1.05 : 0.45 + rnd() * 0.35, d = big ? 0 : 0.35 + rnd() * 0.5
    crystal(o, rnd, h, w, (p) => { const q = turn(turn(p, 0, rnd.twist ?? 0, 0), lean, yaw, 0); return [q[0] + Math.sin(yaw) * d, q[1] - 0.25, q[2] + Math.cos(yaw) * d] })
  }
  return o
}
// An icicle: round, rippled where it froze drip by drip, its root spread on the roof (y 0 the tip).
function icicle(o, rnd, len, w, cx = 0, cz = 0, n = 8, top = 0) {
  const R = 7, rows = [], bend = [(rnd() - 0.5) * 0.25, (rnd() - 0.5) * 0.25], beat = rnd() * 6
  for (let j = 0; j <= R; j++) {
    const t = j / R, r = w / 2 * (0.05 + 0.62 * t ** 0.85 + 0.33 * t ** 7) * (1 + 0.1 * Math.sin(t * 17 + beat))
    rows.push(ring(n, r, top - len * (1 - t), cx + bend[0] * w * (1 - t), cz + bend[1] * w * (1 - t)))
  }
  o.skin(rows, true)
}
const spike = (seed) => { const o = new Shape(); icicle(o, random(seed), 6, 1.1, 0, 0, 9); return o }
// A row of icicles of all lengths along an edge, from one lip of ice.
function fringe(seed) {
  const o = new Shape(), rnd = random(seed), n = 9
  const lip = []
  for (let j = 0; j < 5; j++) { const a = (j / 4) * Math.PI; lip.push(Array.from({ length: 13 }, (_, i) => { const u = i / 12, e = Math.sin(Math.PI * Math.min(1, Math.min(u, 1 - u) * 5 + 0.05) / 2); return [(u - 0.5) * 8, -0.28 * Math.sin(a) * e * (1 + 0.5 * Math.sin(i * 2.1 + seed)), 0.42 * Math.cos(a) * e] })) }
  o.skin(lip.reverse().map((r) => r.slice().reverse()), false)
  for (let k = 0; k < n; k++) icicle(o, rnd, 0.9 + rnd() ** 1.6 * 3, 0.4 + rnd() * 0.32, ((k + 0.5) / n - 0.5) * 7.4 + (rnd() - 0.5) * 0.4, (rnd() - 0.5) * 0.3, 6, -0.02)
  return o
}
// A face of rock: ledges and cracks in tilted layers, its edges ragged and folded back to the wall.
function cliff(seed, nx = 8, ny = 10) {
  const o = new Shape(), rnd = random(seed), n = noise(seed), W = 10, H = 14, tilt = (rnd() - 0.5) * 0.5
  const grid = []
  for (let j = 0; j <= ny; j++) grid.push(Array.from({ length: nx + 1 }, (_, i) => {
    const u = i / nx, v = j / ny, edge = i === 0 || i === nx || j === 0 || j === ny
    const x = (u - 0.5) * W + (edge ? 0 : (rnd() - 0.5) * W / nx * 0.75), y = (v - 0.5) * H + (edge ? 0 : (rnd() - 0.5) * H / ny * 0.75)
    // (Each layer juts out at its foot and cuts back to the next: a saw's teeth, broken up by noise.)
    const layer = (y + x * tilt) / 2.9 + 0.7 * n(x * 0.25, y * 0.16), tooth = layer - Math.floor(layer)
    const out = 1.1 * n(x * 0.2 + 7, y * 0.14) + 0.9 * tooth + 0.5 * n(x * 0.8, y * 0.8 + 3) + 1.5
    // (Inside its rim it always stands clear of the flat slab it covers: dipping behind it read as holes.)
    return [x + (edge ? (rnd() - 0.5) * 0.9 : 0), y + (edge ? (rnd() - 0.5) * 0.9 : 0), -(edge ? Math.max(0.15, out * 0.35) : Math.max(0.95, out))]
  }))
  // (Seen from the front, -z, x runs to the left.)
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const a = grid[j][i + 1], b = grid[j][i], c = grid[j + 1][i], d = grid[j + 1][i + 1]
    if ((i + j) % 2) { o.flat(a, b, c); o.flat(a, c, d) } else { o.flat(a, b, d); o.flat(b, c, d) }
  }
  const back = (p) => [p[0], p[1], 0.9]
  for (let j = 0; j < ny; j++) { const a = grid[j][0], b = grid[j + 1][0], c = grid[j][nx], d = grid[j + 1][nx]; o.flat(a, back(a), back(b), b); o.flat(c, d, back(d), back(c)) }
  for (let i = 0; i < nx; i++) { const a = grid[0][i], b = grid[0][i + 1], c = grid[ny][i], d = grid[ny][i + 1]; o.flat(a, b, back(b), back(a)); o.flat(c, back(c), back(d), d) }
  return o
}
// A length of frozen waterfall: flutes of ice run together, swelling where the water slowed, spread
// at the foot and rolled over at the top.
// (tongue: a run frozen over the others: toward its top it sinks back into them, no edge to see.)
function icefall(seed, tongue = false) {
  const o = new Shape(), rnd = random(seed), n = noise(seed), W = 8, H = 20, nx = 22, ny = 13
  const flutes = []
  for (let x = -W / 2; x < W / 2;) { const w = 0.9 + rnd() * 1.1; flutes.push([x, w, 0.5 + rnd() * 0.7, rnd() * 9]); x += w }
  const rows = []
  for (let j = 0; j <= ny; j++) {
    const v = j / ny, row = []
    for (let i = 0; i <= nx; i++) {
      const u = i / nx, x = (0.5 - u) * W, f = flutes.find((q) => x < q[0] + q[1]) ?? flutes.at(-1), t = Math.min(1, Math.max(0, (x - f[0]) / f[1]))
      const swell = 1 + 0.35 * Math.sin(v * 11 + f[3]) * (1 - v * 0.5) + 0.25 * n(x * 1.3, v * 9)
      let z = f[2] * Math.sqrt(Math.max(0, 1 - (2 * t - 1) ** 2)) * swell + 0.55
      z += 1.5 * Math.max(0, 1 - v * 5) ** 2
      if (v > 0.86) z *= Math.sqrt(Math.max(0, 1 - ((v - 0.86) / 0.14) ** 2))
      z *= Math.min(1, Math.min(u, 1 - u) * 9)
      if (tongue) {
        const up = Math.max(0, (v - 0.3) / 0.7) ** 1.3, wide = (1 - 0.3 * up) * (1 + 0.1 * n(v * 6, seed))
        row.push([x * wide + 0.3 * Math.sin(v * 5 + seed), v * H, -Math.max(0, z) * (1 - up)])
        continue
      }
      row.push([x * (1 + 0.1 * Math.max(0, 1 - v * 5)), v * H, -z])
    }
    rows.push(row)
  }
  o.skin(rows, false)
  return o
}
// A fish, frozen mid-turn: nose to -z, a forked tail, fins.
function fish() {
  const o = new Shape(), rows = [], N = 9
  const bend = (z) => 0.22 * Math.sin(z * 1.1 + 0.6)
  for (let j = 0; j <= N; j++) {
    const t = j / N, z = -1.5 + t * 2.4, r = Math.sin(Math.PI * Math.min(1, t * 0.9 + 0.03)) ** 0.75 * (1 - t * 0.25) + 0.06
    rows.push(Array.from({ length: 10 }, (_, k) => { const a = (k / 10) * Math.PI * 2; return [bend(z) + 0.26 * r * Math.cos(a), 0.55 * r * Math.sin(a), z] }))
  }
  o.skin(rows, true)
  const fin = (a, b, c) => { o.flat(a, b, c); o.flat(c, b, a) }
  const x = bend(0.85), e = bend(1.75)
  fin([x, 0.12, 0.8], [x, -0.12, 0.8], [e, 0.75, 1.75]); fin([x, 0.12, 0.8], [x, -0.12, 0.8], [e, -0.7, 1.7])
  fin([bend(-0.5), 0.45, -0.6], [bend(0.4), 0.3, 0.5], [bend(0.2), 0.95, 0.3])
  for (const s of [-1, 1]) fin([bend(-0.5) + s * 0.2, -0.15, -0.6], [bend(-0.2) + s * 0.2, -0.2, -0.2], [bend(0) + s * 0.75, -0.45, 0.1])
  return o
}

// Cracks run through the ice from one blow: thin forks lying flat (y up).
function cracks(seed) {
  const o = new Shape(), rnd = random(seed)
  const run = (x, z, a, len, w, deep) => {
    const n = 4
    for (let k = 0; k < n; k++) {
      const b = a + (rnd() - 0.5) * 0.9, l = len / n * (0.7 + rnd() * 0.6), x2 = x + Math.cos(b) * l, z2 = z + Math.sin(b) * l, w2 = w * 0.72, p = [-Math.sin(b), Math.cos(b)]
      // (Raised a hair along its middle, so it has a thickness to be scaled by.)
      for (const s of [-1, 1]) { const q = [[x, 0.05, z], [x + s * p[0] * w, 0, z + s * p[1] * w], [x2 + s * p[0] * w2, 0, z2 + s * p[1] * w2], [x2, 0.05, z2]]; o.flat(...(s < 0 ? q.reverse() : q)) }
      if (deep > 0 && rnd() < 0.7) run(x2, z2, b + (rnd() < 0.5 ? -1 : 1) * (0.5 + rnd() * 0.5), len * 0.45, w2 * 0.7, deep - 1)
      x = x2; z = z2; w = w2; a = b
    }
  }
  for (let k = 0; k < 5; k++) run(0, 0, k * 1.2566 + rnd() * 0.6, 4 + rnd() * 2, 0.07, 2)
  return o
}
// A carved star, four long points and four short, its face raised to a ridge (front and back).
function star() {
  const o = new Shape(), P = 16
  const at = (k) => { const a = (k / P) * Math.PI * 2, r = k % 2 ? 0.3 : k % 4 === 0 ? 1 : 0.58; return [r * Math.sin(a), r * Math.cos(a), 0] }
  for (let k = 0; k < P; k++) { o.flat(at(k), at((k + 1) % P), [0, 0, -0.2]); o.flat(at((k + 1) % P), at(k), [0, 0, 0.2]) }
  return o
}
// A ring, flat to z (the light round a star once its pedestal is lit).
function halo() {
  const o = new Shape(), n = 32, rows = []
  for (let j = 0; j <= 6; j++) { const b = (j / 6) * Math.PI * 2, r = 1 + 0.05 * Math.cos(b); rows.push(Array.from({ length: n }, (_, k) => { const a = (k / n) * Math.PI * 2; return [r * Math.cos(a), r * Math.sin(a), 0.05 * Math.sin(b)] })) }
  o.skin(rows, true)
  return o
}
// A curtain of northern lights: a long ribbon hung in folds (x along, seen from both sides).
function ribbon(seed) {
  const o = new Shape(), n = noise(seed), N = 64, at = (i, y) => { const u = i / N, x = (u - 0.5) * 120; return [x + 2.5 * Math.sin(u * 41 + seed), y * (1 + 0.25 * n(u * 9, 2)), 11 * Math.sin(u * 6.3 + seed) + 3.2 * n(u * 15, 5) + 1.5 * Math.sin(u * 37)] }
  const row = (y) => Array.from({ length: N + 1 }, (_, i) => at(i, y))
  o.skin([row(0), row(8)], false)
  o.skin([row(8), row(0)], false)
  return o
}

// A floe to jump on: a flat top (y 0), its rim chipped, its sides broken back in steps to a ragged
// keel. 10 across; square (corners knocked off) or round. band: the glowing line round it instead,
// standing just proud of the same floe's side.
function floe(seed, round, band) {
  const o = new Shape(), rnd = random(seed), n = round ? 18 : 24, edge = []
  for (let k = 0; k < n; k++) {
    const a = -((k + (round ? 0 : 0.5)) / n) * Math.PI * 2, c = Math.cos(a), s = Math.sin(a), q = round ? 2 : 9
    const r = 5 * (Math.abs(c) ** q + Math.abs(s) ** q) ** (-1 / q) * (1 - (rnd() ** 2) * 0.05)
    edge.push([c * r, s * r])
  }
  const hoop = (k, y, rough = 0, wild = 0) => edge.map(([x, z]) => { const f = k * (1 - rnd() * rough); return [x * f, y + (rnd() - 0.5) * wild, z * f] })
  const wrap = (a, b) => { for (let k = 0; k < n; k++) { const m = (k + 1) % n; if (k % 2) { o.flat(a[k], a[m], b[m]); o.flat(a[k], b[m], b[k]) } else { o.flat(a[k], a[m], b[k]); o.flat(a[m], b[m], b[k]) } } }
  if (band) {
    const out = [[1.0, -1.42], [1.035, -1.36], [1.035, -1.2], [1.0, -1.14]].map(([k, y]) => edge.map(([x, z]) => [x * k, y, z * k]))
    for (let j = 0; j < 3; j++) wrap(out[j], out[j + 1])
    return o
  }
  const rows = [hoop(0.3, -4.1, 0.5, 0.9), hoop(0.62, -3.2, 0.25, 0.8), hoop(0.86, -2.3, 0.14, 0.5), hoop(0.99, -1.75, 0.03, 0.25), hoop(1, -0.3, 0.01, 0.12), hoop(0.97, 0, 0.015)]
  for (let j = 0; j + 1 < rows.length; j++) wrap(rows[j], rows[j + 1])
  const top = rows.at(-1), low = rows[0]
  for (let k = 0; k < n; k++) { const m = (k + 1) % n; o.flat([0, 0, 0], top[k], top[m]); o.flat([0, -4.3, 0], low[m], low[k]) }
  return o
}
// A stack of rock standing under one: broken in uneven layers, 2 across, 16 high, its top at y 0.
function crag(seed) {
  const o = new Shape(), rnd = random(seed), n = 9, R = 9, rows = []
  for (let j = 0; j <= R; j++) {
    const y = -16 + (16 * j) / R, step = j % 2 ? 1 : 0.86
    rows.push(Array.from({ length: n }, (_, k) => { const a = -((k + 0.5 * (j % 2) * 0.4) / n) * Math.PI * 2, r = step * (0.86 + rnd() * 0.16); return [Math.cos(a) * r, j === 0 || j === R ? y : y + (rnd() - 0.5) * 1.1, Math.sin(a) * r] }))
  }
  for (let j = 0; j < R; j++) for (let k = 0; k < n; k++) { const m = (k + 1) % n, [a, b, c, d] = [rows[j][k], rows[j][m], rows[j + 1][m], rows[j + 1][k]]; if ((j + k) % 2) { o.flat(a, b, c); o.flat(a, c, d) } else { o.flat(a, b, d); o.flat(b, c, d) } }
  for (let k = 0; k < n; k++) o.flat([0, 0, 0], rows[R][k], rows[R][(k + 1) % n])
  return o
}

// ---- Gold and stone in the vault ---------------------------------------------------------------

// One coin into `o`: a raised rim round a sunk face with a diamond struck on it, both sides.
// plain: for heaps, a simpler one with a flat back and no diamond.
function coin(o, r, t, place, plain = false) {
  const n = plain ? 10 : 14, h = (k, y) => Array.from({ length: n }, (_, i) => { const a = -(i / n) * Math.PI * 2; return place([Math.cos(a) * r * k, y, Math.sin(a) * r * k]) })
  for (const s of plain ? [1] : [1, -1]) {
    const a = h(1, plain ? -t / 2 : 0), b = h(1, s * t / 2), c = h(0.84, s * t / 2), d = h(0.8, s * t * 0.28), mid = place([0, s * t * 0.28, 0])
    const f = (...p) => o.flat(...(s > 0 ? p : p.reverse()))
    for (let i = 0; i < n; i++) { const j = (i + 1) % n; f(a[i], a[j], b[j], b[i]); f(b[i], b[j], c[j], c[i]); f(c[i], c[j], d[j], d[i]); f(mid, d[i], d[j]); if (plain) o.flat(place([0, -t / 2, 0]), a[j], a[i]) }
    if (plain) continue
    const tip = place([0, s * t * 0.55, 0]), q = [0, 1, 2, 3].map((i) => place([Math.cos(-i * Math.PI / 2) * r * 0.42, s * t * 0.28, Math.sin(-i * Math.PI / 2) * r * 0.42]))
    for (let i = 0; i < 4; i++) f(tip, q[i], q[(i + 1) % 4])
  }
}
const lay = (x, y, z, rx, ry, rz) => (p) => add(turn(p, rx, ry, rz), [x, y, z])
const single = () => { const o = new Shape(); coin(o, 0.7, 0.2, (p) => p); return o }
// A heap of coins, sliding out at its foot.
function hoard(seed, count) {
  const o = new Shape(), rnd = random(seed)
  for (let k = 0; k < count; k++) {
    const u = (k + 0.5) / count, r = 2.3 * Math.sqrt(u), a = k * 2.4 + rnd() * 0.5, y = 1.5 * (1 - u) ** 0.8 + 0.1, lean = u > 0.85 ? 0.08 : 0.25 + rnd() * 0.45
    // (Leaning out the way the heap falls.)
    coin(o, 0.62 + rnd() * 0.1, 0.2, (p) => { const q = turn(turn(p, lean, 0, 0), 0, Math.PI / 2 - a, 0); return [q[0] + Math.cos(a) * r, q[1] + y, q[2] + Math.sin(a) * r] }, true)
  }
  return o
}
// Coins stacked up, each a little out of line.
function stack(seed, count) {
  const o = new Shape(), rnd = random(seed)
  for (let k = 0; k < count; k++) coin(o, 0.7, 0.21, lay((rnd() - 0.5) * 0.16, 0.1 + k * 0.2, (rnd() - 0.5) * 0.16, 0, rnd() * 6, 0), true)
  return o
}
// The round stone stand under the old car, 14 out and 2 high: a stepped foot, a band of carved
// diamonds between mouldings, a rolled lip, and a ring of low studs and rays cut round its top.
function dais() {
  const o = new Shape(), n = 64
  lathe(o, [[14, 0, 1], [14, 0.34, 1], [13.72, 0.46, 1], [13.45, 0.5, 1], [13.45, 1.5, 1], [13.72, 1.56, 1], [13.95, 1.66], [14, 1.8], [13.92, 1.95], [13.75, 2, 1], [0.001, 2]], n)
  const gem = (c, e, u, v, out) => { const p = [add(c, u, e[0]), add(c, v, e[1]), add(c, u, -e[0]), add(c, v, -e[1])], t = add(c, out, e[2]); for (let i = 0; i < 4; i++) o.flat(p[i], p[(i + 1) % 4], t) }
  for (let k = 0; k < 28; k++) {
    const a = (k / 28) * Math.PI * 2, out = [Math.cos(a), 0, Math.sin(a)], side = [Math.sin(a), 0, -Math.cos(a)]
    gem([out[0] * 13.43, 1, out[2] * 13.43], k % 2 ? [0.62, 0.2, 0.2] : [1.15, 0.44, 0.34], side, [0, 1, 0], out)
    gem([out[0] * 12.9, 1.995, out[2] * 12.9], k % 2 ? [0.2, 0.2, 0.05] : [0.34, 0.62, 0.07], [Math.sin(a), 0, -Math.cos(a)], out, [0, 1, 0])
  }
  return o
}

// ---- Brick and iron ------------------------------------------------------------------------------

// A ring of arch bricks standing out of the tunnel's roof: from springing to springing, each a hair
// out of line with the next, a keystone at the crown. Radius 1 inside; z its thickness.
function archring() {
  const o = new Shape(), rnd = random(31), n = 21
  for (let k = 0; k < n; k++) {
    const key = k === (n - 1) / 2, a0 = (k + 0.035) / n * Math.PI, a1 = (k + 0.965) / n * Math.PI
    const r0 = key ? 0.895 : 0.935 + rnd() * 0.022, r1 = 1.02, d = key ? 0.088 : 0.066 + rnd() * 0.012, s = (rnd() - 0.5) * 0.008
    const v = (r, a, z) => [r * Math.cos(a), r * Math.sin(a), z + s], f = [[r0, a0], [r1, a0], [r1, a1], [r0, a1]]
    o.flat(...f.map(([r, a]) => v(r, a, d)))
    o.flat(...f.slice().reverse().map(([r, a]) => v(r, a, -d)))
    o.flat(v(r0, a0, d), v(r0, a1, d), v(r0, a1, -d), v(r0, a0, -d))
    o.flat(v(r0, a0, -d), v(r1, a0, -d), v(r1, a0, d), v(r0, a0, d))
    o.flat(v(r0, a1, d), v(r1, a1, d), v(r1, a1, -d), v(r0, a1, -d))
  }
  return o
}
// Old bricks working loose from a wall: a ragged patch of the bond, some proud, some skewed, gaps
// where others have gone.
function loose(seed) {
  const o = new Shape(), rnd = random(seed)
  for (let j = 0; j < 6; j++) for (let i = 0; i < 4; i++) {
    const x = (i - 1.5 + (j % 2 ? 0.25 : -0.25)) * 1.12, y = (j - 2.5) * 0.5
    if (Math.hypot(x / 2.5, y / 1.6) + (rnd() - 0.5) * 0.45 > 0.95 || rnd() < 0.16) continue
    const out = 0.08 + rnd() ** 2 * 0.5
    o.box([x, y, 0.2 - out / 2], [1.02, 0.42, 0.4 + out], [(rnd() - 0.5) * 0.14, (rnd() - 0.5) * 0.22, (rnd() - 0.5) * 0.12], 0.05, rnd, false)
  }
  return o
}
// Fallen bricks, whole and broken, in a low heap.
function rubble(seed, n) {
  const o = new Shape(), rnd = random(seed)
  for (let k = 0; k < n; k++) {
    const r = Math.sqrt(k / n) * 1.6, a = k * 2.4 + rnd(), y = 0.18 + Math.max(0, 1 - r / 1.25) * (0.55 + rnd() * 0.25), half = rnd() < 0.4
    o.box([Math.cos(a) * r, y, Math.sin(a) * r * 0.8], [half ? 0.5 : 0.98, 0.38, 0.46], r > 1.1 ? [0, rnd() * 6, 0] : [(rnd() - 0.5) * 0.9, rnd() * 6, (rnd() - 0.5) * 0.9], 0.1, rnd)
  }
  return o
}
// A shape turned on a wheel: rings (radius, height) bottom to top, creased where two share a place.
function lathe(o, prof, n, dent = (p) => p) {
  let run = []
  const end = () => { if (run.length > 1) o.skin(run.map(([r, y]) => ring(n, r, y).map(dent)), true); run = [] }
  prof.forEach((p, k) => { run.push(p); if (p[2] && k + 1 < prof.length) { end(); run.push(p) } })
  end()
}
// An oil drum: rolled rims, two hoops pressed in its side, a dent, its lid sunk in the rim.
function drum() {
  const o = new Shape(), c = 1
  lathe(o, [[0.001, 0.04], [0.92, 0.04, c], [0.92, 0, c], [1, 0, c], [1, 0.1, c], [0.95, 0.14, c], [0.95, 0.9], [1.0, 0.97], [0.95, 1.04], [0.95, 1.9], [1.0, 1.97], [0.95, 2.04], [0.95, 2.76, c], [1, 2.8, c], [1, 2.9, c], [0.91, 2.9, c], [0.91, 2.8, c], [0.001, 2.8]], 18, ([x, y, z]) => {
    const q = Math.hypot(x - 0.95, (y - 1.5) * 0.8, z + 0.25); const k = 1 - 0.2 * Math.max(0, 1 - q / 0.75)
    return [x * k, y, z * k]
  })
  return o
}
// A tyre lying flat: round shoulders, a well in the middle, blocks of tread round the outside.
function tyre() {
  const o = new Shape(), n = 22, rows = []
  for (let j = 0; j <= 9; j++) { const a = Math.PI + (j / 9) * Math.PI * 2; rows.push(ring(n, 1 + 0.36 * Math.sign(Math.cos(a)) * Math.abs(Math.cos(a)) ** 0.7, 0.42 + 0.4 * Math.sign(-Math.sin(a)) * Math.abs(Math.sin(a)) ** 0.6 * -1)) }
  o.skin(rows, true)
  for (let k = 0; k < n; k++) { const a = (k / n) * Math.PI * 2; o.box([Math.cos(a) * 1.37, 0.42 + (k % 2 ? 0.16 : -0.16), Math.sin(a) * 1.37], [0.1, 0.34, 0.27], [0, -a, 0]) }
  return o
}
// A road cone's rubber, and the white band round it (one sits over the other).
function cone(band) {
  const o = new Shape(), r = (y) => 0.52 - 0.42 * ((y - 0.16) / 1.9)
  if (band) { lathe(o, [[r(0.95) + 0.025, 0.95], [r(1.45) + 0.025, 1.45]], 16); return o }
  o.box([0, 0.08, 0], [1.5, 0.16, 1.5])
  lathe(o, [[0.6, 0.16], [r(0.28), 0.28], [r(2.06), 2.06, 1], [0.06, 2.0]], 16)
  return o
}
// Tree roots come through the roof, hanging and thinning as they feel their way down.
function roots(seed) {
  const o = new Shape(), rnd = random(seed)
  for (let k = 0; k < 7; k++) {
    const len = 1.2 + rnd() * 2.8, w = 0.06 + rnd() * 0.1, x = (rnd() - 0.5) * 2.2, z = (rnd() - 0.5) * 1, a = rnd() * 6, b = rnd() * 6, s = 0.12 + rnd() * 0.22, rows = []
    for (let j = 6; j >= 0; j--) { const t = j / 6; rows.push(ring(5, w * (1 - t * 0.85), -len * t, x + s * (Math.sin(a + t * 5) - Math.sin(a)), z + s * (Math.sin(b + t * 4) - Math.sin(b)))) }
    o.skin(rows, true)
  }
  return o
}
// Wet moss hanging off a ledge: a lumpy mat, its foot run out in soft, uneven tongues.
function moss(seed) {
  const o = new Shape(), rnd = random(seed), n = noise(seed), nx = 24, rows = []
  const drop = Array.from({ length: nx + 1 }, (_, i) => (0.62 + 0.42 * n(i * 0.42, 1.3) + 0.3 * n(i * 1.05, 8.1) + 0.12 * (rnd() - 0.5)) * Math.min(1, Math.sin((i / nx) * Math.PI) * 2.2 + 0.15))
  for (let j = 0; j <= 4; j++) rows.push(Array.from({ length: nx + 1 }, (_, i) => { const u = i / nx, t = 1 - j / 4; return [(0.5 - u) * 3, -Math.max(0.12, drop[i]) * 1.7 * t, j === 0 || j === 4 || i === 0 || i === nx ? 0 : -(0.16 + 0.13 * n(i * 0.8, j * 1.1))] }))
  o.skin(rows, false)
  return o
}
// A valve's handwheel, flat to z: a round rim, five bowed spokes, a boss.
function wheel() {
  const o = new Shape(), n = 26, m = 7, rows = []
  for (let j = 0; j <= m; j++) { const b = (j / m) * Math.PI * 2, r = 1 + 0.095 * Math.cos(b), z = 0.095 * Math.sin(b); rows.push(Array.from({ length: n }, (_, k) => { const a = (k / n) * Math.PI * 2; return [r * Math.cos(a), r * Math.sin(a), z] })) }
  o.skin(rows, true)
  for (let k = 0; k < 5; k++) {
    const a = (k / 5) * Math.PI * 2, at = (r, side, z) => { const q = a + 0.28 * Math.sin(r * Math.PI); return [r * Math.cos(q) - side * Math.sin(q), r * Math.sin(q) + side * Math.cos(q), z] }, rs = [0.14, 0.42, 0.7, 0.97]
    for (let j = 0; j < 3; j++) for (const s of [[-1, -1, 1, -1], [1, 1, -1, 1], [1, -1, 1, 1], [-1, 1, -1, -1]]) {
      const w = 0.065, d = 0.04, z = (r) => 0.05 * (1 - r)
      o.flat(at(rs[j], s[2] * w, s[3] * d + z(rs[j])), at(rs[j], s[0] * w, s[1] * d + z(rs[j])), at(rs[j + 1], s[0] * w, s[1] * d + z(rs[j + 1])), at(rs[j + 1], s[2] * w, s[3] * d + z(rs[j + 1])))
    }
  }
  const hub = new Shape(); lathe(hub, [[0.001, -0.13], [0.2, -0.13, 1], [0.2, 0.1, 1], [0.11, 0.17, 1], [0.001, 0.17]], 12)
  const at = o.pos.length / 3, lie = (a) => { const q = []; for (let i = 0; i < a.length; i += 3) q.push(a[i], -a[i + 2], a[i + 1]); return q }
  o.pos.push(...lie(hub.pos)); o.nrm.push(...lie(hub.nrm)); o.idx.push(...hub.idx.map((i) => i + at))
  return o
}
// A pipe's bolted joint, along x: two plates face to face, eight bolts through them.
function flange() {
  const o = new Shape(), n = 20, hoop = (r, x) => Array.from({ length: n }, (_, k) => { const a = (k / n) * Math.PI * 2; return [x, r * Math.cos(a), r * Math.sin(a)] })
  for (const [a, b] of [[-0.2, -0.02], [0.02, 0.2]]) { o.skin([hoop(1, a), hoop(1, b)], true); for (const [x, flip] of [[a, 1], [b, 0]]) { const rows = [hoop(0.6, x), hoop(1, x)]; o.skin(flip ? rows : rows.reverse(), true) } }
  for (let k = 0; k < 8; k++) { const a = ((k + 0.5) / 8) * Math.PI * 2; for (const s of [-1, 1]) o.box([s * 0.27, 0.84 * Math.cos(a), 0.84 * Math.sin(a)], [0.14, 0.16, 0.16], [a, 0, 0]) }
  return o
}

// The sewer's flood gate, 14.6 across with its foot at y 0, seen from both sides: round bars with
// pointed feet (iron false), or the three riveted straps that hold them, a collar on every bar.
const GATE = { bars: 13, step: 1.1, h: 12.8, straps: [3.7, 7.7, 11.6] }
function gate(iron) {
  const o = new Shape()
  for (let k = 0; k < GATE.bars; k++) {
    const x = (k - 6) * GATE.step
    if (!iron) { const s = new Shape(); lathe(s, [[0.02, 0], [0.24, 0.7, 1], [0.24, GATE.h, 1], [0.001, GATE.h]], 8); const at = o.pos.length / 3; for (let i = 0; i < s.pos.length; i += 3) o.pos.push(s.pos[i] + x, s.pos[i + 1], s.pos[i + 2]); o.nrm.push(...s.nrm); o.idx.push(...s.idx.map((i) => i + at)); continue }
    for (const y of GATE.straps) {
      o.box([x, y, 0], [0.5, 0.95, 0.74])
      for (const s of [-1, 1]) for (const v of [-1, 1]) {
        const c = [x + v * 0.0, y + v * 0.24, s * 0.37], r = 0.13, p = Array.from({ length: 6 }, (_, i) => { const a = (i / 6) * Math.PI * 2; return [c[0] + Math.cos(a) * r, c[1] + Math.sin(a) * r, c[2]] }), t = [c[0], c[1], c[2] + s * 0.1]
        for (let i = 0; i < 6; i++) { const m = (i + 1) % 6; if (s > 0) o.flat(p[i], p[m], t); else o.flat(p[m], p[i], t) }
      }
    }
  }
  if (iron) for (const y of GATE.straps) for (const s of [-1, 1]) o.box([0, y, s * 0.27], [14.6, 0.62, 0.12])
  return o
}
// One of the two iron channels it slides in, 12 high, open toward -x: bolted plates up its face.
function track() {
  const o = new Shape()
  o.box([0.3, 6, 0], [0.16, 12, 1.5])
  for (const s of [-1, 1]) {
    o.box([0, 6, s * 0.67], [0.6, 12, 0.16])
    for (let k = 0; k < 5; k++) { const y = 1.2 + k * 2.4; o.box([0.02, y, s * 0.79], [0.66, 0.7, 0.1]); for (const v of [-0.18, 0.18]) o.box([v, y, s * 0.87], [0.16, 0.16, 0.1], [0, 0, 0.5]) }
  }
  return o
}

// Adds what `make` draws into a fresh shape to `o`, turned (x, y, z) and then moved to `at`.
function within(o, at, [x, y, z], make) {
  const s = new Shape(), k = o.pos.length / 3
  make(s)
  for (let i = 0; i < s.pos.length; i += 3) { o.pos.push(...add(turn(s.pos.slice(i, i + 3), x, y, z), at)); o.nrm.push(...turn(s.nrm.slice(i, i + 3), x, y, z)) }
  o.idx.push(...s.idx.map((i) => i + k))
}
// (A lathe's rings along x, the first at the -x end: y up turned to lie along +x.)
const ALONG = [0, 0, -Math.PI / 2]
const drumOf = (r, a, b, e = 0.08) => [[0.001, a], [r - e, a, 1], [r, a + e], [r, b - e], [r - e, b, 1], [0.001, b]]
// One of the old pumps in the sewer's lift room, 9.6 long, its front to -z: the painted castings
// (a snail-shell casing with its outlet going up, a finned motor), or its iron (bed, shaft, bolted
// flanges, bearing).
function pump(iron) {
  const o = new Shape(), y = 2.7, X = -2.5
  const ringBolts = (at, r, turned) => { for (let k = 0; k < 8; k++) { const a = ((k + 0.5) / 8) * Math.PI * 2; within(o, at, turned, (s) => s.box([Math.cos(a) * r, 0, Math.sin(a) * r], [0.2, 0.52, 0.2], [0, a, 0])) } }
  if (!iron) {
    within(o, [X, y, 0], ALONG, (s) => lathe(s, [[0.9, -1.5, 1], [0.9, -0.95, 1], [1.5, -0.88], [2.05, -0.62], [2.2, -0.2], [2.2, 0.2], [2.05, 0.62], [1.5, 0.88], [0.6, 0.95, 1], [0.6, 1.3, 1], [0.001, 1.3]], 24))
    // (The outlet, leaving the casing at its back edge and going up.)
    within(o, [X, y, 1.35], [0, 0, 0], (s) => lathe(s, [[0.84, 0], [0.8, 1.6], [0.74, 2.5, 1], [0.74, 2.9]], 18))
    // The motor: a round body with cooling ribs along it, a cowl on its end, a box for its cables.
    within(o, [2.3, y, 0], ALONG, (s) => lathe(s, [[0.001, -2.1], [0.9, -2.1, 1], [1.3, -1.85], [1.32, 1.5, 1], [1.56, 1.5, 1], [1.56, 2.2], [1.35, 2.4, 1], [0.001, 2.4]], 22))
    for (let k = 0; k < 20; k++) { const a = (k / 20) * Math.PI * 2; o.box([2.13, y + Math.cos(a) * 1.4, Math.sin(a) * 1.4], [3.1, 0.34, 0.1], [a, 0, 0]) }
    o.box([1.8, y + 1.75, 0], [1.3, 0.75, 1.1]); o.box([1.8, y + 2.17, 0], [1.42, 0.12, 1.22])
    return o
  }
  // The bed: two rails on a slab, and the feet.
  o.box([0, 0.3, 0], [9.6, 0.6, 3.9]); for (const s of [-1, 1]) o.box([0, 0.75, s * 1.3], [9.2, 0.34, 0.5])
  for (const x of [1.0, 3.4]) for (const s of [-1, 1]) { o.box([x, 1.25, s * 1.05], [0.7, 0.9, 0.55]); o.box([x, 0.98, s * 1.5], [0.28, 0.2, 0.28]) }
  o.box([X, 0.9, 0], [1.3, 0.9, 2.2])
  // The shaft, its coupling and the bearing between.
  within(o, [-0.9, y, 0], ALONG, (s) => lathe(s, drumOf(0.24, -0.6, 1.3), 10))
  within(o, [-0.15, y, 0], ALONG, (s) => lathe(s, [[0.3, -0.34, 1], [0.66, -0.34, 1], [0.66, -0.05, 1], [0.5, -0.05, 1], [0.5, 0.05, 1], [0.66, 0.05, 1], [0.66, 0.34, 1], [0.3, 0.34]], 16))
  // Flanges: where the water comes in (its end), and on the outlet's top; the casing's own belt.
  within(o, [X - 1.55, y, 0], ALONG, (s) => lathe(s, drumOf(1.3, -0.2, 0.2), 20)); ringBolts([X - 1.55, y, 0], 1.1, ALONG)
  within(o, [X, y + 2.85, 1.35], [0, 0, 0], (s) => lathe(s, drumOf(1.15, -0.2, 0.2), 20)); ringBolts([X, y + 2.85, 1.35], 0.96, [0, 0, 0])
  within(o, [X, y, 0], ALONG, (s) => lathe(s, [[2.1, -0.14, 1], [2.36, -0.14, 1], [2.36, 0.14, 1], [2.1, 0.14]], 24))
  // The guard's ribs on the motor's cowl.
  for (let k = 0; k < 6; k++) { const a = (k / 6) * Math.PI; within(o, [4.72, y, 0], [a, 0, 0], (s) => s.box([0, 0, 0], [0.08, 2.5, 0.12])) }
  return o
}
// The pump men's workbench, 8 long and 2.8 deep, its front to -z: its timber (a top of thick
// planks, legs, a shelf, a back board), or the iron on it (a vice, spanners hung up in order of
// size, a hammer, an oil can).
function bench(iron) {
  const o = new Shape(), rnd = random(44)
  if (!iron) {
    for (let k = 0; k < 4; k++) o.box([(rnd() - 0.5) * 0.12, 3.2, -1.05 + k * 0.7], [8, 0.34, 0.66], [0, 0, 0], 0.05, rnd)
    for (const x of [-3.5, 3.5]) { for (const z of [-1, 1]) o.box([x, 1.52, z], [0.5, 3.04, 0.5]); o.box([x, 0.9, 0], [0.36, 0.36, 1.6]) }
    o.box([0, 2.75, -1.05], [6.6, 0.5, 0.2]); for (let k = 0; k < 3; k++) o.box([0, 1.16, -0.7 + k * 0.7], [7.3, 0.16, 0.62], [0, 0, 0], 0.04, rnd)
    for (let k = 0; k < 4; k++) o.box([0, 3.75 + k * 0.72, 1.3], [7.9, 0.68, 0.16], [0, 0, 0], 0.05, rnd)
    for (const x of [-3.4, 0, 3.4]) o.box([x, 4.85, 1.42], [0.34, 3, 0.14])
    return o
  }
  // The vice: a foot, a fixed jaw, a sliding one on its screw, the bar.
  const V = [-2.7, 3.37, -0.75]
  o.box(add(V, [0, 0.14, 0.1]), [0.9, 0.28, 1]); o.box(add(V, [0, 0.55, 0.3]), [0.6, 0.6, 0.5]); o.box(add(V, [0, 0.95, 0.24]), [1, 0.3, 0.42]); o.box(add(V, [0, 0.6, -0.42]), [0.56, 0.7, 0.34]); o.box(add(V, [0, 0.95, -0.36]), [1, 0.3, 0.3])
  within(o, add(V, [0, 0.56, -1.05]), [Math.PI / 2, 0, 0], (s) => lathe(s, drumOf(0.11, -0.2, 0.9, 0.02), 8)); within(o, add(V, [0, 0.56, -1.12]), ALONG, (s) => lathe(s, drumOf(0.05, -0.5, 0.5, 0.01), 6))
  // Spanners on the board.
  for (let k = 0; k < 6; k++) {
    const x = -0.9 + k * 0.62, L = 1.75 - k * 0.19, w = 0.2 - k * 0.014, z = 1.17
    o.box([x, 5.68 - L / 2, z], [w, L, 0.08])
    for (const e of [0, -L]) { o.box([x - w * 0.95, 5.68 + e + (e ? -0.14 : 0.14), z], [w * 0.75, w * 2.1, 0.1], [0, 0, 0.25]); o.box([x + w * 0.95, 5.68 + e + (e ? -0.14 : 0.14), z], [w * 0.75, w * 2.1, 0.1], [0, 0, -0.25]); o.box([x, 5.68 + e, z], [w * 2.3, w, 0.1]) }
  }
  // The hammer and the oil can.
  o.box([0.5, 3.52, -0.55], [0.95, 0.3, 0.32], [0, 0.5, 0]); within(o, [0.95, 3.5, 0.15], [Math.PI / 2, 0.5, 0], (s) => lathe(s, drumOf(0.08, -0.85, 0.75, 0.02), 7))
  within(o, [2.5, 3.37, -0.2], [0, 0, 0], (s) => lathe(s, [[0.5, 0, 1], [0.5, 0.5], [0.34, 0.72], [0.12, 0.9, 1], [0.12, 1.02], [0.04, 1.02]], 14)); within(o, [2.5, 4.35, -0.2], [-0.9, 0.5, 0], (s) => lathe(s, [[0.06, 0], [0.025, 0.95]], 6))
  return o
}

// The vault's old chest, 7 wide, 5.9 high, 4.5 deep, front to -z: its boards (a barrel lid of
// staves), and its iron (bands, corner straps, hasp, hinges, rivets and carrying rings).
function chest(iron) {
  const o = new Shape(), rnd = random(41), LID = 3.55, R = 2.25
  if (!iron) {
    for (let j = 0; j < 4; j++) { const y = 0.5 + j * 0.86, j1 = () => (rnd() - 0.5) * 0.05; for (const s of [-1, 1]) { o.box([j1(), y, s * (2.1 + j1())], [6.7, 0.8, 0.22], [0, 0, 0], 0.05, rnd); o.box([s * (3.3 + j1()), y, 0], [0.22, 0.8, 4.2], [0, 0, 0], 0.05, rnd) } }
    o.box([0, 1.9, 0], [6.5, 3.3, 4.1])
    for (let k = 0; k < 8; k++) { const a = ((k + 0.5) / 8) * Math.PI; o.box([(rnd() - 0.5) * 0.06, LID + 0.1 + (R - 0.13) * Math.sin(a), -(R - 0.13) * Math.cos(a)], [6.8, 0.24, 0.84], [Math.PI / 2 - a, 0, 0].map((x) => -x), 0.04, rnd) }
    for (const s of [-1, 1]) { const arc = Array.from({ length: 11 }, (_, k) => { const a = (k / 10) * Math.PI; return [s * 3.2, LID + (R - 0.2) * Math.sin(a), -(R - 0.2) * Math.cos(a)] }); o.flat(...(s < 0 ? arc.slice().reverse() : arc)) }
    return o
  }
  const rivet = (x, y, z) => o.box([x, y, z], [0.2, 0.2, 0.14], [0, 0, Math.PI / 4])
  for (const x of [-3, 0, 3]) {
    for (const s of [-1, 1]) { o.box([x, 1.8, s * 2.26], [0.5, 3.5, 0.14]); for (const y of [0.6, 1.8, 3]) rivet(x, y, s * 2.36) }
    for (let k = 0; k < 10; k++) { const a = ((k + 0.5) / 10) * Math.PI; o.box([x, LID + 0.1 + (R + 0.04) * Math.sin(a), -(R + 0.04) * Math.cos(a)], [0.5, 0.14, 0.76], [a - Math.PI / 2, 0, 0]) }
  }
  for (const y of [0.16, 3.42]) { for (const s of [-1, 1]) { o.box([0, y, s * 2.25], [7, 0.3, 0.16]); o.box([s * 3.45, y, 0], [0.16, 0.3, 4.6]) } }
  for (const i of [-1, 1]) for (const k of [-1, 1]) o.box([i * 3.36, 1.8, k * 2.16], [0.34, 3.5, 0.34])
  o.box([0, 3.3, -2.46], [1.15, 1.35, 0.2]); o.box([0, 3.95, -2.5], [0.5, 0.9, 0.22])
  for (const s of [-1, 1]) for (let k = 0; k < 9; k++) { const a = (k / 8) * Math.PI; o.box([s * 3.62, 2.3 - 0.55 * Math.sin(a), 0.55 * Math.cos(a)], [0.13, 0.15, 0.26], [Math.PI / 2 - a, 0, 0]) }
  return o
}

export const SHAPES = {
  crystalA: () => one(3), crystalB: () => one(8), clusterA: () => cluster(5, 6), clusterB: () => cluster(12, 7),
  icicleA: () => spike(2), icicleB: () => spike(9), fringeA: () => fringe(4), fringeB: () => fringe(15),
  cliffA: () => cliff(6), cliffB: () => cliff(17), cliffC: () => cliff(29), icefallA: () => icefall(3), icefallB: () => icefall(22), tongueA: () => icefall(8, true), tongueB: () => icefall(31, true), fish,
  floeA: () => floe(5, false), floeB: () => floe(12, false), floeR: () => floe(9, true), bandA: () => floe(5, false, true), bandB: () => floe(12, false, true), bandR: () => floe(9, true, true),
  cragA: () => crag(4), cragB: () => crag(15), coin: single, hoardA: () => hoard(3, 34), hoardB: () => hoard(16, 24), stackA: () => stack(2, 7), stackB: () => stack(9, 4), dais,
  gatebars: () => gate(false), gateiron: () => gate(true), gatetrack: track, pumpcast: () => pump(false), pumpiron: () => pump(true), benchwood: () => bench(false), benchiron: () => bench(true),
  cracksA: () => cracks(3), cracksB: () => cracks(11), star, halo, ribbonA: () => ribbon(1), ribbonB: () => ribbon(4),
  archring, looseA: () => loose(7), looseB: () => loose(18), rubbleA: () => rubble(5, 13), rubbleB: () => rubble(21, 9),
  chestwood: () => chest(false), chestiron: () => chest(true),
  drum, tyre, cone: () => cone(false), coneband: () => cone(true), rootsA: () => roots(4), rootsB: () => roots(13), mossA: () => moss(6), mossB: () => moss(25), wheel, flange,
}
// Every shape as { name, meshes: [{ pos, nrm, idx }] }, and the Luau table of their boxes.
export function make() {
  const models = [], lines = []
  for (const [name, f] of Object.entries(SHAPES)) {
    const o = f(), lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]
    o.pos.forEach((x, i) => { lo[i % 3] = Math.min(lo[i % 3], x); hi[i % 3] = Math.max(hi[i % 3], x) })
    const v = (g) => `{ x = ${[0, 1, 2].map((k) => r4(g(k))).join(', ').replace(/, (.*), /, ', y = $1, z = ')} }`
    lines.push(`\t${name} = { size = ${v((k) => hi[k] - lo[k])}, centre = ${v((k) => (hi[k] + lo[k]) / 2)} },`)
    models.push({ name, meshes: [{ pos: o.pos, nrm: o.nrm, idx: o.idx }] })
  }
  const lua = `-- GENERATED by tools/models/props/caves.mjs. Don't edit by hand.
-- The meshes of Frostfall Cavern and the sewer under Velora (Catalog model "caves:<name>"): each
-- one's box as it was modelled (size) and where the box's middle sits from its origin (centre). A
-- piece drawing one is stretched to the piece's own size (client/BoneMeshes).
local CaveShapes = {}

CaveShapes.SHAPES = {
${lines.join('\n')}
}

return CaveShapes
`
  return { models, lua }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const here = dirname(fileURLToPath(import.meta.url)), { models, lua } = make()
  writeFileSync(join(here, 'caves.json'), JSON.stringify(models))
  writeFileSync(join(here, '../../../src/shared/CaveShapes.luau'), lua)
}
