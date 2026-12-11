import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, plane, poly, rbox, slab, spine, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, canopy, lampPod, tube, wellX, type V3 } from './kit'

// Lakeside Lowrider: a long, low 1960s-style hardtop slammed to the ground. A long flat hood
// with a crease down its middle and a chrome bird on its nose, quad lamps in chrome bezels
// either side of a full-width chrome grille of upright bars, heavy chrome bumpers with bullet
// guards, a pillarless glass house with a long flat roof, a chrome spear down each side and
// chrome-edged fender tips, small tail fins with three round lamps each, and a continental
// spare wheel standing on the back bumper. Pinstripe curls on the hood and deck. Our own
// drawing; the name is invented.

export const LOWRIDER = { len: 1.5, wid: 0.72, wheel: 0.12 }

export function lowriderGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = LOWRIDER.wheel
  const wz = LOWRIDER.len * 0.33
  const fz = 0.745
  const tz = -0.745

  // Body: z, half width, bottom, shoulder, fender top, crease x, middle height. Slab sides, a
  // flat hood and deck, the fender tops rising a little into fins at the back.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.1, 0.196, 0.212, 0.26, 0.222, true),
    bodyRing(0.738, 0.35, 0.09, 0.208, 0.226, 0.28, 0.234, true),
    bodyRing(0.68, 0.36, 0.086, 0.218, 0.236, 0.29, 0.243, true),
    bodyRing(0.45, 0.36, 0.085, 0.222, 0.24, 0.29, 0.247, true),
    bodyRing(0.2, 0.36, 0.085, 0.222, 0.24, 0.29, 0.25, true),
    bodyRing(-0.05, 0.36, 0.085, 0.224, 0.242, 0.29, 0.252, true),
    bodyRing(-0.3, 0.361, 0.085, 0.228, 0.248, 0.29, 0.252, true),
    bodyRing(-0.52, 0.362, 0.087, 0.234, 0.26, 0.29, 0.25, true),
    bodyRing(-0.68, 0.36, 0.093, 0.238, 0.272, 0.29, 0.248, true),
    bodyRing(-0.735, 0.35, 0.1, 0.236, 0.272, 0.285, 0.245, true),
    bodyRing(tz, 0.336, 0.106, 0.232, 0.266, 0.275, 0.242, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Pillarless hardtop: a raked windscreen, a long flat roof and a wide back window.
  const glass = new Loft([
    glassRing(0.2, 0.33, 0.25, 0.305, 0.262, true),
    glassRing(0.14, 0.335, 0.252, 0.295, 0.338, true),
    glassRing(0.08, 0.335, 0.254, 0.288, 0.368, true),
    glassRing(-0.15, 0.335, 0.256, 0.286, 0.376, true),
    glassRing(-0.3, 0.335, 0.256, 0.286, 0.372, true),
    glassRing(-0.38, 0.332, 0.256, 0.292, 0.336, true),
    glassRing(-0.46, 0.322, 0.254, 0.302, 0.262, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.08, -0.36], pillar: [0.2, 0.08], belt: [0.19, -0.45] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // Chrome drip rail along each roof edge, and a chrome window frame along the belt.
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let i = 0; i <= 10; i++) {
      const z = 0.08 + ((-0.36 - 0.08) * i) / 10
      const p = glass.near(z).pts
      rail.push([sd * (p[2][0] - 0.008), p[4][1] + 0.002, z])
    }
    tube(k, 'chrome', rail, 0.004, 16, 5)
    h.bar(k, 'chrome', [sd * 0.338, 0.258, 0.19], [sd * 0.338, 0.258, -0.45], 0.005)
    // Bullet mirror on the door top.
    k.add('chrome', new SphereGeometry(0.016, 12, 8), [sd * 0.355, 0.268, 0.14], [0, 0, 0], [1, 0.8, 1.6])
    k.add('chrome', new CylinderGeometry(0.004, 0.006, 0.02, 8), [sd * 0.352, 0.256, 0.142])
  }
  // Bench seats front and back, a big thin-rimmed wheel, and a dash with a chrome strip.
  for (const sd of SIDES) {
    h.seat(k, sd * 0.13, 0.16, -0.05, 0.17, 0.13)
    h.seat(k, sd * 0.13, 0.16, -0.32, 0.17, 0.13)
  }
  k.add('seat', rbox(0.12, 0.03, 0.16, 0.01), [0, 0.165, -0.05])
  k.add('dash', rbox(0.62, 0.05, 0.08, 0.02), [0, 0.24, 0.17])
  k.add('chrome', box(0.6, 0.006, 0.004), [0, 0.245, 0.129])
  h.steering(k, 0.14, 0.26, 0.09)
  // Antenna on the right front fender.
  h.bar(k, 'chrome', [0.3, S.y(0.3, 0.55), 0.55], [0.31, 0.5, 0.58], 0.003)

  // Wheel arches.
  const R = 0.148
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Hood: a crease down the middle, a chrome bird on the nose, and a chrome strip across the cowl.
  spine(k, 'paint', fz - 0.01, 0.2, (z) => S.y(0, z), () => 0.006, 0.03)
  k.add('chrome', slab([[0, 0], [0.05, 0.006], [0.08, 0.02], [0.06, 0.012], [0.0, 0.012], [-0.03, 0.03], [-0.02, 0.01]], 0.008), [0, S.y(0, 0.7) + 0.004, 0.7], [0, -Math.PI / 2, 0])
  S.top('chrome', box(0.6, 0.012, 0.004), 0, 0.205, 0.004)

  // Face: quad lamps in chrome bezels, a full-width chrome grille of upright bars between and
  // under them, and the chrome bumper with two bullet guards and a plate.
  for (const sd of SIDES) {
    for (const x of [0.2, 0.282]) lampPod(k, sd * x, 0.168, fz, 0.032, 1)
    k.add('chrome', rbox(0.17, 0.07, 0.006, 0.01), [sd * 0.241, 0.168, fz - 0.001])
    k.add('amber', rbox(0.05, 0.014, 0.006, 0.004), [sd * 0.24, 0.12, fz + 0.002])
  }
  k.add('chrome', rbox(0.28, 0.07, 0.01, 0.008), [0, 0.165, fz + 0.002])
  k.add('black', box(0.26, 0.054, 0.004), [0, 0.165, fz + 0.006])
  for (let i = 0; i < 13; i++) k.add('chrome', box(0.006, 0.05, 0.006), [-0.12 + i * 0.02, 0.165, fz + 0.008])
  k.add('chrome', box(0.26, 0.006, 0.008), [0, 0.165, fz + 0.01])
  if (!fit.kit) {
    k.add('chrome', rbox(0.74, 0.045, 0.05, 0.018), [0, 0.098, fz + 0.012])
    for (const sd of SIDES) {
      k.add('chrome', new SphereGeometry(0.018, 14, 10), [sd * 0.13, 0.11, fz + 0.04], [0, 0, 0], [1, 1, 1.4])
      k.add('chrome', rbox(0.05, 0.045, 0.09, 0.018), [sd * 0.345, 0.098, fz - 0.02])
    }
    k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.1, fz + 0.04])
    k.add('black', box(0.11, 0.024, 0.002), [0, 0.1, fz + 0.0425])
  }

  // Sides: a chrome spear from the front fender back to the fin, chrome tips over the front
  // fenders, door cuts, chrome handles, rocker chrome and a small chrome badge.
  for (const sd of SIDES) {
    const spear: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = 0.64 - (1.32 * i) / 14
      spear.push([sd * (S.side(z) + 0.004), 0.2 - 0.025 * (i / 14), z])
    }
    tube(k, 'chrome', spear, 0.005, 28, 5)
    S.wall('chrome', rbox(0.12, 0.008, 0.006, 0.003), sd, 0.67, 0.214, 0.002)
    S.wall('dark', plane(0.004, 0.15), sd, 0.18, 0.165, 0.003)
    S.wall('dark', plane(0.004, 0.15), sd, -0.16, 0.165, 0.003)
    S.wall('chrome', rbox(0.045, 0.01, 0.008, 0.004), sd, -0.12, 0.21, 0.003)
    S.wall('chrome', poly([[-0.02, -0.006], [0.02, -0.006], [0.025, 0.006], [-0.025, 0.006]]), sd, 0.38, 0.215, 0.003)
    if (!fit.kit) k.add('chrome', rbox(0.012, 0.016, wz * 2 - R * 2.2, 0.005), [sd * (S.side(0) + 0.002), 0.094, 0])
    // Tail fin: a chrome cap along the top of the rear fender to the tail.
    tube(k, 'chrome', [[sd * 0.338, 0.263, -0.5], [sd * 0.338, 0.27, -0.62], [sd * 0.332, 0.274, -0.74]], 0.005, 10, 5)
  }

  // Deck: a chrome strip across the trunk's back edge and the key lock.
  S.top('chrome', box(0.58, 0.01, 0.004), 0, -0.72, 0.004)
  S.top('chrome', new CircleGeometry(0.01, 12), 0, -0.7, 0.005)

  // Tail: three round red lamps in chrome bezels under each fin, a chrome panel between them,
  // the chrome bumper with the plate, twin pipes, and the continental spare standing on the
  // bumper behind the trunk.
  const lz = tz - 0.0
  for (const sd of SIDES) {
    for (const x of [0.2, 0.25, 0.3]) lampPod(k, sd * x, 0.2, lz, 0.022, -1, 'tail')
    k.add('chrome', rbox(0.15, 0.05, 0.006, 0.008), [sd * 0.25, 0.2, lz + 0.001])
  }
  k.add('chrome', rbox(0.26, 0.026, 0.006, 0.006), [0, 0.215, lz - 0.002])
  k.add('lamp', box(0.04, 0.012, 0.004), [0, 0.215, lz - 0.0055])
  if (!fit.kit) {
    k.add('chrome', rbox(0.74, 0.045, 0.06, 0.018), [0, 0.1, tz - 0.01])
    for (const sd of SIDES) k.add('chrome', rbox(0.05, 0.045, 0.09, 0.018), [sd * 0.345, 0.1, tz + 0.02])
  }
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.16, tz - 0.0015])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.16, tz - 0.004])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [sd * 0.24, 0.07, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.011, 14), [sd * 0.24, 0.07, tz - 0.0355], [0, Math.PI, 0])
  }
  // Continental kit: a spare wheel in a body-colour cover with a chrome rim and centre cap.
  const cz = tz - 0.035
  const cy = 0.205
  k.add('paint', new CylinderGeometry(0.085, 0.085, 0.045, 24), [0, cy, cz], [Math.PI / 2, 0, 0])
  k.add('chrome', new TorusGeometry(0.085, 0.008, 6, 24), [0, cy, cz - 0.022])
  k.add('chrome', new SphereGeometry(0.03, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, cy, cz - 0.022], [-Math.PI / 2, 0, 0], [1, 0.5, 1])
  k.add('black', box(0.05, 0.06, 0.03), [0, 0.14, tz - 0.02])

  // Pinstripes: thin lines along the hood's edges curling in at the nose, and on the deck.
  if (!fit.hood) for (const sd of SIDES) {
    band(k, S, 'stripe', sd * 0.22, 0.008, 0.7, 0.25, 8)
    band(k, S, 'stripe', sd * 0.17, 0.008, 0.68, 0.35, 6)
    k.add('stripe', decalArc(S, sd, 0.195, 0.7), [0, 0, 0])
  }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.2, 0.008, -0.5, -0.7, 4)
  for (let z = 0.06; z > -0.34; z -= 0.05) k.add('stripe', box(0.008, 0.004, 0.051), [0.0, roofY(z) + 0.002, z])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}

// A pinstripe curl joining the two hood lines at the nose: a half ring lying on the hood.
function decalArc(S: Surface, sd: number, x: number, z: number) {
  const g = new TorusGeometry(0.025, 0.004, 3, 12, Math.PI)
  g.rotateX(-Math.PI / 2)
  g.rotateY(Math.PI / 2 * -sd)
  g.translate(sd * x, S.y(x, z) + 0.004, z)
  return g
}
