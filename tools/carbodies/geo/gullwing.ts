import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, stripes, tip, wells } from './kit'

// Silver Wing 300: a fifties gullwing coupe. A long hood with two power bulges, a wide low
// grille with one chrome bar and a big round badge, round lamps standing in the front wings,
// chrome eyebrows over every arch, a small domed cabin with gull doors hinged in the roof, and
// a long rounded tail with tall lamps. Our own drawing.
export const SHAPE = { body: 0.22, cabinZ: -0.17, cabinLen: 0.5, cabinH: 0.2, taper: 0.4, fastback: 0.6, hood: 0.03, drop: 0.025, nose: 0.1 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.26 * 0.33
  const fz = 0.63
  const tz = -0.63
  const S = body(k, [
    ring(fz, 0.27, 0.11, 0.18, 0.21, { rt: 0.05, rb: 0.04, soft: true }),
    ring(0.58, 0.32, 0.095, 0.25, 0.27, { rt: 0.05, soft: true }),
    ring(0.42, 0.36, 0.09, 0.32, 0.335, { rt: 0.045, soft: true, crown: -0.03 }),
    ring(0.15, 0.35, 0.09, 0.315, 0.33, { rt: 0.045, soft: true, crown: -0.02 }),
    ring(-0.15, 0.345, 0.09, 0.31, 0.33, { rt: 0.04, soft: true }),
    ring(-0.42, 0.355, 0.09, 0.315, 0.335, { rt: 0.045, soft: true }),
    ring(-0.58, 0.33, 0.1, 0.3, 0.32, { rt: 0.045, soft: true }),
    ring(tz, 0.29, 0.12, 0.27, 0.29, { rt: 0.04, rb: 0.04, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.58, 0.1)
  const glass = house(k, h, { zf: 0.08, rf: -0.06, rr: -0.27, zb: -0.5, base: 0.32, tb: 0.325, wb: 0.29, wr: 0.235, top: 0.52, sag: 0.015 })
  cabin(k, h, { seatY: 0.13, seatZ: -0.17, dashZ: 0.03, dashY: 0.3 })
  // The gull doors' seam down the middle of the roof.
  k.add('dark', box(0.004, 0.003, 0.2), [0.0, 0.531, -0.17])
  void glass
  // Hood bulges, chrome eyebrows over the arches.
  if (!fit.hood) for (const sd of SIDES) S.top('paint', rbox(0.06, 0.26, 0.016, 0.006), sd * 0.1, 0.33, 0.004)
  for (const sd of SIDES) for (const z of [wz, -wz]) {
    for (let i = 0; i < 6; i++) {
      const a0 = 0.35 + (i / 6) * 2.44, a1 = 0.35 + ((i + 1) / 6) * 2.44
      const R = r * 1.2
      h.bar(k, 'chrome', [sd * (S.side(z) + 0.004), r + Math.sin(a0) * R, z + Math.cos(a0) * R], [sd * (S.side(z) + 0.004), r + Math.sin(a1) * R, z + Math.cos(a1) * R], 0.012)
    }
  }
  // Nose: a wide low grille with a chrome bar and a big round badge, round lamps in the wings.
  k.add('black', rbox(0.34, 0.07, 0.01, 0.03), [0, 0.17, fz])
  k.add('chrome', box(0.34, 0.01, 0.008), [0, 0.17, fz + 0.0035])
  roundLamp(k, 0, 0.17, fz + 0.008, 0.028, 1, 'chrome', 'chrome')
  for (const sd of SIDES) roundLamp(k, sd * 0.24, 0.24, 0.595, 0.038, 1)
  if (!fit.kit) for (const z of [fz + 0.01, tz - 0.01]) k.add('chrome', rbox(0.6, 0.02, 0.02, 0.009), [0, 0.13, z])
  if (!fit.kit) plate(k, 0.11, nose(S, 0, 0.11, 0.12, 0.045), 1)
  for (const sd of SIDES) k.add('tail', rbox(0.04, 0.09, 0.012, 0.01), [sd * 0.22, 0.24, tz + 0.01])
  plate(k, 0.2, tz - 0.002, -1)
  if (!fit.exhaust) pipe(k, -0.18, 0.11, tip(fit, tz - 0.02), 0.016)
  dress(k, h, S, { cowl: [0.08, 0.32, 0.46], doors: [0.04, -0.24, 0.12, 0.3], badge: [0.25, fz - 0.03, 0.29, tz] })
  brakes(k, h, well, wz, r)
}
