import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, flare, grille, house, pipe, plate, rbox, ring, roundLamp, roundel, stripes, taillamp, tip, wells } from './kit'

// Brandt Kreis S: an eighties German touring-car saloon. Square and upright, a forward-leaning
// shark nose with twin round lamps a side and a pair of small upright grilles in the middle,
// boxed flares over all four wheels, a tall six-window glass house, a short boot with a big
// wing on it, deep skirts and a number on the doors. Our own drawing.
export const SHAPE = { body: 0.23, cabinZ: -0.07, cabinLen: 0.62, cabinH: 0.22, taper: 0.66, fastback: 0.4, hood: 0, drop: 0.02, nose: 0.02, quad: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.22 * 0.33
  const fz = 0.61
  const tz = -0.61
  const S = body(k, [
    ring(fz, 0.31, 0.11, 0.29, 0.305, { rt: 0.01, rb: 0.02 }),
    ring(0.57, 0.33, 0.09, 0.3, 0.315, { rt: 0.015 }),
    ring(0.3, 0.332, 0.09, 0.31, 0.322, { rt: 0.015, pin: 0.006 }),
    ring(-0.3, 0.332, 0.09, 0.315, 0.33, { rt: 0.015, pin: 0.006 }),
    ring(-0.57, 0.326, 0.095, 0.315, 0.33, { rt: 0.015 }),
    ring(tz, 0.315, 0.11, 0.312, 0.328, { rt: 0.01, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r, r * 1.16, [wz, -wz], 0.022)
  for (const z of [wz, -wz]) flare(k, h, 'paint', 0.34, r - 0.004, z, r * 1.22, 0.04)
  if (!fit.hood) stripes(k, S, 0.58, 0.24)
  const glass = house(k, h, { zf: 0.24, rf: 0.1, rr: -0.25, zb: -0.36, base: 0.322, tb: 0.33, wb: 0.305, wr: 0.275, top: 0.56, sag: 0.004 })
  for (const sd of SIDES) {
    const p = glass.near(-0.04).pts
    h.bar(k, 'black', [sd * (p[1][0] + 0.004), p[1][1], -0.04], [sd * (p[2][0] + 0.004), p[2][1], -0.04], 0.02)
  }
  cabin(k, h, { seatY: 0.14, seatZ: -0.06, dashZ: 0.17, dashY: 0.31 })
  roundel(k, S, 0.2, 0.0)
  // Shark nose: twin round lamps a side in a black band, two small grilles in the middle.
  k.add('black', box(0.6, 0.075, 0.008), [0, 0.255, fz + 0.002])
  for (const sd of SIDES) for (const x of [0.15, 0.24]) roundLamp(k, sd * x, 0.25, fz + 0.006, 0.027, 1)
  for (const sd of SIDES) grille(k, sd * 0.035, 0.25, fz + 0.004, 0.05, 0.06, 4, true, 'chrome')
  if (!fit.kit) {
    k.add('black', rbox(0.66, 0.07, 0.04, 0.012), [0, 0.15, fz + 0.012])
    k.add('black', box(0.66, 0.012, 0.06), [0, 0.105, fz + 0.01])
    for (const sd of SIDES) k.add('black', rbox(0.03, 0.04, 0.45, 0.012), [sd * 0.34, 0.1, 0])
    k.add('black', rbox(0.66, 0.07, 0.04, 0.012), [0, 0.15, tz - 0.012])
  }
  if (!fit.kit) plate(k, 0.15, fz + 0.034, 1)
  for (const sd of SIDES) taillamp(k, sd * 0.2, 0.27, tz, 0.2, 0.06)
  plate(k, 0.27, tz - 0.004, -1)
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('black', box(0.02, 0.05, 0.03), [sd * 0.22, 0.355, -0.54])
    k.add('black', rbox(0.62, 0.016, 0.11, 0.006), [0, 0.385, -0.55], [0.1, 0, 0])
  }
  if (!fit.exhaust) pipe(k, -0.2, 0.11, tip(fit, tz - 0.035), 0.018)
  dress(k, h, S, { cowl: [0.24, 0.322, 0.5], doors: [0.2, -0.04, 0.1, 0.305], badge: [0.3, fz + 0.002, 0.31, tz], antenna: [0.29, 0.33, -0.45] })
  brakes(k, h, well, wz, r)
}
