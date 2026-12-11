import { CircleGeometry, CylinderGeometry, OctahedronGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, plane, poly, rbox, slab, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, tube, wellX, type V3 } from './kit'

// Aether Prism: a hypercar cut like a gem. The body is drawn through sharp sections so every
// panel is a clean facet with a crisp edge, and thin lit lines run along the main edges like
// light caught in crystal. A faceted glass canopy with a glass fin down its spine, a chrome
// gem on the nose over triangle lamps and a hexagon intake, diamond facets cut into the hood,
// a deep triangular intake before each rear wheel, a hexagon-mesh engine cover under glass, a
// crystal wing floating on two chrome blades, and a chevron of light across the tail over two
// hexagon pipes and a finned diffuser. Our own drawing; the name is invented.

export const PRISM = { len: 1.4, wid: 0.82, wheel: 0.145 }

export function prismGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PRISM.wheel
  const wz = PRISM.len * 0.33
  const fz = 0.7
  const tz = -0.7

  // Body: z, half width, bottom, shoulder, fender top, crease x, middle height. Hard sections:
  // facets meet in crisp edges.
  const body = new Loft([
    bodyRing(fz, 0.25, 0.085, 0.118, 0.134, 0.08, 0.142),
    bodyRing(0.66, 0.33, 0.075, 0.148, 0.17, 0.12, 0.156),
    bodyRing(0.58, 0.385, 0.07, 0.198, 0.224, 0.16, 0.172),
    bodyRing(0.48, 0.405, 0.07, 0.244, 0.27, 0.18, 0.19),
    bodyRing(0.38, 0.405, 0.07, 0.25, 0.276, 0.19, 0.206),
    bodyRing(0.25, 0.395, 0.07, 0.232, 0.258, 0.2, 0.224),
    bodyRing(0.1, 0.385, 0.07, 0.224, 0.25, 0.22, 0.242),
    bodyRing(-0.05, 0.388, 0.07, 0.23, 0.258, 0.24, 0.256),
    bodyRing(-0.22, 0.405, 0.07, 0.255, 0.285, 0.25, 0.266),
    bodyRing(-0.38, 0.415, 0.072, 0.275, 0.305, 0.26, 0.276),
    bodyRing(-0.5, 0.412, 0.074, 0.28, 0.308, 0.26, 0.279),
    bodyRing(-0.62, 0.395, 0.085, 0.272, 0.298, 0.25, 0.273),
    bodyRing(tz, 0.36, 0.1, 0.26, 0.282, 0.23, 0.263),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Faceted glass canopy, pushed forward, its roof a narrow painted spine.
  const glass = new Loft([
    glassRing(0.27, 0.3, 0.24, 0.28, 0.25),
    glassRing(0.17, 0.31, 0.25, 0.26, 0.33),
    glassRing(0.05, 0.31, 0.256, 0.23, 0.39),
    glassRing(-0.07, 0.31, 0.26, 0.205, 0.414),
    glassRing(-0.2, 0.305, 0.265, 0.19, 0.41),
    glassRing(-0.32, 0.29, 0.27, 0.17, 0.38),
    glassRing(-0.42, 0.26, 0.274, 0.14, 0.33),
    glassRing(-0.5, 0.2, 0.277, 0.1, 0.29),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.05, -0.3], pillar: [0.27, 0.05], belt: [0.26, -0.48], mirror: [0.2, 0.29, 0.27] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.17)
  // A glass fin down the spine from the roof's trailing edge over the engine cover.
  spine(k, 'glass', -0.3, -0.66, (z) => (z > -0.42 ? roofY(z) - 0.004 : S.y(0, z)), (z) => 0.012 + 0.03 * Math.sin(Math.min(1, (-0.3 - z) / 0.36) * Math.PI), 0.01)

  // Wheel arches.
  const R = 0.166
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Lit lines along the main edges: the shoulder from nose to tail, and the hood's crease.
  for (const sd of SIDES) {
    const along = (j: number, z0: number, z1: number, out: number): V3[] => {
      const pts: V3[] = []
      for (let i = 0; i <= 18; i++) {
        const z = z0 + ((z1 - z0) * i) / 18
        const p = body.near(z).pts[j]
        pts.push([sd * (p[0] + out), p[1] + out, z])
      }
      return pts
    }
    tube(k, 'lamp', along(5, 0.62, -0.64, 0.002), 0.0035, 36, 5)
    tube(k, 'lamp', along(3, 0.56, -0.62, 0.003), 0.003, 36, 5)
  }

  // Hood: diamond facets cut in dark lines, a vent behind each front wheel on the fender top.
  if (!fit.hood) {
    const facet = (x0: number, z0: number, x1: number, z1: number) => {
      const l = Math.hypot(x1 - x0, z1 - z0)
      S.top('dark', box(0.004, l, 0.003), (x0 + x1) / 2, (z0 + z1) / 2, 0.0015, Math.atan2(x1 - x0, z1 - z0) * -1)
    }
    facet(0, 0.68, 0.14, 0.5)
    facet(0, 0.68, -0.14, 0.5)
    facet(0.14, 0.5, 0, 0.3)
    facet(-0.14, 0.5, 0, 0.3)
    facet(0, 0.3, 0, 0.42)
  }
  for (const sd of SIDES) vent(S, sd * 0.32, 0.27, 0.06, 0.1, 4)
  S.top('black', box(0.52, 0.02, 0.004), 0, 0.262, 0.004)

  // Nose: a chrome gem over the middle, triangle lamps either side (three cut lenses each in a
  // black housing), a hexagon-mesh intake low across, a black splitter.
  k.add('chrome', new OctahedronGeometry(0.022, 0), [0, 0.15, fz + 0.004], [0, Math.PI / 4, 0], [1, 1.3, 0.4])
  for (const sd of SIDES) {
    const m = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    k.add('black', poly(m([[0.07, 0.118], [0.27, 0.128], [0.24, 0.15], [0.09, 0.142]])), [0, 0, fz + 0.002])
    for (let i = 0; i < 3; i++) {
      const x = 0.1 + i * 0.052
      k.add('lamp', poly(m([[x, 0.124 + i * 0.002], [x + 0.044, 0.126 + i * 0.002], [x + 0.022, 0.142 - i * 0.001]])), [0, 0, fz + 0.0045])
    }
    k.add('amber', poly(m([[0.245, 0.128], [0.262, 0.129], [0.25, 0.142]])), [0, 0, fz + 0.0045])
  }
  honey(k, 0, 0.1, fz + 0.0005, 0.4, 0.026, 0.0065, 1)
  if (!fit.kit) {
    k.add('black', slab([[-0.32, 0], [0.32, 0], [0.28, 0.012], [-0.28, 0.012]], 0.07), [0, 0.072, fz - 0.025])
    for (const sd of SIDES) k.add('lamp', box(0.12, 0.003, 0.004), [sd * 0.18, 0.085, fz + 0.011])
  }

  // Sides: a deep triangular intake ahead of each rear wheel with three dark blades in it, the
  // door seam, a flush handle, a sill blade and markers.
  for (const sd of SIDES) {
    S.wall('black', poly([[-0.13, 0.05], [0.08, 0.04], [0.06, -0.045]]), sd, -0.18, 0.19, 0.003)
    for (let i = 0; i < 3; i++) S.wall('dark', box(0.1 - i * 0.025, 0.006, 0.004), sd, -0.16 + i * 0.015, 0.215 - i * 0.025, 0.006, -0.08)
    S.wall('dark', plane(0.004, 0.16), sd, 0.2, 0.17, 0.003, 0.2)
    S.wall('black', rbox(0.05, 0.009, 0.008, 0.003), sd, -0.02, 0.232, 0.003)
    S.wall('amber', poly([[-0.02, -0.006], [0.02, -0.006], [0, 0.008]]), sd, 0.62, 0.12, 0.003)
    S.wall('tail', poly([[-0.02, -0.006], [0.02, -0.006], [0, 0.008]]), sd, -0.64, 0.24, 0.003)
    if (!fit.kit) k.add('black', slab([[0.3, 0.07], [-0.32, 0.07], [-0.34, 0.1], [0.32, 0.1]], 0.03), [sd * (S.side(0) - 0.006), 0, -0.02], [0, Math.PI / 2, 0])
  }
  S.wall('dark', new CircleGeometry(0.016, 6), 1, -0.4, 0.25, 0.003)

  // Engine cover: a hexagon mesh under a glass panel either side of the fin.
  for (const sd of SIDES) {
    S.top('black', poly([[-0.07, -0.09], [0.07, -0.09], [0.06, 0.09], [-0.05, 0.09]]), sd * 0.1, -0.55, 0.003)
    for (let i = 0; i < 4; i++) for (let j = 0; j < 3; j++) S.top('dash', new CircleGeometry(0.012, 6), sd * 0.1 + (j - 1) * 0.034 + (i % 2) * 0.017, -0.61 + i * 0.038, 0.0045)
  }

  // Crystal wing: a glass blade on two chrome struts, lit along its edge.
  if (!fit.spoiler) {
    const wy = 0.38
    const wzc = -0.64
    for (const sd of SIDES) {
      const yb = S.y(0.22, wzc) - 0.006
      k.add('chrome', slab([[wzc + 0.03, yb], [wzc - 0.015, yb], [wzc - 0.03, wy - 0.006], [wzc + 0.0, wy - 0.006]], 0.008), [sd * 0.22, 0, 0], [0, -Math.PI / 2, 0])
    }
    const foil: [number, number][] = [[0.05, 0], [0.03, 0.009], [0, 0.012], [-0.05, 0.006], [-0.055, 0.002], [0, -0.002]]
    k.add('glass', slab(foil.map(([z, y]) => [wzc - 0.01 + z, wy + y]), 0.7), [0, 0, 0], [0, -Math.PI / 2, 0])
    k.add('lamp', box(0.7, 0.004, 0.004), [0, wy + 0.004, wzc - 0.066])
    for (const sd of SIDES) k.add('chrome', slab([[wzc + 0.04, wy - 0.015], [wzc - 0.07, wy - 0.02], [wzc - 0.075, wy + 0.022], [wzc + 0.03, wy + 0.016]], 0.006), [sd * 0.353, 0, 0], [0, -Math.PI / 2, 0])
  }

  // Tail: a chevron of light across a black panel, a gem in the middle, reversing triangles,
  // a plate, two big hexagon pipes and the finned diffuser.
  const back = (part: Parameters<Kit['add']>[0], pts: [number, number][], z: number) => k.add(part, poly(pts.map(([x, y]) => [-x, y])), [0, 0, z], [0, Math.PI, 0])
  back('black', [[-0.33, 0.215], [0, 0.18], [0.33, 0.215], [0.32, 0.255], [0, 0.22], [-0.32, 0.255]], tz - 0.002)
  for (const sd of SIDES) {
    const m = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    back('tail', m([[0.03, 0.2], [0.31, 0.232], [0.31, 0.242], [0.03, 0.21]]), tz - 0.0045)
    back('lamp', m([[0.2, 0.2], [0.24, 0.205], [0.22, 0.216]]), tz - 0.0045)
  }
  k.add('chrome', new OctahedronGeometry(0.016, 0), [0, 0.236, tz - 0.004], [0, Math.PI / 4, 0], [1, 1.3, 0.4])
  back('black', [[-0.06, 0.13], [0.06, 0.13], [0.06, 0.165], [-0.06, 0.165]], tz - 0.002)
  back('chrome', [[-0.054, 0.134], [0.054, 0.134], [0.054, 0.161], [-0.054, 0.161]], tz - 0.0035)
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('black', new CylinderGeometry(0.03, 0.03, 0.03, 6), [sd * 0.12, 0.13, tz + 0.004], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.025, 0.025, 0.05, 6), [sd * 0.12, 0.13, tz - 0.006], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.019, 6), [sd * 0.12, 0.13, tz - 0.0315], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.64, 0.03, 0.08), [0, 0.085, tz + 0.03])
    for (const x of [-0.25, -0.2, 0.2, 0.25, -0.03, 0.03]) k.add('black', box(0.008, 0.05, 0.08), [x, 0.08, tz + 0.02])
  }

  // Stripe down the middle: hood, roof and deck.
  if (!fit.hood) band(k, S, 'stripe', 0, 0.07, 0.69, 0.28, 7)
  for (let z = 0.04; z > -0.3; z -= 0.045) k.add('stripe', box(0.07, 0.004, 0.046), [0, roofY(z) + 0.002, z])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
