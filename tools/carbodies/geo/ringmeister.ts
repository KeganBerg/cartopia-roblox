import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, house, pipe, plate, rbox, ring, slot, stripes, taillamp, tip, wells } from './kit'

// Nordwerk Ring V10: a German mid-engined everyday supercar. A crisp, flat-sided body, a big
// single-frame grille between angular lamps with a lit strip, a long arched cabin, a contrast
// side blade behind the doors, a glass engine cover, a lip on the tail and a slatted diffuser.
// Our own drawing.
export const SHAPE = { body: 0.17, cabinZ: -0.08, cabinLen: 0.58, cabinH: 0.17, taper: 0.6, fastback: 0.48, hood: 0.02, drop: 0.015, nose: 0.05, lamps: 'housing' as const }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.33, 0.08, 0.2, 0.215, { rt: 0.015, rb: 0.02 }),
    ring(0.58, 0.37, 0.07, 0.25, 0.265, { rt: 0.015, crown: -0.01 }),
    ring(0.42, 0.38, 0.07, 0.3, 0.312, { rt: 0.015, crown: -0.035 }),
    ring(0.1, 0.375, 0.07, 0.29, 0.305, { rt: 0.015, pin: 0.01 }),
    ring(-0.42, 0.38, 0.07, 0.3, 0.315, { rt: 0.015 }),
    ring(-0.6, 0.37, 0.075, 0.3, 0.318, { rt: 0.01 }),
    ring(tz, 0.36, 0.09, 0.3, 0.318, { rt: 0.008, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.2)
  house(k, h, { zf: 0.24, rf: 0.07, rr: -0.27, zb: -0.38, base: 0.305, tb: 0.312, wb: 0.3, wr: 0.255, top: 0.455, sag: 0.01 })
  cabin(k, h, { seatY: 0.11, seatZ: -0.08, dashZ: 0.14, dashY: 0.27 })
  // Glass engine cover with the engine under it, side blades.
  k.add('glass', rbox(0.36, 0.008, 0.2, 0.004), [0, 0.322, -0.47])
  k.add('dash', box(0.3, 0.03, 0.16), [0, 0.3, -0.47])
  for (const sd of SIDES) k.add('dark', rbox(0.012, 0.15, 0.06, 0.006), [sd * 0.38, 0.225, -0.22])
  // Big single-frame grille, angular lamps with a lit strip.
  k.add('chrome', rbox(0.25, 0.1, 0.01, 0.02), [0, 0.15, fz + 0.002])
  grille(k, 0, 0.15, fz + 0.006, 0.22, 0.08, 4, false, 'dark')
  for (const sd of SIDES) {
    k.add('black', box(0.14, 0.04, 0.008), [sd * 0.24, 0.185, fz + 0.002], [0, 0, sd * 0.1])
    k.add('lamp', box(0.13, 0.008, 0.006), [sd * 0.24, 0.175, fz + 0.007], [0, 0, sd * 0.1])
    k.add('lamp', rbox(0.035, 0.025, 0.006, 0.01), [sd * 0.27, 0.19, fz + 0.007])
  }
  if (!fit.kit) k.add('black', box(0.66, 0.01, 0.06), [0, 0.075, fz - 0.01])
  if (!fit.kit) plate(k, 0.09, fz + 0.007, 1)
  for (const sd of SIDES) taillamp(k, sd * 0.24, 0.27, tz, 0.16, 0.04)
  if (!fit.spoiler) k.add('paint', rbox(0.6, 0.012, 0.04, 0.005), [0, 0.322, -0.625], [-0.3, 0, 0])
  if (!fit.kit) for (let i = -3; i <= 3; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.2, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.25, 0.12, tip(fit, tz - 0.02), 0.022)
  dress(k, h, S, { cowl: fit.hood ? undefined : [0.22, 0.305, 0.46], doors: [0.18, -0.16, 0.09, 0.28], badge: [0.15, fz + 0.008, 0.31, tz] })
  void slot
  brakes(k, h, well, wz, r)
}
