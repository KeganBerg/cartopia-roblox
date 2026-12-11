import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, dress, house, nose, plate, posts, rbox, ring, roundLamp, slot, wells } from './kit'

// Lakeside Sunrise Camper: a sixties split-screen camper bus. One round-ended loaf with no
// hood at all, a two-pane windshield over a big V on the nose with a round badge, a row of
// little side windows, a white band round the middle, a roof rack and a surfboard. Our own drawing.
export const SHAPE = { body: 0.25, cabinZ: -0.03, cabinLen: 1.16, cabinH: 0.33, taper: 0.95, fastback: 0.5, hood: 0, drop: 0, nose: 0.02, vee: true }

// A short flat ledge ahead of the windshield holds hood parts, sized down to it.
export const FRAME = { hoodZ: 0.57, hoodTop: 0.385, hs: 0.7, cowlZ: 0.5, glass: undefined, roofLen: 0.43 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.32, 0.15, 0.33, 0.36, { rt: 0.06, rb: 0.05, soft: true }),
    ring(0.61, 0.35, 0.13, 0.36, 0.385, { rt: 0.04, soft: true }),
    ring(0.5, 0.36, 0.12, 0.37, 0.385, { rt: 0.03, soft: true }),
    ring(-0.5, 0.36, 0.12, 0.37, 0.385, { rt: 0.03, soft: true }),
    ring(-0.61, 0.35, 0.13, 0.36, 0.38, { rt: 0.04, soft: true }),
    ring(tz, 0.32, 0.15, 0.34, 0.37, { rt: 0.06, rb: 0.05, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  // The upper half: glass all round under a rounded white roof, split into little windows.
  const glass = house(k, h, { zf: 0.5, rf: 0.46, rr: -0.58, zb: -0.6, base: 0.385, wb: 0.35, wr: 0.33, top: 0.67, sag: 0.006, roofPart: 'cream' })
  posts(k, h, glass, [0.0, 0.42, 0.24, 0.06, -0.12, -0.3, -0.46], 'cream', 0.04)
  k.add('cream', box(0.012, 0.38, 0.012), [0, 0.53, 0.505], [0.14, 0, 0])
  for (const sd of SIDES) k.add('cream', box(0.008, 0.025, 1.18), [sd * 0.362, 0.37, 0])
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.22, 0.38, 0.15, 0.16)
  k.add('dash', rbox(0.6, 0.05, 0.08, 0.02), [0, 0.38, 0.45])
  // Nose: a big V of cream, a round badge, round lamps out at the corners.
  for (const sd of SIDES) k.add('cream', box(0.035, 0.24, 0.01), [sd * 0.09, 0.27, fz + 0.002], [0, 0, sd * 0.55])
  roundLamp(k, 0, 0.27, fz + 0.006, 0.045, 1, 'cream', 'chrome')
  for (const sd of SIDES) {
    roundLamp(k, sd * 0.24, 0.27, nose(S, sd * 0.24, 0.27, 0.085, 0.085) + 0.004, 0.038, 1)
    roundLamp(k, sd * 0.2, 0.2, nose(S, sd * 0.2, 0.2, 0.032, 0.032) + 0.004, 0.014, 1, 'amber')
  }
  if (!fit.kit) for (const z of [fz + 0.01, tz - 0.01]) k.add('chrome', rbox(0.7, 0.03, 0.03, 0.012), [0, 0.16, z])
  plate(k, 0.2, fz + 0.03, 1)
  for (const sd of SIDES) roundLamp(k, sd * 0.27, 0.32, tz - 0.004, 0.028, -1, 'tail', 'chrome')
  plate(k, 0.25, tz - 0.004, -1)
  // Roof rack and a surfboard on it.
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('black', box(0.016, 0.016, 0.9), [sd * 0.28, 0.705, -0.05])
    for (const z of [0.3, -0.05, -0.4]) k.add('black', box(0.58, 0.01, 0.016), [0, 0.712, z + 0.03])
    k.add('wood', rbox(0.16, 0.022, 1.0, 0.01), [0, 0.734, -0.05])
  }
  // A ladder up the back to the rack.
  for (const sd of SIDES) k.add('black', box(0.012, 0.42, 0.012), [sd * 0.13 + 0.1, 0.5, tz - 0.02])
  for (let i = 0; i < 6; i++) k.add('black', box(0.27, 0.01, 0.01), [0.1, 0.32 + i * 0.07, tz - 0.02])
  dress(k, h, S, { cowl: fit.hood ? undefined : [0.5, 0.385, 0.56], doors: [0.44, 0.2, 0.15, 0.37], badge: [0.2, 0.64, 0.3, -0.64] })
  brakes(k, h, well, wz, r)
}
