import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, flare, grille, headlamp, house, plate, rbox, ring, roundLamp, slot, spare, wells } from './kit'

// Ironside Dune Stomper: a desert prerunner pickup on long-travel suspension. Lifted high, a long
// four-door crew cab with a light bar on its roof, a raised hood with a power bulge, slim lamps
// over a wide black grille, fibreglass flares standing far out, a short bed with a spare
// standing in it, and a cage bar behind the cab. Our own drawing.
export const SHAPE = { body: 0.29, lift: 0.24, cabinZ: 0.13, cabinLen: 0.64, cabinH: 0.27, taper: 0.9, hood: 0.04, drop: 0, nose: 0.03, lamps: 'strip' as const, bed: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.2
  const wz = 1.38 * 0.33
  const fz = 0.69
  const tz = -0.69
  const S = body(k, [
    ring(fz, 0.33, 0.25, 0.47, 0.49, { rt: 0.02, rb: 0.02, pin: 0.006 }),
    ring(0.64, 0.36, 0.24, 0.49, 0.505, { rt: 0.02, pin: 0.006 }),
    ring(0.3, 0.365, 0.24, 0.5, 0.515, { rt: 0.02, pin: 0.006 }),
    ring(-0.2, 0.365, 0.24, 0.5, 0.515, { rt: 0.02, pin: 0.006 }),
    ring(-0.24, 0.362, 0.24, 0.5, 0.515, { rt: 0.02, pin: 0.006 }),
  ], 'paint', 3)
  // The short bed.
  for (const sd of SIDES) k.add('paint', rbox(0.015, 0.22, 0.44, 0.006), [sd * 0.355, 0.37, -0.47])
  k.add('dark', box(0.68, 0.02, 0.425), [0, 0.3, -0.4675])
  k.add('paint', box(0.7, 0.05, 0.44), [0, 0.266, -0.47])
  k.add('paint', rbox(0.7, 0.22, 0.03, 0.01), [0, 0.37, tz + 0.0185], [-0.04, 0, 0])
  spare(k, 0.47, -0.42, 0.15)
  // Frame rails under the cab and bed.
  for (const sd of SIDES) k.add('black', box(0.05, 0.035, 1.28), [sd * 0.2, 0.248, -0.02])
  const well = wells(k, S, wz, r, r * 1.12, [wz])
  for (const z of [wz, -wz]) flare(k, h, 'black', 0.379, r - 0.004, z, r * 1.3, 0.054)
  house(k, h, { zf: 0.24, rf: 0.17, rr: -0.18, zb: -0.22, base: 0.515, wb: 0.34, wr: 0.315, top: 0.77, sag: 0.004 })
  cabin(k, h, { seatY: 0.33, seatZ: 0.06, dashZ: 0.2, dashY: 0.5 })
  // Light bar on the roof, a cage hoop behind the cab.
  if (!fit.spoiler) {
    k.add('black', rbox(0.56, 0.04, 0.05, 0.012), [0, 0.8, 0.12])
    for (let i = -3; i <= 3; i++) k.add('lamp', box(0.06, 0.024, 0.004), [i * 0.075, 0.8, 0.146])
  }
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.3, 0.5, -0.27], [sd * 0.28, 0.74, -0.24], 0.025)
  h.bar(k, 'black', [-0.28, 0.74, -0.24], [0.28, 0.74, -0.24], 0.025)
  if (!fit.hood) k.add('paint', rbox(0.3, 0.035, 0.34, 0.015), [0, 0.52, 0.48])
  // Nose: slim lamps over a wide black grille, a skid plate below.
  for (const sd of SIDES) headlamp(k, sd * 0.24, 0.44, fz + 0.002, 0.16, 0.04, { n: 1 })
  grille(k, 0, 0.37, fz, 0.56, 0.08, 3, false, 'dark')
  if (!fit.kit) {
    k.add('dark', rbox(0.5, 0.03, 0.14, 0.01), [0, 0.24, fz - 0.02], [0.4, 0, 0])
    for (const sd of SIDES) roundLamp(k, sd * 0.18, 0.3, fz + 0.012, 0.025, 1, 'lamp', 'black')
  }
  plate(k, 0.31, fz + 0.002, 1)
  for (const sd of SIDES) slot(k, 'tail', sd * 0.32, 0.4, tz - 0.001, 0.04, 0.1, -1)
  plate(k, 0.34, tz - 0.002, -1)
  dress(k, h, S, { cowl: [0.24, 0.515, 0.6], doors: [0.21, -0.17, 0.26, 0.5], rep: [0.32, 0.46], badge: [0.44, fz, 0.45, tz] })
  brakes(k, h, well, wz, r)
  h.brakes(k, 0.315, -wz, r, 0.14)
}
