// Finds faces that flicker: two parts' faces in the same plane, facing the same way, overlapping,
// in different colours or materials (a box's six faces; a cylinder's two caps). Reads a parts
// JSON (tools/emulate/arena.luau writes build/arena.json; NAMES=1 adds each part's path).
//
//   node tools/emulate/zfight.mjs build/arena.json [max]
import fs from 'node:fs'
const parts = JSON.parse(fs.readFileSync(process.argv[2] || 'build/arena.json')).parts
const MAX = Number(process.argv[3] || 40)
const EPS = 0.004
const faces = []
parts.forEach((p, i) => {
  if (p.transparency >= 0.98 || !(p.shape === 'Block' || p.shape === 'Cylinder')) return
  const [x, y, z, a, b, c, d, e, f, g, h, k] = p.cf
  const R = [[a, d, g], [b, e, h], [c, f, k]] // columns: the part's x, y, z axes
  const s = p.size.map((v) => v / 2)
  for (let ax = 0; ax < 3; ax++) {
    if (p.shape === 'Cylinder' && ax !== 0) continue
    for (const sg of [-1, 1]) {
      const n = R[ax].map((v) => v * sg)
      const o = [x + n[0] * s[ax], y + n[1] * s[ax], z + n[2] * s[ax]]
      const u = (ax + 1) % 3, w = (ax + 2) % 3
      faces.push({ i, n, o, U: R[u], V: R[w], hu: s[u], hw: s[w], cyl: p.shape === 'Cylinder' })
    }
  }
})
// Bucket by direction and plane offset.
const key = (f) => {
  const n = f.n
  const off = n[0] * f.o[0] + n[1] * f.o[1] + n[2] * f.o[2]
  return [Math.round(n[0] * 50), Math.round(n[1] * 50), Math.round(n[2] * 50), Math.round(off / 0.05)].join(',')
}
const buckets = new Map()
for (const f of faces) {
  const kk = key(f)
  if (!buckets.has(kk)) buckets.set(kk, [])
  buckets.get(kk).push(f)
}
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
// 2D polygon of a face in a plane basis.
function poly(f, B1, B2) {
  const pts = []
  for (const [su, sw] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
    const q = [0, 1, 2].map((j) => f.o[j] + f.U[j] * f.hu * su + f.V[j] * f.hw * sw)
    pts.push([dot(q, B1), dot(q, B2)])
  }
  return pts
}
function clip(subject, clipPoly) {
  let out = subject
  for (let i = 0; i < clipPoly.length; i++) {
    const A = clipPoly[i], Bp = clipPoly[(i + 1) % clipPoly.length]
    const inside = (p) => (Bp[0] - A[0]) * (p[1] - A[1]) - (Bp[1] - A[1]) * (p[0] - A[0]) >= 0
    const inter = (p, q) => {
      const a1 = Bp[1] - A[1], b1 = A[0] - Bp[0], c1 = a1 * A[0] + b1 * A[1]
      const a2 = q[1] - p[1], b2 = p[0] - q[0], c2 = a2 * p[0] + b2 * p[1]
      const det = a1 * b2 - a2 * b1
      return [(b2 * c1 - b1 * c2) / det, (a1 * c2 - a2 * c1) / det]
    }
    const inp = out
    out = []
    for (let j = 0; j < inp.length; j++) {
      const P = inp[j], Q = inp[(j + 1) % inp.length]
      if (inside(Q)) {
        if (!inside(P)) out.push(inter(P, Q))
        out.push(Q)
      } else if (inside(P)) out.push(inter(P, Q))
    }
    if (!out.length) break
  }
  return out
}
const area = (P) => {
  let s = 0
  for (let i = 0; i < P.length; i++) s += P[i][0] * P[(i + 1) % P.length][1] - P[(i + 1) % P.length][0] * P[i][1]
  return s / 2
}
const ccw = (P) => (area(P) < 0 ? P.slice().reverse() : P)
// Is a point inside an opaque box (so a face there can't be seen)? Boxes hashed into 8-stud cells.
const CELL = 8
const grid = new Map()
parts.forEach((p, i) => {
  if (p.transparency > 0.05 || p.shape !== 'Block') return
  const [x, y, z, a, b, c, d, e, f, g, h, k] = p.cf
  const s = p.size.map((v) => v / 2)
  const ex = [Math.abs(a) * s[0] + Math.abs(b) * s[1] + Math.abs(c) * s[2], Math.abs(d) * s[0] + Math.abs(e) * s[1] + Math.abs(f) * s[2], Math.abs(g) * s[0] + Math.abs(h) * s[1] + Math.abs(k) * s[2]]
  if (ex[0] + ex[1] + ex[2] > 600) return
  for (let cx = Math.floor((x - ex[0]) / CELL); cx <= Math.floor((x + ex[0]) / CELL); cx++)
    for (let cy = Math.floor((y - ex[1]) / CELL); cy <= Math.floor((y + ex[1]) / CELL); cy++)
      for (let cz = Math.floor((z - ex[2]) / CELL); cz <= Math.floor((z + ex[2]) / CELL); cz++) {
        const kk = cx + ',' + cy + ',' + cz
        if (!grid.has(kk)) grid.set(kk, [])
        grid.get(kk).push(i)
      }
})
function buried(pt, skip) {
  const list = grid.get(Math.floor(pt[0] / CELL) + ',' + Math.floor(pt[1] / CELL) + ',' + Math.floor(pt[2] / CELL)) || []
  for (const i of list) {
    if (skip.includes(i)) continue
    const p = parts[i]
    const [x, y, z, a, b, c, d, e, f, g, h, k] = p.cf
    const r = [pt[0] - x, pt[1] - y, pt[2] - z]
    const lx = r[0] * a + r[1] * d + r[2] * g, ly = r[0] * b + r[1] * e + r[2] * h, lz = r[0] * c + r[1] * f + r[2] * k
    if (Math.abs(lx) < p.size[0] / 2 && Math.abs(ly) < p.size[1] / 2 && Math.abs(lz) < p.size[2] / 2) return true
  }
  return false
}
const FLOOR_Y = Number(process.env.FLOOR_Y || -1e9)
const hits = []
const seen = new Set()
for (const [kk, list] of buckets) {
  // neighbours in the next offset bucket too
  const [a, b, c, off] = kk.split(',').map(Number)
  const more = buckets.get([a, b, c, off + 1].join(',')) || []
  const all = list.concat(more)
  if (all.length < 2) continue
  for (let x = 0; x < list.length; x++) {
    for (let y = 0; y < all.length; y++) {
      const F = list[x], G = all[y]
      if (F.i === G.i) continue
      const pk = F.i < G.i ? F.i + ':' + G.i : G.i + ':' + F.i
      if (seen.has(pk)) continue
      if (dot(F.n, G.n) < 0.9995) continue
      const dd = dot(F.n, [G.o[0] - F.o[0], G.o[1] - F.o[1], G.o[2] - F.o[2]])
      if (Math.abs(dd) > EPS) continue
      const P = parts[F.i], Q = parts[G.i]
      if (P.color === Q.color && P.material === Q.material) continue
      // the plane basis
      const n = F.n
      const B1 = Math.abs(n[0]) < 0.9 ? [0, n[2], -n[1]] : [-n[2], 0, n[0]]
      const l = Math.hypot(...B1); B1.forEach((v, j) => (B1[j] = v / l))
      const B2 = [n[1] * B1[2] - n[2] * B1[1], n[2] * B1[0] - n[0] * B1[2], n[0] * B1[1] - n[1] * B1[0]]
      const ov = clip(ccw(poly(F, B1, B2)), ccw(poly(G, B1, B2)))
      const ar = ov.length >= 3 ? Math.abs(area(ov)) : 0
      if (ar < 0.004) continue
      seen.add(pk)
      // The overlap's middle, just off the face: buried in a third part, or under the ground?
      const cx = ov.reduce((t, q) => t + q[0], 0) / ov.length, cy = ov.reduce((t, q) => t + q[1], 0) / ov.length
      const off = dot(n, F.o)
      const mid = [0, 1, 2].map((j) => B1[j] * cx + B2[j] * cy + n[j] * (off + 0.06))
      if (n[1] < -0.9 && mid[1] < FLOOR_Y + 0.3) continue
      // (several samples: the middle and toward each corner of the overlap)
      let open = !buried(mid, [F.i, G.i])
      if (!open) {
        for (const q of ov) {
          const pt = [0, 1, 2].map((j) => B1[j] * (cx * 0.3 + q[0] * 0.7) + B2[j] * (cy * 0.3 + q[1] * 0.7) + n[j] * (off + 0.06))
          if (!buried(pt, [F.i, G.i])) { open = true; break }
        }
      }
      if (!open) continue
      hits.push({ ar, a: P, b: Q, at: mid, n })
    }
  }
}
hits.sort((p, q) => q.ar - p.ar)
const groups = new Map()
for (const h of hits) {
  const g = (h.a.name || '?').replace(/\.Part$/, '').split('.').slice(2, 4).join('.') + ' x ' + (h.b.name || '?').split('.').slice(2, 4).join('.')
  groups.set(g, (groups.get(g) || 0) + 1)
}
console.log(`${hits.length} flickering face pairs`)
for (const [g, n] of [...groups].sort((p, q) => q[1] - p[1]).slice(0, MAX)) console.log(String(n).padStart(5), g)
// LOCAL="u,v,yaw,floor" prints spots in that frame (arena space: shared/Arena's U, V, YAW, FLOOR).
const loc = (w) => {
  if (!process.env.LOCAL) return w.map((v) => v.toFixed(2)).join(',')
  const [U, V, Y, F] = process.env.LOCAL.split(',').map(Number)
  const u = w[0] * Math.cos(Y) - w[2] * Math.sin(Y), v = w[0] * Math.sin(Y) + w[2] * Math.cos(Y)
  return [u - U, w[1] - F, v - V].map((q) => q.toFixed(2)).join(',')
}
if (process.env.LIST) for (const h of hits.slice(0, MAX)) console.log(h.ar.toFixed(3), h.a.name, h.a.color, '|', h.b.name, h.b.color, loc(h.at), 'n', h.n.map((v) => v.toFixed(2)).join(','))
