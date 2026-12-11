import { SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, glassRing, poly } from '../exoticCars'
import { Loft, SIDES, body, brakes, cabin, rr, slot, wells, stripes } from './kit'

// Nova Singularity: a sleek dark hypercar inside a giant ring. The ring stands round the back
// half of the car, leaning back, held on two arms, a glowing line round its inside; a black
// sphere sits on the engine deck in a glowing halo.
export const SINGULARITY = { len: 1.4, wid: 0.8, wheel: 0.145 }

export function singularityGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SINGULARITY.wheel
  const wz = SINGULARITY.len * 0.33
  const fz = 0.7
  const tz = -0.7
  const S = body(k, [
    rr(fz, 0.24, 0.09, 0.15, 0.03, 0.05),
    rr(0.55, 0.38, 0.07, 0.22, 0.03, 0.08),
    rr(0.2, 0.4, 0.07, 0.26, 0.03, 0.1),
    rr(-0.2, 0.41, 0.07, 0.27, 0.03, 0.1),
    rr(-0.55, 0.38, 0.08, 0.25, 0.03, 0.09),
    rr(tz, 0.3, 0.1, 0.2, 0.03, 0.06),
  ], 'paint', 4, 4, 5)
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.66, 0.3, 0.06)
  const glass = new Loft([
    glassRing(0.28, 0.3, 0.24, 0.29, 0.25, true),
    glassRing(0.15, 0.31, 0.25, 0.26, 0.36, true),
    glassRing(-0.12, 0.31, 0.26, 0.25, 0.39, true),
    glassRing(-0.32, 0.29, 0.265, 0.22, 0.33, true),
    glassRing(-0.42, 0.24, 0.265, 0.16, 0.28, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.3, 0.26, 0.27], [sd * 0.29, 0.265, -0.42], 0.012)
  cabin(k, h, { seatY: 0.14, seatZ: -0.1, dashZ: 0.14, dashY: 0.27 })
  // The ring: leaning back round the rear half, a glowing line round its inside, on two arms.
  const ry = 0.58
  const rz = -0.22
  const R = 0.5
  k.add('paint', new TorusGeometry(R, 0.04, 10, 48), [0, ry, rz], [-0.3, 0, 0])
  k.add('display', new TorusGeometry(R - 0.042, 0.012, 6, 48), [0, ry, rz], [-0.3, 0, 0])
  k.add('dark', new TorusGeometry(R + 0.03, 0.01, 6, 48), [0, ry, rz], [-0.3, 0, 0])
  for (const sd of SIDES) {
    h.bar(k, 'dark', [sd * (S.side(rz) - 0.02), 0.22, rz], [sd * (R - 0.03), ry, rz], 0.035)
    k.add('chrome', new SphereGeometry(0.03, 10, 6), [sd * (R - 0.03), ry, rz])
  }
  // The black sphere on the engine deck, in a glowing halo.
  const dz = -0.53
  const dy = S.y(0, dz)
  k.add('black', new SphereGeometry(0.06, 16, 10), [0, dy + 0.06, dz])
  k.add('display', new TorusGeometry(0.09, 0.01, 6, 24), [0, dy + 0.06, dz], [Math.PI / 2 - 0.3, 0, 0])
  // Nose: thin glowing brows over black slits; tail: a glowing bar.
  for (const sd of SIDES) {
    const q = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    k.add('black', poly(q([[0.06, 0.12], [0.22, 0.13], [0.22, 0.15], [0.06, 0.14]])), [0, 0, fz + 0.002])
    k.add('display', poly(q([[0.07, 0.135], [0.21, 0.143], [0.21, 0.148], [0.07, 0.14]])), [0, 0, fz + 0.004])
  }
  for (const sd of SIDES) slot(k, 'lamp', sd * 0.12, 0.105, fz + 0.004, 0.06, 0.012, 1)
  slot(k, 'tail', 0, 0.17, tz, 0.5, 0.016, -1)
  if (!fit.kit) k.add('black', box(0.5, 0.05, 0.004), [0, 0.12, tz - 0.002])
  brakes(k, h, well, wz, r)
}
