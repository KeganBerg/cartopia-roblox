import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Starseeker: the Star Circle's prize (Roblox only), a grand tourer for chasing falling stars.
// A long, smooth night-sky body scattered with a constellation of tiny lights, an observatory
// dome of glass over the cabin with a brass telescope riding on the roof, crescent-moon tail
// lamps, a ringed-planet halo for a wing and star-point eyes. Our own drawing; the name is
// invented.

export const STARSEEKER = { len: 1.5, wid: 0.82, wheel: 0.15 }

export function starseekerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = STARSEEKER.wheel
  const wz = STARSEEKER.len * 0.33
  const fz = 0.74
  const tz = -0.74

  // Body: a long, soft hood, a waisted middle and a fastback tail.
  const body = new Loft([
    bodyRing(fz, 0.26, 0.088, 0.12, 0.14, 0.1, 0.146, true),
    bodyRing(0.68, 0.34, 0.082, 0.15, 0.176, 0.14, 0.164, true),
    bodyRing(0.58, 0.39, 0.078, 0.19, 0.226, 0.17, 0.18, true),
    bodyRing(0.46, 0.406, 0.076, 0.222, 0.256, 0.19, 0.19, true),
    bodyRing(0.32, 0.404, 0.076, 0.228, 0.258, 0.2, 0.2, true),
    bodyRing(0.16, 0.39, 0.076, 0.224, 0.25, 0.21, 0.214, true),
    bodyRing(-0.02, 0.384, 0.076, 0.226, 0.25, 0.22, 0.226, true),
    bodyRing(-0.2, 0.396, 0.076, 0.24, 0.266, 0.23, 0.238, true),
    bodyRing(-0.38, 0.41, 0.078, 0.25, 0.278, 0.23, 0.242, true),
    bodyRing(-0.54, 0.404, 0.082, 0.246, 0.272, 0.22, 0.236, true),
    bodyRing(-0.66, 0.38, 0.09, 0.236, 0.258, 0.205, 0.226, true),
    bodyRing(tz, 0.34, 0.1, 0.224, 0.244, 0.18, 0.214, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The observatory: a tall, round glass dome over the cabin, ribbed in brass (chrome).
  const glass = new Loft([
    glassRing(0.24, 0.27, 0.23, 0.24, 0.26, true),
    glassRing(0.14, 0.29, 0.236, 0.25, 0.34, true),
    glassRing(0.02, 0.296, 0.24, 0.26, 0.392, true),
    glassRing(-0.1, 0.296, 0.244, 0.26, 0.404, true),
    glassRing(-0.22, 0.29, 0.248, 0.25, 0.39, true),
    glassRing(-0.34, 0.27, 0.252, 0.22, 0.35, true),
    glassRing(-0.44, 0.22, 0.256, 0.16, 0.3, true),
    glassRing(-0.52, 0.14, 0.258, 0.08, 0.27, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.04, -0.2], pillar: [0.24, -0.04], belt: [0.24, -0.5], mirror: [0.19, 0.27, 0.25], roofPart: 'chrome' })
  const top = (z: number) => glass.near(z).pts[4][1]
  // Brass ribs over the dome.
  for (const z of [0.12, -0.32]) {
    const p = glass.near(z).pts
    const pts: V3[] = []
    for (let i = -4; i <= 4; i++) {
      const t = i / 4
      const x = t * p[2][0]
      pts.push([x, p[1][1] + (top(z) - p[1][1]) * Math.sqrt(Math.max(0, 1 - t * t)) + 0.006, z])
    }
    tube(k, 'chrome', pts, 0.005, 16, 5)
  }
  interior(k, h, -0.14, 0.12)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The telescope on the roof: a brass tube on a mount, pointing up past the nose.
  {
    const z = -0.12
    const y = top(z) + 0.012
    k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.03, 16), [0, y, z])
    beam(k, 'chrome', [0, y + 0.015, z], [0, y + 0.05, z], 0.012)
    const a: V3 = [0, y + 0.06, z - 0.08], b: V3 = [0, y + 0.1, z + 0.14]
    beam(k, 'dark', a, b, 0.036)
    k.add('chrome', new TorusGeometry(0.022, 0.005, 6, 16), [0, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], [Math.PI / 2 - 0.18, 0, 0])
    k.add('chrome', new CylinderGeometry(0.026, 0.022, 0.03, 16), [0, b[1] + 0.004, b[2] + 0.014], [Math.PI / 2 - 0.18, 0, 0])
    k.add('lamp', disc(0.02, 16), [0, b[1] + 0.007, b[2] + 0.03], [-0.18, 0, 0])
  }

  // A constellation: tiny lights scattered over the hood and the haunches, joined by fine lines.
  const stars: [number, number][] = [[0.08, 0.6], [0.16, 0.5], [0.05, 0.42], [0.2, 0.36], [0.13, 0.28]]
  for (const sd of SIDES) {
    const pts: V3[] = stars.map(([x, z]) => [sd * x, S.y(x, z) + 0.004, z])
    for (const p of pts) k.add('lamp', new SphereGeometry(0.008, 8, 6), p)
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'chrome', pts[i], pts[i + 1], 0.002, 0.002)
    for (const [x, z] of [[0.3, -0.36], [0.34, -0.46], [0.27, -0.52], [0.36, -0.28]]) k.add('lamp', new SphereGeometry(0.007, 8, 6), [sd * x, S.y(x, z) + 0.004, z])
  }

  // Eyes: four-pointed stars of light under a sweep of chrome.
  for (const sd of SIDES) {
    const x = sd * 0.24, z = 0.62
    const star = poly([[0, 0.03], [0.008, 0.008], [0.03, 0], [0.008, -0.008], [0, -0.03], [-0.008, -0.008], [-0.03, 0], [-0.008, 0.008]])
    S.top('lamp', star, x, z, 0.004)
    S.top('chrome', box(0.12, 0.006, 0.004), x - sd * 0.01, z + 0.04, 0.004, sd * 0.2)
  }
  k.add('black', rbox(0.3, 0.04, 0.01, 0.01), [0, 0.11, fz + 0.002])
  for (let i = 0; i < 5; i++) k.add('lamp', new SphereGeometry(0.005, 6, 5), [-0.1 + i * 0.05, 0.11, fz + 0.007])
  if (!fit.kit) k.add('black', box(0.56, 0.012, 0.06), [0, 0.078, fz - 0.02])

  // The wing: a planet's ring on two thin struts, a small brass planet at its middle.
  if (!fit.spoiler) {
    const wzc = -0.62, wy = 0.34
    for (const sd of SIDES) beam(k, 'chrome', [sd * 0.14, S.y(0.14, wzc), wzc], [sd * 0.14, wy, wzc - 0.01], 0.01, 0.024)
    k.add('dark', new TorusGeometry(0.16, 0.012, 6, 40), [0, wy, wzc - 0.01], [Math.PI / 2 - 0.12, 0, 0], [1.55, 0.55, 1])
    k.add('chrome', new TorusGeometry(0.13, 0.004, 4, 40), [0, wy + 0.001, wzc - 0.01], [Math.PI / 2 - 0.12, 0, 0], [1.55, 0.55, 1])
    k.add('chrome', new SphereGeometry(0.035, 16, 12), [0, wy + 0.01, wzc - 0.01])
  }

  // Back: crescent-moon tail lamps, the plate, a soft diffuser, twin round pipes.
  const ty = 0.19
  k.add('black', box(0.62, 0.066, 0.006), [0, ty, tz + 0.001])
  for (const sd of SIDES) {
    const cx = sd * 0.2
    const moon: [number, number][] = []
    for (let i = 0; i <= 10; i++) { const a = -Math.PI / 2 + (i / 10) * Math.PI; moon.push([Math.cos(a) * 0.028, Math.sin(a) * 0.028]) }
    for (let i = 10; i >= 0; i--) { const a = -Math.PI / 2 + (i / 10) * Math.PI; moon.push([Math.cos(a) * 0.012 + 0.006, Math.sin(a) * 0.024]) }
    k.add('tail', poly(moon.map(([x, y]) => [sd * x, y])), [cx, ty, tz - 0.004], [0, Math.PI, 0])
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.13, tz - 0.002])
  if (!fit.kit) k.add('black', box(0.6, 0.026, 0.06), [0, 0.088, tz + 0.025])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.04, 14), [sd * 0.22, 0.1, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.014, 14), [sd * 0.22, 0.1, tz - 0.031], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
