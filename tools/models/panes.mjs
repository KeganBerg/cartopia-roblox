// Where each car's windshield and rear window are, for the rain that runs over them (client/RainGlass).
// A car's glass is one shape all the way round, so this feels for its front and back: rays from ahead (and
// behind) find where glass is the outermost thing there, in from the pillars, down to the hood and up to
// the roof. Each window is three strips side by side, each from its foot to its top with how much it bows out.
//
//   panes(data) -> { car: { front: [...], back: [...] } }, in web units from the car's middle on the ground:
//     [ half width at the foot, half width at the top,
//       middle strip: foot y z, top y z, bow y z,
//       the strip on the +x side: foot x y z, top x y z, bow y z,
//       how far that strip's outer edge falls back (z for each x) ]

import { apply } from './wells.mjs'

const CLEAR = -0.008 // anything of the car this far in front of the glass is over it (a dash pokes a hair through a thin windscreen)
const NEAR = 0.05 // and this far in front of it cover it (the hood's crown, further off, doesn't)
const UNDER = 0.045 // glass with the car's skin this little above it runs on under the hood
const LEAN = 0.12 // glass facing at least this much ahead (a sunroof isn't a windshield)
const LEAST = 0.045 // a window shorter than this along the glass has no room for rain

// Triangles sorted into columns by where they are across and up (b 1) or across and along (b 2), so a ray
// looks at only a few.
const CELL = 0.05
function grid(tris, b = 1) {
  const cells = new Map()
  tris.forEach((t, n) => {
    const x0 = Math.floor(Math.min(t[0][0], t[1][0], t[2][0]) / CELL), x1 = Math.floor(Math.max(t[0][0], t[1][0], t[2][0]) / CELL)
    const y0 = Math.floor(Math.min(t[0][b], t[1][b], t[2][b]) / CELL), y1 = Math.floor(Math.max(t[0][b], t[1][b], t[2][b]) / CELL)
    for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) {
      const k = x * 4096 + y
      if (!cells.has(k)) cells.set(k, [])
      cells.get(k).push(n)
    }
  })
  return cells
}
// Every triangle a ray through (x, y) along z meets (b 1), or through (x, z) straight up (b 2): how far
// along it, and how squarely it's met.
function meets(tris, cells, x, y, b = 1) {
  const o = 3 - b, out = []
  for (const n of cells.get(Math.floor(x / CELL) * 4096 + Math.floor(y / CELL)) ?? []) {
    const [A, B, C] = tris[n]
    const p = [B[0] - A[0], B[b] - A[b], B[o] - A[o]], q = [C[0] - A[0], C[b] - A[b], C[o] - A[o]]
    const d = p[0] * q[1] - q[0] * p[1]
    if (Math.abs(d) < 1e-10) continue
    const u = ((x - A[0]) * q[1] - q[0] * (y - A[b])) / d, v = (p[0] * (y - A[b]) - (x - A[0]) * p[1]) / d
    if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue // (on the line between two counts)
    out.push({ at: A[o] + u * p[2] + v * q[2], face: Math.abs(d) / (Math.hypot(p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], d) || 1) })
  }
  return out
}

function window_(glass, rest, box, way) {
  const at = (x, y) => {
    let g = null
    for (const m of meets(glass.tris, glass.cells, x, y)) if (!g || (m.at - g.at) * way > 0) g = m
    if (!g || g.face < LEAN) return null
    if (meets(rest.tris, rest.cells, x, y).some((r) => (r.at - g.at) * way > -CLEAR && (r.at - g.at) * way < NEAR)) return null
    if (meets(rest.skin, rest.down, x, g.at, 2).some((r) => r.at > y + 0.002 && r.at < y + UNDER)) return null
    return g.at
  }
  // The clear stretch of glass up the line at x: the top one that's tall enough (lower down it's a lamp's).
  const STEP = 0.004
  const column = (x) => {
    let best = null, from = null, last = null
    for (let y = box.lo[1]; y <= box.hi[1] + STEP; y += STEP) {
      const z = at(x, y)
      // (A jump in depth is another piece of glass: a lamp's, or the far side's.)
      if (z != null && (last == null || Math.abs(z - last) < 0.06)) {
        from ??= y
        last = z
        if (!best || y - from > best[1] - best[0] || (from > best[1] && y - from > 0.05)) best = [from, y]
      } else {
        from = z == null ? null : y
        last = z
      }
    }
    return best && best[1] - best[0] > 0.02 ? best : null
  }
  // (Felt for just off the middle if a mirror or a dial pokes through there.)
  const tall = (x) => { const c = column(x); return c ? c[1] - c[0] : 0 }
  const m0 = tall(0.045) > tall(0) + 0.02 ? 0.045 : 0
  const mid = column(m0)
  if (!mid) return null
  const edge = (y) => {
    let x = m0
    while (x < 0.6 && at(x + 0.005, y) != null) x += 0.005
    return x
  }
  const high = mid[1] - mid[0]
  // (Its width at the foot from higher up: at its very foot the hood's shoulders come up over its corners.)
  const w4 = edge(mid[0] + high * 0.4), w1 = edge(mid[0] + high * 0.88)
  const w0 = Math.min(w4 * 1.25, Math.max(w4, w4 + ((w4 - w1) * 0.4) / 0.48))
  if (Math.min(w0, w1) < 0.08) return null
  // A strip up the glass: its foot is at x0 across and its top at x1.
  const strip = (x0, x1) => {
    const c0 = column(x0), c1 = column(x1)
    if (!c0 || !c1) return null
    const a = c0[0] + 0.006, b = Math.min(c0[1], c1[1]) - 0.006
    const p = [x0, a, at(x0, a)], q = [x1, b, at(x1, b)]
    if (p[2] == null || q[2] == null || b - a < 0.02) return null
    // How far the glass bows out of the straight line between them, half way up.
    const m = [0, 1, 2].map((k) => (p[k] + q[k]) / 2)
    let z = at(m[0], m[1])
    if (z == null) z = m[2]
    // (Straight out of the glass, not along the ray.)
    const s = [q[1] - p[1], q[2] - p[2]], l = Math.hypot(...s), n = [-s[1] / l, s[0] / l], out = (z - m[2]) * n[1]
    return { p, q, bow: [n[0] * out, n[1] * out], long: Math.hypot(q[0] - p[0], q[1] - p[1], q[2] - p[2]) }
  }
  const c = strip(m0, m0), s = strip((w0 * 2) / 3, (w1 * 2) / 3)
  if (!c || !s || c.long < LEAST) return null
  const y = (s.p[1] + s.q[1]) / 2, x = (s.p[0] + s.q[0]) / 2, dx = (w0 + w1) / 2 / 4
  const zi = at(x - dx, y), zo = at(x + dx, y)
  // (No steeper than the glass really turns between the middle and there: a pillar's edge isn't its slope.)
  const most = 0.3 + 1.5 * Math.abs((s.p[2] + s.q[2] - c.p[2] - c.q[2]) / 2 / x)
  const falls = zi != null && zo != null ? Math.max(-most, Math.min(most, (zo - zi) / (2 * dx))) : 0
  return [w0, w1, c.p[1], c.p[2], c.q[1], c.q[2], ...c.bow, ...s.p, ...s.q, ...s.bow, falls]
}

export function panes(data) {
  const out = {}
  for (const model of data.models) {
    const tint = new Set(data.trimOf?.[model.id]?.tint ?? [])
    if (!tint.size) continue
    const wheels = new Set(data.wheelsOf?.[model.id] ?? [])
    const paint = new Set(model.paint ?? []), glass = [], rest = [], skin = []
    model.pieces.forEach((piece, n) => {
      const g = data.geos[piece.g]
      if (wheels.has(n) || !g?.pos || !g.idx) return
      const group = piece.group != null ? g.groups?.[piece.group] : null
      const from = group ? group.start : 0, to = group ? group.start + group.count : g.idx.length
      const p = []
      for (let i = 0; i < g.pos.length; i += 3) p.push(apply(piece.m, g.pos[i], g.pos[i + 1], g.pos[i + 2]))
      const into = tint.has(n) ? glass : rest
      for (let t = from; t + 2 < to; t += 3) {
        const tri = [p[g.idx[t]], p[g.idx[t + 1]], p[g.idx[t + 2]]]
        into.push(tri)
        if (paint.has(n)) skin.push(tri)
      }
    })
    if (!glass.length) continue
    const box = { lo: [9, 9, 9], hi: [-9, -9, -9] }
    for (const t of glass) for (const v of t) v.forEach((x, k) => { box.lo[k] = Math.min(box.lo[k], x); box.hi[k] = Math.max(box.hi[k], x) })
    const G = { tris: glass, cells: grid(glass) }, R = { tris: rest, cells: grid(rest), skin, down: grid(skin, 2) }
    const front = window_(G, R, box, 1), back = window_(G, R, box, -1)
    if (front || back) out[model.id] = { ...(front ? { front } : {}), ...(back ? { back } : {}) }
  }
  return out
}
