import { CircleGeometry, ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, rbox, slab } from '../exoticCars'
import { SIDES, body, brakes, cabin, dome, oval, roundLamp, slot, wells, stripes } from './kit'

// Atomo Jetsetter: a 1950s space-age dream car. A round pontoon body, a clear bubble roof over
// the whole cabin, a chrome bumper with two bullet cones, hooded round lamps, a chrome spear
// down each side, and two jet pods on the rear quarters glowing at their tails, with fins.
export const JETSETTER = { len: 1.46, wid: 0.76, wheel: 0.15 }

export function jetsetterGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = JETSETTER.wheel
  const wz = JETSETTER.len * 0.33
  const fz = 0.71
  const tz = -0.71
  const S = body(k, [
    oval(fz, 0.22, 0.21, 0.08),
    oval(0.64, 0.32, 0.215, 0.115),
    oval(0.4, 0.37, 0.22, 0.13),
    oval(-0.2, 0.37, 0.22, 0.135),
    oval(-0.55, 0.35, 0.225, 0.125),
    oval(tz, 0.25, 0.23, 0.09),
  ], 'paint', 4, 4, 5)
  const well = wells(k, S, wz, r, r * 1.15)
  stripes(k, S, 0.66, 0.24, 0.06)
  // The bubble roof, a chrome ring round its foot, the cabin inside.
  dome(k, [0, 0.33, -0.04], [0.29, 0.24, 0.42])
  k.add('chrome', new TorusGeometry(1, 0.025, 5, 32), [0, 0.335, -0.04], [Math.PI / 2, 0, 0], [0.29, 0.42, 0.8])
  cabin(k, h, { seatY: 0.2, seatZ: -0.12, dashZ: 0.18, dashY: 0.34 })
  // Chrome spear down each side, swooping down toward the tail.
  for (const sd of SIDES) {
    let prev: [number, number, number] | null = null
    for (let i = 0; i <= 8; i++) {
      const z = 0.6 - i * 0.15
      const y = 0.27 - 0.06 * Math.sin((i / 8) * Math.PI * 0.8)
      const p: [number, number, number] = [sd * (S.side(z) + 0.004), y, z]
      if (prev) h.bar(k, 'chrome', prev, p, 0.012)
      prev = p
    }
  }
  // Jet pods on the rear quarters: a painted barrel, a chrome nose, glowing exhaust, a fin.
  for (const sd of SIDES) {
    const x = sd * 0.28
    const y = 0.36
    k.add('paint', new CylinderGeometry(0.065, 0.075, 0.5, 18), [x, y, -0.42], [Math.PI / 2, 0, 0])
    k.add('chrome', new SphereGeometry(0.065, 14, 8), [x, y, -0.17], [0, 0, 0], [1, 1, 1.4])
    k.add('chrome', new TorusGeometry(0.075, 0.01, 5, 18), [x, y, -0.66])
    k.add('black', new CircleGeometry(0.066, 18), [x, y, -0.672], [0, Math.PI, 0])
    k.add('tail', new CircleGeometry(0.045, 18), [x, y, -0.675], [0, Math.PI, 0])
    k.add('amber', new CircleGeometry(0.02, 12), [x, y, -0.678], [0, Math.PI, 0])
    if (!fit.spoiler) k.add('paint', slab([[-0.4, 0.41], [-0.66, 0.41], [-0.7, 0.56], [-0.62, 0.56]], 0.014), [x, 0, 0], [0, -Math.PI / 2, 0])
  }
  // Nose: chrome bumper with two bullet cones, hooded round lamps, a grille mouth.
  k.add('chrome', rbox(0.6, 0.05, 0.06, 0.02), [0, 0.15, fz])
  for (const sd of SIDES) {
    k.add('chrome', new ConeGeometry(0.03, 0.09, 14), [sd * 0.17, 0.17, fz + 0.06], [Math.PI / 2, 0, 0])
    roundLamp(k, sd * 0.24, 0.25, 0.6, 0.04, 1)
    k.add('chrome', new SphereGeometry(0.055, 12, 6, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.24, 0.27, 0.59], [0.3, 0, 0], [1, 0.7, 1])
  }
  k.add('black', rbox(0.22, 0.05, 0.02, 0.02), [0, 0.2, fz + 0.004])
  for (let i = -3; i <= 3; i++) k.add('chrome', box(0.006, 0.04, 0.008), [i * 0.028, 0.2, fz + 0.016])
  // Tail: a chrome bumper and a lamp on each side under the pods.
  if (!fit.kit) k.add('chrome', rbox(0.5, 0.04, 0.05, 0.02), [0, 0.16, tz])
  for (const sd of SIDES) slot(k, 'tail', sd * 0.13, 0.23, tz + 0.01, 0.08, 0.03, -1)
  // A space-age aerial with a ball on top.
  k.add('chrome', new CylinderGeometry(0.003, 0.003, 0.14, 6), [-0.3, 0.5, -0.58])
  k.add('chrome', new SphereGeometry(0.015, 10, 6), [-0.3, 0.57, -0.58])
  brakes(k, h, well, wz, r)
}
