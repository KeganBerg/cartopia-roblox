import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, tube, type V3 } from './kit'

// Silver Comet: the Comet Vault's prize under Hollowmere Lodge (Roblox only, Snowcrest Peaks'
// secret, Kegan's approved plan 2026-12-26). Augustin Vale's 1931 streamliner, sealed in the
// glacier: a long teardrop in polished silver, a rounded nose with a tall waterfall grille of
// chrome bars and a comet mascot on top, headlamps faired into the front wings, spats over the
// rear wheels, three chrome speed lines down each flank, a small cabin with a split V screen and
// oval side windows, and a dorsal fin running down the boat tail to a single round tail lamp.
// A pale glowing comet trail sweeps back along each side. Our own drawing; the name is invented.

export const SILVERCOMET = { len: 1.62, wid: 0.8, wheel: 0.16 }

export function silvercometGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SILVERCOMET.wheel
  const wz = SILVERCOMET.len * 0.33
  const fz = 0.8
  const tz = -0.82

  // Body: a rounded nose swelling to full width over the front wheels, a narrow waist, the rear
  // haunches full over the spats, then the long boat tail tapering to a point.
  const body = new Loft([
    bodyRing(fz, 0.16, 0.14, 0.22, 0.26, 0.12, 0.27, true),
    bodyRing(0.76, 0.26, 0.11, 0.24, 0.28, 0.18, 0.29, true),
    bodyRing(0.66, 0.34, 0.09, 0.25, 0.29, 0.22, 0.3, true),
    bodyRing(0.52, 0.39, 0.085, 0.26, 0.3, 0.24, 0.31, true),
    bodyRing(0.36, 0.39, 0.085, 0.27, 0.31, 0.24, 0.32, true),
    bodyRing(0.2, 0.36, 0.085, 0.28, 0.32, 0.26, 0.33, true),
    bodyRing(0.0, 0.355, 0.085, 0.285, 0.325, 0.27, 0.335, true),
    bodyRing(-0.2, 0.37, 0.085, 0.29, 0.33, 0.27, 0.34, true),
    bodyRing(-0.36, 0.385, 0.085, 0.29, 0.33, 0.26, 0.335, true),
    bodyRing(-0.5, 0.37, 0.09, 0.28, 0.32, 0.24, 0.32, true),
    bodyRing(-0.64, 0.3, 0.11, 0.26, 0.3, 0.19, 0.3, true),
    bodyRing(-0.76, 0.2, 0.14, 0.24, 0.28, 0.12, 0.28, true),
    bodyRing(tz, 0.1, 0.17, 0.23, 0.26, 0.06, 0.26, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The cabin: small and set back, a split V screen, a rounded roof flowing into the tail.
  const glass = new Loft([
    glassRing(0.14, 0.26, 0.33, 0.2, 0.36, true),
    glassRing(0.06, 0.28, 0.335, 0.24, 0.47, true),
    glassRing(-0.06, 0.285, 0.338, 0.25, 0.51, true),
    glassRing(-0.22, 0.28, 0.34, 0.24, 0.5, true),
    glassRing(-0.36, 0.26, 0.338, 0.2, 0.45, true),
    glassRing(-0.46, 0.22, 0.334, 0.14, 0.39, true),
    glassRing(-0.54, 0.16, 0.33, 0.08, 0.35, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.04, -0.54], pillar: [0.14, 0.05], belt: [0.14, -0.5], roofPart: 'paint', inset: 0.006 })
  const roofY = (z: number) => glass.near(z).pts[4][1]
  const sideX = (z: number) => glass.near(z).pts[2][0]
  // The split screen's middle bar, oval side windows in chrome rims (painted over the rear glass).
  beam(k, 'chrome', [0, 0.34, 0.14], [0, roofY(0.05) - 0.005, 0.05], 0.008)
  for (const sd of SIDES) {
    k.add('chrome', new TorusGeometry(1, 0.08, 5, 22).scale(0.072, 0.047, 0.07).rotateY(Math.PI / 2), [sd * (sideX(-0.3) + 0.006), 0.42, -0.3])
  }

  // Front wings with the headlamps faired into them behind glass, the rear spats over the wheels.
  for (const sd of SIDES) {
    // The front wing: a long rounded pontoon over the front wheel, the headlamp in its nose.
    // It comes down over the top of the tyre like a mudguard, so the wheel sits under it, not
    // beside it.
    const fx = sd * (S.side(wz) - 0.035)
    k.add('paint', new SphereGeometry(0.13, 22, 14).scale(0.8, 0.85, 1.9), [fx, r + 0.05, wz + 0.01])
    k.add('paint', new SphereGeometry(0.2, 24, 12, 0, Math.PI * 2, 0, Math.PI * 0.42).scale(0.6, 1.0, 1.3), [sd * (S.side(wz) + 0.01), r - 0.005, wz])
    const lx = sd * (S.side(wz) - 0.035)
    const ly = r + 0.07
    k.add('chrome', new TorusGeometry(0.042, 0.007, 6, 20), [lx, ly, wz + 0.225])
    k.add('lamp', new CylinderGeometry(0.038, 0.038, 0.01, 20).rotateX(Math.PI / 2), [lx, ly, wz + 0.223])
    // The rear spat: a smooth teardrop skirt over the outside of the rear wheel, a chrome strake
    // along its foot.
    if (!fit.kit) {
      const x = sd * (S.side(-wz) + 0.005)
      k.add('paint', new SphereGeometry(0.2, 22, 14, 0, Math.PI * 2, 0, Math.PI * 0.62).scale(0.28, 0.95, 1.45), [x, r - 0.04, -wz])
      k.add('chrome', box(0.008, 0.01, 0.42), [x + sd * 0.04, r - 0.03, -wz])
    }
    // Three chrome speed lines down the flank, from the front wing back to the spat.
    for (let i = 0; i < 3; i++) {
      const y = 0.17 + i * 0.026
      const z0 = 0.42 - i * 0.04
      const pts: V3[] = []
      for (let j = 0; j <= 10; j++) {
        const z = z0 - (j / 10) * 0.62
        pts.push([sd * (S.side(z) + 0.003), y, z])
      }
      tube(k, 'chrome', pts, 0.004, 20, 5)
    }
    // The comet's trail: a pale glow sweeping back and up from behind the front wheel.
    const trail: V3[] = []
    for (let j = 0; j <= 14; j++) {
      const t = j / 14
      const z = 0.3 - t * 0.98
      trail.push([sd * (S.side(z) + 0.005), 0.27 + 0.02 * t, z])
    }
    tube(k, 'lamp', trail, 0.003, 28, 5)
    k.add('lamp', new SphereGeometry(0.012, 10, 8), [sd * (S.side(0.32) + 0.006), 0.27, 0.32])
    S.wall('chrome', rbox(0.04, 0.01, 0.008, 0.004), sd, -0.08, 0.3, 0.004)
    S.wall('dark', plane(0.004, 0.2), sd, 0.12, 0.22, 0.003)
  }

  // The waterfall grille: tall chrome bars in a rounded frame on the nose, a chrome bumper bar
  // under it, and the comet mascot (a star with a swept tail) on top.
  for (let i = -5; i <= 5; i++) {
    const x = i * 0.016
    const top = 0.3 - Math.abs(i) * 0.006
    k.add('chrome', box(0.006, top - 0.15, 0.01), [x, (top + 0.15) / 2, fz + 0.004 - Math.abs(i) * 0.003])
  }
  k.add('black', poly([[-0.09, 0.15], [0.09, 0.15], [0.08, 0.3], [-0.08, 0.3]]), [0, 0, fz - 0.002])
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.3, 0.11, 0.7], [-0.16, 0.1, fz + 0.01], [0.16, 0.1, fz + 0.01], [0.3, 0.11, 0.7]], 0.01, 20, 6)
  }
  {
    const my = S.y(0, fz - 0.03) + 0.02
    k.add('chrome', new ConeGeometry(0.016, 0.03, 5), [0, my + 0.03, fz - 0.03])
    k.add('chrome', new SphereGeometry(0.014, 10, 8), [0, my + 0.03, fz - 0.03])
    tube(k, 'chrome', [[0, my + 0.03, fz - 0.03], [0, my + 0.024, fz - 0.07], [0, my + 0.012, fz - 0.12]], 0.005, 8, 5)
  }
  // Louvres down each side of the bonnet, a chrome spine down its middle.
  for (const sd of SIDES) for (let i = 0; i < 5; i++) {
    const z = 0.52 - i * 0.05
    S.top('dark', box(0.06, 0.012, 0.004), sd * 0.18, z, 0.003)
  }
  const spine: V3[] = []
  for (let j = 0; j <= 8; j++) {
    const z = fz - 0.05 - (j / 8) * 0.6
    spine.push([0, S.y(0, z) + 0.004, z])
  }
  tube(k, 'chrome', spine, 0.005, 16, 5)

  // The dorsal fin from the roof down the boat tail, a single round tail lamp at its foot, two
  // small lamps low either side, chrome tail pipes.
  if (!fit.spoiler) {
    const fin: [number, number][] = [[-0.5, roofY(-0.5) - 0.01], [-0.62, 0.36], [-0.78, 0.3], [-0.8, 0.27], [-0.5, 0.27]]
    k.add('paint', poly(fin.map(([z, y]) => [-z, y])).rotateY(Math.PI / 2), [0.004, 0, 0])
    k.add('paint', poly(fin.map(([z, y]) => [z, y])).rotateY(-Math.PI / 2), [-0.004, 0, 0])
    tube(k, 'chrome', fin.slice(0, 4).map(([z, y]) => [0, y + 0.004, z] as V3), 0.004, 12, 5)
  }
  k.add('chrome', new TorusGeometry(0.03, 0.006, 6, 18), [0, 0.22, tz + 0.01])
  k.add('tail', new CylinderGeometry(0.026, 0.026, 0.01, 18).rotateX(Math.PI / 2), [0, 0.22, tz + 0.008])
  for (const sd of SIDES) k.add('tail', new SphereGeometry(0.016, 10, 8).scale(1, 1, 0.5), [sd * 0.14, 0.2, -0.74])
  k.add('cream', box(0.09, 0.03, 0.006), [0, 0.17, -0.78], [0.5, 0, 0])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.08, 12).rotateX(Math.PI / 2), [sd * 0.1, 0.1, -0.72])
    k.add('black', new CylinderGeometry(0.011, 0.011, 0.082, 12).rotateX(Math.PI / 2), [sd * 0.1, 0.1, -0.72])
  }

  // Inside: a bench in buttoned leather, a big thin wheel, a wooden dash.
  h.seat(k, -0.1, 0.24, -0.18, 0.15, 0.13)
  h.seat(k, 0.1, 0.24, -0.18, 0.15, 0.13)
  h.steering(k, -0.1, 0.4, 0.06)
  k.add('wood', rbox(0.36, 0.04, 0.04, 0.01), [0, 0.345, 0.1])

  h.brakes(k, (z) => S.side(z) - 0.06, wz, r, 0.12)
}
