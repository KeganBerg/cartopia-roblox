// Models the arch that stands where a Themed Street begins and the strings of flags along it
// (shared/ThemedStreets, client/StreetArches; the look Kegan approved 2027-01-02).
//
//   node tools/models/props/streets.mjs
//
// Writes tools/models/props/streets.json: { name, role, m } for "streets:<name>:<role>" (build.mjs),
// one mesh a colour, given its colour by the theme. arch1 and flags1 span a road, arch2 and flags2
// an avenue. One unit is one stud, y up from the pavement, across the road along x, read from both
// sides along z. The name's letters are the client's own.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { Scene, at } from './sculpt.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
// Half way out to a post: on the sidewalk, between the kerb and the lots (a tile is 20 studs).
const HALF = { 1: 8.6, 2: 18.6 }
const LOW = 12.4, SIDE = 15.5 // the board's underside and its top at the posts (trucks go under)
const RISE = { 1: 2.5, 2: 3.4 } // how much higher it is in the middle

const line = (n, f) => Array.from({ length: n + 1 }, (_, i) => f((i / n) * 2 - 1))

function arch(lanes) {
  const s = new Scene({ patch: 1e6, across: 0.5 })
  const half = HALF[lanes], rise = RISE[lanes], N = 28 * lanes
  const top = (t, d = 0) => SIDE + rise * (1 - t * t) - d
  for (const side of [-1, 1]) {
    const M = at(side * half, 0, 0)
    // A stepped foot, a tapering shaft with collars, and a ball on a cap.
    s.lathe([[1.18, 0], [1.18, 0.5], [1.1, 0.6], [0.98, 0.68], [0.98, 1.5], [0.9, 1.62]], 28, M, { look: () => 'post', crease: 35 })
    s.lathe([[0.9, 1.6], [1.0, 1.7], [1.02, 1.82], [0.94, 1.94], [0.72, 2.02], [0.6, 2.2]], 28, M, { look: () => 'trim', crease: 50 })
    s.lathe([[0.6, 2.1], [0.5, 3.4], [0.47, 11.1]], 28, M, { look: () => 'post', crease: 40 })
    s.lathe([[0.47, 7.0], [0.62, 7.08], [0.66, 7.25], [0.62, 7.42], [0.47, 7.5]], 28, M, { look: () => 'trim', crease: 60 })
    s.lathe([[0.47, 11.0], [0.64, 11.1], [0.7, 11.3], [0.64, 11.5], [0.52, 11.6]], 28, M, { look: () => 'trim', crease: 60 })
    s.lathe([[0.56, 11.5], [0.56, SIDE + 0.5]], 28, M, { look: () => 'post', crease: 40 })
    s.lathe([[0.56, SIDE + 0.45], [0.82, SIDE + 0.55], [0.88, SIDE + 0.72], [0.82, SIDE + 0.88], [0.4, SIDE + 0.98], [0.3, SIDE + 1.15],
      ...Array.from({ length: 11 }, (_, i) => { const a = -Math.PI / 2 + 0.38 + ((Math.PI - 0.38) * i) / 10; return [Math.max(0.001, Math.cos(a) * 0.78), SIDE + 1.84 + Math.sin(a) * 0.78] })], 28, M, { look: () => 'trim', crease: 50 })
    // A curl of iron in the corner under the board.
    const curl = Array.from({ length: 27 }, (_, i) => {
      const k = i / 26, a = -Math.PI / 2 + k * Math.PI * 2.35, r = 0.95 - 0.68 * k
      return [side * (half - 1.62 - Math.cos(a) * r * -1 - 0.0), LOW - 1.15 + Math.sin(a) * r, 0]
    })
    s.tube('trim', [[side * (half - 0.45), LOW - 2.9, 0], [side * (half - 0.75), LOW - 2.5, 0], [side * (half - 1.15), LOW - 2.2, 0], ...curl], 0.13, 10)
  }
  // The board: a slab with an arched top, a step back inside its frame.
  const X = half - 0.3
  const slab = (z, y0, drop, w, l, out) => {
    const up = line(N, (t) => [t * w, top((t * w) / half, drop), z]), low = line(N, (t) => [t * w, y0, z])
    const V = [...low, ...up], n = N + 1, F = []
    for (let i = 0; i < N; i++) F.push({ v: out > 0 ? [i, i + 1, n + i + 1, n + i] : [i + 1, i, n + i, n + i + 1], l })
    s.mesh(V, F, 30)
  }
  for (const out of [1, -1]) slab(out * 0.3, LOW, 0, X, 'board', out)
  // The frame: round rails top and bottom, and a thin line inset on each face.
  s.tube('trim', line(N, (t) => [t * X, top((t * X) / half) + 0.1, 0]), 0.42, 14, null, { crease: 50 })
  s.tube('trim', line(2, (t) => [t * X, LOW - 0.05, 0]), 0.38, 14, null, { crease: 50 })
  const W = X - 0.95
  for (const out of [1, -1]) {
    const z = out * 0.31
    const up = line(N, (t) => [t * W, top((t * W) / half, 0.78), z])
    const ring = [...up, ...line(N, (t) => [-t * W, LOW + 0.78, z])]
    s.tube('trim', [...ring, ring[0]], 0.075, 8, null, { crease: 60, cap: false })
  }
  return s
}

// Two slim poles and a string between them, hung with pennants in three colours by turns.
function flags(lanes) {
  const s = new Scene({ patch: 1e6, across: 0.5 })
  const half = HALF[lanes], HIGH = 13.6, SAG = lanes === 1 ? 1.35 : 2
  for (const side of [-1, 1]) {
    const M = at(side * half, 0, 0)
    s.lathe([[0.62, 0], [0.62, 0.35], [0.5, 0.5], [0.4, 0.95], [0.27, 1.15]], 20, M, { look: () => 'post', crease: 45 })
    s.lathe([[0.26, 1.1], [0.2, HIGH + 0.35]], 20, M, { look: () => 'post', crease: 40 })
    s.lathe([[0.2, HIGH + 0.25], [0.34, HIGH + 0.32], [0.34, HIGH + 0.46], [0.16, HIGH + 0.55],
      ...Array.from({ length: 9 }, (_, i) => { const a = -Math.PI / 2 + 0.4 + ((Math.PI - 0.4) * i) / 8; return [Math.max(0.001, Math.cos(a) * 0.42), HIGH + 0.94 + Math.sin(a) * 0.42] })], 20, M, { look: () => 'trim', crease: 50 })
  }
  const y = (x) => HIGH - SAG * (1 - (x / half) ** 2)
  s.tube('rope', line(24 * lanes, (t) => [t * half, y(t * half), 0]), 0.07, 6)
  const N = 9 * lanes, gap = (half * 2) / N
  for (let i = 0; i < N; i++) {
    const x = -half + gap * (i + 0.5), w = gap * 0.39, h = 1.75, ROWS = 7, COLS = 4
    // A pennant with a soft ripple, both faces drawn (a hair apart, so neither flickers).
    for (const out of [1, -1]) {
      const V = [], F = []
      for (let r = 0; r <= ROWS; r++) for (let c = 0; c <= COLS; c++) {
        const k = r / ROWS, u = (c / COLS) * 2 - 1, px = u * w * (1 - k * 0.97)
        V.push([x + px, (k === 0 ? y(x + px) : y(x) * k + y(x + px) * (1 - k)) - k * h, Math.sin(k * 3.4 + i * 1.7 + u * 0.9) * 0.16 * k + out * 0.02])
      }
      const id = (r, c) => r * (COLS + 1) + c
      for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
        const q = [id(r + 1, c), id(r + 1, c + 1), id(r, c + 1), id(r, c)]
        F.push({ v: out > 0 ? q : q.reverse(), l: 'abc'[i % 3] })
      }
      // (Each face by itself: shaded with the other they'd cancel out.)
      s.mesh(V, F, 60)
    }
  }
  return s
}

const out = []
for (const [name, s] of [['arch1', arch(1)], ['arch2', arch(2)], ['flags1', flags(1)], ['flags2', flags(2)]]) {
  const looks = new Map()
  for (const sub of s.subs.values()) {
    const to = looks.get(sub.look) ?? looks.set(sub.look, { look: sub.look, pos: [], nrm: [], idx: [] }).get(sub.look)
    const from = to.pos.length / 3
    for (const v of sub.pos) to.pos.push(v)
    for (const v of sub.nrm) to.nrm.push(v)
    for (const v of sub.idx) to.idx.push(v + from)
  }
  for (const sub of [...looks.values()].sort((a, b) => (a.look < b.look ? -1 : 1))) {
    // Points that are the same in every way are one.
    const ids = new Map(), m = { pos: [], nrm: [], idx: [] }
    for (const v of sub.idx) {
      const p = sub.pos.slice(v * 3, v * 3 + 3), n = sub.nrm.slice(v * 3, v * 3 + 3), k = [...p, ...n].join()
      if (!ids.has(k)) { ids.set(k, ids.size); m.pos.push(...p); m.nrm.push(...n) }
      m.idx.push(ids.get(k))
    }
    out.push({ name, role: sub.look, m })
    console.log(name, sub.look, m.idx.length / 3, 'triangles')
  }
}
writeFileSync(join(HERE, 'streets.json'), JSON.stringify(out))
