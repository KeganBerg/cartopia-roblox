// The drag strips' street and scenery (client/DragStrip's venues), sculpted with props/venuekit.mjs
// in place of the web game's plain boxes and cones. dressStrip(data, model) takes the web's own
// pieces out of a "race:<venue>[:<dist>]" model, but for what carries words, pictures or lights and
// the town buildings along the way, and returns the scene that takes their place; farScene(venue,
// season) is the land on the horizon, which rides along with the camera.
//
// Studs: x across the street (0 = its middle, the sea and the corn on -x), z along it (0 = the
// start line). What stands along the street is laid out by stretches of it, each from its own
// seed, so the half mile and the mile begin with the very same shapes as the quarter mile (and
// share their meshes). client/VenueDress adds what moves and the crowd: its spots stay clear.
import { Scene, at, noise, rand, shade, smooth, within } from './sculpt.mjs'
import { BOXES, boat, container, crane, lighthouse } from './kartart.mjs'
import { flowers, mesa, ridge, rocks, shrub, tuft, deadwood } from './landart.mjs'
import * as K from './venuekit.mjs'

const S = 10
export const ROAD = 16, EDGE = 26, WALK_Y = 0.8, GROUND = -0.5
const CUT = { patch: 1000, across: 0.5 } // as build.mjs merges the strips (STRIP_CHUNK)
const SHORE = -81, QUAY = -56, DRESS = 1500
const SP = 'SmoothPlastic|', SNOW = 'Snow|#f1f5f8'
const LOOK = {
  main: { road: '#7b8187', walk: 'Pavement|#d8d2c4', band: 'Brick|#b0674f', kerb: 'Concrete|#c6c4bd', pole: '#39444b' },
  beach: { road: '#85888b', walk: 'WoodPlanks|#b98c60', band: 'WoodPlanks|#a87b52', kerb: 'Concrete|#d6cfc0', pole: '#dfe4e6' },
  desert: { road: '#8a8078', walk: 'Sand|#c58a56', soft: true, pole: '#6d4c3a', wood: true },
  snow: { road: '#868f98', walk: 'Snow|#e2eaf0', soft: true, pole: '#5d4334', wood: true },
  farm: { road: '#84868a', walk: 'Ground|#9c8262', soft: true, pole: '#6d4c3a', wood: true },
  docks: { road: '#777d83', walk: 'Concrete|#b1b8bc', band: 'Concrete|#c3c9cc', kerb: 'Concrete|#c3c9cc', pole: '#e8ab22' },
}

// The web's pieces, told apart by shape and size.
function read(data, model) {
  const L = (m, i) => Math.hypot(m[i * 4], m[i * 4 + 1], m[i * 4 + 2]) * S
  return model.pieces.map((p) => {
    const g = data.geos[p.g], P = g.params ?? {}, m = p.m
    const kind = g.type.replace('Geometry', '')
    const size = [(P.width ?? 2 * (P.radius ?? P.radiusBottom ?? 0.5)) * L(m, 0), (P.height ?? 1) * L(m, 1), (P.depth ?? 0) * L(m, 2)]
    return { p, kind, size, x: m[12] * S, y: m[13] * S, z: m[14] * S, c: p.look.c, tex: p.look.tex }
  })
}
const like = (q, kind, ...size) => q.kind === kind && size.every((s, i) => s === null || Math.abs(q.size[i] - s) < 0.06 + s * 0.02)

// Spots along the strip, from its own seed every `step` studs: make(z, r, i).
function along(z0, z1, step, seed, make) {
  for (let i = Math.floor(z0 / step); i * step < z1; i++) {
    const r = rand(Math.abs(i) * 131 + seed * 977 + (i < 0 ? 50021 : 0))
    r(); r()
    const z = (i + 0.15 + r() * 0.7) * step
    if (z >= z0 && z < z1) make(z, r, i)
  }
}
const even = (z0, z1, step, make) => { for (let i = Math.ceil(z0 / step); i * step <= z1; i++) make(i * step, i) }
// Ground between columns xs (outward from the street), side by side: y(x, z).
function land(sc, side, xs, z0, z1, step, y, look, crease = 70) {
  const rows = []
  for (let z = Math.floor(z0 / step) * step; z < z1 + step; z += step) { const row = xs.map((x) => [side * x, y(side * x, z), z]); rows.push(side > 0 ? row : row.reverse()) }
  const n = xs.length - 1
  sc.sheet(rows, typeof look === 'function' ? (r, c) => look(side > 0 ? c : n - 1 - c, r) : look, crease)
}
// The face of something on `side` that looks at the street.
const face = (side) => (-side * Math.PI) / 2

function street(sc, id, W, z0, z1, len, snow) {
  const T = LOOK[id], A = 'Asphalt|', step = 100
  // Two lanes, each worn darker where the wheels run, darkest off the start line.
  const half = [[0, 1], [3.2, 0.985], [4.4, 0.955], [5.4, 0.925], [7.2, 0.955], [8.8, 0.955], [10.6, 0.925], [11.6, 0.955], [12.8, 0.985]]
  const xs = [-ROAD, ...half.slice(1).map((h) => -h[0]).reverse(), 0, ...half.slice(1).map((h) => h[0]), ROAD]
  const tone = [...half.map((h) => h[1]).reverse(), ...half.map((h) => h[1])]
  const rows = []
  for (let z = z0; z < z1 + 1; z += step) rows.push(xs.map((x) => [x, 0, Math.min(z, z1)]))
  sc.sheet(rows, (r, c) => A + shade(T.road, tone[c] * 1), 30)
  // Rubber laid down leaving the line, and a few black streaks further on.
  const r = rand(77), rub = SP + shade(T.road, 0.4)
  const streak = (x, z, long, w, o) => { const s = []; for (let i = 0; i <= 8; i++) { const u = i / 8, k = w * Math.min(1, 6 * (1 - u)) * Math.min(1, 0.3 + u * 6); s.push([[x - k + Math.sin(u * 2 + x) * 0.3, 0.07, z + long * u], [x + k + Math.sin(u * 2 + x) * 0.3, 0.07, z + long * u]]) } sc.sheet(s, `${rub}|${o}`) }
  for (const lane of [-8, 8]) for (const w of [-2.9, 2.9]) { streak(lane + w, -34, 190, 0.95, 0.5); streak(lane + w + 0.4, -20, 90, 0.8, 0.45); streak(lane + w, len - 60 + r() * 30, 240, 0.7, 0.72) }
  along(260, len - 60, 170, 3, (z, q) => { const x = (q() < 0.5 ? -8 : 8) + (q() - 0.5) * 3; for (const w of [-2.8, 2.8]) streak(x + w, z, 50 + q() * 40, 0.55, 0.76) })
  // The kerb and the walk, or a soft shoulder out of town.
  const N = noise(12)
  for (const side of [-1, 1]) {
    const prof = T.soft
      ? [[ROAD, 0], [17.3, 0.55], [18.6, WALK_Y], [25, WALK_Y], [27.2, 0.45], [30.5, GROUND - 0.1]]
      : [[ROAD, 0], [16.06, 0.62], [16.3, WALK_Y], [17.5, WALK_Y], [17.9, WALK_Y], [24.2, WALK_Y], [EDGE, WALK_Y], [EDGE + 0.15, GROUND - 0.4]]
    const looks = T.soft ? prof.slice(1).map(() => T.walk) : [T.kerb, T.kerb, T.kerb, `Concrete|${shade(T.kerb.split('|')[1], 0.8)}`, T.walk, T.band, T.kerb]
    land(sc, side, prof.map((p) => p[0]), z0, z1, T.soft ? 25 : step, (x, z) => {
      const p = prof.find((q) => q[0] === Math.abs(x))
      return p[1] + (T.soft && p[0] > 26 ? 0.35 * N(z / 30, side, p[0], 1) : 0)
    }, (c) => looks[c], 28)
    if (T.soft) along(z0, Math.min(z1, len + 700), 26, 20 + side, (z, q) => { if (!snow && id !== 'snow') tuft(sc, at(side * (26 + q() * 4), GROUND + 0.4, z, q() * 6, 1.1 + q() * 1), id === 'desert' ? '#bd9c57' : '#7fae4d', id === 'desert' ? '#98793c' : '#5f8f3c', q()) })
  }
}

// What every strip has: lamps, bunting, barriers, the arches, and in town the hydrants and bins.
function furniture(sc, id, web, drop, far) {
  const T = LOOK[id]
  const bulbs = web.filter((q) => like(q, 'Box', 1.6, 0.4, 2) && q.c === '#fff4dc')
  for (const q of web.filter((q) => like(q, 'Cylinder', 1.2, 18))) {
    drop(q)
    const b = bulbs.reduce((a, o) => (Math.hypot(o.x - q.x, o.z - q.z) < Math.hypot(a.x - q.x, a.z - q.z) ? o : a))
    if (q.z < far) K.lamp(sc, at(q.x, WALK_Y - 0.1, q.z), T.pole, b.y - WALK_Y, b.x - q.x, T.wood)
    else drop(b)
  }
  web.filter((q) => like(q, 'Box', 0.5, 0.4, 5) || like(q, 'Cylinder', 2.6, 0.9)).forEach(drop)
  // Bunting: thirteen flags across the street between two poles.
  const flags = new Map()
  for (const q of web.filter((q) => like(q, 'Cone', 2.4, 2.4))) { drop(q); const k = Math.round(q.z); (flags.get(k) ?? flags.set(k, []).get(k)).push(q) }
  web.filter((q) => like(q, 'Cylinder', 1, 38.5)).forEach(drop)
  for (const [z, f] of flags) { const ys = f.map((q) => q.y + 1.2); K.bunting(sc, at(0, 0, z), 22, Math.max(...ys), Math.max(...ys) - Math.min(...ys)) }
  // Crowd barriers: a pair of boards for each ten studs.
  const rails = web.filter((q) => like(q, 'Box', 0.4, 0.7, 9.4))
  rails.forEach(drop); web.filter((q) => like(q, 'Box', 0.4, 4.8, 0.4)).forEach(drop)
  for (const q of rails.filter((q) => q.y < 4)) K.barrier(sc, at(q.x, WALK_Y, q.z), 9.9, q.c === '#e53935')
  // The start's and the finish's arches: lattice masts on concrete feet, a truss behind the banner.
  const posts = web.filter((q) => like(q, 'Box', 1.4, 32, 1.4))
  posts.forEach(drop)
  for (const q of posts) {
    K.mast(sc, at(q.x, 0, q.z), 33.5)
    if (q.x < 0) for (const y of [27.4, 33.6]) sc.box('Metal|#c6cdd1', null, 2 * -q.x + 1.4, 0.5, 0.9, { y: y - 0.25, z: q.z, under: true })
  }
  // The start's light tree and the photo camera keep their own pieces; the town's odds and ends:
  for (const q of web.filter((q) => like(q, 'Cylinder', 1.4, 2.4) && q.c === '#e53935')) { drop(q); if (q.z < far) K.hydrant(sc, at(q.x, WALK_Y, q.z, face(Math.sign(q.x)))) }
  for (const q of web.filter((q) => like(q, 'Cylinder', 1.8, 3.2) && q.c === '#37474f')) { drop(q); if (q.z < far) K.bin(sc, at(q.x, WALK_Y, q.z)) }
  web.filter((q) => (q.kind === 'Sphere' && Math.abs(q.size[0] - 1.3) < 0.05 && q.c === '#e53935') || like(q, 'Cylinder', 2.2, 0.3)).forEach(drop)
}

// ---- The venues ----
function main(sc, c) {
  const { z0, z1, far, snow, web, drop, season } = c, N = noise(21)
  const grass = snow ? SNOW : `Grass|${season === 'fall' ? '#93a552' : '#7cb653'}`
  for (const side of [-1, 1]) {
    land(sc, side, [26.1, 34, 60, 90, 130, 200, 420, 800, 1300], z0 - 100, z1, 100, (x, z) => (Math.abs(x) < 70 ? GROUND : GROUND + 0.8 * N(x / 90, 0, z / 90, 2)), grass)
    // A low hedge at the back of the plots, with trees' worth of shrubs behind it.
    along(z0, far, 34, 30 + side, (z, r) => {
      const x = side * (96 + r() * 22), g = snow ? '#5f7d62' : ['#4f8c3b', '#5b9a43', '#477f38'][Math.floor(r() * 3)]
      shrub(sc, at(x, GROUND - 0.2, z, r() * 6, 3.6 + r() * 3.4), snow ? '#dfe8ec' : g, r(), z < c.len + 200)
      if (r() < 0.4) rocks(sc, at(x - side * 9, GROUND - 0.3, z + 11, r() * 6, 2 + r() * 1.6), { pick: r(), near: false, snow })
    })
  }
  // The towers keep their boxes (client/VenueDress puts their windows on, lit at night).
  for (const [i, q] of web.filter((q) => q.tex === 'towerTex').entries()) if (q.z < far + 200) towers(sc, q, i, snow, q.z > c.len + 500)
}
const TOWER = ['#b26a52', '#c9b592', '#93a3ae', '#c2a085', '#7d93a8', '#a7b0a2', '#9c6f62', '#d3d0c8']
export function towers(sc, q, i, snow, lite) {
  const m = q.p.m, ry = Math.atan2(-m[2], m[0])
  q.c = TOWER[(i * 5 + Math.floor(i / 8)) % TOWER.length]
  q.p.look = { ...q.p.look, c: q.c }
  // (The faces the street sees: the near end, and the side toward it.)
  const sides = [0, 1, 2, 3].filter((k) => { const a = ry + (k * Math.PI) / 2; return Math.cos(a) < 0.7 && Math.sin(a) * q.x < 0.7 * Math.abs(q.x) && !(Math.abs(Math.sin(a)) > 0.7 && Math.sin(a) * q.x > 0) })
  K.towerTrim(sc, at(q.x, q.y - q.size[1] / 2, q.z, ry), ...q.size, q.c, i, snow, lite, lite ? null : sides)
}

function beach(sc, c) {
  const { z0, z1, len, far, shops } = c, N = noise(33), top = far + 100
  const sand = 'Sand|#e9d3a0', clear = (z, room = 22) => shops.every((s) => Math.abs(s - z) > room)
  // The sand: level by the boardwalk, dunes rising behind the huts, a wet shore under the sea.
  land(sc, 1, [26.1, 40, 60, 78, 95, 115, 140, 170, 210, 270, 360, 480, 700, 1100], z0 - 100, top, 30, (x, z) => GROUND + smooth(76, 190, x) * (9 + 13 * N(x / 95, 0, z / 95, 3)) + smooth(200, 700, x) * 22, sand)
  const wob = (z, k) => 2.2 * N(z / 45, k, 0, 2)
  land(sc, -1, [26.1, 36, 50, 65], z0 - 100, top, 50, (x) => (x < -60 ? 0.5 : GROUND), sand)
  {
    const cols = [[64.8, 0.545], [72, 0.52], [77, 0.5], [82, 0.35], [92, -0.6]], rows = []
    for (let z = Math.floor((z0 - 100) / 12) * 12; z < top; z += 12) rows.push(cols.map(([x, y], i) => [-(x + (i && i < 4 ? wob(z, i) : 0)), y, z]).reverse())
    sc.sheet(rows, (r, i) => ['Sand|#a98f63', 'Sand|#b99e6e', 'Sand|#cbb07b', 'Sand|#dcc28d'][i], 70)
  }
  // The sea: from clear shallows out to deep blue, in long low waves, foam along the shore.
  const tone = ['#7fd3cf', '#62c4cb', '#4bb3c6', '#3aa2be', '#2f90b3', '#2880a7', '#24739c']
  const cols = [79, 92, 108, 128, 152, 182, 220, 270, 330, 410, 520, 680, 900, 1300], rows = []
  for (let z = Math.floor((z0 - 100) / 26) * 26; z < top; z += 26) rows.push(cols.map((x, i) => { const k = smooth(80, 200, x); return [-(x + (i ? x * 0.05 * N(z / 60, i * 3, 1, 2) : wob(z, 7))), 0.55 + (i ? 0.12 + k * 0.5 * N(x / 34, 2, z / 46, 2) : 0), z] }).reverse())
  sc.sheet(rows, (r, i) => `Glass|${tone[Math.min(6, Math.floor((cols.length - 2 - i) * 0.62))]}`, 80)
  const foam = (o) => `SmoothPlastic|#f6fcfd|${o}`
  { // The wash up the sand, its edge scalloped, and a thinner line behind it.
    const f = [], g = []
    for (let z = Math.floor((z0 - 50) / 7) * 7; z < far; z += 7) {
      const e = 78 + wob(z, 7) - 1.6 - 1.4 * Math.abs(Math.sin(z / 15 + 2 * N(z / 60, 4, 0, 1)))
      f.push([[-(e + 3.6 + 1.2 * N(z / 12, 1, 5, 1)), 0.82, z], [-e, 0.72, z]]); g.push([[-(e + 11 + 1.6 * N(z / 17, 6, 5, 2)), 0.86, z], [-(e + 9.4 + 1.2 * N(z / 14, 9, 5, 2)), 0.86, z]])
    }
    sc.sheet(f, foam(0.18)); sc.sheet(g, foam(0.42))
  }
  // Breakers rolling in: a curling ridge of clear water, white along its crest.
  for (const [k, x0, high] of [[0, 104, 1.5], [1, 134, 2.1], [2, 176, 2.3]]) along(z0, far, 230 + k * 40, 60 + k, (z, r) => {
    const long = 110 + r() * 90, x = x0 + r() * 10, a = [], n = 14
    for (let i = 0; i <= n; i++) { const u = i / n, h = high * Math.sin(Math.PI * u) ** 0.7, o = x + 3.5 * Math.sin(u * 3 + k) + 1.5 * N(u * 6, k, z, 1), zz = z + long * (u - 0.5); a.push([[o + 7, 0.4], [o + 3.4, 0.5 + h * 0.6], [o + 1.2, 0.55 + h], [o, 0.5 + h * 0.86], [o - 0.8, 0.5 + h * 0.3], [o - 3.6 - r() * 1.4, 0.76]].map(([q, y]) => [-q, y, zz])) }
    sc.sheet(a, (q, i) => ['Glass|#58bccb', 'Glass|#6fcbd2', 'SmoothPlastic|#f8fdfe', 'SmoothPlastic|#eef9fb', foam(0.3)][i], 60)
  })
  // The boardwalk's rail: turned posts with round tops, two rails and a rope.
  const white = SP + '#f3f3ef'
  even(z0, far, 15, (z) => {
    if (!clear(z, 16)) return
    const M = at(35.5, GROUND, z)
    sc.lathe([[0.62, 0, white], [0.62, 0.8, white], [0.36, 1.1, white], [0.36, 4.7, white], [0.62, 4.9, white], [0.62, 5.3, white], [0.3, 5.45, white], [0.55, 5.9, white], [0.3, 6.4, white]], 7, M, { cap: white, crease: 45 })
    if (!clear(z + 15, 16)) return
    sc.box(white, M, 0.5, 0.5, 14.8, { y: 4.1, z: 7.5, under: true }); sc.box(white, M, 0.36, 0.36, 14.8, { y: 1.5, z: 7.5, under: true })
    if (z < len + 300) sc.tube('SmoothPlastic|#c9ad7c', [0, 0.25, 0.5, 0.75, 1].map((u) => [0, 3.7 - Math.sin(Math.PI * u) * 0.8, u * 15]), 0.13, 4, M, { cap: false })
  })
  // Huts, shoulder to shoulder, with bigger beach houses up on the dunes behind them.
  even(z0 + 20, far, 27, (z, i) => { if (clear(z, 34)) { const r = rand(Math.abs(i) * 17 + 5); r(); K.beachHut(sc, at(63 + r() * 2, GROUND, z, face(1) + (r() - 0.5) * 0.06), i * 7 + 900, 17 + r() * 3.5, z < len + 350) } })
  along(z0, far, 125, 70, (z, r, i) => K.beachHut(sc, at(150 + r() * 26, 7, z, face(1) + (r() - 0.5) * 0.5, 2 + r() * 0.5), i * 11 + 300, 20, z < len + 150))
  // Dune grass and flowers.
  along(z0, Math.min(far, len + 500), 9, 71, (z, r) => tuft(sc, at(84 + r() * r() * 90, GROUND + 0.3 + smooth(76, 190, 84) * 3, z, r() * 6, 2 + r() * 1.8), '#b7b76a', '#94a052', r()))
  along(z0, Math.min(far, len + 500), 13, 72, (z, r) => tuft(sc, at(-(27.5 + r() * 6), GROUND, z, r() * 6, 1.2 + r()), '#b7b76a', '#94a052', r()))
  along(z0, len + 300, 60, 73, (z, r) => { if (clear(z)) flowers(sc, at(38 + r() * 5, GROUND, z, r() * 6, 1.7), ['#f07fa0', '#f2c230', '#f6f5f1'][Math.floor(r() * 3)], r()) })
  // On the sand.
  for (const k of [0.25, 0.6, 0.9]) K.lifeguard(sc, at(-58, GROUND + 0.4, (len + DRESS) * k, -Math.PI / 2 + 0.15))
  K.lifeguard(sc, at(-58, GROUND + 0.4, 250, -Math.PI / 2 - 0.1))
  for (const z of [330, 760]) K.sandcastle(sc, at(-46, GROUND, z, 0.6))
  K.volleyball(sc, at(-50, GROUND, 560, Math.PI / 2 - 0.1))
  along(-60, len + 500, 95, 74, (z, r) => { const c1 = ['#e8625a', '#f2c230', '#3b86b5', '#48a457'][Math.floor(r() * 4)]; K.surfboard(sc, within(at(-(33 + r() * 8), GROUND - 0.8, z, r() * 1.6 - 0.8 + Math.PI / 2), (p) => [p[0] + p[1] * 0.1, p[1], p[2]]), c1, '#f6f5f1') })
  // The pier, a third of the way down, and boats at anchor.
  K.pier(sc, at(SHORE + 24, 0, 660, -Math.PI / 2), 170, 9)
  const tint = ['#e0453a', '#2f7fc4', '#f2c230', '#2f8f8a']
  along(-100, far, 210, 75, (z, r, i) => { if (Math.abs(z - 660) > 60) K.sailboat(sc, at(-(300 + r() * 420), 0.3, z, r() * 6, 1.5 + r() * 0.5), tint[Math.abs(i) % 4]) })
}

const ROCK = ['#b5663f', '#c17549', '#aa5e3f', '#c67f53', '#b86d46']
function desert(sc, c) {
  const { z0, z1, len, far, dress } = c, N = noise(41), top = far + 100, stop = dress * 0.3
  const sand = 'Sand|#d9a469'
  const y = (x, z) => { const a = Math.abs(x); return GROUND + smooth(125, 300, a) * (5 + 9 * N(x / 120, 0, z / 120, 3)) + smooth(300, 800, a) * 16 }
  for (const side of [-1, 1]) {
    land(sc, side, [28, 44, 70, 100, 125, 155, 190, 235, 290, 360, 460, 620, 850, 1200], z0 - 100, top, 40, y, sand)
    // Mesas in two lines: close ones to run between, big ones behind (clear of the railway).
    along(z0, far, 150, 80 + side, (z, r, i) => {
      const w = 30 + r() * 34, x = side * (128 + w * 1.25 + r() * 40)
      mesa(sc, at(x, y(x, z) - 2, z, r() * 6), { w, h: w * (0.75 + r() * 0.8) + 16, seed: Math.abs(i) * 3 + 40 + side, butte: r() < 0.3, detail: z < len + 350 ? 1 : 0, bands: ROCK })
      if (r() < 0.8) rocks(sc, at(x - side * w * 1.35, y(x - side * w * 1.35, z) - 1, z + 20, r() * 6, 6 + r() * 7), { look: ROCK[Math.floor(r() * 5)], near: false, pick: r() })
    })
    along(z0, far + 100, 235, 84 + side, (z, r, i) => {
      const w = 80 + r() * 60, x = side * (380 + r() * 200)
      mesa(sc, at(x, y(x, z) - 4, z, r() * 6), { w, h: 95 + r() * 95, seed: Math.abs(i) * 5 + 90 + side, butte: r() < 0.25, detail: 0, bands: ROCK })
    })
    const free = (x, z) => !(side > 0 && Math.abs(x - 88) < 13) && !(side > 0 && x < 75 && z > stop - 35 && z < stop + 135)
    along(z0, far, 46, 88 + side, (z, r) => { const x = side * (33 + r() * 70); if (free(x, z)) rocks(sc, at(x, y(x, z) - 0.4, z, r() * 6, 1.8 + r() * r() * 5), { look: ROCK[Math.floor(r() * 5)], near: z < len + 200 && Math.abs(x) < 60, pick: r() }) })
    along(z0, far, 17, 90 + side, (z, r) => { const x = side * (31 + r() * r() * 80); if (free(x, z)) tuft(sc, at(x, y(x, z) - 0.1, z, r() * 6, 1.6 + r() * 1.5), '#bd9c57', '#98793c', r()) })
    along(z0, far, 38, 92 + side, (z, r) => { const x = side * (33 + r() * 85); if (free(x, z)) shrub(sc, at(x, y(x, z) - 0.2, z, r() * 6, 2.3 + r() * 2.2), ['#9a9e60', '#a9a56c', '#8b9560'][Math.floor(r() * 3)], r(), z < len + 200) })
    along(z0, far, 420, 94 + side, (z, r, i) => { const x = side * (44 + r() * 20); if (free(x, z)) deadwood(sc, at(x, GROUND - 0.2, z, r() * 6), i + 20) })
  }
  K.wires(sc, -32, Array.from({ length: Math.ceil((far - z0) / 80) }, (_, i) => z0 + i * 80), 33)
  // By the road: the motel's sign, a billboard, the old water tower and a shack.
  sc.sheet([[[28, 0.28, stop - 32], [66, 0.28, stop - 32]], [[27, 0.28, stop + 128], [66, 0.28, stop + 128]]], 'Pebble|#b99a72')
  K.motelSign(sc, at(32, GROUND, stop + 121, Math.PI - 0.25))
  for (const [x, z, a] of [[60, 420, Math.PI - 0.5], [60, dress * 0.75, Math.PI - 0.5]]) K.billboard(sc, at(x, GROUND, z, a))
  K.waterTower(sc, at(-88, GROUND, 540)); K.shack(sc, at(-72, GROUND, 300, face(-1) + 0.35))
}

function snow(sc, c) {
  const { z0, z1, len, far } = c, N = noise(51), top = far + 100
  const lake = { x: -101, z: 620, w: 52, d: 190 }, lodgeZ = 850, LIFT = -156
  const inLake = (x, z, k = 1) => ((x - lake.x) / (lake.w * k)) ** 2 + ((z - lake.z) / (lake.d * k)) ** 2
  const y = (x, z) => { const a = Math.abs(x), l = smooth(1.05, 1.7, inLake(x, z)); return GROUND + l * (smooth(30, 60, a) * 1.6 * (1 + N(x / 28, 0, z / 28, 2)) + smooth(120, 330, a) * (12 + 16 * N(x / 120, 3, z / 120, 3)) + smooth(300, 800, a) * 40) }
  const cabins = [[-1, 260], [1, 480], [-1, 1120], [1, 1500]]
  const plot = (x, z, room) => cabins.some(([s, cz]) => s * x > 0 && Math.abs(x) < 82 && Math.abs(z - cz) < 26 + room) || (x > 26 && x < 128 && Math.abs(z - lodgeZ) < 44 + room)
  for (const side of [-1, 1]) {
    land(sc, side, [29, 40, 52, 66, 82, 100, 120, 145, 175, 215, 270, 350, 470, 640, 900, 1300], z0 - 100, top, 32, (x, z) => (plot(x, z, 4) ? GROUND : y(x, z)), SNOW)
    // The ploughed bank along the road: a lumpy ridge of snow, dirtier toward the tarmac.
    const rows = []
    for (let z = Math.floor(z0 / 9) * 9; z < far; z += 9) {
      const h = 1.9 + 1.2 * N(z / 15, side, 0, 2), o = 0.7 * N(z / 19, 5, side, 2)
      const row = [[15.1 + o, 0.03], [16 + o * 0.7, h * 0.62], [17.6, h], [19.5 + o, h * 0.8], [21.4, 0.7]].map(([x, yy]) => [side * x, yy, z]); rows.push(side > 0 ? row : row.reverse())
    }
    const tones = ['Snow|#d9e1e8', 'Snow|#eaf0f4', SNOW, SNOW]
    sc.sheet(rows, (r, i) => tones[side > 0 ? i : 3 - i], 75)
    // The forest: thick and tall further back, a few young ones by the road.
    const room = (x, z) => inLake(x, z, 1.12) > 1 && !plot(x, z, 8) && Math.abs(x - LIFT) > 16
    along(z0, far, 15, 100 + side, (z, r, i) => { const x = side * (40 + r() ** 1.2 * 90); if (room(x, z)) K.pine(sc, at(x, y(x, z), z), i * 3 + side, 17 + r() * 17, { detail: Math.abs(x) < 90 && z < len + 260 ? 1 : 0 }) })
    along(z0, far, 14, 102 + side, (z, r, i) => { const x = side * (125 + r() * 170); if (room(x, z)) K.pine(sc, at(x, y(x, z) - 1, z), i * 3 + 7, 27 + r() * 22, { detail: 0 }) })
    along(z0, far, 40, 104 + side, (z, r, i) => { const x = side * (31 + r() * 9); if (room(x, z)) K.pine(sc, at(x, y(x, z), z), i * 5 + 2, 6 + r() * 6, { detail: z < len + 200 ? 1 : 0 }) })
    along(z0, far, 52, 106 + side, (z, r) => { const x = side * (32 + r() * 60); if (room(x, z)) rocks(sc, at(x, y(x, z) - 0.4, z, r() * 6, 1.8 + r() * 2.6), { look: '#87929a', pick: r(), near: z < len + 200, snow: true }) })
    along(z0, len + 400, 33, 108 + side, (z, r) => { const x = side * (30 + r() * 26); if (room(x, z)) tuft(sc, at(x, y(x, z) - 0.1, z, r() * 6, 1.2 + r()), '#b5a57c', '#96875f', r()) })
  }
  // The frozen lake: blue ice with paler cracks, snow blown round its rim.
  {
    const n = 40, ring = (k, yy) => Array.from({ length: n }, (_, i) => { const a = (i / n) * 6.2832, q = k * (1 + 0.06 * N(Math.cos(a) * 2, 1, Math.sin(a) * 2, 2)); return [lake.x + Math.cos(a) * lake.w * q, yy, lake.z + Math.sin(a) * lake.d * q] })
    sc.loft([ring(1.1, GROUND + 0.1), ring(1.03, 0.9), ring(0.97, 0.2)], [SNOW, SNOW], { crease: 70 })
    sc.loft([ring(0.98, 0.2), ring(0.72, 0.2), ring(0.4, 0.2)], ['Ice|#bfe0ef', 'Ice|#a9d3e8'], { capTop: 'Ice|#99c9e2', crease: 60 })
    const r = rand(8)
    for (let i = 0; i < 9; i++) { let x = lake.x + (r() - 0.5) * 60, z = lake.z + (r() - 0.5) * 230, a = r() * 6; const p = []; for (let k = 0; k < 6; k++) { p.push([[x - Math.sin(a) * 0.14, 0.25, z + Math.cos(a) * 0.14], [x + Math.sin(a) * 0.14, 0.25, z - Math.cos(a) * 0.14]]); x += Math.cos(a) * 6; z += Math.sin(a) * 6; a += (r() - 0.5) * 1.2 } sc.sheet(p, 'Snow|#eaf5fa'); sc.sheet(p.map((q) => [...q].reverse()), 'Snow|#eaf5fa') }
  }
  for (const [s, z] of cabins) K.cabin(sc, at(s * 62, GROUND, z, face(s)))
  K.lodge(sc, at(94, GROUND, lodgeZ, face(1)))
  for (const [i, z] of [120, 395, 705, 960, 1300].entries()) K.snowman(sc, at((i % 2 ? 1 : -1) * 34, GROUND, z, (i % 2 ? -1 : 1) * 1.25 + Math.PI), i % 2 ? 1 : -1)
  // The chairlift's towers under its cables (the web's: 41 up, 7 either side).
  for (const z of c.lift) K.liftTower(sc, at(LIFT, GROUND + 0.4, z), 41.7)
}

function farm(sc, c) {
  const { z0, z1, len, far, dress, season } = c, winter = c.snow, N = noise(61), top = far + 100
  const grass = winter ? 'Snow|#eef2f4' : `Grass|${{ spring: '#86bd55', summer: '#7db04c', fall: '#a5a552' }[season] ?? '#7db04c'}`
  // (Level as far as client/VenueDress's trees and farmsteads stand.)
  const y = (x, z) => GROUND + smooth(720, 1250, Math.abs(x)) * (30 + 20 * N(x / 260, 0, z / 260, 2))
  land(sc, 1, [29, 60, 110, 200, 380, 700, 900, 1250], z0 - 100, top, 100, y, grass)
  land(sc, -1, [29, 34, 119, 200, 380, 700, 900, 1250], z0 - 100, top, 100, y, (i) => (i === 1 && !winter ? 'Ground|#7a5638' : grass))
  const wood = 'Wood|#84644f', clear = (z) => Math.abs(z - (dress * 0.32 - 12)) > 1
  for (const side of [-1, 1]) K.railFence(sc, at(side * 29.5, GROUND, 0), Math.ceil(z0 / 16) * 16, Math.floor(far / 16) * 16, 16, wood, winter)
  K.wires(sc, -33.5, Array.from({ length: Math.ceil((far - z0) / 80) }, (_, i) => z0 + i * 80), 33)
  // Grass along the fences and over the pasture, wild flowers in the warm months.
  const blade = winter ? ['#c2b48c', '#a2946c'] : season === 'fall' ? ['#b5a555', '#8f9443'] : ['#86c257', '#5f9a3e']
  along(z0, Math.min(far, len + 500), 11, 110, (z, r) => tuft(sc, at(31 + r() * r() * 75, GROUND - 0.1, z, r() * 6, 1.4 + r() * 1.3), ...blade, r()))
  along(z0, Math.min(far, len + 500), 14, 111, (z, r) => tuft(sc, at(-(30.6 + r() * 3), GROUND - 0.1, z, r() * 6, 1.4 + r()), ...blade, r()))
  if (season === 'spring' || season === 'summer') along(z0, far, 24, 112, (z, r) => flowers(sc, at(32 + r() * 60, GROUND, z, r() * 6, 1.6 + r() * 0.5), ['#f2c230', '#f6f5f1', '#e8627f', '#a562c0'][Math.floor(r() * 4)], r()))
  along(z0, far, 90, 113, (z, r) => rocks(sc, at(33 + r() * 70, GROUND - 0.4, z, r() * 6, 1.8 + r() * 1.8), { pick: r(), near: false, snow: winter }))
  if (clear(0)) {
    const M = at(33.5, GROUND, dress * 0.32 - 12, face(1)), b = 'Metal|#4d6672'
    sc.box(wood, M, 0.7, 7.6, 0.7); sc.box(wood, M, 0.5, 0.5, 3.4, { y: 6.2, z: 0.6, under: true })
    K.extrude(sc, M, [[-1.1, 7.6], [1.1, 7.6], [1.1, 9], [0.7, 9.8], [0, 10.1], [-0.7, 9.8], [-1.1, 9]], -1.4, 2.2, [b, b, b, b, b, b, b], b, 60); sc.box(SP + '#e0453a', M, 0.14, 1.8, 0.5, { x: 1.2, y: 8.2, z: -0.4 }); sc.box(SP + '#e0453a', M, 0.14, 0.7, 1.2, { x: 1.2, y: 9.8, z: -0.1, under: true })
  }
  K.farmhouse(sc, at(62, GROUND, dress * 0.32 + 6, face(1)), winter)
  K.barn(sc, at(118, GROUND, dress * 0.32 + 58, face(1) + 0.3, 0.6), winter)
  K.barn(sc, at(86, GROUND, dress * 0.62, face(1)), winter)
}

function docks(sc, c) {
  const { z0, z1, len, far, dress, sheds } = c, N = noise(71), top = far + 100, quay = 'Concrete|#a4acb1'
  land(sc, 1, [26.1, 60, 120, 260, 600, 1200], z0 - 100, top, 100, () => GROUND, quay)
  land(sc, -1, [26.1, 34, 54.6], z0 - 100, top, 100, () => GROUND, quay)
  // The quay's edge: a stone coping over a wall with tyres hung down it, a yellow line, bollards.
  {
    const prof = [[54.4, GROUND], [54.4, 1.5], [54.8, 1.9], [58.2, 1.9], [58.6, 1.5], [58.6, -3]]
    land(sc, -1, prof.map((p) => p[0]).map((x, i) => x + i * 1e-4), z0 - 100, top, 50, (x) => prof[Math.round((-x * 1e4) % 100)]?.[1] ?? prof.reduce((a, p) => (Math.abs(p[0] + x) < Math.abs(a[0] + x) ? p : a))[1], 'Concrete|#c9cfd2', 30)
    sc.sheet(Array.from({ length: Math.ceil((top - z0 + 100) / 100) + 1 }, (_, i) => Math.min(top, z0 - 100 + i * 100)).map((z) => [[-51.6, GROUND + 0.09, z], [-50.7, GROUND + 0.09, z]]), SP + '#e8b52a')
  }
  even(z0, far, 40, (z) => {
    const i = 'Metal|#2f373d'
    sc.lathe([[1.6, 1.8, i], [1.15, 2.2, i], [1.05, 4, i], [1.85, 4.3, i], [1.8, 5, i], [1.2, 5.4, i]], 9, at(-56.4, 0, z), { cap: i })
    for (const o of [13, 26]) sc.lathe([[2.1, 0, SP + '#26282b'], [2.1, 1.1, SP + '#26282b'], [1.1, 1.4, SP + '#26282b']], 9, (p) => [-58.5 - p[1], -0.6 + p[0], z + o + p[2]], { cap: SP + '#111214' })
  })
  // The harbour's water.
  const tone = ['#4f9fb4', '#4593ac', '#3c88a4', '#357d9b'], cols = [58.4, 70, 90, 120, 160, 210, 280, 380, 520, 750, 1200], rows = []
  for (let z = Math.floor((z0 - 100) / 30) * 30; z < top; z += 30) rows.push(cols.map((x, i) => [-(x + (i ? x * 0.05 * N(z / 60, i * 3, 1, 2) : 0)), 0.6 - (i ? 0 : 0.25) + 0.35 * N(x / 30, 2, z / 40, 2), z]).reverse())
  sc.sheet(rows, (r, i) => `Glass|${tone[Math.min(3, Math.floor((cols.length - 2 - i) / 2.4))]}`, 80)
  { const f = []; for (let z = z0; z < far; z += 8) f.push([[-(60.4 + 1.1 * N(z / 12, 1, 5, 2)), 1, z], [-58.6, 0.95, z]]); sc.sheet(f, 'SmoothPlastic|#eef7fa|0.4') }
  // Containers in the yard, up to three high; gaps to see the sheds through.
  even(z0 + 10, far, 31, (z, i) => {
    for (let col = 0; col < 2; col++) {
      const r = rand(Math.abs(i) * 53 + col * 7 + 3); r(); r()
      const n = i % 6 === 5 ? 0 : [1, 2, 3, 2, 1, 3][Math.floor(r() * 6)] - (col === 0 && r() < 0.4 ? 1 : 0)
      for (let k = 0; k < n; k++) container(sc, at(41 + col * 14.5 + (r() - 0.5) * 0.7, GROUND + k * 12.05, z + (r() - 0.5) * 0.8, r() < 0.5 ? 0 : Math.PI), BOXES[Math.floor(r() * BOXES.length)], r)
    }
  })
  for (const [i, q] of sheds.entries()) if (q.z < far) K.shed(sc, at(q.x, GROUND, q.z, face(1)), q.size[2], q.size[0], q.size[1] + 0.5, ['#8fa0a9', '#a3a79c', '#7f95a3'][i % 3])
  // Cranes over the ships, small craft, the lighthouse at the harbour's mouth.
  for (const k of [150, dress * 0.3 + 10, dress * 0.62, dress * 0.75]) if (k < far) crane(sc, at(-42, 0, k, -Math.PI / 2, 0.62), '#f0ae22')
  for (const k of [0.3, 0.75]) K.shipHull(sc, at(-121, 0, dress * k), k < 0.5 ? '#b8322b' : '#2a5d92')
  for (const [x, z, a, t] of [[-86, 90, 0.2, '#c4352e'], [-80, 330, -0.15, '#2c62a0'], [-190, 520, 1.2, '#e0a52a'], [-84, 1010, 0.1, '#2f7a4d'], [-240, 1250, 2, '#c4352e']]) boat(sc, at(x, 0.6, z, a, 1.1), t)
  lighthouse(sc, at(-230, 1, 1180, 1.4, 0.9))
  // Freight waiting on the quay.
  const free = (z, k) => ![226, 806].some((q) => Math.abs(q - z) < 17) && ![150, dress * 0.3 + 10, dress * 0.62, dress * 0.75].some((q) => Math.abs(q - z) < 14 + k)
  along(z0, len + 500, 21, 120, (z, r) => {
    if (!free(z, 0)) return
    const x = -(33 + r() * 11), u = r(), a = r() * 6
    if (u < 0.4) for (let i = 0; i < 1 + Math.floor(r() * 3); i++) K.drum(sc, at(x + (i % 2) * 3.5, GROUND, z + i * 3.1, a), ['#c4352e', '#2c62a0', '#2f7a4d', '#e8ab22'][Math.floor(r() * 4)])
    else if (u < 0.72) { K.crate(sc, at(x, GROUND, z, a), '#b08a60'); if (r() < 0.6) K.crate(sc, at(x + 0.3, GROUND, z + 5, a + 0.2), '#a37d58'); if (r() < 0.45) K.crate(sc, at(x, GROUND + 4.3, z + 0.5, a + 0.4), '#bd9870', 3.6) }
    else K.pallet(sc, at(x, GROUND, z, a), '#b8976c', Math.floor(r() * 3))
  })
  for (const [z, a] of [[235, 2.6], [800, 0.5]]) K.forklift(sc, at(-36, GROUND, z, a))
}

const VENUES = { main, beach, desert, snow, farm, docks }
export function dressStrip(data, model, season) {
  const id = model.id.split(':')[1], sc = new Scene(CUT), winter = season === 'winter'
  const web = read(data, model), out = new Set(), drop = (q) => out.add(q.p)
  const road = web.find((q) => q.kind === 'Plane' && Math.abs(q.size[0] - 32) < 0.1 && q.size[1] > 1000)
  if (!road || !VENUES[id]) return null
  const z0 = road.z - road.size[1] / 2, z1 = road.z + road.size[1] / 2, dress = road.size[1] - 700, len = dress - DRESS
  // Nothing past this is ever seen: the haze closes 1,400 studs ahead.
  const far = Math.min(z1, len + 1500)
  const c = { z0, z1, len, dress, far, season, snow: winter, web, drop }
  // The street, the ground and the sea.
  web.filter((q) => q === road || (q.kind === 'Plane' && q.size[0] > 60 && q.size[1] > 2000) || (q.kind === 'Box' && q.size[2] > 2500)).forEach(drop)
  furniture(sc, id, web, drop, far)
  // What a venue's own scenery was: all of it past the walks but the buildings named here.
  const lots = { main: [], beach: [0.2, 0.5, 0.78].map((k) => [36, 75, dress * k - 19, dress * k + 19]), desert: [[28, 75, dress * 0.3 - 27, dress * 0.3 + 118]], snow: [], farm: [[70, 140, dress * 0.86 - 40, dress * 0.86 + 40], [-120, -31, -1e4, 1e4]], docks: [] }[id]
  const scatter = (q) => /Dodeca|Icosa/.test(q.kind) || (q.kind === 'Cone' && data.geos[q.p.g].params.radialSegments === 3) || q.c === '#eeeeee' || like(q, 'Box', 0.7, 6, 0.7)
  for (const q of web) {
    if (id === 'snow' && q.kind === 'Sphere' && q.size[0] < 10) { drop(q); continue }
    if (Math.abs(q.x) < 26.6 || q.tex === 'towerTex') continue
    const kept = lots.some(([a, b, y0, y1]) => q.x > a && q.x < b && q.z > y0 && q.z < y1) && !(id === 'farm' ? like(q, 'Box', 0.7, 6, 0.7) || (q.x > 0 && q.kind === 'Cone' && q.size[0] < 2.2) : scatter(q))
    if (!kept) drop(q)
  }
  if (id === 'farm') web.filter((q) => (q.kind === 'Cylinder' && Math.abs(q.size[1] - 32) < 0.2) || like(q, 'Box', 9, 0.7, 0.7)).forEach(drop)
  if (id === 'beach') { c.shops = [0.2, 0.5, 0.78].map((k) => dress * k); web.filter((q) => q.kind === 'Sphere' && Math.abs(q.size[0] - 2.4) < 0.05 && q.x < -26).forEach((q) => out.delete(q.p)) }
  if (id === 'docks') {
    // (The sheds' boxes give way; their signs and shutters stay.)
    c.sheds = web.filter((q) => q.kind === 'Box' && Math.abs(q.size[0] - 60) < 0.5 && q.size[1] > 20)
    web.filter((q) => q.x > 60 && (q.kind === 'Plane') && q.z < far).forEach((q) => out.delete(q.p))
    web.filter((q) => like(q, 'Box', 30, 20, 30) || like(q, 'Box', 28, 10, 24)).forEach((q) => out.delete(q.p))
  }
  if (id === 'snow') {
    // (The chairs and their cables stay as the web hangs them; the towers under them are ours.)
    c.lift = web.filter((q) => q.kind === 'Box' && like(q, 'Box', 1.8, 42, 1.8)).map((q) => q.z).filter((z) => z < far)
    web.filter((q) => Math.abs(q.x + 156) < 12 && q.y > 30 && q.kind === 'Box' && (q.size[2] > 2500 || q.size[0] < 6) && !like(q, 'Box', 1.8, 42, 1.8)).forEach((q) => out.delete(q.p))
  }
  // Main Street's manhole covers: the web's are a drawn picture on a disc, ours are cast iron.
  for (const q of web.filter((o) => o.tex === 'manholeTex')) { drop(q); K.manhole(sc, at(q.x, 0, q.z)) }
  street(sc, id, web, z0, z1, len, winter)
  VENUES[id](sc, c)
  model.pieces = model.pieces.filter((p) => !out.has(p))
  // The web's paint on the road (dashes, start line, chequers): build.mjs spreads its layers four times
  // over (RACE_LAYERS) to stop them flickering, and over our road, flat at 0, they hung up to 0.8 studs
  // in the air with shadows under them. Down on it, still in their order.
  const flat = new Map(web.filter((q) => ['Plane', 'Circle'].includes(q.kind) && Math.abs(q.x) < ROAD && q.y > 0.05 && q.y < 0.6).map((q) => [q.p, q.y < 0.15 ? 0.055 : 0.075]))
  model.pieces = model.pieces.map((p) => (flat.has(p) ? { ...p, m: p.m.map((v, i) => (i === 13 ? flat.get(p) / S : v)) } : p))
  return sc
}

// The land on the horizon. It rides with the camera, looking down +z; it stops short of the
// street's own line so the road runs off into the haze between the hills.
export function farScene(id, season) {
  const sc = new Scene(CUT), winter = season === 'winter'
  const gap = (w) => (a) => { const d = Math.abs(Math.atan2(Math.cos(a), Math.sin(a))); return smooth(w, w + 0.42, d) }
  // Nothing on the sea's side: the hills run down to the shore behind the start as they do ahead.
  const inland = (a) => smooth(-0.5, 0.1, Math.cos(a)) * gap(0.07)(a) * (1 - smooth(2.2, 3, Math.atan2(Math.cos(a), Math.sin(a))))
  const bay = (a) => { const d = Math.atan2(Math.cos(a), Math.sin(a)); return d < -0.02 ? smooth(-0.75, -0.3, d) * smooth(-0.02, -0.12, d) * 0.55 : inland(a) }
  const green = winter ? ['#d9e3e8', '#e3ebef', '#edf2f5'] : ['#7fae5a', '#72a34f', '#679846']
  // Low ground (and sea, on its side) from past the street's own out to the hills, so no sky shows
  // between where that ends and their foot.
  const soil = winter && !['beach', 'desert', 'docks'].includes(id) ? SNOW : { desert: 'Sand|#d9a469', beach: 'Sand|#e9d3a0', snow: SNOW, docks: 'Grass|#86a873' }[id] ?? `Grass|${season === 'fall' ? '#a5a552' : green[0]}`
  const sea = { beach: 'SmoothPlastic|#2f93b4', docks: 'SmoothPlastic|#357d9b' }[id]
  const round = Array.from({ length: 49 }, (_, i) => (i / 48) * Math.PI * 2)
  sc.sheet(round.map((a) => [150, 420, 760, 1240].map((r) => [Math.cos(a) * r, -5, Math.sin(a) * r])), (i) => (sea && Math.cos(round[i] + 0.06) < 0 ? sea : soil), 30)
  if (id === 'desert') {
    ridge(sc, { r: 820, deep: 200, lo: 60, hi: 190, seed: 17, foot: '#c98a5c', bands: ROCK, flat: true, haze: 0.05, tall: gap(0.09) })
    ridge(sc, { r: 1060, deep: 200, lo: 190, hi: 380, seed: 19, foot: '#bf8f78', bands: ['#b27c66', '#a87468', '#ba8a74'], flat: true, haze: 0.2, tall: gap(0.05) })
  } else if (id === 'snow') {
    ridge(sc, { r: 640, deep: 240, lo: 70, hi: 220, seed: 23, foot: '#dfe8ee', bands: ['#dfe8ee', '#c9d5dd', '#e8eff3'], snow: 60, haze: 0.05, mat: 'Snow', tall: gap(0.1), sink: 20 })
    ridge(sc, { r: 900, deep: 300, lo: 240, hi: 540, seed: 29, foot: '#7a8b9d', bands: ['#7a8b9e', '#8796a7'], n: 210, cols: 15, snow: 210, haze: 0.08, mat: 'Rock', tall: gap(0.06) })
  } else if (id === 'farm') {
    ridge(sc, { r: 860, deep: 240, lo: 24, hi: 110, seed: 31, foot: green[0], bands: green, haze: 0.08, mat: winter ? 'Snow' : 'Grass', tall: gap(0.08) })
    ridge(sc, { r: 1090, deep: 220, lo: 110, hi: 230, seed: 37, foot: green[1], bands: winter ? ['#cfdbe2', '#dae4ea'] : ['#6b9a58', '#628f58'], haze: 0.25, mat: winter ? 'Snow' : 'Grass', tall: gap(0.05) })
  } else if (id === 'beach') {
    ridge(sc, { r: 900, deep: 260, lo: 60, hi: 200, seed: 43, foot: '#a9b46c', bands: ['#7fa454', '#719a4e', '#668f49'], haze: 0.08, mat: 'Grass', tall: bay })
    lighthouse(sc, at(-900, -2, 700, 1.9, 1.25))
  } else if (id === 'docks') {
    ridge(sc, { r: 900, deep: 260, lo: 70, hi: 230, seed: 47, foot: '#7f9d72', bands: ['#6f9262', '#66895c', '#5e8157'], haze: 0.2, mat: 'Grass', tall: bay })
  } else if (id === 'main') ridge(sc, { r: 980, deep: 260, lo: 60, hi: 170, seed: 53, foot: green[0], bands: green, haze: 0.1, mat: winter ? 'Snow' : 'Grass', tall: gap(0.05) })
  return sc
}
export function dressFar(data, model, season) {
  const id = model.id.split(':')[1], sc = farScene(id, season)
  const web = read(data, model)
  if (id === 'main') web.filter((q) => q.tex === 'towerTex').forEach((q, i) => towers(sc, q, i + 60, season === 'winter', true))
  else {
    // The web's far mesas, peaks and hills give way, and its gulls (two flat boards) to gulls.
    for (const [i, q] of web.filter((q) => like(q, 'Box', 3, 0.15, 0.8)).entries()) if (i % 2) K.gull(sc, at(q.x, q.y, q.z, i * 1.9, 1.5), i)
    model.pieces = []
  }
  return sc
}
