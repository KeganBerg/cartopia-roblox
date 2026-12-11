import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, glassRing } from '../exoticCars'
import { Loft, SIDES, body, brakes, cabin, rr, slot, stripes } from './kit'

// Zenon Paradox: a car coming apart. A dark chassis with a glowing core along its middle, and
// every body panel (nose, hood, doors, rear pods, roof, tail) floating a little way off it,
// with gaps between them that show the light inside.
export const PARADOX = { len: 1.4, wid: 0.8, wheel: 0.145 }

export function paradoxGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PARADOX.wheel
  const wz = PARADOX.len * 0.33
  // Chassis: a dark tub, a glowing core in it.
  body(k, [rr(0.6, 0.22, 0.07, 0.17, 0.03, 0.03), rr(-0.6, 0.22, 0.07, 0.17, 0.03, 0.03)], 'dark', 4, 4, 1)
  k.add('display', box(0.16, 0.05, 1.1), [0, 0.2, 0])
  k.add('display', box(0.5, 0.03, 0.03), [0, 0.2, wz])
  k.add('display', box(0.5, 0.03, 0.03), [0, 0.2, -wz])
  // Nose, floating forward and up.
  body(k, [rr(0.74, 0.24, 0.1, 0.17, 0.02, 0.04), rr(0.68, 0.36, 0.09, 0.21, 0.02, 0.05), rr(0.6, 0.37, 0.09, 0.22, 0.02, 0.05)])
  // Hood: a thin shell floating over the front wheels.
  const hood = body(k, [rr(0.54, 0.36, 0.23, 0.26, 0.01, 0.02), rr(0.22, 0.37, 0.25, 0.29, 0.01, 0.02)])
  stripes(k, hood, 0.52, 0.24, 0.06, 0.045, 4)
  // Doors: a panel standing off each side.
  for (const sd of SIDES) {
    k.add('paint', box(0.025, 0.17, 0.38), [sd * 0.43, 0.2, -0.04], [0, 0, sd * 0.08])
    k.add('display', box(0.006, 0.17, 0.006), [sd * 0.4, 0.2, 0.16])
    k.add('display', box(0.006, 0.17, 0.006), [sd * 0.4, 0.2, -0.24])
    // Front fender blades over the front wheels.
    k.add('paint', box(0.02, 0.06, 0.32), [sd * 0.41, 0.33, wz], [0, 0, sd * -0.3])
  }
  // Rear pods: a floating fender block over each rear wheel.
  for (const sd of SIDES) {
    const g = new Loft([rr(-0.27, 0.1, 0.2, 0.3, 0.02, 0.04), rr(-0.6, 0.1, 0.2, 0.31, 0.02, 0.04)], 1).geometry({ capFront: true, capBack: true })
    k.add('paint', g, [sd * 0.33, 0.03, 0])
  }
  // Tail block, floating back.
  body(k, [rr(-0.66, 0.34, 0.1, 0.25, 0.02, 0.04), rr(-0.74, 0.3, 0.11, 0.23, 0.02, 0.04)])
  // Canopy and a roof panel floating above it.
  const glass = new Loft([
    glassRing(0.2, 0.28, 0.2, 0.27, 0.22, true),
    glassRing(0.1, 0.29, 0.2, 0.25, 0.37, true),
    glassRing(-0.2, 0.29, 0.2, 0.24, 0.39, true),
    glassRing(-0.38, 0.25, 0.2, 0.18, 0.28, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  k.add('paint', box(0.42, 0.02, 0.36), [0, 0.45, -0.06])
  k.add('display', box(0.36, 0.006, 0.3), [0, 0.432, -0.06])
  cabin(k, h, { seatY: 0.14, seatZ: -0.1, dashZ: 0.12, dashY: 0.24 })
  // Lamps: a glowing slit on the floating nose, a red one on the floating tail.
  slot(k, 'lamp', 0, 0.16, 0.742, 0.36, 0.016, 1)
  slot(k, 'tail', 0, 0.2, -0.742, 0.44, 0.016, -1)
  brakes(k, h, 0.38, wz, r)
}
