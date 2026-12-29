import { CircleGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, canopy, onQuarter, quarter, tube, wellX, type V3 } from './kit'

// Magnate: the businesses' top prize (Roblox only, shared/Business MILESTONES, Kegan's "Build it
// as planned" 2026-12-25; model shown to him before it goes in), kept after 2,500,000 coins taken.
// A tall, stately stretch limousine trimmed in gold, unlike the low Grandview Stretch: a high,
// flat-sided body with a long level hood, a tall gold temple grille of upright bars under a
// winged crown ornament, slim light strips over round lamps, a gold line along the belt and gold
// sills, five windows a side framed in gold, coach doors to the lounge with a gold crest on the
// pillar behind them, a raised lounge roof with a glass sunroof and gold rails, a starlit
// ceiling over cream facing seats and a gold bar, a full-width light bar across the tail over a
// gold panel, and four pipes in a gold-edged diffuser. Gold parts use the amber trim colour, like
// the Bullion's. Our own drawing; the name is invented.

export const MAGNATE = { len: 2.1, wid: 0.76, wheel: 0.16 }

export function magnateGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MAGNATE.wheel
  const wz = MAGNATE.len * 0.33
  const fz = 1.05
  const tz = -1.05

  // A high, level body: upright sides, a soft shoulder and a long flat hood (higher than the
  // Grandview's), easing in only at the very ends.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.11, 0.244, 0.274, 0.27, 0.284, true),
    bodyRing(1.04, 0.355, 0.1, 0.258, 0.286, 0.28, 0.296, true),
    bodyRing(1.0, 0.372, 0.092, 0.27, 0.298, 0.29, 0.308, true),
    bodyRing(0.85, 0.378, 0.09, 0.282, 0.31, 0.29, 0.32, true),
    bodyRing(0.5, 0.38, 0.09, 0.284, 0.312, 0.3, 0.324, true),
    bodyRing(0.3, 0.38, 0.09, 0.286, 0.314, 0.31, 0.326, true),
    bodyRing(-0.4, 0.38, 0.09, 0.286, 0.314, 0.31, 0.326, true),
    bodyRing(-0.7, 0.38, 0.09, 0.286, 0.314, 0.31, 0.326, true),
    bodyRing(-0.88, 0.378, 0.092, 0.286, 0.314, 0.31, 0.324, true),
    bodyRing(-1.0, 0.37, 0.1, 0.278, 0.306, 0.3, 0.316, true),
    bodyRing(-1.04, 0.355, 0.108, 0.27, 0.298, 0.29, 0.308, true),
    bodyRing(tz, 0.33, 0.116, 0.26, 0.288, 0.27, 0.298, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A long glass house: an upright windscreen, the driver's roof, then on level over the lounge
  // , and an upright back window.
  const glass = new Loft([
    glassRing(0.46, 0.352, 0.32, 0.318, 0.33, true),
    glassRing(0.36, 0.356, 0.322, 0.316, 0.43, true),
    glassRing(0.28, 0.356, 0.324, 0.314, 0.472, true),
    glassRing(0.18, 0.356, 0.324, 0.312, 0.486, true),
    glassRing(0.0, 0.356, 0.324, 0.312, 0.49, true),
    glassRing(-0.4, 0.356, 0.324, 0.312, 0.49, true),
    glassRing(-0.64, 0.356, 0.324, 0.312, 0.488, true),
    glassRing(-0.73, 0.354, 0.324, 0.312, 0.474, true),
    glassRing(-0.8, 0.346, 0.322, 0.314, 0.42, true),
    glassRing(-0.87, 0.33, 0.32, 0.31, 0.335, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.28, -0.73], pillar: [0.46, 0.28], belt: [0.45, -0.86] })
  // The back pillar: solid and painted, down to the belt.
  quarter(k, glass, -0.63, -0.865)
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009

  // Pillars between the windows (five a side), gold frames round the glass, a gold line along
  // the belt and door mirrors.
  for (const sd of SIDES) {
    for (const z of [0.08, -0.16, -0.4, -0.62]) h.bar(k, 'black', [sd * 0.357, 0.326, z], [sd * 0.315, roofY(z) - 0.026, z], 0.032)
    const top: V3[] = []
    for (let i = 0; i <= 18; i++) {
      const z = 0.3 - (0.92 * i) / 18
      const p = glass.near(z).pts
      top.push([sd * (p[2][0] + 0.003), p[2][1] - 0.004, z])
    }
    tube(k, 'amber', top, 0.004, 36, 5)
    h.bar(k, 'amber', [sd * 0.365, 0.333, 0.43], [sd * 0.365, 0.333, -0.84], 0.005)
    h.bar(k, 'chrome', [sd * 0.35, 0.33, 0.34], [sd * 0.395, 0.35, 0.33], 0.006)
    k.add('black', rbox(0.032, 0.04, 0.055, 0.012), [sd * 0.405, 0.356, 0.33])
    k.add('amber', box(0.004, 0.006, 0.05), [sd * 0.422, 0.356, 0.33])
  }

  // Inside: the driver's seats and dash, a partition with a small screen, then the lounge: two
  // cream benches facing each other, a gold bar with a lit strip and bottles along one side, a
  // screen on the partition and a starlit ceiling.
  for (const sd of SIDES) h.seat(k, sd * 0.14, 0.18, 0.18, 0.15, 0.15)
  k.add('dash', rbox(0.64, 0.05, 0.08, 0.02), [0, 0.3, 0.38])
  h.steering(k, 0.14, 0.32, 0.31)
  k.add('black', box(0.68, 0.19, 0.016), [0, 0.35, 0.06])
  k.add('display', box(0.2, 0.09, 0.004), [0, 0.38, 0.05], [0, Math.PI, 0])
  k.add('cream', rbox(0.62, 0.05, 0.13, 0.02), [0, 0.19, -0.04])
  k.add('cream', rbox(0.62, 0.14, 0.03, 0.012), [0, 0.28, 0.03], [0.12, 0, 0])
  k.add('cream', rbox(0.62, 0.05, 0.14, 0.02), [0, 0.19, -0.7])
  k.add('cream', rbox(0.62, 0.14, 0.03, 0.012), [0, 0.28, -0.78], [-0.12, 0, 0])
  k.add('wood', rbox(0.1, 0.1, 0.36, 0.012), [0.25, 0.21, -0.37])
  k.add('amber', box(0.104, 0.006, 0.364), [0.25, 0.263, -0.37])
  k.add('lamp', box(0.004, 0.012, 0.32), [0.198, 0.23, -0.37])
  for (const z of [-0.26, -0.32, -0.38, -0.44]) {
    k.add('black', new CylinderGeometry(0.009, 0.009, 0.03, 10), [0.26, 0.281, z])
    k.add('amber', new CylinderGeometry(0.004, 0.006, 0.014, 8), [0.26, 0.303, z])
  }
  for (let z = 0.0; z > -0.62; z -= 0.06) for (const x of [-0.18, -0.06, 0.06, 0.18]) {
    k.add('lamp', new SphereGeometry(0.005, 6, 4), [x + ((Math.round(z * 100) % 2) ? 0.03 : 0), roofY(z) - 0.026, z])
  }

  // Wheel arches.
  const R = 0.182
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  // Fender arches hooding the wheels (the Grandview's way, so a turned tyre stays under them):
  // body colour, a black liner, and a gold edge.
  const half = (ri: number, ro: number, drop = 0, seg = 22): [number, number][] => {
    const out: [number, number][] = []
    const at = (i: number) => -drop + (i / seg) * (Math.PI + 2 * drop)
    for (let i = 0; i <= seg; i++) out.push([Math.cos(at(i)) * ro, Math.sin(at(i)) * ro])
    for (let i = seg; i >= 0; i--) out.push([Math.cos(at(i)) * ri, Math.sin(at(i)) * ri])
    return out
  }
  const rIn = r + 0.02
  const rOut = r + 0.042
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    const x0 = 0.276
    const x1 = 0.452
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(rIn, rOut, -0.21), x1 - x0), [sd * mid, r, zz], [0, Math.PI / 2, 0])
    k.add('black', slab(half(rIn - 0.006, rIn + 0.001, -0.18), x1 - x0 - 0.012), [sd * (mid + 0.002), r, zz], [0, Math.PI / 2, 0])
    k.add('amber', slab(half(rIn - 0.004, rIn + 0.01, -0.15), 0.006), [sd * (x1 + 0.002), r, zz], [0, Math.PI / 2, 0])
  }

  // Hood: a raised gold spine to the winged crown ornament, and a black cowl vent.
  if (!fit.hood) band(k, S, 'amber', 0, 0.014, 1.0, 0.46, 6, 0.004)
  {
    const y = S.y(0, 1.0)
    k.add('amber', new CylinderGeometry(0.008, 0.012, 0.02, 12), [0, y + 0.01, 1.0])
    // Two swept wings either side of a small crown of three points.
    for (const sd of SIDES) k.add('amber', poly([[0, 0], [sd * 0.05, 0.026], [sd * 0.044, 0.012], [sd * 0.008, -0.004]]), [0, y + 0.024, 0.998], [0, 0, 0])
    k.add('amber', poly([[-0.014, 0], [0.014, 0], [0.014, 0.012], [0.007, 0.02], [0, 0.012], [-0.007, 0.02], [-0.014, 0.012]]), [0, y + 0.03, 1.0])
  }
  S.top('black', box(0.54, 0.02, 0.004), 0, 0.45, 0.004)

  // Face: a tall gold temple grille (a heavy surround, a peaked top and upright bars), slim light
  // strips over round lamps either side, and a black lower intake with a gold blade.
  const gout: [number, number][] = [[-0.1, 0], [0.1, 0], [0.1, 0.14], [0.06, 0.158], [-0.06, 0.158], [-0.1, 0.14]]
  const gin: [number, number][] = [[-0.084, 0.014], [0.084, 0.014], [0.084, 0.132], [0.05, 0.146], [-0.05, 0.146], [-0.084, 0.132]]
  k.add('amber', frame(gout, gin, 0.018), [0, 0.128, fz + 0.004])
  k.add('black', poly(gin), [0, 0.128, fz + 0.003])
  for (let i = 0; i < 11; i++) k.add('amber', box(0.005, 0.12, 0.006), [-0.075 + i * 0.015, 0.2, fz + 0.005])
  for (const sd of SIDES) {
    k.add('black', rbox(0.15, 0.07, 0.008, 0.01), [sd * 0.235, 0.215, fz - 0.002])
    k.add('lamp', rbox(0.13, 0.012, 0.006, 0.004), [sd * 0.235, 0.244, fz + 0.002])
    for (const dx of [-0.035, 0.035]) {
      k.add('chrome', new CircleGeometry(0.022, 16), [sd * 0.235 + dx, 0.205, fz + 0.003])
      k.add('lamp', new CircleGeometry(0.016, 16), [sd * 0.235 + dx, 0.205, fz + 0.004])
    }
  }
  if (!fit.kit) {
    k.add('black', rbox(0.5, 0.04, 0.02, 0.012), [0, 0.085, fz + 0.004])
    k.add('amber', box(0.44, 0.006, 0.004), [0, 0.085, fz + 0.016])
    k.add('paint', rbox(0.76, 0.03, 0.04, 0.012), [0, 0.11, fz + 0.01])
  }
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.108, fz + 0.032])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.108, fz + 0.035])

  // Sides: door cuts (the back pair hinged at the rear, coach doors), gold handles, gold sills, a
  // gold crest on the pillar behind the coach doors, side lamps and a gold belt line.
  for (const sd of SIDES) {
    for (const z of [0.44, 0.08, -0.16, -0.4, -0.62]) S.wall('dark', plane(0.004, 0.17), sd, z, 0.185, 0.003)
    for (const z of [0.12, -0.2, -0.36]) S.wall('amber', rbox(0.05, 0.01, 0.008, 0.004), sd, z, 0.255, 0.003)
    if (!fit.kit) {
      k.add('black', rbox(0.016, 0.03, wz * 2 - R * 2.3, 0.008), [sd * (S.side(0) + 0.002), 0.11, 0])
      k.add('amber', rbox(0.006, 0.008, wz * 2 - R * 2.3, 0.003), [sd * (S.side(0) + 0.011), 0.12, 0])
    }
    onQuarter(k, glass, 'amber', new CircleGeometry(0.02, 16), sd, -0.73, 0.39, 0.002)
    onQuarter(k, glass, 'black', new CircleGeometry(0.014, 16), sd, -0.73, 0.39, 0.003)
    onQuarter(k, glass, 'amber', poly([[-0.008, -0.008], [-0.008, 0.008], [0, 0.002], [0.008, 0.008], [0.008, -0.008]]), sd, -0.73, 0.39, 0.004)
    for (const [z0, z1] of [[0.98, 0.46], [0.42, -0.84], [-0.88, -0.98]]) S.wall('amber', plane(z0 - z1, 0.006), sd, (z0 + z1) / 2, 0.27, 0.002)
    S.wall('lamp', plane(0.04, 0.012), sd, 0.98, 0.21, 0.003)
    S.wall('tail', plane(0.04, 0.012), sd, -0.98, 0.23, 0.003)
  }

  // The lounge roof: a glass sunroof in a black surround and two gold rails along it.
  {
    const z0 = -0.1, z1 = -0.56
    const y = roofY((z0 + z1) / 2)
    k.add('black', box(0.3, 0.006, z0 - z1 + 0.04), [0, y + 0.002, (z0 + z1) / 2])
    k.add('glass', box(0.26, 0.006, z0 - z1), [0, y + 0.005, (z0 + z1) / 2])
    for (const sd of SIDES) {
      h.bar(k, 'amber', [sd * 0.22, y + 0.012, z0 + 0.04], [sd * 0.22, y + 0.012, z1 - 0.04], 0.006)
      for (const z of [z0 + 0.04, z1 - 0.04]) h.bar(k, 'amber', [sd * 0.22, y, z], [sd * 0.22, y + 0.012, z], 0.005)
    }
  }

  // Tail: a full-width light bar under a gold strip, a gold panel with a crest, the bumper and
  // plate, and four pipes in a black diffuser with a gold edge.
  S.top('amber', box(0.6, 0.008, 0.004), 0, -1.03, 0.004)
  k.add('black', rbox(0.62, 0.05, 0.008, 0.01), [0, 0.235, tz - 0.001])
  k.add('tail', rbox(0.6, 0.016, 0.006, 0.005), [0, 0.248, tz - 0.004])
  for (const sd of SIDES) {
    k.add('tail', rbox(0.1, 0.03, 0.006, 0.006), [sd * 0.25, 0.228, tz - 0.004])
    k.add('lamp', rbox(0.03, 0.01, 0.006, 0.004), [sd * 0.15, 0.222, tz - 0.004])
  }
  k.add('amber', rbox(0.16, 0.026, 0.006, 0.006), [0, 0.222, tz - 0.004])
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.175, tz - 0.002])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.175, tz - 0.007])
  if (!fit.kit) {
    k.add('paint', rbox(0.76, 0.03, 0.04, 0.012), [0, 0.12, tz - 0.01])
    k.add('black', rbox(0.56, 0.04, 0.02, 0.01), [0, 0.09, tz - 0.004])
    k.add('amber', box(0.5, 0.006, 0.004), [0, 0.112, tz - 0.016])
  }
  if (!fit.exhaust) for (const x of [-0.22, -0.16, 0.16, 0.22]) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [x, 0.085, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.011, 14), [x, 0.085, tz - 0.0375], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
