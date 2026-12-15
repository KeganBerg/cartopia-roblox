import { CircleGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, canopy, lampPod, tube, wellX, type V3 } from './kit'

// Grandview Stretch: a stretched luxury limousine. An upright chrome grille with a standing
// ornament and twin pennant flags on the front fenders, slim paired lamps, a long, level
// body with three tall windows a side framed in chrome, a raised roof over the lounge with a
// line of ceiling lights inside, a partition behind the driver, side and back lounge seats and
// a lit bar, chrome rocker strips, slim tail lamps over a chrome bumper and twin pipes. Our
// own drawing; the name is invented.

export const STRETCH = { len: 2.0, wid: 0.72, wheel: 0.15 }

export function stretchGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = STRETCH.wheel
  const wz = STRETCH.len * 0.33
  const fz = 1.0
  const tz = -1.0

  const body = new Loft([
    bodyRing(fz, 0.3, 0.1, 0.2, 0.222, 0.24, 0.232, true),
    bodyRing(0.99, 0.335, 0.09, 0.214, 0.236, 0.26, 0.244, true),
    bodyRing(0.94, 0.355, 0.085, 0.222, 0.246, 0.27, 0.254, true),
    bodyRing(0.8, 0.36, 0.085, 0.226, 0.25, 0.27, 0.26, true),
    bodyRing(0.5, 0.36, 0.085, 0.228, 0.252, 0.28, 0.266, true),
    bodyRing(0.3, 0.36, 0.085, 0.232, 0.256, 0.29, 0.27, true),
    bodyRing(-0.3, 0.36, 0.085, 0.232, 0.256, 0.29, 0.27, true),
    bodyRing(-0.6, 0.36, 0.085, 0.232, 0.256, 0.29, 0.27, true),
    bodyRing(-0.82, 0.358, 0.087, 0.236, 0.262, 0.29, 0.27, true),
    bodyRing(-0.94, 0.35, 0.095, 0.236, 0.262, 0.28, 0.266, true),
    bodyRing(-0.99, 0.335, 0.102, 0.232, 0.256, 0.27, 0.262, true),
    bodyRing(tz, 0.31, 0.11, 0.228, 0.25, 0.25, 0.258, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A long glass house: windscreen, a level roof raised a step over the lounge, back window.
  const glass = new Loft([
    glassRing(0.42, 0.33, 0.262, 0.3, 0.272, true),
    glassRing(0.34, 0.335, 0.266, 0.296, 0.37, true),
    glassRing(0.26, 0.335, 0.27, 0.29, 0.408, true),
    glassRing(0.05, 0.335, 0.27, 0.29, 0.414, true),
    glassRing(-0.05, 0.335, 0.27, 0.29, 0.434, true),
    glassRing(-0.55, 0.335, 0.27, 0.29, 0.434, true),
    glassRing(-0.64, 0.332, 0.27, 0.292, 0.41, true),
    glassRing(-0.71, 0.322, 0.268, 0.296, 0.35, true),
    glassRing(-0.77, 0.3, 0.266, 0.28, 0.275, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.26, -0.64], pillar: [0.42, 0.26], belt: [0.41, -0.76] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // Pillars between the windows, chrome frames round them, and a chrome strip along the belt.
  for (const sd of SIDES) {
    for (const z of [0.06, -0.3]) h.bar(k, 'black', [sd * 0.336, 0.275, z], [sd * 0.29, roofY(z) - 0.01, z], 0.03)
    const top: V3[] = []
    for (let i = 0; i <= 16; i++) {
      const z = 0.3 - (0.95 * i) / 16
      const p = glass.near(z).pts
      top.push([sd * (p[2][0] + 0.003), p[2][1] - 0.004, z])
    }
    tube(k, 'chrome', top, 0.004, 32, 5)
    h.bar(k, 'chrome', [sd * 0.339, 0.272, 0.4], [sd * 0.339, 0.272, -0.75], 0.005)
    // Mirror on the front door.
    h.bar(k, 'chrome', [sd * 0.33, 0.28, 0.32], [sd * 0.37, 0.3, 0.31], 0.006)
    k.add('chrome', rbox(0.03, 0.035, 0.05, 0.01), [sd * 0.38, 0.305, 0.31])
  }

  // Inside: the driver's seats and dash, a partition with a small window, then the lounge with
  // a long side seat, a back bench, a lit bar along the other side and lights in the ceiling.
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.17, 0.15, 0.15, 0.14)
  k.add('dash', rbox(0.6, 0.05, 0.08, 0.02), [0, 0.27, 0.36])
  h.steering(k, 0.13, 0.29, 0.29)
  k.add('black', box(0.64, 0.17, 0.016), [0, 0.32, 0.04])
  k.add('glass', plane(0.3, 0.06), [0, 0.38, 0.03], [0, Math.PI, 0])
  k.add('seat', rbox(0.12, 0.05, 0.5, 0.02), [-0.22, 0.18, -0.3])
  k.add('seat', rbox(0.03, 0.13, 0.5, 0.012), [-0.29, 0.26, -0.3])
  k.add('seat', rbox(0.6, 0.05, 0.13, 0.02), [0, 0.18, -0.66])
  k.add('seat', rbox(0.6, 0.13, 0.03, 0.012), [0, 0.26, -0.73], [-0.12, 0, 0])
  k.add('wood', rbox(0.1, 0.09, 0.4, 0.012), [0.24, 0.2, -0.28])
  k.add('lamp', box(0.004, 0.012, 0.36), [0.188, 0.22, -0.28])
  for (const z of [-0.18, -0.24, -0.3, -0.36]) k.add('chrome', new CylinderGeometry(0.008, 0.006, 0.026, 10), [0.24, 0.258, z])
  for (let z = 0.0; z > -0.58; z -= 0.08) k.add('lamp', new SphereGeometry(0.008, 8, 6), [0, roofY(z) - 0.024, z])

  // Wheel arches.
  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  // Fender arches: the tyres stand proud of the flat side, so each one gets a body-colour
  // arch out over its top (a black liner under it, a chrome trim round its edge), the
  // way a limousine's fenders hood its wheels. Wide enough that a turned wheel stays under
  // it (Kegan, 2026-12-14: the tyres stuck out of the fenders).
  // A half ring over the axle; `drop` runs its ends that far (radians) below the axle (negative:
  // above it). The liner and trim end lower than the fender, so no two end in one plane.
  const half = (ri: number, ro: number, drop = 0, seg = 22): [number, number][] => {
    const out: [number, number][] = []
    const at = (i: number) => -drop + (i / seg) * (Math.PI + 2 * drop)
    for (let i = 0; i <= seg; i++) out.push([Math.cos(at(i)) * ro, Math.sin(at(i)) * ro])
    for (let i = seg; i >= 0; i--) out.push([Math.cos(at(i)) * ri, Math.sin(at(i)) * ri])
    return out
  }
  // Clear of the tyre (a turned tyre reaches no higher) and of a Lift Kit's bigger tyre, with
  // the ends stopping a little above the axle so the fenders stay low.
  const rIn = r + 0.02
  const rOut = r + 0.04
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    // In past the tyre's inner face (0.27): the body's top is lower than the tyre there, so a
    // shorter arch left a sliver of tyre showing by the hood (Kegan, 2026-12-14).
    const x0 = 0.258
    const x1 = 0.432
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(rIn, rOut, -0.21), x1 - x0), [sd * mid, r, zz], [0, Math.PI / 2, 0])
    k.add('black', slab(half(rIn - 0.006, rIn + 0.001, -0.18), x1 - x0 - 0.012), [sd * (mid + 0.002), r, zz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(half(rIn - 0.004, rIn + 0.012, -0.15), 0.006), [sd * (x1 + 0.002), r, zz], [0, Math.PI / 2, 0])
  }

  // Hood: a chrome strip down the middle to a standing ornament, and the cowl vent.
  if (!fit.hood) band(k, S, 'chrome', 0, 0.012, 0.96, 0.45, 6, 0.003)
  k.add('chrome', new CylinderGeometry(0.006, 0.01, 0.02, 10), [0, S.y(0, 0.96) + 0.01, 0.96])
  k.add('chrome', slab([[0, 0], [0.016, 0.03], [0, 0.05], [-0.016, 0.03]], 0.004), [0, S.y(0, 0.96) + 0.02, 0.96])
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.43, 0.004)
  // Pennant flags on chrome staffs at the front corners of the fenders.
  for (const sd of SIDES) {
    const x = sd * 0.3, z = 0.9
    const y = S.y(0.3, z)
    h.bar(k, 'chrome', [x, y, z], [x, y + 0.09, z], 0.003)
    k.add('tail', poly([[0, 0], [-0.05, -0.012], [0, -0.03]]), [x, y + 0.09, z], [0, Math.PI / 2, 0])
  }

  // Face: an upright chrome grille of fine bars in a heavy surround, paired slim lamps either
  // side, amber corners, and the chrome bumper with a plate.
  const gout: [number, number][] = [[-0.11, 0], [0.11, 0], [0.11, 0.105], [0.09, 0.115], [-0.09, 0.115], [-0.11, 0.105]]
  const gin: [number, number][] = [[-0.095, 0.012], [0.095, 0.012], [0.095, 0.1], [-0.095, 0.1]]
  k.add('chrome', frame(gout, gin, 0.014), [0, 0.125, fz + 0.004])
  k.add('black', poly(gin), [0, 0.125, fz + 0.003])
  for (let i = 0; i < 12; i++) k.add('chrome', box(0.005, 0.088, 0.006), [-0.088 + i * 0.016, 0.181, fz + 0.004])
  for (const sd of SIDES) {
    k.add('black', rbox(0.13, 0.05, 0.008, 0.008), [sd * 0.21, 0.19, fz + 0.001])
    for (const dx of [-0.032, 0.032]) {
      k.add('lamp', rbox(0.056, 0.034, 0.006, 0.006), [sd * 0.21 + dx, 0.19, fz + 0.004])
      k.add('chrome', rbox(0.06, 0.004, 0.006, 0.002), [sd * 0.21 + dx, 0.19, fz + 0.007])
    }
    k.add('amber', rbox(0.03, 0.03, 0.006, 0.006), [sd * 0.3, 0.19, fz - 0.006])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.7, 0.045, 0.05, 0.016), [0, 0.11, fz + 0.012])
    k.add('black', box(0.6, 0.008, 0.004), [0, 0.11, fz + 0.0375])
  }
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.11, fz + 0.042])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.11, fz + 0.047])

  // Sides: four door cuts with chrome handles, chrome rockers, a crest on the back pillar and
  // a fine pinstripe along the shoulder.
  for (const sd of SIDES) {
    for (const z of [0.42, 0.06, -0.3, -0.46]) S.wall('dark', plane(0.004, 0.16), sd, z, 0.165, 0.003)
    for (const z of [0.1, -0.26]) S.wall('chrome', rbox(0.05, 0.01, 0.008, 0.004), sd, z, 0.235, 0.003)
    if (!fit.kit) k.add('chrome', rbox(0.012, 0.022, wz * 2 - R * 2.3, 0.006), [sd * (S.side(0) + 0.002), 0.1, 0])
    S.wall('chrome', new CircleGeometry(0.014, 12), sd, -0.72, 0.31, 0.002)
    for (const [z0, z1] of [[0.46, 0], [0, -0.46]]) S.wall('stripe', plane(z0 - z1, 0.008), sd, (z0 + z1) / 2, 0.248, 0.002)
    S.wall('amber', plane(0.035, 0.012), sd, 0.95, 0.16, 0.003)
    S.wall('tail', plane(0.035, 0.012), sd, -0.95, 0.2, 0.003)
  }

  // Deck and tail: a chrome strip on the trunk's edge, slim tail lamps wrapping the corners, a
  // chrome panel between them, reversing lamps, the bumper with the plate and twin pipes.
  S.top('chrome', box(0.56, 0.01, 0.004), 0, -0.975, 0.004)
  for (const sd of SIDES) {
    k.add('black', rbox(0.14, 0.04, 0.008, 0.008), [sd * 0.22, 0.21, tz - 0.001])
    k.add('tail', rbox(0.13, 0.03, 0.006, 0.006), [sd * 0.22, 0.21, tz - 0.004])
    k.add('lamp', rbox(0.03, 0.012, 0.006, 0.004), [sd * 0.13, 0.2, tz - 0.004])
  }
  k.add('chrome', rbox(0.2, 0.03, 0.006, 0.006), [0, 0.21, tz - 0.002])
  if (!fit.kit) k.add('chrome', rbox(0.7, 0.045, 0.05, 0.016), [0, 0.115, tz - 0.012])
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.165, tz - 0.002])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.165, tz - 0.007])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [sd * 0.22, 0.075, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.011, 14), [sd * 0.22, 0.075, tz - 0.0355], [0, Math.PI, 0])
  }

  // Roof stripe.
  for (let z = 0.24; z > -0.62; z -= 0.05) k.add('stripe', box(0.06, 0.004, 0.051), [0, roofY(z) + 0.002, z])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
