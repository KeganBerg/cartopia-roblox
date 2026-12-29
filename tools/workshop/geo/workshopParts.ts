// Pieces the Sparkplug Customs bodies share (Roblox only; tools/workshop/apply.mjs copies this file
// to the web game's src/scene/workshopParts.ts): the painted shell of a boxy cabin (the van, the
// off-roader and the hot rod), and the engine that stands out of a hood (the HOOD step).
import { CylinderGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from './CarModel'
import type { Loft } from './loft'
import { box, disc } from './exoticCars'
import { SIDES, rbox, sheet, tube, type V3 } from './rollCars/kit'

const clamp = (x: number, a: number, b: number) => Math.min(b, Math.max(a, x))
const range = (n: number) => Array.from({ length: n + 1 }, (_, i) => i / n)

// Where a loft's own rings stand between two places along the car (both included). A panel laid on the
// body has its rows here, so it bends exactly where the body does and no paint comes through it.
export function ringsAt(loft: Loft, za: number, zb: number): number[] {
  const out = [za]
  const n = (loft.keys.length - 1) * loft.steps
  const all = Array.from({ length: n + 1 }, (_, i) => loft.zAt(i / loft.steps)).sort((a, b) => (za > zb ? b - a : a - b))
  for (const z of all) if (Math.abs(z - za) > 0.004 && Math.abs(z - zb) > 0.004 && (z - za) * (z - zb) < 0) out.push(z)
  return [...out, zb]
}

// A panel over the top of a loft from za to zb, `half` wide each side at a z, `out` above it: its
// columns run along the body's own (section points from `from` up), creases included.
export function over(loft: Loft, from: number, za: number, zb: number, half: (z: number) => number, out: number): V3[][] {
  return ringsAt(loft, za, zb).map((z) => {
    const w = half(z)
    const xs = [w, ...loft.near(z).pts.slice(from, -1).map((p) => Math.min(w, p[0]))]
    return [...xs, 0, ...xs.map((x) => -x).reverse()].map((x) => [x, loft.top(x, z, from - 1) + out, z] as V3)
  })
}

// A cabin whose roof, corners and back are painted panels standing over its glass, so it reads as a
// built box with windows in it instead of a bubble. `post` is where the painted side panel starts
// (it runs from there to the back); `windows` are the side windows cut in that panel, `doors` the
// back windows, each [from, to] across and [low, high] up (shares).
export function shell(k: Kit, glass: Loft, o: {
  front: number; back: number; roofF: number; roofR: number; post: number
  posts?: number[]; windows?: { z: [number, number]; v: [number, number] }[]
  rear?: { u: [number, number]; v: [number, number] }[]
  part?: Part
}) {
  const paint = o.part ?? 'paint'
  // A point on the side glass: z along the car, v from the belt (0) to the roof (1), out by `e`.
  const side = (sd: number, z: number, v: number, e: number): V3 => {
    const p = glass.near(z).pts
    return [sd * (p[1][0] + (p[2][0] - p[1][0]) * v + e), p[1][1] + (p[2][1] - p[1][1]) * v, z]
  }
  // A point on the back glass: u across (-1 to 1), v from the belt to the roof.
  const rear = (u: number, v: number, e: number): V3 => {
    const z = o.back + 0.002 + (o.roofR - o.back - 0.002) * v
    const p = glass.near(z).pts
    // (Its corners come down to the side panels' top edge, so no light shows between them.)
    return [u * (p[2][0] + 0.0115), p[4][1] - (p[4][1] - p[2][1]) * Math.abs(u) ** 8, z - e]
  }
  const lay = (part: Part, za: number, zb: number, va: number, vb: number, e: number, n = 10, m = 4) => {
    for (const sd of SIDES) k.add(part, sheet(range(n).map((i) => range(m).map((j) => side(sd, za + (zb - za) * i, va + (vb - va) * j, e))), [sd, 0.1, 0]))
  }
  const layRear = (part: Part, ua: number, ub: number, va: number, vb: number, e: number) =>
    k.add(part, sheet(range(6).map((i) => range(6).map((j) => rear(ua + (ub - ua) * i, va + (vb - va) * j, e))), [0, 0.2, -1]))

  // The painted sides and back.
  lay(paint, o.post, o.back + 0.002, 0, 1, 0.011, 16)
  for (const z of o.posts ?? []) lay(paint, z + 0.018, z - 0.018, -0.12, 1, 0.011, 2) // (its foot down inside the body)
  layRear(paint, -1, 1, 0, 1, 0.011)
  // Down past the belt into the body, so the sides and back stand on it with no gap.
  const drop = (l: V3[], by: number) => l.map(([x, y, z]) => [x, y - by, z] as V3)
  const back = range(6).map((t) => rear(2 * t - 1, 0, 0.011))
  k.add(paint, sheet([back, drop(back, 0.075)], [0, 0, -1]))
  for (const sd of SIDES) {
    const foot = range(16).map((t) => side(sd, o.post + (o.back + 0.002 - o.post) * t, 0, 0.011))
    k.add(paint, sheet([foot, drop(foot, 0.04)], [sd, 0, 0]))
    // The seam at each back corner, closed all the way down. (Tucked just under
    // both panels, so no hairline shows where their edges meet.)
    k.add(paint, sheet(range(10).map((v) => [side(sd, o.back + 0.002 + (o.roofR - o.back - 0.002) * v, 0.985, 0.0106), rear(sd * 0.99, v, 0.0106)]), [sd, 0.3, -1]))
    const post = [side(sd, o.back + 0.002, 1, 0.011), side(sd, o.back + 0.002, 0, 0.011)]
    const low = post[1][1] - 0.04, corner = rear(sd, 0, 0.011)
    k.add(paint, sheet([[...post, [post[1][0], low, post[1][2]]], [corner, [corner[0], post[1][1], corner[2]], [corner[0], low, corner[2]]]], [sd, 0, -1]))
  }
  // Windows: dark glass in a black rubber seal.
  for (const w of o.windows ?? []) {
    lay('black', w.z[0] + 0.008, w.z[1] - 0.008, w.v[0] - 0.05, w.v[1] + 0.05, 0.0145)
    lay('glass', w.z[0], w.z[1], w.v[0], w.v[1], 0.0175)
  }
  for (const w of o.rear ?? []) {
    layRear('black', w.u[0] - 0.03, w.u[1] + 0.03, w.v[0] - 0.05, w.v[1] + 0.05, 0.0145)
    layRear('glass', w.u[0], w.u[1], w.v[0], w.v[1], 0.0175)
  }
  // The windscreen's posts, in paint.
  for (const sd of SIDES) tube(k, paint, range(6).map((t) => {
    const p = glass.near(o.front - 0.006 - (o.front - 0.006 - o.roofF) * t).pts
    return [sd * (p[2][0] + 0.003), p[2][1] + 0.002, o.front - 0.006 - (o.front - 0.006 - o.roofF) * t] as V3
  }), 0.013, 8, 6)

  // The roof: a full-width panel with rolled edges, over the tops of the windows.
  const za = o.roofF + 0.022, zb = o.roofR - 0.014
  const roofAt = (z: number, e: number): V3[] => {
    const p = glass.near(clamp(z, o.roofR, o.roofF)).pts
    const w = p[2][0] + 0.014 + e, y = p[4][1]
    const end = Math.min(1, Math.min(za - z, z - zb) / 0.03)
    const h = 0.012 + 0.012 * Math.sqrt(Math.max(0, 1 - (1 - end) ** 2)) + e
    const half: [number, number][] = [[w, y - 0.03], [w, y - 0.004], [w - 0.008, y + h * 0.55], [w - 0.03, y + h * 0.9], [w * 0.5, y + h], [0, y + h + 0.002]]
    return [...half.map(([x, yy]) => [x, yy, z] as V3), ...half.slice(0, -1).reverse().map(([x, yy]) => [-x, yy, z] as V3)]
  }
  const zs = [0, 0.03, 0.08, 0.2, 0.4, 0.6, 0.8, 0.92, 0.97, 1].map((t) => za + (zb - za) * t)
  const roof = (part: Part, e: number) => {
    // (A half at a time, each facing up and out: its rolled edge stands upright, so "up" alone
    // leaves the way it faces to chance, and Roblox doesn't draw a face's back.)
    // (Its ends reach out as far as the end pieces below, so a second color leaves no line at the corners.)
    const rows = zs.map((z, i) => roofAt(z, e).map(([x, y]) => [x, y, z + (i === 0 ? e : i === zs.length - 1 ? -e : 0)] as V3))
    for (const [half, sd] of [[rows.map((r) => r.slice(0, 6)), 1], [rows.map((r) => r.slice(5)), -1]] as const) {
      const g = sheet(half, [sd, 1, 0]), p = g.getAttribute('position'), n = g.getAttribute('normal')
      // (Shaded as one roof: no crease down the middle where the halves meet.)
      for (let i = 0; i < p.count; i++) if (Math.abs(p.getX(i)) < 1e-6) { const l = Math.hypot(n.getY(i), n.getZ(i)) || 1; n.setXYZ(i, 0, n.getY(i) / l, n.getZ(i) / l) }
      k.add(part, g)
    }
    for (const [z, d] of [[za, 1], [zb, -1]] as const) {
      const top = roofAt(z, e)
      k.add(part, sheet([top.map(([x, y]) => [x, y, z + d * e] as V3), top.map(([x, y]) => [x * 0.98, Math.min(y, top[0][1]) - 0.001, z + d * (e - 0.002)] as V3)], [0, 0, d]))
    }
  }
  roof(paint, 0)
  const top = (z: number) => roofAt(z, 0)[5][1]
  return { side, rear, lay, layRear, roof, top, half: (z: number) => roofAt(z, 0)[0][0], za, zb }
}

// The engine standing out of a hood: a black hole cut in the panel, a block with chrome valve
// covers, a ribbed blower on top and a twin-mouthed scoop facing forward. (x, y, z) is the panel
// under its middle, `s` its size.
export function engineOut(k: Kit, y: number, z: number, s = 1, o: { hole?: boolean } = {}) {
  const b = (part: Part, w: number, h: number, d: number, x: number, yy: number, zz: number, r = 0.008, turn: V3 = [0, 0, 0]) =>
    k.add(part, rbox(w * s, h * s, d * s, r * s), [x * s, y + yy * s, z + zz * s], turn)
  if (o.hole !== false) b('black', 0.24, 0.03, 0.27, 0, 0, 0, 0.012)
  b('dash', 0.17, 0.06, 0.24, 0, 0.022, 0)
  for (const sd of SIDES) {
    b('chrome', 0.055, 0.03, 0.225, sd * 0.078, 0.046, 0, 0.01, [0, 0, -sd * 0.55])
    for (let i = 0; i < 4; i++) k.add('black', new CylinderGeometry(0.004 * s, 0.004 * s, 0.01 * s, 6), [sd * 0.09 * s, y + 0.063 * s, z + (0.08 - i * 0.053) * s], [0, 0, -sd * 0.55])
  }
  // The blower: a ribbed chrome case with its belt drive at the front.
  b('chrome', 0.1, 0.06, 0.19, 0, 0.082, -0.005, 0.014)
  for (let i = 0; i < 6; i++) k.add('black', box(0.104 * s, 0.042 * s, 0.005 * s), [0, y + 0.082 * s, z + (0.07 - i * 0.03) * s])
  b('black', 0.05, 0.066, 0.012, 0, 0.066, 0.108, 0.005)
  for (const yy of [0.092, 0.042]) k.add('chrome', new CylinderGeometry(0.026 * s, 0.026 * s, 0.012 * s, 16), [0, y + yy * s, z + 0.118 * s], [Math.PI / 2, 0, 0])
  b('chrome', 0.115, 0.01, 0.2, 0, 0.116, -0.005, 0.004)
  // The scoop: two round black mouths side by side.
  b('chrome', 0.125, 0.052, 0.13, 0, 0.144, 0.0, 0.018)
  for (const sd of SIDES) {
    k.add('black', disc(0.021 * s, 16), [sd * 0.03 * s, y + 0.145 * s, z + 0.0665 * s])
    k.add('chrome', new TorusGeometry(0.022 * s, 0.004 * s, 6, 18), [sd * 0.03 * s, y + 0.145 * s, z + 0.0665 * s])
  }
}
