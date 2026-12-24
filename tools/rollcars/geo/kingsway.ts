import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, wellX, type V3 } from './kit'

// Kingsway GT: the story's last prize (Roblox only, Kegan's OK 2026-12-24; shared/Story Chapter
// 5), Victor Steele's own car, won off him in the midnight race. A long, low two-door grand
// tourer: a very long hood with a gold crown ornament on its nose and a raised chrome spine, a
// wide chrome grille of upright bars with a gold crown badge in it, slim twin lamps under chrome
// brows, a fastback cabin set far back with a gloss black roof, broad haunches, a chrome spear
// and a gold pinstripe along each flank, chrome side pipes under the doors, a ducktail lip, four
// round tail lamps in chrome rings, a gold crown on the tail panel and four pipes. Our own
// drawing; the name is invented.

export const KINGSWAY = { len: 1.56, wid: 0.84, wheel: 0.155 }

// A crown's outline (base band and five points), w wide, h tall, in its own x/y.
function crown(w: number, h: number): [number, number][] {
  const b = h * 0.34
  return [
    [-w / 2, 0], [w / 2, 0], [w / 2, b], [w * 0.5, h], [w * 0.3, b * 1.35], [w * 0.2, h * 0.86],
    [w * 0.08, b * 1.35], [0, h * 1.06], [-w * 0.08, b * 1.35], [-w * 0.2, h * 0.86], [-w * 0.3, b * 1.35], [-w * 0.5, h], [-w / 2, b],
  ]
}

export function kingswayGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = KINGSWAY.wheel
  const wz = KINGSWAY.len * 0.33
  const fz = 0.78
  const tz = -0.76

  // Body: a long low hood between rounded front fenders, a waist that pinches at the doors and
  // broad haunches over the rear wheels, a short tail.
  const body = new Loft([
    bodyRing(fz, 0.34, 0.085, 0.15, 0.17, 0.2, 0.17, true),
    bodyRing(0.74, 0.4, 0.078, 0.178, 0.202, 0.22, 0.19, true),
    bodyRing(0.66, 0.432, 0.074, 0.204, 0.232, 0.23, 0.206, true),
    bodyRing(0.52, 0.442, 0.072, 0.214, 0.242, 0.24, 0.216, true),
    bodyRing(0.38, 0.434, 0.072, 0.214, 0.242, 0.24, 0.224, true),
    bodyRing(0.22, 0.414, 0.072, 0.212, 0.24, 0.24, 0.23, true),
    bodyRing(0.04, 0.404, 0.072, 0.214, 0.24, 0.24, 0.236, true),
    bodyRing(-0.14, 0.414, 0.072, 0.22, 0.246, 0.24, 0.242, true),
    bodyRing(-0.32, 0.438, 0.074, 0.23, 0.258, 0.25, 0.248, true),
    bodyRing(-0.48, 0.446, 0.076, 0.236, 0.264, 0.25, 0.252, true),
    bodyRing(-0.62, 0.436, 0.082, 0.238, 0.266, 0.25, 0.256, true),
    bodyRing(-0.71, 0.41, 0.09, 0.236, 0.262, 0.24, 0.258, true),
    bodyRing(tz, 0.38, 0.098, 0.232, 0.256, 0.23, 0.254, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low fastback cabin set far back: a raked screen, a short roof, the glass sweeping down to
  // the tail.
  const glass = new Loft([
    glassRing(0.06, 0.32, 0.248, 0.28, 0.26, true),
    glassRing(-0.02, 0.322, 0.252, 0.27, 0.318, true),
    glassRing(-0.12, 0.322, 0.256, 0.262, 0.352, true),
    glassRing(-0.24, 0.322, 0.26, 0.258, 0.362, true),
    glassRing(-0.36, 0.322, 0.262, 0.252, 0.352, true),
    glassRing(-0.48, 0.318, 0.264, 0.24, 0.322, true),
    glassRing(-0.6, 0.31, 0.264, 0.22, 0.29, true),
    glassRing(-0.68, 0.296, 0.262, 0.19, 0.27, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.1, -0.42], pillar: [0.06, -0.1], belt: [0.06, -0.68], mirror: [0.02, 0.3, 0.27], roofPart: 'black' })
  interior(k, h, -0.24, 0.0)

  const R = 0.18
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Nose: a wide chrome grille of upright bars with a gold crown badge in its middle, slim twin
  // lamps either side under chrome brows, a chrome lip and a black splitter.
  const gy = 0.125
  k.add('chrome', rbox(0.38, 0.072, 0.012, 0.026), [0, gy, fz + 0.002])
  k.add('black', rbox(0.35, 0.056, 0.01, 0.022), [0, gy, fz + 0.006])
  for (let i = 0; i < 13; i++) k.add('chrome', box(0.005, 0.05, 0.006), [-0.15 + i * 0.025, gy, fz + 0.01])
  k.add('amber', poly(crown(0.07, 0.046)), [0, gy - 0.02, fz + 0.014])
  for (const sd of SIDES) {
    // A slim lamp each side of the grille, in a chrome bezel, and a second, smaller one outboard.
    k.add('chrome', rbox(0.1, 0.03, 0.008, 0.012), [sd * 0.255, 0.15, fz + 0.002])
    k.add('lamp', rbox(0.09, 0.02, 0.006, 0.008), [sd * 0.255, 0.15, fz + 0.006])
    // Chrome brow over the lamps.
    beam(k, 'chrome', [sd * 0.2, 0.172, fz + 0.004], [sd * 0.31, 0.174, fz - 0.004], 0.004, 0.005)
    // Little round fog lamps low in the bumper.
    k.add('chrome', new TorusGeometry(0.014, 0.003, 6, 14), [sd * 0.24, 0.088, fz - 0.004])
    k.add('lamp', disc(0.012, 14), [sd * 0.24, 0.088, fz - 0.002])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.66, 0.018, 0.03, 0.008), [0, 0.07, fz - 0.002])
    k.add('black', box(0.64, 0.01, 0.07), [0, 0.056, fz - 0.03])
  }

  // The hood: a raised chrome spine from the screen to the nose, two gold pinstripes beside it,
  // and the gold crown ornament standing on the nose.
  if (!fit.hood) {
    const pts: V3[] = []
    for (let i = 0; i <= 10; i++) {
      const z = fz - 0.04 - i * ((fz - 0.12) / 10)
      pts.push([0, S.y(0, z) + 0.004, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'chrome', pts[i], pts[i + 1], 0.016, 0.006)
    for (const sd of SIDES) {
      const x = sd * 0.06
      for (let i = 0; i < 9; i++) {
        const z0 = fz - 0.06 - i * 0.07, z1 = z0 - 0.07
        if (z1 < 0.1) break
        beam(k, 'amber', [x, S.y(Math.abs(x), z0) + 0.002, z0], [x, S.y(Math.abs(x), z1) + 0.002, z1], 0.004, 0.002)
      }
    }
    const oz = fz - 0.05
    const oy = S.y(0, oz) + 0.01
    k.add('chrome', new CylinderGeometry(0.014, 0.018, 0.012, 14), [0, oy, oz])
    k.add('amber', poly(crown(0.05, 0.04)), [0, oy + 0.006, oz])
    for (const dx of [-0.025, -0.0125, 0, 0.0125, 0.025]) {
      const top = Math.abs(dx) > 0.02 ? 0.046 : Math.abs(dx) > 0.01 ? 0.04 : 0.048
      k.add('amber', new SphereGeometry(0.004, 8, 6), [dx, oy + 0.006 + top, oz])
    }
  }

  // Flanks: a chrome spear from behind the front wheel into the door, a gold pinstripe along the
  // shoulder nose to tail, chrome side pipes under the doors, chrome door handles.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 16; i++) {
      const z = fz - 0.04 - i * ((fz - 0.04 - (tz + 0.04)) / 16)
      pts.push([sd * (S.side(z) + 0.003), S.wallTop(z) - 0.014, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'amber', pts[i], pts[i + 1], 0.003, 0.006)
    const s0 = wz - R - 0.02, s1 = -0.12
    beam(k, 'chrome', [sd * (S.side(s0) + 0.004), 0.17, s0], [sd * (S.side(s1) + 0.004), 0.165, s1], 0.008, 0.012)
    k.add('chrome', new ConeGeometry(0.008, 0.03, 10), [sd * (S.side(s1) + 0.004), 0.165, s1 - 0.012], [-Math.PI / 2, 0, 0])
    if (!fit.kit) {
      const px = sd * (S.side(0) + 0.012)
      k.add('chrome', new CylinderGeometry(0.014, 0.014, wz * 2 - R * 2 - 0.08, 14), [px, 0.088, 0], [Math.PI / 2, 0, 0])
      for (const z of [-0.12, 0, 0.12]) k.add('black', new CylinderGeometry(0.016, 0.016, 0.012, 14), [px, 0.088, z], [Math.PI / 2, 0, 0])
    }
    k.add('chrome', rbox(0.008, 0.01, 0.05, 0.004), [sd * (S.side(-0.16) + 0.004), 0.222, -0.16])
  }

  // Tail: a ducktail lip, four round lamps in chrome rings, a gold crown in the middle of a black
  // tail panel, the plate, a chrome bumper and four pipes.
  const ty = 0.2
  k.add('paint', rbox(0.6, 0.016, 0.05, 0.006), [0, S.y(0, tz + 0.03) + 0.01, tz + 0.01], [-0.25, 0, 0])
  k.add('black', rbox(0.3, 0.05, 0.006, 0.012), [0, ty, tz - 0.003])
  for (const sd of SIDES) {
    for (const dx of [0, 0.075]) {
      const x = sd * (0.29 - dx)
      k.add('chrome', new TorusGeometry(0.03, 0.006, 8, 20), [x, ty, tz - 0.004])
      k.add('tail', disc(0.027, 20), [x, ty, tz - 0.006], [0, Math.PI, 0])
    }
  }
  k.add('amber', poly(crown(0.06, 0.04)), [0, ty - 0.018, tz - 0.008], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.135, tz - 0.003])
  if (!fit.kit) {
    k.add('chrome', rbox(0.62, 0.02, 0.03, 0.008), [0, 0.085, tz - 0.004])
    k.add('black', box(0.5, 0.014, 0.05), [0, 0.06, tz - 0.012])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    for (const dx of [0, 0.05]) {
      const x = sd * (0.14 + dx)
      k.add('chrome', new CylinderGeometry(0.015, 0.015, 0.05, 14), [x, 0.068, tz - 0.012], [Math.PI / 2, 0, 0])
      k.add('black', disc(0.011, 14), [x, 0.068, tz - 0.038], [0, Math.PI, 0])
    }
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
