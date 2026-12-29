// The kart circuits' ground and scenery (client/KartWorld), sculpted from their centre lines
// (props/karttracks.json) in studs round the circuit's middle: the road with its worn racing line,
// white edges, kerbs with rounded tops, run-off, the wall with its coloured cap, tyre walls,
// catch fencing, and each theme's own land. They go through build.mjs as the race venues'
// scenery does: merged by look and patch of ground, so a whole circuit is a couple of hundred
// parts instead of thousands of boxes.
//
// client/KartWorld adds what depends on which way round the race goes (the start line, boost
// pads, grandstands) and what carries words (the sponsor boards).
import { Scene, at, noise, rand, shade, smooth, within } from './sculpt.mjs'
import { jump } from './kartprops.mjs'
import { flowers, rocks, saguaro, mesa, ridge, tuft, shrub, deadwood } from './landart.mjs'

const S = 10
// Tops, in studs. The race's own flat layers (client/KartWorld Y_*) sit on these.
export const ROAD_Y = 0.2

const THEMES = {
  town: { road: '#6d7379', run: 'Grass|#79bd52', kerb: ['#d8322c', '#f4f4f2'], wall: '#d9dde0', cap: '#c62828' },
  townWinter: { road: '#6d7379', run: 'Snow|#edf2f7', kerb: ['#d8322c', '#f4f4f2'], wall: '#d0d6da', cap: '#c62828' },
  docks: { road: '#686e74', run: 'Concrete|#a9b0b4', kerb: ['#f2b61c', '#2a2c30'], wall: '#c9d0d4', cap: '#f2b61c' },
  desert: { road: '#757170', run: 'Sand|#cf965c', kerb: ['#d8322c', '#f4f1ea'], wall: '#d9cbb9', cap: '#1f63b5' },
}

// A circuit's centre line as a smooth loop: at(s) gives the middle, the left-hand normal, the
// bend and the worn line's place (studs) s studs round.
function lane(t) {
  const n = t.n
  const P = Array.from({ length: n }, (_, i) => [t.x[i] * S, t.z[i] * S])
  const w = (i) => ((i % n) + n) % n
  const L = [0]
  for (let i = 0; i < n; i++) L.push(L[i] + Math.hypot(P[w(i + 1)][0] - P[i][0], P[w(i + 1)][1] - P[i][1]))
  const len = L[n]
  const cr = (a, b, c, d, u) => 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
  const spot = (s) => {
    s = ((s % len) + len) % len
    let lo = 0, hi = n
    while (hi - lo > 1) { const m = (lo + hi) >> 1; if (L[m] <= s) lo = m; else hi = m }
    const u = (s - L[lo]) / (L[lo + 1] - L[lo])
    const [a, b, c, d] = [w(lo - 1), lo, w(lo + 1), w(lo + 2)]
    const p = [0, 1].map((k) => cr(P[a][k], P[b][k], P[c][k], P[d][k], u))
    let nx = t.nx[b] + (t.nx[c] - t.nx[b]) * u, nz = t.nz[b] + (t.nz[c] - t.nz[b]) * u
    const q = Math.hypot(nx, nz)
    const lerp = (A) => A[b] + (A[c] - A[b]) * u
    return { x: p[0], z: p[1], nx: nx / q, nz: nz / q, curve: lerp(t.curve), line: lerp(t.line) * S, s }
  }
  // Places round the loop close enough together that it never looks cut from straight pieces.
  const stops = []
  let last = null
  for (let s = 0; s < len - 1; s += 2.5) {
    const p = spot(s)
    if (!last || s - last.s >= 42 || last.nx * p.nx + last.nz * p.nz < Math.cos(0.052) || Math.abs(p.line - last.line) > 2.4) {
      stops.push(p)
      last = p
    }
  }
  return { len, spot, stops: [...stops, { ...stops[0], s: len }] }
}
const off = (p, o, y) => [p.x + p.nx * o, y, p.z + p.nz * o]

// How far (studs) a place is from the middle of the road, by a coarse grid.
function nearness(t) {
  const cell = 80, grid = new Map()
  for (let i = 0; i < t.n; i++) {
    const k = `${Math.floor((t.x[i] * S) / cell)},${Math.floor((t.z[i] * S) / cell)}`
    ;(grid.get(k) ?? grid.set(k, []).get(k)).push([t.x[i] * S, t.z[i] * S])
  }
  return (x, z) => {
    const cx = Math.floor(x / cell), cz = Math.floor(z / cell)
    for (let r = 0; r < 60; r++) {
      let best = Infinity
      for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) {
        for (const p of grid.get(`${cx + a},${cz + b}`) ?? []) best = Math.min(best, Math.hypot(p[0] - x, p[1] - z))
      }
      if (best <= r * cell || (r > 45 && best < Infinity)) return best
      if (r > 45) return 45 * cell
      if (r > 6) r += 2
    }
    return 60 * cell
  }
}

// Where client/KartWorld stands its grandstands, both ways round: { x, z, ry, half, front, back }.
function stands(tr) {
  const out = []
  for (const t of [tr.there, tr.back]) for (const [i, side] of [[t.n - 22, 1], [8, -1], [t.n - 40, -1]]) {
    const o = side * (tr.wall * S + 26)
    out.push({ x: t.x[i] * S + t.nx[i] * o, z: t.z[i] * S + t.nz[i] * o, ry: Math.atan2(-t.nx[i] * side, -t.nz[i] * side), half: 73, front: 8, back: -39 })
  }
  return out
}
const inStand = (list, x, z, room) => list.some((b) => {
  const dx = x - b.x, dz = z - b.z, c = Math.cos(b.ry), s = Math.sin(b.ry)
  const lx = dx * c - dz * s, lz = dx * s + dz * c
  return Math.abs(lx) < b.half + room && lz < b.front + room && lz > b.back - room
})

// Bends that get kerbs: from where the road starts to turn to a little past it.
function bends(L, min, before, after) {
  const step = 5, n = Math.floor(L.len / step)
  const raw = Array.from({ length: n }, (_, i) => Math.abs(L.spot(i * step).curve) > min)
  const on = Array.from({ length: n }, (_, i) => {
    for (let d = -after; d <= before; d++) if (raw[(((i + d) % n) + n) % n]) return true
    return false
  })
  // [from, to] in studs; the loop starts on the start straight, so none runs over its end.
  const out = []
  for (let i = 0; i < n; i++) if (on[i] && !on[(i + n - 1) % n]) {
    let j = i
    while (on[j % n] && j - i < n) j++
    out.push([i * step, j * step])
  }
  return out
}

function road(sc, tr, L, th) {
  const H = tr.half * S, W = tr.wall * S
  // (Worn in small steps, so the line has no edge to it: darkest under the wheels.)
  const wear = [0.965, 0.93, 0.895, 0.86, 0.895, 0.93, 0.965], out = [13, 10.5, 8, 5.5]
  // Across the road: run-off, the road's edge, white line, tarmac, the worn line, and back.
  const rows = L.stops.map((p) => {
    const m = Math.max(-H + 16, Math.min(H - 16, p.line))
    const U = [[-W - 7, -1.6], [-W - 2, 0], [-H - 9, 0.02], [-H - 2.4, ROAD_Y], [-H + 0.2, ROAD_Y], [-H + 1.5, ROAD_Y], ...out.map((o) => [m - o, ROAD_Y]), ...[...out].reverse().map((o) => [m + o, ROAD_Y]), [H - 1.5, ROAD_Y], [H - 0.2, ROAD_Y], [H + 2.4, ROAD_Y], [H + 9, 0.02], [W + 2, 0], [W + 7, -1.6]]
    return U.map(([o, y]) => off(p, o, y))
  })
  const A = 'Asphalt|', line = 'SmoothPlastic|#eceeee'
  const cols = [th.run, th.run, th.run, A + th.road, line, A + th.road, ...wear.map((k) => A + shade(th.road, k)), A + th.road, line, A + th.road, th.run, th.run, th.run]
  sc.sheet(rows, (r, c) => cols[c], 30)
}

// Kerbs along the bends: blocks eight studs long in turn, their tops rounded, a groove between
// them, the ends sloping down into the road.
function kerbs(sc, tr, L, th) {
  const H = tr.half * S
  for (const [a, b] of bends(L, 0.02, 7, 9)) {
    const n = Math.max(2, Math.round((b - a) / 8)), step = (b - a) / n
    for (const side of [1, -1]) for (let k = 0; k < n; k++) {
      const s0 = a + k * step, look = `SmoothPlastic|${th.kerb[k % 2]}`
      const rows = [[0.03, 0.72], [0.4, 1], [step - 0.4, 1], [step - 0.03, 0.72]].map(([d, high]) => {
        const s = s0 + d, p = L.spot(s)
        const end = Math.min(1, Math.min(s - a, b - s) / 14)
        const e = high * (0.25 + 0.75 * smooth(0, 1, end))
        const prof = [[0, 0.05], [0.12, ROAD_Y + 0.12 * e], [1.6, ROAD_Y + 0.42 * e], [3.9, ROAD_Y + 0.72 * e], [5, ROAD_Y + 0.62 * e], [5.5, -0.1]]
        const row = prof.map(([o, y]) => off(p, side * (H - 0.1 + o), y))
        return side > 0 ? row : row.reverse()
      })
      sc.sheet(rows, look, 45)
    }
  }
}

function wall(sc, tr, L, th, clear) {
  const W = tr.wall * S
  const prof = [[0, -0.6], [0.05, 0.9], [0.75, 1.9], [0.9, 5.3], [0.7, 5.5], [0.7, 6.1], [0.95, 6.4], [2.15, 6.4], [2.4, 6.1], [2.4, 5.5], [2.2, 5.3], [2.35, 1.9], [3, 0.9], [3, -0.6]]
  const base = `Concrete|${th.wall}`, foot = `Concrete|${shade(th.wall, 0.86)}`, cap = `SmoothPlastic|${th.cap}`
  const looks = [foot, foot, base, cap, cap, cap, cap, cap, cap, cap, base, foot, foot]
  for (const side of [1, -1]) {
    const rows = L.stops.map((p) => {
      const row = prof.map(([o, y]) => off(p, side * (W + o), y))
      return side > 0 ? row : row.reverse()
    })
    sc.sheet(rows, (r, c) => looks[side > 0 ? c : looks.length - 1 - c], 32)
    // Iron feet along the back, where the wall's lengths are bolted together.
    for (let s = 11; s < L.len; s += 24) {
      const p = L.spot(s), ry = Math.atan2(p.nx * side, p.nz * side)
      if (!clear(p.x + p.nx * side * (W + 6), p.z + p.nz * side * (W + 6), W + 2)) continue
      sc.box('Metal|#59636b', at(...off(p, side * (W + 2.6), 0), ry), 0.9, 5.2, 0.8)
    }
  }
}

// Tyre walls on the outside of tight bends: stacks of three bolted together, the middle tyre
// painted, a red and white belt round the front.
function tyres(sc, tr, L, th) {
  const W = tr.wall * S
  let k = 0
  for (const [a, b] of bends(L, 0.078, 2, 2)) {
    for (let s = a; s < b; s += 5.5) {
      const p = L.spot(s)
      if (Math.abs(p.curve) < 0.03) continue
      const side = p.curve < 0 ? 1 : -1
      const M = at(...off(p, side * (W - 2.5), 0), s)
      const rub = 'SmoothPlastic|#26282b', paint = k++ % 2 ? 'SmoothPlastic|#e8e9e8' : `SmoothPlastic|${th.cap === '#1f63b5' ? '#1f63b5' : '#cf2f2a'}`
      const prof = []
      for (let i = 0; i < 3; i++) {
        const l = i === 1 ? paint : rub
        prof.push([2.05, i * 1.75, l], [2.6, i * 1.75 + 0.45, l], [2.6, i * 1.75 + 1.3, l])
      }
      prof.push([2.05, 5.25, rub], [1.4, 5.25, rub], [1.3, 4.6, rub])
      sc.lathe(prof, 10, M, { cap: 'SmoothPlastic|#111214', crease: 50 })
    }
  }
}

// Catch fencing behind the wall round the outside of the bends: posts leaning in at the top, three
// cables and a net.
function fence(sc, tr, L, clear) {
  const W = tr.wall * S + 4.4
  for (const [a, b] of bends(L, 0.045, 4, 6)) {
    const mid = L.spot((a + b) / 2)
    const side = mid.curve < 0 ? 1 : -1
    const n = Math.max(1, Math.round((b - a) / 17))
    let run = []
    const flush = () => {
      if (run.length > 1) {
        const net = [[0, 6.2], [0, 14.4], [-1.9, 16.6]]
        const rows = run.map((p) => net.map(([o, y]) => off(p, side * (W + o), y)))
        sc.sheet(rows, 'SmoothPlastic|#aeb8bf|0.72', 60)
        sc.sheet(rows.map((r) => [...r].reverse()), 'SmoothPlastic|#aeb8bf|0.72', 60)
        for (const [o, y] of [[0, 7], [0, 10.7], [0, 14.4], [-1.9, 16.6]]) sc.tube('Metal|#7b868e', run.map((p) => off(p, side * (W + o), y)), 0.1, 4)
      }
      run = []
    }
    for (let i = 0; i <= n; i++) {
      const p = L.spot(a + ((b - a) * i) / n)
      const c = off(p, side * W, 0)
      if (!clear(c[0], c[2], tr.wall * S + 3)) { flush(); continue }
      run.push(p)
      sc.tube('Metal|#59636b', [off(p, side * W, -0.5), off(p, side * W, 14.4), off(p, side * (W - 1.9), 16.8)], 0.32, 6)
    }
    flush()
  }
}

// Rubber laid down into the bends and across the run-off: pairs of long dark smears.
function skids(sc, tr, L, th) {
  const r = rand(91), H = tr.half * S
  const look = `SmoothPlastic|${shade(th.road, 0.45)}|0.68`
  for (const [a, b] of bends(L, 0.05, 3, 3)) for (let k = 0; k < 2; k++) {
    const from = a - 45 + r() * (b - a) * 0.8, long = 45 + r() * 45, drift = (r() - 0.5) * 16
    for (const w of [-2.6, 2.6]) {
      const rows = []
      for (let i = 0; i <= 8; i++) {
        const u = i / 8, p = L.spot(from + long * u)
        const o = Math.max(-H + 5, Math.min(H - 5, p.line + drift * u * u + (k ? 5 : -4))) + w
        const wide = 0.75 * Math.sin(Math.PI * Math.min(1, u * 0.96 + 0.02)) ** 0.6
        rows.push([off(p, o - wide, 0.42), off(p, o + wide, 0.42)])
      }
      sc.sheet(rows, look)
    }
  }
}

function desert(sc, tr, L, clear, near) {
  const N = noise(5), W = tr.wall * S
  const sand = 'Sand|#d6a068'
  // The land: level by the track, rolling dunes further out.
  const lift = (x, z) => {
    const d = near(x, z)
    const k = smooth(W + 12, W + 260, d)
    return -0.45 + k * (10 + 15 * N(x / 330, 0, z / 330, 3)) * (0.35 + 0.65 * smooth(W, W + 500, d))
  }
  const X = 1500, Z = 1400, g = 50
  const hs = new Map()
  const h = (x, z) => { const k = `${x},${z}`; if (!hs.has(k)) hs.set(k, Math.hypot(x / X, z / Z) > 0.93 ? -3 : lift(x, z)); return hs.get(k) }
  const rows = []
  for (let z = -Z; z <= Z; z += g) { const row = []; for (let x = -X; x <= X; x += g) row.push([x, h(x, z), z]); rows.push(row) }
  sc.sheet(rows, (r, c) => (rows[r][c][1] < -2.9 && rows[r + 1][c + 1][1] < -2.9 ? null : sand), 70)
  const ground = (x, z) => {
    const fx = Math.floor(x / g) * g, fz = Math.floor(z / g) * g, u = (x - fx) / g, v = (z - fz) / g
    if (Math.abs(x) >= X || Math.abs(z) >= Z) return -0.45
    return (h(fx, fz) * (1 - u) + h(fx + g, fz) * u) * (1 - v) + (h(fx, fz + g) * (1 - u) + h(fx + g, fz + g) * u) * v
  }
  const r = rand(53)
  // Mesas and buttes, bigger the further out they stand.
  const big = []
  for (let k = 0; k < 900 && big.length < 40; k++) {
    const x = (r() - 0.5) * 2500, z = (r() - 0.5) * 2300, d = near(x, z)
    const w = 34 + r() * 60 * smooth(100, 500, d) + r() * 26
    if (d < W + w * 1.25 + 30 || !clear(x, z, W + w + 24)) continue
    if (big.some((m) => Math.hypot(m[0] - x, m[1] - z) < (m[2] + w) * 1.12)) continue
    big.push([x, z, w])
    mesa(sc, at(x, ground(x, z) - 2, z, r() * 6), { w, h: (0.55 + r() * 0.75) * w + 14, seed: 100 + k, butte: r() < 0.3, detail: d < 420 ? 1 : 0 })
  }
  const free = (x, z, room) => clear(x, z, W + room) && !big.some((m) => Math.hypot(m[0] - x, m[1] - z) < m[2] * 1.35 + room * 0.3)
  // Along both sides of the wall, thickest close to it: saguaros, boulders, brush and dry grass.
  const beside = (step, seed, from, wide, room, make) => {
    const q = rand(seed)
    for (const side of [1, -1]) for (let s = q() * step; s < L.len; s += step * (0.6 + q() * 0.8)) {
      const p = L.spot(s), o = side * (W + from + q() * q() * wide)
      const x = p.x + p.nx * o, z = p.z + p.nz * o
      if (free(x, z, room)) make(x, ground(x, z), z, q, (o * side - W) < 30)
    }
  }
  beside(80, 71, 12, 110, 9, (x, y, z, q, near) => saguaro(sc, at(x, y - 0.3, z, q() * 6, 0.85 + q() * 0.5), Math.floor(q() * 1e4), near ? 1 : 0))
  beside(48, 72, 9, 60, 7, (x, y, z, q) => rocks(sc, at(x, y - 0.4, z, q() * 6, 2.4 + q() * q() * 7), { look: q() < 0.5 ? '#b5663f' : '#c17a4c', near: q() < 0.3, pick: q() }))
  beside(36, 73, 7, 50, 5, (x, y, z, q) => tuft(sc, at(x, y - 0.1, z, q() * 6, 1.6 + q() * 1.5), '#b89a55', '#94793d', q()))
  beside(95, 74, 8, 70, 6, (x, y, z, q) => shrub(sc, at(x, y - 0.2, z, q() * 6, 2.6 + q() * 2.4), '#9a9e60', q(), true))
  beside(340, 75, 16, 60, 10, (x, y, z, q) => deadwood(sc, at(x, y - 0.2, z, q() * 6, 1 + q() * 0.4), Math.floor(q() * 1e4)))
  // And over the open ground.
  for (let k = 0, n = 0; k < 900 && n < 64; k++) {
    const x = (r() - 0.5) * 2200, z = (r() - 0.5) * 2000
    if (!free(x, z, 70)) continue
    n++
    const y = ground(x, z), pick = r()
    if (pick < 0.45) saguaro(sc, at(x, y - 0.3, z, r() * 6, 1 + r() * 0.5), 300 + k, 0)
    else if (pick < 0.7) rocks(sc, at(x, y - 0.6, z, r() * 6, 5 + r() * 10), { look: '#b5663f', near: false, pick: r() })
    else shrub(sc, at(x, y - 0.2, z, r() * 6, 3 + r() * 3), '#9a9e60', r())
  }
  ridge(sc, { r: 1650, deep: 420, lo: 70, hi: 230, seed: 17, foot: '#c98a5c', bands: ['#b5663f', '#c67a4b', '#a9583a', '#cd8857'], flat: true })
  // (Low, and no paler than the haze makes it: a tall pale one read as a see-through cut-out in the sky.)
  ridge(sc, { r: 2150, deep: 420, lo: 130, hi: 300, seed: 19, foot: '#bf8f78', bands: ['#a96f55', '#a0674f', '#b17a5f'], flat: true, haze: 0.12 })
}

// A level platform (a quay, a pavement) wherever inside(x, z) < 0: its edge follows the line where
// that crosses nought. Returns the edge as short lengths { x, z, nx, nz (pointing out), len }.
function platform(sc, inside, [x0, x1, z0, z1], step, y, top, side, drop) {
  const f = new Map()
  const F = (i, j) => { const k = `${i},${j}`; if (!f.has(k)) f.set(k, inside(x0 + i * step, z0 + j * step)); return f.get(k) }
  const V = [], ids = new Map(), Fs = [], edges = []
  const put = (x, z) => { const k = `${Math.round(x * 50)},${Math.round(z * 50)}`; if (!ids.has(k)) { ids.set(k, V.length); V.push([x, y, z]) } return ids.get(k) }
  const NX = Math.ceil((x1 - x0) / step), NZ = Math.ceil((z1 - z0) / step)
  for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) {
    const c = [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]], v = c.map(([a, b]) => F(a, b))
    if (v.every((q) => q >= 0)) continue
    const poly = [], cut = []
    for (let k = 0; k < 4; k++) {
      const m = (k + 1) % 4, P = (q) => [x0 + c[q][0] * step, z0 + c[q][1] * step]
      if (v[k] < 0) poly.push(P(k))
      if (v[k] < 0 !== v[m] < 0) {
        const u = v[k] / (v[k] - v[m]), a = P(k), b = P(m), q = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u]
        poly.push(q)
        cut.push([q, v[k] < 0])
      }
    }
    Fs.push({ v: poly.map((q) => put(...q)), l: top })
    if (cut.length === 2) {
      const [a, b] = cut[0][1] ? [cut[0][0], cut[1][0]] : [cut[1][0], cut[0][0]]
      const l = Math.hypot(b[0] - a[0], b[1] - a[1])
      if (l > 0.01) edges.push({ a, b, x: (a[0] + b[0]) / 2, z: (a[1] + b[1]) / 2, nx: -(b[1] - a[1]) / l, nz: (b[0] - a[0]) / l, len: l })
    }
  }
  sc.mesh(V, Fs, 30)
  const SV = [], SF = []
  for (const e of edges) {
    const n = SV.length
    SV.push([e.a[0], y, e.a[1]], [e.b[0], y, e.b[1]], [e.b[0], y - drop, e.b[1]], [e.a[0], y - drop, e.a[1]])
    SF.push({ v: [n, n + 1, n + 2, n + 3], l: side })
  }
  sc.mesh(SV, SF, 60)
  return edges
}
// Places every `gap` studs or so along such an edge.
const every = (edges, gap) => { let s = gap / 2; return edges.filter((e) => { s += e.len; if (s < gap) return false; s = 0; return true }) }

export const BOXES = ['#b23a34', '#2c62a0', '#2f7a4d', '#d9812e', '#2b808c', '#8a5a44', '#c9cdd0']
// A shipping container: ribbed sides and roof, a frame with corner castings, doors with their bars.
export function container(sc, M, color, r) {
  const w = 11.5, h = 12, l = 28, look = `Metal|${color}`, dark = `Metal|${shade(color, 0.72)}`
  const ribs = 8, V = [], F = []
  for (const sd of [1, -1]) {
    const row = []
    for (let i = 0; i <= ribs * 2; i++) row.push([sd * (w / 2 - (i % 2 ? 0.75 : 0.3)), -l / 2 + 0.8 + ((l - 1.6) * i) / (ribs * 2)])
    const rows = row.map(([x, z]) => [[x, 0.6, z], [x, h - 0.6, z]])
    const n = V.length
    V.push(...rows.flat())
    for (let i = 0; i < ribs * 2; i++) { const a = n + i * 2; F.push({ v: sd > 0 ? [a, a + 1, a + 3, a + 2] : [a, a + 2, a + 3, a + 1], l: look }) }
  }
  sc.mesh(V, F, 20, M)
  sc.box(look, M, w - 0.8, h - 0.7, l - 0.8, { y: 0.4 })
  for (const x of [-1, 1]) {
    for (const z of [-1, 1]) sc.box(dark, M, 0.9, h, 0.9, { x: x * (w / 2 - 0.45), z: z * (l / 2 - 0.45) })
    sc.box(dark, M, 0.7, 0.8, l - 1.6, { x: x * (w / 2 - 0.35), y: h - 0.8 })
  }
  for (const z of [-1, 1]) {
    sc.box(dark, M, w - 1.6, 0.8, 0.7, { z: z * (l / 2 - 0.35), y: h - 0.8 })
    for (const x of z > 0 ? [-3.4, -1.1, 1.1, 3.4] : []) sc.box('Metal|#c4cbd0', M, 0.3, h - 1.6, 0.3, { x, z: z * (l / 2 - 0.2), y: 0.8 })
    sc.box('SmoothPlastic|#e9ecee', M, 2.2, 1.5, 0.12, { x: 2.3, y: 7.8, z: z * (l / 2 - 0.32) })
  }
}
// A ship-to-shore crane, its boom out over the water (the place's +z).
export function crane(sc, M, color) {
  const a = `Metal|${color}`, b = `Metal|${shade(color, 0.82)}`, steel = 'Metal|#4a555d'
  const rod = (p, q, r, l = b) => sc.tube(l, [p, q], r, 4, M, { cap: false, crease: 20 })
  for (const x of [-17, 17]) for (const z of [-16, 16]) {
    sc.box(a, M, 3.4, 92, 3.4, { x, z, y: 3 })
    sc.box(steel, M, 5, 3.4, 9, { x, z, bevel: 0.6 })
    for (const w of [-2.8, 0, 2.8]) sc.lathe([[1.1, -0.7, steel], [1.1, 0.7, steel]], 8, within(M, tiltZ(x, 0.9, z + w)), { cap: steel })
  }
  for (const x of [-17, 17]) {
    sc.box(b, M, 2.6, 3, 29, { x, y: 9 })
    sc.box(b, M, 2.4, 2.6, 29, { x, y: 50 })
    rod([x, 12, -14.5], [x, 50, 14.5], 0.7); rod([x, 53, 14.5], [x, 91, -14.5], 0.7)
  }
  for (const z of [-16, 16]) { sc.box(b, M, 31, 2.8, 2.4, { z, y: 50 }); sc.box(a, M, 38, 5, 4, { z, y: 91 }) }
  // The boom: two girders laced together, carrying the driver's cab and the hoist.
  for (const x of [-4, 4]) sc.box(a, M, 1.6, 5, 170, { x, y: 96, z: 34, under: true })
  for (let z = -48; z <= 116; z += 13) { sc.box(b, M, 6.4, 1, 1, { z, y: 96.4 }); if (z < 116) rod([-3.4, 100.6, z], [3.4, 100.6, z + 13], 0.35) }
  for (const x of [-5.2, 5.2]) { rod([x, 104.6, -48], [x, 104.6, 118], 0.16, steel); for (let z = -48; z <= 118; z += 16.6) rod([x, 100.8, z], [x, 104.6, z], 0.16, steel) }
  sc.box('Metal|#e8ebed', M, 15, 11, 24, { y: 101, z: -24, bevel: 0.7 })
  sc.box('Metal|#aeb6bb', M, 6, 2.6, 8, { y: 112, z: -24 })
  // The mast and its stays.
  rod([-9, 96, 14], [-1.5, 142, 9], 1.3, a); rod([9, 96, 14], [1.5, 142, 9], 1.3, a); rod([-5.4, 118, 11.6], [5.4, 118, 11.6], 0.7)
  for (const x of [-3, 3]) { rod([x * 0.5, 142, 9], [x, 101, 72], 0.4, steel); rod([x * 0.5, 142, 9], [x, 101, 112], 0.4, steel); rod([x * 0.5, 142, 9], [x, 101, -46], 0.4, steel) }
  sc.box('Metal|#e8ebed', M, 7, 7, 8, { y: 87.6, z: 36, x: 0, bevel: 0.6, under: true })
  sc.box('Glass|#27343c', M, 7.3, 3.6, 6.4, { y: 89.6, z: 37.2 })
  for (const x of [-3, 3]) for (const z of [52, 60]) rod([x, 96, z], [x, 60, z], 0.14, steel)
  sc.box('Metal|#d9812e', M, 8.5, 2.2, 27, { y: 58, z: 56, under: true })
}
const tiltZ = (x, y, z) => (p) => [x + p[1], y + p[2], z + p[0]]

export function boat(sc, M, color) {
  const ring = (y, k, l) => Array.from({ length: 14 }, (_, i) => { const a = (i / 14) * Math.PI * 2, c = Math.cos(a), s = Math.sin(a); return [c * 6.4 * k * (s > 0 ? 1 - 0.75 * s ** 3 : 1), y + (s > 0 ? s * s * 1.8 * (y + 3) / 6 : 0), (s > 0 ? s * 17 : Math.sign(s) * Math.min(1, Math.abs(s) * 1.5) * 13) * l] })
  sc.loft([ring(-3, 0.55, 0.8), ring(0.4, 0.9, 0.95), ring(1.2, 0.96, 0.98), ring(3, 1, 1), ring(3.3, 0.9, 0.93), ring(2, 0.86, 0.9)], ['SmoothPlastic|#7d2b28', 'SmoothPlastic|#f0f2f3', `SmoothPlastic|${color}`, 'Wood|#9b6b43', 'SmoothPlastic|#dfe3e5'], { capTop: 'WoodPlanks|#b98a5c', crease: 35 }, M)
  sc.box('SmoothPlastic|#f3f4f4', M, 7.4, 6, 9, { y: 2, z: -2, bevel: 0.6 })
  sc.box('Glass|#2b3c47', M, 7.6, 2.2, 7.6, { y: 5, z: -2 })
  sc.box(`SmoothPlastic|${color}`, M, 8.6, 0.6, 10.4, { y: 8, z: -2, bevel: 0.25 })
  sc.tube('Metal|#cfd5d9', [[0, 8, -4], [0, 17, -4.5]], [0.25, 0.14], 5, M)
}

export function lighthouse(sc, M) {
  const white = 'SmoothPlastic|#f3f2ee', red = 'SmoothPlastic|#c4352e', stone = 'Rock|#8f989d'
  sc.lathe([[31, -6, stone], [27, 3, stone], [24, 6, stone], [23, 7, stone]], 22, M, { cap: 'Concrete|#b9c0c4', wobble: (a, k) => (k < 3 ? 1 + 0.07 * Math.sin(a * 5 + k) + 0.05 * Math.sin(a * 11) : 1) })
  const bands = []
  for (let i = 0; i < 6; i++) bands.push([12.4 - i * 0.95, 7 + i * 15, i % 2 ? white : red], [11.5 - i * 0.95, 22 + i * 15, i % 2 ? white : red])
  sc.lathe(bands, 24, M, { crease: 30 })
  sc.lathe([[6.6, 95, white], [9.4, 98.4, white], [9.4, 100, 'Metal|#39444b'], [5.6, 100, 'Glass|#fff0b8|0.25'], [5.6, 110, 'Metal|#39444b'], [6.6, 110, red], [6.6, 111, red], [3.6, 115, red], [0.8, 118, red]], 20, M, { cap: red, crease: 30 })
  sc.lathe([[2, 100.2, 'Neon|#ffe9a0'], [2.6, 103, 'Neon|#ffe9a0'], [2, 107, 'Neon|#ffe9a0']], 10, M, { cap: 'Neon|#ffe9a0' })
  for (let i = 0; i < 12; i++) { const a = (i / 12) * Math.PI * 2, x = Math.cos(a), z = Math.sin(a); sc.tube('Metal|#39444b', [[x * 9, 100, z * 9], [x * 9, 103.4, z * 9]], 0.16, 4, M); sc.tube('Metal|#39444b', [[x * 5.65, 100, z * 5.65], [x * 5.65, 110, z * 5.65]], 0.16, 4, M) }
  const rail = Array.from({ length: 25 }, (_, i) => [Math.cos((i / 24) * Math.PI * 2) * 9, 103.4, Math.sin((i / 24) * Math.PI * 2) * 9])
  sc.tube('Metal|#39444b', rail, 0.18, 4, M)
  sc.box('WoodPlanks|#6a4630', M, 4.6, 8, 1.2, { y: 7, z: 11.9 })
  sc.box(white, M, 6, 9, 0.8, { y: 7, z: 11.6 })
  for (const [y, z] of [[36, 10.1], [62, 8.5], [84, 7.1]]) { sc.box(white, M, 3.4, 5, 0.9, { y: y - 0.7, z }); sc.box('Glass|#2b3c47', M, 2.2, 3.6, 1.1, { y, z }) }
}

function docks(sc, tr, L, clear, near) {
  const W = tr.wall * S, r = rand(31)
  const lh = [-200, 100]
  // Cranes first: the quay reaches out under each.
  const cranes = []
  for (const [side, step, from] of [[1, 760, 300], [-1, 900, 700]]) for (let s = from; s < L.len; s += step) for (const back of [0, 60, -60, 130]) {
    const p = L.spot(s + back), o = side * (W + 74), x = p.x + p.nx * o, z = p.z + p.nz * o
    if (!clear(x, z, W + 60) || Math.hypot(x - lh[0], z - lh[1]) < 160 || cranes.some((c) => Math.hypot(c.x - x, c.z - z) < 260)) continue
    cranes.push({ x, z, ry: Math.atan2(p.nx * side, p.nz * side) })
    break
  }
  const inside = (x, z) => Math.min(near(x, z) - W - 62, ...cranes.map((c) => Math.hypot(c.x - x, c.z - z) - 44), ...stands(tr).map((b) => Math.hypot(b.x - x, b.z - z) - 84))
  const quay = 'Concrete|#a9b0b4'
  const edge = platform(sc, (x, z) => Math.max(inside(x, z), W + 1.5 - near(x, z)), [-1100, 1100, -1000, 1000], 22, -0.12, quay, `Concrete|${shade('#a9b0b4', 0.78)}`, 5).filter((e) => near(e.x, e.z) > W + 12)
  // The quay's edge: a stone coping with a yellow line, tyres hung down its side, bollards.
  for (const e of edge) {
    const M = at(e.x, 0, e.z, Math.atan2(e.nx, e.nz))
    sc.box('Concrete|#c3c9cc', M, e.len + 0.5, 1.1, 2.4, { y: -0.4, z: -1 })
    sc.box('SmoothPlastic|#e8b52a', M, e.len + 0.2, 0.3, 0.7, { y: -0.12, z: -4 })
  }
  for (const e of every(edge, 56)) {
    const M = at(e.x, 0, e.z, Math.atan2(e.nx, e.nz))
    sc.lathe([[1.5, 0.6, 'Metal|#2f373d'], [1.1, 1.1, 'Metal|#2f373d'], [1, 2.6, 'Metal|#2f373d'], [1.7, 3, 'Metal|#2f373d'], [1.6, 3.6, 'Metal|#2f373d']], 9, within(M, at(0, 0, -1.2)), { cap: 'Metal|#2f373d' })
    for (const x of [-9, 9]) sc.lathe([[2.2, 0, 'SmoothPlastic|#26282b'], [2.2, 1.1, 'SmoothPlastic|#26282b'], [1.2, 1.4, 'SmoothPlastic|#26282b']], 9, within(M, (p) => [x + p[0], -1.9 + p[2], 0.3 + p[1]]), { cap: 'SmoothPlastic|#111214' })
  }
  // The harbour's water, in long low waves, with a line of foam along the quay.
  const N = noise(8), rows = []
  const X = 1900, g = 76
  for (let z = -X; z <= X; z += g) { const row = []; for (let x = -X; x <= X; x += g) row.push([x + 20 * N(x / 90, 1, z / 90, 1), -3.4 + 0.75 * N(x / 120, 5, z / 120, 2), z + 20 * N(x / 90, 9, z / 90, 1)]); rows.push(row) }
  sc.sheet(rows, 'Glass|#3f94b4', 70)
  {
    const V = [], F = []
    for (const e of edge) {
      const n = V.length, w = 2.6 + 1.6 * N(e.x / 14, 0, e.z / 14, 1)
      V.push([e.a[0], -2.45, e.a[1]], [e.a[0] + e.nx * w, -2.5, e.a[1] + e.nz * w], [e.b[0] + e.nx * w, -2.5, e.b[1] + e.nz * w], [e.b[0], -2.45, e.b[1]])
      F.push({ v: [n, n + 1, n + 2, n + 3], l: 'SmoothPlastic|#eef7fa|0.45' })
    }
    sc.mesh(V, F, 60)
  }
  for (const c of cranes) crane(sc, at(c.x, -0.1, c.z, c.ry), '#f0ae22')
  // Containers in stacks behind the wall, with room to walk between.
  const put = []
  for (const side of [1, -1]) for (let s = 20; s < L.len; s += 36 + (r() < 0.22 ? 34 : 0)) {
    const p = L.spot(s), o = side * (W + 26), x = p.x + p.nx * o, z = p.z + p.nz * o
    if (!clear(x, z, W + 21) || cranes.some((c) => Math.hypot(c.x - x, c.z - z) < 46)) continue
    const ry = Math.atan2(p.nx, p.nz) + Math.PI / 2, n = 1 + Math.floor(r() * r() * 3.6)
    // (Inside a bend they'd fan into each other.)
    if (put.some((c) => Math.hypot(c.x - x, c.z - z) < 33.5 + 16 * Math.abs(Math.sin(c.ry - ry)))) continue
    put.push({ x, z, ry })
    const first = Math.floor(r() * BOXES.length)
    for (let k = 0; k < n; k++) container(sc, at(x + (r() - 0.5) * 0.6, -0.1 + k * 12.05, z + (r() - 0.5) * 0.6, ry + (r() - 0.5) * 0.03), BOXES[(first + k * 3) % BOXES.length], r)
  }
  lighthouse(sc, at(lh[0], 0, lh[1], 2.2))
  for (const [i, b] of [[-80, 230, '#c4352e'], [150, 300, '#2c62a0'], [-310, 190, '#2f7a4d'], [30, 130, '#e0a52a'], [760, 100, '#2c62a0'], [-780, -250, '#c4352e'], [300, -620, '#2f7a4d'], [-420, 620, '#e0a52a']].entries()) {
    if (inside(b[0], b[1]) > 22) boat(sc, at(b[0], -3.2, b[1], i * 1.7, 1.25), b[2])
  }
  ridge(sc, { r: 1660, deep: 260, lo: 55, hi: 190, seed: 11, foot: '#7fa45f', bands: ['#6f9a52', '#648f4b', '#5c8747'], haze: 0.3, mat: 'Grass' })
  ridge(sc, { r: 2020, deep: 360, lo: 230, hi: 500, seed: 13, foot: '#6f8b7a', bands: ['#71897f', '#7b8f91', '#8899a5'], snow: 400, haze: 0.45, mat: 'Rock' })
}

// Main Street's circuit: a paved walk round the outside of the wall with hedges in stone troughs
// and flags on poles, office towers beyond the shops, hills behind.
function town(sc, tr, L, clear, near, winter) {
  const W = tr.wall * S, r = rand(17)
  const inside = (x, z) => Math.max(near(x, z) - W - 27, W + 1.5 - near(x, z))
  const edge = platform(sc, inside, [-1100, 1100, -1000, 1000], 22, 0.02, winter ? 'Pavement|#d5d9dc' : 'Pavement|#d6cdbb', 'Concrete|#b9b4a8', 1).filter((e) => near(e.x, e.z) > W + 12)
  for (const e of edge) sc.box('Concrete|#c9c5bb', at(e.x, 0, e.z, Math.atan2(e.nx, e.nz)), e.len + 0.3, 1.1, 1.3, { y: -0.5 })
  const hedge = winter ? '#5c7a5c' : '#4f8c3b'
  let k = 0
  for (const side of [1, -1]) for (let s = 14; s < L.len; s += 44, k++) {
    const p = L.spot(s), o = side * (W + 13), x = p.x + p.nx * o, z = p.z + p.nz * o
    if (!clear(x, z, W + 9)) continue
    const M = at(x, 0, z, Math.atan2(p.nx * side, p.nz * side))
    if (k % 3 !== 2) {
      sc.box('Concrete|#bdb9af', M, 17, 2.4, 4.4, { bevel: 0.35, top: 'Ground|#5c4433' })
      const N = noise(k + 40)
      const ring = (y, i) => Array.from({ length: 16 }, (_, q) => { const a = (q / 16) * Math.PI * 2, c = Math.cos(a), t = Math.sin(a), n = 1 + 0.12 * N(c * 3, y, t * 3, 2); return [Math.sign(c) * Math.abs(c) ** 0.45 * (7.6 - i) * n, y + 0.3 * N(c * 4, 9, t * 4, 1), Math.sign(t) * Math.abs(t) ** 0.6 * (1.75 - i * 0.6) * n] })
      sc.loft([ring(2.2, 0.2), ring(3.4, 0), ring(5, 0.1), ring(5.8, 0.8)], `Grass|${hedge}`, { capTop: winter ? 'Snow|#f4f8fb' : `Grass|${shade(hedge, 1.1)}`, crease: 70 }, M)
      if (!winter) for (let f = 0; f < 3; f++) flowers(sc, within(M, at(-5 + f * 5, 2.2, -1.9, f, 1.5)), ['#e8536b', '#f2c230', '#f4f4f2'][(k + f) % 3], r())
    } else {
      sc.lathe([[1, 0, 'Metal|#4a555d'], [0.9, 0.8, 'Metal|#4a555d'], [0.35, 1.2, 'Metal|#d5dadd'], [0.22, 27, 'Metal|#d5dadd']], 8, M, { cap: 'Metal|#d5dadd' })
      sc.lathe([[0.1, 26.8, 'Metal|#e0b040'], [0.5, 27.4, 'Metal|#e0b040'], [0.1, 28, 'Metal|#e0b040']], 8, M)
      const c = ['#d8322c', '#1f63b5', '#f2b61c', '#2f9a57'][(k / 3 | 0) % 4], rows = []
      for (let i = 0; i <= 7; i++) { const u = i / 7; rows.push([[0.3 + u * 9.5, 26.2 - u * 1.4, 1.1 * u * Math.sin(u * 7 + k)], [0.3 + u * 9.5, 20.6 - u * 1.2, 1.1 * u * Math.sin(u * 7 + k + 0.5)]].map(M)) }
      // (Not Fabric: Roblox draws it far darker, and a flag came out like a plank.)
      sc.sheet(rows, `SmoothPlastic|${c}`, 60); sc.sheet(rows.map((q) => [...q].reverse()), `SmoothPlastic|${c}`, 60)
    }
  }
  // The city beyond: towers with their windows set in between piers, stepped tops and roof plant.
  const wallC = ['#cdd3d6', '#d9c9b2', '#b5674e', '#a9b4bb', '#e3e0d8'], glass = ['#5e86a2', '#4f7690', '#6f94aa']
  for (let i = 0; i < 40; i++) {
    const a = (i / 40) * Math.PI * 2 + r() * 0.1, d = 1010 + (i % 2) * 150 + r() * 120, w = 74 + r() * 60, h = 120 + r() * 250 * (i % 2 ? 1.25 : 0.8)
    const M = at(Math.cos(a) * d * 1.12, -1, Math.sin(a) * d, -a + Math.PI / 2 + (r() - 0.5) * 0.3)
    const c = wallC[Math.floor(r() * wallC.length)], body = `Concrete|${c}`, pane = `Glass|${glass[i % 3]}`
    const tiers = h > 240 ? [[1, 0.62], [0.78, 0.3], [0.5, 0.08]] : [[1, 0.94], [0.45, 0.06]]
    let y = 0
    for (const [k2, share] of tiers) {
      const ww = w * k2, hh = h * share
      sc.box(pane, M, ww - 3, hh, ww - 3, { y })
      const piers = Math.max(3, Math.round(ww / 13))
      for (const q of [0, 1, 2, 3]) {
        const T = within(M, at(0, 0, 0, (q * Math.PI) / 2))
        for (let p = 0; p <= piers; p++) sc.box(body, T, 3, hh, 2, { x: -ww / 2 + 1.5 + ((ww - 3) * p) / piers, z: ww / 2 - 1, y })
        const floors = Math.max(1, Math.round(hh / 19))
        for (let f = 0; f <= floors; f++) sc.box(body, T, ww, 4, 1.3, { z: ww / 2 - 0.9, y: y + Math.min(hh - 4, (hh * f) / floors) })
      }
      y += hh
      sc.box(body, M, ww + 1.6, 3, ww + 1.6, { y, top: winter ? 'Snow|#eef3f7' : `Concrete|${shade(c, 0.8)}` })
      y += 2
    }
    sc.tube('Metal|#7b868e', [[w * 0.12, y, 0], [w * 0.12, y + 34, 0]], [0.9, 0.2], 5, M)
  }
  const green = winter ? ['#d9e3e8', '#e3ebef', '#edf2f5'] : ['#7fae5a', '#72a34f', '#679846']
  ridge(sc, { r: 1500, deep: 300, lo: 45, hi: 165, seed: 3, foot: green[0], bands: green, haze: 0.2, mat: winter ? 'Snow' : 'Grass' })
  ridge(sc, { r: 1900, deep: 380, lo: 230, hi: 500, seed: 7, foot: '#6f8b7a', bands: ['#71897f', '#7b8f91', '#8899a5'], snow: winter ? 250 : 400, haze: 0.42, mat: 'Rock' })
}

export function kartScene(tr, season) {
  const sc = new Scene()
  const th = THEMES[tr.theme === 'town' && season === 'winter' ? 'townWinter' : tr.theme]
  const L = lane(tr.there), near = nearness(tr.there), seats = stands(tr)
  const clear = (x, z, d) => near(x, z) > d && !inStand(seats, x, z, Math.max(3, d - tr.wall * S))
  let was = 0
  const mark = (n) => { if (process.env.ART_LOG) console.log(`  ${n}: ${sc.tris - was}`); was = sc.tris }
  road(sc, tr, L, th)
  mark('road')
  kerbs(sc, tr, L, th)
  mark('kerbs')
  wall(sc, tr, L, th, clear)
  mark('wall')
  tyres(sc, tr, L, th)
  mark('tyres')
  fence(sc, tr, L, clear)
  mark('fence')
  skids(sc, tr, L, th)
  mark('skids')
  for (const p of tr.there.ramps) jump(sc, at(p.x * S, 0, p.z * S, p.h), p.w * S, p.l * S)
  if (tr.theme === 'desert') desert(sc, tr, L, clear, near)
  else if (tr.theme === 'docks') docks(sc, tr, L, clear, near)
  else town(sc, tr, L, clear, near, season === 'winter')
  mark('land')
  return sc
}
