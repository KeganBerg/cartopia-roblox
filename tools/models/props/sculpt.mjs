// A small sculpting kit for the race places (props/kartart.mjs, props/venueart.mjs): shapes are
// added in studs, each face with a look ("Material|#colour|see-through"), and come out as smooth
// shaded triangles sorted by look and by patch of ground, ready for build.mjs (addScene).
//
// Everything is seeded, so the same art comes out of every build (the meshes keep their names,
// and only what changed is uploaded again).

export const PATCH = 700 // studs; build.mjs MERGE_CHUNK

export function rand(seed) {
  let s = Math.abs(seed * 9301 + 49297) % 2147483647
  return () => ((s = (s * 16807) % 2147483647) / 2147483647)
}

// Smooth value noise, about -1..1.
export function noise(seed) {
  const r = rand(seed)
  const P = Array.from({ length: 512 }, () => r() * 2 - 1)
  const at = (x, y, z) => P[(x * 157 + y * 311 + z * 73 + (x ^ (z * 19)) + 100000) & 511]
  const f = (t) => t * t * (3 - 2 * t)
  const one = (x, y, z) => {
    const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), u = f(x - X), v = f(y - Y), w = f(z - Z)
    const l = (a, b, t) => a + (b - a) * t
    const sq = (k) => l(l(at(X, Y, k), at(X + 1, Y, k), u), l(at(X, Y + 1, k), at(X + 1, Y + 1, k), u), v)
    return l(sq(Z), sq(Z + 1), w)
  }
  return (x, y, z, oct = 3) => {
    let sum = 0, a = 1, tot = 0
    for (let o = 0; o < oct; o++) {
      sum += one(x, y, z) * a
      tot += a
      a *= 0.5
      x *= 2.03; y *= 2.03; z *= 2.03
    }
    return sum / tot
  }
}

export const smooth = (a, b, x) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)))
  return t * t * (3 - 2 * t)
}
export const mix = (a, b, t) => a + (b - a) * t
export const shade = (hex, k) => '#' + [1, 3, 5].map((i) => Math.round(Math.min(255, Math.max(0, k < 1 ? parseInt(hex.slice(i, i + 2), 16) * k : mix(parseInt(hex.slice(i, i + 2), 16), 255, k - 1)))).toString(16).padStart(2, '0')).join('')
export const blend = (a, b, t) => '#' + [1, 3, 5].map((i) => Math.round(mix(parseInt(a.slice(i, i + 2), 16), parseInt(b.slice(i, i + 2), 16), t)).toString(16).padStart(2, '0')).join('')

// Places: a function taking a point of the shape to the scene. at(x, y, z, turn, size).
export const at = (x, y, z, ry = 0, k = 1) => {
  const c = Math.cos(ry), s = Math.sin(ry)
  const [kx, ky, kz] = Array.isArray(k) ? k : [k, k, k]
  return (p) => [x + p[0] * kx * c + p[2] * kz * s, y + p[1] * ky, z - p[0] * kx * s + p[2] * kz * c]
}
// One place inside another.
export const within = (outer, inner) => (p) => outer(inner(p))
// Turned about the shape's own x (tip) then z (lean), before it is placed.
export const tilt = (rx, rz, M = (p) => p) => {
  const cx = Math.cos(rx), sx = Math.sin(rx), cz = Math.cos(rz), sz = Math.sin(rz)
  return (p) => {
    const y = p[1] * cx - p[2] * sx, z = p[1] * sx + p[2] * cx
    return M([p[0] * cz - y * sz, p[0] * sz + y * cz, z])
  }
}

// The most triangles in one mesh (Roblox takes 20,000; build.mjs merges up to 10,000).
const MOST = 9900
export class Scene {
  // patch: how big a patch of ground a mesh covers; across: patches lie either side of x = 0
  // (or, 0.5, with that line down the middle of one).
  constructor({ patch = PATCH, across = 0 } = {}) {
    this.patch = patch
    this.across = across
    this.subs = new Map()
    this.tris = 0
  }

  // V: points; F: faces { v: [a, b, c(, d)], l: look }, wound so they face out (counter-clockwise
  // seen from outside). Corners between faces that turn less than `crease` degrees are shaded smooth.
  mesh(V, F, crease = 40, M = null) {
    const P = M ? V.map(M) : V
    const tris = []
    for (const f of F) {
      const v = f.v
      for (let k = 1; k + 1 < v.length; k++) {
        const [a, b, c] = [P[v[0]], P[v[k]], P[v[k + 1]]]
        const e = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], g = [c[0] - a[0], c[1] - a[1], c[2] - a[2]]
        const n = [e[1] * g[2] - e[2] * g[1], e[2] * g[0] - e[0] * g[2], e[0] * g[1] - e[1] * g[0]]
        const l = Math.hypot(...n)
        if (l < 1e-7) continue
        tris.push({ v: [v[0], v[k], v[k + 1]], n, u: n.map((x) => x / l), l: f.l })
      }
    }
    // Points in the same place share their shading, whichever ring of the shape they came from.
    const ids = new Map()
    const same = P.map((p) => {
      const k = p.map((x) => Math.round(x * 200)).join()
      if (!ids.has(k)) ids.set(k, ids.size)
      return ids.get(k)
    })
    const round = new Map()
    tris.forEach((t) => t.v.forEach((v) => (round.get(same[v]) ?? round.set(same[v], []).get(same[v])).push(t)))
    const cos = Math.cos((crease * Math.PI) / 180)
    for (const t of tris) {
      const mid = [0, 1, 2].map((k) => (P[t.v[0]][k] + P[t.v[1]][k] + P[t.v[2]][k]) / 3)
      const key = `${t.l}@${Math.floor(mid[0] / this.patch + this.across)},${Math.floor(mid[2] / this.patch)}`
      const sub = this.subs.get(key) ?? this.subs.set(key, { look: t.l, pos: [], nrm: [], idx: [] }).get(key)
      for (const v of t.v) {
        let n = [0, 0, 0]
        for (const o of round.get(same[v])) if (o.u[0] * t.u[0] + o.u[1] * t.u[1] + o.u[2] * t.u[2] >= cos) n = n.map((x, k) => x + o.n[k])
        const l = Math.hypot(...n) || 1
        sub.idx.push(sub.pos.length / 3)
        sub.pos.push(...P[v].map((x) => Math.round(x * 1000) / 1000))
        sub.nrm.push(...n.map((x) => Math.round((x / l) * 1000) / 1000))
      }
      this.tris++
    }
  }

  // A ready shape (props/nature.json's meshes: { pos, nrm, idx }).
  stamp(m, look, M) {
    const V = []
    for (let i = 0; i < m.pos.length; i += 3) V.push([m.pos[i], m.pos[i + 1], m.pos[i + 2]])
    const F = []
    for (let i = 0; i < m.idx.length; i += 3) F.push({ v: [m.idx[i], m.idx[i + 1], m.idx[i + 2]], l: look })
    this.mesh(V, F, 60, M)
  }

  // A box, middle of its base at the place's origin; bevel: its edges cut back this far.
  // under: draws its underside too.
  box(l, M, w, h, d, { y = 0, x = 0, z = 0, bevel = 0, under = false, top = l } = {}) {
    const X = w / 2, Z = d / 2
    if (!bevel) {
      const V = [[-X, 0, -Z], [X, 0, -Z], [X, 0, Z], [-X, 0, Z], [-X, h, -Z], [X, h, -Z], [X, h, Z], [-X, h, Z]].map((p) => [p[0] + x, p[1] + y, p[2] + z])
      const F = [{ v: [4, 7, 6, 5], l: top }, { v: [0, 4, 5, 1], l }, { v: [1, 5, 6, 2], l }, { v: [2, 6, 7, 3], l }, { v: [3, 7, 4, 0], l }]
      if (under) F.push({ v: [0, 1, 2, 3], l })
      return this.mesh(V, F, 10, M)
    }
    // Sides with cut corners, and a cut round the top.
    const b = Math.min(bevel, X * 0.9, Z * 0.9, h * 0.9)
    const ring = (yy, i) => [[-X + i + b, -Z + i], [X - i - b, -Z + i], [X - i, -Z + i + b], [X - i, Z - i - b], [X - i - b, Z - i], [-X + i + b, Z - i], [-X + i, Z - i - b], [-X + i, -Z + i + b]].map(([a, c]) => [a + x, yy + y, c + z])
    this.loft([ring(0, 0), ring(h - b, 0), ring(h, b * 0.8)], [l, l], { capTop: top, capBottom: under ? l : null, crease: 30 }, M)
  }

  // Rings of points (each going round anticlockwise seen from above... the way ring() above does,
  // reversed), joined up; looks: one for each band between rings, or a function (band, side).
  loft(rings, looks, { capTop = null, capBottom = null, crease = 40, open = false } = {}, M = null) {
    const n = rings[0].length
    const V = rings.flat()
    const F = []
    const m = open ? n - 1 : n
    for (let r = 0; r + 1 < rings.length; r++) for (let i = 0; i < m; i++) {
      const j = (i + 1) % n
      const l = typeof looks === 'function' ? looks(r, i) : Array.isArray(looks) ? looks[r] : looks
      if (l) F.push({ v: [r * n + i, (r + 1) * n + i, (r + 1) * n + j, r * n + j], l })
    }
    const cap = (ring, l, up) => {
      const c = [0, 1, 2].map((k) => ring.reduce((s, p) => s + p[k], 0) / n)
      const base = V.length
      V.push(c, ...ring.map((p) => [...p]))
      for (let i = 0; i < n; i++) {
        const a = base + 1 + i, b = base + 1 + ((i + 1) % n)
        F.push({ v: up ? [base, b, a] : [base, a, b], l })
      }
    }
    if (capTop) cap(rings[rings.length - 1], capTop, true)
    if (capBottom) cap(rings[0], capBottom, false)
    this.mesh(V, F, crease, M)
  }

  // Turned on a lathe: profile [[radius, height, look of the band above it]]; or look(band, side).
  lathe(profile, seg, M, { cap = null, crease = 40, wobble = null, start = 0, look = null } = {}) {
    const rings = profile.map(([r, y], k) => Array.from({ length: seg }, (_, i) => {
      const a = start + (i / seg) * Math.PI * 2
      const q = r * (wobble ? wobble(a, k) : 1)
      return [Math.cos(a) * q, y, Math.sin(a) * q]
    }))
    this.loft(rings, look ?? ((r) => profile[r][2] ?? profile[0][2]), { capTop: cap, crease }, M)
  }

  // A rod along a path of points; r: its radius, or one for each point.
  tube(l, path, r, seg = 6, M = null, { cap = true, crease = 60, wobble = null } = {}) {
    const sub = (a, b) => a.map((x, k) => x - b[k])
    const unit = (a) => { const q = Math.hypot(...a) || 1; return a.map((x) => x / q) }
    const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
    let side = null
    const rings = path.map((p, i) => {
      const d = unit(sub(path[Math.min(i + 1, path.length - 1)], path[Math.max(i - 1, 0)]))
      side ??= unit(cross(d, Math.abs(d[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0]))
      const w = unit(cross(side, d))
      side = unit(cross(d, w))
      const q = Array.isArray(r) ? r[i] : r
      return Array.from({ length: seg }, (_, k) => {
        const a = (k / seg) * Math.PI * 2
        const g = q * (wobble ? wobble(a, i) : 1)
        return p.map((x, c) => x + (side[c] * Math.cos(a) + w[c] * Math.sin(a)) * g)
      })
    })
    this.loft(rings, l, { capTop: cap ? l : null, crease }, M)
  }

  // A sheet over a grid of points (rows of columns), facing up when rows run +z and columns +x.
  sheet(rows, look, crease = 50) {
    const n = rows[0].length
    const V = rows.flat()
    const F = []
    for (let r = 0; r + 1 < rows.length; r++) for (let c = 0; c + 1 < n; c++) {
      const l = typeof look === 'function' ? look(r, c) : look
      if (l) F.push({ v: [r * n + c, (r + 1) * n + c, (r + 1) * n + c + 1, r * n + c + 1], l })
    }
    this.mesh(V, F, crease)
  }

  // For build.mjs: [{ look: { mat, c, o }, pos, nrm, idx }].
  pieces() {
    return [...this.subs.values()].flatMap((s) => {
      const [mat, c, o] = s.look.split('|')
      const look = { mat, c, o: 1 - Number(o ?? 0) }
      if (s.idx.length / 3 <= MOST) return [{ ...look, pos: s.pos, nrm: s.nrm, idx: s.idx }]
      // Too much for one mesh: in runs, each with its own corners.
      const out = []
      for (let i = 0; i < s.idx.length; i += MOST * 3) {
        const pos = [], nrm = [], idx = [], seen = new Map()
        for (const v of s.idx.slice(i, i + MOST * 3)) {
          if (!seen.has(v)) { seen.set(v, pos.length / 3); pos.push(...s.pos.slice(v * 3, v * 3 + 3)); nrm.push(...s.nrm.slice(v * 3, v * 3 + 3)) }
          idx.push(seen.get(v))
        }
        out.push({ ...look, pos, nrm, idx })
      }
      return out
    })
  }
}
