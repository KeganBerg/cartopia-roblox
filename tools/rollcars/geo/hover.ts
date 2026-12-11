import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, glassRing, greenhouse, honey, interior, plane, poly, slab, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, tube, type V3 } from './kit'

// Halcyon Hover: a hover car. A wide, smooth pod whose sides run right down over the wheels
// as skirts, a cyan glow running round its whole underside, a lift fan bulging out of each
// corner with a glowing ring, a bubble canopy with a dark roof, a light blade across the nose
// over a mesh intake, two glowing thruster nozzles in the tail under a floating wing, and
// cyan lines down the hood. Our own drawing; the name is invented.

export const HOVER = { len: 1.36, wid: 0.86, wheel: 0.12 }

export function hoverGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const fz = 0.68
  const tz = -0.68

  const body = new Loft([
    bodyRing(fz, 0.28, 0.1, 0.15, 0.168, 0.18, 0.178, true),
    bodyRing(0.65, 0.36, 0.08, 0.17, 0.198, 0.22, 0.198, true),
    bodyRing(0.58, 0.41, 0.065, 0.2, 0.234, 0.26, 0.214, true),
    bodyRing(0.45, 0.425, 0.06, 0.224, 0.258, 0.27, 0.23, true),
    bodyRing(0.2, 0.425, 0.06, 0.23, 0.264, 0.28, 0.244, true),
    bodyRing(-0.1, 0.425, 0.06, 0.232, 0.268, 0.28, 0.25, true),
    bodyRing(-0.4, 0.425, 0.06, 0.232, 0.268, 0.28, 0.25, true),
    bodyRing(-0.58, 0.41, 0.065, 0.228, 0.262, 0.27, 0.248, true),
    bodyRing(-0.65, 0.37, 0.075, 0.222, 0.252, 0.25, 0.244, true),
    bodyRing(tz, 0.3, 0.09, 0.214, 0.24, 0.22, 0.238, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  const glass = new Loft([
    glassRing(0.26, 0.3, 0.25, 0.27, 0.262, true),
    glassRing(0.18, 0.31, 0.256, 0.26, 0.34, true),
    glassRing(0.06, 0.31, 0.26, 0.24, 0.4, true),
    glassRing(-0.08, 0.31, 0.262, 0.23, 0.418, true),
    glassRing(-0.22, 0.305, 0.264, 0.22, 0.41, true),
    glassRing(-0.34, 0.29, 0.266, 0.2, 0.37, true),
    glassRing(-0.44, 0.25, 0.268, 0.15, 0.31, true),
    glassRing(-0.5, 0.18, 0.27, 0.1, 0.28, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.06, -0.34], pillar: [0.26, 0.06], belt: [0.25, -0.48], mirror: [0.2, 0.3, 0.27], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.17)

  // Skirts: a black band low along each side over the wheels, and the cyan glow right round
  // the underside.
  const glow: V3[] = []
  for (let i = 0; i <= 40; i++) {
    const a = (i / 40) * Math.PI * 2
    const z = Math.cos(a) * 0.66
    const p = body.near(z).pts
    glow.push([Math.sin(a) * (p[2][0] - 0.01), 0.06, z])
  }
  tube(k, 'display', glow, 0.006, 80, 5)
  for (const sd of SIDES) {
    for (const [z0, z1] of [[0.55, 0.2], [0.2, -0.2], [-0.2, -0.56]]) S.wall('black', plane(z0 - z1, 0.04), sd, (z0 + z1) / 2, 0.095, 0.0035)
    // Lift fans: a body-colour bulge out of each corner, a chrome ring and a glowing core.
    for (const zz of [0.42, -0.42]) {
      const x = sd * (S.side(zz) - 0.01)
      k.add('paint', new SphereGeometry(1, 24, 12, 0, Math.PI), [x, 0.15, zz], [0, sd > 0 ? 0 : Math.PI, 0], [0.045, 0.07, 0.13])
      k.add('chrome', new TorusGeometry(0.048, 0.006, 6, 20), [x + sd * 0.047, 0.15, zz], [0, Math.PI / 2, 0], [1, 1, 1])
      k.add('display', new CircleGeometry(0.042, 20), [x + sd * 0.048, 0.15, zz], [0, sd * Math.PI / 2, 0])
      for (let i = 0; i < 3; i++) k.add('dark', box(0.004, 0.006, 0.08), [x + sd * 0.051, 0.15, zz], [i * Math.PI / 3, 0, 0])
    }
    // Door cut, flush handle, mirror-cam stalk and a cyan marker.
    S.wall('dark', plane(0.004, 0.12), sd, 0.24, 0.19, 0.003, 0.15)
    S.wall('dark', plane(0.004, 0.12), sd, -0.22, 0.2, 0.003, -0.1)
    S.wall('black', rbox(0.05, 0.008, 0.006, 0.003), sd, -0.15, 0.225, 0.003)
    for (const [z0, z1] of [[0.5, 0.2], [0.2, -0.15], [-0.15, -0.55]]) S.wall('display', plane(z0 - z1, 0.006), sd, (z0 + z1) / 2, 0.15, 0.003)
  }
  // The four lift discs under the body.
  for (const sd of SIDES) for (const zz of [0.42, -0.42]) {
    k.add('chrome', new TorusGeometry(0.07, 0.008, 6, 20), [sd * 0.25, 0.058, zz], [Math.PI / 2, 0, 0])
    k.add('display', new CircleGeometry(0.065, 20), [sd * 0.25, 0.057, zz], [Math.PI / 2, 0, 0])
  }

  // Hood: two cyan lines, a pair of vents, the cowl.
  if (!fit.hood) {
    for (const sd of SIDES) band(k, S, 'stripe', sd * 0.16, 0.012, 0.64, 0.28, 6)
    for (const sd of SIDES) vent(S, sd * 0.08, 0.45, 0.06, 0.1, 4)
  }
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.27, 0.004)

  // Nose: a light blade right across, a dark mesh intake under it and a black lip.
  const blade: V3[] = []
  for (let i = 0; i <= 16; i++) {
    const x = -0.3 + (i / 16) * 0.6
    const z = fz - 0.04 * (x / 0.3) ** 2
    blade.push([x, S.y(x, z) - 0.006, z + 0.006])
  }
  tube(k, 'lamp', blade, 0.006, 32, 6)
  k.add('black', poly([[-0.2, 0.105], [0.2, 0.105], [0.17, 0.14], [-0.17, 0.14]]), [0, 0, fz + 0.002])
  honey(k, 0, 0.122, fz + 0.002, 0.32, 0.028, 0.006, 1)
  if (!fit.kit) k.add('black', slab([[-0.3, 0], [0.3, 0], [0.26, 0.01], [-0.26, 0.01]], 0.05), [0, 0.09, fz - 0.02])

  // Tail: a light bar across, two thruster nozzles with glowing cores, the plate, and a wing
  // floating on two thin blades.
  const blade2: V3[] = []
  for (let i = 0; i <= 16; i++) {
    const x = -0.3 + (i / 16) * 0.6
    const z = tz + 0.04 * (x / 0.3) ** 2
    blade2.push([x, 0.215, z - 0.004])
  }
  tube(k, 'tail', blade2, 0.007, 32, 6)
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.045, 0.05, 0.05, 20, 1, true), [sd * 0.16, 0.145, tz - 0.005], [Math.PI / 2, 0, 0])
    k.add('display', new CircleGeometry(0.044, 20), [sd * 0.16, 0.145, tz - 0.006], [0, Math.PI, 0])
    k.add('dark', new CircleGeometry(0.02, 16), [sd * 0.16, 0.145, tz - 0.009], [0, Math.PI, 0])
  }
  k.add('black', rbox(0.11, 0.03, 0.006, 0.004), [0, 0.15, tz - 0.001])
  k.add('chrome', box(0.1, 0.022, 0.002), [0, 0.15, tz - 0.007])
  if (!fit.spoiler) {
    const wy = 0.33, wzc = -0.6
    for (const sd of SIDES) {
      const yb = S.y(0.25, wzc) - 0.006
      k.add('dark', slab([[wzc + 0.03, yb], [wzc - 0.01, yb], [wzc - 0.03, wy], [wzc + 0.0, wy]], 0.006), [sd * 0.25, 0, 0], [0, -Math.PI / 2, 0])
    }
    k.add('paint', slab([[0.04, 0], [0.02, 0.008], [-0.04, 0.006], [-0.05, 0.0], [0, -0.003]].map(([z, y]) => [wzc - 0.015 + z, wy + y]), 0.72), [0, 0, 0], [0, -Math.PI / 2, 0])
    k.add('display', box(0.7, 0.004, 0.004), [0, wy + 0.003, wzc - 0.066])
  }

  // Roof stripes.
  for (const sd of SIDES) for (let z = 0.04; z > -0.32; z -= 0.045) k.add('stripe', box(0.012, 0.004, 0.046), [sd * 0.06, roofY(z) + 0.002, z])
}
