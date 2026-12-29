// Scrapyard Bowl's demolition derby cars (client/DerbyCars), drawn in the panels the derby bends,
// springs open and knocks off: four kinds of old banger, each with real wheel arches, a rounded
// skin, a roll cage and a driver. All of them made up. Each faces +z, x across (+x the driver's
// side), its wheels on the ground. A group is one panel, moved on its own; `derbyparts` holds what
// every kind shares (its wheels stand at the origin: client/DerbyCars puts one at each corner).
//
// A panel's colour here only tells its role: client/DerbyCars paints it.

import { T, ball, both, group, look, put, rod, round, tube } from './kit.mjs'

export const HL = 13.6, HW = 6.1, BELT = 5.6, SILL = 1.9
export const WHEEL = { z: 8.6, x: 4.95, d: 4.2, w: 1.7 }
const AR = 2.42 // the wheel openings' radius
const WY = WHEEL.d / 2

// hood: where it meets the windscreen; back: the cabin's back; roof: its height; roofBack: where the
// roof ends; doors: each from its back edge to its front one.
export const KIND = {
  sedan: { hood: 4.5, back: -5.6, roof: 9.3, roofBack: -3.4, doors: [[-0.5, 5.4], [-5.6, -0.5]], rear: 'trunk' },
  wagon: { hood: 5.0, back: -12.6, roof: 9.5, roofBack: -11.9, doors: [[0, 5.9], [-5.2, 0]], rear: 'wagon' },
  pickup: { hood: 5.0, back: -1.6, roof: 9.6, roofBack: -1.7, doors: [[-1.4, 5.9]], rear: 'bed' },
  hatch: { hood: 6.0, back: -12.4, roof: 9.1, roofBack: -8.6, doors: [[-0.6, 6.9]], rear: 'hatch' },
}
const RAKE = 2.6 // how far the windscreen leans back

const PAINT = look('#c62828'), PRIMER = look('#8d8f8c'), DARK = look('#17191e'), INSIDE = look('#23262b')
const STEEL = look('#8a93a0', 'Metal'), CHROME = look('#d7dde3', 'Metal'), LAMP = look('#fff6d8'), TAIL = look('#e53935')
const CAGE = look('#e8e8e8'), SUIT = look('#263238'), WHITE = look('#ffffff'), TRIM = look('#9c2020')

// How far in from HW the skin is at a height and a place along the car: tucked under at the sill, a
// crease along the doors, the shoulder rolling in to the windows, the ends drawn in a little.
export function inset(y, z) {
  const t = (y - SILL) / (BELT - SILL)
  const low = t < 0.36 ? 0.5 * ((0.36 - t) / 0.36) ** 1.7 : 0
  const up = t > CREASE ? 0.1 * Math.min(1, (t - CREASE) / 0.03) + 0.4 * ((t - CREASE) / (1 - CREASE)) ** 2.2 : 0
  const plan = Math.abs(z) > 9.2 ? 0.35 * ((Math.abs(z) - 9.2) / 4.4) ** 2 : 0
  return low + up + plan
}
const CREASE = 0.62
const HEIGHTS = [0, 0.07, 0.14, 0.24, 0.36, 0.5, CREASE, CREASE + 0.03, 0.74, 0.83, 0.9, 0.955, 1].map((t) => SILL + t * (BELT - SILL))

// A surface through rows of points (each row as long as the next), and the same moved `back`, joined
// round their edges: a sheet of metal with a thickness. Rows in `sharp` keep a hard edge.
function sheet(rows, back, l, g, sharp = []) {
  const quad = (out, a, b, c, d) => out.push(...a, ...b, ...c, ...b, ...d, ...c)
  const faces = (r) => {
    const parts = []
    let at = 0
    for (const s of [...sharp, r.length - 1]) { parts.push(r.slice(at, s + 1)); at = s }
    for (const p of parts) if (p.length > 1) {
      const n = p[0].length, geo = new T.BufferGeometry(), idx = []
      geo.setAttribute('position', new T.Float32BufferAttribute(p.flat(2), 3))
      for (let j = 0; j + 1 < p.length; j++) for (let i = 0; i + 1 < n; i++) {
        const a = j * n + i
        const flat = (x, y, z) => { const q = [x, y, z].map((v) => new T.Vector3().fromBufferAttribute(geo.attributes.position, v)); return q[1].clone().sub(q[0]).cross(q[2].clone().sub(q[0])).lengthSq() < 1e-10 }
        if (!flat(a, a + n, a + 1)) idx.push(a, a + n, a + 1)
        if (!flat(a + 1, a + n, a + n + 1)) idx.push(a + 1, a + n, a + n + 1)
      }
      geo.setIndex(idx)
      geo.computeVertexNormals()
      put(geo, l, 0, 0, 0, g)
    }
  }
  const inner = rows.map((r) => r.map(back))
  faces(rows)
  faces(inner.map((r) => [...r].reverse()))
  const rim = [], n = rows[0].length, m = rows.length
  for (let i = 0; i + 1 < n; i++) {
    quad(rim, rows[0][i], rows[0][i + 1], inner[0][i], inner[0][i + 1])
    quad(rim, rows[m - 1][i + 1], rows[m - 1][i], inner[m - 1][i + 1], inner[m - 1][i])
  }
  for (let j = 0; j + 1 < m; j++) {
    quad(rim, rows[j + 1][0], rows[j][0], inner[j + 1][0], inner[j][0])
    quad(rim, rows[j][n - 1], rows[j + 1][n - 1], inner[j][n - 1], inner[j + 1][n - 1])
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(rim, 3))
  geo.computeVertexNormals()
  put(geo, l, 0, 0, 0, g)
}

// A solid with eight given corners: a bottom ring of four and the ring over it, the same way round.
function solid(lo, hi, l, g) {
  const pos = []
  const face = (a, b, c, d) => pos.push(...a, ...b, ...c, ...a, ...c, ...d)
  const mid = [...lo, ...hi].reduce((s, p) => s.map((v, i) => v + p[i] / 8), [0, 0, 0])
  const out = (a, b, c, d) => {
    const u = b.map((v, i) => v - a[i]), w = c.map((v, i) => v - a[i])
    const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
    const f = [0, 1, 2].map((i) => (a[i] + b[i] + c[i] + d[i]) / 4 - mid[i])
    if (n[0] * f[0] + n[1] * f[1] + n[2] * f[2] > 0) face(a, b, c, d); else face(d, c, b, a)
  }
  out(...lo)
  out(...hi)
  for (let i = 0; i < 4; i++) out(lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i])
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  geo.computeVertexNormals()
  put(geo, l, 0, 0, 0, g)
}
const slab = (x0, x1, y0, y1, z0, z1, l, g) => solid([[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]], [[x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]], l, g)

// Places along a panel: closer together round a wheel opening.
function stations(z0, z1, wz) {
  const list = new Set([z0, z1])
  const n = Math.max(1, Math.round((z1 - z0) / 0.95))
  for (let i = 1; i < n; i++) { const z = z0 + ((z1 - z0) * i) / n; if (wz === null || Math.abs(z - wz) > AR + 0.35) list.add(z) }
  if (wz !== null) {
    for (let k = 0; k <= 22; k++) list.add(wz + AR * Math.cos((Math.PI * k) / 22))
    for (const s of [-1, 1]) for (const d of [0.001, 0.14, 0.34]) list.add(wz + s * (AR + d))
  }
  return [...list].filter((z) => z >= z0 - 1e-6 && z <= z1 + 1e-6).sort((a, b) => a - b)
}
// The opening's edge over a place along the car (or the sill, away from it).
const edge = (z, wz) => (wz !== null && Math.abs(z - wz) <= AR + 1e-6 ? Math.max(SILL, WY + Math.sqrt(Math.max(0, AR * AR - (z - wz) ** 2))) : SILL)

// One side panel, from z0 to z1; wz: the wheel whose opening is cut in it, its lip turned out.
function side(sd, z0, z1, wz, g) {
  const zs = stations(z0, z1, wz)
  const rows = HEIGHTS.map((h) => zs.map((z) => {
    const y = Math.max(h, edge(z, wz))
    const d = wz === null ? 9 : Math.max(0, Math.hypot(z - wz, y - WY) - AR)
    return [sd * (HW - inset(y, z) + 0.13 * Math.exp(-((d / 0.24) ** 2)) - 0.13), y, z]
  }))
  sheet(sd > 0 ? rows : rows.map((r) => [...r].reverse()), ([x, y, z]) => [x - sd * 0.32, y, z], PAINT, g, [6])
}

// A lid (hood, trunk, roof): a sheet over x -w to w (and w1 at its front), z0 to z1, its height at
// each place from `h`, its edges rolled down.
function lid(w0, w1, z0, z1, h, l, g, { roll = 0.28, nz = 8, ends = [1, 1] } = {}) {
  const us = [-1, -0.985, -0.95, -0.88, -0.6, -0.5, -0.42, -0.3, 0, 0.3, 0.42, 0.5, 0.6, 0.88, 0.95, 0.985, 1]
  const vs = [0, 0.02, 0.06, ...Array.from({ length: nz - 1 }, (_, i) => 0.06 + (0.88 * (i + 1)) / nz), 0.94, 0.98, 1]
  const fall = (d) => (d >= 0.12 ? 0 : (1 - Math.sqrt(Math.max(0, 1 - (1 - d / 0.12) ** 2))) * roll)
  const rows = vs.map((v) => us.map((u) => {
    const w = w0 + (w1 - w0) * v, z = z0 + (z1 - z0) * v
    const dz = Math.min(ends[0] ? v * 6 : 9, ends[1] ? (1 - v) * 6 : 9)
    const x = Math.sign(u) * Math.min(Math.abs(u) * w, corner(z) * Math.min(1, Math.abs(u) / 0.985 + 0.0))
    return [x, h(u * w, z, v) - Math.max(fall(1 - Math.abs(u)), fall(dz * 0.3)), z]
  }))
  sheet(rows, ([x, y, z]) => [x * 0.985, y - 0.2, z], l, g)
}
// How wide a lid may be near the ends, inside the nose's and tail's round corners.
const corner = (z) => { const d = Math.abs(z) - (HL - 1.09); return d <= 0 ? 9 : 4.72 + Math.sqrt(Math.max(0, 0.9 - d * d)) - 0.52 }
const dome = (x) => { const t = Math.min(1, Math.max(0, (2.9 - Math.abs(x)) / 0.55)); return 0.17 * t * t * (3 - 2 * t) }

// The nose (dir 1) or tail (dir -1): one skin wrapped round the corners from side to side.
function end(dir, g) {
  const path = []
  const zc = HL - 1.05, x0 = HW - 0.35 * ((zc - 9.2) / 4.4) ** 2
  path.push([x0, zc, 1, 0])
  const r = 0.95, cx = x0 - 0.06 - r, cz = HL - 0.14 - r
  for (let k = 0; k <= 7; k++) { const a = (k / 7) * (Math.PI / 2); path.push([cx + r * Math.cos(a), Math.max(zc + 0.02, cz + r * Math.sin(a)), Math.cos(a), Math.sin(a)]) }
  for (const x of [3.4, 1.7, 0]) path.push([x, HL - 0.14 * (x / cx) ** 2, 0, 1])
  const all = [...path, ...path.slice(0, -1).reverse().map(([x, z, a, b]) => [-x, z, -a, b])]
  const hs = [0.12, 0.2, 0.3, 0.42, CREASE, CREASE + 0.03, 0.78, 0.88, 0.95, 1].map((t) => SILL + t * (BELT - SILL))
  const rows = hs.map((y) => all.map(([x, z, a, b]) => { const d = inset(y, 0); return [x - a * d, y, dir * (z - b * d)] }))
  sheet(dir > 0 ? rows.map((r2) => [...r2].reverse()).map((r2) => r2.reverse()) : rows.map((r2) => [...r2].reverse()), ([x, y, z]) => [x * 0.95, y, z - dir * 0.3], PAINT, g, [4])
}

// A rod between two points.
const bar = (a, b, r, l, g, n = 8) => {
  const p = new T.Vector3(...a), q = new T.Vector3(...b)
  const m = put(rod(r, p.distanceTo(q), n), l, ...p.clone().add(q).multiplyScalar(0.5).toArray(), g)
  m.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), q.clone().sub(p).normalize())
  return m
}

function kind(name) {
  const K = KIND[name]
  return () => {
    const root = group(null)
    const G = (n) => group(root, n)
    const rf0 = K.hood - RAKE, rf1 = K.roofBack
    const last = K.doors[K.doors.length - 1]
    const bed = K.rear === 'bed'
    for (const sd of [1, -1]) {
      const s = sd > 0 ? 'L' : 'R'
      side(sd, K.doors[0][1] + 0.05, HL - 1.1, WHEEL.z, G(`Fender${s}`))
      K.doors.forEach((d, i) => side(sd, d[0] + 0.05, d[1] - 0.05, null, G(`Door${i + 1}${s}`)))
      side(sd, -HL + 1.1, last[0] - 0.05, -WHEEL.z, G(`Quarter${s}`))
      // What shows down the gaps between them.
      const seams = G(`Seams${s}`)
      for (const z of [...new Set([K.doors[0][1], ...K.doors.map((d) => d[0])])]) {
        sheet(HEIGHTS.slice(0, -1).map((y) => (sd > 0 ? [-0.2, 0.2] : [0.2, -0.2]).map((o) => [sd * (HW - inset(y, z) - 0.24), y, z + o])), ([x, y, z2]) => [x - sd * 0.05, y, z2], DARK, seams)
      }
      // The sill between the wheels, and each door's handle.
      put(round(0.5, 0.42, 2 * (WHEEL.z - AR) - 0.3, 0.14), DARK, sd * (HW - 0.55), SILL + 0.02, 0, G(`Sill${s}`))
      K.doors.forEach((d, i) => {
        const h = G(`Handle${i + 1}${s}`)
        const y = BELT - 0.98, x = HW - inset(y, 0)
        put(round(0.1, 0.36, 1.1, 0.05), CHROME, sd * (x + 0.02), y, d[0] + 1.2, h)
        put(round(0.12, 0.14, 0.86, 0.05), CHROME, sd * (x + 0.14), y + 0.03, d[0] + 1.2, h)
        for (const o of [-0.34, 0.34]) put(round(0.16, 0.12, 0.12, 0.04), CHROME, sd * (x + 0.08), y + 0.03, d[0] + 1.2 + o, h)
      })
    }

    // The hood in two halves (they tent up when the front folds).
    const hm = (K.hood + HL - 0.55) / 2
    const top = (x, z) => BELT + 0.16 - 0.1 * (x / 5.7) ** 2 + dome(x) * Math.min(1, Math.max(0, (HL - 0.9 - z) / 2.2))
    lid(5.56, 5.52, K.hood - 0.1, hm - 0.03, (x, z) => top(x, z), PAINT, G('HoodA'), { nz: 4, roll: 0.24, ends: [1, 0] })
    lid(5.52, 5.3, hm + 0.03, HL - 0.5, (x, z, v) => top(x, z) - 0.12 * v * v, PAINT, G('HoodB'), { nz: 5, roll: 0.24, ends: [0, 1] })

    // The cabin's posts and roof, one piece.
    const roof = G('Roof'), R = K.roof
    const foot = 5.42, head = 4.85
    const post = (sd, b0, b1, t0, t1, w = 0.36) => solid(
      [[sd * foot, BELT - 0.12, b0], [sd * foot, BELT - 0.12, b1], [sd * (foot - w), BELT - 0.12, b1], [sd * (foot - w), BELT - 0.12, b0]],
      [[sd * head, R - 0.1, t0], [sd * head, R - 0.1, t1], [sd * (head - w), R - 0.1, t1], [sd * (head - w), R - 0.1, t0]], PAINT, roof)
    lid(4.95, 4.85, rf1 - 0.25, rf0 + 0.25, (x) => R + 0.26 - 0.2 * (x / 5) ** 2, PAINT, roof, { nz: 5, roll: 0.3 })
    for (const sd of [1, -1]) {
      slab(sd > 0 ? head - 0.4 : -head, sd > 0 ? head : -head + 0.4, R - 0.32, R, rf1, rf0, PAINT, roof)
      post(sd, K.hood - 0.75, K.hood - 0.1, rf0 - 0.55, rf0 + 0.05)
      const b = K.doors[0][0]
      if (!bed) post(sd, b - 0.32, b + 0.32, b - 0.3, b + 0.3)
      if (K.rear === 'trunk') post(sd, K.back + 0.1, K.back + 2.0, rf1 - 0.05, rf1 + 1.0)
      if (K.rear === 'wagon') { post(sd, last[0] - 0.32, last[0] + 0.32, last[0] - 0.3, last[0] + 0.3); post(sd, K.back - 0.05, K.back + 0.9, rf1 - 0.05, rf1 + 0.8) }
      if (K.rear === 'hatch') post(sd, -9.4, -7.4, rf1 - 0.05, rf1 + 1.2)
      if (bed) post(sd, K.back - 0.05, K.back + 0.75, rf1, rf1 + 0.75)
    }
    slab(-head + 0.2, head - 0.2, R - 0.3, R, rf0 - 0.35, rf0 + 0.02, PAINT, roof)
    slab(-head + 0.2, head - 0.2, R - 0.3, R, rf1, rf1 + 0.35, PAINT, roof)

    // Inside: a floor level with the doors, the dash, a bucket seat, the steering wheel.
    const dz = K.doors[0][0] + 2.0
    const inside = G('Cabin')
    const deck = K.rear === 'hatch' || K.rear === 'wagon' ? -HL + 1.2 : K.back
    slab(-5.4, 5.4, BELT - 0.55, BELT - 0.2, deck, K.hood + 0.3, INSIDE, inside)
    put(round(9.8, 0.9, 1.5, 0.25), INSIDE, 0, BELT + 0.15, K.hood - 0.9, inside)
    put(round(2.5, 0.5, 0.9, 0.2), INSIDE, 2.2, BELT + 0.66, K.hood - 1.15, inside)
    put(round(2.7, 3.3, 0.55, 0.24), INSIDE, 2.2, BELT + 1.25, dz - 1.25, inside, -0.14)
    put(round(1.5, 0.95, 0.5, 0.2), INSIDE, 2.2, BELT + 2.95, dz - 1.5, inside, -0.14)
    const sw = [2.2, BELT + 0.95, Math.min(K.hood - 1.5, dz + 2.0)]
    put(new T.TorusGeometry(0.78, 0.1, 7, 22), INSIDE, ...sw, inside, 0.45)
    for (const a of [0.5, 2.6, 4.7]) bar(sw, [sw[0] + 0.76 * Math.cos(a), sw[1] + 0.76 * Math.sin(a) * 0.9, sw[2] + 0.76 * Math.sin(a) * 0.43], 0.07, INSIDE, inside, 6)
    bar(sw, [2.2, BELT + 0.3, sw[2] + 0.9], 0.12, INSIDE, inside)

    // The roll cage.
    const cage = G('Cage'), c = 0.15
    const hoop = (z, zt = z) => {
      put(tube([[4.75, BELT - 0.2, z], [4.72, BELT + 0.6, z], [4.35, R - 0.75, zt], [3.9, R - 0.38, zt], [0, R - 0.33, zt], [-3.9, R - 0.38, zt], [-4.35, R - 0.75, zt], [-4.72, BELT + 0.6, z], [-4.75, BELT - 0.2, z]], c, 40, 8), CAGE, 0, 0, 0, cage)
    }
    const b0 = K.doors[0][0] + 0.25
    hoop(b0)
    hoop(K.hood - 1.5, rf0 - 0.45)
    if (K.rear === 'wagon' || K.rear === 'hatch') hoop(K.rear === 'wagon' ? -9.4 : -7.6)
    for (const sd of [1, -1]) {
      bar([sd * 4.2, R - 0.55, b0], [sd * 4.2, R - 0.55, rf0 - 0.45], c, CAGE, cage)
      bar([sd * 4.75, BELT + 1.0, b0], [sd * 4.75, BELT + 0.8, K.hood - 1.5], c, CAGE, cage)
      if (!bed) bar([sd * 4.1, R - 0.5, b0], [sd * 4.4, BELT, Math.max(b0 - 4.4, K.back + 0.6)], c, CAGE, cage)
    }
    bar([4.6, BELT, b0 - 0.05], [-4.1, R - 0.5, b0 - 0.05], c, CAGE, cage)
    // Bars over the windscreen's opening, and the driver's window net.
    const bars = G('ScreenBars')
    for (const x of [-2.6, 0, 2.6]) bar([x, BELT + 0.1, K.hood - 0.35], [x * 0.9, R - 0.1, rf0], 0.13, STEEL, bars)
    bar([-4.9, BELT + 1.7, K.hood - 0.4 - RAKE * 0.44], [4.9, BELT + 1.7, K.hood - 0.4 - RAKE * 0.44], 0.1, STEEL, bars)
    if (K.rear === 'wagon') for (const x of [-2.4, 0, 2.4]) bar([x, BELT, -HL + 1.2], [x, R - 0.1, rf1], 0.13, STEEL, bars)
    if (K.rear === 'trunk') for (const x of [-2.4, 0, 2.4]) bar([x, BELT + 0.05, K.back + 0.3], [x, R - 0.1, rf1], 0.13, STEEL, bars)
    const net = G('Net'), n0 = K.doors[0][0] + 0.75, n1 = K.hood - 1.6
    const at = (y) => foot - 0.2 - ((foot - head) * (y - BELT)) / (R - BELT)
    const lean = (y) => (RAKE * (y - BELT)) / (R - BELT)
    for (let i = 0; i <= 5; i++) { const z = n0 + ((n1 - n0) * i) / 5, yt = Math.min(R - 0.35, BELT + ((n1 + 0.9 - z) / RAKE) * (R - BELT)); bar([at(BELT), BELT, z], [at(yt), yt, z], 0.055, DARK, net, 5) }
    for (let i = 0; i <= 5; i++) { const y = BELT + 0.25 + ((R - BELT - 0.75) * i) / 5; bar([at(y), y, n0], [at(y), y, Math.min(n1, n1 + 0.9 - lean(y))], 0.055, DARK, net, 5) }

    // The body under the skin (what shows where a panel's pushed in or gone), clear of the wheels.
    const core = G('Core'), cw = 5.0, topY = BELT - 0.6
    const z = WHEEL.z, a = AR + 0.12
    slab(-cw, cw, SILL + 0.2, topY, bed ? K.back - 0.2 : -z + a, z - a, PRIMER, core)
    if (bed) slab(-cw, cw, SILL + 0.2, 3.3, -z + a, K.back - 0.2, PRIMER, core)
    slab(-cw + 0.3, cw - 0.3, SILL + 0.45, topY, z + a, HL - 1.0, PRIMER, core)
    slab(-3.55, 3.55, SILL + 0.2, topY, z - a, z + a, PRIMER, core)
    slab(-3.55, 3.55, SILL + 0.2, bed ? 3.3 : topY, -z - a, -z + a, PRIMER, core)
    slab(-cw + 0.3, cw - 0.3, SILL + 0.45, bed ? 3.3 : topY, -HL + 1.0, -z - a, PRIMER, core)

    // The back: a trunk, a wagon's open tail, a hatch's sloping door, a pickup's bed.
    if (K.rear === 'trunk') {
      const tr = G('Trunk')
      lid(5.3, 5.5, -HL + 0.55, K.back - 0.05, (x, zz) => BELT + 0.16 - 0.1 * (x / 5.6) ** 2 + 0.16 * Math.max(0, 1 - (zz + HL - 0.5) / 0.9), PAINT, tr, { nz: 5, roll: 0.24 })
    } else if (K.rear === 'wagon') {
      put(round(10.4, 0.34, 0.7, 0.12), PAINT, 0, BELT + 0.02, -HL + 1.0, G('Trunk'))
    } else if (K.rear === 'hatch') {
      const h = G('Trunk')
      const lo = [BELT + 0.02, -HL + 0.75], hi = [R - 0.05, rf1 - 0.1]
      const p = (x, v, o) => { const w = x * (1 - 0.09 * v), dy = hi[0] - lo[0], dq = hi[1] - lo[1], L = Math.hypot(dy, dq); return [w, lo[0] + dy * v + (o * dq) / L, lo[1] + dq * v - (o * dy) / L] }
      const plate = (x0, x1, v0, v1, o = 0.12) => solid([p(x0, v0, -0.12), p(x1, v0, -0.12), p(x1, v1, -0.12), p(x0, v1, -0.12)], [p(x0, v0, o), p(x1, v0, o), p(x1, v1, o), p(x0, v1, o)], PAINT, h)
      plate(-5.35, 5.35, 0, 0.3); plate(-5.35, 5.35, 0.92, 1)
      plate(-5.35, -4.5, 0.3, 0.92); plate(4.5, 5.35, 0.3, 0.92)
      plate(-5.2, 5.2, 0.05, 0.1, 0.3)
      for (const x of [-2.4, 0, 2.4]) bar(p(x, 0.28, 0), p(x, 0.94, 0), 0.12, STEEL, bars)
    } else {
      const cb = G('CabBack')
      const zb = K.back - 0.1
      slab(-5.3, 5.3, 3.3, BELT + 0.9, zb - 0.2, zb + 0.15, PAINT, cb)
      slab(-4.85, 4.85, R - 0.75, R - 0.05, zb - 0.2, zb + 0.15, PAINT, cb)
      for (const sd of [1, -1]) solid([[sd * 5.3, BELT + 0.8, zb - 0.2], [sd * 3.6, BELT + 0.8, zb - 0.2], [sd * 3.6, BELT + 0.8, zb + 0.15], [sd * 5.3, BELT + 0.8, zb + 0.15]], [[sd * 4.85, R - 0.6, zb - 0.2], [sd * 3.6, R - 0.6, zb - 0.2], [sd * 3.6, R - 0.6, zb + 0.15], [sd * 4.85, R - 0.6, zb + 0.15]], PAINT, cb)
      for (const x of [-1.8, 0, 1.8]) bar([x, BELT + 0.8, zb], [x, R - 0.6, zb], 0.12, STEEL, bars)
      const f = G('BedFloor')
      slab(-5.5, 5.5, 3.2, 3.4, -HL + 0.9, zb - 0.15, INSIDE, f)
      for (let i = -5; i <= 5; i++) put(round(0.4, 0.12, zb + HL - 1.3, 0.05), INSIDE, i * 0.92, 3.42, (zb - HL + 0.8) / 2, f)
      for (const sd of [1, -1]) put(round(2.1, 1.6, 2 * AR + 0.5, 0.3), INSIDE, sd * 4.5, 4.05, -z, f)
      const t = G('BedTyre')
      for (const [x, y, zz, tip] of [[-1.3, 4.35, -5.9, 0], [-1.0, 6.1, -6.2, 0.05]]) { const w = tyre(); w.position.set(x, y, zz); w.rotation.set(0, 0.4, Math.PI / 2 + tip); t.add(w) }
    }
    return root
  }
}

// A chunky tyre round the x axis.
function tyre() {
  const g = new T.Group()
  const r = WHEEL.d / 2, w = WHEEL.w / 2, ri = 1.22
  const lathe = (pts, l, n = 28) => { const m = put(new T.LatheGeometry(pts.map(([x, y]) => new T.Vector2(x, y)), n), l, 0, 0, 0, g); m.rotation.z = -Math.PI / 2; return m }
  lathe([[ri, -w + 0.12], [ri + 0.12, -w + 0.02], [r * 0.8, -w], [r - 0.24, -w + 0.08], [r - 0.1, -w + 0.26], [r - 0.08, 0], [r - 0.1, w - 0.26], [r - 0.24, w - 0.08], [r * 0.8, w], [ri + 0.12, w - 0.02], [ri, w - 0.12]], both(DARK))
  for (let i = 0; i < 20; i++) for (const s of [-1, 1]) {
    const a = ((i + (s > 0 ? 0.5 : 0)) / 20) * Math.PI * 2
    const m = put(new T.BoxGeometry(0.72, 0.2, 0.36), DARK, s * 0.42, Math.cos(a) * (r - 0.1), Math.sin(a) * (r - 0.1), g)
    m.rotation.set(a, 0, 0)
  }
  return g
}

function parts() {
  const root = group(null)
  const G = (n) => group(root, n)
  end(1, G('Nose'))
  end(-1, G('Tail'))
  const F = HL - 0.02

  // The nose's face: a black band the lamps and the grille's bars sit in.
  const gy = BELT - 1.72
  put(round(9.3, 1.62, 0.2, 0.09), DARK, 0, gy, F - 0.03, G('Grille'))
  const gb = G('GrilleBars')
  for (let i = 0; i < 6; i++) put(round(4.5, 0.09, 0.12, 0.04), CHROME, 0, gy - 0.6 + i * 0.24, F + 0.1, gb)
  for (const x of [-2.3, 0, 2.3]) put(round(0.12, 1.5, 0.14, 0.05), CHROME, x, gy, F + 0.1, gb)
  for (const y of [-0.8, 0.8]) put(round(9.5, 0.12, 0.2, 0.05), CHROME, 0, gy + y, F + 0.02, gb)
  for (const x of [-4.7, 4.7]) put(round(0.12, 1.7, 0.2, 0.05), CHROME, x, gy, F + 0.02, gb)
  for (const sd of [1, -1]) {
    const s = sd > 0 ? 'L' : 'R', h = G(`Headlight${s}`), hr = G(`HeadRing${s}`)
    for (const x of [2.98, 4.05]) {
      const m = put(ball(0.46, 18), LAMP, sd * x, gy, F + 0.08, h)
      m.scale.set(1, 1, 0.3)
      put(new T.TorusGeometry(0.48, 0.075, 7, 24), CHROME, sd * x, gy, F + 0.12, hr)
    }
    // Amber under the bumper line, set in the skin.
    put(round(1.1, 0.3, 0.12, 0.05), LAMP, sd * 3.9, SILL + 1.22, HL - 0.03, h)
  }
  // The bumper, wrapped round the corners, and the push bar welded over it.
  const wrap = (dir, y, l, g, h = 0.8) => {
    put(round(11.5, h, 0.55, 0.2), l, 0, y, dir * (HL + 0.2), g)
    for (const sd of [1, -1]) put(round(0.5, h, 1.7, 0.18), l, sd * 5.72, y, dir * (HL - 0.5), g).rotation.y = -sd * dir * 0.12
    put(round(10.4, 0.14, 0.1, 0.04), l, 0, y + 0.1, dir * (HL + 0.48), g)
  }
  wrap(1, SILL + 0.45, CHROME, G('Bumper'))
  wrap(-1, SILL + 0.62, CHROME, G('RearBumper'))
  const pb = G('PushBar')
  bar([-5.2, 2.75, HL + 1.15], [5.2, 2.75, HL + 1.15], 0.4, STEEL, pb, 14)
  bar([-3.3, 4.5, HL + 0.95], [3.3, 4.5, HL + 0.95], 0.24, STEEL, pb, 12)
  for (const x of [-5.2, 5.2]) put(ball(0.4, 14), STEEL, x, 2.75, HL + 1.15, pb)
  for (const x of [-3.3, -1.1, 1.1, 3.3]) bar([x, 2.75, HL + 1.15], [x, 4.5, HL + 0.95], 0.2, STEEL, pb, 10)
  for (const x of [-3.3, 3.3]) { bar([x, 2.75, HL + 1.15], [x, 2.6, HL - 0.3], 0.26, STEEL, pb, 10); bar([x, 4.5, HL + 0.95], [x, 3.1, HL - 0.1], 0.16, STEEL, pb, 10) }

  // The tail: lamps in black frames, ribbed; a plate's empty place; the pipe.
  const tf = G('TailFrame'), ty = BELT - 1.45
  for (const sd of [1, -1]) {
    put(round(2.5, 1.15, 0.2, 0.09), DARK, sd * 3.65, ty, -F + 0.02, tf)
    const l = G(`TailLight${sd > 0 ? 'L' : 'R'}`)
    for (const x of [2.92, 3.65, 4.38]) put(round(0.66, 0.92, 0.16, 0.06), TAIL, sd * x, ty, -F - 0.08, l)
  }
  put(round(2.5, 0.95, 0.14, 0.06), DARK, 0, ty, -F + 0.02, tf)
  const ex = G('Exhaust')
  const pipe = put(new T.CylinderGeometry(0.28, 0.28, 2.2, 14, 1, true), both(STEEL), -3.6, SILL - 0.12, -HL + 0.1, ex)
  pipe.rotation.x = Math.PI / 2
  put(new T.TorusGeometry(0.28, 0.05, 6, 16), STEEL, -3.6, SILL - 0.12, -HL - 1.0, ex)

  // Wheels, at the origin: tyre, steel rim, hubcap (their outsides to +x and -x).
  G('Tyre').add(tyre())
  for (const sd of [1, -1]) {
    const s = sd > 0 ? 'L' : 'R'
    const rim = G(`Rim${s}`), cap = G(`Cap${s}`)
    const lathe = (pts, l, g, n) => { const m = put(new T.LatheGeometry(pts.map(([x, y]) => new T.Vector2(x, y * sd)), n), both(l), 0, 0, 0, g); m.rotation.z = -Math.PI / 2 }
    lathe([[1.24, -0.72], [1.3, -0.66], [1.16, -0.4], [1.16, 0.36], [1.3, 0.72], [1.24, 0.8], [1.14, 0.7], [1.06, 0.42], [0.8, 0.3], [0.5, 0.42], [0.36, 0.5], [0, 0.5]], STEEL, rim, 18)
    for (let i = 0; i < 5; i++) { const a = (i / 5) * Math.PI * 2; bar([sd * 0.36, 0.56 * Math.cos(a), 0.56 * Math.sin(a)], [sd * 0.56, 0.56 * Math.cos(a), 0.56 * Math.sin(a)], 0.1, STEEL, rim, 6) }
    lathe([[1.12, 0.62], [1.16, 0.72], [1.08, 0.8], [0.9, 0.76], [0.78, 0.84], [0.62, 0.86], [0.44, 0.92], [0.4, 1.0], [0.2, 1.06], [0, 1.08]], CHROME, cap, 24)
    for (let i = 0; i < 12; i++) { const a = (i / 12) * Math.PI * 2, m = put(new T.BoxGeometry(0.08, 0.22, 0.1), CHROME, sd * 0.84, 0.94 * Math.cos(a), 0.94 * Math.sin(a), cap); m.rotation.x = a }
  }
  // The dark inside each wheel opening.
  const well = G('Wells')
  for (const sd of [1, -1]) for (const zz of [WHEEL.z, -WHEEL.z]) {
    const x0 = 3.5, x1 = HW - 0.42, r = AR + 0.07
    const m = put(new T.CylinderGeometry(r, r, x1 - x0, 22, 1, true, -0.1, Math.PI + 0.2), both(DARK), sd * ((x0 + x1) / 2), WY, zz, well)
    m.rotation.set(0, 0, Math.PI / 2)
    m.updateMatrix()
    const d = put(new T.CircleGeometry(r, 24, -0.1, Math.PI + 0.2), both(DARK), sd * x0, WY, zz, well)
    d.rotation.y = Math.PI / 2
  }
  // Under it all: the frame, two axles.
  const under = G('Under')
  for (const sd of [1, -1]) slab(sd > 0 ? 2.4 : -3, sd > 0 ? 3 : -2.4, SILL - 0.25, SILL + 0.3, -HL + 1.2, HL - 1.2, DARK, under)
  slab(-3.4, 3.4, SILL + 0.05, SILL + 0.3, -HL + 1.2, HL - 1.2, DARK, under)
  for (const zz of [WHEEL.z, -WHEEL.z]) bar([-4.2, WY, zz], [4.2, WY, zz], 0.24, DARK, under)
  put(ball(0.62, 12), DARK, 0, WY, -WHEEL.z, under)

  // The stacks through the hood (from its top: client/DerbyCars stands them), each cut at a slant.
  for (const sd of [1, -1]) {
    const st = G(`Stack${sd > 0 ? 'L' : 'R'}`)
    put(new T.CylinderGeometry(0.34, 0.34, 3.1, 16, 1, true), both(STEEL), sd * 3.4, 1.4, 0, st)
    put(new T.TorusGeometry(0.34, 0.06, 6, 18), STEEL, sd * 3.4, 2.95, 0, st, Math.PI / 2)
    put(rod(0.5, 0.14, 18), STEEL, sd * 3.4, 0.05, 0, st)
    put(rod(0.42, 0.7, 16), STEEL, sd * 3.4, 0.7, 0, st)
  }
  // The mirrors, from their own feet on the doors.
  for (const sd of [1, -1]) {
    const m = G(`Mirror${sd > 0 ? 'L' : 'R'}`)
    put(round(1.05, 0.72, 0.55, 0.2), TRIM, sd * 0.85, 0.42, 0, m)
    bar([0, -0.1, 0.05], [sd * 0.5, 0.25, 0], 0.13, TRIM, m)
    put(round(0.85, 0.54, 0.06, 0.02), TRIM, sd * 0.85, 0.42, -0.27, m)
  }

  // The driver, about their hips: arms up to the wheel, a helmet with its visor.
  const suit = G('Suit')
  put(round(2.3, 1.9, 1.15, 0.5), SUIT, 0, 0.95, 0, suit)
  for (const sd of [1, -1]) {
    put(ball(0.56, 14), SUIT, sd * 1.1, 1.5, 0.05, suit)
    put(tube([[sd * 1.15, 1.5, 0.1], [sd * 1.35, 0.85, 0.75], [sd * 0.72, 0.95, 1.85]], 0.36, 10, 9), SUIT, 0, 0, 0, suit)
    put(ball(0.36, 10), SUIT, sd * 0.72, 0.95, 1.9, suit)
  }
  put(rod(0.42, 0.5, 12), SUIT, 0, 1.95, 0.05, suit)
  const hm = G('Helmet')
  const shell = put(ball(0.98, 18), WHITE, 0, 2.75, 0.05, hm)
  shell.scale.set(0.94, 1, 1.05)
  put(round(1.1, 0.6, 0.6, 0.25), WHITE, 0, 2.28, 0.72, hm)
  put(round(1.5, 0.12, 0.35, 0.05), WHITE, 0, 3.22, 0.95, hm, 0.3)
  const visor = put(new T.SphereGeometry(1.0, 20, 8, Math.PI / 2 - 0.95, 1.9, 1.15, 0.62), both(DARK), 0, 2.75, 0.07, G('Visor'))
  visor.scale.set(0.95, 1, 1.06)
  return root
}

export const DERBY = { derbyparts: parts, ...Object.fromEntries(Object.keys(KIND).map((k) => [`derby${k}`, kind(k)])) }
