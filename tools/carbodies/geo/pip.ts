import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, pipe, plate, rbox, ring, roundLamp, slot, tip, wells } from './kit'

// Kipper Pocket: a tiny bubbly city car, nearly all cabin. A short round snout with two big
// round eyes and a smiling slot below, a tall glass house with a round roof, a stubby tail with
// round lamps and a little box on a roof rack. Our own drawing.
export const SHAPE = { body: 0.25, cabinZ: -0.05, cabinLen: 0.74, cabinH: 0.25, taper: 0.62, fastback: 0.25, hood: 0, drop: 0.06, nose: 0.08, round: false }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 0.95 * 0.33
  const fz = 0.475
  const tz = -0.475
  const S = body(k, [
    ring(fz, 0.24, 0.14, 0.22, 0.26, { rt: 0.05, rb: 0.04, soft: true }),
    ring(0.44, 0.29, 0.115, 0.27, 0.3, { rt: 0.05, rb: 0.04, soft: true }),
    ring(0.3, 0.31, 0.105, 0.31, 0.33, { rt: 0.04, soft: true }),
    ring(0.0, 0.315, 0.105, 0.33, 0.35, { rt: 0.03, soft: true }),
    ring(-0.3, 0.31, 0.105, 0.33, 0.35, { rt: 0.03, soft: true }),
    ring(-0.44, 0.29, 0.115, 0.32, 0.345, { rt: 0.035, soft: true }),
    ring(tz, 0.26, 0.135, 0.31, 0.335, { rt: 0.03, rb: 0.04, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  house(k, h, { zf: 0.27, rf: 0.1, rr: -0.33, zb: -0.43, base: 0.345, tb: 0.345, wb: 0.29, wr: 0.235, top: 0.62, sag: 0.03 })
  cabin(k, h, { seatY: 0.17, seatZ: -0.05, dashZ: 0.18, dashY: 0.33, x: 0.11, w: 0.13 })
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('black', box(0.016, 0.016, 0.34), [sd * 0.17, 0.645, -0.1])
    k.add('black', rbox(0.3, 0.07, 0.24, 0.03), [0, 0.685, -0.1])
  }
  // Big round eyes, a smile of a grille, round lamps at the back.
  for (const sd of SIDES) roundLamp(k, sd * 0.14, 0.215, fz + 0.002, 0.045, 1, 'lamp', 'paint')
  k.add('black', rbox(0.14, 0.025, 0.01, 0.01), [0, 0.165, fz])
  if (!fit.kit) plate(k, 0.165, fz - 0.03, 1)
  for (const sd of SIDES) roundLamp(k, sd * 0.17, 0.27, tz - 0.002, 0.03, -1, 'tail', 'black')
  slot(k, 'amber', 0, 0.21, tz - 0.002, 0.09, 0.015, -1)
  plate(k, 0.2, tz - 0.01, -1)
  if (!fit.kit) for (const z of [fz + 0.008, tz - 0.008]) k.add('black', rbox(0.52, 0.04, 0.03, 0.015), [0, 0.13, z])
  if (!fit.exhaust) pipe(k, -0.16, 0.11, tip(fit, tz - 0.02), 0.014)
  for (const sd of SIDES) k.add('black', rbox(0.11, 0.008, 0.05, 0.004), [sd * 0.1, 0.61, 0.08], [0.2, 0, 0])
  h.bar(k, 'black', [0, 0.4, -0.44], [0.1, 0.47, -0.42], 0.008)
  dress(k, h, S, { cowl: [0.27, 0.345, 0.44], doors: [0.22, -0.16, 0.12, 0.33], rep: [0.14, 0.27], badge: [0.25, 0.475, 0.33, -0.475], brake: [0.6, -0.38] })
  brakes(k, h, well, wz, r)
}
