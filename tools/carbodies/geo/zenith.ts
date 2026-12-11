import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dome, dress, pipe, plate, rbox, ring, slot, stripes, wells } from './kit'

// Aether Zenith R: a jet-fighter hypercar. A long low body with a raised ridge running down the
// middle of the nose, a small bubble canopy far forward, a tall fin down the spine, slatted
// louvres over the engine, a huge diffuser and one centre exhaust, and four strip lamps in a row
// on each wing tip. Our own drawing.
export const SHAPE = { body: 0.16, cabinZ: 0.0, cabinLen: 0.42, cabinH: 0.16, taper: 0.38, fastback: 0.5, hood: 0.035, drop: 0.01, nose: 0.085 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.3, 0.07, 0.1, 0.115, { rt: 0.02, rb: 0.02, crown: 0.02 }),
    ring(0.58, 0.36, 0.065, 0.16, 0.175, { rt: 0.02, crown: 0.02 }),
    ring(0.42, 0.38, 0.065, 0.3, 0.31, { rt: 0.02, crown: -0.08 }),
    ring(0.15, 0.36, 0.065, 0.25, 0.265, { rt: 0.02, crown: -0.02 }),
    ring(-0.2, 0.37, 0.065, 0.26, 0.275, { rt: 0.02 }),
    ring(-0.42, 0.385, 0.065, 0.3, 0.315, { rt: 0.02, crown: -0.02 }),
    ring(-0.6, 0.37, 0.075, 0.3, 0.315, { rt: 0.015 }),
    ring(tz, 0.36, 0.09, 0.3, 0.315, { rt: 0.008, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.2, 0.04, 0.035, 5)
  // A ridge down the nose, a bubble canopy, a fin down the spine.
  k.add('paint', rbox(0.08, 0.03, 0.4, 0.014), [0, 0.2, 0.42], [0.12, 0, 0])
  dome(k, 'glass', [0, 0.24, 0.0], [0.2, 0.16, 0.28])
  k.add('black', box(0.3, 0.006, 0.02), [0, 0.245, 0.24])
  cabin(k, h, { seatY: 0.07, seatZ: -0.03, dashZ: 0.14, dashY: 0.2, x: 0.1, w: 0.13 })
  k.add('paint', rbox(0.012, 0.1, 0.36, 0.005), [0, 0.33, -0.35])
  for (let i = 0; i < 6; i++) S.top('black', box(0.4, 0.008, 0.004), 0, -0.3 - i * 0.04, 0.0045)
  // Four strip lamps on each wing tip, a splitter, canards.
  for (const sd of SIDES) {
    for (let i = 0; i < 4; i++) k.add('lamp', box(0.05, 0.008, 0.01), [sd * 0.29, 0.14 + i * 0.012, 0.57 - i * 0.012])
    k.add('black', box(0.12, 0.05, 0.004), [sd * 0.29, 0.16, 0.574], [0.8, 0, 0])
    if (!fit.kit) k.add('black', box(0.06, 0.006, 0.05), [sd * 0.33, 0.1, 0.62], [0, sd * 0.3, sd * 0.15])
  }
  if (!fit.kit) k.add('black', box(0.66, 0.01, 0.07), [0, 0.07, fz - 0.01])
  plate(k, fit.kit ? 0.135 : 0.1, fz + 0.004, 1)
  slot(k, 'tail', 0, 0.28, tz, 0.64, 0.016, -1)
  for (const sd of SIDES) slot(k, 'tail', sd * 0.28, 0.24, tz, 0.1, 0.03, -1)
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.08, 0.09), [i * 0.07, 0.11, tz + 0.03])
  plate(k, 0.19, tz - 0.004, -1)
  if (!fit.exhaust) pipe(k, 0, 0.22, tz - 0.02, 0.03)
  dress(k, h, S, { doors: [0.2, -0.16, 0.08, 0.24], badge: [0.2, fz, 0.31, tz] })
  brakes(k, h, well, wz, r)
}
