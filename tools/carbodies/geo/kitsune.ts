import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, pipe, plate, rbox, ring, sideStrip, slot, stripes, tip, wells } from './kit'

// Kazumi Kitsune Drift: a light eighties drift coupe. A long low wedge nose with pop-up lamps
// standing up out of the hood, a thin bumper with a slot of a mouth, the cabin forward under a
// long sloping glass hatch, a lip spoiler and slim tail lamps across a black panel. Our own drawing.
export const SHAPE = { body: 0.2, cabinZ: -0.13, cabinLen: 0.66, cabinH: 0.18, taper: 0.4, fastback: 0.78, hood: 0, drop: 0.035, nose: 0.075 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.26 * 0.33
  const fz = 0.63
  const tz = -0.63
  const S = body(k, [
    ring(fz, 0.31, 0.1, 0.19, 0.205, { rt: 0.02, rb: 0.02 }),
    ring(0.56, 0.345, 0.085, 0.24, 0.255, { rt: 0.02 }),
    ring(0.4, 0.36, 0.085, 0.3, 0.31, { rt: 0.02, crown: -0.015 }),
    ring(0.15, 0.355, 0.085, 0.31, 0.322, { rt: 0.02, pin: 0.01 }),
    ring(-0.2, 0.356, 0.085, 0.318, 0.33, { rt: 0.02, pin: 0.01 }),
    ring(-0.5, 0.356, 0.09, 0.322, 0.336, { rt: 0.018 }),
    ring(tz, 0.336, 0.1, 0.322, 0.34, { rt: 0.012, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.18)
  house(k, h, { zf: 0.17, rf: 0.0, rr: -0.18, zb: -0.58, base: 0.322, tb: 0.336, wb: 0.3, wr: 0.255, top: 0.5, sag: 0.006 })
  cabin(k, h, { seatY: 0.13, seatZ: -0.1, dashZ: 0.1, dashY: 0.3 })
  // Pop-up lamps standing up out of the hood.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.11, 0.05, 0.06, 0.008), [sd * 0.22, 0.27, 0.5])
    k.add('lamp', box(0.09, 0.035, 0.006), [sd * 0.22, 0.27, 0.531])
  }
  k.add('black', box(0.32, 0.022, 0.006), [0, 0.15, fz + 0.002])
  for (const sd of SIDES) slot(k, 'amber', sd * 0.23, 0.155, fz, 0.07, 0.02, 1)
  if (!fit.kit) plate(k, 0.112, fz + 0.002, 1)
  if (!fit.spoiler) k.add('paint', rbox(0.6, 0.012, 0.05, 0.005), [0, 0.35, -0.6], [-0.25, 0, 0])
  k.add('black', box(0.62, 0.06, 0.004), [0, 0.28, tz - 0.001])
  for (const sd of SIDES) slot(k, 'tail', sd * 0.2, 0.28, tz - 0.002, 0.2, 0.04, -1, false)
  plate(k, 0.2, tz - 0.002, -1)
  if (!fit.kit) for (const z of [fz + 0.01, tz - 0.01]) k.add('black', rbox(0.66, 0.035, 0.03, 0.012), [0, 0.12, z])
  if (!fit.exhaust) pipe(k, -0.2, 0.11, tip(fit, tz - 0.03), 0.018)
  sideStrip(k, S, 'lamp', 0.22, 0.012, 0.5, -0.5, wz, r, 0.004)
  if (!fit.kit) k.add('amber', box(0.025, 0.05, 0.01), [-0.18, 0.12, 0.64])
  h.bar(k, 'black', [0, 0.36, -0.57], [0.12, 0.41, -0.52], 0.008)
  dress(k, h, S, { cowl: [0.17, 0.322, 0.5], doors: [0.13, -0.18, 0.1, 0.31], rep: [0.22, 0.25], badge: [0.2, 0.63, 0.32, -0.63], antenna: [-0.3, 0.33, -0.5] })
  brakes(k, h, well, wz, r)
}
