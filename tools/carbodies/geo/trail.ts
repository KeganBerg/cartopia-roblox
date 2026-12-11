import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { headlamp, SIDES, body, box, brakes, cabin, dress, grille, house, plate, rbox, ring, slot, wells } from './kit'

// Ironside Workhorse: a square, honest work pickup. A flat-topped hood with a big chrome grille
// and lamps in square housings, an upright two-door cab, and a long open bed with a tailgate,
// stake pockets and a chrome step bumper. Our own drawing.
export const SHAPE = { body: 0.27, cabinZ: 0.2, cabinLen: 0.4, cabinH: 0.27, taper: 0.88, fastback: 0.1, hood: 0, drop: 0.03, nose: 0.02, bed: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.2
  const wz = 1.38 * 0.33
  const fz = 0.69
  const tz = -0.69
  // Front end and cab: the hood ahead, the cab's lower body behind it, ending at the bed.
  const S = body(k, [
    ring(fz, 0.35, 0.2, 0.43, 0.44, { rt: 0.012, rb: 0.015, pin: 0.004 }),
    ring(0.64, 0.37, 0.19, 0.44, 0.452, { rt: 0.015, pin: 0.004 }),
    ring(0.4, 0.372, 0.19, 0.445, 0.456, { rt: 0.015, pin: 0.004 }),
    ring(0.0, 0.372, 0.19, 0.445, 0.456, { rt: 0.015, pin: 0.004 }),
    ring(-0.04, 0.37, 0.19, 0.445, 0.456, { rt: 0.015, pin: 0.004 }),
  ], 'paint', 3)
  // The bed: two walls, a floor and a tailgate.
  for (const sd of SIDES) k.add('paint', rbox(0.03, 0.25, 0.66, 0.01), [sd * 0.355, 0.33, -0.37])
  k.add('dark', box(0.68, 0.02, 0.62), [0, 0.3, -0.365])
  k.add('paint', rbox(0.7, 0.25, 0.03, 0.01), [0, 0.333, tz + 0.0145], [-0.04, 0, 0])
  k.add('paint', box(0.7, 0.04, 0.66), [0, 0.231, -0.37])
  // Frame rails under the cab and bed.
  for (const sd of SIDES) k.add('black', box(0.05, 0.035, 1.28), [sd * 0.2, 0.1975, -0.02])
  const well = wells(k, S, wz, r, r * 1.12, [wz])
  for (const sd of SIDES) {
    k.add('black', box(0.02, 0.26, 0.26), [sd * 0.375, 0.2, -wz])
    for (const z of [-0.12, -0.36, -0.6]) k.add('black', box(0.012, 0.018, 0.022), [sd * 0.355, 0.452, z])
  }
  house(k, h, { zf: 0.16, rf: 0.12, rr: -0.0, zb: -0.03, base: 0.456, wb: 0.34, wr: 0.322, top: 0.72, sag: 0.004 })
  cabin(k, h, { seatY: 0.27, seatZ: 0.02, dashZ: 0.12, dashY: 0.44 })
  // Nose: a big chrome grille between lamps in square housings.
  for (const sd of SIDES) {
    headlamp(k, sd * 0.255, 0.36, fz + 0.002, 0.14, 0.09, { n: 2 })
  }
  k.add('chrome', box(0.34, 0.12, 0.008), [0, 0.36, fz + 0.002])
  grille(k, 0, 0.36, fz + 0.004, 0.31, 0.1, 4, false, 'chrome')
  if (!fit.kit) {
    k.add('chrome', rbox(0.74, 0.06, 0.05, 0.015), [0, 0.25, fz + 0.023])
    k.add('chrome', rbox(0.74, 0.06, 0.07, 0.015), [0, 0.237, tz - 0.025])
  }
  if (!fit.kit) plate(k, 0.25, fz + 0.048, 1)
  else plate(k, 0.36, fz + 0.014, 1)
  for (const sd of SIDES) slot(k, 'tail', sd * 0.33, 0.38, tz - 0.001, 0.04, 0.1, -1)
  plate(k, 0.3, tz - 0.002, -1)
  // A toolbox across the bed, a step bar along each side.
  k.add('chrome', rbox(0.66, 0.07, 0.1, 0.01), [0, 0.49, -0.1])
  if (!fit.kit) for (const sd of SIDES) k.add('chrome', rbox(0.06, 0.02, 0.44, 0.008), [sd * 0.39, 0.2, 0])
  dress(k, h, S, { cowl: [0.16, 0.456, 0.6], doors: [0.12, -0.03, 0.2, 0.44], rep: [0.3, 0.41], badge: [0.43, 0.69, 0.44, -0.69], antenna: [0.36, 0.46, 0.4] })
  brakes(k, h, well, wz, r)
  h.brakes(k, 0.315, -wz, r, 0.14)
}
