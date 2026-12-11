import { CircleGeometry, ConeGeometry, CylinderGeometry, ExtrudeGeometry, LatheGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, poly, rbox, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, lampPod, tube, wellX, type V3 } from './kit'

// Atomo Jetsetter: a 1950s space-age dream car. A round, smooth pontoon body, a clear bubble
// over the whole cabin crossed by chrome hoops, an oval chrome mouth with two bullet cones
// on the bumper, lamps tucked under hooded fenders, a cream cove swept along each side under
// a chrome spear, and two jet pods riding the rear quarters with chrome intake rings,
// glowing exhausts and swept fins over rocket tail lamps. Our own drawing; the name is
// invented.

export const JETSETTER = { len: 1.46, wid: 0.76, wheel: 0.15 }

// A jet pod lying along z: a rounded nose, a long body and a flared exhaust, r across.
function pod(r: number, l: number) {
  const p: [number, number][] = [[0.001, l / 2], [r * 0.45, l / 2 - r * 0.15], [r * 0.8, l / 2 - r * 0.55], [r, l / 2 - r * 1.2], [r, -l / 2 + r * 0.6], [r * 0.92, -l / 2 + r * 0.15], [r * 0.9, -l / 2]]
  const g = new LatheGeometry(p.reverse().map(([x, y]) => new Vector2(x, y)), 24)
  g.rotateX(Math.PI / 2)
  return g
}

export function jetsetterGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = JETSETTER.wheel
  const wz = JETSETTER.len * 0.33
  const fz = 0.73
  const tz = -0.73

  const body = new Loft([
    bodyRing(fz, 0.26, 0.11, 0.19, 0.21, 0.16, 0.22, true),
    bodyRing(0.7, 0.33, 0.095, 0.215, 0.24, 0.2, 0.236, true),
    bodyRing(0.62, 0.366, 0.086, 0.234, 0.262, 0.22, 0.244, true),
    bodyRing(0.5, 0.376, 0.083, 0.24, 0.268, 0.22, 0.246, true),
    bodyRing(0.3, 0.372, 0.082, 0.236, 0.262, 0.24, 0.25, true),
    bodyRing(0.1, 0.368, 0.082, 0.234, 0.258, 0.26, 0.254, true),
    bodyRing(-0.15, 0.37, 0.082, 0.236, 0.262, 0.27, 0.256, true),
    bodyRing(-0.4, 0.376, 0.084, 0.242, 0.27, 0.27, 0.256, true),
    bodyRing(-0.6, 0.368, 0.09, 0.244, 0.274, 0.26, 0.254, true),
    bodyRing(-0.7, 0.345, 0.1, 0.24, 0.266, 0.25, 0.25, true),
    bodyRing(tz, 0.31, 0.11, 0.232, 0.254, 0.22, 0.244, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The bubble: clear glass over the whole cabin, three chrome hoops across it and a chrome
  // rail round its foot.
  const glass = new Loft([
    glassRing(0.27, 0.3, 0.25, 0.26, 0.262, true),
    glassRing(0.2, 0.318, 0.254, 0.29, 0.34, true),
    glassRing(0.08, 0.322, 0.258, 0.282, 0.41, true),
    glassRing(-0.06, 0.322, 0.26, 0.276, 0.44, true),
    glassRing(-0.2, 0.32, 0.26, 0.27, 0.432, true),
    glassRing(-0.32, 0.31, 0.26, 0.256, 0.392, true),
    glassRing(-0.41, 0.28, 0.259, 0.22, 0.33, true),
    glassRing(-0.46, 0.22, 0.258, 0.15, 0.27, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  for (const z of [0.12, -0.08, -0.28]) {
    const p = glass.near(z).pts
    const hoop: V3[] = []
    for (const sd of [-1, 1]) {
      const pts: V3[] = [[sd * (p[1][0] + 0.004), p[1][1], z], [sd * (p[2][0] + 0.004), p[2][1], z], [sd * (p[3][0] + 0.003), p[3][1] + 0.003, z]]
      hoop.push(...(sd < 0 ? pts : pts.reverse()))
    }
    hoop.splice(3, 0, [0, p[4][1] + 0.004, z])
    tube(k, 'chrome', hoop, 0.005, 24, 5)
  }
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const z = 0.26 - (0.72 * i) / 12
      const p = glass.near(z).pts
      rail.push([sd * (p[1][0] + 0.004), p[1][1] + 0.006, z])
    }
    tube(k, 'chrome', rail, 0.006, 24, 5)
  }
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.17, -0.1, 0.16, 0.15)
  k.add('dash', rbox(0.56, 0.05, 0.08, 0.02), [0, 0.27, 0.19])
  k.add('display', new CircleGeometry(0.02, 16), [0, 0.282, 0.148], [-0.4, 0, 0])
  h.steering(k, 0.13, 0.29, 0.1)

  // Wheel arches.
  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Hood: a chrome jet ornament on the nose and a stripe down the middle.
  k.add('chrome', new ConeGeometry(0.012, 0.07, 12), [0, S.y(0, 0.64) + 0.012, 0.64], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) k.add('chrome', new ConeGeometry(0.008, 0.03, 4), [sd * 0.016, S.y(0, 0.62) + 0.012, 0.62], [Math.PI / 2, 0, sd * 0.6], [1, 1, 0.3])
  if (!fit.hood) band(k, S, 'stripe', 0, 0.06, 0.7, 0.3, 6)

  // Face: an oval chrome mouth with three chrome bars across its black, lamps under hooded
  // fenders, amber parking lamps, and the bumper with two bullet cones.
  k.add('black', new CircleGeometry(1, 28), [0, 0.165, fz + 0.002], [0, 0, 0], [0.14, 0.045, 1])
  k.add('chrome', new TorusGeometry(1, 0.06, 6, 32), [0, 0.165, fz + 0.004], [0, 0, 0], [0.145, 0.05, 0.12])
  for (const dy of [-0.018, 0, 0.018]) k.add('chrome', rbox(0.26 - Math.abs(dy) * 6, 0.006, 0.006, 0.003), [0, 0.165 + dy, fz + 0.006])
  for (const sd of SIDES) {
    lampPod(k, sd * 0.25, 0.215, fz - 0.025, 0.036, 1)
    k.add('paint', new SphereGeometry(0.05, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.25, 0.235, fz - 0.03], [Math.PI / 2 - 0.3, 0, 0], [1, 1.2, 0.5])
    k.add('amber', new CircleGeometry(0.014, 14), [sd * 0.29, 0.15, fz - 0.012])
  }
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.36, 0.11, fz - 0.08], [-0.3, 0.105, fz + 0.005], [0, 0.1, fz + 0.022], [0.3, 0.105, fz + 0.005], [0.36, 0.11, fz - 0.08]], 0.02, 24, 8)
    for (const sd of SIDES) k.add('chrome', new ConeGeometry(0.022, 0.07, 16), [sd * 0.12, 0.115, fz + 0.06], [Math.PI / 2, 0, 0])
  }

  // Sides: a cream cove from behind the front wheel to the rear wheel, a chrome spear over it,
  // door cuts and push-button handles.
  for (const sd of SIDES) {
    const cove: [number, number][] = []
    for (let i = 0; i <= 16; i++) {
      const a = (i / 16) * Math.PI
      cove.push([Math.cos(a) * 0.27, Math.sin(a) * 0.045 * (1 - 0.4 * Math.cos(a))])
    }
    for (let i = 0; i <= 16; i++) {
      const a = Math.PI + (i / 16) * Math.PI
      cove.push([Math.cos(a) * 0.27, Math.sin(a) * 0.02])
    }
    S.wall('cream', poly(cove), sd, 0.0, 0.16, 0.003)
    const spear: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = 0.62 - (1.2 * i) / 14
      spear.push([sd * (S.side(z) + 0.004), 0.21 - 0.03 * Math.sin((i / 14) * Math.PI), z])
    }
    tube(k, 'chrome', spear, 0.0045, 28, 5)
    S.wall('dark', new CircleGeometry(0.005, 10).scale(1, 30, 1), sd, 0.24, 0.17, 0.003)
    S.wall('chrome', new CircleGeometry(0.008, 12), sd, -0.1, 0.225, 0.004)
    k.add('chrome', new SphereGeometry(0.014, 12, 8), [sd * 0.34, S.y(0.34, 0.3) + 0.012, 0.3], [0, 0, 0], [1, 0.8, 1.8])
  }

  // Jet pods on the rear quarters: chrome intake rings, glowing exhausts, swept fins on top
  // and rocket tail lamps under them.
  if (!fit.spoiler) for (const sd of SIDES) {
    const x = sd * 0.29
    const zc = -0.42
    const py = S.y(0.29, zc) + 0.035
    k.add('paint', pod(0.045, 0.62), [x, py, zc])
    k.add('chrome', new TorusGeometry(0.03, 0.006, 6, 18), [x, py, zc + 0.27])
    k.add('black', disc(0.03, 16), [x, py, zc + 0.268])
    k.add('chrome', new CylinderGeometry(0.042, 0.04, 0.03, 20, 1, true), [x, py, zc - 0.31], [Math.PI / 2, 0, 0])
    k.add('amber', disc(0.036, 18), [x, py, zc - 0.31], [0, Math.PI, 0])
    k.add('tail', disc(0.02, 18), [x, py, zc - 0.312], [0, Math.PI, 0])
    const fin = new ExtrudeGeometry(new Shape([[-0.05, 0], [-0.3, 0], [-0.33, 0.12], [-0.28, 0.12]].map(([a, b]) => new Vector2(a, b))), { depth: 0.004, bevelEnabled: true, bevelThickness: 0.004, bevelSize: 0.004, bevelSegments: 3 })
    fin.translate(0, 0, -0.002)
    k.add('paint', fin, [x, py + 0.035, zc + 0.02], [0, -Math.PI / 2, 0])
    k.add('chrome', new CylinderGeometry(0.003, 0.003, 0.11, 6), [x, py + 0.11, zc - 0.29], [0.4, 0, 0])
  }
  for (const sd of SIDES) {
    k.add('tail', new ConeGeometry(0.024, 0.06, 16), [sd * 0.25, 0.2, tz - 0.015], [-Math.PI / 2, 0, 0])
    k.add('chrome', new TorusGeometry(0.024, 0.005, 6, 16), [sd * 0.25, 0.2, tz + 0.012])
  }

  // Tail: a chrome strip across the deck's edge, the plate in a chrome bezel, the wrap-round
  // bumper with the pipes coming out through it.
  S.top('chrome', box(0.4, 0.008, 0.004), 0, -0.71, 0.004)
  k.add('chrome', rbox(0.13, 0.042, 0.006, 0.008), [0, 0.18, tz - 0.001])
  k.add('black', box(0.11, 0.026, 0.002), [0, 0.18, tz - 0.0045])
  if (!fit.kit) tube(k, 'chrome', [[-0.36, 0.115, tz + 0.08], [-0.3, 0.11, tz - 0.005], [0, 0.105, tz - 0.022], [0.3, 0.11, tz - 0.005], [0.36, 0.115, tz + 0.08]], 0.02, 24, 8)
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.013, 0.013, 0.04, 14), [sd * 0.13, 0.085, tz - 0.02], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.01, 14), [sd * 0.13, 0.085, tz - 0.0405], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
