import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, plate, pod, rbox, ring, roundLamp } from './kit'

// Old Faithful Hauler: a forties farm pickup. A narrow upright hood and tall chrome grille
// between separate round front fenders, round lamps standing on the fenders, running boards,
// a short rounded cab, a wooden bed with crates in it and a beacon on the roof. Our own drawing.
// A wing stands on a bar across the top of the bed.
export const FRAME = { deck: 0.46 }
export const SHAPE = { body: 0.27, lift: 0.16, cabinZ: 0.24, cabinLen: 0.42, cabinH: 0.3, taper: 0.78, drop: 0.05, nose: 0.12, bed: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.2
  const wz = 1.38 * 0.33
  const fz = 0.69
  const tz = -0.69
  // The hood and cab: narrow, standing up between the fenders.
  const S = body(k, [
    ring(fz, 0.2, 0.22, 0.42, 0.46, { rt: 0.06, rb: 0.03, soft: true }),
    ring(0.6, 0.23, 0.22, 0.44, 0.47, { rt: 0.06, soft: true }),
    ring(0.25, 0.25, 0.22, 0.45, 0.48, { rt: 0.05, soft: true }),
    ring(0.2, 0.33, 0.2, 0.45, 0.48, { rt: 0.04, soft: true }),
    ring(-0.05, 0.33, 0.2, 0.45, 0.48, { rt: 0.04, soft: true }),
    ring(-0.08, 0.32, 0.2, 0.45, 0.48, { rt: 0.04, soft: true }),
  ])
  // Separate round front fenders over the front wheels, rear fenders on the bed, running boards.
  for (const sd of SIDES) {
    pod(k, [
      ring(0.69, 0.06, 0.3, 0.36, 0.38, { rt: 0.04, rb: 0.02, soft: true }),
      ring(0.6, 0.085, 0.27, 0.4, 0.43, { rt: 0.05, soft: true }),
      ring(0.45, 0.09, 0.25, 0.41, 0.44, { rt: 0.05, soft: true }),
      ring(0.3, 0.085, 0.23, 0.36, 0.39, { rt: 0.04, soft: true }),
      ring(0.22, 0.08, 0.21, 0.27, 0.29, { rt: 0.03, soft: true }),
    ], sd * 0.335)
    roundLamp(k, sd * 0.31, 0.47, 0.62, 0.045, 1)
    k.add('chrome', box(0.012, 0.05, 0.012), [sd * 0.31, 0.43, 0.6])
    k.add('black', rbox(0.1, 0.02, 0.5, 0.008), [sd * 0.34, 0.206, -0.02])
  }
  // Bed: wood floor and plank sides, rear fenders, a tailgate.
  for (const sd of SIDES) k.add('paint', rbox(0.025, 0.2, 0.56, 0.01), [sd * 0.32, 0.36, -0.4])
  for (const sd of SIDES) k.add('paint', rbox(0.06, 0.13, 0.36, 0.04), [sd * 0.36, 0.33, -wz])
  k.add('wood', box(0.62, 0.02, 0.56), [0, 0.27, -0.4])
  k.add('paint', box(0.66, 0.05, 0.58), [0, 0.245, -0.4])
  k.add('paint', rbox(0.66, 0.2, 0.025, 0.01), [0, 0.366, tz + 0.0135], [-0.04, 0, 0])
  if (fit.spoiler) k.add('black', box(0.64, 0.03, 0.1), [0, 0.442, -0.59])
  k.add('wood', box(0.2, 0.14, 0.18), [0.12, 0.35, -0.3])
  k.add('wood', box(0.18, 0.12, 0.16), [-0.12, 0.34, -0.5])
  const well = (z: number) => (z > 0 ? 0.33 : 0.34)
  // Frame rails under the cab and bed.
  for (const sd of SIDES) k.add('black', box(0.05, 0.035, 1.28), [sd * 0.2, 0.206, -0.02])
  house(k, h, { zf: 0.18, rf: 0.14, rr: -0.04, zb: -0.07, base: 0.48, wb: 0.31, wr: 0.28, top: 0.72, sag: 0.015 })
  cabin(k, h, { seatY: 0.29, seatZ: 0.04, dashZ: 0.13, dashY: 0.46, x: 0.11 })
  // Tall chrome grille, a beacon on the roof.
  k.add('chrome', rbox(0.3, 0.2, 0.01, 0.04), [0, 0.35, fz + 0.002])
  for (let i = -5; i <= 5; i++) k.add('dark', box(0.008, 0.17, 0.006), [i * 0.022, 0.35, fz + 0.007])
  if (!fit.spoiler) { k.add('black', box(0.06, 0.02, 0.06), [0, 0.73, 0.06]); k.add('amber', rbox(0.045, 0.045, 0.045, 0.02), [0, 0.76, 0.06]) }
  if (!fit.kit) for (const z of [fz + 0.03, tz - 0.02]) k.add('chrome', rbox(0.7, 0.04, 0.04, 0.015), [0, 0.24, z])
  if (!fit.kit) plate(k, 0.24, fz + 0.055, 1)
  else plate(k, 0.31, fz + 0.011, 1)
  for (const sd of SIDES) roundLamp(k, sd * 0.28, 0.4, tz - 0.003, 0.025, -1, 'tail', 'chrome')
  plate(k, 0.32, tz - 0.004, -1)
  dress(k, h, S, { doors: [0.17, -0.06, 0.22, 0.46], badge: [0.47, fz - 0.01, 0.45, tz] })
  brakes(k, h, well, wz, r)
}
