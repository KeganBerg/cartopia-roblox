import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, stripes, tip, wells } from './kit'

// Liberty Sidewinder: a long-nosed American sports car. A pointed shark nose falling low
// between tall rounded front fenders, a narrow waist, the cabin far back under a bubble back
// window, swelling rear hips, a kicked-up tail and four round tail lamps. Our own drawing.
export const SHAPE = { body: 0.2, cabinZ: -0.17, cabinLen: 0.56, cabinH: 0.18, taper: 0.4, fastback: 0.62, hood: 0.02, drop: 0.03, nose: 0.1 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.22 * 0.33
  const fz = 0.61
  const tz = -0.61
  const S = body(k, [
    ring(fz, 0.26, 0.1, 0.15, 0.17, { rt: 0.03, rb: 0.03, crown: -0.004 }),
    ring(0.56, 0.31, 0.085, 0.21, 0.23, { rt: 0.03, crown: -0.012 }),
    ring(0.4, 0.352, 0.08, 0.3, 0.315, { rt: 0.035, crown: -0.06 }),
    ring(0.24, 0.345, 0.08, 0.295, 0.31, { rt: 0.035, crown: -0.04 }),
    ring(0.0, 0.33, 0.08, 0.275, 0.29, { rt: 0.03, pin: 0.012 }),
    ring(-0.3, 0.355, 0.08, 0.3, 0.315, { rt: 0.035 }),
    ring(-0.48, 0.355, 0.085, 0.305, 0.322, { rt: 0.03 }),
    ring(-0.58, 0.336, 0.1, 0.31, 0.33, { rt: 0.015 }),
    ring(tz, 0.32, 0.11, 0.31, 0.328, { rt: 0.012, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.56, 0.12, 0.05, 0.04, 6)
  house(k, h, { zf: 0.1, rf: -0.07, rr: -0.24, zb: -0.52, base: 0.29, tb: 0.318, wb: 0.29, wr: 0.235, top: 0.46, sag: 0.01, roofTo: -0.28 })
  cabin(k, h, { seatY: 0.12, seatZ: -0.17, dashZ: 0.03, dashY: 0.27 })
  // Gills behind the front wheels, slim lamps lying in the nose.
  for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('black', box(0.008, 0.06, 0.012), [sd * 0.345, 0.22, 0.17 - i * 0.025], [0.3, 0, 0])
  for (const sd of SIDES) S.top('lamp', box(0.09, 0.05, 0.004), sd * 0.2, 0.5, 0.003, sd * 0.3)
  k.add('black', rbox(0.34, 0.035, 0.01, 0.015), [0, 0.13, fz])
  if (!fit.kit) plate(k, 0.14, Math.max(nose(S, 0, 0.14, 0.12, 0.045), fz + 0.0055), 1)
  // Four round lamps under the kicked-up tail, four pipes in the middle.
  for (const sd of SIDES) for (const x of [0.13, 0.23]) roundLamp(k, sd * x, 0.275, tz - 0.002, 0.028, -1, 'tail', 'black')
  plate(k, 0.2, tz - 0.004, -1)
  if (!fit.kit) k.add('black', rbox(0.52, 0.04, 0.03, 0.012), [0, 0.13, tz - 0.004])
  if (!fit.exhaust) for (const x of [-0.06, -0.02, 0.02, 0.06]) pipe(k, x, 0.13, tip(fit, tz - 0.025), 0.014)
  // Side pipes under the doors, T-top panels.
  if (!fit.exhaust && !fit.kit) for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.42, 10), [sd * 0.355, 0.11, -0.02], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) k.add('black', rbox(0.1, 0.006, 0.13, 0.003), [sd * 0.07, 0.4735, -0.15])
  dress(k, h, S, { cowl: [0.1, 0.29, 0.48], doors: [0.06, -0.22, 0.1, 0.28], badge: [0.19, 0.6, 0.32, -0.61], rep: [0.25, 0.25] })
  brakes(k, h, well, wz, r)
}
