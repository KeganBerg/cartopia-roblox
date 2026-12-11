import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, slot, stripes, tip, wells } from './kit'

// Aether Nightfall: a sleek night-racer. The lowest car of all: a long, smooth teardrop canopy
// of dark glass from the nose right back to the tail, thin lit lines for lamps at both ends, fins
// of vents behind the front wheels, louvres over the engine and a lip in place of a wing. Our own drawing.
// The nose is too low to hold canards on its corners.
export const FRAME = { noCanards: 1 }
export const SHAPE = { body: 0.14, cabinZ: -0.06, cabinLen: 0.7, cabinH: 0.13, taper: 0.55, fastback: 0.85, drop: 0.04, nose: 0.05, lightbar: true, spoiler: false, ducktail: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.3 * 0.33
  const fz = 0.65
  const tz = -0.65
  const S = body(k, [
    ring(fz, 0.3, 0.07, 0.1, 0.115, { rt: 0.03, rb: 0.03, soft: true }),
    ring(0.56, 0.37, 0.065, 0.2, 0.215, { rt: 0.035, soft: true, crown: -0.04 }),
    ring(0.42, 0.39, 0.065, 0.3, 0.31, { rt: 0.035, soft: true, crown: -0.1 }),
    ring(0.15, 0.38, 0.065, 0.24, 0.255, { rt: 0.035, soft: true }),
    ring(-0.2, 0.385, 0.065, 0.25, 0.265, { rt: 0.035, soft: true }),
    ring(-0.45, 0.395, 0.065, 0.3, 0.315, { rt: 0.035, soft: true, crown: -0.06 }),
    ring(-0.6, 0.38, 0.07, 0.28, 0.295, { rt: 0.03, soft: true }),
    ring(tz, 0.36, 0.08, 0.27, 0.285, { rt: 0.02, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.25, 0.04, 0.035, 5)
  house(k, h, { zf: 0.3, rf: 0.08, rr: -0.12, zb: -0.55, base: 0.25, tb: 0.28, wb: 0.29, wr: 0.22, top: 0.4, sag: 0.02, roofPart: 'black' })
  cabin(k, h, { seatY: 0.07, seatZ: -0.04, dashZ: 0.17, dashY: 0.22, x: 0.12 })
  for (const sd of SIDES) for (let i = 0; i < 4; i++) k.add('black', box(0.008, 0.08, 0.012), [sd * 0.378, 0.17, 0.2 - i * 0.03], [0.4, 0, 0])
  if (!fit.spoiler) k.add('paint', rbox(0.6, 0.014, 0.05, 0.006), [0, 0.3, -0.63], [-0.35, 0, 0])
  // Thin lit lines at both ends.
  for (const sd of SIDES) {
    S.top('black', box(0.15, 0.03, 0.004), sd * 0.23, 0.585, 0.0045, sd * 0.35)
    S.top('lamp', box(0.13, 0.012, 0.004), sd * 0.23, 0.585, 0.0075, sd * 0.35)
  }
  k.add('black', rbox(0.34, 0.035, 0.01, 0.015), [0, 0.1, fz])
  if (!fit.kit) k.add('black', box(0.62, 0.01, 0.07), [0, 0.065, fz - 0.02])
  if (!fit.kit) plate(k, 0.11, Math.max(nose(S, 0, 0.11, 0.12, 0.045), fz + 0.0055), 1)
  slot(k, 'tail', 0, 0.255, tz, 0.64, 0.014, -1)
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.18, tz - 0.004, -1)
  if (!fit.exhaust) pipe(k, 0, 0.13, tip(fit, tz - 0.02), 0.024)
  dress(k, h, S, { doors: [0.22, -0.14, 0.08, 0.24], badge: [0.13, fz, 0.27, tz] })
  brakes(k, h, well, wz, r)
}
