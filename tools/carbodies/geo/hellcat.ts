import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, flare, grille, house, pipe, plate, rbox, ring, slot, stripes, tip, wells } from './kit'

// Liberty Hellhound 707: a modern widebody muscle car, all shoulders. A tall flat face with a
// split mesh grille and slim scowling lamps, a hood with a big central scoop and two heat
// vents, bolt-on flares round every wheel, a low chopped roof and a red light bar right across
// the tail over a big diffuser. Our own drawing.
export const SHAPE = { body: 0.28, cabinZ: -0.17, cabinLen: 0.56, cabinH: 0.17, taper: 0.5, fastback: 0.55, hood: 0.05, drop: 0.02, nose: 0.02, scoop: true, flares: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.17
  const wz = 1.36 * 0.33
  const fz = 0.68
  const tz = -0.68
  const S = body(k, [
    ring(fz, 0.34, 0.1, 0.32, 0.34, { rt: 0.02, rb: 0.02 }),
    ring(0.64, 0.36, 0.085, 0.345, 0.362, { rt: 0.02 }),
    ring(0.3, 0.362, 0.085, 0.355, 0.37, { rt: 0.025, pin: 0.01 }),
    ring(-0.1, 0.355, 0.085, 0.355, 0.372, { rt: 0.025, pin: 0.012 }),
    ring(-0.5, 0.362, 0.085, 0.36, 0.378, { rt: 0.025 }),
    ring(-0.64, 0.355, 0.095, 0.362, 0.38, { rt: 0.015 }),
    ring(tz, 0.345, 0.11, 0.36, 0.378, { rt: 0.01, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  for (const z of [wz, -wz]) flare(k, h, 'black', 0.372, r - 0.004, z, r * 1.24, 0.045)
  if (!fit.kit) for (const sd of SIDES) k.add('black', rbox(0.04, 0.05, 0.4, 0.015), [sd * 0.37, 0.11, 0])
  if (!fit.hood) stripes(k, S, 0.66, 0.16)
  house(k, h, { zf: 0.12, rf: -0.05, rr: -0.27, zb: -0.5, base: 0.372, tb: 0.378, wb: 0.31, wr: 0.27, top: 0.54, sag: 0.006, roofTo: -0.33 })
  cabin(k, h, { seatY: 0.16, seatZ: -0.18, dashZ: 0.06, dashY: 0.35 })
  if (!fit.hood) {
    k.add('paint', rbox(0.2, 0.04, 0.28, 0.015), [0, 0.38, 0.4])
    k.add('black', box(0.16, 0.03, 0.006), [0, 0.385, 0.543])
    for (const sd of SIDES) S.top('black', box(0.06, 0.1, 0.004), sd * 0.2, 0.32, 0.0045)
  }
  // A tall face: split mesh grille, scowling slim lamps, a deep chin.
  for (const sd of SIDES) {
    grille(k, sd * 0.1, 0.27, fz, 0.17, 0.07, 3, false, 'dark')
    k.add('black', box(0.12, 0.035, 0.008), [sd * 0.265, 0.295, fz + 0.002], [0, 0, sd * -0.12])
    k.add('lamp', box(0.105, 0.018, 0.006), [sd * 0.265, 0.297, fz + 0.006], [0, 0, sd * -0.12])
  }
  k.add('black', box(0.6, 0.06, 0.008), [0, 0.165, fz + 0.002])
  if (!fit.kit) k.add('black', box(0.7, 0.012, 0.06), [0, 0.1, fz])
  plate(k, 0.2, fz + 0.006, 1)
  // Tail: a light bar right across, a black diffuser, two big pipes.
  slot(k, 'tail', 0, 0.33, tz, 0.64, 0.035, -1)
  plate(k, 0.25, tz - 0.002, -1)
  if (!fit.kit) k.add('black', rbox(0.66, 0.07, 0.04, 0.012), [0, 0.15, tz - 0.01])
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.24, 0.14, tip(fit, tz - 0.035), 0.028)
  if (!fit.kit && !fit.exhaust) for (const x of [-0.18, -0.06, 0.06, 0.18]) k.add('dark', box(0.008, 0.05, 0.05), [x, 0.15, tz - 0.035])
  dress(k, h, S, { cowl: [0.12, 0.372, 0.52], doors: [0.08, -0.24, 0.12, 0.35], badge: [0.3, 0.68, 0.36, -0.68], antenna: [0.3, 0.38, -0.55] })
  brakes(k, h, well, wz, r)
}
