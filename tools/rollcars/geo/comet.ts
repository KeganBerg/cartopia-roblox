import { CircleGeometry, ConeGeometry, CylinderGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { slab } from '../exoticCars'
import { SIDES, body, cabin, dome, oval, roundLamp, stripes } from './kit'

// Orbita Comet: a rocket car. A round rocket body with a chrome nose cone and a red band, a
// glass dome over the cockpit, three rocket nozzles glowing at the tail, three fins, and
// the wheels out on short arms under round mudguards.
export const COMET = { len: 1.56, wid: 0.78, wheel: 0.14 }

export function cometGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = COMET.wheel
  const wz = COMET.len * 0.33
  const wx = 0.33
  const fz = 0.66
  const tz = -0.7
  const S = body(k, [
    oval(fz, 0.1, 0.3, 0.1),
    oval(0.5, 0.17, 0.3, 0.17),
    oval(0.2, 0.21, 0.3, 0.21),
    oval(-0.3, 0.215, 0.3, 0.215),
    oval(-0.6, 0.2, 0.3, 0.2),
    oval(tz, 0.18, 0.3, 0.18),
  ], 'paint', 4, 4, 5)
  stripes(k, S, 0.48, 0.2, 0.05, 0.04, 4)
  stripes(k, S, -0.25, -0.66, 0.05, 0.04, 5)
  // Chrome nose cone and a red band behind it.
  k.add('chrome', new ConeGeometry(0.1, 0.2, 20), [0, 0.3, fz + 0.098], [Math.PI / 2, 0, 0])
  k.add('tail', new TorusGeometry(0.175, 0.015, 6, 28), [0, 0.3, 0.5])
  // Cockpit dome.
  dome(k, [0, 0.47, 0.02], [0.13, 0.13, 0.24])
  k.add('chrome', new TorusGeometry(1, 0.02, 5, 28), [0, 0.475, 0.02], [Math.PI / 2, 0, 0], [0.13, 0.24, 0.6])
  cabin(k, h, { seatY: 0.35, seatZ: -0.03, dashZ: 0.15, dashY: 0.47, seats: 1, back: 0.1, w: 0.12 })
  // Wheels on arms under round mudguards; lamps on the cheeks.
  for (const z of [wz, -wz]) for (const sd of SIDES) {
    h.bar(k, 'dark', [sd * 0.17, 0.22, z], [sd * (wx - 0.07), r, z], 0.03)
    k.add('paint', new TorusGeometry(r * 1.2, 0.03, 6, 14, Math.PI), [sd * wx, r, z], [0, Math.PI / 2, 0], [1, 1, 2.6])
  }
  for (const sd of SIDES) roundLamp(k, sd * 0.11, 0.33, 0.585, 0.035, 1)
  // Three nozzles: one high, two low, chrome bells with fire inside.
  const noz: [number, number][] = [[0, 0.39], [-0.1, 0.23], [0.1, 0.23]]
  if (!fit.exhaust) for (const [x, y] of noz) {
    k.add('chrome', new CylinderGeometry(0.055, 0.075, 0.1, 18, 1, true), [x, y, tz - 0.04], [-Math.PI / 2, 0, 0])
    k.add('black', new CircleGeometry(0.06, 18), [x, y, tz - 0.02], [0, Math.PI, 0])
    k.add('amber', new CircleGeometry(0.045, 18), [x, y, tz - 0.03], [0, Math.PI, 0])
    k.add('tail', new CircleGeometry(0.025, 14), [x, y, tz - 0.035], [0, Math.PI, 0])
  }
  // Three fins: one up top, two swept out low.
  if (!fit.spoiler) {
    const fin: [number, number][] = [[-0.35, 0], [-0.7, 0], [-0.78, 0.24], [-0.66, 0.24]]
    k.add('paint', slab(fin.map(([z, y]) => [z, y + 0.48]), 0.016), [0, 0, 0], [0, -Math.PI / 2, 0])
    for (const sd of SIDES) k.add('paint', slab(fin, 0.016).rotateX(-sd * 2.1), [sd * 0.17, 0.25, 0], [0, -Math.PI / 2, 0])
  }
}
