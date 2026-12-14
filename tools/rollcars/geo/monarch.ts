import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, plane, poly, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, beam, tube, wellX, type V3 } from './kit'

// Void Monarch: the December event car (the Void Crown Championship's prize, Roblox only). A
// wide, low hypercar with a crown for a wing: two swan-neck pylons hold a broad blade whose top
// edge rises into five crown points, each tipped with a glowing orb. Sharp crown-shaped intake
// on the nose with a glowing gem in it; slit lamps under black brows; glowing seams bending back
// along the flanks; deep side gills; a black bubble cabin; a slatted deck over the engine; a
// tail of three light blades under a black crown crest, a finned diffuser and four pipes.
// Our own drawing; the name is invented.

export const MONARCH = { len: 1.46, wid: 0.84, wheel: 0.15 }

export function monarchGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MONARCH.wheel
  const wz = MONARCH.len * 0.33
  const fz = 0.72
  const tz = -0.72

  // Body: a knife-edge nose, fenders standing proud of the hood, a pinched waist at the doors and
  // broad haunches over the rear wheels.
  const body = new Loft([
    bodyRing(fz, 0.26, 0.085, 0.118, 0.134, 0.1, 0.14, true),
    bodyRing(0.68, 0.33, 0.078, 0.15, 0.17, 0.14, 0.152, true),
    bodyRing(0.6, 0.39, 0.072, 0.2, 0.232, 0.17, 0.168, true),
    bodyRing(0.5, 0.415, 0.07, 0.24, 0.274, 0.2, 0.19, true),
    bodyRing(0.38, 0.418, 0.07, 0.25, 0.28, 0.21, 0.206, true),
    bodyRing(0.24, 0.4, 0.07, 0.236, 0.262, 0.22, 0.226, true),
    bodyRing(0.08, 0.388, 0.07, 0.228, 0.252, 0.24, 0.244, true),
    bodyRing(-0.08, 0.394, 0.07, 0.236, 0.262, 0.25, 0.256, true),
    bodyRing(-0.24, 0.418, 0.07, 0.262, 0.292, 0.26, 0.266, true),
    bodyRing(-0.4, 0.43, 0.072, 0.276, 0.306, 0.26, 0.27, true),
    bodyRing(-0.54, 0.426, 0.076, 0.274, 0.302, 0.25, 0.268, true),
    bodyRing(-0.65, 0.4, 0.088, 0.264, 0.29, 0.24, 0.262, true),
    bodyRing(tz, 0.37, 0.1, 0.252, 0.276, 0.22, 0.254, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low bubble cabin, set a little back, its roof gloss black.
  const glass = new Loft([
    glassRing(0.26, 0.29, 0.238, 0.25, 0.25, true),
    glassRing(0.15, 0.3, 0.248, 0.23, 0.33, true),
    glassRing(0.03, 0.3, 0.256, 0.21, 0.384, true),
    glassRing(-0.1, 0.298, 0.262, 0.2, 0.398, true),
    glassRing(-0.22, 0.29, 0.268, 0.19, 0.384, true),
    glassRing(-0.32, 0.276, 0.272, 0.17, 0.35, true),
    glassRing(-0.4, 0.24, 0.276, 0.13, 0.312, true),
    glassRing(-0.46, 0.18, 0.278, 0.09, 0.29, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.03, -0.32], pillar: [0.26, 0.03], belt: [0.26, -0.45], mirror: [0.2, 0.29, 0.25], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.14, 0.14)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The crown wing: two swan-neck pylons, a broad blade, and five crown points along its top edge
  // (the middle one tallest), each with a glowing orb; a glowing line along the blade's edge.
  if (!fit.spoiler) {
    const wzc = -0.62, wy = 0.43, ww = 0.7
    for (const sd of SIDES) {
      const x = sd * 0.2
      const base = S.y(Math.abs(x), wzc + 0.06)
      tube(k, 'black', [[x, base - 0.01, wzc + 0.08], [x, base + 0.06, wzc + 0.06], [x, wy - 0.04, wzc - 0.0], [x, wy - 0.01, wzc - 0.02]], 0.012, 12, 6)
    }
    k.add('paint', rbox(ww, 0.018, 0.12, 0.008), [0, wy, wzc - 0.03], [0.12, 0, 0])
    k.add('black', box(ww + 0.01, 0.006, 0.01), [0, wy - 0.012, wzc + 0.03])
    for (const sd of SIDES) k.add('black', box(0.008, 0.08, 0.15), [sd * (ww / 2 + 0.004), wy + 0.01, wzc - 0.03])
    // The crown band rising from the blade's back edge.
    const back = wzc - 0.09
    k.add('chrome', box(ww - 0.04, 0.03, 0.012), [0, wy + 0.022, back])
    const points: [number, number][] = [[-0.3, 0.07], [-0.15, 0.1], [0, 0.135], [0.15, 0.1], [0.3, 0.07]]
    for (const [x, tall] of points) {
      k.add('chrome', new ConeGeometry(0.034, tall, 4), [x, wy + 0.037 + tall / 2, back], [0, Math.PI / 4, 0])
      k.add('display', new SphereGeometry(0.016, 14, 10), [x, wy + 0.04 + tall + 0.012, back])
    }
    // Arches between the points, like a crown's rim.
    for (let i = 0; i < points.length - 1; i++) {
      const [x0] = points[i]
      const [x1] = points[i + 1]
      tube(k, 'chrome', [[x0, wy + 0.04, back], [(x0 + x1) / 2, wy + 0.07, back], [x1, wy + 0.04, back]], 0.006, 10, 5)
    }
    k.add('display', box(ww - 0.06, 0.005, 0.005), [0, wy + 0.04, back - 0.008])
  }

  // Glowing seams sweeping back along each flank and up over the haunch; deep gills behind the
  // front wheels; a black sill blade.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 16; i++) {
      const t = i / 16
      const z = 0.52 - t * 1.08
      pts.push([sd * (S.side(z) + 0.004), 0.15 + 0.11 * t * t, z])
    }
    tube(k, 'display', pts, 0.0035, 32, 5)
    for (let g = 0; g < 4; g++) S.wall('black', rbox(0.012, 0.07 - g * 0.008, 0.012, 0.004), sd, 0.24 - g * 0.035, 0.17, 0.004, -0.35)
    if (!fit.kit) k.add('black', rbox(0.03, 0.024, 0.56, 0.008), [sd * (S.side(0) + 0.002), 0.085, 0])
    S.wall('dark', plane(0.004, 0.14), sd, -0.02, 0.2, 0.006, 0.12)
  }

  // Hood: a black spine, two vents and a black cowl.
  spine(k, 'black', fz - 0.03, 0.3, (z) => S.y(0, z), () => 0.008, 0.02)
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.19, 0.46, 0.07, 0.1, 4, sd * 0.06)
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.29, 0.004)
  // A slatted deck over the engine, behind the cabin.
  for (let i = 0; i < 6; i++) {
    const z = -0.5 - i * 0.025
    S.top('black', box(0.3, 0.006, 0.012), 0, z, 0.004)
  }

  // Nose: a crown-shaped intake (three points) with a glowing gem, slit lamps under black brows,
  // a black splitter.
  k.add('black', poly([[-0.17, 0.095], [0.17, 0.095], [0.17, 0.13], [0.1, 0.112], [0.05, 0.14], [0, 0.118], [-0.05, 0.14], [-0.1, 0.112], [-0.17, 0.13]]), [0, 0, fz + 0.002])
  honey(k, 0, 0.11, fz + 0.003, 0.3, 0.02, 0.006, 1)
  k.add('display', new SphereGeometry(0.018, 12, 8), [0, 0.128, fz + 0.006], [0, 0, 0], [1, 1.3, 0.6])
  for (const sd of SIDES) {
    const lamp: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const t = i / 8
      const z = 0.64 - t * 0.06
      const x = sd * (0.14 + t * 0.15)
      lamp.push([x, S.y(Math.abs(x), z) - 0.012, z + 0.006])
    }
    tube(k, 'lamp', lamp, 0.006, 16, 6)
    beam(k, 'black', [sd * 0.13, lamp[0][1] + 0.012, 0.648], [sd * 0.3, lamp[8][1] + 0.016, 0.588], 0.008, 0.012)
  }
  if (!fit.kit) k.add('black', box(0.6, 0.012, 0.07), [0, 0.075, fz - 0.02])

  // Tail: three light blades across a black panel under a black crown crest, the plate, four
  // pipes and a finned diffuser.
  const ty = 0.21
  k.add('black', box(0.66, 0.07, 0.006), [0, ty, tz + 0.001])
  for (const dy of [-0.02, 0, 0.02]) k.add('tail', box(0.62, 0.006, 0.006), [0, ty + dy, tz - 0.003])
  k.add('black', poly([[-0.08, 0.248], [0.08, 0.248], [0.08, 0.268], [0.04, 0.258], [0, 0.282], [-0.04, 0.258], [-0.08, 0.268]]), [0, 0, tz - 0.002], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.17, -0.11, 0.11, 0.17]) {
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.04, 14), [x, 0.11, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.014, 14), [x, 0.11, tz - 0.0245], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.7, 0.03, 0.08), [0, 0.085, tz + 0.03])
    for (const x of [-0.26, -0.18, 0.18, 0.26]) k.add('black', box(0.008, 0.05, 0.08), [x, 0.08, tz + 0.02])
  }
  // A glowing ring round the deck's crest, under the wing.
  k.add('display', new TorusGeometry(0.03, 0.004, 6, 24), [0, S.y(0, -0.4) + 0.012, -0.4], [Math.PI / 2, 0, 0])

  // Stripes over the hood and roof (when painted on).
  if (!fit.hood) for (const sd of SIDES) band(k, S, 'stripe', sd * 0.05, 0.035, 0.68, 0.32, 6)
  for (const sd of SIDES) for (let z = 0.0; z > -0.3; z -= 0.045) k.add('stripe', box(0.035, 0.004, 0.046), [sd * 0.05, roofY(z) + 0.002, z])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
