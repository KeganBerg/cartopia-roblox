import { CircleGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, glassRing, poly, slab } from '../exoticCars'
import { Loft, SIDES, body, cabin, rr, slot, stripes } from './kit'

// Halcyon Hover: a hover car. A smooth teardrop body whose skirts come down almost to the road
// all round, hiding the wheels, with a glowing strip along their foot; a wraparound canopy, a
// thin light across the nose, glowing thruster rings at the tail and two small fins.
export const HOVER = { len: 1.36, wid: 0.8, wheel: 0.12 }

export function hoverGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const fz = 0.68
  const tz = -0.68
  const S = body(k, [
    rr(fz, 0.3, 0.09, 0.19, 0.04, 0.07),
    rr(0.6, 0.43, 0.065, 0.27, 0.04, 0.08),
    rr(0.3, 0.475, 0.055, 0.3, 0.04, 0.08),
    rr(-0.1, 0.48, 0.055, 0.31, 0.04, 0.08),
    rr(-0.45, 0.465, 0.06, 0.3, 0.04, 0.08),
    rr(-0.62, 0.42, 0.07, 0.28, 0.04, 0.07),
    rr(tz, 0.34, 0.09, 0.22, 0.04, 0.07),
  ], 'paint', 4, 4, 5)
  if (!fit.hood) stripes(k, S, 0.64, 0.3, 0.07)
  // Glowing strip round the foot of the skirts.
  for (const sd of SIDES) {
    for (let i = 0; i < 12; i++) {
      const z0 = 0.62 - i * 0.105
      const z1 = z0 - 0.105
      h.bar(k, 'display', [sd * (S.side(z0) - 0.006), 0.07, z0], [sd * (S.side(z1) - 0.006), 0.07, z1], 0.014)
    }
    // A dark seam along each side and a flush door line.
    h.bar(k, 'dark', [sd * (S.side(0.4) + 0.001), 0.2, 0.4], [sd * (S.side(-0.45) + 0.001), 0.2, -0.45], 0.006)
  }
  k.add('display', box(0.5, 0.014, 0.014), [0, 0.075, fz - 0.03])
  k.add('display', box(0.5, 0.014, 0.014), [0, 0.08, tz + 0.03])
  // Wraparound canopy, black framed.
  const glass = new Loft([
    glassRing(0.3, 0.36, 0.26, 0.34, 0.27, true),
    glassRing(0.18, 0.36, 0.27, 0.31, 0.38, true),
    glassRing(-0.08, 0.37, 0.275, 0.3, 0.43, true),
    glassRing(-0.32, 0.36, 0.275, 0.28, 0.39, true),
    glassRing(-0.44, 0.3, 0.27, 0.2, 0.3, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.37, 0.275, 0.3], [sd * 0.37, 0.28, -0.42], 0.012)
  cabin(k, h, { seatY: 0.17, seatZ: -0.1, dashZ: 0.15, dashY: 0.3 })
  // Nose: one thin light across it, a dark intake under it.
  slot(k, 'lamp', 0, 0.17, fz + 0.002, 0.42, 0.014, 1)
  k.add('black', poly([[-0.2, 0.1], [0.2, 0.1], [0.16, 0.13], [-0.16, 0.13]]), [0, 0, fz + 0.003])
  // Tail: two glowing thruster rings and a red bar.
  for (const sd of SIDES) {
    k.add('black', new CircleGeometry(0.07, 20), [sd * 0.17, 0.17, tz - 0.004], [0, Math.PI, 0])
    k.add('chrome', new TorusGeometry(0.07, 0.012, 6, 20), [sd * 0.17, 0.17, tz - 0.006])
    k.add('display', new CircleGeometry(0.05, 20), [sd * 0.17, 0.17, tz - 0.008], [0, Math.PI, 0])
  }
  slot(k, 'tail', 0, 0.21, tz, 0.5, 0.014, -1)
  // Two small fins canted out at the tail.
  if (!fit.spoiler) for (const sd of SIDES) {
    k.add('paint', slab([[-0.4, 0.26], [-0.66, 0.22], [-0.7, 0.36], [-0.62, 0.36]], 0.014).rotateX(-sd * 0.35), [sd * 0.25, 0, 0], [0, -Math.PI / 2, 0])
  }
}
