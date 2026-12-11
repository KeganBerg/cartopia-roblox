import { CylinderGeometry, OctahedronGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Section } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, tube, wellX, type V3 } from './kit'

// Zenon Paradox: a hypercar caught in the moment of coming apart. One smooth body cut into
// five pieces (nose, hood, cabin, haunches, tail) that hang a little apart from one another
// and from the car, each drifting its own way; through the gaps a black chassis with a ring of
// light at every cut and a glowing core along its spine. The canopy floats over the cabin,
// the wing hovers over the tail with nothing holding it, and crystal shards drift behind.
// Our own drawing; the name is invented.

export const PARADOX = { len: 1.4, wid: 0.8, wheel: 0.145 }

// A section moved: its half widths scaled by sx about the middle and heights lifted by dy,
// standing at z.
const moved = (s: Section, z: number, sx: number, dy: number, sy = 1, yc = 0.17): Section => ({ z, pts: s.pts.map(([x, y, hd]) => [x * sx, yc + (y - yc) * sy + dy, hd]) })

export function paradoxGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PARADOX.wheel
  const wz = PARADOX.len * 0.33
  const fz = 0.7
  const tz = -0.7

  // The whole body as it would be in one piece (never drawn whole: it's cut up below).
  const master = new Loft([
    bodyRing(fz, 0.25, 0.085, 0.12, 0.14, 0.1, 0.15, true),
    bodyRing(0.64, 0.33, 0.075, 0.17, 0.2, 0.14, 0.17, true),
    bodyRing(0.55, 0.37, 0.07, 0.225, 0.255, 0.17, 0.19, true),
    bodyRing(0.45, 0.38, 0.07, 0.25, 0.278, 0.19, 0.208, true),
    bodyRing(0.3, 0.375, 0.07, 0.24, 0.268, 0.2, 0.225, true),
    bodyRing(0.1, 0.365, 0.07, 0.232, 0.26, 0.22, 0.245, true),
    bodyRing(-0.1, 0.37, 0.07, 0.24, 0.268, 0.24, 0.258, true),
    bodyRing(-0.3, 0.385, 0.07, 0.262, 0.292, 0.25, 0.268, true),
    bodyRing(-0.48, 0.39, 0.074, 0.272, 0.3, 0.25, 0.272, true),
    bodyRing(-0.62, 0.375, 0.085, 0.265, 0.29, 0.24, 0.266, true),
    bodyRing(tz, 0.345, 0.1, 0.255, 0.276, 0.22, 0.258, true),
  ], 5)
  const S = new Surface(k, master, 5, 3)

  // The pieces: [front z, back z, how far it drifts forward, up, and out].
  const pieces: [number, number, number, number, number][] = [
    [0.7, 0.56, 0.05, 0.022, 1.0],
    [0.5, 0.25, 0.022, 0.045, 1.035],
    [0.19, -0.15, 0.0, 0.012, 1.075],
    [-0.21, -0.45, -0.022, 0.04, 1.045],
    [-0.51, -0.7, -0.05, 0.022, 1.0],
  ]
  for (const [z0, z1, dz, dy, sx] of pieces) {
    const keys: Section[] = []
    for (let i = 0; i <= 6; i++) {
      const z = z0 + ((z1 - z0) * i) / 6
      keys.push(moved(master.near(z), z + dz, sx, dy))
    }
    k.add('paint', new Loft(keys, 3).geometry({ capFront: true, capBack: true }))
  }
  // The chassis inside: the same shape shrunk, black, with a ring of light at every cut.
  const core: Section[] = []
  for (let i = 0; i <= 12; i++) {
    const z = 0.66 - (1.32 * i) / 12
    core.push(moved(master.near(z), z, 0.9, -0.004, 0.9))
  }
  k.add('dark', new Loft(core, 3).geometry({ capFront: true, capBack: true }))
  for (let i = 0; i + 1 < pieces.length; i++) {
    const zg = (pieces[i][1] + pieces[i + 1][0]) / 2 + (pieces[i][2] + pieces[i + 1][2]) / 2
    const ring = [moved(master.near(zg), zg + 0.01, 0.985, 0.01, 0.985), moved(master.near(zg), zg - 0.01, 0.985, 0.01, 0.985)]
    k.add('display', new Loft(ring, 1).geometry({ capFront: true, capBack: true }))
  }
  // The glowing core along the spine, seen through every gap.
  tube(k, 'display', [[0, 0.2, 0.62], [0, 0.22, 0.3], [0, 0.23, 0], [0, 0.235, -0.3], [0, 0.23, -0.64]], 0.012, 24, 8)

  // Canopy: floating clear of the cabin, its roof black.
  const glass = new Loft([
    glassRing(0.28, 0.29, 0.25, 0.25, 0.26, true),
    glassRing(0.17, 0.3, 0.262, 0.23, 0.34, true),
    glassRing(0.05, 0.3, 0.272, 0.2, 0.405, true),
    glassRing(-0.07, 0.3, 0.278, 0.19, 0.43, true),
    glassRing(-0.2, 0.295, 0.284, 0.18, 0.42, true),
    glassRing(-0.3, 0.28, 0.29, 0.17, 0.385, true),
    glassRing(-0.38, 0.25, 0.294, 0.14, 0.34, true),
    glassRing(-0.44, 0.2, 0.296, 0.1, 0.31, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.05, -0.3], pillar: [0.28, 0.05], belt: [0.27, -0.43], mirror: [0.2, 0.3, 0.29], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.16)

  // Wheel wells, standing just inside the drifting panels.
  const R = 0.17
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R) + 0.012)

  // Nose: slit lamps on the drifting nose, a mesh intake, a floating splitter.
  const nz = fz + pieces[0][2]
  for (const sd of SIDES) {
    const m = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    k.add('black', poly(m([[0.08, 0.128], [0.23, 0.135], [0.235, 0.152], [0.09, 0.145]])), [0, 0.012, nz + 0.002])
    k.add('lamp', poly(m([[0.1, 0.133], [0.22, 0.139], [0.224, 0.148], [0.104, 0.142]])), [0, 0.012, nz + 0.0045])
  }
  honey(k, 0, 0.115, nz + 0.002, 0.26, 0.024, 0.006, 1)
  if (!fit.kit) k.add('black', slab([[-0.3, 0], [0.3, 0], [0.27, 0.01], [-0.27, 0.01]], 0.06), [0, 0.065, nz - 0.03])

  // Tail: a light bar cut in three by the same gaps, a lit badge, pipes and a diffuser hanging
  // apart below.
  const bz = tz + pieces[4][2]
  k.add('black', box(0.6, 0.035, 0.004), [0, 0.225, bz - 0.002])
  for (const x of [-0.2, 0, 0.2]) k.add('tail', box(0.18, 0.012, 0.006), [x, 0.225, bz - 0.006])
  k.add('display', new OctahedronGeometry(0.014, 0), [0, 0.18, bz - 0.006], [0, 0, 0], [1, 1.3, 0.4])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.04, 16), [sd * 0.13, 0.13, bz - 0.005], [Math.PI / 2, 0, 0])
    k.add('display', disc(0.016, 16), [sd * 0.13, 0.13, bz - 0.0255], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.6, 0.02, 0.07), [0, 0.06, bz + 0.02])
    for (const x of [-0.18, -0.06, 0.06, 0.18]) k.add('black', box(0.008, 0.04, 0.06), [x, 0.07, bz + 0.015])
  }

  // Wing: hovering over the tail with nothing holding it, a line of light under its edge.
  if (!fit.spoiler) {
    const wy = 0.4, wzc = -0.62
    k.add('paint', slab([[0.05, 0], [0.03, 0.008], [-0.05, 0.006], [-0.055, 0.002], [0, -0.003]].map(([z, y]) => [wzc + z, wy + y]), 0.68), [0, 0, 0], [0, -Math.PI / 2, 0])
    k.add('display', box(0.66, 0.004, 0.004), [0, wy - 0.006, wzc - 0.04])
    for (const sd of SIDES) k.add('black', slab([[wzc + 0.05, wy - 0.02], [wzc - 0.06, wy - 0.024], [wzc - 0.065, wy + 0.022], [wzc + 0.04, wy + 0.016]], 0.006), [sd * 0.343, 0, 0], [0, -Math.PI / 2, 0])
  }

  // Shards: crystal splinters drifting off behind the car.
  for (const [x, y, z, s] of [[0.22, 0.36, -0.76, 0.026], [-0.25, 0.32, -0.77, 0.02], [0.06, 0.52, -0.73, 0.016], [-0.12, 0.47, -0.78, 0.022]]) {
    k.add('display', new OctahedronGeometry(s, 0), [x, y, z], [0.4, 0.6, 0.2], [1, 1.8, 1])
  }

  // Door handle slots on the cabin piece, glowing.
  for (const sd of SIDES) k.add('display', box(0.004, 0.008, 0.05), [sd * (master.near(-0.05).pts[3][0] * 1.06 + 0.002), 0.22, -0.05])
  // Stripes over the hood and roof.
  if (!fit.hood) for (const sd of SIDES) band(k, S, 'stripe', sd * 0.05, 0.04, 0.48, 0.24, 4, 0.034)
  for (const sd of SIDES) for (let z = 0.03; z > -0.3; z -= 0.045) k.add('stripe', box(0.04, 0.004, 0.046), [sd * 0.05, roofY(z) + 0.002, z])
  void TorusGeometry

  h.brakes(k, (z) => wellX(S, z, R) - 0.013, wz, r, 0.14)
}
