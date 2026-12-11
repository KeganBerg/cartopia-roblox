import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { bodyRing, box, glassRing, greenhouse, poly, slab } from '../exoticCars'
import { Loft, SIDES, Surface, brakes, cabin, pipe, slot, wells, stripes } from './kit'

// Vesper Nightwing: a dark gothic coupe. A long pointed hood with a ridge down its middle,
// slit lamps, a low bubble cabin set well back, and two tall bat-wing fins that sweep up off
// the rear fenders, their trailing edges scalloped like wings, with red lamps along them.
export const NIGHTWING = { len: 1.4, wid: 0.78, wheel: 0.15 }

export function nightwingGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = NIGHTWING.wheel
  const wz = NIGHTWING.len * 0.33
  const fz = 0.69
  const tz = -0.69
  const loft = new Loft([
    bodyRing(fz, 0.24, 0.09, 0.12, 0.14, 0.04, 0.17),
    bodyRing(0.6, 0.33, 0.08, 0.16, 0.19, 0.06, 0.2),
    bodyRing(0.4, 0.37, 0.075, 0.21, 0.245, 0.08, 0.235),
    bodyRing(0.1, 0.37, 0.075, 0.225, 0.26, 0.2, 0.25),
    bodyRing(-0.2, 0.38, 0.075, 0.235, 0.27, 0.22, 0.26),
    bodyRing(-0.5, 0.375, 0.08, 0.245, 0.28, 0.22, 0.27),
    bodyRing(tz, 0.33, 0.1, 0.245, 0.27, 0.2, 0.26),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.66, 0.16, 0.07)
  const glass = new Loft([
    glassRing(0.14, 0.3, 0.255, 0.27, 0.27, true),
    glassRing(0.04, 0.3, 0.26, 0.25, 0.36, true),
    glassRing(-0.18, 0.3, 0.265, 0.24, 0.385, true),
    glassRing(-0.36, 0.3, 0.27, 0.22, 0.33, true),
    glassRing(-0.46, 0.27, 0.272, 0.17, 0.285, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.04, -0.3], pillar: [0.14, 0.04], belt: [0.14, -0.46], mirror: [0.1, 0.3, 0.28], roofPart: 'black' })
  cabin(k, h, { seatY: 0.13, seatZ: -0.14, dashZ: 0.08, dashY: 0.25 })
  // The hood's middle ridge: a raised black fin down to the nose.
  if (!fit.hood) for (let i = 0; i < 6; i++) {
    const z0 = 0.66 - i * 0.09
    h.bar(k, 'black', [0, S.y(0, z0) + 0.006, z0], [0, S.y(0, z0 - 0.09) + 0.006, z0 - 0.09], 0.014)
  }
  // Bat wings: up off each rear fender, leaning out, the trailing edge cut in three scallops.
  if (!fit.spoiler) for (const sd of SIDES) {
    const wing: [number, number][] = [
      [0.0, 0.25], [-0.62, 0.26], [-0.8, 0.62], [-0.72, 0.56], [-0.66, 0.6], [-0.6, 0.48], [-0.52, 0.52], [-0.44, 0.38], [-0.32, 0.4],
    ]
    k.add('paint', slab(wing, 0.02).rotateX(-sd * 0.18), [sd * 0.3, 0, 0], [0, -Math.PI / 2, 0])
    // Red lamps along the wing's top edge.
    k.add('tail', slab([[-0.62, 0.27], [-0.79, 0.6], [-0.775, 0.61], [-0.605, 0.28]], 0.024).rotateX(-sd * 0.18), [sd * 0.3, 0, 0], [0, -Math.PI / 2, 0])
  }
  // Nose: two slit lamps raked back, a black pointed grille between them.
  for (const sd of SIDES) {
    const q = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    k.add('black', poly(q([[0.07, 0.13], [0.23, 0.14], [0.24, 0.165], [0.08, 0.15]])), [0, 0, fz + 0.002])
    k.add('lamp', poly(q([[0.09, 0.135], [0.22, 0.143], [0.228, 0.158], [0.095, 0.147]])), [0, 0, fz + 0.004])
  }
  k.add('black', poly([[-0.06, 0.12], [0.06, 0.12], [0, 0.16]]), [0, 0, fz + 0.007])
  if (!fit.kit) k.add('dark', box(0.4, 0.03, 0.004), [0, 0.1, fz + 0.002])
  // Sides: a black scalloped intake ahead of each rear wheel.
  for (const sd of SIDES) S.wall('black', poly([[-0.09, 0.03], [0.07, 0.0], [0.05, -0.025], [-0.06, -0.02]]), sd, -0.12, 0.17, 0.003)
  // Tail: a red bar across, quad pipes.
  slot(k, 'tail', 0, 0.22, tz, 0.5, 0.02, -1)
  k.add('black', box(0.56, 0.06, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust && !fit.kit) for (const x of [-0.18, -0.12, 0.12, 0.18]) pipe(k, x, 0.13, tz - 0.01, 0.018)
  brakes(k, h, well, wz, r)
}
