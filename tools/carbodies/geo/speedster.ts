import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, dress, nose, plate, rbox, ring, roundLamp, roundel, screen, stripes, wells } from './kit'

// Fairhaven Speedster: a fifties bathtub speedster. One smooth rounded shell like an upturned
// tub, round lamps sitting up in the front wings, a tiny chopped windscreen, two humps behind
// the seats, a round number on the doors and a little rack on the round tail. Our own drawing.
export const SHAPE = { body: 0.23, cabinZ: -0.17, cabinH: 0.11, hood: 0, drop: 0.05, nose: 0.11, open: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.14
  const wz = 1.08 * 0.33
  const fz = 0.54
  const tz = -0.54
  const S = body(k, [
    ring(fz, 0.22, 0.12, 0.15, 0.18, { rt: 0.05, rb: 0.05, soft: true }),
    ring(0.49, 0.3, 0.1, 0.22, 0.245, { rt: 0.06, soft: true, crown: -0.01 }),
    ring(0.36, 0.33, 0.085, 0.28, 0.3, { rt: 0.06, soft: true, crown: -0.035 }),
    ring(0.12, 0.33, 0.085, 0.285, 0.305, { rt: 0.06, soft: true, crown: -0.01 }),
    ring(-0.2, 0.33, 0.085, 0.29, 0.31, { rt: 0.06, soft: true }),
    ring(-0.42, 0.315, 0.09, 0.28, 0.3, { rt: 0.07, soft: true }),
    ring(-0.51, 0.29, 0.1, 0.24, 0.26, { rt: 0.06, soft: true }),
    ring(tz, 0.26, 0.105, 0.19, 0.21, { rt: 0.04, rb: 0.04, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.48, 0.1, 0.04, 0.035, 5)
  // Open tub: seats, a dash, the low screen and two humps behind the seats.
  k.add('cabin', rbox(0.5, 0.02, 0.34, 0.01), [0, 0.296, -0.12])
  for (const sd of SIDES) h.seat(k, sd * 0.12, 0.15, -0.14, 0.15, 0.14)
  k.add('dash', rbox(0.48, 0.05, 0.06, 0.02), [0, 0.305, 0.07])
  h.steering(k, 0.12, 0.33, 0.01)
  screen(k, h, 0.305, 0.12, 0.5, 0.08, 0.6, 'chrome')
  for (const sd of SIDES) k.add('paint', rbox(0.16, 0.06, 0.24, 0.05), [sd * 0.12, 0.31, -0.36])
  roundel(k, S, 0.2, -0.05)
  // Round lamps up in the wings, a little chrome grille slot, a rack on the tail.
  for (const sd of SIDES) roundLamp(k, sd * 0.22, 0.25, 0.47, 0.038, 1)
  for (const sd of SIDES) k.add('chrome', box(0.1, 0.008, 0.008), [sd * 0.1, 0.14, nose(S, sd * 0.1, 0.14, 0.1, 0.008) + 0.0035])
  if (!fit.kit) for (const sd of SIDES) for (const z of [fz, tz]) k.add('chrome', rbox(0.02, 0.06, 0.03, 0.008), [sd * 0.14, 0.13, z])
  if (!fit.kit) plate(k, 0.17, nose(S, 0, 0.17, 0.12, 0.045), 1)
  for (const sd of SIDES) roundLamp(k, sd * 0.17, 0.2, -0.53, 0.02, -1, 'tail', 'chrome')
  for (let i = 0; i < 4; i++) k.add('chrome', box(0.006, 0.006, 0.12), [-0.09 + i * 0.06, 0.27, -0.46])
  plate(k, 0.16, tz - 0.004, -1)
  dress(k, h, S, { doors: [0.08, -0.24, 0.12, 0.27], badge: [0.215, fz - 0.01, 0.23, tz + 0.03], gas: [0.3, 0.29] })
  brakes(k, h, well, wz, r)
}
