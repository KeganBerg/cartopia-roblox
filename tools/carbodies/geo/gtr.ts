import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, house, pipe, plate, rbox, ring, roundLamp, slot, stripes, tip, wells } from './kit'

// Kazumi Ronin GT: a late-nineties Japanese twin-turbo coupe. Squared and muscular: boxed
// fenders stand out over all four wheels, a short upright greenhouse with a notch trunk behind
// it, slanted slim headlamps over a wide mouth and a splitter, a vented hood, a tall wing on
// posts and four round tail lamps. Our own drawing.
export const SHAPE = { body: 0.265, cabinZ: -0.12, cabinLen: 0.59, cabinH: 0.175, taper: 0.44, fastback: 0.5, hood: 0.01, drop: 0.005, nose: 0.03 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.26 * 0.33
  const fz = 0.63
  const tz = -0.63
  const S = body(k, [
    ring(fz, 0.32, 0.1, 0.27, 0.3, { rt: 0.02, rb: 0.02 }),
    ring(0.59, 0.35, 0.085, 0.3, 0.322, { rt: 0.02 }),
    ring(0.42, 0.366, 0.085, 0.312, 0.333, { rt: 0.018, pin: 0.012 }),
    ring(0.2, 0.352, 0.085, 0.318, 0.338, { rt: 0.02, pin: 0.01 }),
    ring(-0.1, 0.352, 0.085, 0.322, 0.342, { rt: 0.02, pin: 0.01 }),
    ring(-0.38, 0.37, 0.085, 0.326, 0.346, { rt: 0.018, pin: 0.012 }),
    ring(-0.59, 0.356, 0.09, 0.326, 0.348, { rt: 0.015 }),
    ring(tz, 0.336, 0.1, 0.322, 0.345, { rt: 0.012, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.2)

  // A short upright glass house and a notch trunk behind it.
  house(k, h, { zf: 0.17, rf: 0.01, rr: -0.26, zb: -0.42, base: 0.34, tb: 0.346, wb: 0.305, wr: 0.27, top: 0.52, sag: 0.006 })
  cabin(k, h, { seatY: 0.14, seatZ: -0.12, dashZ: 0.1, dashY: 0.32 })
  if (!fit.hood) for (const sd of SIDES) S.top('black', box(0.07, 0.1, 0.006), sd * 0.1, 0.42, 0.0035)
  // Fender vents behind the front wheels and black side skirts.
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) k.add('black', box(0.01, 0.012, 0.06), [sd * 0.355, 0.24 + i * 0.02, 0.17])
    if (!fit.kit) k.add('black', rbox(0.02, 0.04, 0.48, 0.01), [sd * 0.355, 0.1, 0])
  }
  // Wing on two posts.
  if (!fit.spoiler) {
    for (const sd of SIDES) h.bar(k, 'paint', [sd * 0.22, 0.345, -0.56], [sd * 0.22, 0.44, -0.585], 0.02)
    k.add('paint', rbox(0.66, 0.014, 0.1, 0.006), [0, 0.445, -0.59], [0.08, 0, 0])
    for (const sd of SIDES) k.add('paint', box(0.008, 0.05, 0.11), [sd * 0.33, 0.44, -0.59])
  }
  // Nose: slanted slim lamps, a wide mouth, a black splitter.
  for (const sd of SIDES) {
    k.add('black', box(0.14, 0.042, 0.01), [sd * 0.215, 0.265, fz + 0.002], [0, 0, sd * 0.12])
    k.add('lamp', box(0.12, 0.026, 0.006), [sd * 0.215, 0.265, fz + 0.007], [0, 0, sd * 0.12])
  }
  grille(k, 0, 0.19, fz, 0.32, 0.07, 3, false, 'dark')
  if (!fit.kit) k.add('black', box(0.64, 0.012, 0.06), [0, 0.1, fz])
  if (!fit.kit) plate(k, 0.14, fz + 0.002, 1)
  // Tail: four round lamps on a black panel, two pipes.
  k.add('black', box(0.6, 0.08, 0.004), [0, 0.28, tz - 0.001])
  for (const sd of SIDES) for (const x of [0.13, 0.24]) roundLamp(k, sd * x, 0.28, tz - 0.003, 0.032, -1, 'tail', 'black')
  plate(k, 0.2, tz - 0.002, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.22, 0.12, tip(fit, tz - 0.02), 0.022)
  if (!fit.kit) for (const sd of SIDES) k.add('black', box(0.05, 0.008, 0.06), [sd * 0.3, 0.1, 0.62], [0, sd * 0.3, 0])
  dress(k, h, S, { cowl: [0.17, 0.34, 0.5], doors: [0.13, -0.2, 0.1, 0.32], rep: [0.22, 0.27], badge: [0.215, 0.63, 0.33, -0.63], antenna: [-0.3, 0.345, -0.5] })
  brakes(k, h, well, wz, r)
}
