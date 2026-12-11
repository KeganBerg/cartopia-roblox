import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, flare, grille, headlamp, house, pipe, plate, rbox, ring, roundLamp, roundel, slot, stripes, taillamp, tip, wells } from './kit'

// Kodiak Gravel Rex: a nineties rally saloon. Stocky and tall on its springs, a bonnet scoop,
// four round spot lamps on a pod across the nose, wide flares, a door number, mud flaps and a
// tall wing standing on the boot. Our own drawing.
export const SHAPE = { body: 0.25, cabinZ: -0.06, cabinLen: 0.64, cabinH: 0.22, taper: 0.6, fastback: 0.45, hood: 0.03, drop: 0.04, nose: 0.05, scoop: true, wing: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.2 * 0.33
  const fz = 0.6
  const tz = -0.6
  const S = body(k, [
    ring(fz, 0.3, 0.14, 0.28, 0.3, { rt: 0.025, rb: 0.03 }),
    ring(0.55, 0.335, 0.12, 0.31, 0.33, { rt: 0.025 }),
    ring(0.4, 0.345, 0.115, 0.33, 0.345, { rt: 0.025 }),
    ring(0.0, 0.335, 0.115, 0.34, 0.358, { rt: 0.025, pin: 0.012 }),
    ring(-0.4, 0.345, 0.115, 0.345, 0.362, { rt: 0.025 }),
    ring(-0.56, 0.33, 0.12, 0.345, 0.362, { rt: 0.02 }),
    ring(tz, 0.315, 0.135, 0.34, 0.358, { rt: 0.015, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  flare(k, h, 'paint', 0.352, r - 0.004, wz, r * 1.22, 0.03)
  flare(k, h, 'paint', 0.352, r - 0.004, -wz, r * 1.22, 0.03)
  if (!fit.hood) stripes(k, S, 0.58, 0.24)
  house(k, h, { zf: 0.24, rf: 0.07, rr: -0.24, zb: -0.4, base: 0.358, tb: 0.362, wb: 0.305, wr: 0.265, top: 0.58, sag: 0.006 })
  roundel(k, S, 0.23, -0.02)
  cabin(k, h, { seatY: 0.18, seatZ: -0.06, dashZ: 0.15, dashY: 0.35 })
  if (!fit.hood) k.add('black', rbox(0.16, 0.04, 0.12, 0.012), [0, 0.36, 0.38])
  if (!fit.spoiler) {
    for (const sd of SIDES) h.bar(k, 'black', [sd * 0.24, 0.362, -0.52], [sd * 0.24, 0.46, -0.56], 0.02)
    k.add('paint', rbox(0.62, 0.016, 0.11, 0.006), [0, 0.465, -0.565], [0.1, 0, 0])
    for (const sd of SIDES) k.add('paint', box(0.008, 0.06, 0.13), [sd * 0.31, 0.46, -0.565])
  }
  // Nose: slim lamps, a small grille, a pod of four spot lamps across the bumper.
  for (const sd of SIDES) headlamp(k, sd * 0.2, 0.265, fz + 0.002, 0.14, 0.05)
  grille(k, 0, 0.265, fz, 0.16, 0.035, 2, false, 'dark')
  if (!fit.kit) {
    k.add('dark', rbox(0.64, 0.07, 0.04, 0.02), [0, 0.17, fz + 0.012])
    k.add('black', box(0.48, 0.016, 0.02), [0, 0.215, fz + 0.03])
    for (const x of [-0.18, -0.06, 0.06, 0.18]) roundLamp(k, x, 0.245, fz + 0.045, 0.028, 1, 'lamp', 'black')
  }
  if (!fit.kit) plate(k, 0.17, fz + 0.034, 1)
  for (const sd of SIDES) {
    taillamp(k, sd * 0.22, 0.3, tz, 0.13, 0.05)
    k.add('black', box(0.08, 0.1, 0.008), [sd * 0.3, 0.1, -wz - r * 1.1])
  }
  plate(k, 0.3, tz - 0.002, -1)
  if (!fit.kit) k.add('dark', rbox(0.64, 0.07, 0.04, 0.02), [0, 0.17, tz - 0.012])
  if (!fit.exhaust) pipe(k, -0.22, 0.13, tip(fit, tz - 0.035), 0.024)
  if (!fit.spoiler) k.add('black', rbox(0.12, 0.035, 0.1, 0.012), [0, 0.6, -0.05])
  if (!fit.kit) k.add('amber', box(0.025, 0.05, 0.01), [0.22, 0.13, 0.615])
  dress(k, h, S, { cowl: [0.24, 0.358, 0.5], doors: [0.2, -0.18, 0.13, 0.34], rep: [0.21, 0.29], badge: [0.29, 0.6, 0.36, -0.6], antenna: [-0.25, 0.58, -0.2], gas: [-0.38, 0.3] })
  brakes(k, h, well, wz, r)
}
