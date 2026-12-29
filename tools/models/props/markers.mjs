// Models the gold star that turns over a player's cars on show in their town (client/TownLife): the
// SHOW button's star as a medal. From the edge in: a bronze side with a rounded edge, a polished
// gold lip, a dark groove, and a star cut into ten facets, light and deep gold by turns, so its
// points read from the town view in any light. Both faces are the same.
//
//   node tools/models/props/markers.mjs
//
// Writes tools/models/props/markers.json (build.mjs adds each as "markers:<name>", uploaded with the
// other meshes). One unit is one stud, y up, the star's middle at the origin, facing along z.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const R = 3.3 // studs from the middle to a point (before its rounding)
const INNER = 0.53 // how deep the notches go
const ARC = 9 // points round each rounded corner (odd, so one is its middle)
const BRONZE = '#a56a28', LIGHT = '#f2c65c', DEEP = '#d08f2a'

// The star's outline moved in by d, its corners rounded (always the same number of points, from
// the middle of the top point round to it again, so two outlines join up).
function outline(d) {
  const sharp = [...Array(10)].map((_, i) => {
    const a = Math.PI / 2 + (i * Math.PI) / 5, r = i % 2 ? INNER : 1
    return [Math.cos(a) * r, Math.sin(a) * r]
  })
  const line = (a, b) => { const x = b[0] - a[0], y = b[1] - a[1], l = Math.hypot(x, y); return { u: [x / l, y / l], n: [-y / l, x / l], at: a } }
  const lines = sharp.map((p, i) => { const e = line(p, sharp[(i + 1) % 10]); return { ...e, at: [e.at[0] + e.n[0] * d, e.at[1] + e.n[1] * d] } })
  const pts = []
  for (let i = 0; i < 10; i++) {
    const a = lines[(i + 9) % 10], b = lines[i]
    const den = a.u[0] * b.u[1] - a.u[1] * b.u[0]
    const t = ((b.at[0] - a.at[0]) * b.u[1] - (b.at[1] - a.at[1]) * b.u[0]) / den
    const c = [a.at[0] + a.u[0] * t, a.at[1] + a.u[1] * t]
    const out = i % 2 === 0
    // Moved in, a point's rounding gets tighter and a notch's wider, so the bands keep their width.
    const r = out ? Math.max(0.035, 0.12 - d) : 0.06 + d
    const half = Math.acos(Math.max(-1, Math.min(1, a.u[0] * b.u[0] + a.u[1] * b.u[1]))) / 2
    const s = out ? 1 : -1, back = r * Math.tan(half)
    const o = [c[0] - a.u[0] * back + a.n[0] * r * s, c[1] - a.u[1] * back + a.n[1] * r * s]
    const from = Math.atan2(-a.n[1] * s, -a.n[0] * s)
    for (let k = 0; k < ARC; k++) {
      const w = from + s * ((2 * half * k) / (ARC - 1))
      pts.push([o[0] + Math.cos(w) * r, o[1] + Math.sin(w) * r])
    }
  }
  const first = (ARC - 1) / 2
  return [...pts.slice(first), ...pts.slice(0, first)]
}

const r4 = (x) => Math.round(x * 1e4) / 1e4
const FLAT = 0.72 // its thickness against the numbers below
const subs = {}
const put = (c, p, n) => { const s = (subs[c] ??= { pos: [], nrm: [], idx: [] }); s.pos.push(...p.map((v, k) => r4(v * R * (k === 2 ? FLAT : 1)))); s.nrm.push(...n.map(r4)); return s.pos.length / 3 - 1 }
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const minus = (a, b) => a.map((v, i) => v - b[i])
const unit = (a) => { const l = Math.hypot(...a) || 1; return a.map((v) => v / l) }
const tilt = (n) => unit([n[0], n[1], n[2] / FLAT]) // (a normal, once it's flattened)

// A band between two outlines [d, z], smooth along the outline.
function band(c, [d0, z0], [d1, z1], side) {
  const p = outline(d0).map(([x, y]) => [x, y, z0 * side]), q = outline(d1).map(([x, y]) => [x, y, z1 * side]), n = p.length
  const ns = p.map((_, i) => {
    const along = minus(p[(i + 1) % n], p[(i + n - 1) % n]), up = minus(q[i], p[i])
    return tilt(cross(along, up).map((v) => v * side))
  })
  const a = p.map((v, i) => put(c, v, ns[i])), b = q.map((v, i) => put(c, v, ns[i]))
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n
    const list = side > 0 ? [a[i], a[j], b[j], a[i], b[j], b[i]] : [a[i], b[j], a[j], a[i], b[i], b[j]]
    subs[c].idx.push(...list)
  }
}
// The cut star: flat facets up to its middle, a point's half and a notch's half to each.
function facets(d, z, top, side) {
  const p = outline(d).map(([x, y]) => [x, y, z * side]), n = p.length, mid = [0, 0, top * side]
  for (let f = 0; f < 10; f++) {
    const c = f % 2 ? DEEP : LIGHT
    const a = p[f * ARC], b = p[((f + 1) * ARC) % n]
    const nn = tilt(cross(minus(a, mid), minus(b, mid)).map((v) => v * side))
    const m = put(c, mid, nn), ids = [...Array(ARC + 1)].map((_, k) => put(c, p[(f * ARC + k) % n], nn))
    for (let k = 0; k < ARC; k++) subs[c].idx.push(...(side > 0 ? [m, ids[k], ids[k + 1]] : [m, ids[k + 1], ids[k]]))
  }
}
for (const side of [1, -1]) {
  band(BRONZE, [0, 0], [0, 0.13], side)
  band(BRONZE, [0, 0.13], [0.018, 0.175], side)
  band(BRONZE, [0.018, 0.175], [0.05, 0.195], side)
  band(LIGHT, [0.05, 0.195], [0.068, 0.222], side)
  band(LIGHT, [0.068, 0.222], [0.118, 0.222], side)
  band(LIGHT, [0.118, 0.222], [0.13, 0.19], side)
  band(BRONZE, [0.13, 0.19], [0.135, 0.15], side)
  band(BRONZE, [0.135, 0.15], [0.17, 0.15], side)
  facets(0.17, 0.15, 0.36, side)
}
const pos = Object.values(subs).flatMap((s) => s.pos)
const size = [0, 1, 2].map((k) => { const v = pos.filter((_, i) => i % 3 === k); return r4(Math.max(...v) - Math.min(...v)) })
writeFileSync(join(HERE, 'markers.json'), JSON.stringify([{ name: 'show', size, subs }]))
console.log('show', size.join(' x '), `${Object.values(subs).reduce((n, s) => n + s.idx.length / 3, 0)} triangles in ${Object.keys(subs).length} tones`)
