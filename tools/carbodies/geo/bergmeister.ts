import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, sideStrip, slot, stripes, tip, wells } from './kit'

// Falke Bergmeister RS: a rear-engined sports car. Upright round lamps at the front of two
// raised wings with the short sloping trunk lid low between them, a small round cabin under a
// long fastback running all the way down to the tail, a louvred engine lid with a ducktail
// lip, wide hips and a lamp bar across the back. Our own drawing.
// A wing's posts stand a touch down into the roof.
export const FRAME = { deck: 0.474 }
export const SHAPE = { body: 0.2, cabinZ: -0.13, cabinLen: 0.72, cabinH: 0.2, taper: 0.4, fastback: 0.68, hood: 0, drop: 0.03, nose: 0.1, ducktail: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.14 * 0.33
  const fz = 0.57
  const tz = -0.57
  const S = body(k, [
    ring(fz, 0.26, 0.1, 0.15, 0.17, { rt: 0.04, rb: 0.04, soft: true }),
    ring(0.52, 0.32, 0.085, 0.24, 0.255, { rt: 0.05, soft: true, crown: -0.04 }),
    ring(0.38, 0.345, 0.08, 0.3, 0.315, { rt: 0.05, soft: true, crown: -0.065 }),
    ring(0.2, 0.34, 0.08, 0.29, 0.305, { rt: 0.045, soft: true, crown: -0.04 }),
    ring(-0.05, 0.335, 0.08, 0.275, 0.29, { rt: 0.04, soft: true }),
    ring(-0.36, 0.36, 0.085, 0.3, 0.315, { rt: 0.05, soft: true }),
    ring(-0.52, 0.34, 0.1, 0.3, 0.32, { rt: 0.04, soft: true }),
    ring(tz, 0.31, 0.12, 0.29, 0.31, { rt: 0.03, rb: 0.04, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.52, 0.12, 0.04, 0.035, 5)
  // A small round cabin, the roof running in one long curve down to the engine lid.
  house(k, h, { zf: 0.12, rf: -0.03, rr: -0.17, zb: -0.47, base: 0.29, tb: 0.31, wb: 0.29, wr: 0.235, top: 0.48, sag: 0.02, roofTo: -0.3 })
  cabin(k, h, { seatY: 0.12, seatZ: -0.12, dashZ: 0.06, dashY: 0.27 })
  // Upright round lamps at the front of the wings.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.1, 0.08, 0.06, 0.035), [sd * 0.24, 0.27, 0.5])
    roundLamp(k, sd * 0.24, 0.275, 0.532, 0.036, 1)
  }
  k.add('black', rbox(0.3, 0.04, 0.01, 0.018), [0, 0.13, fz])
  for (const sd of SIDES) slot(k, 'amber', sd * 0.21, 0.165, nose(S, sd * 0.21, 0.165, 0.062, 0.03), 0.05, 0.018, 1)
  if (!fit.kit) plate(k, 0.16, Math.max(nose(S, 0, 0.16, 0.12, 0.045), fz + 0.0055), 1)
  // Louvres on the engine lid, a ducktail, a lamp bar across the back.
  for (let i = 0; i < 5; i++) S.top('black', box(0.2, 0.008, 0.004), 0, -0.44 - i * 0.02, 0.0045)
  if (!fit.spoiler) k.add('paint', rbox(0.5, 0.016, 0.06, 0.006), [0, 0.33, -0.55], [-0.35, 0, 0])
  slot(k, 'tail', 0, 0.26, tz + 0.01, 0.52, 0.03, -1)
  plate(k, 0.19, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.08, 0.11, tip(fit, tz - 0.02), 0.016)
  if (!fit.kit) sideStrip(k, S, 'lamp', 0.15, 0.014, 0.37, -0.43, wz, r, 0.004)
  dress(k, h, S, { cowl: [0.12, 0.29, 0.44], doors: [0.08, -0.2, 0.1, 0.27], badge: [0.2, fz - 0.01, 0.29, tz + 0.01], gas: [0.3, 0.27] })
  brakes(k, h, well, wz, r)
}
