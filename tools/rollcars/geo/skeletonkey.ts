import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, wellX, type V3 } from './kit'

// Skeleton Key: the City Key's prize (Roblox only), an old-money coupe that opens any door in
// Meridian. A long brass-bodied hood with riveted bands, a keyhole grille in a chrome surround,
// a key's bow for a hood ornament, round lamps in chrome buckets, a short tight cabin and a
// tail cut like a key's teeth, with lock-plate tail lamps. Our own drawing; the name is invented.

export const SKELETONKEY = { len: 1.5, wid: 0.8, wheel: 0.15 }

export function skeletonkeyGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SKELETONKEY.wheel
  const wz = SKELETONKEY.len * 0.33
  const fz = 0.75
  const tz = -0.72

  // Body: a tall, upright nose, a long hood, the cabin set well back, a short tail.
  const body = new Loft([
    bodyRing(fz, 0.27, 0.09, 0.2, 0.226, 0.2, 0.232, true),
    bodyRing(0.7, 0.33, 0.086, 0.214, 0.244, 0.22, 0.244),
    bodyRing(0.58, 0.38, 0.084, 0.226, 0.258, 0.23, 0.252),
    bodyRing(0.44, 0.394, 0.082, 0.232, 0.264, 0.236, 0.256),
    bodyRing(0.28, 0.394, 0.082, 0.234, 0.266, 0.236, 0.258),
    bodyRing(0.1, 0.388, 0.082, 0.236, 0.264, 0.236, 0.258),
    bodyRing(-0.08, 0.388, 0.082, 0.238, 0.266, 0.236, 0.258),
    bodyRing(-0.26, 0.396, 0.082, 0.244, 0.274, 0.236, 0.26),
    bodyRing(-0.44, 0.4, 0.084, 0.248, 0.278, 0.232, 0.262),
    bodyRing(-0.58, 0.39, 0.088, 0.246, 0.274, 0.226, 0.258),
    bodyRing(tz, 0.36, 0.096, 0.236, 0.262, 0.21, 0.25, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A short, upright cabin set back.
  const glass = new Loft([
    glassRing(-0.02, 0.28, 0.262, 0.26, 0.28),
    glassRing(-0.08, 0.29, 0.264, 0.25, 0.38),
    glassRing(-0.2, 0.29, 0.266, 0.25, 0.4),
    glassRing(-0.34, 0.286, 0.268, 0.24, 0.396),
    glassRing(-0.44, 0.27, 0.27, 0.22, 0.37),
    glassRing(-0.5, 0.22, 0.272, 0.16, 0.31),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.08, -0.44], pillar: [-0.02, -0.08], belt: [-0.02, -0.5], mirror: [-0.02, 0.29, 0.27], roofPart: 'black' })
  interior(k, h, -0.28, -0.08)

  const R = 0.18
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Riveted chrome bands across the hood and round the body.
  for (const z of [0.56, 0.3, -0.56]) {
    const pts: V3[] = []
    for (let i = -6; i <= 6; i++) {
      const x = (i / 6) * (S.side(z) - 0.01)
      pts.push([x, S.y(Math.abs(x), z) + 0.004, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'chrome', pts[i], pts[i + 1], 0.016, 0.004)
    for (let i = 0; i < pts.length; i += 2) k.add('chrome', new SphereGeometry(0.006, 8, 6), [pts[i][0], pts[i][1] + 0.003, z])
  }
  // A brass (chrome) bead along each flank, studded with rivets.
  for (const sd of SIDES) {
    beam(k, 'chrome', [sd * (S.side(0.6) + 0.003), 0.18, 0.6], [sd * (S.side(-0.6) + 0.003), 0.18, -0.6], 0.008, 0.006)
    for (let i = 0; i < 12; i++) {
      const z = 0.55 - i * 0.1
      k.add('chrome', new SphereGeometry(0.005, 8, 6), [sd * (S.side(z) + 0.004), 0.16, z])
    }
  }

  // The keyhole grille: a black keyhole in a chrome surround filling the tall nose.
  {
    const keyhole: [number, number][] = []
    for (let i = 0; i <= 16; i++) { const a = -0.25 * Math.PI + (i / 16) * 1.5 * Math.PI; keyhole.push([Math.cos(a) * 0.05, 0.17 + Math.sin(a) * 0.05]) }
    keyhole.push([-0.03, 0.1], [0.03, 0.1])
    const ring: [number, number][] = []
    for (let i = 0; i < 20; i++) { const a = (i / 20) * Math.PI * 2; ring.push([Math.cos(a) * 0.12, 0.15 + Math.sin(a) * 0.075]) }
    k.add('chrome', frame(ring, ring.map(([x, y]) => [x * 0.82, 0.15 + (y - 0.15) * 0.75]), 0.014), [0, 0, fz + 0.006])
    k.add('black', poly(ring.map(([x, y]) => [x * 0.82, 0.15 + (y - 0.15) * 0.75])), [0, 0, fz + 0.003])
    k.add('chrome', poly(keyhole.map(([x, y]) => [x * 0.9, y])), [0, -0.004, fz + 0.007])
    k.add('black', poly(keyhole.map(([x, y]) => [x * 0.62, 0.165 + (y - 0.165) * 0.75])), [0, -0.004, fz + 0.009])
  }
  // A key's bow for the hood ornament: a chrome ring with a trefoil inside, on a stem.
  {
    const z = 0.7
    const y = S.y(0, z)
    beam(k, 'chrome', [0, y, z], [0, y + 0.03, z], 0.008)
    k.add('chrome', new TorusGeometry(0.03, 0.007, 8, 24), [0, y + 0.06, z])
    for (const a of [0, 2.09, 4.19]) k.add('chrome', new TorusGeometry(0.01, 0.003, 6, 14), [Math.sin(a) * 0.012, y + 0.06 + Math.cos(a) * 0.012, z])
  }
  // Round lamps in chrome buckets standing out on the fenders.
  for (const sd of SIDES) {
    const x = sd * 0.27, z = 0.7
    lampPod(k, x, S.y(Math.abs(x), z) + 0.02, z, 0.042, 1)
    k.add('amber', disc(0.012, 12), [sd * 0.36, 0.2, fz - 0.06], [0, 0, 0])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.66, 0.03, 0.05, 0.012), [0, 0.088, fz + 0.01])
    for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 10), [sd * 0.18, 0.11, fz + 0.03], [Math.PI / 2, 0, 0])
  }

  // Tail: cut like a key's teeth, lock-plate lamps, the plate and a chrome bumper.
  const ty = 0.2
  k.add('black', box(0.6, 0.07, 0.006), [0, ty, tz + 0.001])
  for (const sd of SIDES) {
    const x = sd * 0.2
    k.add('chrome', rbox(0.1, 0.07, 0.006, 0.012), [x, ty, tz - 0.002])
    k.add('tail', disc(0.022, 16), [x, ty + 0.008, tz - 0.006], [0, Math.PI, 0])
    k.add('black', poly([[-0.005, 0], [0.005, 0], [0.004, -0.024], [-0.004, -0.024]]), [x, ty + 0.004, tz - 0.0075], [0, Math.PI, 0])
  }
  if (!fit.spoiler) {
    // The key's teeth: a stepped fin along the deck's edge.
    const wzc = -0.62
    const y0 = S.y(0, wzc)
    const steps = [0.03, 0.05, 0.02, 0.06, 0.035, 0.05, 0.025]
    for (let i = 0; i < steps.length; i++) k.add('chrome', box(0.08, steps[i], 0.02), [-0.24 + i * 0.08, y0 + steps[i] / 2, wzc])
    k.add('chrome', box(0.58, 0.012, 0.03), [0, y0 + 0.006, wzc])
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.kit) k.add('chrome', rbox(0.64, 0.026, 0.04, 0.01), [0, 0.092, tz - 0.004])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [sd * 0.26, 0.08, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 14), [sd * 0.26, 0.08, tz - 0.036], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
