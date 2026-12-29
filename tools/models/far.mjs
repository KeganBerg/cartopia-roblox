// A car as it looks from far off (Roblox only): what shows of it from outside, in a handful of meshes of
// a few hundred triangles, for the traffic down the road (client/CarDetail draws it once the real one
// would be only a few dozen pixels long). Its cabin, underside and anything else hidden is left out, its
// windows are solid, and its small bits take the colour of the nearest of its few main ones.
import { MeshoptSimplifier } from 'meshoptimizer'

// How far a surface may move (studs), the longest side of a loose piece still worth drawing, the
// colours kept besides the paint and the windows, and the size of the pictures taken to see what shows.
const ERROR = 0.12, BIT = 0.55, COLOURS = 4, SIZE = 200
const GLASS = '#22323d'

const rgb = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16))
const apart = (a, b) => Math.hypot(...rgb(a).map((x, k) => x - rgb(b)[k]))

// One part's triangles in the car's own space (studs).
function soup(p, meshes) {
  const [kind, x, y, z, qx, qy, qz, qw, sx, sy, sz] = p
  let pos, idx
  if (kind === 'm') {
    const m = meshes.get(p[12])
    pos = m.pos.map((v, i) => (m.size[i % 3] > 1e-6 ? v / m.size[i % 3] : 0))
    idx = m.idx
  } else if (kind === 'b') {
    pos = [0, 1, 2, 3, 4, 5, 6, 7].flatMap((i) => [i & 1 ? 0.5 : -0.5, i & 2 ? 0.5 : -0.5, i & 4 ? 0.5 : -0.5])
    idx = [0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 0, 1, 4, 1, 5, 4, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5]
  } else {
    // (A cylinder along X, or a ball.)
    const rings = kind === 'c' ? [[-0.5, 0], [-0.5, 0.5], [0.5, 0.5], [0.5, 0]] : [-0.5, -0.35, 0, 0.35, 0.5].map((t) => [t, Math.sqrt(Math.max(0, 0.25 - t * t))])
    const n = 10
    pos = rings.flatMap(([t, r]) => Array.from({ length: n }, (_, i) => [t, Math.cos((i / n) * 2 * Math.PI) * r, Math.sin((i / n) * 2 * Math.PI) * r])).flat()
    idx = []
    for (let k = 0; k + 1 < rings.length; k++) for (let i = 0; i < n; i++) {
      const a = k * n + i, b = k * n + ((i + 1) % n)
      idx.push(a, a + n, b, b, a + n, b + n)
    }
  }
  const out = []
  for (let i = 0; i < pos.length; i += 3) {
    const [a, b, c] = [pos[i] * sx, pos[i + 1] * sy, pos[i + 2] * sz]
    const tx = 2 * (qy * c - qz * b), ty = 2 * (qz * a - qx * c), tz = 2 * (qx * b - qy * a)
    out.push(x + a + qw * tx + qy * tz - qz * ty, y + b + qw * ty + qz * tx - qx * tz, z + c + qw * tz + qx * ty - qy * tx)
  }
  return { pos: out, idx }
}

// How many pixels of each triangle show, looking at the car from all round and above.
function shows(P, tris) {
  const seen = new Float64Array(tris.length / 3)
  const mid = [0, 0, 0], lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
  for (let i = 0; i < P.length; i++) { lo[i % 3] = Math.min(lo[i % 3], P[i]); hi[i % 3] = Math.max(hi[i % 3], P[i]) }
  for (let k = 0; k < 3; k++) mid[k] = (lo[k] + hi[k]) / 2
  const R = Math.hypot(...hi.map((h, k) => h - lo[k])) / 2, S = (SIZE / 2 - 1) / R
  const depth = new Float32Array(SIZE * SIZE), who = new Int32Array(SIZE * SIZE), Q = new Float32Array(P.length)
  const views = [[0, 1, 0.001]]
  for (const up of [0.03, 0.5]) for (let i = 0; i < 12; i++) views.push([Math.sin((i / 12) * 2 * Math.PI), up, Math.cos((i / 12) * 2 * Math.PI)])
  for (const v of views) {
    const l = Math.hypot(...v), f = v.map((x) => x / l), rl = Math.hypot(f[0], f[2]) || 1, r = [f[2] / rl, 0, -f[0] / rl]
    const u = [f[1] * r[2] - f[2] * r[1], f[2] * r[0] - f[0] * r[2], f[0] * r[1] - f[1] * r[0]]
    for (let i = 0; i < P.length; i += 3) {
      const a = P[i] - mid[0], b = P[i + 1] - mid[1], c = P[i + 2] - mid[2]
      Q[i] = (a * r[0] + b * r[1] + c * r[2]) * S + SIZE / 2
      Q[i + 1] = (a * u[0] + b * u[1] + c * u[2]) * S + SIZE / 2
      Q[i + 2] = a * f[0] + b * f[1] + c * f[2]
    }
    depth.fill(-Infinity); who.fill(-1)
    for (let t = 0; t < tris.length; t += 3) {
      const [a, b, c] = [tris[t] * 3, tris[t + 1] * 3, tris[t + 2] * 3]
      const d = (Q[b] - Q[a]) * (Q[c + 1] - Q[a + 1]) - (Q[c] - Q[a]) * (Q[b + 1] - Q[a + 1])
      if (Math.abs(d) < 1e-9) continue
      const x0 = Math.max(0, Math.ceil(Math.min(Q[a], Q[b], Q[c]))), x1 = Math.min(SIZE - 1, Math.floor(Math.max(Q[a], Q[b], Q[c])))
      const y0 = Math.max(0, Math.ceil(Math.min(Q[a + 1], Q[b + 1], Q[c + 1]))), y1 = Math.min(SIZE - 1, Math.floor(Math.max(Q[a + 1], Q[b + 1], Q[c + 1])))
      for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
        const s = ((x - Q[a]) * (Q[c + 1] - Q[a + 1]) - (Q[c] - Q[a]) * (y - Q[a + 1])) / d, w = ((Q[b] - Q[a]) * (y - Q[a + 1]) - (x - Q[a]) * (Q[b + 1] - Q[a + 1])) / d
        if (s < 0 || w < 0 || s + w > 1) continue
        const z = Q[a + 2] + (Q[b + 2] - Q[a + 2]) * s + (Q[c + 2] - Q[a + 2]) * w, i = y * SIZE + x
        if (z > depth[i]) { depth[i] = z; who[i] = t / 3 }
      }
    }
    for (const t of who) if (t >= 0) seen[t]++
  }
  return seen
}

// The car's far meshes: [{ color, paint, material, pos, idx }], in studs about the car's own middle.
export function farCar(parts, meshes, looks) {
  const P = [], tris = [], of = []
  for (const p of parts) {
    const look = looks[p[11] - 1], s = soup(p, meshes), base = P.length / 3
    for (const x of s.pos) P.push(x)
    for (const i of s.idx) tris.push(i + base)
    const kind = look.paint ? 'paint' : look.transparency > 0.15 ? 'glass' : look.color
    for (let i = 0; i < s.idx.length; i += 3) of.push([kind, look])
  }
  const seen = shows(P, tris)
  const area = new Map()
  seen.forEach((n, t) => { if (n) area.set(of[t][0], (area.get(of[t][0]) ?? 0) + n) })
  // Its main colours: the ones most of it is in, no two alike.
  const main = []
  for (const [c] of [...area].filter(([c]) => c[0] === '#').sort((a, b) => b[1] - a[1])) if (main.length < COLOURS && main.every((m) => apart(m, c) > 60)) main.push(c)
  const to = (c) => (c[0] !== '#' ? c : main.reduce((m, x) => (apart(x, c) < apart(m, c) ? x : m)))
  const groups = new Map()
  of.forEach(([kind, look], t) => {
    // (A triangle is kept if any of it shows: a sliver between pixels only leaves a hole of its own size.)
    if (!seen[t] || (kind[0] === '#' && !main.length)) return
    const k = to(kind)
    if (!groups.has(k)) groups.set(k, { look: kind === k || kind[0] !== '#' ? look : null, idx: [] })
    const g = groups.get(k)
    if (kind === k) g.look ??= look
    g.idx.push(tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2])
  })
  const out = []
  for (const [k, g] of groups) {
    const m = lean(P, g.idx)
    if (m.idx.length) out.push({ color: k === 'glass' ? GLASS : g.look.color, paint: k === 'paint', material: k === 'glass' ? 'SmoothPlastic' : g.look.material === 'Glass' || g.look.material === 'Neon' ? 'SmoothPlastic' : g.look.material, ...m })
  }
  return out
}

// Fewer triangles, welded by place, without the pieces too small to see.
function lean(P, idx) {
  const at = new Map(), pos = []
  const weld = (list) => list.map((v) => {
    const q = [P[v * 3], P[v * 3 + 1], P[v * 3 + 2]], k = q.map((x) => Math.round(x * 50)).join()
    if (!at.has(k)) { at.set(k, pos.length / 3); pos.push(...q) }
    return at.get(k)
  })
  let w = weld(idx), t = []
  for (let i = 0; i < w.length; i += 3) if (w[i] !== w[i + 1] && w[i + 1] !== w[i + 2] && w[i] !== w[i + 2]) t.push(w[i], w[i + 1], w[i + 2])
  const up = Array.from({ length: pos.length / 3 }, (_, i) => i), root = (x) => { while (up[x] !== x) x = up[x] = up[up[x]]; return x }
  for (let i = 0; i < t.length; i += 3) { up[root(t[i])] = root(t[i + 1]); up[root(t[i + 1])] = root(t[i + 2]) }
  const box = new Map()
  for (let v = 0; v < up.length; v++) {
    const r = root(v), b = box.get(r) ?? box.set(r, [Infinity, Infinity, Infinity, -Infinity, -Infinity, -Infinity]).get(r)
    for (let k = 0; k < 3; k++) { b[k] = Math.min(b[k], pos[v * 3 + k]); b[k + 3] = Math.max(b[k + 3], pos[v * 3 + k]) }
  }
  const small = (r) => { const b = box.get(r); return Math.max(b[3] - b[0], b[4] - b[1], b[5] - b[2]) < BIT }
  const count = new Map()
  for (let i = 0; i < t.length; i += 3) count.set(root(t[i]), (count.get(root(t[i])) ?? 0) + 1)
  // (A plain board, a wing or a step, is as few triangles as it can be already.)
  const big = [], plain = []
  for (let i = 0; i < t.length; i += 3) if (!small(root(t[i]))) (count.get(root(t[i])) <= 12 ? plain : big).push(t[i], t[i + 1], t[i + 2])
  t = big
  if (t.length > 36) t = Array.from(MeshoptSimplifier.simplify(new Uint32Array(t), new Float32Array(pos), 3, 36, ERROR, ['ErrorAbsolute'])[0])
  return { pos, idx: [...t, ...plain] }
}
