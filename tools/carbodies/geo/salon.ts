import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, headlamp, house, pipe, plate, posts, rbox, ring, sideStrip, stripes, taillamp, tip, wells } from './kit'

// Regent Grand Salon: a stately limousine. Very long, a tall upright chrome temple grille with a
// mascot on top, long straight flanks with a chrome line, a long formal glass house with thick
// pillars and a padded back roof, a long boot and slim chrome-framed lamps. Our own drawing.
export const SHAPE = { body: 0.28, cabinZ: -0.12, cabinLen: 0.72, cabinH: 0.24, taper: 0.8, fastback: 0.3, hood: 0, drop: 0.01, nose: 0.01, ornament: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.17
  const wz = 1.5 * 0.33
  const fz = 0.75
  const tz = -0.75
  const S = body(k, [
    ring(fz, 0.35, 0.13, 0.36, 0.375, { rt: 0.015, rb: 0.02 }),
    ring(0.7, 0.365, 0.11, 0.37, 0.385, { rt: 0.02 }),
    ring(0.3, 0.37, 0.105, 0.375, 0.39, { rt: 0.02, pin: 0.008 }),
    ring(-0.3, 0.37, 0.105, 0.378, 0.392, { rt: 0.02, pin: 0.008 }),
    ring(-0.7, 0.364, 0.11, 0.376, 0.392, { rt: 0.02 }),
    ring(tz, 0.35, 0.13, 0.37, 0.386, { rt: 0.015, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.72, 0.3)
  const glass = house(k, h, { zf: 0.24, rf: 0.1, rr: -0.42, zb: -0.52, base: 0.39, tb: 0.392, wb: 0.33, wr: 0.3, top: 0.62, sag: 0.004, roofTo: -0.44, roofFrom: 0.1 })
  posts(k, h, glass, [-0.06, -0.27], 'paint', 0.05)
  // A padded black back to the roof.
  k.add('black', rbox(0.6, 0.012, 0.18, 0.006), [0, 0.632, -0.33])
  cabin(k, h, { seatY: 0.2, seatZ: -0.05, dashZ: 0.17, dashY: 0.38 })
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.2, -0.32, 0.16, 0.16)
  sideStrip(k, S, 'chrome', 0.3, 0.01, 0.7, -0.7, wz, r)
  if (!fit.hood) for (const sd of SIDES) S.top('dark', box(0.004, 0.4, 0.003), sd * 0.12, 0.5, 0.005)
  // The temple grille with a mascot, slim lamps in chrome frames.
  k.add('chrome', rbox(0.2, 0.17, 0.03, 0.01), [0, 0.28, fz + 0.01])
  grille(k, 0, 0.28, fz + 0.026, 0.17, 0.14, 9, true, 'chrome')
  k.add('chrome', box(0.012, 0.05, 0.03), [0, 0.4, fz - 0.03], [-0.4, 0, 0])
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.17, 0.06, 0.012, 0.01), [sd * 0.235, 0.3, fz])
    headlamp(k, sd * 0.235, 0.3, fz + 0.004, 0.15, 0.045, { n: 2 })
  }
  if (!fit.kit) for (const z of [fz + 0.012, tz - 0.012]) k.add('chrome', rbox(0.72, 0.035, 0.03, 0.012), [0, 0.15, z])
  if (!fit.kit) plate(k, 0.19, fz + 0.03, 1)
  for (const sd of SIDES) taillamp(k, sd * 0.24, 0.31, tz, 0.16, 0.05)
  k.add('chrome', box(0.3, 0.01, 0.006), [0, 0.31, tz - 0.004])
  plate(k, 0.24, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.25, 0.12, tip(fit, tz - 0.03), 0.016)
  dress(k, h, S, { cowl: [0.24, 0.39, 0.56], doors: [0.2, -0.06, 0.12, 0.37], rep: [0.25, 0.33], badge: [0.37, fz - 0.03, 0.35, tz], antenna: [-0.33, 0.39, -0.6] })
  brakes(k, h, well, wz, r)
}
