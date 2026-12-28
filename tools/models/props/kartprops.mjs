// The kart races' set pieces, each a model of its own that client/KartWorld puts in place: the
// grandstand with its crowd, the start gantry, the jump, and what stands on the road (prize
// boxes, cones, cardboard boxes, the workers with their pane of glass). In studs, on the ground
// at the origin; see props/sculpt.mjs.
import { Scene, at, rand, shade, tilt, within } from './sculpt.mjs'
import { palm, tuft } from './landart.mjs'

const steel = 'Metal|#56616a', dark = 'Metal|#333c43'
const rod = (sc, l, a, b, r, seg = 5, M = null) => sc.tube(l, [a, b], r, seg, M, { cap: false, crease: 30 })
const SKIN = ['#f1c9a5', '#d9a077', '#a86f4a', '#7a4b30'], HAIR = ['#2b1b12', '#5a3a22', '#d9a441', '#8a3b1e']
const TOPS = ['#d63a34', '#2673c4', '#f0c02e', '#3b9950', '#7d3f9e', '#ea7d24', '#f1f1ee', '#1f9aa8'], LEGS = ['#34495e', '#5b6b7a', '#2c2f36', '#8a7a62']

// Somebody 6.4 studs tall, facing +z. pose: 'sit', 'cheer' (up on their feet, arms in the air) or 'walk'.
export function person(sc, M, { top, legs, skin, hair, pose = 'sit', hat = null, far = false }) {
  const m = (c) => `SmoothPlastic|${c}`
  const hip = pose === 'sit' ? 0.9 : 2.7
  const n = far ? 6 : 8
  const oval = (y, w, d, z = 0) => Array.from({ length: n }, (_, i) => { const a = ((i + 0.5) / n) * Math.PI * 2; return [Math.cos(a) * w, y, Math.sin(a) * d + z] })
  sc.loft([oval(hip - 0.3, 0.72, 0.5), oval(hip + 0.7, 0.7, 0.46), oval(hip + 1.7, 0.98, 0.52), oval(hip + 2.05, 0.6, 0.4)], m(top), { capTop: m(top), crease: 60 }, M)
  const head = within(M, at(0, hip + 2.95, 0.05))
  const face = far ? [[0.3, -0.9, m(skin)], [0.62, -0.42, m(skin)], [0.68, 0.1, m(skin)]] : [[0.26, -1, m(skin)], [0.3, -0.75, m(skin)], [0.62, -0.42, m(skin)], [0.7, 0, m(skin)], [0.56, 0.45, m(skin)], [0.2, 0.66, m(skin)]]
  sc.lathe(face, n, head, { cap: m(skin), crease: 80 })
  if (hat) {
    sc.lathe([[1.02, 0.1, m(hat)], [0.98, 0.26, m(hat)], [0.78, 0.34, m(hat)], [0.68, 0.72, m(hat)], [0.3, 0.94, m(hat)]].filter((_, i) => !far || i !== 1), far ? 6 : 10, head, { cap: m(hat), crease: 50 })
  } else {
    sc.lathe([[0.74, -0.15, m(hair)], [0.76, 0.2, m(hair)], [0.5, 0.68, m(hair)]], n, within(head, tilt(-0.3, 0)), { cap: m(hair), crease: 80 })
  }
  const q = far ? 3 : 5
  for (const s of [-1, 1]) {
    if (pose === 'sit') sc.tube(m(legs), [[s * 0.38, hip, 0], [s * 0.42, hip, 1.5], [s * 0.42, hip - 1.7, 1.6]], [0.38, 0.34, 0.26], q, M)
    else sc.tube(m(legs), [[s * 0.38, hip, 0], [s * 0.42, 1.4, pose === 'walk' ? s * 0.4 : 0.05], [s * 0.42, 0.1, pose === 'walk' ? s * 0.8 : 0]], [0.4, 0.34, 0.28], q, M)
    const sh = hip + 1.75
    const arm = pose === 'cheer' ? [[s * 0.85, sh, 0], [s * 1.45, sh + 0.8, 0.2], [s * 1.25, sh + 2.1, 0.3]]
      : pose === 'walk' ? [[s * 0.9, sh, 0], [s * 1.05, sh - 0.8, 0.5], [s * 0.7, sh - 0.6, 1.5]]
        : [[s * 0.9, sh, 0], [s * 1.08, sh - 1, 0.25], [s * 0.6, sh - 1.4, 1.1]]
    sc.tube(m(top), arm.slice(0, 2), [0.28, 0.24], q, M)
    sc.tube(m(skin), arm.slice(1), [0.21, 0.18], q, M)
  }
}

// The grandstand, 140 studs long and five rows deep, its front rail at +z 4, with its crowd.
export function grandstand(color, seed) {
  const sc = new Scene(), r = rand(seed)
  const W = 140, rows = 5, D = 7, H = 4, base = 3.45
  const deck = 'Concrete|#b9c1c6', seat = `SmoothPlastic|${color}`, back = -rows * D + 3.5
  for (let i = 0; i < rows; i++) {
    const y = base + i * H, z = -i * D
    sc.box(deck, null, W, 1.1, D, { y: y - 1.1, z, under: true })
    sc.box('Concrete|#98a2a8', null, W, H - 1, 0.5, { y: y - H + 0.05, z: z + D / 2 - 0.3 })
    sc.box('SmoothPlastic|#e8b52a', null, W, 0.14, 0.45, { y, z: z + D / 2 - 0.25 })
    // Seats, one to a person, in three blocks with the stairs between.
    for (let c = 0; c < 38; c++) {
      if (c === 12 || c === 25) {
        for (const q of [0, 1]) sc.box('Concrete|#ccd2d5', null, 5, 1.35 * (q + 1), 1.6, { x: -65 + c * 3.51, y, z: z - 1.2 - q * 1.5 })
        continue
      }
      if (c === 13 || c === 26) continue // (the stairs are two seats wide)
      const x = -65 + c * 3.51
      sc.box(seat, null, 2.9, 0.45, 2.3, { x, y: y + 1.35, z: z - 0.5 })
      sc.box(seat, null, 2.9, 2.6, 0.4, { x, y: y + 1.7, z: z - 1.75 })
      if (r() < 0.52) {
        const up = r() < 0.3
        person(sc, at(x, y + (up ? 0 : 0.98), z + (up ? 1 : -0.7), (r() - 0.5) * 0.5, 1.02 + r() * 0.14), { top: TOPS[Math.floor(r() * 8)], legs: LEGS[Math.floor(r() * 4)], skin: SKIN[Math.floor(r() * 4)], hair: HAIR[Math.floor(r() * 4)], pose: up ? 'cheer' : 'sit', hat: r() < 0.22 ? TOPS[Math.floor(r() * 8)] : null, far: true })
      }
    }
  }
  // Front rail over a clad skirt, the frame under the terrace, and the back wall.
  sc.box(`SmoothPlastic|${shade(color, 0.85)}`, null, W, 3.4, 0.6, { y: 0, z: D / 2 + 0.1 })
  for (const y of [5.2, 7.2]) rod(sc, steel, [-W / 2, y, 4], [W / 2, y, 4], 0.17)
  for (let x = -70; x <= 70; x += 10) rod(sc, steel, [x, 3, 4], [x, 7.2, 4], 0.2)
  sc.box('Metal|#cfd6da', null, W, 26, 0.7, { y: 0, z: back - 0.6 })
  for (let x = -66; x <= 66; x += 12) sc.box('Metal|#b7c0c5', null, 1, 26, 0.5, { x, y: 0, z: back - 1.1 })
  for (const x of [-W / 2, W / 2]) {
    // Stepped sides.
    for (let i = 0; i < rows; i++) sc.box('Concrete|#a5aeb3', null, 0.7, base + i * H, D, { x, z: -i * D })
    for (let i = 0; i <= rows; i++) rod(sc, steel, [x, base + Math.min(i, rows - 1) * H, 3.4 - i * D], [x, base + Math.min(i, rows - 1) * H + 3.6, 3.4 - i * D], 0.18)
    rod(sc, steel, [x, base + 3.6, 3.4], [x, base + 4 * H + 3.6, 3.4 - 4 * D], 0.18)
  }
  // The roof: raking trusses off the back posts, a sheet over them with a deep front edge.
  const y0 = 41, y1 = 45.5, zf = 7, zb = back - 2
  for (let k = 0; k <= 5; k++) {
    const x = -W / 2 + 2 + (k * (W - 4)) / 5
    rod(sc, steel, [x, 0, back + 0.6], [x, y0, back + 0.6], 0.75, 7)
    rod(sc, steel, [x, y0 - 0.4, zb], [x, y1 - 0.4, zf], 0.4)
    rod(sc, steel, [x, y0 - 4, back + 0.6], [x, y1 - 1.6, zf - 3], 0.32)
    for (let j = 0; j < 6; j++) {
      const p = (u, low) => [x, low ? y0 - 4 + (y1 - 1.6 - y0 + 4) * u : y0 + (y1 - y0) * u - 0.4, back + 0.6 + (zf - 3 - back - 0.6) * u]
      rod(sc, steel, p(j / 6, j % 2 === 0), p((j + 1) / 6, j % 2 === 1), 0.18, 4)
    }
  }
  const lean = Math.atan2(y1 - y0, zf - zb), long = Math.hypot(zf - zb, y1 - y0)
  const roof = tilt(-lean, 0, at(0, (y0 + y1) / 2, (zf + zb) / 2))
  sc.box(`Metal|${shade(color, 0.92)}`, roof, W + 5, 0.7, long, { under: true })
  for (let x = -70; x <= 70; x += 7) sc.box(`Metal|${color}`, roof, 0.7, 0.5, long, { x, y: 0.7 })
  sc.box('SmoothPlastic|#f3f4f4', null, W + 5.4, 3, 0.7, { y: y1 - 1.6, z: zf, under: true })
  for (let x = -60; x <= 60; x += 20) {
    sc.box(dark, null, 3.4, 1, 1.6, { x, y: y1 - 3.4, z: zf - 2.4, under: true })
    sc.box('Neon|#fff4d2', null, 2.8, 0.2, 1.1, { x, y: y1 - 3.5, z: zf - 2.4, under: true })
  }
  return sc
}

// The start gantry over a road whose walls stand `half` studs from the middle: a lattice beam on
// two lattice towers, with the housing for five lamps (which client/KartWorld lights) on the
// side the karts come from (-z).
export function gantry(half) {
  const sc = new Scene(), w = half + 4
  const lattice = (p, q, side, n, r, brace) => {
    // Four rods from p to q, `side` apart, laced together.
    const d = [0, 1, 2].map((k) => q[k] - p[k]), upright = Math.abs(d[1]) > 1
    const c = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => (upright ? [a * side, 0, b * side] : [0, a * side, b * side]))
    const on = (i, u) => p.map((x, k) => x + d[k] * u + c[i][k])
    for (let i = 0; i < 4; i++) {
      rod(sc, steel, on(i, 0), on(i, 1), r, 6)
      for (let j = 0; j < n; j++) rod(sc, steel, on(j % 2 ? i : (i + 1) % 4, j / n), on(j % 2 ? (i + 1) % 4 : i, (j + 1) / n), brace, 4)
    }
  }
  for (const s of [-1, 1]) {
    lattice([s * w, 0, 0], [s * w, 47, 0], 1.7, 8, 0.36, 0.18)
    sc.box('Concrete|#b4bcc0', null, 7, 1.8, 7, { x: s * w, bevel: 0.4 })
    sc.box('SmoothPlastic|#e8b52a', null, 4.6, 5, 4.6, { x: s * w, y: 1.8, bevel: 0.5 })
    sc.box('SmoothPlastic|#26282b', null, 4.7, 1.2, 4.7, { x: s * w, y: 3.7, bevel: 0.4 })
    sc.box(dark, null, 4.8, 1, 4.8, { x: s * w, y: 47, bevel: 0.25 })
  }
  lattice([-w, 44, 0], [w, 44, 0], 2.1, 16, 0.36, 0.18)
  // The board's back and frame; chequered ends.
  const b = half * 1.24
  sc.box(dark, null, b + 1.2, 8.4, 5.6, { y: 39.8, under: true, bevel: 0.3 })
  for (const s of [-1, 1]) for (let x = 0; x < 4; x++) for (let y = 0; y < 2; y++) {
    for (const z of [-1, 1]) sc.box(`SmoothPlastic|${(x + y) % 2 ? '#1b1d20' : '#f3f4f4'}`, null, 3.4, 3.4, 0.3, { x: s * (b / 2 + 4) + (x - 1.5) * 3.4, y: 40.6 + y * 3.4, z: z * 2.75, under: true })
  }
  // The lamps' housing, each under a hood.
  sc.box('SmoothPlastic|#1b1d20', null, 34, 6.2, 2.4, { y: 32.9, z: -2.4, bevel: 0.5, under: true })
  for (const x of [-12, 12]) rod(sc, dark, [x, 39, -2.4], [x, 40.6, -2.4], 0.4)
  for (let i = 0; i < 5; i++) {
    const M = at(-13 + i * 6.5, 36, -3.5)
    const arc = (r, z) => Array.from({ length: 9 }, (_, k) => { const a = Math.PI * (k / 8); return [Math.cos(a) * r, Math.sin(a) * r, z] })
    sc.loft([arc(2.45, 0), arc(2.45, -2)], 'SmoothPlastic|#2c3035', { open: true, crease: 60 }, M)
    sc.loft([arc(2.3, -2), arc(2.3, 0)], 'SmoothPlastic|#101214', { open: true, crease: 60 }, M)
  }
  return sc
}

// The jump: a steel ramp up, a level top and a ramp down, chevrons painted up both slopes, rails
// down the sides. w across and l along the road, h high.
export function jump(sc, M, w, l, h = 5) {
  const X = w / 2, Z = l / 2, flat = l * 0.17, lip = 0.24
  const line = [[-Z, lip], [-Z + 1.2, lip + 0.35], [-flat - 1.5, h - 0.3], [-flat, h], [flat, h], [flat + 1.5, h - 0.3], [Z - 1.2, lip + 0.35], [Z, lip]]
  const n = 2 * Math.max(3, Math.round(w / 9))
  // Slanting stripes: every second one dark, sheared along the slope.
  const xs = Array.from({ length: n + 1 }, (_, i) => -X + (w * i) / n)
  for (const s of [-1, 1]) {
    const slope = line.slice(0, 4).map(([z, y]) => [z * -s, y])
    const rows = []
    const along = (u) => { const f = u * 3, i = Math.min(2, Math.floor(f)); return slope[i].map((x, k) => x + (slope[i + 1][k] - x) * (f - i)) }
    for (let i = 0; i <= 3; i++) rows.push(along(i / 3))
    const F = rows.map(([z, y]) => xs.map((x) => [x, y, z]))
    const ordered = s > 0 ? [...F].reverse() : F
    sc.mesh(ordered.flat().map(M), ordered.slice(0, -1).flatMap((_, r) => xs.slice(0, -1).map((_, c) => { const a = r * (n + 1) + c; return { v: [a, a + n + 1, a + n + 2, a + 1], l: c % 2 ? 'SmoothPlastic|#2a2c30' : 'SmoothPlastic|#f0b91f' } })), 25)
  }
  sc.sheet([-flat, flat].map((z) => [[-X, h, z], [X, h, z]].map(M)), 'DiamondPlate|#8f9aa1')
  for (const s of [-1, 1]) {
    // The side: a closed plate under the ramp's line, and a rail along its top.
    const V = [], F = []
    line.forEach(([z, y]) => V.push([s * X, y, z], [s * X, -0.4, z]))
    for (let i = 0; i + 1 < line.length; i++) { const a = i * 2; F.push({ v: s > 0 ? [a, a + 2, a + 3, a + 1] : [a, a + 1, a + 3, a + 2], l: 'Metal|#59646c' }) }
    sc.mesh(V, F, 20, M)
    sc.tube('SmoothPlastic|#d8322c', line.map(([z, y]) => [s * (X + 0.25), y + 0.55, z]), 0.5, 8, M, { crease: 60 })
  }
}

// What stands on the road.
export function prizebox() {
  const sc = new Scene(), s = 6.2, face = 'SmoothPlastic|#7c3fd6', trim = 'Metal|#f2c14a', h = s / 2
  sc.box(face, null, s - 0.5, s - 0.5, s - 0.5, { y: -h + 0.25, under: true })
  const e = h - 0.35
  for (const a of [-1, 1]) for (const b of [-1, 1]) {
    sc.tube(trim, [[a * e, b * e, -h + 0.2], [a * e, b * e, h - 0.2]], 0.5, 6)
    sc.tube(trim, [[a * e, -h + 0.2, b * e], [a * e, h - 0.2, b * e]], 0.5, 6)
    sc.tube(trim, [[-h + 0.2, a * e, b * e], [h - 0.2, a * e, b * e]], 0.5, 6)
    for (const c of [-1, 1]) sc.box('Metal|#ffe08a', null, 1.5, 1.5, 1.5, { x: a * e, y: b * e - 0.75, z: c * e, bevel: 0.35, under: true })
  }
  // A star on every side.
  const star = Array.from({ length: 10 }, (_, i) => { const a = (i / 10) * Math.PI * 2 - Math.PI / 2, r = i % 2 ? 0.85 : 1.9; return [Math.cos(a) * r, 0, Math.sin(a) * r] })
  const lay = (M) => sc.loft([star, star.map(([x, , z]) => [x * 0.94, 0.3, z * 0.94])], 'SmoothPlastic|#ffd84d', { capTop: 'SmoothPlastic|#ffd84d', crease: 20 }, M)
  const o = h - 0.27
  lay((p) => [p[0], o + p[1], p[2]]); lay((p) => [p[0], -o - p[1], -p[2]])
  for (const q of [0, 1, 2, 3]) { const T = at(0, 0, 0, (q * Math.PI) / 2); lay((p) => T([p[0], -p[2], o + p[1]])) }
  return sc
}
export function cone() {
  const sc = new Scene(), o = 'SmoothPlastic|#f0641e', w = 'SmoothPlastic|#f6f6f4'
  sc.box('SmoothPlastic|#33363a', at(0, -3.5, 0), 4.8, 0.55, 4.8, { bevel: 0.25 })
  sc.lathe([[1.75, -3, o], [1.42, -1.5, w], [1.1, -0.1, o], [0.85, 1, w], [0.63, 1.95, o], [0.38, 3.05, o], [0.25, 3.2, o]], 16, null, { cap: 'SmoothPlastic|#a53f0e', crease: 40 })
  return sc
}
export function carton() {
  // One stud across; client/KartWorld makes each as big as it needs.
  const sc = new Scene(), c = 'Cardboard|#c49a62'
  sc.box(c, at(0, -0.5, 0), 1, 1, 1, { bevel: 0.03 })
  sc.box('SmoothPlastic|#dcc08c', at(0, 0.5, 0), 0.16, 0.012, 0.98)
  for (const s of [-1, 1]) sc.box('SmoothPlastic|#dcc08c', at(0, 0.22, s * 0.501), 0.16, 0.28, 0.012)
  sc.box('SmoothPlastic|#f1efe8', at(0.501, -0.1, 0.18), 0.012, 0.26, 0.34)
  return sc
}
export function worker() {
  const sc = new Scene()
  person(sc, at(0, 0, 0, 0, 1.75), { top: '#f07c1e', legs: '#3c5068', skin: '#d9a077', hair: '#2b1b12', pose: 'walk', hat: '#f2c52e' })
  for (const y of [6, 7.4]) sc.lathe([[1.38, y - 0.25, 'SmoothPlastic|#eef3c0'], [1.42, y + 0.25, 'SmoothPlastic|#eef3c0']], 8, (p) => [p[0], p[1], p[2] * 0.72], { crease: 60 })
  return sc
}

// What client/VenueDress stands along Sunset Boardwalk: its palms, and grass for the dunes.
export function palmtree(seed) {
  const sc = new Scene()
  palm(sc, at(0, 0, 0), seed)
  return sc
}
export function marram() {
  const sc = new Scene()
  for (let i = 0; i < 4; i++) tuft(sc, at(Math.cos(i * 1.9) * 1.5 * (i ? 1 : 0), -0.15, Math.sin(i * 1.9) * 1.5 * (i ? 1 : 0), i * 1.3, 2.7 - i * 0.3), '#8fa05a', '#76894a', i * 0.27)
  return sc
}
