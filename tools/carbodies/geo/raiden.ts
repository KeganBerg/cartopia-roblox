import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dome, dress, nose, pipe, plate, pod, rbox, ring, roundel, slot, wells } from './kit'

// Kazumi Raiden R26: a closed-cockpit endurance prototype. A low flat tub between four tall
// rounded wheel pods, louvred on top, a narrow bubble canopy in the middle with a roof scoop,
// a shark fin running back to a huge wing on end plates, lamps in the front pods and a number
// on the sides. Our own drawing.
export const SHAPE = { body: 0.13, lift: 0.06, cabinZ: 0.06, cabinLen: 0.46, cabinH: 0.15, taper: 0.45, hood: 0, drop: 0, nose: 0.05, wing: true, lmp: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.46 * 0.33
  const fz = 0.73
  const tz = -0.73
  // The tub: low and flat, narrowing to a shovel nose.
  const S = body(k, [
    ring(fz, 0.36, 0.055, 0.08, 0.09, { rt: 0.01, rb: 0.01 }),
    ring(0.6, 0.38, 0.055, 0.14, 0.15, { rt: 0.015 }),
    ring(0.2, 0.39, 0.055, 0.17, 0.185, { rt: 0.02 }),
    ring(-0.3, 0.39, 0.055, 0.18, 0.2, { rt: 0.02 }),
    ring(-0.6, 0.38, 0.06, 0.2, 0.215, { rt: 0.015 }),
    ring(tz, 0.37, 0.07, 0.2, 0.215, { rt: 0.01, rb: 0.01 }),
  ])
  // Four tall rounded wheel pods.
  for (const z of [wz, -wz]) for (const sd of SIDES) pod(k, [
    ring(z + 0.22, 0.05, 0.1, 0.18, 0.2, { rt: 0.04, soft: true }),
    ring(z + 0.12, 0.085, 0.07, 0.3, 0.33, { rt: 0.06, soft: true }),
    ring(z - 0.05, 0.09, 0.07, 0.31, 0.34, { rt: 0.06, soft: true }),
    ring(z - 0.18, 0.08, 0.08, 0.26, 0.29, { rt: 0.05, soft: true }),
    ring(z - 0.24, 0.06, 0.12, 0.2, 0.22, { rt: 0.03, soft: true }),
  ], sd * 0.34)
  for (const z of [wz, -wz]) for (const sd of SIDES) for (let i = 0; i < 4; i++) k.add('black', box(0.1, 0.006, 0.012), [sd * 0.34, 0.343, z + 0.08 - i * 0.04])
  const well = wells(k, S, wz, r)
  // (brakes sit behind the wells, below)
  // Bubble canopy, roof scoop, fin and the big wing.
  dome(k, 'glass', [0, 0.18, 0.06], [0.18, 0.2, 0.3])
  k.add('paint', rbox(0.2, 0.02, 0.2, 0.008), [0, 0.375, -0.02])
  cabin(k, h, { seatY: 0.06, seatZ: 0.02, dashZ: 0.2, dashY: 0.18, x: 0.08, w: 0.12 })
  if (!fit.spoiler) {
    k.add('black', rbox(0.08, 0.03, 0.1, 0.01), [0, 0.39, -0.08])
    k.add('paint', rbox(0.012, 0.13, 0.5, 0.005), [0, 0.3, -0.42])
    for (const sd of SIDES) k.add('paint', box(0.01, 0.16, 0.2), [sd * 0.38, 0.36, -0.64])
    k.add('black', rbox(0.76, 0.016, 0.12, 0.006), [0, 0.43, -0.64], [0.1, 0, 0])
    k.add('black', rbox(0.76, 0.012, 0.06, 0.004), [0, 0.39, -0.69], [0.4, 0, 0])
  }
  roundel(k, S, 0.13, -0.1)
  // Lamps in the front pods, a splitter, slatted diffuser.
  for (const sd of SIDES) {
    slot(k, 'lamp', sd * 0.34, 0.24, wz + 0.2, 0.06, 0.03, 1)
    slot(k, 'tail', sd * 0.34, 0.24, -wz - 0.24, 0.06, 0.025, -1)
  }
  if (!fit.kit) k.add('black', box(0.76, 0.01, 0.08), [0, 0.049, fz - 0.02])
  if (!fit.kit) plate(k, 0.09, nose(S, 0, 0.09, 0.12, 0.045), 1)
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.08, 0.1), [i * 0.07, 0.1, tz + 0.03])
  plate(k, 0.16, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.1, 0.17, tz - 0.02, 0.02)
  dress(k, h, S, { badge: [0.08, fz, 0.2, tz] })
  brakes(k, h, well, wz, r)
}
