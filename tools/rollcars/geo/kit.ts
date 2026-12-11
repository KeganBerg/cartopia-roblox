// Shared drawing helpers for the Lucky Roll cars (Roblox only). tools/rollcars/apply.mjs copies
// this folder into the web game's src/scene/rollCars/, so these files import the web game's own
// car parts (exoticCars.ts, loft.ts) and draw the same way its exotics and pack cars do. Every
// shape here is our own drawing.
import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell, rbox } from '../exoticCars'
import type { ExoticHelpers } from '../exoticCars'

export type V3 = [number, number, number]
export const SIDES = [-1, 1] as const

// A rounded box's half ring at z: bottom yb, top yt, half width w, bottom corner radius rb and
// top corner radius rt (each corner drawn with one point between its ends, soft). `pinch` draws
// the top narrower than the bottom (a tumblehome). Always 8 points.
export function rr(z: number, w: number, yb: number, yt: number, rb: number, rt: number, pinch = 0): Section {
  const wt = w - pinch
  const pts: Pt[] = [
    [0, yb], [w - rb, yb], [w - rb * 0.29, yb + rb * 0.29], [w, yb + rb],
    [wt, yt - rt], [wt - rt * 0.29, yt - rt * 0.29], [wt - rt, yt], [0, yt],
  ]
  return { z, pts }
}

// A round (elliptic) half ring at z: centre height yc, half width w, half height h, 8 points.
export function oval(z: number, w: number, yc: number, h: number): Section {
  const pts: Pt[] = []
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + (i / 7) * Math.PI
    pts.push([Math.max(0, Math.cos(a) * w), yc + Math.sin(a) * h])
  }
  pts[0][0] = 0
  pts[7][0] = 0
  return { z, pts }
}

// A lofted body (paint by default) with both ends capped, and its Surface for laying parts on.
export function body(k: Kit, keys: Section[], part: Part = 'paint', sideAt = 3, topFrom = 5, steps = 5) {
  const loft = new Loft(keys, steps)
  k.add(part, loft.geometry({ capFront: true, capBack: true }))
  return new Surface(k, loft, topFrom, sideAt)
}

// Black wheel wells with a dark lip round all four tyres, square to the car at the body side.
// Returns where each well stands (x at an axle's z), for the brakes behind it.
export function wells(k: Kit, S: Surface, wz: number, r: number, R = r * 1.16) {
  const at = (zz: number) => {
    let x = 0
    for (let i = -10; i <= 10; i++) x = Math.max(x, S.side(zz + (i / 10) * R))
    return x + 0.003
  }
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, at(zz))
  return at
}

// Brakes behind the wheels: tucked just inside the black well (a number: the wheel's x, for a
// car with no wells), so the rotor never lies in the well's plane.
export function brakes(k: Kit, h: ExoticHelpers, x: number | ((z: number) => number), wz: number, r: number) {
  h.brakes(k, typeof x === 'number' ? x - 0.02 : (z) => x(z) - 0.025, wz, r, 0.14)
}

// Two seats, a dash with a lit screen and a steering wheel.
export function cabin(k: Kit, h: ExoticHelpers, o: { seatY: number; seatZ: number; dashZ: number; dashY: number; x?: number; w?: number; back?: number; seats?: 1 | 2 }) {
  const x = o.x ?? 0.13
  const xs = o.seats === 1 ? [0] : [-x, x]
  for (const sx of xs) h.seat(k, sx, o.seatY, o.seatZ, o.w ?? 0.15, o.back ?? 0.15)
  k.add('dash', rbox(o.seats === 1 ? 0.24 : 0.5, 0.05, 0.09, 0.02), [0, o.dashY, o.dashZ])
  k.add('display', box(0.06, 0.035, 0.004), [0, o.dashY + 0.02, o.dashZ - 0.05], [-0.4, 0, 0])
  h.steering(k, o.seats === 1 ? 0 : x, o.dashY + 0.02, o.dashZ - 0.1)
}

// A round lamp facing forward (dir 1) or back (dir -1): a black bucket, a chrome ring and the lens.
export function roundLamp(k: Kit, x: number, y: number, z: number, r: number, dir: 1 | -1, lens: Part = 'lamp') {
  const turn: V3 = [Math.PI / 2, 0, 0]
  k.add('black', new CylinderGeometry(r * 1.12, r * 1.12, 0.012, 16), [x, y, z - dir * 0.004], turn)
  k.add('chrome', new TorusGeometry(r * 1.02, r * 0.14, 5, 16), [x, y, z + dir * 0.004])
  k.add(lens, disc(r * 0.92, 16), [x, y, z + dir * 0.006], [0, dir < 0 ? Math.PI : 0, 0])
}

// A flat lamp (a slab of lens) facing forward or back.
export function slot(k: Kit, part: Part, x: number, y: number, z: number, w: number, h: number, dir: 1 | -1) {
  k.add(part, box(w, h, 0.006), [x, y, z + dir * 0.003])
}

// A pipe tip pointing back at (x, y, z).
export function pipe(k: Kit, x: number, y: number, z: number, r: number, l = 0.05) {
  k.add('chrome', new CylinderGeometry(r, r, l, 14), [x, y, z], [Math.PI / 2, 0, 0])
  k.add('black', disc(r * 0.78, 14), [x, y, z - l / 2 - 0.0005], [0, Math.PI, 0])
}

// A half dome of glass (a bubble canopy) at (x, y, z) with radii sc.
export function dome(k: Kit, p: V3, sc: V3, part: Part = 'glass') {
  k.add(part, new SphereGeometry(1, 18, 9, 0, Math.PI * 2, 0, Math.PI / 2), p, [0, 0, 0], sc)
}

// A plate on the back at height y.
export function plate(k: Kit, y: number, z: number) {
  k.add('black', box(0.12, 0.05, 0.004), [0, y, z - 0.002])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, y, z - 0.004])
}

export { Loft, Surface }

// Racing stripes (drawn only when the player paints them on): two bands lying along the top
// surface from z0 back to z1, `gap` apart, in short pieces so they follow its curve.
export function stripes(k: Kit, S: Surface, z0: number, z1: number, gap = 0.05, w = 0.045, n = 8) {
  const seg = (z0 - z1) / n
  for (let i = 0; i < n; i++) {
    const z = z0 - seg * (i + 0.5)
    for (const sd of SIDES) S.top('stripe', box(w, seg + 0.002, 0.004), sd * gap, z, 0.004)
  }
}
