import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, slot, stripes, tip, wells } from './kit'

// Veloce Hyperion: a smooth, round hypercar. Soft swelling wings over all four wheels with
// the body dipping low between them, a teardrop glass canopy, a shark fin down the engine
// cover, slim lamps tucked under the wing tips, canards, a smooth tail with a kicked-up lip and
// a lit strip across it. Our own drawing.
export const SHAPE = { body: 0.21, cabinZ: -0.03, cabinLen: 0.48, cabinH: 0.15, taper: 0.46, fastback: 0.62, hood: 0.02, drop: 0.055, nose: 0.1, spoiler: false, ducktail: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.27, 0.08, 0.12, 0.14, { rt: 0.03, rb: 0.03, soft: true }),
    ring(0.58, 0.34, 0.07, 0.2, 0.22, { rt: 0.04, soft: true, crown: -0.05 }),
    ring(0.42, 0.38, 0.07, 0.3, 0.315, { rt: 0.05, soft: true, crown: -0.1 }),
    ring(0.2, 0.36, 0.07, 0.27, 0.285, { rt: 0.05, soft: true, crown: -0.05 }),
    ring(-0.1, 0.36, 0.07, 0.25, 0.27, { rt: 0.05, soft: true }),
    ring(-0.42, 0.385, 0.07, 0.3, 0.315, { rt: 0.05, soft: true, crown: -0.04 }),
    ring(-0.58, 0.36, 0.08, 0.29, 0.31, { rt: 0.04, soft: true }),
    ring(tz, 0.33, 0.1, 0.28, 0.3, { rt: 0.02, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.58, 0.14, 0.04, 0.035, 5)
  house(k, h, { zf: 0.22, rf: 0.04, rr: -0.12, zb: -0.5, base: 0.235, tb: 0.29, wb: 0.27, wr: 0.2, top: 0.41, sag: 0.02, roofTo: -0.2 })
  cabin(k, h, { seatY: 0.08, seatZ: -0.05, dashZ: 0.14, dashY: 0.22, x: 0.12 })
  k.add('paint', rbox(0.012, 0.06, 0.3, 0.005), [0, 0.38, -0.33], [-0.25, 0, 0])
  // Side intakes ahead of the rear wheels, slim lamps under the wing tips, canards.
  for (const sd of SIDES) {
    k.add('black', rbox(0.012, 0.07, 0.14, 0.02), [sd * 0.362, 0.185, -0.18])
    k.add('black', box(0.11, 0.03, 0.02), [sd * 0.24, 0.19, 0.6], [0.3, sd * -0.35, 0])
    k.add('lamp', box(0.08, 0.012, 0.02), [sd * 0.24, 0.19, 0.624], [0.3, sd * -0.35, 0])
    if (!fit.kit) k.add('black', box(0.06, 0.006, 0.05), [sd * 0.3, 0.12, 0.62], [0, sd * 0.3, sd * 0.15])
  }
  k.add('black', rbox(0.36, 0.04, 0.01, 0.018), [0, 0.105, fz])
  if (!fit.kit) k.add('black', box(0.6, 0.01, 0.06), [0, 0.075, fz - 0.01])
  if (!fit.kit) plate(k, 0.095, Math.max(nose(S, 0, 0.095, 0.12, 0.045), fz + 0.0055), 1)
  if (!fit.spoiler) k.add('paint', rbox(0.6, 0.014, 0.05, 0.006), [0, 0.31, -0.625], [-0.35, 0, 0])
  slot(k, 'tail', 0, 0.26, tz, 0.56, 0.02, -1)
  if (!fit.kit) for (let i = -3; i <= 3; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.19, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.06, 0.15, tip(fit, tz - 0.02), 0.022)
  dress(k, h, S, { cowl: [0.22, 0.235, 0.4], doors: [0.18, -0.12, 0.09, 0.24], badge: [0.14, fz - 0.005, 0.29, tz] })
  brakes(k, h, well, wz, r)
}
