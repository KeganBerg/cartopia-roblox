// Shared drawing helpers for the Roblox port's own car bodies (tools/carbodies). apply.mjs copies
// this folder into the web game's src/scene/carBodies/, so these files import the web game's own
// car parts (exoticCars.ts, loft.ts) and draw the same way its exotics and pack cars do: one
// lofted paint body with crisp creases, a lofted glass house, black wells, lamps and trim.
// Every shape here is our own drawing.
import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell, glassRing, greenhouse, plane, rbox } from '../exoticCars'
import type { ExoticHelpers } from '../exoticCars'

export type V3 = [number, number, number]
export const SIDES = [-1, 1] as const
export { Loft, Surface, box, disc, plane, rbox }

// A body half ring at z: bottom yb, upright side wall of half width w up to the shoulder ysh,
// then in over the top edge to the top yt. rb/rt round the bottom and top corners, pin draws the
// top edge in from the wall (tumblehome), crown lifts the middle of the top above its edge.
// 9 points; point 4 is the shoulder crease, the wall runs from point 3 to it.
export type RingOpts = { rb?: number; rt?: number; pin?: number; crown?: number; soft?: boolean }
export function ring(z: number, w: number, yb: number, ysh: number, yt: number, o: RingOpts = {}): Section {
  const rb = o.rb ?? 0.03
  const rt = Math.min(o.rt ?? 0.03, Math.max(0.004, (yt - ysh) * 0.9 + 0.004))
  const pin = o.pin ?? 0.01
  const hard = !o.soft
  const ys = Math.min(ysh, yt - 0.004)
  const pts: Pt[] = [
    [0, yb],
    [w - rb, yb],
    [w - rb * 0.29, yb + rb * 0.29],
    [w, yb + rb],
    [w, ys, hard],
    [w - pin * 0.55, ys + (yt - ys) * 0.55],
    [w - pin - rt * 0.45, yt - rt * 0.1],
    [w - pin - rt, yt],
    [0, yt + (o.crown ?? 0)],
  ]
  return { z, pts }
}

// How far out the side wall stands round z (the widest the drawn mesh gets within span of z:
// the mesh runs straight between its rings, so it can stand a touch past the smooth section).
export function wallAt(S: Surface, z: number, span = 0.03) {
  let x = 0
  for (let i = -4; i <= 4; i++) x = Math.max(x, S.side(z + (i / 4) * span))
  return x + 0.001
}

// The drawn body's triangles (cached per Surface), for finding where its faces really are.
const meshes = new WeakMap<Surface, ArrayLike<number>>()
function meshOf(S: Surface) {
  let m = meshes.get(S)
  if (!m) {
    const g = S.loft.geometry({ capFront: true, capBack: true })
    m = (g.index ? g.toNonIndexed() : g).getAttribute('position').array
    meshes.set(S, m)
  }
  return m
}
// The outermost hit of the body along axis c (0 x, 2 z), from the dir side, at the point whose
// other two coords are (u, v) (y and z for x, x and y for z). -Infinity on a miss.
function cast(S: Surface, c: 0 | 2, dir: 1 | -1, u: number, v: number) {
  const p = meshOf(S)
  const [a, b] = c === 0 ? [1, 2] : [0, 1]
  let best = -Infinity
  for (let t = 0; t + 8 < p.length; t += 9) {
    const ax = p[t + a], ay = p[t + b], bx = p[t + 3 + a], by = p[t + 3 + b], cx = p[t + 6 + a], cy = p[t + 6 + b]
    const d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if (Math.abs(d) < 1e-12) continue
    const l1 = ((by - cy) * (u - cx) + (cx - bx) * (v - cy)) / d
    const l2 = ((cy - ay) * (u - cx) + (ax - cx) * (v - cy)) / d
    const l3 = 1 - l1 - l2
    if (l1 < -1e-6 || l2 < -1e-6 || l3 < -1e-6) continue
    const w = (l1 * p[t + c] + l2 * p[t + 3 + c] + l3 * p[t + 6 + c]) * dir
    if (w > best) best = w
  }
  return best === -Infinity ? best : best * dir
}
// How far forward (dir 1) or back (dir -1) the body's face reaches over the patch x0..x1, y0..y1:
// a flat part standing at this z (plus its own gap) is clear of the body all over.
export function faceZ(S: Surface, dir: 1 | -1, x0: number, x1: number, y0: number, y1: number) {
  let z = -Infinity
  for (let i = 0; i <= 4; i++) for (let j = 0; j <= 3; j++) {
    const w = cast(S, 2, dir, x0 + ((x1 - x0) * i) / 4, y0 + ((y1 - y0) * j) / 3)
    if (w !== -Infinity) z = Math.max(z, w * dir)
  }
  return z * dir
}
// faceZ over a w x h patch centred on (x, y).
export const nose = (S: Surface, x: number, y: number, w: number, h: number, dir: 1 | -1 = 1) => faceZ(S, dir, x - w / 2, x + w / 2, y - h / 2, y + h / 2)
// How far out the body's side reaches over the patch z0..z1, y0..y1 (the right side; mirror it).
export function faceX(S: Surface, z0: number, z1: number, y0: number, y1: number) {
  let x = -Infinity
  for (let i = 0; i <= 6; i++) for (let j = 0; j <= 3; j++) x = Math.max(x, cast(S, 0, 1, y0 + ((y1 - y0) * j) / 3, z0 + ((z1 - z0) * i) / 6))
  return x
}

// A trim strip along both sides at height y (ht tall, t thick) from z0 (front) back to z1,
// standing just clear of the side wall and broken round the wheel arches (axles at ±wz, wells
// of radius R round a tyre of radius r) so it never runs over a well.
export function sideStrip(k: Kit, S: Surface, part: Part, y: number, ht: number, z0: number, z1: number, wz: number, r: number, t = 0.006, R = r * 1.3) {
  let segs: [number, number][] = [[z1, z0]]
  for (const a of [wz, -wz]) {
    const dy = Math.max(0, y - ht / 2 - r)
    if (dy >= R) continue
    const half = Math.sqrt(R * R - dy * dy)
    segs = segs.flatMap(([lo, hi]): [number, number][] => [[lo, Math.min(hi, a - half)], [Math.max(lo, a + half), hi]]).filter(([lo, hi]) => hi - lo > 0.03)
  }
  for (const [lo, hi] of segs) {
    const x = faceX(S, lo, hi, y - ht / 2, y + ht / 2) + t / 2 + 0.0005
    for (const sd of SIDES) k.add(part, box(t, ht, hi - lo), [sd * x, y, (lo + hi) / 2])
  }
}

// A lofted body (paint by default), both ends capped, and its Surface for laying parts on.
export function body(k: Kit, keys: Section[], part: Part = 'paint', steps = 5) {
  const loft = new Loft(keys, steps)
  k.add(part, loft.geometry({ capFront: true, capBack: true }))
  return new Surface(k, loft, 6, 4)
}

// Black wheel wells with a dark lip round all four tyres, square to the car at the body side.
// Returns where each well stands (x at an axle's z), for the brakes behind it.
// out: how far past the widest side round the arch the well stands (more where panels lie on it).
export function wells(k: Kit, S: Surface, wz: number, r: number, R = r * 1.16, axles: number[] = [wz, -wz], out = 0.005) {
  const at = (zz: number) => {
    let x = 0
    for (let i = -30; i <= 30; i++) x = Math.max(x, S.side(zz + (i / 30) * R))
    return x + out
  }
  for (const zz of axles) flatWell(k, S, zz, r - 0.004, R, r, at(zz))
  return at
}

// Brakes behind the wheels, tucked just inside the black well.
export function brakes(k: Kit, h: ExoticHelpers, x: number | ((z: number) => number), wz: number, r: number) {
  h.brakes(k, typeof x === 'number' ? x - 0.02 : (z) => x(z) - 0.025, wz, r, 0.14)
}

// A glass house from its side profile: the windshield from its foot zf (at the belt) up to the
// roof's front edge rf, the roof back to rr, the back glass down to its foot zb. base: belt
// height, wb: half width at the belt, wr: at the roof, top: roof height, sag: how far the roof's
// ends sit below its middle. Mirrors at the windshield foot. Returns the loft.
export type House = { zf: number; rf: number; rr: number; zb: number; base: number; wb: number; wr: number; top: number; sag?: number; mirror?: number; part?: Part; noRoof?: boolean; tb?: number; roofTo?: number; roofFrom?: number; roofPart?: Part }
export function house(k: Kit, h: ExoticHelpers, o: House) {
  const sag = o.sag ?? 0.008
  const keys: Section[] = []
  const tb = o.tb ?? o.base
  const at = (z: number, yt: number, wr: number) => keys.push(glassRing(z, o.wb, o.base + (tb - o.base) * ((o.zf - z) / (o.zf - o.zb)), wr, yt))
  // Windshield, in three steps so it curves a touch.
  at(o.zf, o.base + 0.02, o.wb - 0.012)
  at(o.zf + (o.rf - o.zf) * 0.5, o.base + (o.top - sag - o.base) * 0.56, o.wb + (o.wr - o.wb) * 0.5)
  at(o.rf, o.top - sag, o.wr)
  at((o.rf + o.rr) / 2, o.top, o.wr)
  at(o.rr, o.top - sag, o.wr)
  at(o.rr + (o.zb - o.rr) * 0.5, tb + (o.top - sag - tb) * 0.52, o.wb + (o.wr - o.wb) * 0.45)
  at(o.zb, tb + 0.02, o.wb - 0.014)
  const glass = new Loft(keys, 4)
  k.add(o.part ?? 'glass', glass.geometry({ capFront: true, capBack: true }))
  if (!o.noRoof) {
    const pz = o.rf + (o.zf - o.rf) * 0.02
    greenhouse(k, h, glass, { roof: [o.roofFrom ?? o.rf + 0.01, o.roofTo ?? o.rr - 0.01], pillar: [o.zf - 0.005, pz], belt: [o.zf - 0.01, o.zb + 0.01], mirror: [o.mirror ?? o.zf - 0.03, o.wb + 0.005, o.base + 0.03], roofPart: o.roofPart })
  }
  return glass
}

// Upright window posts (B/C pillars) down the glass house's sides at each z, black.
export function posts(k: Kit, h: ExoticHelpers, glass: Loft, zs: number[], part: Part = 'black', t = 0.018) {
  for (const z of zs) {
    const p = glass.near(z).pts
    for (const sd of SIDES) h.bar(k, part, [sd * (p[1][0] + 0.004), p[1][1] + 0.004, z], [sd * (p[2][0] + 0.004), p[2][1] + 0.006, z], t)
  }
}

// Two seats, a dash with a lit screen and a steering wheel.
export function cabin(k: Kit, h: ExoticHelpers, o: { seatY: number; seatZ: number; dashZ: number; dashY: number; x?: number; w?: number; back?: number }) {
  const x = o.x ?? 0.13
  for (const sx of [-x, x]) h.seat(k, sx, o.seatY, o.seatZ, o.w ?? 0.15, o.back ?? 0.15)
  k.add('dash', rbox(0.5, 0.05, 0.09, 0.02), [0, o.dashY, o.dashZ])
  k.add('display', box(0.06, 0.035, 0.004), [0, o.dashY + 0.02, o.dashZ - 0.05], [-0.4, 0, 0])
  h.steering(k, x, o.dashY + 0.02, o.dashZ - 0.1)
}

// A round lamp facing forward (dir 1) or back (dir -1): a black bucket, a chrome ring and the lens.
export function roundLamp(k: Kit, x: number, y: number, z: number, r: number, dir: 1 | -1, lens: Part = 'lamp', ring: Part = 'chrome') {
  const turn: V3 = [Math.PI / 2, 0, 0]
  k.add('black', new CylinderGeometry(r * 1.12, r * 1.12, 0.012, 16), [x, y, z - dir * 0.004], turn)
  k.add(ring, new TorusGeometry(r * 1.02, r * 0.14, 5, 16), [x, y, z + dir * 0.004])
  k.add(lens, disc(r * 0.92, 16), [x, y, z + dir * 0.006], [0, dir < 0 ? Math.PI : 0, 0])
}

// A flat lamp (a slab of lens) facing forward or back, in a thin black frame.
export function slot(k: Kit, part: Part, x: number, y: number, z: number, w: number, h: number, dir: 1 | -1, frame = true) {
  if (frame) k.add('black', box(w + 0.012, h + 0.012, 0.004), [x, y, z + dir * 0.001])
  k.add(part, box(w, h, 0.006), [x, y, z + dir * 0.004])
}

// A grille: a black panel with n bars across (horizontal) or up (vertical) in `bars`.
export function grille(k: Kit, x: number, y: number, z: number, w: number, h: number, n: number, vertical = false, bars: Part = 'chrome', dir: 1 | -1 = 1) {
  k.add('black', box(w, h, 0.006), [x, y, z + dir * 0.002])
  for (let i = 0; i < n; i++) {
    const t = (i + 0.5) / n - 0.5
    if (vertical) k.add(bars, box(0.007, h - 0.008, 0.006), [x + t * (w - 0.01), y, z + dir * 0.006])
    else k.add(bars, box(w - 0.01, 0.006, 0.006), [x, y + t * (h - 0.01), z + dir * 0.006])
  }
}

// A bumper bar across the car at (y, z): chrome or black, wrapping a little round the corners.
export function bumper(k: Kit, part: Part, w: number, y: number, z: number, h = 0.04, d = 0.05) {
  k.add(part, rbox(w, h, d, Math.min(h, d) * 0.45), [0, y, z])
}

// A pipe tip pointing back at (x, y, z).
// Where a tailpipe ends: a little further out with a body kit, so its mouth clears the kit's valance.
export const tip = (fit: { kit?: string }, z: number) => (fit.kit ? z - 0.012 : z)
export function pipe(k: Kit, x: number, y: number, z: number, r: number, l = 0.05) {
  k.add('chrome', new CylinderGeometry(r, r, l, 14), [x, y, z], [Math.PI / 2, 0, 0])
  k.add('black', disc(r * 0.78, 14), [x, y, z - l / 2 - 0.0005], [0, Math.PI, 0])
}

// A number plate on the front (dir 1) or back (dir -1) at height y, with its characters.
export function plate(k: Kit, y: number, z: number, dir: 1 | -1) {
  const turn: V3 = [0, dir < 0 ? Math.PI : 0, 0]
  k.add('black', box(0.12, 0.045, 0.004), [0, y, z + dir * 0.002])
  k.add('chrome', box(0.11, 0.035, 0.004), [0, y, z + dir * 0.004])
  for (const x of [-0.032, 0, 0.032]) k.add('dark', plane(0.018, 0.016), [x, y, z + dir * 0.0085], turn)
}

// A half dome (a bubble, a light pod) at p with radii sc.
export function dome(k: Kit, part: Part, p: V3, sc: V3) {
  k.add(part, new SphereGeometry(1, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), p, [0, 0, 0], sc)
}

// A spare tyre standing on the back face at z (facing back), centre height y.
export function spare(k: Kit, y: number, z: number, r: number) {
  k.add('black', new CylinderGeometry(r, r, 0.07, 18), [0, y, z - 0.035], [Math.PI / 2, 0, 0])
  k.add('chrome', new CylinderGeometry(r * 0.55, r * 0.55, 0.074, 14), [0, y, z - 0.035], [Math.PI / 2, 0, 0])
}

// Racing stripes (drawn only when the player paints them on): two bands lying along the top
// surface from z0 back to z1, `gap` apart, in short pieces so they follow its curve.
export function stripes(k: Kit, S: Surface, z0: number, z1: number, gap = 0.05, w = 0.045, n = Math.max(8, Math.ceil((z0 - z1) / 0.035))) {
  const seg = (z0 - z1) / n
  for (let i = 0; i < n; i++) {
    const z = z0 - seg * (i + 0.5)
    for (const sd of SIDES) S.top('stripe', box(w, seg + 0.002, 0.002), sd * gap, z, 0.003)
  }
}

// A bar (round-edged) from a to b, of thickness t.
export function rod(h: ExoticHelpers, k: Kit, part: Part, a: V3, b: V3, t: number) { h.bar(k, part, a, b, t) }

// A wheel-arch lip (a flare) round the top of a wheel at (x, z): `n` straight pieces on a half
// circle of radius R, standing w out from the body side.
export function flare(k: Kit, h: ExoticHelpers, part: Part, x: number, y: number, z: number, R: number, t = 0.03, n = 7) {
  for (const sd of SIDES) for (let i = 0; i < n; i++) {
    const a0 = (i / n) * Math.PI, a1 = ((i + 1) / n) * Math.PI
    h.bar(k, part, [sd * x, y + Math.sin(a0) * R, z + Math.cos(a0) * R], [sd * x, y + Math.sin(a1) * R, z + Math.cos(a1) * R], t)
  }
}

// A gold bird with spread wings lying on the hood at z (laid on the body's top surface).
export function chevron(S: Surface, z: number) {
  for (const sd of SIDES) {
    S.top('amber', plane(0.03, 0.17), sd * 0.07, z, 0.0065, sd * (Math.PI / 2 - 0.45))
    S.top('amber', plane(0.022, 0.1), sd * 0.1, z - 0.045, 0.0065, sd * (Math.PI / 2 - 0.25))
  }
  S.top('amber', disc(0.025, 10), 0, z + 0.02, 0.009)
}

// A white racing disc with a black number one on each side wall at (y, z).
export function roundel(k: Kit, S: Surface, y: number, z: number) {
  for (const sd of SIDES) {
    const x = sd * (faceX(S, z - 0.06, z + 0.06, y - 0.06, y + 0.06) + 0.006)
    k.add('lamp', disc(0.06, 18), [x, y, z], [0, (sd * Math.PI) / 2, 0])
    k.add('black', plane(0.014, 0.065), [x + sd * 0.0025, y, z], [0, (sd * Math.PI) / 2, 0])
    k.add('black', plane(0.012, 0.024), [x + sd * 0.0025, y + 0.025, z + sd * 0.008], [0, (sd * Math.PI) / 2, 0.6 * sd])
  }
}

// An open car's windscreen: a raked pane of glass of width w and height ht standing on the cowl
// at (y, z), leaning back by rake (radians), in a frame of `part`.
export function screen(k: Kit, h: ExoticHelpers, y: number, z: number, w: number, ht: number, rake = 0.5, part: Part = 'black') {
  const dz = Math.sin(rake) * ht, dy = Math.cos(rake) * ht
  k.add('glass', box(w, ht, 0.006), [0, y + dy / 2, z - dz / 2], [-rake, 0, 0])
  for (const sd of SIDES) h.bar(k, part, [sd * w / 2, y, z], [sd * w / 2, y + dy, z - dz], 0.012)
  h.bar(k, part, [-w / 2, y + dy, z - dz], [w / 2, y + dy, z - dz], 0.012)
}

// A hoop (roll bar) behind a seat at x: two legs from the deck at (y, z) up ht, and the top.
export function hoop(k: Kit, h: ExoticHelpers, part: Part, x: number, w: number, y: number, z: number, ht: number) {
  for (const sd of SIDES) h.bar(k, part, [x + sd * w / 2, y, z], [x + sd * w / 2, y + ht, z - 0.02], 0.016)
  h.bar(k, part, [x - w / 2, y + ht, z - 0.02], [x + w / 2, y + ht, z - 0.02], 0.016)
}

// A headlamp unit: a black housing w by ht at (x, y) on the face at z (dir 1 forward), with one
// or two round projectors in it and an amber strip along its bottom. tilt turns it in its plane.
export function headlamp(k: Kit, x: number, y: number, z: number, w: number, ht: number, o: { n?: 1 | 2; tilt?: number; dir?: 1 | -1; amber?: boolean } = {}) {
  const dir = o.dir ?? 1
  const rz = o.tilt ?? 0
  const n = o.n ?? 2
  k.add('black', rbox(w, ht, 0.012, Math.min(w, ht) * 0.25), [x, y, z], [0, 0, rz])
  const r = Math.min(ht * 0.34, w / (n * 2.6))
  for (let i = 0; i < n; i++) {
    const t = n === 1 ? 0 : (i - 0.5) * w * 0.48
    const px = x + Math.cos(rz) * t, py = y + Math.sin(rz) * t + (o.amber === false ? 0 : ht * 0.08)
    k.add('chrome', new TorusGeometry(r * 1.05, r * 0.18, 5, 14), [px, py, z + dir * 0.006])
    k.add('lamp', disc(r, 14), [px, py, z + dir * 0.009], [0, dir < 0 ? Math.PI : 0, 0])
  }
  if (o.amber !== false) k.add('amber', box(w * 0.86, ht * 0.16, 0.004), [x, y - ht * 0.36, z + dir * 0.006], [0, 0, rz])
}

// A tail lamp unit on the back face at z: a black frame, a red lamp, a white reverse lamp and
// an amber blinker side by side (out = the side away from the middle).
export function taillamp(k: Kit, x: number, y: number, z: number, w: number, ht: number) {
  const sd = Math.sign(x) || 1
  k.add('black', rbox(w + 0.012, ht + 0.012, 0.01, 0.004), [x, y, z - 0.003])
  k.add('tail', box(w * 0.6, ht, 0.006), [x + sd * w * 0.2, y, z - 0.008])
  k.add('lamp', box(w * 0.18, ht * 0.7, 0.006), [x - sd * w * 0.2, y, z - 0.008])
  k.add('amber', box(w * 0.18, ht * 0.7, 0.006), [x - sd * w * 0.4 + sd * 0.003, y, z - 0.008])
}

// The small things every road car has, laid on its own body:
//   cowl: [z, y] of the windshield foot (a louvred black vent and two wipers on the glass)
//   doors: front and back seam z of the doors, sill and shoulder heights [y0, y1] (seams, handles)
//   rep: z of the amber side repeater on the front wing, at height repY
//   badge: [front y, front z, back y, back z]
//   antenna: [x, y, z] its foot
//   brake: [y, z] a third brake light at the top of the back glass
export type Dress = { cowl?: [number, number, number]; doors?: [number, number, number, number]; rep?: [number, number]; badge?: [number, number, number, number]; antenna?: V3; brake?: [number, number]; gas?: [number, number] }
export function dress(k: Kit, h: ExoticHelpers, S: Surface, o: Dress) {
  if (o.cowl) {
    const [z, y, w] = o.cowl
    k.add('black', box(w, 0.012, 0.035), [0, y + 0.0085, z + 0.02])
    for (let i = -5; i <= 5; i++) k.add('dark', box(0.012, 0.012, 0.043), [i * (w / 12), y + 0.0105, z + 0.02])
    for (const sd of SIDES) h.bar(k, 'black', [sd * w * 0.36, y + 0.012, z + 0.012], [sd * w * 0.36 - w * 0.3, y + 0.016, z - 0.004], 0.007)
  }
  if (o.doors) {
    const [zf, zb, y0, y1] = o.doors
    for (const sd of SIDES) {
      for (const z of [zf, zb]) {
        // Kept above where a body kit's skirts bolt on, standing clear of the side all the way up.
        const lo = Math.max(y0 + 0.01, S.loft.near(z).pts[0][1] + 0.09), hi = y1 - 0.01
        if (hi - lo < 0.04) continue
        k.add('dark', box(0.002, hi - lo, 0.004), [sd * (faceX(S, z - 0.003, z + 0.003, lo, hi) + 0.0025), (lo + hi) / 2, z])
      }
      const hz = zb + 0.05
      k.add('chrome', rbox(0.008, 0.012, 0.045, 0.004), [sd * (faceX(S, hz - 0.0225, hz + 0.0225, y1 - 0.041, y1 - 0.029) + 0.0045), y1 - 0.035, hz])
    }
  }
  if (o.rep) for (const sd of SIDES) k.add('amber', rbox(0.006, 0.012, 0.028, 0.004), [sd * (faceX(S, o.rep[0] - 0.014, o.rep[0] + 0.014, o.rep[1] - 0.006, o.rep[1] + 0.006) + 0.0035), o.rep[1], o.rep[0]])
  if (o.badge) {
    const [fy, fz, by, bz] = o.badge
    k.add('chrome', disc(0.018, 12), [0, fy, fz + 0.013])
    k.add('chrome', box(0.07, 0.012, 0.006), [0, by, bz - 0.004])
  }
  if (o.antenna) h.bar(k, 'black', o.antenna, [o.antenna[0], o.antenna[1] + 0.14, o.antenna[2] - 0.06], 0.005)
  if (o.brake) k.add('tail', box(0.1, 0.012, 0.01), [0, o.brake[0], o.brake[1]])
  if (o.gas) k.add('dark', disc(0.022, 12), [-(faceX(S, o.gas[0] - 0.022, o.gas[0] + 0.022, o.gas[1] - 0.022, o.gas[1] + 0.022) + 0.003), o.gas[1], o.gas[0]], [0, -Math.PI / 2, 0])
}

// A lofted pod (a separate fender, a wheel pod) through sections drawn round x = 0, set at x.
export function pod(k: Kit, keys: Section[], x: number, part: Part = 'paint', steps = 4) {
  k.add(part, new Loft(keys, steps).geometry({ capFront: true, capBack: true }), [x, 0, 0])
}
