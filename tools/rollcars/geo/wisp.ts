import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, tube, wellX, type V3 } from './kit'

// Will-o'-Wisp: the Lantern's prize (Roblox only), a ghostly old roadster that drifts across the
// fields at night. A long, pale body with swept fenders, carriage lanterns glowing on iron
// brackets at each corner, lantern headlamps, a ghost's veil streaming off the back for a wing,
// wisps of light floating over the deck and a miller's sail-wheel for a hubcap ornament on the
// tail. Our own drawing; the name is invented.

export const WISP = { len: 1.48, wid: 0.8, wheel: 0.15 }

export function wispGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = WISP.wheel
  const wz = WISP.len * 0.33
  const fz = 0.73
  const tz = -0.72

  // Body: a narrow, rounded nose, high swept fenders and a teardrop tail.
  const body = new Loft([
    bodyRing(fz, 0.2, 0.09, 0.14, 0.16, 0.12, 0.166, true),
    bodyRing(0.68, 0.3, 0.086, 0.18, 0.21, 0.16, 0.186, true),
    bodyRing(0.58, 0.37, 0.082, 0.21, 0.25, 0.18, 0.198, true),
    bodyRing(0.46, 0.39, 0.08, 0.232, 0.27, 0.19, 0.206, true),
    bodyRing(0.32, 0.38, 0.08, 0.224, 0.256, 0.2, 0.214, true),
    bodyRing(0.14, 0.36, 0.08, 0.216, 0.24, 0.21, 0.222, true),
    bodyRing(-0.04, 0.36, 0.08, 0.218, 0.242, 0.215, 0.228, true),
    bodyRing(-0.22, 0.38, 0.08, 0.236, 0.268, 0.22, 0.234, true),
    bodyRing(-0.4, 0.394, 0.082, 0.25, 0.284, 0.22, 0.236, true),
    bodyRing(-0.54, 0.38, 0.086, 0.244, 0.274, 0.2, 0.228, true),
    bodyRing(-0.64, 0.33, 0.094, 0.226, 0.25, 0.17, 0.214, true),
    bodyRing(tz, 0.24, 0.104, 0.2, 0.22, 0.13, 0.2, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A small rounded cabin.
  const glass = new Loft([
    glassRing(0.12, 0.25, 0.222, 0.22, 0.24, true),
    glassRing(0.04, 0.27, 0.228, 0.22, 0.32, true),
    glassRing(-0.08, 0.27, 0.232, 0.21, 0.36, true),
    glassRing(-0.2, 0.262, 0.236, 0.2, 0.354, true),
    glassRing(-0.3, 0.24, 0.24, 0.17, 0.32, true),
    glassRing(-0.38, 0.19, 0.242, 0.12, 0.28, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.0, -0.3], pillar: [0.12, 0.0], belt: [0.12, -0.38], mirror: [0.08, 0.26, 0.23], roofPart: 'black' })
  interior(k, h, -0.16, 0.06)

  const R = 0.18
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Carriage lanterns at each corner: an iron bracket, a black frame round a glowing glass box,
  // a little peaked cap and a ring to hang it by.
  const lantern = (p: V3, s: number) => {
    k.add('black', box(0.05 * s, 0.008 * s, 0.05 * s), [p[0], p[1] - 0.03 * s, p[2]])
    k.add('amber', box(0.036 * s, 0.05 * s, 0.036 * s), p)
    for (const dx of [-1, 1]) for (const dz of [-1, 1]) k.add('black', box(0.006 * s, 0.056 * s, 0.006 * s), [p[0] + dx * 0.02 * s, p[1], p[2] + dz * 0.02 * s])
    k.add('black', new CylinderGeometry(0.004 * s, 0.032 * s, 0.024 * s, 4), [p[0], p[1] + 0.038 * s, p[2]], [0, Math.PI / 4, 0])
    k.add('black', new TorusGeometry(0.008 * s, 0.002 * s, 5, 10), [p[0], p[1] + 0.056 * s, p[2]])
  }
  for (const sd of SIDES) {
    for (const z of [0.2, -0.46]) {
      const x = sd * (S.side(z) + 0.004)
      const y = S.wallTop(z) - 0.01
      beam(k, 'black', [x, y, z], [x + sd * 0.04, y + 0.02, z], 0.008)
      lantern([x + sd * 0.05, y + 0.02, z], 1)
    }
  }

  // Lantern headlamps: round lamps in chrome buckets, glowing warm.
  for (const sd of SIDES) {
    const x = sd * 0.25, z = 0.62
    lampPod(k, x, S.y(Math.abs(x), z) + 0.022, z + 0.04, 0.042, 1, 'amber')
  }
  // A narrow upright grille like a lantern's door.
  k.add('black', rbox(0.12, 0.08, 0.01, 0.01), [0, 0.13, fz + 0.002])
  for (let i = 0; i < 4; i++) k.add('amber', box(0.018, 0.06, 0.004), [-0.039 + i * 0.026, 0.13, fz + 0.006])
  k.add('chrome', new TorusGeometry(0.06, 0.006, 6, 20), [0, 0.13, fz + 0.006], [0, 0, 0], [1, 0.8, 1])
  if (!fit.kit) k.add('chrome', rbox(0.5, 0.02, 0.04, 0.008), [0, 0.085, fz - 0.005])

  // Wisps: three little glowing spheres floating over the deck on hair-thin stalks.
  for (const [x, z, y] of [[-0.12, -0.44, 0.08], [0.1, -0.52, 0.11], [0.0, -0.36, 0.13]] as const) {
    const b = S.y(Math.abs(x), z)
    beam(k, 'glass', [x, b, z], [x, b + y, z], 0.002)
    k.add('lamp', new SphereGeometry(0.016, 12, 8), [x, b + y, z])
  }

  // The ghost's veil: a pale sheet streaming back off two curved struts, its edge in tatters.
  if (!fit.spoiler) {
    const wzc = -0.58, wy = 0.4
    for (const sd of SIDES) tube(k, 'black', [[sd * 0.12, S.y(0.12, wzc + 0.04), wzc + 0.04], [sd * 0.13, wy - 0.04, wzc], [sd * 0.14, wy, wzc - 0.04]], 0.007, 10, 5)
    const sheetPts: [number, number][] = [[-0.3, 0], [0.3, 0], [0.32, 0.1], [0.24, 0.13], [0.18, 0.1], [0.1, 0.14], [0.02, 0.11], [-0.06, 0.15], [-0.14, 0.11], [-0.22, 0.14], [-0.32, 0.1]]
    k.add('cream', slab(sheetPts, 0.006), [0, wy, wzc - 0.04], [-Math.PI / 2 + 0.2, 0, 0])
  }

  // Back: a sail-wheel (the windmill's sails) on the tail, round tail lamps, a chrome bumper.
  const ty = 0.2
  {
    const p: V3 = [0, ty + 0.01, tz - 0.004]
    k.add('chrome', disc(0.012, 12), p, [0, Math.PI, 0])
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + 0.4
      k.add('dark', box(0.012, 0.05, 0.004), [Math.cos(a) * 0.03, p[1] + Math.sin(a) * 0.03, p[2]], [0, 0, a - Math.PI / 2])
    }
  }
  for (const sd of SIDES) lampPod(k, sd * 0.15, ty, tz + 0.01, 0.024, -1, 'tail')
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.kit) k.add('chrome', rbox(0.44, 0.022, 0.04, 0.008), [0, 0.095, tz + 0.01])
  if (!fit.exhaust) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [0.16, 0.08, tz + 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 14), [0.16, 0.08, tz - 0.016], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
