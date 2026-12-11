import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, poly } from '../exoticCars'
import { Loft, SIDES, Surface, brakes, cabin, wells, stripes } from './kit'
import type { Section } from '../loft'

// Aether Prism: a hypercar cut like a gem. Every panel is a flat facet with a crisp edge (the
// body drawn through a few sharp sections with nothing smoothed between them), the canopy is
// faceted glass, glowing lines run along the main edges, diamond lamps at both ends, and
// three crystals stand up out of the engine deck.
export const PRISM = { len: 1.4, wid: 0.82, wheel: 0.145 }

// A faceted section: flat bottom, upright side, then three facets up to the middle. 8 points,
// every one a hard edge.
const cut = (z: number, w: number, yb: number, ym: number, yt: number): Section => ({
  z,
  pts: [[0, yb], [w * 0.75, yb, true], [w, yb + 0.04, true], [w, ym, true], [w * 0.86, ym + 0.05, true], [w * 0.58, yt - 0.015, true], [w * 0.28, yt, true], [0, yt + 0.004]],
})

export function prismGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PRISM.wheel
  const wz = PRISM.len * 0.33
  const fz = 0.7
  const tz = -0.7
  const loft = new Loft([
    cut(fz, 0.2, 0.1, 0.12, 0.15),
    cut(0.5, 0.38, 0.07, 0.17, 0.24),
    cut(0.15, 0.41, 0.07, 0.2, 0.29),
    cut(-0.3, 0.42, 0.07, 0.21, 0.3),
    cut(-0.58, 0.4, 0.085, 0.2, 0.27),
    cut(tz, 0.3, 0.1, 0.18, 0.23),
  ], 1)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const well = wells(k, S, wz, r, r * 1.15)
  stripes(k, S, 0.66, 0.34, 0.06)
  // Glowing lines along the shoulder edge and the top edge, both sides.
  for (const sd of SIDES) for (const j of [4, 6]) {
    for (let i = 0; i + 1 < loft.keys.length; i++) {
      const a = loft.keys[i]
      const b = loft.keys[i + 1]
      h.bar(k, 'display', [sd * (a.pts[j][0] + 0.003), a.pts[j][1] + 0.003, a.z], [sd * (b.pts[j][0] + 0.003), b.pts[j][1] + 0.003, b.z], 0.007)
    }
  }
  // Faceted canopy.
  const g = (z: number, w: number, base: number, top: number): Section => ({ z, pts: [[0, base], [w, base, true], [w * 0.78, top - 0.04, true], [w * 0.38, top, true], [0, top + 0.004]] })
  const glass = new Loft([g(0.26, 0.2, 0.26, 0.28), g(0.08, 0.3, 0.27, 0.41), g(-0.2, 0.31, 0.28, 0.43), g(-0.42, 0.24, 0.28, 0.32)], 1)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  cabin(k, h, { seatY: 0.14, seatZ: -0.08, dashZ: 0.14, dashY: 0.27 })
  // Diamond lamps at the nose and tail.
  for (const sd of SIDES) {
    const dia = (x: number, y: number, w: number, hh: number): [number, number][] => [[x - w, y], [x, y + hh], [x + w, y], [x, y - hh]]
    k.add('black', poly(dia(sd * 0.13, 0.13, 0.05, 0.025)), [0, 0, fz + 0.002])
    k.add('lamp', poly(dia(sd * 0.13, 0.13, 0.04, 0.018)), [0, 0, fz + 0.004])
    k.add('tail', poly(dia(sd * 0.17, 0.16, 0.06, 0.025)), [0, 0, tz - 0.003], [0, Math.PI, 0])
  }
  if (!fit.kit) k.add('black', box(0.3, 0.02, 0.004), [0, 0.095, fz + 0.002])
  // Three crystals on the engine deck, the middle one tallest.
  const crystals: [number, number, number][] = [[0, 0.2, -0.5], [-0.12, 0.13, -0.52], [0.12, 0.13, -0.52]]
  if (!fit.spoiler) for (const [x, hgt, z] of crystals) {
    const y = S.y(x, z)
    k.add('glass', new CylinderGeometry(0, 0.05, hgt, 4), [x, y + hgt / 2, z], [0, Math.PI / 4, 0])
    k.add('display', new CylinderGeometry(0, 0.02, hgt * 0.7, 4), [x, y + hgt * 0.35, z], [0, Math.PI / 4, 0])
  }
  // Black faceted intakes in the sides.
  for (const sd of SIDES) S.wall('black', poly([[-0.1, 0.03], [0.08, 0.03], [0.1, -0.03], [-0.06, -0.03]]), sd, -0.1, 0.14, 0.003)
  brakes(k, h, well, wz, r)
}
