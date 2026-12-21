import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, slab, frame, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, wellX, type V3 } from './kit'

// Night Runner: the Midnight Run's prize (Roblox only), the Hollow Peak crew's 1930s streamliner
// that raced the old tunnel road at midnight. A long midnight-blue teardrop with pontoon fenders
// swelling out of the body, a chrome waterfall grille cascading down the tall rounded nose, round
// lamps faired into the fenders, a low cabin set well back behind a split windscreen, three chrome
// speed lines on each flank, skirts over the rear wheels and a boattail with a chrome spine fin and
// round red lamps. Our own drawing; the name is invented.

export const NIGHTRUNNER = { len: 1.52, wid: 0.8, wheel: 0.15 }

export function nightrunnerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = NIGHTRUNNER.wheel
  const wz = NIGHTRUNNER.len * 0.33
  const fz = 0.76
  const tz = -0.76

  // Body: a tall rounded nose, the fenders swelling wide over the wheels and pinching in between,
  // the cabin set back, the tail drawn out into a long boattail.
  const body = new Loft([
    bodyRing(fz, 0.2, 0.1, 0.19, 0.22, 0.12, 0.238, true),
    bodyRing(0.71, 0.32, 0.09, 0.23, 0.262, 0.14, 0.246, true),
    bodyRing(0.62, 0.41, 0.084, 0.27, 0.302, 0.15, 0.25, true),
    bodyRing(wz, 0.43, 0.082, 0.284, 0.316, 0.16, 0.252, true),
    bodyRing(0.38, 0.42, 0.082, 0.27, 0.3, 0.17, 0.252, true),
    bodyRing(0.24, 0.375, 0.082, 0.236, 0.266, 0.19, 0.252, true),
    bodyRing(0.04, 0.36, 0.082, 0.222, 0.252, 0.2, 0.254, true),
    bodyRing(-0.2, 0.37, 0.082, 0.232, 0.262, 0.2, 0.254, true),
    bodyRing(-0.36, 0.415, 0.084, 0.268, 0.298, 0.18, 0.25, true),
    bodyRing(-wz, 0.43, 0.086, 0.282, 0.312, 0.16, 0.244, true),
    bodyRing(-0.62, 0.39, 0.092, 0.256, 0.284, 0.13, 0.232, true),
    bodyRing(-0.7, 0.3, 0.1, 0.226, 0.25, 0.1, 0.22, true),
    bodyRing(tz, 0.18, 0.112, 0.196, 0.214, 0.07, 0.206, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low teardrop cabin set back, its split windscreen raked hard.
  const glass = new Loft([
    glassRing(0.04, 0.24, 0.244, 0.2, 0.25, true),
    glassRing(-0.02, 0.262, 0.246, 0.21, 0.33, true),
    glassRing(-0.12, 0.266, 0.248, 0.205, 0.365, true),
    glassRing(-0.24, 0.26, 0.25, 0.195, 0.36, true),
    glassRing(-0.36, 0.236, 0.252, 0.16, 0.33, true),
    glassRing(-0.46, 0.18, 0.252, 0.1, 0.285, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.04, -0.4], pillar: [0.04, -0.04], belt: [0.04, -0.46], mirror: [0.0, 0.27, 0.25], roofPart: 'paint' })
  // The windscreen's centre bar (split screen).
  {
    const y0 = 0.25, y1 = 0.33
    beam(k, 'chrome', [0, y0, 0.04], [0, y1 + 0.002, -0.02], 0.008, 0.006)
  }
  interior(k, h, -0.24, -0.02)

  const R = 0.18
  flatWell(k, S, wz, r - 0.004, R, r, wellX(S, wz, R))
  flatWell(k, S, -wz, r - 0.004, R, r, wellX(S, -wz, R))
  // Three chrome speed lines on each flank, from behind the front wheel back along the door.
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) {
      const y = 0.17 + i * 0.02
      const z0 = 0.3 - i * 0.03, z1 = -0.12 - i * 0.06
      beam(k, 'chrome', [sd * (S.side(z0) + 0.003), y, z0], [sd * (S.side(z1) + 0.003), y, z1], 0.006, 0.004)
    }
  }

  // The waterfall grille: an oval chrome surround on the nose, upright chrome bars falling down
  // inside it, and a chrome spear along the bonnet's crown to a chrome bullet on the nose.
  {
    const gy = 0.165, gw = 0.1, gh = 0.05
    const ring: [number, number][] = []
    for (let i = 0; i < 24; i++) { const a = (i / 24) * Math.PI * 2; ring.push([Math.cos(a) * gw, gy + Math.sin(a) * gh]) }
    const inner = ring.map(([x, y]) => [x * 0.84, gy + (y - gy) * 0.78] as [number, number])
    k.add('chrome', frame(ring, inner, 0.014), [0, 0, fz + 0.004])
    k.add('black', poly(inner), [0, 0, fz + 0.002])
    for (let i = -4; i <= 4; i++) {
      const x = i * 0.019
      const half = gh * 0.78 * Math.sqrt(Math.max(0, 1 - (x / (gw * 0.84)) ** 2)) - 0.004
      if (half > 0.01) k.add('chrome', box(0.007, half * 2, 0.006), [x, gy, fz + 0.006])
    }
    const pts: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const z = fz - 0.03 - i * 0.05
      pts.push([0, S.y(0, z) + 0.003, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'chrome', pts[i], pts[i + 1], 0.012, 0.005)
    k.add('chrome', new SphereGeometry(0.014, 12, 8), [0, S.y(0, fz - 0.03) + 0.008, fz - 0.03], [0, 0, 0], [1, 0.8, 1.8])
  }

  // Round lamps faired into the front fenders, little amber lamps under them.
  for (const sd of SIDES) {
    const x = sd * 0.26, z = 0.66
    lampPod(k, x, S.y(Math.abs(x), z) - 0.004, z + 0.02, 0.04, 1)
    k.add('amber', disc(0.011, 12), [sd * 0.3, 0.13, 0.66], [0, 0, 0])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.5, 0.024, 0.05, 0.01), [0, 0.09, fz + 0.002])
    for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.06, 10), [sd * 0.15, 0.1, fz + 0.03], [Math.PI / 2, 0, 0])
  }

  // The boattail: a chrome spine fin down the tail's crown, round red lamps, the plate, a slim
  // bumper and twin pipes.
  if (!fit.spoiler) {
    // (Its foot level with the crown at its back end; its front sinks into the higher deck.)
    const fin: [number, number][] = [[0, 0], [0.26, 0], [0.25, 0.035], [0.1, 0.07], [0, 0.07]]
    const z0 = -0.42
    k.add('chrome', slab(fin, 0.008), [0, S.y(0, z0 - 0.26) - 0.004, z0], [0, Math.PI / 2, 0])
    beam(k, 'chrome', [0, S.y(0, -0.4) + 0.004, -0.4], [0, S.y(0, -0.7) + 0.004, -0.7], 0.01, 0.006)
  }
  const ty = 0.19
  for (const sd of SIDES) lampPod(k, sd * 0.12, ty, tz + 0.03, 0.026, -1, 'tail')
  k.add('black', box(0.1, 0.05, 0.004), [0, 0.15, tz - 0.004])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.15, tz - 0.007])
  if (!fit.kit) k.add('chrome', rbox(0.38, 0.022, 0.04, 0.008), [0, 0.1, tz + 0.012])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [sd * 0.1, 0.085, tz + 0.02], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.01, 14), [sd * 0.1, 0.085, tz - 0.006], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
