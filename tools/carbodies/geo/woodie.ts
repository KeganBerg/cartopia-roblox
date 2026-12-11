import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, faceX, house, plate, pod, posts, rbox, ring, roundLamp, wells } from './kit'

// Lakeside Woodie Wagon: a forties wood-bodied station wagon. A rounded steel nose with
// separate swelling front fenders and a tall waterfall grille, round lamps faired into the
// fenders, then a long squared wooden body with framed panels and a row of windows, a surfboard
// on the roof and a chrome bumper with guards. Our own drawing.
export const SHAPE = { body: 0.25, cabinZ: -0.16, cabinLen: 0.9, cabinH: 0.25, taper: 0.9, fastback: 0.2, hood: 0, drop: 0.05, nose: 0.05, wood: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.36 * 0.33
  const fz = 0.68
  const tz = -0.68
  // Steel front: a narrow round hood; the wood body from the doors back.
  const S = body(k, [
    ring(fz, 0.2, 0.14, 0.27, 0.31, { rt: 0.05, rb: 0.03, soft: true }),
    ring(0.6, 0.23, 0.12, 0.3, 0.335, { rt: 0.05, soft: true }),
    ring(0.3, 0.26, 0.11, 0.32, 0.35, { rt: 0.045, soft: true }),
    ring(0.24, 0.33, 0.11, 0.33, 0.35, { rt: 0.025 }),
    ring(-0.6, 0.33, 0.11, 0.335, 0.352, { rt: 0.02 }),
    ring(tz, 0.32, 0.12, 0.33, 0.35, { rt: 0.015, rb: 0.02 }),
  ])
  for (const sd of SIDES) pod(k, [
    ring(0.68, 0.05, 0.18, 0.25, 0.27, { rt: 0.04, rb: 0.02, soft: true }),
    ring(0.6, 0.075, 0.15, 0.3, 0.32, { rt: 0.05, soft: true }),
    ring(0.42, 0.085, 0.13, 0.31, 0.33, { rt: 0.05, soft: true }),
    ring(0.28, 0.08, 0.12, 0.26, 0.28, { rt: 0.04, soft: true }),
    ring(0.2, 0.07, 0.11, 0.18, 0.2, { rt: 0.03, soft: true }),
  ], sd * 0.3)
  // The rear well stands out past the wood panels lying on the side.
  const well = wells(k, S, wz, r, r * 1.16, [-wz], 0.0175)
  // The wood: panels framed in lighter strips down each side and across the tailgate.
  for (const sd of SIDES) {
    const wx = faceX(S, -0.63, 0.23, 0.14, 0.34)
    k.add('wood', box(0.006, 0.18, 0.86), [sd * (wx + 0.0035), 0.25, -0.2])
    for (const z of [0.215, -0.06, -0.3, -0.6]) k.add('cream', box(0.01, 0.2, 0.02), [sd * (wx + 0.008), 0.2475, z])
    for (const y of [0.155, 0.335]) k.add('cream', box(0.01, 0.02, 0.87), [sd * (wx + 0.008), y, -0.2])
  }
  k.add('wood', box(0.56, 0.18, 0.006), [0, 0.25, tz - 0.0045])
  const glass = house(k, h, { zf: 0.22, rf: 0.12, rr: -0.62, zb: -0.66, base: 0.352, wb: 0.31, wr: 0.285, top: 0.6, sag: 0.006 })
  posts(k, h, glass, [-0.06, -0.3], 'wood', 0.035)
  cabin(k, h, { seatY: 0.17, seatZ: -0.02, dashZ: 0.17, dashY: 0.34 })
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('black', box(0.016, 0.016, 0.7), [sd * 0.24, 0.625, -0.22])
    k.add('wood', rbox(0.16, 0.022, 0.95, 0.01), [0, 0.645, -0.22])
  }
  // A tall waterfall grille, round lamps faired into the fenders, chrome bumpers with guards.
  k.add('chrome', rbox(0.2, 0.15, 0.01, 0.03), [0, 0.22, fz + 0.002])
  for (let i = -3; i <= 3; i++) k.add('dark', box(0.008, 0.13, 0.006), [i * 0.024, 0.22, fz + 0.007])
  for (const sd of SIDES) roundLamp(k, sd * 0.3, 0.27, 0.66, 0.035, 1)
  if (!fit.kit) for (const z of [fz + 0.03, tz - 0.02]) {
    k.add('chrome', rbox(0.7, 0.035, 0.035, 0.015), [0, 0.14, z])
    for (const sd of SIDES) k.add('chrome', rbox(0.025, 0.08, 0.03, 0.01), [sd * 0.13, 0.16, z + Math.sign(z) * 0.01])
  }
  if (!fit.kit) plate(k, 0.18, fz + 0.05, 1)
  for (const sd of SIDES) roundLamp(k, sd * 0.3, 0.3, tz - 0.003, 0.025, -1, 'tail', 'chrome')
  plate(k, 0.2, tz - 0.006, -1)
  dress(k, h, S, { cowl: [0.22, 0.352, 0.5], badge: [0.31, fz - 0.01, 0.34, tz - 0.006] })
  brakes(k, h, (z) => (z > 0 ? 0.33 : well(z)), wz, r)
}
