// What the drag strips' scenery (props/venueart.mjs) is put together from: huts, houses, trees,
// boats, sheds, street furniture. Sculpted with props/sculpt.mjs, in studs, each about its own
// place with its front toward +z.
import { at, blend, mix, noise, rand, shade, within } from './sculpt.mjs'

const SP = 'SmoothPlastic|'
export const pick = (list, u) => list[Math.min(list.length - 1, Math.floor(u * list.length))]

// A shape cut out of a board: poly [[x, y], ...] anticlockwise seen from the front, from z0 to z1.
// looks: one for each edge, or one for all; face: its front and back.
export function extrude(sc, M, poly, z0, z1, look, face = Array.isArray(look) ? look[0] : look, crease = 25) {
  const n = poly.length, V = [], F = []
  for (const z of [z0, z1]) for (const [x, y] of poly) V.push([x, y, z])
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n, l = Array.isArray(look) ? look[i] : look
    if (l) F.push({ v: [n + i, i, j, n + j], l })
  }
  if (face) {
    F.push({ v: Array.from({ length: n }, (_, i) => n + i), l: face })
    F.push({ v: Array.from({ length: n }, (_, i) => n - 1 - i), l: face })
  }
  sc.mesh(V, F, crease, M)
}
const rod = (sc, l, a, b, r, seg = 5, M = null) => sc.tube(l, [a, b], r, seg, M, { cap: false, crease: 50 })
const both = (sc, rows, look, M = null) => {
  const q = M ? rows.map((r) => r.map(M)) : rows
  sc.sheet(q, look, 60)
  sc.sheet(q.map((r) => [...r].reverse()), look, 60)
}
// A pitched roof over a box w wide and d deep whose walls are h high, its ridge running front to
// back: gable ends in the walls' look, two thick slopes past them, boards along the slopes' ends.
export function gable(sc, M, { w, d, y, rise, over = 1, wall, roof, trim, thick = 0.5 }) {
  const X = w / 2, Z = d / 2, k = rise / X, e = X + over
  if (wall) extrude(sc, M, [[-X, y], [X, y], [0, y + rise]], -Z, Z, [null, null, null], wall)
  for (const s of [-1, 1]) {
    const p = [[0, y + rise], [s * e, y - over * k], [s * e, y - over * k + thick], [0, y + rise + thick]]
    const q = s > 0 ? [p[1], p[2], p[3], p[0]] : [p[0], p[3], p[2], p[1]]
    extrude(sc, M, q, -Z - over, Z + over, roof, trim)
    for (const z of [Z + over, -Z - over]) {
      const b = [[0, y + rise - 0.5], [s * (e + 0.12), y - over * k - 0.5], [s * (e + 0.12), y - over * k + thick + 0.12], [0, y + rise + thick + 0.12]]
      const g = s > 0 ? [b[1], b[2], b[3], b[0]] : [b[0], b[3], b[2], b[1]]
      extrude(sc, M, g, z > 0 ? z : z - 0.35, z > 0 ? z + 0.35 : z, trim)
    }
  }
}
// A window with a frame, glazing bars and a sill, on a wall facing +z at the place's origin
// (its middle at x, bottom at y).
export function window(sc, M, x, y, w, h, z, { frame = SP + '#f4f4f1', glass = 'Glass|#46606e', bars = 1, shutter = null, sill = true, snow = false } = {}) {
  sc.box(frame, M, w + 0.9, h + 0.9, 0.35, { x, y: y - 0.45, z: z + 0.1 })
  sc.box(glass, M, w, h, 0.2, { x, y, z: z + 0.24 })
  for (let i = 1; i <= bars; i++) sc.box(frame, M, 0.22, h, 0.2, { x: x - w / 2 + (w * i) / (bars + 1), y, z: z + 0.32 })
  if (h > 2.4) sc.box(frame, M, w, 0.22, 0.2, { x, y: y + h * 0.55, z: z + 0.32 })
  if (sill) sc.box(frame, M, w + 1.5, 0.35, 0.9, { x, y: y - 0.8, z: z + 0.4, under: true, top: snow ? 'Snow|#f4f8fb' : frame })
  if (shutter) for (const s of [-1, 1]) sc.box(shutter, M, w * 0.42, h + 0.7, 0.28, { x: x + s * (w / 2 + 0.5 + w * 0.21), y: y - 0.35, z: z + 0.12 })
}
export function door(sc, M, x, y, w, h, z, { frame = SP + '#f4f4f1', leaf = SP + '#7a4a30', pane = true } = {}) {
  sc.box(frame, M, w + 1.1, h + 0.55, 0.4, { x, y, z: z + 0.1 })
  sc.box(leaf, M, w, h, 0.25, { x, y, z: z + 0.25 })
  const inset = SP + shade(leaf.split('|')[1], 0.82)
  for (const s of [-1, 1]) sc.box(inset, M, w * 0.34, h * 0.36, 0.12, { x: x + s * w * 0.22, y: y + h * 0.09, z: z + 0.36 })
  if (pane) sc.box('Glass|#46606e', M, w * 0.72, h * 0.3, 0.12, { x, y: y + h * 0.6, z: z + 0.36 })
  sc.box('Metal|#d9b45a', M, 0.3, 0.3, 0.35, { x: x + w * 0.38, y: y + h * 0.48, z: z + 0.45, under: true })
}
// An awning of stripes with a scalloped front edge.
export function awning(sc, M, x, y, w, z, out, drop, c1, c2 = '#f7f6f2') {
  const n = Math.max(4, Math.round(w / 1.9)), k = w / n
  for (let i = 0; i < n; i++) {
    const l = `${SP}${i % 2 ? c2 : c1}`, a = x - w / 2 + i * k, b = a + k
    both(sc, [[[a, y, z], [b, y, z]], [[a, y - drop, z + out], [b, y - drop, z + out]]], l, M)
    const V = [[a, y - drop, z + out], [a, y - drop - 0.6, z + out], [a + k / 2, y - drop - 1.1, z + out], [b, y - drop - 0.6, z + out], [b, y - drop, z + out]]
    sc.mesh(V, [{ v: [0, 1, 2, 3, 4], l }, { v: [4, 3, 2, 1, 0], l }], 30, M)
  }
}
const HUTS = [['#5fb8c4', '#e8625a'], ['#f0a4b4', '#3f8fb0'], ['#f2cf63', '#3b86b5'], ['#86c48c', '#ef8a3d'], ['#8fb4e0', '#f2c230'], ['#ef8f6a', '#2f8f8a']]
// A beach hut: boarded walls on short stilts, a pitched roof, a porch with steps, its door and
// window under a striped awning. About w wide and 14 deep.
export function beachHut(sc, M, seed, w = 18, near = true) { // near: false leaves out what's too small to see from past the finish
  const r = rand(seed + 7), [c, a] = HUTS[Math.floor(r() * HUTS.length)], d = 14, h = 9.4, y = 1.8
  const wall = SP + c, white = SP + '#f6f5f1', deck = 'WoodPlanks|#b48a5e'
  for (const x of [-w / 2 + 1, 0, w / 2 - 1]) for (const z of [-d / 2 + 1, d / 2 + 3.4]) sc.box('Wood|#7d5f43', M, 0.9, y + 1.2, 0.9, { x, y: -1.2, z })
  sc.box(deck, M, w + 0.6, 0.5, d + 5, { y: y - 0.5, z: 2.2, under: true })
  sc.box(wall, M, w, h, d, { y })
  // Boards: a raised strip every so often, front and sides.
  const strip = SP + shade(c, 0.86)
  if (near) for (let x = -w / 2 + 1.8; x < w / 2 - 1; x += 1.8) sc.box(strip, M, 0.24, h, 0.16, { x, y, z: d / 2 })
  if (near) for (const s of [-1, 1]) for (let z = -d / 2 + 2; z < d / 2 - 1; z += 2.4) sc.box(strip, M, 0.16, h, 0.24, { x: (s * w) / 2, y, z })
  for (const s of [-1, 1]) sc.box(white, M, 0.7, h, 0.7, { x: s * (w / 2 - 0.1), y, z: d / 2 - 0.1 })
  gable(sc, M, { w, d, y: y + h, rise: 5.2, over: 1.5, wall, roof: `RoofShingles|${pick(['#e9e4d8', '#7c8f99', '#a4574a', '#5f7f86'], r())}`, trim: white })
  // A round vent in the gable.
  extrude(sc, M, Array.from({ length: 10 }, (_, i) => [Math.cos((i / 10) * 6.283) * 1.1, y + h + 1.9 + Math.sin((i / 10) * 6.283) * 1.1]), d / 2, d / 2 + 0.3, white)
  extrude(sc, M, Array.from({ length: 10 }, (_, i) => [Math.cos((i / 10) * 6.283) * 0.72, y + h + 1.9 + Math.sin((i / 10) * 6.283) * 0.72]), d / 2, d / 2 + 0.36, SP + shade(c, 0.6))
  const flip = r() < 0.5 ? 1 : -1
  door(sc, M, flip * w * 0.22, y, 4, 7, d / 2, { leaf: SP + a })
  window(sc, M, -flip * w * 0.2, y + 3, w * 0.24, 3.4, d / 2, { shutter: r() < 0.6 ? SP + a : null })
  if (r() < 0.6) awning(sc, M, 0, y + h - 0.2, w * 0.92, d / 2, 4, 1.7, a)
  if (!near) return
  // Porch posts and rail, and the steps down.
  const pz = d / 2 + 4.2
  for (const x of [-w / 2 + 0.4, flip * w * 0.22 - 2.8, flip * w * 0.22 + 2.8, w / 2 - 0.4]) if (Math.abs(x) <= w / 2) sc.box(white, M, 0.5, 3.4, 0.5, { x, y, z: pz })
  const gap = [flip * w * 0.22 - 2.8, flip * w * 0.22 + 2.8]
  for (const [p, q] of [[-w / 2 + 0.4, gap[0]], [gap[1], w / 2 - 0.4]]) if (q - p > 1.2) for (const yy of [1.5, 3]) sc.box(white, M, q - p, 0.35, 0.3, { x: (p + q) / 2, y: y + yy, z: pz, under: true })
  for (let i = 0; i < 3; i++) sc.box(deck, M, 5, 0.4, 1.3, { x: flip * w * 0.22, y: y - 0.9 - i * 0.75, z: d / 2 + 5.3 + i * 1.2, under: true })
  // What's left on the porch: a surfboard against the wall, or a lifebuoy.
  if (r() < 0.45) surfboard(sc, within(M, at(-flip * (w / 2 - 1.6), y, d / 2 + 0.7, 0.2, 0.92)), pick(['#e8625a', '#f2c230', '#3b86b5', '#f6f5f1'], r()), a)
  else if (r() < 0.5) ring(sc, within(M, at(-flip * (w / 2 - 1.6), y + 5.4, d / 2 + 0.4)), 1.25, 0.36)
}
// A lifebuoy flat against a wall facing +z.
export function ring(sc, M, R, q) {
  const n = 12
  for (let k = 0; k < 4; k++) {
    const path = []
    for (let i = 0; i <= n / 4; i++) { const a = ((k * n) / 4 + i) * ((Math.PI * 2) / n); path.push([Math.cos(a) * R, Math.sin(a) * R, 0]) }
    sc.tube(SP + (k % 2 ? '#f4f4f1' : '#e0453a'), path, q, 6, M, { cap: false, crease: 80 })
  }
}
// A surfboard stood on its tail, its deck toward +z, with a stripe down the middle.
export function surfboard(sc, M, c1, c2) {
  const h = 10.5, half = (u) => 1.45 * Math.sin(Math.PI * (0.06 + 0.94 * u) ** 0.8) ** 0.55
  const rows = [], back = []
  for (let i = 0; i <= 9; i++) {
    const u = i / 9, w = i === 9 ? 0.05 : half(u), y = u * h, b = 0.7 * (u - 0.45) ** 2
    rows.push([[-w, y, b], [-w * 0.75, y, b + 0.26], [-w * 0.16, y, b + 0.32], [w * 0.16, y, b + 0.32], [w * 0.75, y, b + 0.26], [w, y, b]].map((p) => M(p)).reverse())
    back.push([[-w, y, b], [0, y, b - 0.2], [w, y, b]].map((p) => M(p)))
  }
  sc.sheet(rows, (r, c) => SP + (c === 2 ? c2 : c1), 70)
  sc.sheet(back, SP + shade(c1, 0.9), 70)
}
// A lifeguard's tower: a cabin on braced legs, windows all round, a ramp down, buoy and flag.
export function lifeguard(sc, M) {
  const white = SP + '#f4f4f1', red = SP + '#df4a3c', deck = 'WoodPlanks|#c09a6b'
  for (const x of [-4.4, 4.4]) for (const z of [-4.4, 4.4]) rod(sc, white, [x * 1.25, -1, z * 1.25], [x, 10, z], 0.42, 6, M)
  for (const s of [-1, 1]) { rod(sc, white, [-5, 2, s * 5], [4.6, 8.6, s * 4.6], 0.22, 5, M); rod(sc, white, [s * 5, 2, -5], [s * 4.6, 8.6, 4.6], 0.22, 5, M) }
  sc.box(deck, M, 13, 0.6, 15, { y: 10, z: 1, under: true })
  sc.box(red, M, 9, 3, 9, { y: 10.6, z: -1.4 }); sc.box('Glass|#4a6a7a', M, 8.5, 3, 8.5, { y: 13.6, z: -1.4 })
  for (const x of [-4.3, 0, 4.3]) for (const z of [-5.7, 2.9]) sc.box(white, M, 0.55, 3, 0.55, { x, y: 13.6, z })
  for (const x of [-4.3, 4.3]) sc.box(white, M, 0.55, 3, 0.55, { x, y: 13.6, z: -1.4 })
  sc.box(red, M, 9, 0.9, 9, { y: 16.6, z: -1.4 })
  // Its hipped roof.
  const e = 6.4, V = [[-e, 17.5, -e - 1.4], [e, 17.5, -e - 1.4], [e, 17.5, e - 1.4], [-e, 17.5, e - 1.4], [0, 20.6, -1.4]]
  sc.mesh(V, [{ v: [0, 4, 1], l: white }, { v: [1, 4, 2], l: white }, { v: [2, 4, 3], l: white }, { v: [3, 4, 0], l: white }, { v: [0, 1, 2, 3], l: SP + '#d5d8d8' }], 20, M)
  rod(sc, 'Metal|#c9d0d4', [0, 20, -1.4], [0, 28, -1.4], 0.16, 5, M)
  both(sc, [[[0, 27.8, -1.4], [0, 25, -1.4]], [[2.2, 27.5, -1.1], [2.2, 24.8, -1.1]], [[4.6, 27.6, -1.6], [4.6, 25, -1.6]]], SP + '#f2c230', M)
  for (const x of [-6.2, 6.2]) { for (const z of [-5.8, 1.5, 8.2]) sc.box(white, M, 0.36, 3, 0.36, { x, y: 10.6, z }); sc.box(white, M, 0.36, 0.36, 14.4, { x, y: 13.4, z: 1.2, under: true }) }
  // The ramp to the sand.
  extrude(sc, within(M, (p) => [p[2], p[1], p[0]]), [[8.4, 10], [20.4, 0], [20.4, 0.6], [8.4, 10.6]].map(([a, b]) => [a, b]), -2, 2, deck)
  ring(sc, within(M, at(-2.6, 12.2, 3.35)), 1.1, 0.34)
  door(sc, M, 1.6, 10.6, 3, 5.6, 3.1, { leaf: white, frame: red })
}
// A pier: boards on rows of piles, rails, lamps, and a pavilion at its end. It runs from the place
// toward +z, long studs out over the water; its deck h above it.
export function pier(sc, M, long, h) {
  const deck = 'WoodPlanks|#a87f56', wood = 'Wood|#6f543d', white = SP + '#f4f4f1', W = 7.5
  sc.box(deck, M, W * 2, 0.9, long, { y: h - 0.9, z: long / 2, under: true })
  for (const s of [-1, 1]) sc.box(wood, M, 0.8, 1.3, long, { x: s * W, y: h - 1.5, z: long / 2, under: true })
  for (let z = 6; z < long; z += 17) {
    for (const s of [-1, 1]) rod(sc, wood, [s * (W - 0.8), -8, z], [s * (W - 0.8), h - 0.6, z], 0.75, 7, M)
    sc.box(wood, M, W * 2 + 1, 0.9, 1, { y: h - 2.2, z, under: true })
    rod(sc, wood, [-W + 0.8, -2, z], [W - 0.8, h - 2, z], 0.3, 4, M)
  }
  for (const s of [-1, 1]) {
    for (let z = 1; z < long; z += 8.5) sc.box(white, M, 0.6, 4, 0.6, { x: s * (W - 0.3), y: h, z })
    for (const y of [1.6, 3.7]) sc.box(white, M, 0.35, 0.4, long, { x: s * (W - 0.3), y: h + y, z: long / 2, under: true })
  }
  for (let z = 18; z < long - 30; z += 34) for (const s of [-1, 1]) {
    rod(sc, 'Metal|#38444c', [s * (W - 0.3), h + 3, z], [s * (W - 0.3), h + 11, z], 0.2, 5, M)
    sc.lathe([[0.25, h + 11, 'Metal|#38444c'], [0.75, h + 11.4, 'Glass|#fff1c4'], [0.85, h + 12.6, 'Metal|#38444c'], [0.2, h + 13.2, 'Metal|#38444c']], 6, within(M, at(s * (W - 0.3), 0, z)))
  }
  // The pavilion: eight sides under a tall roof in two stages, open arches between white posts.
  const P = within(M, at(0, h, long + 9)), R = 15
  sc.lathe([[R + 2, -1.4, wood], [R + 2, 0, wood]], 8, P, { cap: deck, start: Math.PI / 8 })
  for (let i = 0; i < 8; i++) {
    const a = Math.PI / 8 + (i / 8) * Math.PI * 2, b = a + Math.PI / 4, q = (k, y, u = a) => [Math.cos(u) * k, y, Math.sin(u) * k]
    rod(sc, wood, q(R, -10), q(R, 0), 0.8, 6, P)
    sc.tube(white, [q(R, 0), q(R, 10)], 0.5, 6, P)
    if (i !== 5) for (const y of [1.6, 3.7]) rod(sc, white, q(R, y), q(R, y, b), 0.22, 4, P)
  }
  sc.lathe([[R - 0.6, 9.4, white], [R + 0.8, 9.4, white], [R + 0.8, 11, SP + '#c4d0d6'], [R - 1, 11, white]], 8, P, { start: Math.PI / 8, crease: 20 })
  const tile = 'RoofShingles|#c9574a'
  sc.lathe([[1, 11, SP + '#e9e6df'], [R + 2.6, 10.6, white], [R + 2.6, 11.2, tile], [6.6, 17, white], [6.6, 18.6, 'Glass|#5b7f90'], [6.6, 20.6, white], [7.8, 20.6, tile], [0.6, 27, tile]], 8, P, { start: Math.PI / 8, crease: 20, cap: tile })
  rod(sc, 'Metal|#c9d0d4', [0, 26, 0], [0, 36, 0], 0.18, 5, P)
  both(sc, [[[0, 35.8, 0], [0, 32.4, 0]], [[2.8, 35.4, 0.4], [2.8, 32.1, 0.4]], [[6, 35.6, -0.3], [6, 32.6, -0.3]]], SP + '#3b86b5', P)
}
// A sailing boat, bow toward +z: a rounded hull with a stripe, cabin, mast, and two filled sails.
export function sailboat(sc, M, color, sail = '#f7f6f2') {
  const hull = (y, k, l) => Array.from({ length: 12 }, (_, i) => { const a = (i / 12) * Math.PI * 2, c = Math.cos(a), s = Math.sin(a); return [c * 4.6 * k * (s > 0 ? 1 - 0.8 * s ** 2.4 : 1), y + (s > 0 ? s * s * 0.9 : 0), (s > 0 ? s * 15 : s * 11) * l] })
  sc.loft([hull(-1.5, 0.6, 0.84), hull(0.6, 0.94, 0.96), hull(1.3, 0.98, 0.98), hull(2.8, 1, 1), hull(3.1, 0.9, 0.95)], [SP + shade(color, 0.6), SP + color, SP + '#f3f4f3', 'Wood|#a5764b'], { capTop: 'WoodPlanks|#c69c6c', crease: 40 }, M)
  sc.box(SP + '#f3f4f3', M, 4.6, 2.2, 8, { y: 3, z: 0, bevel: 0.6 })
  rod(sc, 'Metal|#d5dadd', [0, 3, 2.4], [0, 35, 1.6], 0.24, 5, M); rod(sc, 'Metal|#d5dadd', [0, 6.4, 2], [0, 6.2, -10], 0.2, 5, M)
  const belly = (a, b, u, v, k) => [k * Math.sin(Math.PI * Math.min(1, u * 1.1)) * Math.sin(Math.PI * (0.15 + 0.7 * v)), 0, 0]
  for (const [foot, luff, k, l] of [[[2, -9.6], [6.8, 33.5, 1.9, 1.7], 2, sail], [[2.6, 13.6], [4, 28, 3, 1.9], 1.6, sail]]) {
    const rows = []
    for (let i = 0; i <= 5; i++) {
      const v = i / 5, y = mix(luff[0], luff[1], v), z0 = mix(luff[2], luff[3], v), reach = (foot[1] - foot[0]) * (1 - v) ** 0.85
      rows.push(Array.from({ length: 5 }, (_, j) => { const u = j / 4, b = belly(0, 0, u, v, k * (1 - v * 0.6)); return [b[0], y, z0 + reach * u] }))
    }
    both(sc, rows, (r) => SP + (r === 3 && l === sail && k === 2 ? color : l), M)
  }
}
export function sandcastle(sc, M) {
  const s = 'Sand|#dfc48c', d = 'Sand|#d2b57a'
  sc.lathe([[7.5, -0.4, d], [5.8, 0.6, d], [5, 0.9, s]], 14, M, { cap: d, wobble: (a) => 1 + 0.08 * Math.sin(a * 3 + 1) })
  const tower = (x, z, r, h) => {
    const T = within(M, at(x, 0.6, z))
    sc.lathe([[r * 1.1, 0, s], [r * 0.94, h, s], [r * 1.12, h, s], [r * 1.12, h + 0.5, s]], 9, T, { cap: d, crease: 40 })
    for (let i = 0; i < 5; i++) sc.box(s, within(T, at(0, 0, 0, (i / 5) * 6.283)), 0.5, 0.55, 0.4, { y: h + 0.5, z: r * 0.92 })
  }
  for (const x of [-3, 3]) for (const z of [-3, 3]) tower(x, z, 1.25, 3.4)
  for (const q of [0, 1, 2, 3]) { const T = within(M, at(0, 0.6, 0, (q * Math.PI) / 2)); sc.box(s, T, 5, 2.4, 0.9, { z: 3 }); for (const x of [-1.6, 0, 1.6]) sc.box(s, T, 0.7, 0.6, 0.9, { x, y: 2.4, z: 3 }) }
  tower(0, 0, 1.7, 5.6)
  rod(sc, 'Wood|#8a6a4a', [0, 6, 0], [0, 10, 0], 0.09, 4, M)
  both(sc, [[[0, 9.9, 0], [0, 8.6, 0]], [[1.7, 9.4, 0.1], [1.7, 9.1, 0.1]]], SP + '#e0453a', M)
}
export function volleyball(sc, M) {
  for (const s of [-1, 1]) { rod(sc, 'Metal|#e3e6e8', [s * 16, -1, 0], [s * 16, 12.4, 0], 0.32, 6, M); rod(sc, SP + '#3b86b5', [s * 16, 11.6, 0], [s * 21, 0, 0], 0.08, 4, M); sc.box(SP + '#3b86b5', M, 1.1, 5, 1.1, { x: s * 16, y: 0.4, bevel: 0.25 }) }
  both(sc, [[[-16, 11.8, 0], [-16, 7.6, 0]], [[16, 11.8, 0], [16, 7.6, 0]]], SP + '#f4f6f7|0.55', M)
  for (let x = -14; x <= 14; x += 2) rod(sc, SP + '#dfe4e6', [x, 7.6, 0], [x, 11.8, 0], 0.045, 3, M)
  for (const y of [7.6, 11.8]) sc.box(SP + '#3b86b5', M, 32, 0.45, 0.16, { y: y - 0.2, under: true })
}

// ---- Street furniture ----
// A street lamp: a footed pole, its arm curving out over the street to the lamp at (reach, y).
export function lamp(sc, M, color, y, reach, wood = false) {
  const l = `${wood ? 'Wood' : 'Metal'}|${color}`, iron = `Metal|${wood ? '#4a4038' : shade(color, 0.86)}`
  sc.lathe([[0.95, 0, iron], [0.95, 0.5, iron], [0.62, 0.9, iron], [0.58, 2.6, iron], [0.44, 3, l], [0.32, y + 0.6, l]], 8, M, { cap: l })
  const s = Math.sign(reach), a = Math.abs(reach)
  sc.tube(iron, [[0, y - 1.6, 0], [s * a * 0.16, y + 0.6, 0], [s * a * 0.5, y + 1.7, 0], [s * a, y + 1.5, 0]], [0.26, 0.24, 0.22, 0.2], 6, M)
  sc.lathe([[1.0, y + 0.15, iron], [1.5, y + 0.1, iron], [1.45, y + 0.45, iron], [0.7, y + 1.15, iron], [0.3, y + 1.7, iron]], 10, within(M, at(s * a, 0, 0)), { cap: iron, crease: 50 })
}
// A manhole cover let into the road: a worn iron rim round a darker lid with raised bars.
export function manhole(sc, M) {
  const rim = 'Metal|#5d6468', lid = 'Metal|#3f464a', bar = 'Metal|#6a7175'
  sc.lathe([[1.8, 0.02, rim], [1.74, 0.14, rim], [1.42, 0.14, rim], [1.38, 0.1, lid]], 16, M, { cap: lid, crease: 30 })
  for (const [z, w] of [[-0.8, 1.5], [-0.4, 2.2], [0, 2.4], [0.4, 2.2], [0.8, 1.5]]) sc.box(bar, M, w, 0.05, 0.16, { y: 0.1, z })
}
// Flags on a string between two poles, x from -w to w; sag: how far its middle hangs.
export function bunting(sc, M, w, y, sag) {
  const c = ['#e0453a', '#f2c230', '#2f7fc4', '#48a457', '#f4f4f1'], n = 21
  const on = (t) => [-w + 2 * w * t, y - Math.sin(t * Math.PI) * sag, 0]
  sc.tube(SP + '#eceeee', Array.from({ length: 15 }, (_, i) => on(i / 14)), 0.09, 4, M, { cap: false })
  for (let i = 0; i < n; i++) {
    const t = (i + 0.5) / n, p = on(t), a = 0.86, tip = [p[0], p[1] - 2.5, 0.28 * Math.sin(i * 2.1)], l = SP + c[i % 5]
    const e = (on(t + 0.01)[1] - on(t - 0.01)[1]) / (on(t + 0.01)[0] - on(t - 0.01)[0])
    sc.mesh([[p[0] - a, p[1] - a * e, 0], tip, [p[0] + a, p[1] + a * e, 0]], [{ v: [0, 1, 2], l }, { v: [2, 1, 0], l }], 30, M)
  }
  for (const s of [-1, 1]) {
    const T = within(M, at(s * w, 0, 0)), iron = 'Metal|#4a555d'
    sc.lathe([[0.85, 0.6, iron], [0.8, 1.6, iron], [0.42, 2.1, iron], [0.3, y + 0.4, iron]], 7, T)
    sc.lathe([[0.1, y + 0.3, 'Metal|#e0b040'], [0.55, y + 0.8, 'Metal|#e0b040'], [0.1, y + 1.4, 'Metal|#e0b040']], 7, T)
  }
}
// A length of crowd barrier along z: two padded boards on a steel frame with feet.
export function barrier(sc, M, l, odd) {
  const steel = 'Metal|#8b979e'
  for (const s of [-1, 1]) {
    const z = s * (l / 2 - 0.6)
    rod(sc, steel, [0, 0, z], [0, 5.4, z], 0.2, 6, M)
    sc.box(steel, M, 3.2, 0.28, 0.6, { z, y: 0 })
  }
  sc.tube(steel, [[0, 5.4, -l / 2 + 0.6], [0, 5.4, l / 2 - 0.6]], 0.2, 6, M)
  for (const [y, c] of [[1.3, odd], [3.55, !odd]]) sc.box(SP + (c ? '#e0453a' : '#f4f4f1'), M, 0.5, 1.15, l - 0.35, { y, bevel: 0.16, under: true })
}
// A square lattice mast, h high.
export function mast(sc, M, h, side = 0.75, color = '#c6cdd1') {
  const l = `Metal|${color}`, n = Math.round(h / 4), c = [[-1, -1], [1, -1], [1, 1], [-1, 1]]
  for (let i = 0; i < 4; i++) {
    const a = c[i], b = c[(i + 1) % 4]
    rod(sc, l, [a[0] * side, 0, a[1] * side], [a[0] * side, h, a[1] * side], 0.17, 5, M)
    for (let j = 0; j < n; j++) { const [p, q] = j % 2 ? [a, b] : [b, a]; rod(sc, l, [p[0] * side, (h * j) / n, p[1] * side], [q[0] * side, (h * (j + 1)) / n, q[1] * side], 0.09, 4, M) }
  }
  sc.box('Concrete|#b4bcc0', M, side * 2 + 1.6, 1, side * 2 + 1.6, { bevel: 0.25 })
  sc.box('Metal|#39434a', M, side * 2 + 0.6, 0.5, side * 2 + 0.6, { y: h })
}
export function hydrant(sc, M) {
  const c = SP + '#d8392f', d = 'Metal|#c9a24a'
  sc.lathe([[1, 0, c], [1, 0.35, c], [0.68, 0.45, c], [0.62, 2.1, c], [0.86, 2.2, c], [0.86, 2.45, c], [0.6, 2.9, c], [0.22, 3.2, d], [0.22, 3.5, d]], 10, M, { cap: d, crease: 35 })
  for (const s of [-1, 1]) sc.tube(d, [[s * 0.5, 1.6, 0], [s * 1.02, 1.6, 0]], 0.3, 7, M)
}
export function bin(sc, M) {
  const g = 'Metal|#41525a', t = 'Metal|#5e7079'
  sc.lathe([[0.95, 0, g], [1.02, 0.3, g], [1.12, 2.9, t], [1.25, 2.95, t], [1.25, 3.3, t], [0.85, 3.6, SP + '#1c2124'], [0.8, 3.2, SP + '#1c2124']], 12, M, { cap: SP + '#14181a', crease: 35 })
  for (let i = 0; i < 12; i++) sc.box(t, within(M, at(0, 0, 0, (i / 12) * 6.283)), 0.2, 2.3, 0.14, { y: 0.45, z: 1.07 })
}

// ---- Woods and fields ----
// A pine: tiers of branches with ragged, drooping edges round a trunk. snow: how much lies on it.
export function pine(sc, M, seed, h, { snow = true, detail = 1 } = {}) {
  const r = rand(seed + 5), tiers = detail ? 5 : 3, seg = detail ? 12 : 8, g = pick(['#2f6b45', '#2a6040', '#37734b'], r()), turn = r() * 6
  sc.tube('Wood|#5c4332', [[0, -1, 0], [0, h * 0.3, 0]], [h * 0.035, h * 0.026], detail ? 6 : 4, M, { cap: false })
  for (let t = 0; t < tiers; t++) {
    const u = t / tiers, R = h * 0.27 * (1 - u * 0.78), y = h * (0.14 + 0.72 * u), up = h * (0.36 - u * 0.12)
    const jag = Array.from({ length: seg }, (_, i) => (i % 2 ? 0.74 : 1) * (0.88 + r() * 0.24)), k0 = turn + t * 0.7
    const top = snow ? 'Snow|#f1f6fa' : SP + shade(g, 1.12), needle = SP + shade(g, 0.86 + u * 0.25), last = t === tiers - 1
    // Out along each bough: the dark underneath, its drooping tip, a ragged edge where the snow
    // (or the lighter growth) begins, and in under the tier above.
    const rings = [[], [], [], []]
    for (let i = 0; i < seg; i++) {
      const a = k0 + (i / seg) * Math.PI * 2, tip = R * jag[i], v = (i % 2 ? 0.46 : 0.17) + r() * 0.24, c = Math.cos(a), s = Math.sin(a), in3 = last ? 0.02 : R * 0.22, y3 = y + up * (last ? 1 : 0.72)
      const on = (rr, yy) => [c * rr, yy, s * rr]
      rings[0].push(on(R * 0.3, y + up * 0.14)); rings[1].push(on(tip, y - (i % 2 ? 0 : up * 0.05)))
      rings[2].push(on(mix(tip, in3, v), mix(y, y3, v * 0.92))); rings[3].push(on(in3, y3))
    }
    const looks = [SP + shade(g, 0.55), needle, top]
    if (detail) sc.loft(rings, looks, { crease: 48 }, M)
    else sc.loft(rings.slice(1), looks.slice(1), { crease: 48 }, M)
  }
}
// A split-rail fence
// from z0 to z1 along the place's z, a post every `gap`.
export function railFence(sc, M, z0, z1, gap, look, snow) {
  const n = Math.max(1, Math.round((z1 - z0) / gap)), k = (z1 - z0) / n
  for (let i = 0; i < n; i++) {
    const z = z0 + i * k, r = rand(Math.round(z) + 31), lean = (r() - 0.5) * 0.3
    sc.box(look, within(M, at(0, 0, z, lean * 0.4)), 0.95, 6.4 + r() * 0.5, 0.95, { y: -0.8, bevel: 0.18, top: snow ? 'Snow|#f4f8fb' : look })
    for (const y of [2, 4.6]) {
      const a = y + (r() - 0.5) * 0.35, b = y + (r() - 0.5) * 0.35, e = snow ? 'Snow|#f4f8fb' : look
      const V = [[-0.22, a - 0.42, z], [0.22, a - 0.42, z], [0.22, a + 0.42, z], [-0.22, a + 0.42, z], [-0.22, b - 0.42, z + k], [0.22, b - 0.42, z + k], [0.22, b + 0.42, z + k], [-0.22, b + 0.42, z + k]]
      sc.mesh(V, [{ v: [1, 2, 6, 5], l: look }, { v: [0, 4, 7, 3], l: look }, { v: [3, 7, 6, 2], l: e }, { v: [0, 1, 5, 4], l: look }], 20, M)
    }
  }
}
// Wooden poles down the road carrying two sagging wires.
export function wires(sc, x, zs, h, wood = '#6d4c3a') {
  zs.forEach((z, i) => {
    const M = at(x, -0.6, z), l = `Wood|${wood}`
    sc.tube(l, [[0, 0, 0], [0, h, 0]], [0.75, 0.5], 7, M)
    sc.box(l, M, 9.4, 0.75, 0.75, { y: h - 2.6, z: 0.5, under: true })
    for (const s of [-1, 1]) { rod(sc, 'Metal|#565e62', [s * 2.6, h - 2.4, 0.5], [0, h - 5, 0], 0.14, 4, M); sc.lathe([[0.2, h - 1.9, SP + '#dfe6e8'], [0.36, h - 1.6, SP + '#dfe6e8'], [0.2, h - 1, SP + '#dfe6e8']], 6, within(M, at(s * 3.9, 0, 0.5)), { cap: SP + '#dfe6e8' }) }
    if (i + 1 < zs.length) for (const s of [-1, 1]) {
      const path = []
      for (let k = 0; k <= 6; k++) { const u = k / 6; path.push([x + s * 3.9, h - 1.6 - Math.sin(Math.PI * u) * 2.6, mix(z, zs[i + 1], u) + 0.5]) }
      sc.tube(SP + '#23292d', path, 0.09, 3, null, { cap: false })
    }
  })
}
const SNOW = 'Snow|#f4f8fb'
// A log cabin: round logs crossing at the corners, a deep snowed roof, a stone chimney, lit panes.
export function cabin(sc, M, snow = true) {
  const w = 26, d = 20, h = 11, log = ['Wood|#8a5d3c', 'Wood|#7c5236'], n = 7, k = h / n
  for (let i = 0; i < n; i++) {
    const y = (i + 0.5) * k, l = log[i % 2]
    for (const s of [-1, 1]) {
      sc.tube(l, [[-w / 2 - 1.4, y, (s * d) / 2], [w / 2 + 1.4, y, (s * d) / 2]], k * 0.54, 7, M, { crease: 70 })
      sc.tube(l, [[(s * w) / 2, y + k * 0.3, -d / 2 - 1.4], [(s * w) / 2, y + k * 0.3, d / 2 + 1.4]], k * 0.54, 7, M, { crease: 70 })
    }
  }
  sc.box('Rock|#7f878c', M, w + 1.4, 1, d + 1.4, { y: -0.6 })
  const G = within(M, (p) => [p[2], p[1], -p[0]])
  gable(sc, G, { w: d, d: w, y: h, rise: 7.6, over: 2.6, wall: 'WoodPlanks|#7c5236', roof: snow ? SNOW : 'RoofShingles|#5a4a40', trim: 'Wood|#5f4130', thick: snow ? 1.3 : 0.6 })
  window(sc, M, -7, 4, 5, 4, d / 2 + 0.6, { frame: 'Wood|#5f4130', glass: 'Neon|#ffc777', snow })
  window(sc, M, 7.6, 4, 5, 4, d / 2 + 0.6, { frame: 'Wood|#5f4130', glass: 'Neon|#ffc777', snow })
  door(sc, M, 0.6, 0.4, 4.4, 7.6, d / 2 + 0.6, { frame: 'Wood|#5f4130', leaf: SP + '#a23b2e' })
  // The porch: its deck, posts and lean-to roof.
  sc.box('WoodPlanks|#86603f', M, w - 2, 0.8, 7, { y: -0.3, z: d / 2 + 3.6 })
  for (const x of [-11, -3.4, 4.6, 11]) sc.tube('Wood|#6d4a33', [[x, 0, d / 2 + 6.4], [x, 8.6, d / 2 + 6.4]], 0.42, 6, M)
  extrude(sc, G, [[-d / 2 - 7.6, 8.4], [-d / 2 - 0.4, 10.6], [-d / 2 - 0.4, 11.9], [-d / 2 - 7.6, 9.4]], -w / 2, w / 2, snow ? ['Wood|#5f4130', SNOW, SNOW, SNOW] : 'RoofShingles|#5a4a40', snow ? SNOW : 'RoofShingles|#5a4a40')
  for (let i = 0; i < 13; i++) { const q = 0.7 + ((i * 7) % 5) * 0.32; if (snow) sc.lathe([[0.02, -q, 'Glass|#d8eef8'], [0.2, 0, 'Glass|#d8eef8']], 5, within(M, at(-w / 2 + 1 + i * 2, 8.5, d / 2 + 7.6))) }
  // Chimney.
  const c = [w / 2 - 5, -3], N = noise(4)
  sc.lathe([[2.4, 9, 'Rock|#8b9297'], [2.3, 21, 'Rock|#8b9297'], [2.8, 21, 'Rock|#767e83'], [2.8, 22, 'Rock|#767e83']], 8, within(M, at(c[0], 0, c[1])), { cap: snow ? SNOW : 'Rock|#4a4f52', wobble: (a, i) => 1 + 0.06 * N(Math.cos(a) * 3, i, Math.sin(a) * 3) })
  for (let i = 0; i < 9; i++) sc.tube('Wood|#9a7350', [[-w / 2 - 3.4 - (i % 3) * 1.5 - (i > 5 ? 0.7 : 0), 0.7 + Math.floor(i / 3) * 1.3, -4], [-w / 2 - 3.4 - (i % 3) * 1.5 - (i > 5 ? 0.7 : 0), 0.7 + Math.floor(i / 3) * 1.3, 3]], 0.72, 7, M)
}
// The ski lodge: a tall A-frame with a glazed front, a balcony, a deck with rails, skis in a rack.
export function lodge(sc, M) {
  const w = 44, d = 50, h = 42, wood = 'WoodPlanks|#8f6241', beam = 'Wood|#5f4130', g = 'Neon|#ffc777'
  sc.box('Rock|#7f878c', M, w + 4, 4, d + 4, { y: -1.4, top: 'WoodPlanks|#86603f' })
  gable(sc, M, { w, d, y: 2.6, rise: h, over: 2.2, wall: wood, roof: SNOW, trim: beam, thick: 2 })
  const F = d / 2
  // The glazed front: warm panes between dark bars, narrowing with the roof.
  for (let row = 0; row < 5; row++) {
    const y = 4 + row * 6.6, half = (w / 2) * (1 - (y + 6.2 - 2.6) / h) - 1
    if (half < 1.5) break
    const n = Math.max(1, Math.round((half * 2) / 6))
    for (let i = 0; i < n; i++) if (!(row === 0 && i === (n - 1) >> 1)) sc.box(g, M, (half * 2) / n - 0.8, 5.8, 0.3, { x: -half + ((i + 0.5) * half * 2) / n, y, z: F + 0.1 })
    sc.box(beam, M, half * 2 + 2.4, 0.8, 0.8, { y: y + 5.9, z: F + 0.3, under: true })
  }
  door(sc, M, -1.4, 2.8, 5, 8, F + 0.2, { frame: beam, leaf: SP + '#a23b2e' })
  sc.box('WoodPlanks|#9a7049', M, 30, 0.8, 7, { y: 16.6, z: F + 3.6, under: true })
  for (const x of [-14.5, 14.5]) rod(sc, beam, [x * 0.86, 9, F], [x, 16.6, F + 6.4], 0.5, 6, M)
  const rail = (y, z, x0, x1) => { for (let x = x0; x <= x1 + 0.1; x += (x1 - x0) / Math.round((x1 - x0) / 5)) sc.box(beam, M, 0.55, 3.8, 0.55, { x, y, z }); sc.box(beam, M, x1 - x0, 0.45, 0.7, { x: (x0 + x1) / 2, y: y + 3.6, z, under: true }); sc.box(beam, M, x1 - x0, 0.3, 0.35, { x: (x0 + x1) / 2, y: y + 1.8, z, under: true }) }
  rail(17.4, F + 6.8, -14.6, 14.6)
  sc.box('WoodPlanks|#86603f', M, w + 8, 1, 20, { y: 1.6, z: F + 10 })
  for (const x of [-24, -8, 8, 24]) sc.box('Rock|#7f878c', M, 2.4, 3, 2.4, { x, y: -1.4, z: F + 18.6 })
  rail(2.6, F + 19.4, -25.5, -5); rail(2.6, F + 19.4, 5, 25.5)
  for (let i = 0; i < 4; i++) sc.box('WoodPlanks|#86603f', M, 9, 0.6, 1.8, { y: 1.4 - i * 0.7, z: F + 20.8 + i * 1.5, under: true })
  sc.lathe([[3, 20, 'Rock|#8b9297'], [2.9, 52, 'Rock|#8b9297'], [3.5, 52, 'Rock|#767e83'], [3.5, 53.6, 'Rock|#767e83']], 8, within(M, at(9, 0, -8)), { cap: SNOW })
  // Skis stood in a rack by the steps.
  sc.box(beam, M, 9, 0.6, 0.8, { x: 13.4, y: 6, z: F + 17, under: true })
  for (let i = 0; i < 6; i++) { const c = ['#e0453a', '#2f7fc4', '#f2c230'][i % 3], x = 9.8 + i * 1.4; sc.box(SP + c, M, 0.6, 9.4, 0.18, { x, y: 2.6, z: F + 17.7, under: true, bevel: 0 }) }
}
export function snowman(sc, M, side = 1) {
  const s = 'Snow|#f6f9fc', coal = SP + '#23272a'
  const ball = (y, R) => { const p = []; for (let i = 0; i <= 6; i++) { const a = -Math.PI / 2 + (i / 6) * Math.PI; p.push([Math.max(0.02, Math.cos(a) * R), y + Math.sin(a) * R * 0.94, s]) } sc.lathe(p, 12, M, { crease: 80 }) }
  ball(2, 2.5); ball(5.6, 1.9); ball(8.4, 1.4)
  sc.lathe([[1.7, 9.35, coal], [1.7, 9.6, coal], [1.05, 9.65, coal], [1, 11.2, coal]], 12, M, { cap: coal, crease: 30 })
  sc.lathe([[1.07, 9.7, SP + '#c4352e'], [1.06, 10.2, SP + '#c4352e']], 12, M)
  sc.tube(SP + '#ef7d2f', [[0, 8.4, 1.2], [0.1, 8.3, 2.9]], [0.3, 0.05], 6, M)
  for (const x of [-0.45, 0.45]) sc.box(coal, M, 0.3, 0.32, 0.2, { x, y: 8.8, z: 1.22, under: true })
  for (let i = 0; i < 5; i++) { const a = -0.7 + i * 0.35; sc.box(coal, M, 0.18, 0.18, 0.16, { x: Math.sin(a) * 0.9, y: 7.55 + a * a * 0.5, z: 1.12, under: true }) }
  for (const y of [5, 5.9, 6.7]) sc.box(coal, M, 0.3, 0.3, 0.2, { y, z: 1.72 - Math.abs(y - 5.6) * 0.18, under: true })
  sc.lathe([[1.5, 6.9, SP + '#c4352e'], [1.72, 7.25, SP + '#c4352e'], [1.45, 7.6, SP + '#c4352e']], 12, M, { crease: 70 })
  sc.box(SP + '#c4352e', M, 0.8, 2.4, 0.3, { x: 0.8 * side, y: 4.9, z: 1.6, under: true })
  for (const x of [-1, 1]) { sc.tube('Wood|#5c4332', [[x * 1.6, 6, 0], [x * 3.4, 7.4, 0.3], [x * 4.6, 7.9, 0.4]], [0.17, 0.13, 0.06], 5, M); sc.tube('Wood|#5c4332', [[x * 3.6, 7.5, 0.3], [x * 4, 8.7, 0.3]], [0.1, 0.04], 4, M) }
}
// A chairlift's tower: a round mast, a crossarm with rows of wheels either side at the cable (h).
export function liftTower(sc, M, h) {
  const g = 'Metal|#6f8490', d = 'Metal|#3a464e'
  sc.lathe([[2.1, -0.6, 'Concrete|#aab2b6'], [2.1, 1.2, 'Concrete|#aab2b6'], [1.15, 1.3, g], [0.75, h + 1.6, g]], 10, M, { cap: SNOW })
  sc.box(g, M, 17, 1.1, 1.3, { y: h + 0.4, under: true, bevel: 0.2 })
  for (const s of [-1, 1]) { sc.box(d, M, 0.7, 0.8, 7, { x: s * 7, y: h - 0.7, under: true }); for (const z of [-2.7, -0.9, 0.9, 2.7]) sc.tube(d, [[s * 7 - 0.3, h - 0.7, z], [s * 7 + 0.3, h - 0.7, z]], 0.62, 8, M, { crease: 40 }) }
  for (let y = 3; y < h; y += 1.8) sc.box(d, M, 1.4, 0.2, 0.2, { y, z: 1.2, under: true })
}
// A farmhouse: white boards, green shutters, a porch the width of its front, a brick chimney.
export function farmhouse(sc, M, snow) {
  const w = 30, d = 24, h = 17, y = 1.6, wall = SP + '#f1efe8', trim = SP + '#fbfaf6', roof = snow ? SNOW : 'RoofShingles|#59686d', green = SP + '#3f6b55'
  sc.box('Brick|#8f5a48', M, w + 0.6, y + 1, d + 0.6, { y: -1 }); sc.box(wall, M, w, h, d, { y })
  for (let k = 1; k < 12; k++) for (const s of [-1, 1]) { sc.box(SP + '#dedbd1', M, w, 0.16, 0.12, { y: y + k * 1.4, z: s * (d / 2 + 0.05), under: true }); sc.box(SP + '#dedbd1', M, 0.12, 0.16, d, { y: y + k * 1.4, x: s * (w / 2 + 0.05), under: true }) }
  for (const x of [-1, 1]) for (const z of [-1, 1]) sc.box(trim, M, 0.9, h, 0.9, { x: (x * w) / 2, y, z: (z * d) / 2 })
  gable(sc, within(M, (p) => [p[2], p[1], -p[0]]), { w: d, d: w, y: y + h, rise: 9, over: 1.8, wall, roof, trim, thick: snow ? 1.1 : 0.6 })
  // A gabled dormer over the door, and the windows.
  sc.box(wall, M, 8, 6, 9, { y: y + h, z: d / 2 - 5 }); gable(sc, within(M, at(0, 0, d / 2 - 5)), { w: 8, d: 9, y: y + h + 6, rise: 3.4, over: 0.9, wall, roof, trim })
  window(sc, M, 0, y + h + 1.6, 3.6, 3.6, d / 2 - 0.5, { snow })
  for (const x of [-10, 0, 10]) window(sc, M, x, y + 10.6, 3.4, 4.2, d / 2, { shutter: green, snow })
  for (const x of [-9.6, 9.6]) window(sc, M, x, y + 2.6, 4, 4.4, d / 2, { shutter: green, snow })
  for (const s of [-1, 1]) for (const z of [-6, 6]) for (const yy of [2.6, 10.6]) window(sc, within(M, at(0, 0, 0, (s * Math.PI) / 2)), z, y + yy, 3.4, 4.2, w / 2, { snow })
  door(sc, M, 0, y, 4.4, 7.6, d / 2, { leaf: green })
  // The porch.
  sc.box('WoodPlanks|#9b8468', M, w, 0.6, 8, { y: y - 0.6, z: d / 2 + 4, under: true }); for (let i = 0; i < 2; i++) sc.box('WoodPlanks|#9b8468', M, 7, 0.5, 1.6, { y: y - 1.2 - i * 0.7, z: d / 2 + 8.7 + i * 1.4, under: true })
  extrude(sc, (p) => M([p[2], p[1], p[0]]), [[d / 2, y + 9.6], [d / 2 + 9, y + 8], [d / 2 + 9, y + 8.6], [d / 2, y + 10.4]].reverse(), -w / 2 - 0.6, w / 2 + 0.6, roof, trim)
  for (const x of [-14.4, -4.4, 4.4, 14.4]) sc.lathe([[0.55, y, trim], [0.55, y + 0.5, trim], [0.36, y + 0.7, trim], [0.36, y + 7.6, trim], [0.6, y + 8, trim]], 8, within(M, at(x, 0, d / 2 + 7.4)))
  for (const s of [-1, 1]) { sc.box(trim, M, 9.6, 0.35, 0.4, { x: s * 9.4, y: y + 3, z: d / 2 + 7.4, under: true }); for (let i = 0; i < 8; i++) sc.box(trim, M, 0.22, 3, 0.22, { x: s * (5.6 + i * 1.1), y, z: d / 2 + 7.4 }) }
  sc.box('Brick|#a05e48', M, 3.4, 14, 3, { x: w / 2 - 5, y: y + h + 1, z: -3 }); sc.box('Brick|#8a4f3d', M, 4, 1, 3.6, { x: w / 2 - 5, y: y + h + 15, z: -3, under: true, top: snow ? SNOW : 'Brick|#8a4f3d' })
}
// The barn: boarded walls with white trim, a gambrel roof, big crossed doors, a hayloft, silo.
export function barn(sc, M, snow) {
  const w = 40, d = 54, h = 19, red = 'WoodPlanks|#a4342a', white = SP + '#f1efe9', roof = snow ? SNOW : 'RoofShingles|#5b4a42'
  sc.box('Rock|#8b8f8e', M, w + 1.4, 1.8, d + 1.4, { y: -0.8 })
  const wall = [[-w / 2, 0.6], [w / 2, 0.6], [w / 2, h], [w / 2 - 7.5, h + 10.5], [0, h + 16], [-w / 2 + 7.5, h + 10.5], [-w / 2, h]]
  extrude(sc, M, wall, -d / 2, d / 2, [null, red, null, null, null, null, red], red)
  const line = [[w / 2 + 2, h - 2.4], [w / 2 - 7.2, h + 10.8], [0, h + 16.4]]
  for (const s of [-1, 1]) for (let i = 0; i < 2; i++) {
    const a = line[i], b = line[i + 1], q = [[a[0] * s, a[1]], [a[0] * s, a[1] + 1], [b[0] * s, b[1] + 1], [b[0] * s, b[1]]]
    extrude(sc, M, s > 0 ? q : [...q].reverse(), -d / 2 - 2, d / 2 + 2, roof, white)
  }
  const F = d / 2
  // White boards round the front, the doors with their crosses, the loft's door and hoist.
  for (const s of [-1, 1]) sc.box(white, M, 1, h - 1, 0.5, { x: s * (w / 2 - 0.3), y: 0.6, z: F + 0.1 })
  sc.box(white, M, w, 0.9, 0.5, { y: h - 0.4, z: F + 0.1 })
  for (const s of [-1, 1]) {
    const D = within(M, at(s * 5.1, 0.8, F + 0.2))
    sc.box(SP + '#8c2a22', D, 9.8, 13.6, 0.5); for (const y of [0, 6.4, 12.8]) sc.box(white, D, 9.8, 0.8, 0.8, { y }); for (const x of [-4.5, 4.5]) sc.box(white, D, 0.8, 13.6, 0.8, { x })
    for (const y of [0.8, 7.2]) for (const k of [-1, 1]) extrude(sc, D, (k > 0 ? [[-4.1, y], [-3.2, y], [4.1, y + 5.6], [3.2, y + 5.6]] : [[3.2, y], [4.1, y], [-3.2, y + 5.6], [-4.1, y + 5.6]]), 0.25, 0.42, white)
  }
  sc.box(white, M, 21, 0.9, 0.9, { y: 14.6, z: F + 0.3 })
  sc.box(white, M, 7.4, 8, 0.5, { y: h + 1.2, z: F + 0.1 }); sc.box('SmoothPlastic|#3b241c', M, 6, 6.8, 0.4, { y: h + 1.7, z: F + 0.3 })
  sc.box('Wood|#6d4a33', M, 0.9, 0.9, 6, { y: h + 11.4, z: F + 2, under: true }); rod(sc, SP + '#d8c08a', [0, h + 11.4, F + 4.4], [0, h + 7.6, F + 4.4], 0.12, 4, M)
  for (const s of [-1, 1]) window(sc, M, s * 14.6, 8, 3.6, 4, F, { snow })
  for (const s of [-1, 1]) for (const z of [-16, 0, 16]) window(sc, within(M, at(0, 0, 0, (s * Math.PI) / 2)), z, 8, 3.8, 4, w / 2, { snow })
  sc.box(white, M, 5, 4, 5, { y: h + 15.4, z: 4 }); gable(sc, within(M, at(0, 0, 4)), { w: 5, d: 5, y: h + 19.4, rise: 2.6, over: 0.8, wall: white, roof, trim: white })
  rod(sc, 'Metal|#4a555d', [0, h + 21, 4], [0, h + 27, 4], 0.12, 4, M); sc.box('Metal|#4a555d', M, 0.2, 0.2, 4, { y: h + 25.4, z: 4, under: true })
  // The silo, hooped, under a domed cap.
  const S = within(M, at(-w / 2 - 11, 0, -10)), st = 'Metal|#c3cbd0', prof = []
  for (let i = 0; i < 9; i++) prof.push([7.6, i * 4.6, st], [7.6, i * 4.6 + 3.9, 'Metal|#98a4ab'], [7.9, i * 4.6 + 4, 'Metal|#98a4ab'], [7.9, i * 4.6 + 4.5, st])
  sc.lathe([...prof, [7.6, 41.4, snow ? SNOW : 'Metal|#a4afb6'], [6.4, 45, snow ? SNOW : 'Metal|#a4afb6'], [3.4, 47.6, snow ? SNOW : 'Metal|#a4afb6'], [0.6, 48.6, 'Metal|#98a4ab']], 18, S, { cap: 'Metal|#98a4ab', crease: 35 })
  for (const x of [-1, 1]) rod(sc, 'Metal|#59646c', [x, 0, 8.3], [x, 41, 8.3], 0.14, 4, S)
  for (let y = 2; y < 41; y += 2) sc.box('Metal|#59646c', S, 2, 0.18, 0.18, { y, z: 8.3, under: true })
}
// A long harbour shed: ribbed steel walls on a brick base, a low pitched roof with skylights.
export function shed(sc, M, w, d, h, c = '#8fa0a9') {
  const steel = `Metal|${c}`, rib = `Metal|${shade(c, 0.86)}`, X = w / 2, Z = d / 2
  sc.box('Brick|#9a6a55', M, w + 0.6, 4, d + 0.6); sc.box(steel, M, w, h - 4, d, { y: 4 })
  for (let x = -X + 3; x < X; x += 3.4) sc.box(rib, M, 0.5, h - 4.4, 0.4, { x, y: 4.2, z: Z + 0.1 })
  for (const s of [-1, 1]) for (let z = -Z + 4; z < Z; z += 7) sc.box(rib, M, 0.4, h - 4.4, 0.5, { x: s * (X + 0.1), y: 4.2, z })
  // The ridge runs along the front.
  const G = within(M, (p) => [p[2], p[1], -p[0]])
  gable(sc, G, { w: d, d: w, y: h, rise: d * 0.12, over: 1.6, wall: steel, roof: `Metal|${shade(c, 0.7)}`, trim: SP + '#e4e8ea', thick: 0.8 })
  const k = (d * 0.12) / Z
  for (let x = -X + 9; x < X - 6; x += 16) {
    const p = (z, o) => h + (Z - z) * k + o
    sc.mesh([[x - 3, p(Z * 0.7, 1.1), Z * 0.7], [x + 3, p(Z * 0.7, 1.1), Z * 0.7], [x + 3, p(Z * 0.25, 1.1), Z * 0.25], [x - 3, p(Z * 0.25, 1.1), Z * 0.25]], [{ v: [0, 1, 2, 3], l: 'Glass|#b9d6e2' }], 20, M)
    sc.lathe([[1.1, h + d * 0.12 - 0.6, 'Metal|#c3cbd0'], [1.1, h + d * 0.12 + 2.4, 'Metal|#c3cbd0'], [1.7, h + d * 0.12 + 2.4, 'Metal|#c3cbd0'], [0.2, h + d * 0.12 + 3.8, 'Metal|#c3cbd0']], 9, within(M, at(x + 8, 0, 0)), { crease: 35 })
  }
}
export function drum(sc, M, c) {
  const l = `Metal|${c}`, d = `Metal|${shade(c, 0.72)}`
  sc.lathe([[1.62, 0, d], [1.62, 0.2, l], [1.55, 0.25, l], [1.55, 1.45, d], [1.66, 1.5, d], [1.66, 1.66, l], [1.55, 1.7, l], [1.55, 2.95, d], [1.66, 3, d], [1.66, 3.16, l], [1.55, 3.2, l], [1.55, 4.3, d], [1.64, 4.35, d], [1.64, 4.55, d], [1.45, 4.55, d], [1.45, 4.35, l]], 12, M, { cap: l, crease: 35 })
  sc.lathe([[0.26, 4.35, 'Metal|#c9d0d4'], [0.26, 4.6, 'Metal|#c9d0d4']], 6, within(M, at(0.9, 0, 0)), { cap: 'Metal|#c9d0d4' })
}
export function crate(sc, M, c, k = 4.4) {
  const board = `WoodPlanks|${c}`, edge = `Wood|${shade(c, 0.8)}`
  sc.box(board, M, k - 0.3, k - 0.15, k - 0.3)
  for (const q of [0, 1, 2, 3]) {
    const T = within(M, at(0, 0, 0, (q * Math.PI) / 2)), z = k / 2 - 0.12
    for (const y of [0, k - 0.6]) sc.box(edge, T, k, 0.6, 0.24, { y, z }); for (const x of [-1, 1]) sc.box(edge, T, 0.6, k, 0.24, { x: x * (k / 2 - 0.3), z })
    extrude(sc, T, [[-k / 2 + 0.6, 0.6], [-k / 2 + 1.3, 0.6], [k / 2 - 0.6, k - 0.6], [k / 2 - 1.3, k - 0.6]], z - 0.1, z + 0.06, edge)
  }
}
export function pallet(sc, M, c, load) {
  const l = `Wood|${c}`
  for (const x of [-2.6, 0, 2.6]) sc.box(l, M, 0.6, 0.5, 6, { x }); for (let i = 0; i < 6; i++) sc.box(l, M, 6, 0.26, 0.8, { y: 0.5, z: -2.6 + i * 1.04 })
  if (load === 1) for (let i = 0; i < 9; i++) sc.box('SmoothPlastic|#c9b58e', within(M, at(((i % 3) - 1) * 1.9, 0.76 + Math.floor(i / 3) * 1.1, (Math.floor(i / 3) % 2 ? 0.4 : 0), 0)), 1.8, 1.1, 4.2, { bevel: 0.3 })
  if (load === 2) for (const x of [-1.5, 1.5]) for (const z of [-1.5, 1.5]) sc.box('Cardboard|#c49a68', M, 2.9, 2.6, 2.9, { x, z, y: 0.76, bevel: 0.08 })
}
export function forklift(sc, M) {
  const y = SP + '#efb021', k = SP + '#23272a', s = 'Metal|#59646c'
  sc.box(y, M, 5.4, 3, 7, { y: 1.5, z: -0.8, bevel: 0.5, under: true }); sc.box(k, M, 5.2, 2.2, 2.4, { y: 2.2, z: -4.4, bevel: 0.6, under: true })
  sc.box(k, M, 2.8, 0.7, 2.6, { y: 4.5, z: -1.6, bevel: 0.2 }); sc.box(k, M, 2.8, 2.6, 0.6, { y: 5, z: -2.8, bevel: 0.2 })
  for (const x of [-2.4, 2.4]) { sc.tube(k, [[x, 4.4, -3.6], [x, 10.6, -3.2], [x, 10.6, 1.2], [x, 4.4, 2.2]], 0.2, 5, M); sc.box(s, M, 0.5, 13, 0.6, { x: x * 0.55, y: 0.5, z: 3.2 }) }
  for (const z of [-2.6, -1.2, 0.2]) sc.box(k, M, 4.8, 0.25, 0.4, { y: 10.5, z, under: true })
  for (const h of [2.6, 7, 13]) sc.box(s, M, 3.2, 0.7, 0.5, { y: h, z: 3.3, under: true })
  sc.box(k, M, 4.2, 2.6, 0.4, { y: 1, z: 3.7 }); for (const x of [-1.3, 1.3]) sc.box('Metal|#8b979e', M, 0.8, 0.3, 6, { x, y: 0.7, z: 6.6, under: true })
  sc.tube(k, [[0, 4.6, 1.6], [0, 6, 0.9]], 0.14, 5, M); sc.lathe([[0.85, -0.12, k], [1, 0, k], [0.85, 0.12, k]], 10, within(M, at(0, 6, 0.8)), { cap: k })
  for (const x of [-2.6, 2.6]) for (const [z, r] of [[1.8, 1.45], [-3.6, 1.25]]) { sc.tube(k, [[x - 0.6, r, z], [x + 0.6, r, z]], r, 12, M, { crease: 40 }); sc.tube(k, [[x + 0.6, r, z], [x - 0.6, r, z]], r, 12, M, { crease: 40 }); sc.tube(s, [[x, r, z], [x + Math.sign(x) * 0.7, r, z]], r * 0.5, 8, M) }
}
// A container ship's hull (its bridge and boxes are set on it): bow toward +z, deck at y 14.
export function shipHull(sc, M, c, l = 220, w = 36) {
  const X = w / 2, Z = l / 2
  const ring = (y, k, bow, stern) => [...Array.from({ length: 9 }, (_, i) => { const u = i / 8; return [X * k * Math.cos((u * Math.PI) / 2) ** 0.7, y, Z - 34 + (34 + bow) * Math.sin((u * Math.PI) / 2)] }), ...Array.from({ length: 8 }, (_, i) => { const u = 1 - (i + 1) / 8; return [-X * k * Math.cos((u * Math.PI) / 2) ** 0.7, y, Z - 34 + (34 + bow) * Math.sin((u * Math.PI) / 2)] }), [-X * k, y, -Z + 8], [-X * k * 0.8, y, -Z - stern], [X * k * 0.8, y, -Z - stern], [X * k, y, -Z + 8]].reverse()
  const red = SP + c, dark = SP + '#2b3238', deck = SP + '#6d7a80'
  sc.loft([ring(-3, 0.9, -12, -6), ring(2.2, 0.98, -4, -1), ring(3, 0.985, -3, -0.6), ring(11.6, 1, 6, 1.5), ring(14.2, 1.01, 8, 2), ring(14.2, 0.97, 6.6, 1), ring(13.2, 0.97, 6.4, 1)], [SP + shade(c, 0.55), SP + '#f1f2f0', red, dark, dark, dark], { capTop: deck, crease: 40 }, M)
  for (const s of [-1, 1]) { sc.box('Metal|#2b3238', M, 1, 3.4, 2.4, { x: s * (X * 0.55), y: 6.4, z: Z - 6.5 }) ; for (let z = -Z + 20; z < Z - 36; z += 9) sc.box('Metal|#cfd6da', M, 0.25, 2.6, 0.25, { x: s * (X - 0.7), y: 14.2, z }); sc.box('Metal|#cfd6da', M, 0.25, 0.25, l - 56, { x: s * (X - 0.7), y: 16.6, z: -8, under: true }) }
  for (let z = -30; z < Z - 34; z += 34) sc.box(SP + '#8a969c', M, w - 9, 0.8, 30, { y: 13.2, z: z + 8 })
  rod(sc, 'Metal|#e4e8ea', [0, 13, Z - 12], [0, 33, Z - 12], 0.5, 6, M); sc.box('Metal|#59646c', M, 9, 1.8, 5, { y: 13.2, z: Z - 20, bevel: 0.4 })
}
// An old water tower on four braced legs.
export function waterTower(sc, M) {
  const l = 'Wood|#6f543d', b = 'WoodPlanks|#94714f', i = 'Metal|#4d4640'
  const leg = (x, z, y) => [x * (8.6 - y * 0.06), y, z * (8.6 - y * 0.06)]
  for (const x of [-1, 1]) for (const z of [-1, 1]) sc.tube(l, [leg(x, z, -1), leg(x, z, 31)], 0.7, 6, M)
  for (const y of [1, 11, 21]) for (const [a, c] of [[[-1, -1], [1, -1]], [[1, -1], [1, 1]], [[1, 1], [-1, 1]], [[-1, 1], [-1, -1]]]) { rod(sc, i, leg(...a, y), leg(...c, y + 10), 0.16, 4, M); rod(sc, i, leg(...c, y), leg(...a, y + 10), 0.16, 4, M); rod(sc, l, leg(...a, y + 10), leg(...c, y + 10), 0.4, 5, M) }
  sc.lathe([[12, 31, l], [12, 32, l]], 14, M, { cap: b }); sc.lathe([[10.6, 32, b], [10.9, 35, i], [11.1, 35, i], [11.1, 35.7, b], [10.9, 35.7, b], [10.8, 40, i], [11, 40, i], [11, 40.7, b], [10.8, 40.7, b], [10.4, 46, 'RoofShingles|#6b5344'], [12, 45.4, 'RoofShingles|#6b5344'], [0.8, 53, 'RoofShingles|#6b5344']], 16, M, { cap: i, crease: 32 })
  rod(sc, i, [0, 0, 0], [0, 32, 0], 0.7, 6, M)
  for (let k = 0; k < 14; k++) { const a = (k / 14) * 6.283, a2 = ((k + 1) / 14) * 6.283; rod(sc, i, [Math.cos(a) * 11.8, 32, Math.sin(a) * 11.8], [Math.cos(a) * 11.8, 34.6, Math.sin(a) * 11.8], 0.1, 3, M); rod(sc, i, [Math.cos(a) * 11.8, 34.6, Math.sin(a) * 11.8], [Math.cos(a2) * 11.8, 34.6, Math.sin(a2) * 11.8], 0.1, 3, M) }
}
// A lonely shack: silvered boards, a rusted roof, a sagging porch.
export function shack(sc, M) {
  const b = 'WoodPlanks|#92765b', d = 'Wood|#6b513c', rust = 'CorrodedMetal|#a2674a'
  sc.box(b, M, 20, 11, 16); for (const s of [-1, 1]) for (const z of [-1, 1]) sc.box(d, M, 0.9, 11, 0.9, { x: s * 10, z: z * 8 })
  gable(sc, within(M, (p) => [p[2], p[1], -p[0]]), { w: 16, d: 20, y: 11, rise: 4.6, over: 1.8, wall: b, roof: rust, trim: d, thick: 0.35 })
  door(sc, M, 3.4, 0.2, 4.4, 7.8, 8, { frame: d, leaf: SP + '#5a7a78', pane: false }); window(sc, M, -5, 4, 4, 3.6, 8, { frame: d, glass: 'Glass|#37444a' })
  sc.box('WoodPlanks|#7d654d', M, 20, 0.7, 6, { z: 11, y: -0.2 }); for (const x of [-9.4, 9.4]) sc.tube(d, [[x, 0, 13.4], [x * 1.01, 8, 13.4]], 0.34, 6, M)
  extrude(sc, within(M, (p) => [p[2], p[1], -p[0]]), [[8, 9.6], [15, 7.7], [15, 8.1], [8, 10]], -10.6, 10.6, rust)
  sc.tube(d, [[-14, 0, 2], [-14, 1.8, 2]], 1.8, 10, M)
}
// A roadside billboard: a painted sun going down behind mesas, on timber legs.
export function billboard(sc, M) {
  const d = 'Wood|#6b513c', w = 24, h = 11, y = 12
  for (const x of [-9, 0, 9]) { sc.tube(d, [[x, -1, -0.6], [x, y + h, -0.6]], 0.55, 6, M); rod(sc, d, [x, 0, -7], [x, y + 3, -0.8], 0.35, 5, M) }
  sc.box(SP + '#5b4030', M, w + 1.4, h + 1.4, 0.8, { y: y - 0.7, under: true })
  const Q = (poly, c, z) => sc.mesh(poly.map(([a, b]) => [a, y + b, z]), [{ v: poly.map((_, i) => i), l: SP + c }], 10, M)
  const sky = ['#e2553f', '#ee7a45', '#f6a04f', '#fbc868']
  sky.forEach((c, i) => Q([[-w / 2, h - (i + 1) * 2.75], [w / 2, h - (i + 1) * 2.75], [w / 2, h - i * 2.75], [-w / 2, h - i * 2.75]], c, 0.42))
  Q(Array.from({ length: 18 }, (_, i) => [3 + Math.cos((i / 18) * 6.283) * 3.4, 5.4 + Math.sin((i / 18) * 6.283) * 3.4]), '#fff0b5', 0.48)
  Q([[-12, 0], [12, 0], [12, 3.4], [9.6, 3.6], [9, 5.4], [5.6, 5.4], [5, 3.2], [-2, 2.6], [-12, 2.6]].filter((_, i) => i < 2 || i > 6), '#8e3b31', 0.54)
  Q([[4.6, 2.4], [12, 2.4], [12, 3.4], [9.4, 5.4], [5.8, 5.4]], '#8e3b31', 0.54); Q([[-11.6, 2.4], [-3.4, 2.4], [-5, 7], [-10, 7]], '#a54a39', 0.54)
  Q([[-12, 0], [12, 0], [12, 1.5], [-12, 1.9]], '#5e2a2a', 0.6)
  for (const [x, a, b] of [[8.4, 0.45, 5], [7.3, 0.35, 3.4], [9.5, 0.35, 3.9]]) Q([[x - a, 0.6], [x + a, 0.6], [x + a, b], [x - a, b]], '#2c4a3a', 0.66)
  for (const s of [-1, 1]) Q([[8.4 + s * 0.55 - 0.6, 1.9 + s * 0.2], [8.4 + s * 0.55 + 0.6, 1.9 + s * 0.2], [8.4 + s * 0.55 + 0.6, 2.5 + s * 0.2], [8.4 + s * 0.55 - 0.6, 2.5 + s * 0.2]], '#2c4a3a', 0.66)
}
// The motel's sign: a star on a tall post over a swooping arrow studded with bulbs.
export function motelSign(sc, M) {
  const s = 'Metal|#59646c', teal = SP + '#1f8f93', gold = SP + '#f4c542'
  for (const x of [-1.4, 1.4]) sc.tube(s, [[x, -0.5, 0], [x, 30, 0]], 0.45, 7, M)
  const arrow = [[-9, 24], [4, 24], [4, 21.4], [10, 26.4], [4, 31.4], [4, 29], [-9, 29]], arc = (p, z0, z1, l) => { extrude(sc, M, [p[0], p[1], p[5], p[6]], z0, z1, l); extrude(sc, M, [p[2], p[3], p[4]], z0, z1, l) }
  arc(arrow, -0.7, 0.7, teal)
  arc(arrow.map(([x, y]) => [x * 1.05 - 0.02, (y - 26.4) * 1.12 + 26.4]), -0.5, 0.5, gold)
  for (let i = 0; i < 9; i++) for (const y of [24.7, 28.3]) for (const z of [-0.78, 0.78]) sc.box('Neon|#ffe7a6', M, 0.5, 0.5, 0.24, { x: -8.2 + i * 1.45, y: y - 0.25, z, under: true })
  const star = Array.from({ length: 10 }, (_, i) => { const a = Math.PI / 2 + (i / 10) * 6.283, r = i % 2 ? 1.5 : 3.6; return [Math.cos(a) * r, 35 + Math.sin(a) * r] })
  for (let i = 0; i < 5; i++) { const a = star[i * 2], b = star[(i * 2 + 9) % 10], c = star[(i * 2 + 1) % 10]; for (const z of [-1, 1]) sc.mesh([[0, 35, z * 1.1], [...b, z * 0.2], [...a, z * 0.2], [...c, z * 0.2]], z > 0 ? [{ v: [0, 2, 1], l: 'Neon|#ffd96b' }, { v: [0, 3, 2], l: gold }].map((f) => f) : [{ v: [0, 1, 2], l: 'Neon|#ffd96b' }, { v: [0, 2, 3], l: gold }], 10, M) }
  sc.tube(s, [[0, 30, 0], [0, 33, 0]], 0.4, 6, M)
}
// A gull gliding, wings bent up at the elbow with dark tips.
export function gull(sc, M, i) {
  const w = SP + '#f6f7f7', g = SP + '#b9c4cb', t = SP + '#3a4248', up = 0.5 + (i % 3) * 0.35
  sc.tube(w, [[0, 0, -1.9], [0, 0.05, -1.1], [0, 0.1, 0.2], [0, 0.22, 1.1], [0, 0.26, 1.6]], [0.12, 0.34, 0.46, 0.3, 0.12], 7, M)
  sc.tube(SP + '#efa52f', [[0, 0.24, 1.55], [0, 0.12, 2.05]], [0.1, 0.03], 4, M)
  for (const s of [-1, 1]) {
    const line = [[0.3, 0.2, 0.7, -0.6], [1.7, 0.2 + up, 0.85, -0.35], [3.3, 0.1 + up * 1.1, 0.35, -0.6], [4.4, up * 0.85, -0.35, -0.75]]
    both(sc, line.map(([x, y, a, b]) => [[s * x, y, a], [s * x, y, b]]), (r) => (r === 2 ? t : r ? w : g), M)
  }
}
// The top of a tower block (a plain box w by d wide, h high, standing at the place's origin): a
// parapet, roof plant, and stone piers up its corners and between its windows, over a base course.
// A tower's front: piers and floor bands standing proud between the windows of the picture that
// client/VenueDress puts on its box (a window about 12 studs, a whole number each way, as its
// towers() fits them). sides: which faces get them, by quarter turns from +z.
export function towerFront(sc, M, w, h, d, stone, style, sides) {
  const dark = `Concrete|${shade(stone.slice(stone.indexOf('#')), 0.82)}`
  for (const q of sides) {
    const across = q % 2 ? d : w, out = (q % 2 ? w : d) / 2
    const T = within(M, at(0, 0, 0, (q * Math.PI) / 2))
    const nu = Math.max(1, Math.floor(across / 12 + 0.5)), nv = Math.max(1, Math.floor(h / 12 + 0.5))
    const every = style === 2 ? nu : style === 1 ? 1 : 2
    for (let i = every; i < nu; i += every) sc.box(stone, T, 2, h, 1.5, { x: -across / 2 + (across * i) / nu, z: out + 0.4 })
    if (style !== 1) for (let j = 1; j < nv; j++) sc.box(style === 2 ? stone : dark, T, across, style === 2 ? 2.6 : 1.5, 0.9, { y: (h * j) / nv - 0.9, z: out + 0.35, under: true })
    else for (let j = 3; j < nv; j += 3) sc.box(dark, T, across, 1.8, 0.9, { y: (h * j) / nv - 0.9, z: out + 0.35, under: true })
  }
}
export function towerTrim(sc, M, w, h, d, c, seed, snow, lite = false, sides = null) {
  const r = rand(seed + 3), stone = `Concrete|${blend(c, '#e6e4dd', 0.55)}`, deck = snow ? SNOW : `Concrete|${shade(c, 0.7)}`
  for (const x of [-1, 1]) for (const z of [-1, 1]) sc.box(stone, M, 2.6, h + 1.4, 2.6, { x: (x * w) / 2, z: (z * d) / 2 })
  sc.box(stone, M, w + 2.4, 2, d + 2.4, { y: h, top: deck, under: true })
  for (const s of [-1, 1]) { sc.box(stone, M, w + 3, 1.6, 0.9, { y: h + 2, z: (s * (d + 2)) / 2 }); sc.box(stone, M, 0.9, 1.6, d + 3, { y: h + 2, x: (s * (w + 2)) / 2 }) }
  if (!lite) { sc.box(stone, M, w + 1.4, 1.2, d + 1.4, { y: Math.min(h * 0.5, 14), under: true }) }
  if (sides) towerFront(sc, M, w, h, d, stone, seed % 3, sides)
  // Up on the roof: a stair house, cooling units, and a water tank or an aerial.
  const k = Math.min(w, d)
  sc.box(stone, M, k * 0.34, 7, k * 0.3, { x: -w * 0.16, z: d * 0.12, y: h + 2, top: deck })
  if (!lite) for (let i = 0; i < 2; i++) sc.box('Metal|#aab4ba', M, 5, 3, 4, { x: w * (0.1 + 0.18 * i), z: -d * 0.24, y: h + 2, bevel: 0.4 })
  if (r() < 0.5) {
    const T = within(M, at(w * 0.2, h + 2, d * 0.2)), b = 'WoodPlanks|#8d6a4c'
    for (const x of [-2, 2]) for (const z of [-2, 2]) sc.box('Metal|#4a555d', T, 0.5, 6, 0.5, { x, z })
    sc.lathe([[3.4, 6, b], [3.4, 12, snow ? SNOW : 'RoofShingles|#5b4a42'], [3.8, 12, snow ? SNOW : 'RoofShingles|#5b4a42'], [0.2, 15, b]], 10, T, { crease: 35 })
  } else sc.tube('Metal|#7b868e', [[w * 0.2, h + 2, 0], [w * 0.2, h + 2 + 16 + r() * 18, 0]], [0.5, 0.12], 5, M)
}
export { rod, both }
