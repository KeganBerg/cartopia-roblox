import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, plane, poly, rbox, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, tube, wellX, type V3 } from './kit'

// Nova Singularity: a hypercar built round a black hole. A wide, low, glossy body; a great
// chrome halo arching right over the cabin from side to side, its inner edge glowing; behind
// the cabin a black orb ringed by a glowing tilted disc; streaks of light bending back along
// the flanks toward it; a light blade across the nose and a ring of red light round the tail.
// Our own drawing; the name is invented.

export const SINGULARITY = { len: 1.4, wid: 1.0, wheel: 0.145 }

export function singularityGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SINGULARITY.wheel
  const wz = SINGULARITY.len * 0.33
  const fz = 0.7
  const tz = -0.7

  const body = new Loft([
    bodyRing(fz, 0.3, 0.085, 0.13, 0.15, 0.12, 0.16, true),
    bodyRing(0.64, 0.4, 0.075, 0.19, 0.215, 0.17, 0.185, true),
    bodyRing(0.55, 0.45, 0.07, 0.245, 0.275, 0.2, 0.2, true),
    bodyRing(0.45, 0.46, 0.07, 0.272, 0.3, 0.22, 0.215, true),
    bodyRing(0.32, 0.455, 0.07, 0.26, 0.285, 0.23, 0.232, true),
    bodyRing(0.15, 0.44, 0.07, 0.245, 0.272, 0.25, 0.25, true),
    bodyRing(0.0, 0.435, 0.07, 0.24, 0.268, 0.26, 0.262, true),
    bodyRing(-0.18, 0.445, 0.07, 0.255, 0.282, 0.27, 0.272, true),
    bodyRing(-0.35, 0.46, 0.07, 0.278, 0.305, 0.28, 0.28, true),
    bodyRing(-0.5, 0.465, 0.072, 0.284, 0.31, 0.28, 0.282, true),
    bodyRing(-0.62, 0.45, 0.08, 0.278, 0.302, 0.27, 0.278, true),
    bodyRing(tz, 0.42, 0.09, 0.265, 0.288, 0.25, 0.27, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  const glass = new Loft([
    glassRing(0.3, 0.29, 0.236, 0.25, 0.245, true),
    glassRing(0.18, 0.3, 0.25, 0.23, 0.33, true),
    glassRing(0.05, 0.3, 0.262, 0.2, 0.4, true),
    glassRing(-0.07, 0.3, 0.268, 0.19, 0.425, true),
    glassRing(-0.2, 0.295, 0.274, 0.18, 0.415, true),
    glassRing(-0.3, 0.285, 0.278, 0.17, 0.38, true),
    glassRing(-0.38, 0.26, 0.282, 0.14, 0.33, true),
    glassRing(-0.44, 0.2, 0.284, 0.1, 0.3, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.05, -0.3], pillar: [0.3, 0.05], belt: [0.29, -0.43], mirror: [0.22, 0.29, 0.26], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.16)

  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The halo: a chrome ring arching over the cabin from flank to flank, tilted back a little,
  // its inner edge glowing, standing on two blade pylons.
  if (!fit.spoiler) {
    const hz = -0.1, hy = 0.2, hr = 0.47, tilt = -0.22
    const a0 = 0.32, a1 = Math.PI - 0.32
    const ring = new TorusGeometry(hr, 0.02, 10, 48, a1 - a0)
    ring.rotateZ(a0)
    ring.rotateX(tilt)
    k.add('chrome', ring, [0, hy, hz])
    const inner = new TorusGeometry(hr - 0.02, 0.007, 6, 48, a1 - a0)
    inner.rotateZ(a0)
    inner.rotateX(tilt)
    k.add('display', inner, [0, hy, hz])
    for (const sd of SIDES) {
      const ex = Math.cos(a0) * hr, ey = hy + Math.sin(a0) * hr * Math.cos(tilt)
      const ez = hz + Math.sin(a0) * hr * Math.sin(tilt)
      const base: V3 = [sd * (S.side(ez) - 0.03), S.y(S.side(ez) - 0.03, ez) - 0.01, ez]
      tube(k, 'chrome', [base, [sd * (ex + 0.0), ey - 0.02, ez]], 0.016, 4, 10)
      k.add('display', new SphereGeometry(0.014, 12, 8), [sd * ex, ey, ez])
    }
  }

  // The singularity on the deck: a black orb inside a tilted glowing disc.
  const oz = -0.54
  const oy = S.y(0, oz) + 0.06
  k.add('black', new SphereGeometry(0.055, 24, 16), [0, oy, oz])
  k.add('display', new TorusGeometry(0.085, 0.006, 6, 36), [0, oy, oz], [Math.PI / 2 - 0.35, 0, 0.2])
  k.add('display', new TorusGeometry(0.105, 0.003, 4, 36), [0, oy, oz], [Math.PI / 2 - 0.35, 0, 0.2])
  k.add('chrome', new CylinderGeometry(0.03, 0.05, 0.04, 20), [0, oy - 0.05, oz])

  // Streaks of light bending back along each flank toward the orb, and a sill blade.
  for (const sd of SIDES) {
    for (const [y0, y1] of [[0.2, 0.25], [0.16, 0.22]]) {
      const pts: V3[] = []
      for (let i = 0; i <= 14; i++) {
        const t = i / 14
        const z = 0.55 - t * 1.1
        pts.push([sd * (S.side(z) + 0.004), y0 + (y1 - y0) * t * t, z])
      }
      tube(k, 'display', pts, 0.0035, 28, 5)
    }
    if (!fit.kit) k.add('black', rbox(0.03, 0.024, 0.5, 0.008), [sd * (S.side(0) + 0.002), 0.085, 0])
    S.wall('dark', plane(0.004, 0.15), sd, 0.24, 0.17, 0.006, 0.2)
    S.wall('black', rbox(0.05, 0.009, 0.008, 0.003), sd, -0.05, 0.215, 0.006)
  }

  // Hood: a black spine and two vents; the cowl.
  spine(k, 'black', fz - 0.02, 0.32, (z) => S.y(0, z), () => 0.008, 0.02)
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.2, 0.47, 0.07, 0.1, 4, sd * 0.05)
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.31, 0.004)

  // Nose: a light blade right across, a mesh intake, a black splitter.
  const blade: V3[] = []
  for (let i = 0; i <= 16; i++) {
    const x = -0.32 + (i / 16) * 0.64
    const z = fz - 0.07 * (x / 0.32) ** 2
    blade.push([x, S.y(x, z) - 0.008, z + 0.004])
  }
  tube(k, 'lamp', blade, 0.006, 32, 6)
  k.add('black', poly([[-0.2, 0.1], [0.2, 0.1], [0.17, 0.135], [-0.17, 0.135]]), [0, 0, fz + 0.002])
  honey(k, 0, 0.117, fz + 0.002, 0.32, 0.026, 0.006, 1)
  if (!fit.kit) k.add('black', box(0.66, 0.012, 0.07), [0, 0.075, fz - 0.02])

  // Tail: a ring of red light round a black disc, light bars running out from it, the plate,
  // twin round pipes and a finned diffuser.
  const ty = 0.2
  k.add('black', disc(0.07, 28), [0, ty, tz - 0.002], [0, Math.PI, 0])
  k.add('tail', new TorusGeometry(0.07, 0.008, 6, 32), [0, ty, tz - 0.004])
  for (const sd of SIDES) k.add('tail', box(0.26, 0.012, 0.006), [sd * 0.21, ty, tz - 0.004])
  k.add('lamp', disc(0.02, 16), [0, ty, tz - 0.004], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.13, tz - 0.002])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.04, 16), [sd * 0.14, 0.11, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.019, 16), [sd * 0.14, 0.11, tz - 0.0245], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.7, 0.03, 0.08), [0, 0.085, tz + 0.03])
    for (const x of [-0.3, -0.22, 0.22, 0.3]) k.add('black', box(0.008, 0.05, 0.08), [x, 0.08, tz + 0.02])
  }

  // Stripes over the hood, roof and deck.
  if (!fit.hood) for (const sd of SIDES) band(k, S, 'stripe', sd * 0.06, 0.04, 0.68, 0.33, 6)
  for (const sd of SIDES) for (let z = 0.03; z > -0.3; z -= 0.045) k.add('stripe', box(0.04, 0.004, 0.046), [sd * 0.06, roofY(z) + 0.002, z])
  void CircleGeometry

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
