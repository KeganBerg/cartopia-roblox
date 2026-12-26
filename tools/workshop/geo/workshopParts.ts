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
  for (const z of o.posts ?? []) lay(paint, z + 0.018, z - 0.018, 0, 1, 0.011, 2)
  layRear(paint, -1, 1, 0, 1, 0.011)
  // Down behind the belt into the body, so the back stands on its tail with no gap.
  k.add(paint, sheet([rear(-1, 0, 0.011), rear(0, 0, 0.011), rear(1, 0, 0.011)].map((p) => [p, [p[0], p[1] - 0.075, p[2] - 0.001] as V3]), [0, 0, -1]))
  for (const sd of SIDES) {
    // The seam at each back corner, closed.
    k.add(paint, sheet(range(10).map((v) => [side(sd, o.back + 0.002 + (o.roofR - o.back - 0.002) * v, 1, 0.011), rear(sd, v, 0.011)]), [sd, 0.3, -1]))
    k.add(paint, sheet([[side(sd, o.back + 0.002, 0, 0.011), side(sd, o.back + 0.002, 0, 0.011)], [rear(sd, 0, 0.011), [rear(sd, 0, 0.011)[0], rear(sd, 0, 0.011)[1] - 0.075, rear(sd, 0, 0.011)[2]]]].map((r) => r as V3[]), [sd, 0, -1]))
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
    k.add(part, sheet(zs.map((z) => roofAt(z, e)), [0, 1, 0]))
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
