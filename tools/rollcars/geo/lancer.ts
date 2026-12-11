import { CircleGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, slab } from '../exoticCars'
import { Loft, SIDES, body, cabin, dome, oval, stripes } from './kit'

// Saltflat Lancer: a land-speed record car. A long, narrow fuselage drawn out to a needle nose,
// each wheel shut inside its own streamlined pod out on a strut, a little bubble for the
// driver, one tall fin at the tail and a parachute pack under it.
export const LANCER = { len: 1.7, wid: 0.72, wheel: 0.14 }

export function lancerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = LANCER.wheel
  const wz = LANCER.len * 0.33
  const wx = 0.3
  const fz = 0.86
  const tz = -0.86
  const S = body(k, [
    oval(fz, 0.008, 0.2, 0.008),
    oval(0.72, 0.06, 0.2, 0.05),
    oval(0.45, 0.13, 0.215, 0.095),
    oval(0.05, 0.165, 0.23, 0.12),
    oval(-0.4, 0.155, 0.235, 0.11),
    oval(-0.75, 0.12, 0.24, 0.09),
    oval(tz, 0.08, 0.24, 0.065),
  ], 'paint', 4, 4, 5)
  stripes(k, S, 0.7, 0.0, 0.04, 0.03)
  // Wheel pods: a teardrop over each wheel, open underneath, on a strut from the fuselage.
  for (const z of [wz, -wz]) for (const sd of SIDES) {
    const pod = new Loft([
      oval(z + 0.24, 0.01, 0.17, 0.02),
      oval(z + 0.15, 0.075, 0.17, 0.13),
      oval(z, 0.09, 0.165, 0.15),
      oval(z - 0.16, 0.08, 0.17, 0.13),
      oval(z - 0.3, 0.01, 0.18, 0.02),
    ], 5)
    const g = pod.geometry({ capFront: true, capBack: true })
    // Cut away the bottom: squash the points under the axle up so the tyre shows at the road.
    const p = g.getAttribute('position')
    for (let i = 0; i < p.count; i++) if (p.getY(i) < 0.07) p.setY(i, 0.07)
    g.computeVertexNormals()
    k.add('paint', g, [sd * wx, 0, 0])
    h.bar(k, 'dark', [sd * 0.14, 0.22, z], [sd * (wx - 0.08), 0.24, z], 0.03)
    k.add('lamp', new CircleGeometry(0.014, 10), [sd * wx, 0.18, z + 0.235])
  }
  // The driver's bubble, a slim intake each side and a racing number roundel.
  dome(k, [0, 0.32, -0.15], [0.1, 0.1, 0.22])
  cabin(k, h, { seatY: 0.2, seatZ: -0.2, dashZ: -0.02, dashY: 0.32, seats: 1, back: 0.1, w: 0.12 })
  for (const sd of SIDES) {
    k.add('black', box(0.004, 0.035, 0.16), [sd * 0.16, 0.25, 0.25])
    k.add('cream', new CircleGeometry(0.04, 18), [sd * 0.167, 0.23, -0.4], [0, (sd * Math.PI) / 2, 0])
  }
  k.add('chrome', new SphereGeometry(0.01, 8, 6), [0, 0.2, fz + 0.003])
  // Tail: one tall fin with a red lamp, a parachute pack and a jet nozzle.
  if (!fit.spoiler) {
    k.add('paint', slab([[-0.45, 0.3], [-0.84, 0.29], [-0.92, 0.66], [-0.8, 0.66]], 0.016), [0, 0, 0], [0, -Math.PI / 2, 0])
    k.add('tail', box(0.02, 0.02, 0.1), [0, 0.66, -0.86])
  }
  k.add('dark', new CylinderGeometry(0.04, 0.04, 0.12, 12), [0, 0.32, -0.82], [Math.PI / 2, 0, 0])
  k.add('chrome', new CylinderGeometry(0.055, 0.065, 0.05, 16), [0, 0.24, tz - 0.01], [Math.PI / 2, 0, 0])
  k.add('tail', new CircleGeometry(0.045, 16), [0, 0.24, tz - 0.037], [0, Math.PI, 0])
}
