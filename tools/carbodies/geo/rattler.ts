import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, roundel, stripes, wells } from './kit'

// Liberty Rattler GT: a sixties race coupe built to win at Le Mans. A long rounded hood falling
// to an oval mouth, the round lamps under clear covers in the wing tips, big round wheel arches,
// a small bubble cabin pushed far back, a chopped-off Kamm tail with a spoiler lip, side pipes
// and a number on the doors. Our own drawing.
export const SHAPE = { body: 0.22, cabinZ: -0.2, cabinLen: 0.5, cabinH: 0.17, taper: 0.4, fastback: 0.7, hood: 0.015, drop: 0.035, nose: 0.085, ducktail: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.32 * 0.33
  const fz = 0.66
  const tz = -0.66
  const S = body(k, [
    ring(fz, 0.24, 0.12, 0.17, 0.2, { rt: 0.04, rb: 0.04, soft: true }),
    ring(0.6, 0.31, 0.1, 0.23, 0.255, { rt: 0.045, soft: true, crown: -0.01 }),
    ring(0.44, 0.355, 0.09, 0.325, 0.34, { rt: 0.04, soft: true, crown: -0.05 }),
    ring(0.2, 0.345, 0.09, 0.31, 0.325, { rt: 0.04, soft: true, crown: -0.03 }),
    ring(-0.1, 0.335, 0.09, 0.3, 0.315, { rt: 0.035, soft: true }),
    ring(-0.42, 0.365, 0.09, 0.33, 0.345, { rt: 0.04, soft: true }),
    ring(-0.6, 0.35, 0.1, 0.34, 0.36, { rt: 0.03, soft: true }),
    ring(tz, 0.33, 0.12, 0.345, 0.365, { rt: 0.01, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.62, 0.08)
  if (!fit.hood) stripes(k, S, -0.45, -0.65, 0.05, 0.045, 3)
  house(k, h, { zf: 0.06, rf: -0.1, rr: -0.26, zb: -0.6, base: 0.31, tb: 0.355, wb: 0.29, wr: 0.235, top: 0.48, sag: 0.008, roofTo: -0.42 })
  cabin(k, h, { seatY: 0.13, seatZ: -0.2, dashZ: 0.0, dashY: 0.29 })
  roundel(k, S, 0.21, -0.08)
  // Round lamps under clear covers in the wing tips, an oval mouth.
  for (const sd of SIDES) {
    roundLamp(k, sd * 0.24, 0.215, 0.6, 0.036, 1)
    k.add('screen', rbox(0.1, 0.045, 0.06, 0.02), [sd * 0.24, 0.225, 0.6], [0.5, 0, 0])
  }
  k.add('black', rbox(0.24, 0.06, 0.01, 0.028), [0, 0.165, fz])
  for (const x of [-0.08, 0, 0.08]) k.add('chrome', box(0.006, 0.05, 0.006), [x, 0.165, fz + 0.006])
  if (!fit.kit) plate(k, 0.12, nose(S, 0, 0.12, 0.12, 0.045), 1)
  if (!fit.hood) for (const sd of SIDES) S.top('chrome', box(0.016, 0.016, 0.01), sd * 0.16, 0.58, 0.003)
  // Kamm tail: a flat black panel, four round lamps, a lip.
  k.add('black', box(0.6, 0.12, 0.004), [0, 0.28, tz - 0.001])
  for (const sd of SIDES) for (const x of [0.14, 0.24]) roundLamp(k, sd * x, 0.29, tz - 0.003, 0.03, -1, 'tail', 'chrome')
  if (!fit.spoiler) k.add('paint', rbox(0.64, 0.02, 0.05, 0.008), [0, 0.37, -0.645], [-0.3, 0, 0])
  plate(k, 0.2, tz - 0.004, -1)
  if (!fit.exhaust && !fit.kit) for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.4, 10), [sd * 0.36, 0.12, -0.05], [Math.PI / 2, 0, 0])
  if (!fit.kit) for (const sd of SIDES) k.add('black', box(0.05, 0.008, 0.07), [sd * 0.25, 0.11, 0.64], [0, sd * 0.3, 0])
  dress(k, h, S, { cowl: [0.06, 0.31, 0.46], doors: [0.02, -0.24, 0.12, 0.29], badge: [0.215, fz - 0.02, 0.36, tz], gas: [-0.5, 0.32] })
  void pipe
  brakes(k, h, well, wz, r)
}
