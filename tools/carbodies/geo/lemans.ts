import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, roundel, slot, stripes, tip, wells } from './kit'

// Liberty Endurance GT: a nineties long-tail Le Mans racer for the road. Very low and long, the
// cabin forward with a roof scoop, round lamp pods on the nose, a long flat tail running out far
// behind the rear wheels with a shark fin and a wide wing on two posts, a door number and
// a slatted diffuser. Our own drawing.
// The nose is too low to hold canards on its corners.
export const FRAME = { noCanards: 1 }
export const SHAPE = { body: 0.15, lift: 0.065, cabinZ: -0.02, cabinLen: 0.5, cabinH: 0.13, taper: 0.62, fastback: 0.76, hood: 0, drop: 0, nose: 0.045 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.32, 0.07, 0.13, 0.15, { rt: 0.02, rb: 0.02, crown: -0.01 }),
    ring(0.56, 0.37, 0.065, 0.22, 0.235, { rt: 0.025, crown: -0.06 }),
    ring(0.42, 0.38, 0.065, 0.3, 0.312, { rt: 0.025, crown: -0.11 }),
    ring(0.2, 0.37, 0.065, 0.24, 0.26, { rt: 0.025, crown: -0.03 }),
    ring(-0.1, 0.37, 0.065, 0.25, 0.27, { rt: 0.025 }),
    ring(-0.42, 0.385, 0.065, 0.3, 0.315, { rt: 0.025, crown: -0.03 }),
    ring(-0.6, 0.38, 0.07, 0.285, 0.3, { rt: 0.015 }),
    ring(tz, 0.375, 0.08, 0.275, 0.29, { rt: 0.008, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.2, 0.04, 0.035, 5)
  house(k, h, { zf: 0.24, rf: 0.08, rr: -0.08, zb: -0.36, base: 0.26, tb: 0.28, wb: 0.27, wr: 0.21, top: 0.4, sag: 0.008, roofTo: -0.16 })
  cabin(k, h, { seatY: 0.08, seatZ: 0.0, dashZ: 0.17, dashY: 0.23, x: 0.12 })
  roundel(k, S, 0.17, 0.0)
  if (!fit.spoiler) {
    k.add('black', rbox(0.1, 0.035, 0.14, 0.012), [0, 0.415, -0.06])
    k.add('paint', rbox(0.012, 0.07, 0.3, 0.005), [0, 0.32, -0.42])
    for (const sd of SIDES) h.bar(k, 'black', [sd * 0.2, 0.29, -0.55], [sd * 0.2, 0.39, -0.6], 0.02)
    k.add('black', rbox(0.74, 0.014, 0.1, 0.006), [0, 0.395, -0.6], [0.1, 0, 0])
    for (const sd of SIDES) k.add('black', box(0.008, 0.07, 0.13), [sd * 0.37, 0.385, -0.6])
  }
  // Round lamp pods on the nose, a splitter, side intakes.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.12, 0.06, 0.1, 0.028), [sd * 0.24, 0.215, 0.52])
    roundLamp(k, sd * 0.215, 0.215, 0.572, 0.022, 1, 'lamp', 'black')
    roundLamp(k, sd * 0.27, 0.215, 0.572, 0.022, 1, 'lamp', 'black')
    k.add('black', rbox(0.012, 0.06, 0.14, 0.02), [sd * 0.372, 0.18, -0.18])
  }
  const mouth = nose(S, 0, 0.11, 0.3, 0.04)
  k.add('black', rbox(0.3, 0.04, 0.01, 0.018), [0, 0.11, mouth - 0.001])
  if (!fit.kit) k.add('black', box(0.68, 0.01, 0.07), [0, 0.07, fz - 0.01])
  if (!fit.kit) plate(k, 0.12, mouth + 0.004, 1)
  for (const sd of SIDES) for (const x of [0.17, 0.27]) roundLamp(k, sd * x, 0.245, tz - 0.002, 0.024, -1, 'tail', 'black')
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.07, 0.08), [i * 0.07, 0.11, tz + 0.025])
  plate(k, 0.18, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.06, 0.14, tip(fit, tz - 0.02), 0.02)
  dress(k, h, S, { doors: [0.2, -0.08, 0.08, 0.24], badge: [0.15, fz, 0.27, tz], gas: [-0.3, 0.26] })
  void slot
  brakes(k, h, well, wz, r)
}
