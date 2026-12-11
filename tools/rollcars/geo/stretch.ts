import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, glassRing, greenhouse, rbox } from '../exoticCars'
import { Loft, SIDES, body, brakes, cabin, pipe, rr, slot, wells, stripes } from './kit'

// Grandview Stretch: an extra-long limousine. A long squared-off body, an upright chrome grille
// with square lamps, a glass house that runs most of the length with a pillar between each
// of its four side windows, a chrome belt, and a roof aerial.
export const STRETCH = { len: 2.0, wid: 0.72, wheel: 0.15 }

export function stretchGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = STRETCH.wheel
  const wz = STRETCH.len * 0.33
  const fz = 1.0
  const tz = -1.0
  const S = body(k, [
    rr(fz, 0.33, 0.1, 0.3, 0.025, 0.03),
    rr(0.96, 0.355, 0.09, 0.335, 0.025, 0.03),
    rr(0.5, 0.36, 0.09, 0.345, 0.025, 0.035),
    rr(-0.5, 0.36, 0.09, 0.35, 0.025, 0.035),
    rr(-0.96, 0.355, 0.09, 0.345, 0.025, 0.03),
    rr(tz, 0.33, 0.1, 0.33, 0.025, 0.03),
  ], 'paint', 4, 4, 3)
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.96, 0.52)
  stripes(k, S, -0.82, -0.98, 0.05, 0.045, 3)
  const glass = new Loft([
    glassRing(0.5, 0.33, 0.345, 0.32, 0.355, false),
    glassRing(0.36, 0.33, 0.345, 0.3, 0.54, false),
    glassRing(-0.65, 0.33, 0.345, 0.3, 0.545, false),
    glassRing(-0.8, 0.33, 0.345, 0.32, 0.36, false),
  ], 3)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.36, -0.66], pillar: [0.5, 0.36], belt: [0.5, -0.8], mirror: [0.46, 0.34, 0.36] })
  for (const sd of SIDES) {
    // Pillars between the side windows, door cuts and handles under them, a chrome belt.
    for (const z of [0.1, -0.17, -0.44]) {
      k.add('black', box(0.012, 0.18, 0.04), [sd * 0.305, 0.44, z])
      if (!fit.kit) k.add('dark', box(0.004, 0.24, 0.004), [sd * 0.362, 0.22, z])
      k.add('chrome', rbox(0.006, 0.012, 0.045, 0.003), [sd * 0.363, 0.3, z - 0.05])
    }
    k.add('chrome', box(0.008, 0.01, 1.85), [sd * 0.362, 0.34, 0])
    if (!fit.kit) k.add('chrome', box(0.008, 0.01, 1.6), [sd * 0.362, 0.12, 0])
  }
  cabin(k, h, { seatY: 0.17, seatZ: 0.18, dashZ: 0.42, dashY: 0.33 })
  // Two long facing benches in the back.
  for (const z of [-0.2, -0.62]) k.add('seat', rbox(0.54, 0.08, 0.14, 0.03), [0, 0.2, z])
  // Nose: an upright chrome grille, square lamps, a hood ornament and a chrome bumper.
  k.add('chrome', rbox(0.26, 0.15, 0.02, 0.01), [0, 0.215, fz + 0.005])
  k.add('black', box(0.22, 0.12, 0.004), [0, 0.215, fz + 0.016])
  for (let i = -4; i <= 4; i++) k.add('chrome', box(0.006, 0.12, 0.006), [i * 0.024, 0.215, fz + 0.022])
  for (const sd of SIDES) {
    k.add('chrome', box(0.1, 0.07, 0.008), [sd * 0.23, 0.24, fz + 0.002])
    slot(k, 'lamp', sd * 0.23, 0.24, fz + 0.004, 0.085, 0.055, 1)
    slot(k, 'amber', sd * 0.3, 0.17, fz, 0.05, 0.025, 1)
  }
  k.add('chrome', rbox(0.02, 0.04, 0.05, 0.008), [0, 0.355, 0.95])
  if (!fit.kit) k.add('chrome', rbox(0.72, 0.05, 0.05, 0.02), [0, 0.12, fz + 0.015])
  // Tail: wide lamps, a chrome bumper, a plate and twin pipes.
  for (const sd of SIDES) slot(k, 'tail', sd * 0.23, 0.27, tz, 0.15, 0.06, -1)
  k.add('black', box(0.12, 0.05, 0.006), [0, 0.22, tz - 0.003])
  if (!fit.kit) k.add('chrome', rbox(0.72, 0.05, 0.05, 0.02), [0, 0.12, tz - 0.015])
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.24, 0.08, tz - 0.02, 0.016)
  // The roof aerial at the back.
  k.add('chrome', new CylinderGeometry(0.003, 0.004, 0.16, 6), [0.1, 0.63, -0.62])
  k.add('chrome', new SphereGeometry(0.008, 8, 6), [0.1, 0.71, -0.62])
  brakes(k, h, well, wz, r)
}
