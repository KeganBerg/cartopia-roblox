// What the Velora Motor Museum's models are drawn with (cars.mjs, things.mjs): lofted bodies, spoked
// wheels, lamps, eyes, in three.js's shapes. A colour here is a plain record, not a material: bake.mjs
// makes one Roblox part of everything in a model that shares its colour and its group.
//
// Cars face +x here, y up, one unit a stud (bake.mjs turns them to face -z, as Roblox looks).

import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

// three.js, from the folder given on the command line (the web repo, or any with node_modules/three).
const from = createRequire(join(resolve(process.argv[2] ?? '.'), 'package.json'))
const three = dirname(dirname(from.resolve('three')))
export const T = await import(pathToFileURL(join(three, 'build/three.module.js')))
const { RoundedBoxGeometry } = await import(pathToFileURL(join(three, 'examples/jsm/geometries/RoundedBoxGeometry.js')))

// c: its colour; m: Roblox's material; r: how much it reflects; t: how see-through it is; both: seen from
// either side (an open tube).
export const look = (c, m = 'SmoothPlastic', r = 0, t = 0) => ({ c, m, r, t })
export const matte = (c) => look(c)
export const both = (l) => ({ ...l, both: true })
export const paint = (c) => look(c, 'SmoothPlastic', 0.1)
export const chrome = () => look('#d7dde3', 'Metal', 0.25)
export const brass = () => look('#d9a441', 'Metal', 0.12)
export const steel = () => look('#8a93a0', 'Metal', 0.05)
export const copper = () => look('#c77b45', 'Metal', 0.1)
export const dark = () => look('#17191e')
export const pane = () => look('#101d2a', 'SmoothPlastic', 0.22)
export const clear = () => look('#bfe0ea', 'Glass', 0, 0.72)
export const glow = (c) => look(c, 'Neon')

export const group = (parent, name) => {
  const g = new T.Group()
  g.userData.group = name
  parent?.add(g)
  return g
}
export const put = (geo, l, x, y, z, g, rx = 0, ry = 0, rz = 0) => {
  const a = new T.Mesh(geo)
  a.userData.look = l
  a.position.set(x, y, z)
  a.rotation.set(rx, ry, rz)
  g.add(a)
  return a
}
export const box = (w, h, d, l, x, y, z, g) => put(new T.BoxGeometry(w, h, d), l, x, y, z, g)
export const round = (w, h, d, r = 0.12) => new RoundedBoxGeometry(w, h, d, 2, Math.min(r, w / 2.01, h / 2.01, d / 2.01))
export const rod = (r, len, n = 12) => new T.CylinderGeometry(r, r, len, n)
export const ball = (r, n = 18) => new T.SphereGeometry(r, n, Math.ceil(n * 0.66))
export const tube = (pts, r, n = 24, k = 10) => new T.TubeGeometry(new T.CatmullRomCurve3(pts.map((p) => new T.Vector3(...p))), n, r, k)

// A smooth run through rows of numbers, at t (0 to 1). (The first number, how far along a body, never
// doubles back, however close two rows are: a body folded over itself has holes in it.)
const along = (rows, t) => {
  const n = rows.length - 1
  const f = Math.min(Math.max(t, 0), 0.99999) * n
  const i = Math.floor(f), u = f - i
  const row = (k) => rows[Math.min(Math.max(k, 0), n)]
  const slope = (k, j) => {
    const back = row(k)[j] - row(k - 1)[j], on = row(k + 1)[j] - row(k)[j]
    const most = j === 0 ? 3 * Math.min(Math.abs(back) || Math.abs(on), Math.abs(on) || Math.abs(back)) : Infinity
    return Math.sign(back + on) * Math.min(Math.abs(back + on) / 2, most)
  }
  return rows[0].map((_, j) => {
    const b = row(i)[j], c = row(i + 1)[j], p = slope(i, j), q = slope(i + 1, j)
    return b + u * p + u * u * (3 * (c - b) - 2 * p - q) + u * u * u * (2 * (b - c) + p + q)
  })
}

// A body through cross-sections [x, half its width, its bottom, its top, how much narrower the top is];
// e: how square they are (2 round, 5 boxy).
export function loft(sections, l, g, { n = 30, k = 24, e = 3.2 } = {}) {
  const pos = [], idx = []
  for (let i = 0; i <= n; i++) {
    const [x, w, y0, y1, taper] = along(sections, i / n)
    const cy = (y0 + y1) / 2, ry = Math.max(0.01, (y1 - y0) / 2), wide = Math.max(0.01, w)
    for (let j = 0; j < k; j++) {
      const a = (j / k) * Math.PI * 2, c = Math.cos(a), s = Math.sin(a)
      const yy = Math.sign(s) * Math.abs(s) ** (2 / e), zz = Math.sign(c) * Math.abs(c) ** (2 / e)
      pos.push(x, cy + yy * ry, zz * wide * (1 - (taper || 0) * Math.max(0, yy * 0.5 + 0.5)))
    }
  }
  for (let i = 0; i < n; i++) for (let j = 0; j < k; j++) {
    const a = i * k + j, b = i * k + ((j + 1) % k)
    idx.push(a, a + k, b, b, a + k, b + k)
  }
  for (const i of [0, n]) {
    const s = along(sections, i / n), c = pos.length / 3
    pos.push(s[0], (s[2] + s[3]) / 2, 0)
    for (let j = 0; j < k; j++) {
      const a = i * k + j, b = i * k + ((j + 1) % k)
      idx.push(c, ...(i ? [b, a] : [a, b]))
    }
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  // (Its faces out, whichever way the sections run.)
  if (sections[sections.length - 1][0] < sections[0][0]) for (let i = 0; i < idx.length; i += 3) [idx[i + 1], idx[i + 2]] = [idx[i + 2], idx[i + 1]]
  geo.setIndex(idx)
  geo.computeVertexNormals()
  return put(geo, l, 0, 0, 0, g)
}

// Half the width of a loft's body at x, at height y.
const halfWidth = (sections, e, x, y) => {
  let lo = 0, hi = 1
  const up = sections[sections.length - 1][0] > sections[0][0]
  for (let i = 0; i < 30; i++) {
    const m = (lo + hi) / 2
    if (along(sections, m)[0] < x === up) lo = m
    else hi = m
  }
  const [, w, y0, y1, taper] = along(sections, lo)
  const yy = Math.max(-1, Math.min(1, (y - (y0 + y1) / 2) / ((y1 - y0) / 2)))
  return w * (1 - Math.abs(yy) ** e) ** (1 / e) * (1 - (taper || 0) * Math.max(0, yy * 0.5 + 0.5))
}
// A skin lying on the top of a loft's body, all of it that stands above y, `out` clear of it: a roof in
// another colour, its edge one level line all round.
export const topSkin = (sections, e, y, out, l, g, n = 28, k = 20) => {
  const at = (t) => along(sections, t)
  const ts = Array.from({ length: 201 }, (_, i) => i / 200).filter((t) => at(t)[3] > y + 0.02)
  const [t0, t1] = [ts[0], ts[ts.length - 1]]
  const pos = [], idx = []
  for (let i = 0; i <= n; i++) {
    const [x, w, y0, y1, taper] = at(t0 + ((t1 - t0) * i) / n)
    const cy = (y0 + y1) / 2, ry = (y1 - y0) / 2
    const low = Math.asin(Math.min(1, (Math.max(0, y - cy) / ry) ** (e / 2)))
    for (let j = 0; j <= k; j++) {
      const a = low + ((Math.PI - 2 * low) * j) / k, c = Math.cos(a), s = Math.max(0, Math.sin(a))
      const yy = s ** (2 / e), zz = Math.sign(c) * Math.abs(c) ** (2 / e)
      pos.push(x, cy + yy * ry + out, zz * (w + out) * (1 - (taper || 0) * (yy * 0.5 + 0.5)) + Math.sign(c) * out)
    }
  }
  for (let i = 0; i < n; i++) for (let j = 0; j < k; j++) {
    const a = i * (k + 1) + j, b = a + k + 1
    idx.push(a, b, a + 1, a + 1, b, b + 1)
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  if (sections[sections.length - 1][0] < sections[0][0]) for (let i = 0; i < idx.length; i += 3) [idx[i + 1], idx[i + 2]] = [idx[i + 2], idx[i + 1]]
  geo.setIndex(idx)
  geo.computeVertexNormals()
  return put(geo, l, 0, 0, 0, g)
}
// A slim bright strip along both sides of a loft's body, from x0 to x1, y0 to y1 high, lying on its skin.
export const strip = (sections, e, [x0, x1], [y0, y1], r, l, g) => {
  for (const q of [-1, 1]) {
    const pts = []
    for (let i = 0; i <= 14; i++) {
      const x = x0 + ((x1 - x0) * i) / 14, y = y0 + ((y1 - y0) * i) / 14
      pts.push([x, y, q * (halfWidth(sections, e, x, y) + r * 0.35)])
    }
    put(tube(pts, r, 28, 6), l, 0, 0, 0, g)
    for (const p of [pts[0], pts[14]]) put(ball(r, 8), l, ...p, g)
  }
}

// A door's cut down both sides of a loft's body at x, from y0 up to y1, following its skin.
export const cut = (sections, e, x, [y0, y1], l, g) => {
  for (const q of [-1, 1]) {
    const pts = []
    for (let i = 0; i <= 8; i++) {
      const y = y0 + ((y1 - y0) * i) / 8
      pts.push([x, y, q * halfWidth(sections, e, x, y)])
    }
    put(tube(pts, 0.045, 16, 5), l, 0, 0, 0, g)
  }
}

// A wheel standing at x, out at z, R0 its radius, w its width. rolls: a group of its own, so it can turn.
export function wheel(g, x, z, R0, w, o = {}) {
  const k = group(g, o.rolls ? `wheel${o.rolls}` : undefined)
  k.position.set(x, R0, z)
  if (z < 0) k.rotation.y = Math.PI
  const ri = o.ri || R0 * 0.66, l = o.m || chrome()
  const profile = [[ri, -w / 2], [R0 * 0.93, -w / 2], [R0, -w * 0.34], [R0, w * 0.34], [R0 * 0.93, w / 2], [ri, w / 2], [ri, -w / 2]]
  put(new T.LatheGeometry(profile.map((p) => new T.Vector2(...p)), 44), both(dark()), 0, 0, 0, k, Math.PI / 2)
  if (o.white) put(new T.RingGeometry(ri * 1.04, R0 * 0.9, 44), matte('#f4efe2'), 0, 0, w / 2 + 0.03, k)
  put(new T.TorusGeometry(ri, 0.13, 7, 44), l, 0, 0, w * 0.42, k)
  put(new T.CircleGeometry(ri, 44), both(dark()), 0, 0, -w * 0.1, k)
  // (A hubcap stands proud of the dark well behind the wheel.)
  if (o.disc) {
    const cap = look('#b4c0ce', 'Metal', 0.4)
    put(new T.LatheGeometry([[0, 0.34], [0.2, 0.32], [0.34, 0.24], [0.42, 0.14], [0.5, 0.12], [0.62, 0.2], [0.8, 0.22], [0.94, 0.14], [0.98, 0]].map(([r, h]) => new T.Vector2(r * ri, h * ri)), 44), both(cap), 0, 0, w * 0.34, k, Math.PI / 2)
    put(new T.TorusGeometry(ri * 0.46, ri * 0.035, 6, 44), dark(), 0, 0, w * 0.34 + ri * 0.13, k)
  }
  else for (let i = 0, n = o.sp || 5; i < n; i++) {
    const a = (i / n) * Math.PI * 2
    put(o.wire ? new T.CylinderGeometry(0.05, 0.05, ri, 4) : new T.BoxGeometry(o.sw || 0.5, ri, 0.3), l, (Math.sin(a) * ri) / 2, (Math.cos(a) * ri) / 2, w * (o.wire ? 0.25 : 0.3), k, 0, 0, -a)
  }
  if (!o.disc) put(new T.CylinderGeometry(R0 * 0.17, R0 * 0.2, 0.4, 24), o.cap || l, 0, 0, w * 0.38, k, Math.PI / 2)
  return k
}

// (A bowl, a round rim and a domed glass that meet at the rim: two balls let into each other meet in a
// ragged line once they're simplified.)
export const lamp = (g, x, y, z, r, glass, rim) => {
  const l = rim || chrome(), at = x + r * 0.15
  const half = (rr) => new T.SphereGeometry(rr, 36, 10, 0, Math.PI * 2, 0, Math.PI / 2)
  put(half(r * 0.97), l, at, y, z, g, 0, 0, Math.PI / 2).scale.y = 1.3
  put(half(r * 0.9), glass, at, y, z, g, 0, 0, -Math.PI / 2).scale.y = 0.68
  put(new T.TorusGeometry(r * 0.92, r * 0.11, 10, 36), l, at, y, z, g, 0, Math.PI / 2)
}
// A car's headlamps, plain by day (its group "lamps") and, once it wakes, eyes ("eyes": a warm glow, a
// dark pupil, a lid in the car's own paint) with a lid down over each to blink ("shut").
export function headlamps(g, x, y, z, r, paintColour, rim) {
  const by = group(g, 'lamps'), eyes = group(g, 'eyes'), shut = group(g, 'shut')
  for (const q of [-1, 1]) {
    lamp(by, x, y, q * z, r, matte('#eaf1f4'), rim)
    const R = r * 1.1
    lamp(eyes, x, y, q * z, R, glow('#ffd98a'), rim)
    put(ball(R * 0.42, 26), matte('#1a100a'), x + R * 0.74, y, q * z, eyes).scale.x = 0.4
    put(new T.SphereGeometry(R * 1.06, 20, 8, 0, Math.PI * 2, 0, 0.8), both(paint(paintColour)), x - R * 0.1, y, q * z, eyes, 0, 0, -0.55)
    put(ball(R * 0.98, 18), paint(paintColour), x + R * 0.1, y, q * z, shut)
  }
}

// A painted number, facing out along z (turned by ry), sz tall.
const STROKES = {
  1: [[0.5, 0, 0.5, 2], [0.5, 2, 0.1, 1.6]],
  2: [[0, 2, 1, 2], [1, 2, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0], [0, 0, 1, 0]],
  7: [[0, 2, 1, 2], [1, 2, 0.35, 0]],
}
export function number(g, text, x, y, z, ry, sz, l = dark()) {
  const n = new T.Group()
  n.position.set(x, y, z)
  n.rotation.y = ry
  g.add(n)
  const u = sz / 2.6
  ;[...text].forEach((c, i) => {
    const at = (i - (text.length - 1) / 2) * 1.45 - 0.5
    for (const [x1, y1, x2, y2] of STROKES[c]) {
      const len = Math.hypot(x2 - x1, y2 - y1) + 0.34
      put(new T.BoxGeometry(0.34 * u, len * u, 0.06), l, (at + (x1 + x2) / 2) * u, ((y1 + y2) / 2 - 1) * u, 0, n, 0, 0, Math.atan2(x1 - x2, y2 - y1))
    }
  })
}
