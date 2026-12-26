// Models the Sundown Badlands' gold nuggets as real 3D meshes (Kegan, 2026-12-26, asked what the
// yellow thing in the pool was): a craggy, angular lump of gold, three cuts of it. Each is a ball of
// triangles pushed in and out by a handful of flat-faced chunks and hollows, then shaded flat, so
// it catches the light facet by facet. Every facet goes to one of three golds by how it lies: the
// bright ones face up and stand out, the deep ones sit in the hollows and underneath.
//
//   node tools/models/props/nuggets.mjs
//
// Writes tools/models/props/nuggets.json (build.mjs adds each as models "nuggets:<name>:<gold>", uploaded
// with the other meshes; client/DesertNuggets draws them). One unit is one stud, y up, the middle
// at the origin.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const sub = (a, b) => a.map((v, i) => v - b[i])
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const unit = (a) => { const l = Math.hypot(...a) || 1; return a.map((v) => v / l) }

// A ball of triangles: an icosahedron, each triangle split in four n times.
function ball(n) {
  const g = (1 + Math.sqrt(5)) / 2
  const pts = [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]].map(unit)
  let tris = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
  for (let k = 0; k < n; k++) {
    const mids = new Map()
    const mid = (a, b) => {
      const key = a < b ? `${a},${b}` : `${b},${a}`
      if (!mids.has(key)) mids.set(key, pts.push(unit(pts[a].map((v, i) => v + pts[b][i]))) - 1)
      return mids.get(key)
    }
    tris = tris.flatMap(([a, b, c]) => {
      const x = mid(a, b), y = mid(b, c), z = mid(c, a)
      return [[a, x, z], [b, y, x], [c, z, y], [x, y, z]]
    })
  }
  return { pts, tris }
}

function nugget(name, seed, size) {
  let s = seed
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  const way = () => unit([rnd() * 2 - 1, rnd() * 2 - 1, rnd() * 2 - 1])
  // Chunks standing out of the lump and hollows bitten into it, each about one direction.
  const chunks = Array.from({ length: 9 }, () => ({ d: way(), wide: 0.55 + rnd() * 0.25, high: 0.1 + rnd() * 0.17 }))
  const hollows = Array.from({ length: 7 }, () => ({ d: way(), wide: 0.3 + rnd() * 0.2, high: -(0.08 + rnd() * 0.12) }))
  const { pts, tris } = ball(2)
  const out = pts.map((p) => {
    let r = 0.95
    // (Flat on top with steep sides, not a round bump: that is what makes it look broken, not blown up.)
    for (const c of [...chunks, ...hollows]) {
      const a = Math.acos(Math.min(1, Math.max(-1, dot(p, c.d))))
      r += c.high * Math.min(1, Math.max(0, (c.wide - a) / 0.2))
    }
    r += (rnd() - 0.5) * 0.13
    return p.map((v, i) => v * r * size[i])
  })
  const lo = [0, 1, 2].map((k) => Math.min(...out.map((p) => p[k]))), hi = [0, 1, 2].map((k) => Math.max(...out.map((p) => p[k])))
  // (As big as the finds round them: 3 studs along its longest side.)
  const fit = 3 / Math.max(...hi.map((v, k) => v - lo[k]))
  const mid = lo.map((v, k) => (v + hi[k]) / 2)
  const subs = { gold: { pos: [], nrm: [], idx: [] }, bright: { pos: [], nrm: [], idx: [] }, deep: { pos: [], nrm: [], idx: [] } }
  const round = (v) => Math.round(v * 1e4) / 1e4
  for (const t of tris) {
    const [a, b, c] = t.map((i) => sub(out[i], mid).map((v) => v * fit))
    const n = unit(cross(sub(b, a), sub(c, a)))
    const centre = [0, 1, 2].map((k) => (a[k] + b[k] + c[k]) / 3)
    // How far this facet stands out of an even lump, and how much it looks up.
    const stands = Math.hypot(...centre.map((v, k) => v / size[k] / fit))
    const lit = n[1] * 0.45 + (stands - 1) * 1.6 + (rnd() - 0.5) * 0.35
    const to = subs[lit > 0.38 ? 'bright' : lit < -0.34 ? 'deep' : 'gold']
    for (const p of [a, b, c]) {
      to.idx.push(to.pos.length / 3)
      to.pos.push(...p.map(round))
      to.nrm.push(...n.map(round))
    }
  }
  return { name, size: hi.map((v, k) => round((v - lo[k]) * fit)), subs }
}

const models = [nugget('a', 4217, [1.35, 1.1, 1.15]), nugget('b', 90731, [1.25, 1.2, 1.1]), nugget('c', 5551, [1.45, 1.05, 1.15])]
writeFileSync(join(HERE, 'nuggets.json'), JSON.stringify(models))
for (const m of models) console.log(m.name, m.size.join(' x '), Object.entries(m.subs).map(([k, v]) => `${k} ${v.idx.length / 3}`).join(', '))
