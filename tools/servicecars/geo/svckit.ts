// Shared drawing helpers for the city's service vehicles (Roblox only, tools/servicecars).
// apply.mjs copies this folder into the web game's src/scene/serviceCars/, beside the Lucky Roll
// cars' rollCars/ (tools/rollcars, applied first), so these import the web game's own car parts and
// draw the same way its exotics and pack cars do. Every shape here is our own drawing.
//
// The vehicles are boxy work bodies: x across (half width w), y up from the road, z forward. The
// body runs down past the wheels, a round opening cut for each by tools/coachwork.
import { CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2, type BufferGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, plane } from '../exoticCars'
import { SIDES, rbox, tube } from '../rollCars/kit'

export type V3 = [number, number, number]
export { SIDES, rbox, tube, box, disc, plane }

// A box body from z0 (back) to z1 (front), half width w, yb..yt, corners rounded r. Its wheel
// openings (radius rw, at `wheels`) are cut later, round the tyres, by tools/coachwork; this returns
// how high they reach (gap over a tyre), for whatever is drawn round them.
export function shell(k: Kit, part: Part, o: { z0: number; z1: number; w: number; yb: number; yt: number; r: number; wheels?: number[]; rw?: number; gap?: number; reach?: number }) {
  k.add(part, rbox(o.w * 2, o.yt - o.yb, o.z1 - o.z0, o.r), [0, (o.yt + o.yb) / 2, (o.z0 + o.z1) / 2])
  const top = Math.min(o.yt - 0.05, 2 * (o.rw ?? 0.16) + (o.gap ?? 0.05))
  return o.wheels?.length && top > o.yb ? top : o.yb
}

// A window in a side (sd) at x: glass over a black frame, z middle, y middle, l long, h tall.
export function sideWindow(k: Kit, sd: number, x: number, z: number, y: number, l: number, h: number, part: Part = 'glass') {
  k.add('black', rbox(0.012, h + 0.024, l + 0.024, 0.006), [sd * (x + 0.002), y, z])
  k.add(part, box(0.006, h, l), [sd * (x + 0.008), y, z])
}

// A window across the front (dir 1) or back (dir -1) at z, tipped back by rake.
export function endWindow(k: Kit, dir: 1 | -1, z: number, y: number, w: number, h: number, rake = 0, part: Part = 'glass') {
  const turn: V3 = [-dir * rake, 0, 0]
  k.add('black', rbox(w + 0.026, h + 0.026, 0.012, 0.008), [0, y, z + dir * 0.002], turn)
  k.add(part, box(w, h, 0.006), [0, y, z + dir * 0.008], turn)
  if (dir > 0 && part === 'glass') wipers(k, z, y, w, h, rake)
}

// Two wipers parked along the foot of a windscreen (its middle at y, z).
export function wipers(k: Kit, z: number, y: number, w: number, h: number, rake = 0) {
  const at = (x: number, v: number, o: number): V3 => [x, y + v * Math.cos(rake) + o * Math.sin(rake), z - v * Math.sin(rake) + o * Math.cos(rake)]
  for (const x of [-w * 0.06, w * 0.4]) {
    k.add('black', new CylinderGeometry(0.009, 0.011, 0.014, 12), at(x, -h / 2 - 0.006, 0.014), [Math.PI / 2 - rake, 0, 0])
    tube(k, 'chrome', [at(x, -h / 2 - 0.006, 0.021), at(x - w * 0.1, -h / 2 + 0.03, 0.02), at(x - w * 0.2, -h / 2 + 0.05, 0.017)], 0.0028, 8, 5)
    tube(k, 'black', [at(x - w * 0.02, -h / 2 + 0.03, 0.0145), at(x - w * 0.36, -h / 2 + 0.066, 0.0145)], 0.0042, 4, 5)
  }
}

// A seam (a thin dark line) on a side at x: from (z0, y0) to (z1, y1), straight up or along.
export function seam(k: Kit, sd: number, x: number, z0: number, y0: number, z1: number, y1: number) {
  const l = Math.max(Math.abs(z1 - z0), 0.004)
  const h = Math.max(Math.abs(y1 - y0), 0.004)
  k.add('dark', box(0.004, h, l), [sd * (x + 0.002), (y0 + y1) / 2, (z0 + z1) / 2])
}

// A flat band on a side at x (part), z0..z1, y0..y1.
export function band(k: Kit, part: Part, sd: number, x: number, z0: number, z1: number, y0: number, y1: number, out = 0.003) {
  k.add(part, box(0.004, y1 - y0, z1 - z0), [sd * (x + out), (y0 + y1) / 2, (z0 + z1) / 2])
}

// A band across the back (dir -1) or front (dir 1) at z.
export function endBand(k: Kit, part: Part, dir: 1 | -1, z: number, x0: number, x1: number, y0: number, y1: number, out = 0.003) {
  k.add(part, box(x1 - x0, y1 - y0, 0.004), [(x0 + x1) / 2, (y0 + y1) / 2, z + dir * out])
}

// A light bar on the roof at (y, z): a black base, lenses in a row (each part from `lenses`, left
// to right), chrome end caps.
export function lightBar(k: Kit, y: number, z: number, w: number, lenses: Part[], d = 0.08) {
  k.add('black', rbox(w, 0.02, d, 0.006), [0, y + 0.01, z])
  const n = lenses.length
  const lw = (w - 0.03) / n
  lenses.forEach((p, i) => k.add(p, rbox(lw - 0.006, 0.034, d - 0.012, 0.008), [-w / 2 + 0.015 + lw * (i + 0.5), y + 0.037, z]))
  for (const sd of SIDES) k.add('chrome', rbox(0.012, 0.036, d, 0.004), [sd * (w / 2 - 0.004), y + 0.036, z])
}

// A beacon on a black foot: a round lens (part) at (x, y, z).
export function beacon(k: Kit, x: number, y: number, z: number, part: Part, r = 0.022) {
  k.add('black', new CylinderGeometry(r * 1.15, r * 1.25, 0.012, 14), [x, y + 0.006, z])
  k.add(part, new SphereGeometry(r, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [x, y + 0.011, z], [0, 0, 0], [1, 1.35, 1])
}

// A corner lamp flush on an end (dir) at (x, y, z): a black bezel and its lens.
export function lamp(k: Kit, part: Part, dir: 1 | -1, x: number, y: number, z: number, w: number, h: number) {
  k.add('black', rbox(w + 0.014, h + 0.014, 0.012, 0.005), [x, y, z + dir * 0.002])
  k.add(part, rbox(w, h, 0.008, 0.004), [x, y, z + dir * 0.006])
  // A big headlamp: a chrome rim, two round lenses behind the cover.
  if (part === 'lamp' && w * h > 0.004) {
    const o = z + dir * 0.0075, t = 0.005
    for (const sd of SIDES) k.add('chrome', box(t, h + t, 0.007), [x + sd * (w / 2), y, o])
    for (const v of SIDES) k.add('chrome', box(w + t, t, 0.007), [x, y + v * (h / 2), o])
    const r = Math.min(h * 0.36, w * 0.21)
    for (const sd of SIDES) k.add('chrome', new TorusGeometry(r, r * 0.13, 6, 20), [x + sd * w * 0.24, y, z + dir * 0.0105])
  }
  if (part === 'tail' && w * h > 0.003) k.add('black', box(w > h ? 0.003 : w, w > h ? h : 0.003, 0.004), [x, y, z + dir * 0.0095])
}

// A tall truck mirror on two arms off the cab's side (sd) at x, its head at (y, z).
export function truckMirror(k: Kit, sd: number, x: number, y: number, z: number, out = 0.06, h = 0.13) {
  for (const dy of [-h * 0.35, h * 0.35]) tube(k, 'chrome', [[sd * x, y + dy, z - 0.01], [sd * (x + out * 0.6), y + dy, z + 0.01], [sd * (x + out), y + dy * 0.9, z + 0.01]], 0.005, 8, 6)
  k.add('black', rbox(0.026, h, 0.05, 0.008), [sd * (x + out + 0.008), y, z + 0.012])
  k.add('glass', box(0.03, h - 0.02, 0.004), [sd * (x + out + 0.008), y, z - 0.014])
  k.add('black', rbox(0.024, 0.032, 0.04, 0.007), [sd * (x + out + 0.008), y - h / 2 - 0.022, z + 0.012])
  k.add('glass', box(0.02, 0.022, 0.004), [sd * (x + out + 0.008), y - h / 2 - 0.022, z - 0.0095])
}

// A grille on the front at z: black recess with chrome bars.
export function grille(k: Kit, y: number, z: number, w: number, h: number, bars = 5, frame: Part = 'chrome') {
  k.add(frame, rbox(w + 0.02, h + 0.02, 0.012, 0.008), [0, y, z + 0.002])
  k.add('black', box(w, h, 0.006), [0, y, z + 0.008])
  for (let i = 0; i < bars; i++) k.add('chrome', rbox(w - 0.01, 0.007, 0.006, 0.0025), [0, y - h / 2 + (h / (bars + 1)) * (i + 1), z + 0.01])
  k.add('black', box(0.008, h, 0.008), [0, y, z + 0.011])
  k.add('chrome', new CylinderGeometry(0.017, 0.018, 0.008, 24), [0, y, z + 0.016], [Math.PI / 2, 0, 0])
  k.add('black', disc(0.0125, 24), [0, y, z + 0.0206])
}

// A bumper across an end (dir) at z: a black bar with rubber end caps, optionally steps.
export function bumper(k: Kit, dir: 1 | -1, z: number, y: number, w: number, part: Part = 'black', h = 0.06, d = 0.06) {
  k.add(part, rbox(w, h, d, 0.014), [0, y, z + dir * (d / 2 - 0.01)])
  for (const sd of SIDES) k.add('black', rbox(0.03, h + 0.006, d + 0.006, 0.01), [sd * (w / 2 - 0.012), y, z + dir * (d / 2 - 0.01)])
  // Its rubber strip, and two tow eyes under it.
  const f = z + dir * (d - 0.01)
  if (part !== 'black') k.add('black', rbox(w - 0.07, 0.012, 0.008, 0.003), [0, y, f])
  for (const sd of SIDES) k.add('chrome', new TorusGeometry(0.012, 0.0045, 6, 16), [sd * w * 0.27, y - h / 2 - 0.004, f - dir * 0.018], [0, Math.PI / 2, 0])
}

// A number plate on an end.
export function plate(k: Kit, dir: 1 | -1, y: number, z: number) {
  k.add('black', box(0.12, 0.05, 0.004), [0, y, z + dir * 0.002])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, y, z + dir * 0.004])
}

// A grab handle (a chrome bar) standing up on a side or end at p.
export function grab(k: Kit, p: V3, l = 0.1, along: 'y' | 'z' = 'y') {
  k.add('chrome', new CylinderGeometry(0.006, 0.006, l, 8), p, along === 'z' ? [Math.PI / 2, 0, 0] : [0, 0, 0])
}

// A door handle on a side.
export function handle(k: Kit, sd: number, x: number, z: number, y: number) {
  k.add('black', rbox(0.006, 0.014, 0.05, 0.003), [sd * (x + 0.004), y, z])
  k.add('chrome', rbox(0.006, 0.008, 0.036, 0.002), [sd * (x + 0.007), y, z])
}

// A whitewall: the white band standing a hair proud of a tyre's outer wall (radius r, width w,
// on side sd), its edges turned in so it reads as part of the rubber. Centred on the hub, so it
// rolls and steers with the wheel.
const bands = new Map<string, BufferGeometry>()
export function tyreBand(r: number, w: number, sd: number) {
  const key = `${r}|${w}|${sd}`
  const hit = bands.get(key)
  if (hit) return hit
  const h = w / 2
  // (Outside in: a lathe's faces look out from the side its outline climbs along.)
  const pts = [[0.9, 0.95], [0.885, 1.03], [0.86, 1.045], [0.765, 1.0], [0.75, 0.92]].map(([a, b]) => new Vector2(r * a, h * b))
  const g = new LatheGeometry(pts, 30).rotateZ(Math.PI / 2)
  // (The lathe stands on +y, which that turn lays on -x.)
  const out = sd < 0 ? g : g.rotateY(Math.PI)
  bands.set(key, out)
  return out
}
