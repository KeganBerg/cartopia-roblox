import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, rbox } from '../exoticCars'
import { SIDES, body, brakes, cabin, pipe, roundLamp, rr, slot, wells, stripes } from './kit'

// Ferro Fireline: a rescue truck. A short-nosed tall cab with a light bar on its roof, then a
// tall equipment body with three roller-shutter lockers down each side, a white band along the
// sides, and a ladder carried on top the whole length.
export const FIRELINE = { len: 1.44, wid: 0.76, wheel: 0.18 }

export function firelineGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = FIRELINE.wheel
  const wz = FIRELINE.len * 0.33
  const fz = 0.72
  const tz = -0.72
  const cab = body(k, [
    rr(fz, 0.37, 0.15, 0.43, 0.03, 0.04),
    rr(0.69, 0.38, 0.14, 0.46, 0.03, 0.05),
    rr(0.5, 0.38, 0.14, 0.48, 0.03, 0.05),
    rr(0.44, 0.38, 0.14, 0.74, 0.03, 0.05),
    rr(0.2, 0.38, 0.14, 0.75, 0.03, 0.05),
  ], 'paint', 4, 4, 2)
  const well = wells(k, cab, wz, r)
  stripes(k, cab, 0.7, 0.5, 0.07, 0.05, 3)
  const back = body(k, [
    rr(0.17, 0.38, 0.14, 0.72, 0.02, 0.02),
    rr(tz, 0.38, 0.14, 0.72, 0.02, 0.02),
  ], 'paint', 4, 4, 1)
  wells(k, back, wz, r)
  // Windscreen raked up from the cowl, side windows.
  k.add('black', box(0.66, 0.22, 0.004), [0, 0.6, 0.47], [-0.12, 0, 0])
  k.add('glass', box(0.62, 0.2, 0.004), [0, 0.6, 0.474], [-0.12, 0, 0])
  for (const sd of SIDES) {
    k.add('glass', box(0.004, 0.16, 0.2), [sd * 0.382, 0.62, 0.32])
    k.add('dark', box(0.004, 0.26, 0.004), [sd * 0.382, 0.58, 0.2])
    k.add('black', rbox(0.006, 0.014, 0.05, 0.004), [sd * 0.383, 0.5, 0.24])
    h.bar(k, 'black', [sd * 0.38, 0.6, 0.44], [sd * 0.4, 0.62, 0.43], 0.012)
    k.add('black', rbox(0.035, 0.1, 0.035, 0.008), [sd * 0.41, 0.6, 0.43])
    // Lockers: three roller shutters down the side, each ribbed, with a handle at the foot.
    for (const z of [0.02, -0.26, -0.54]) {
      k.add('dark', box(0.006, 0.25, 0.24), [sd * 0.381, 0.565, z])
      for (let i = 0; i < 6; i++) k.add('chrome', box(0.01, 0.008, 0.22), [sd * 0.384, 0.46 + i * 0.04, z])
      k.add('black', box(0.01, 0.015, 0.08), [sd * 0.386, 0.45, z])
    }
    // A white band along the sides under the lockers and round the cab.
    k.add('cream', box(0.006, 0.026, 1.36), [sd * 0.382, 0.405, 0.0])
    // Ladder rails over the whole length.
    h.bar(k, 'chrome', [sd * 0.16, 0.8, 0.55], [sd * 0.16, 0.8, tz + 0.03], 0.018)
  }
  for (let i = 0; i < 12; i++) {
    const z = 0.5 - i * 0.11
    h.bar(k, 'chrome', [-0.16, 0.8, z], [0.16, 0.8, z], 0.012)
  }
  for (const z of [0.3, -0.2, -0.65]) for (const sd of SIDES) h.bar(k, 'dark', [sd * 0.16, 0.73, z], [sd * 0.16, 0.79, z], 0.014)
  // Roof light bar on the cab: red, white and amber lamps.
  k.add('black', rbox(0.62, 0.05, 0.1, 0.015), [0, 0.775, 0.33])
  for (let i = 0; i < 6; i++) {
    const x = -0.25 + i * 0.1
    k.add(i % 3 === 1 ? 'lamp' : i % 3 === 0 ? 'tail' : 'amber', box(0.08, 0.035, 0.104), [x, 0.78, 0.33])
  }
  cabin(k, h, { seatY: 0.27, seatZ: 0.26, dashZ: 0.4, dashY: 0.5, x: 0.15 })
  // Nose: a chrome grille, round lamps, a push bar.
  k.add('chrome', box(0.36, 0.17, 0.008), [0, 0.32, fz + 0.003])
  for (let i = 0; i < 6; i++) k.add('black', box(0.33, 0.012, 0.006), [0, 0.26 + i * 0.024, fz + 0.007])
  for (const sd of SIDES) {
    roundLamp(k, sd * 0.27, 0.34, fz + 0.003, 0.045, 1)
    slot(k, 'amber', sd * 0.27, 0.25, fz, 0.06, 0.025, 1)
    slot(k, 'tail', sd * 0.3, 0.43, fz, 0.05, 0.025, 1)
  }
  if (!fit.kit) k.add('black', rbox(0.76, 0.07, 0.06, 0.02), [0, 0.18, fz + 0.02])
  if (!fit.kit) {
    for (const x of [-0.18, 0.18]) h.bar(k, 'chrome', [x, 0.18, fz + 0.03], [x, 0.36, fz + 0.03], 0.02)
    h.bar(k, 'chrome', [-0.2, 0.36, fz + 0.03], [0.2, 0.36, fz + 0.03], 0.02)
  }
  // Back: tall lamp columns at the corners, a step and a pipe.
  for (const sd of SIDES) {
    slot(k, 'tail', sd * 0.32, 0.5, tz, 0.06, 0.2, -1)
    slot(k, 'amber', sd * 0.32, 0.36, tz, 0.06, 0.05, -1)
    slot(k, 'lamp', sd * 0.32, 0.65, tz, 0.06, 0.04, -1)
  }
  k.add('dark', box(0.5, 0.5, 0.006), [0, 0.45, tz - 0.003])
  if (!fit.kit) k.add('chrome', box(0.6, 0.03, 0.04), [0, 0.16, tz - 0.015])
  if (!fit.exhaust) pipe(k, 0.25, 0.13, tz - 0.02, 0.02)
  brakes(k, h, well, wz, r)
}
