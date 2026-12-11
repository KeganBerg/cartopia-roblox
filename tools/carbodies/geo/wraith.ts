import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, slot, stripes, wells } from './kit'

// Nordvik Wraith: a Scandinavian hypercar, sharp and tall. A beak nose falling steeply between
// two raised wing blades, quad slit lamps, a tall upright cabin with a roof scoop, two fins
// running back off the roof edges to a swan-neck wing hung from above, and a red arc tail lamp.
// Our own drawing.
// The nose is too low to hold canards on its corners.
export const FRAME = { noCanards: 1 }
export const SHAPE = { body: 0.18, cabinZ: -0.07, cabinLen: 0.5, cabinH: 0.17, taper: 0.56, fastback: 0.6, hood: 0, drop: 0, nose: 0.1, quad: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.3 * 0.33
  const fz = 0.65
  const tz = -0.65
  const S = body(k, [
    ring(fz, 0.24, 0.07, 0.1, 0.12, { rt: 0.02, rb: 0.02, crown: -0.01 }),
    ring(0.58, 0.35, 0.065, 0.2, 0.22, { rt: 0.015, crown: -0.06 }),
    ring(0.42, 0.39, 0.065, 0.32, 0.33, { rt: 0.012, crown: -0.12 }),
    ring(0.2, 0.38, 0.065, 0.29, 0.305, { rt: 0.015, crown: -0.04 }),
    ring(-0.2, 0.38, 0.065, 0.29, 0.305, { rt: 0.015 }),
    ring(-0.45, 0.39, 0.065, 0.32, 0.33, { rt: 0.012, crown: -0.02 }),
    ring(tz, 0.37, 0.08, 0.31, 0.322, { rt: 0.008, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.22, 0.04, 0.035, 5)
  house(k, h, { zf: 0.22, rf: 0.06, rr: -0.24, zb: -0.4, base: 0.3, tb: 0.31, wb: 0.29, wr: 0.235, top: 0.5, sag: 0.006 })
  cabin(k, h, { seatY: 0.11, seatZ: -0.07, dashZ: 0.14, dashY: 0.27 })
  if (!fit.spoiler) {
    k.add('black', rbox(0.1, 0.035, 0.12, 0.012), [0, 0.52, -0.04])
    for (const sd of SIDES) h.bar(k, 'paint', [sd * 0.2, 0.49, -0.24], [sd * 0.28, 0.33, -0.6], 0.024)
    for (const sd of SIDES) h.bar(k, 'black', [sd * 0.24, 0.46, -0.58], [sd * 0.24, 0.42, -0.6], 0.016)
    k.add('black', rbox(0.66, 0.014, 0.1, 0.006), [0, 0.415, -0.6], [0.1, 0, 0])
  }
  // Quad slit lamps down each side of the beak, a splitter and canards.
  for (const sd of SIDES) {
    k.add('black', box(0.11, 0.05, 0.004), [sd * 0.29, 0.2, 0.57], [0.9, 0, 0])
    for (let i = 0; i < 4; i++) k.add('lamp', box(0.022, 0.006, 0.03), [sd * (0.25 + i * 0.026), 0.2, 0.575], [0.9, 0, 0])
    if (!fit.kit) k.add('black', box(0.06, 0.006, 0.05), [sd * 0.3, 0.1, 0.6], [0, sd * 0.3, sd * 0.15])
  }
  k.add('black', rbox(0.3, 0.035, 0.01, 0.015), [0, 0.1, fz])
  if (!fit.kit) k.add('black', box(0.6, 0.01, 0.07), [0, 0.065, fz - 0.02])
  if (!fit.kit) plate(k, 0.11, Math.max(nose(S, 0, 0.11, 0.12, 0.045), fz + 0.0055), 1)
  for (let i = 0; i < 9; i++) { const a = -0.9 + (i / 8) * 1.8; slot(k, 'tail', Math.sin(a) * 0.3, 0.24 + Math.cos(a) * 0.04, tz, 0.07, 0.016, -1, false) }
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.17, tz - 0.004, -1)
  if (!fit.exhaust) pipe(k, 0, 0.16, tz - 0.02, 0.026)
  dress(k, h, S, { doors: [0.18, -0.2, 0.09, 0.28], badge: [0.15, fz, 0.3, tz] })
  brakes(k, h, well, wz, r)
}
