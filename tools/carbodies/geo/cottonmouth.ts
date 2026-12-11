import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, plate, rbox, ring, slot, stripes, wells } from './kit'

// Liberty Cottonmouth ACR: a brutal long-nose V10 track car. A huge long hood with big heat vents
// and a snake-eye pair of slanted lamps, wide front wings with gills, the double-bubble cabin
// sitting right over the rear wheels, side pipes, a splitter, canards and a tall wing. Our own drawing.
// A roof bar stands its feet in from the edges of the narrow roof.
export const FRAME = { roofW: 0.605 }
export const SHAPE = { body: 0.2, cabinZ: -0.25, cabinLen: 0.52, cabinH: 0.16, taper: 0.46, fastback: 0.58, hood: 0.04, drop: 0.02, nose: 0.07, ducktail: true, bubbles: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.4 * 0.33
  const fz = 0.7
  const tz = -0.7
  const S = body(k, [
    ring(fz, 0.29, 0.08, 0.13, 0.15, { rt: 0.03, rb: 0.03, soft: true }),
    ring(0.64, 0.35, 0.075, 0.22, 0.24, { rt: 0.04, soft: true, crown: -0.02 }),
    ring(0.46, 0.38, 0.075, 0.33, 0.345, { rt: 0.04, soft: true, crown: -0.07 }),
    ring(0.2, 0.37, 0.075, 0.3, 0.315, { rt: 0.04, soft: true, crown: -0.02 }),
    ring(-0.1, 0.36, 0.075, 0.28, 0.295, { rt: 0.035, soft: true }),
    ring(-0.46, 0.38, 0.075, 0.33, 0.345, { rt: 0.04, soft: true, crown: -0.03 }),
    ring(-0.64, 0.36, 0.085, 0.32, 0.335, { rt: 0.02 }),
    ring(tz, 0.34, 0.1, 0.315, 0.33, { rt: 0.01, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.66, -0.0, 0.06, 0.05, 8)
  if (!fit.hood) stripes(k, S, -0.48, -0.69, 0.06, 0.05, 3)
  house(k, h, { zf: -0.02, rf: -0.17, rr: -0.33, zb: -0.55, base: 0.295, tb: 0.335, wb: 0.29, wr: 0.235, top: 0.47, sag: 0.008, roofTo: -0.4 })
  cabin(k, h, { seatY: 0.12, seatZ: -0.27, dashZ: -0.08, dashY: 0.28 })
  // The double bubble: two raised ridges over the seats.
  for (const sd of SIDES) k.add('paint', rbox(0.12, 0.014, 0.16, 0.006), [sd * 0.08, 0.478, -0.25])
  if (!fit.hood) {
    for (const sd of SIDES) for (let i = 0; i < 4; i++) S.top('black', box(0.09, 0.01, 0.004), sd * 0.12, 0.34 - i * 0.03, 0.0045)
    S.top('black', box(0.12, 0.07, 0.004), 0, 0.5, 0.0045)
  }
  for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('black', box(0.008, 0.07, 0.012), [sd * 0.37, 0.22, 0.2 - i * 0.03], [0.35, 0, 0])
  if (!fit.exhaust && !fit.kit) for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.38, 10), [sd * 0.375, 0.12, 0.0], [Math.PI / 2, 0, 0])
  if (!fit.spoiler) {
    for (const sd of SIDES) h.bar(k, 'black', [sd * 0.22, 0.335, -0.6], [sd * 0.22, 0.44, -0.64], 0.02)
    k.add('black', rbox(0.7, 0.014, 0.11, 0.006), [0, 0.445, -0.645], [0.1, 0, 0])
    for (const sd of SIDES) k.add('black', box(0.008, 0.07, 0.13), [sd * 0.35, 0.44, -0.645])
  }
  // Snake-eye slanted lamps, a wide mouth, splitter and canards.
  for (const sd of SIDES) {
    k.add('black', box(0.13, 0.04, 0.03), [sd * 0.24, 0.18, 0.645], [0.5, sd * -0.3, sd * 0.25])
    k.add('lamp', box(0.11, 0.02, 0.03), [sd * 0.24, 0.183, 0.65], [0.5, sd * -0.3, sd * 0.25])
    if (!fit.kit) k.add('black', box(0.06, 0.006, 0.05), [sd * 0.31, 0.11, 0.66], [0, sd * 0.3, sd * 0.15])
  }
  k.add('black', rbox(0.34, 0.045, 0.01, 0.02), [0, 0.11, fz])
  if (!fit.kit) k.add('black', box(0.64, 0.01, 0.07), [0, 0.075, fz - 0.015])
  if (!fit.kit) plate(k, 0.12, Math.max(nose(S, 0, 0.12, 0.12, 0.045), fz + 0.0055), 1)
  for (const sd of SIDES) slot(k, 'tail', sd * 0.22, 0.28, tz, 0.18, 0.03, -1)
  if (!fit.kit) for (let i = -3; i <= 3; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.2, tz - 0.004, -1)
  dress(k, h, S, { doors: [-0.06, -0.25, 0.09, 0.28], badge: [0.16, fz - 0.01, 0.32, tz] })
  brakes(k, h, well, wz, r)
}
