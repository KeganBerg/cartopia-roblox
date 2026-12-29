import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, beam, canopy, flankX, lampPod, quarter, sidePlate, tube, wellX } from './kit'

// Iron Curtain: Bunker 9's prize (Roblox only), left in the missile silo where a missile stood. A
// long armoured staff car of the old Cold War: a tall square-shouldered body in gunmetal, riveted
// armour plates down its flanks, an upright chrome grille of heavy bars, round lamps in chrome
// pods, staff pennants on the front wings, a searchlight and a little radar dome on the roof with
// a whip aerial, a spare wheel on its tail and a thin red pinstripe. Our own drawing; the name is
// invented.

export const IRONCURTAIN = { len: 1.62, wid: 0.78, wheel: 0.155 }

export function ironcurtainGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = IRONCURTAIN.wheel
  const wz = IRONCURTAIN.len * 0.32
  const fz = 0.81
  const tz = -0.81

  // A long, level body: a tall square nose, flat flanks falling straight, a square tail.
  const body = new Loft([
    bodyRing(fz, 0.31, 0.1, 0.222, 0.242, 0.25, 0.252, true),
    bodyRing(0.8, 0.345, 0.092, 0.24, 0.262, 0.268, 0.272, true),
    bodyRing(0.75, 0.362, 0.088, 0.252, 0.276, 0.28, 0.286, true),
    bodyRing(0.56, 0.37, 0.086, 0.266, 0.29, 0.29, 0.302, true),
    bodyRing(0.28, 0.372, 0.086, 0.27, 0.294, 0.298, 0.308, true),
    bodyRing(-0.28, 0.372, 0.086, 0.27, 0.294, 0.298, 0.308, true),
    bodyRing(-0.62, 0.37, 0.088, 0.27, 0.296, 0.296, 0.306, true),
    bodyRing(-0.76, 0.36, 0.094, 0.266, 0.292, 0.286, 0.302, true),
    bodyRing(-0.8, 0.346, 0.1, 0.258, 0.282, 0.274, 0.292, true),
    bodyRing(tz, 0.33, 0.108, 0.25, 0.274, 0.256, 0.284, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A tall six-light glasshouse: an upright windscreen, a long level roof, an upright back window.
  const glass = new Loft([
    glassRing(0.38, 0.34, 0.303, 0.302, 0.313, true),
    glassRing(0.28, 0.345, 0.306, 0.304, 0.41, true),
    glassRing(0.2, 0.348, 0.308, 0.306, 0.455, true),
    glassRing(0.1, 0.349, 0.308, 0.31, 0.474, true),
    glassRing(0, 0.349, 0.308, 0.31, 0.478, true),
    glassRing(-0.35, 0.349, 0.308, 0.31, 0.478, true),
    glassRing(-0.5, 0.349, 0.308, 0.31, 0.474, true),
    glassRing(-0.58, 0.347, 0.307, 0.308, 0.458, true),
    glassRing(-0.64, 0.342, 0.306, 0.304, 0.4, true),
    glassRing(-0.69, 0.334, 0.304, 0.3, 0.315, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.2, -0.58], pillar: [0.38, 0.2], belt: [0.37, -0.68] })
  // Blind back quarters in armour plate.
  quarter(k, glass, -0.44, -0.685)
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  const sideX = (z: number) => glass.near(z).pts[2][0]
  // Thick armoured pillars between the six side windows.
  for (const sd of SIDES) for (const z of [0.06, -0.22]) h.bar(k, 'black', [sd * 0.349, 0.31, z], [sd * (sideX(z) - 0.002), roofY(z) - 0.012, z], 0.034)

  // Inside: the driver's seat and a bench, the partition with its little window, a map table.
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.17, 0.1, 0.15, 0.14)
  k.add('dash', rbox(0.6, 0.05, 0.08, 0.02), [0, 0.295, 0.3])
  h.steering(k, 0.13, 0.315, 0.21)
  k.add('black', box(0.62, 0.18, 0.016), [0, 0.345, -0.03])
  k.add('glass', box(0.22, 0.06, 0.004), [0, 0.39, -0.042])
  k.add('seat', rbox(0.56, 0.08, 0.16, 0.02), [0, 0.2, -0.42])
  k.add('seat', rbox(0.56, 0.16, 0.05, 0.02), [0, 0.28, -0.5])
  k.add('wood', box(0.3, 0.01, 0.14), [0, 0.25, -0.18])
  k.add('cream', box(0.22, 0.002, 0.1), [0, 0.256, -0.18])

  // Riveted armour plates down each flank: a raised panel on each door, a row of rivets top and bottom.
  for (const sd of SIDES) {
    for (const [z0, z1] of [[0.3, 0.03], [0.01, -0.24]] as [number, number][]) {
      sidePlate(k, body, 'paint', sd, z0 - 0.01, z1 + 0.01, 0.135, 0.268, 0.008)
      for (let z = z0 - 0.03; z > z1 + 0.02; z -= 0.05) for (const y of [0.15, 0.253]) {
        k.add('chrome', new SphereGeometry(0.005, 6, 4), [sd * (flankX(body, z, y) + 0.005), y, z])
      }
    }
    // A chrome line along the belt, door cuts with chrome handles, a mirror.
    h.bar(k, 'chrome', [sd * 0.357, 0.318, 0.36], [sd * 0.357, 0.318, -0.67], 0.005)
    for (const z of [0.34, 0.02, -0.26]) S.wall('dark', plane(0.004, 0.18), sd, z, 0.18, 0.003)
    for (const z of [0.08, -0.2]) S.wall('chrome', rbox(0.05, 0.01, 0.008, 0.004), sd, z, 0.25, 0.003)
    h.bar(k, 'chrome', [sd * 0.335, 0.32, 0.3], [sd * 0.38, 0.34, 0.29], 0.006)
    k.add('chrome', rbox(0.03, 0.035, 0.05, 0.01), [sd * 0.39, 0.345, 0.29])
    if (!fit.kit) k.add('chrome', rbox(0.012, 0.022, wz * 2 - 0.4, 0.006), [sd * (S.side(0) + 0.002), 0.105, 0])
  }

  // Wheel arches with deep fenders over the tyres.
  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  const half = (ri: number, ro: number, drop = 0, seg = 22): [number, number][] => {
    const out: [number, number][] = []
    const at = (i: number) => -drop + (i / seg) * (Math.PI + 2 * drop)
    for (let i = 0; i <= seg; i++) out.push([Math.cos(at(i)) * ro, Math.sin(at(i)) * ro])
    for (let i = seg; i >= 0; i--) out.push([Math.cos(at(i)) * ri, Math.sin(at(i)) * ri])
    return out
  }
  const rIn = r + 0.02
  const rOut = r + 0.045
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    const x0 = 0.262
    const x1 = 0.44
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(rIn, rOut, -0.2), x1 - x0), [sd * mid, r, zz], [0, Math.PI / 2, 0])
    k.add('black', slab(half(rIn - 0.006, rIn + 0.001, -0.17), x1 - x0 - 0.012), [sd * (mid + 0.002), r, zz], [0, Math.PI / 2, 0])
  }

  // Hood: a raised centre spine, louvres down each side, the staff pennants on the front wings.
  if (!fit.hood) {
    band(k, S, 'chrome', 0, 0.012, 0.79, 0.4, 6, 0.003)
    for (const sd of SIDES) for (let i = 0; i < 5; i++) S.top('black', box(0.06, 0.004, 0.012), sd * 0.16, 0.66 - i * 0.04, 0.003)
  }
  for (const sd of SIDES) {
    const x = sd * 0.3
    const y = S.y(0.3, 0.72)
    h.bar(k, 'chrome', [x, y, 0.72], [x, y + 0.16, 0.72], 0.004)
    k.add('chrome', new SphereGeometry(0.007, 8, 6), [x, y + 0.165, 0.72])
    // (The pennant: a little swallow-tailed flag streaming back.)
    k.add('stripe', slab([[0, 0], [0.09, 0.006], [0.07, 0.022], [0.09, 0.04], [0, 0.046]], 0.002), [x, y + 0.11, 0.72], [0, Math.PI / 2, 0])
  }

  // Face: an upright chrome grille of heavy bars, round lamps in chrome pods, fog lamps, a
  // heavy bumper with over-riders.
  const gout: [number, number][] = [[-0.13, 0], [0.13, 0], [0.13, 0.13], [-0.13, 0.13]]
  const gin: [number, number][] = [[-0.114, 0.012], [0.114, 0.012], [0.114, 0.118], [-0.114, 0.118]]
  k.add('chrome', frame(gout, gin, 0.016), [0, 0.12, fz + 0.004])
  k.add('black', poly(gin), [0, 0.12, fz + 0.003])
  for (let i = 0; i < 9; i++) k.add('chrome', box(0.012, 0.106, 0.01), [-0.096 + i * 0.024, 0.185, fz + 0.006])
  k.add('stripe', new CylinderGeometry(0.018, 0.018, 0.006, 5), [0, 0.268, fz + 0.002], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) {
    lampPod(k, sd * 0.215, 0.2, fz + 0.002, 0.036, 1)
    lampPod(k, sd * 0.215, 0.12, fz + 0.002, 0.022, 1)
    k.add('amber', rbox(0.03, 0.02, 0.006, 0.006), [sd * 0.31, 0.155, fz - 0.006])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.62, 0.04, 0.04, 0.012), [0, 0.09, fz + 0.03])
    for (const sd of SIDES) k.add('chrome', rbox(0.03, 0.07, 0.04, 0.01), [sd * 0.14, 0.1, fz + 0.04])
  }

  // Roof: a searchlight on a post (driver's side), a small radar dome, the whip aerial.
  const ry = roofY(-0.1)
  h.bar(k, 'black', [0.2, roofY(0.12), 0.12], [0.2, roofY(0.12) + 0.04, 0.12], 0.008)
  k.add('chrome', new CylinderGeometry(0.03, 0.026, 0.05, 14), [0.2, roofY(0.12) + 0.06, 0.13], [Math.PI / 2, 0, 0])
  k.add('lamp', disc(0.026, 14), [0.2, roofY(0.12) + 0.06, 0.156])
  k.add('dark', new CylinderGeometry(0.06, 0.07, 0.012, 18), [0, ry + 0.006, -0.12])
  k.add('cream', new SphereGeometry(0.06, 16, 10, 0, Math.PI * 2, 0, Math.PI / 2), [0, ry + 0.012, -0.12])
  k.add('black', new TorusGeometry(0.06, 0.003, 4, 18), [0, ry + 0.014, -0.12], [Math.PI / 2, 0, 0])
  tube(k, 'black', [[-0.24, roofY(-0.44), -0.44], [-0.245, roofY(-0.44) + 0.12, -0.46], [-0.25, roofY(-0.44) + 0.26, -0.5]], 0.003, 8, 4)
  k.add('chrome', new SphereGeometry(0.006, 6, 4), [-0.25, roofY(-0.44) + 0.262, -0.5])
  // Roof rails.
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * (sideX(-0.2) - 0.03), roofY(0.12) + 0.012, 0.12], [sd * (sideX(-0.2) - 0.03), roofY(-0.5) + 0.012, -0.5], 0.005)

  // Back: the spare wheel on the tail in a chrome ring, slim tail lamps, a heavy bumper.
  const sy = 0.22
  k.add('black', new CylinderGeometry(0.09, 0.09, 0.05, 22), [0, sy, tz - 0.03], [Math.PI / 2, 0, 0])
  k.add('chrome', new TorusGeometry(0.09, 0.008, 6, 24), [0, sy, tz - 0.056])
  k.add('paint', disc(0.05, 18), [0, sy, tz - 0.057], [0, Math.PI, 0])
  k.add('stripe', new CylinderGeometry(0.014, 0.014, 0.004, 5), [0, sy, tz - 0.06], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) {
    k.add('black', rbox(0.05, 0.12, 0.008, 0.008), [sd * 0.25, 0.22, tz - 0.001])
    k.add('tail', rbox(0.04, 0.11, 0.006, 0.006), [sd * 0.25, 0.22, tz - 0.004])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.62, 0.04, 0.04, 0.012), [0, 0.1, tz - 0.03])
    for (const sd of SIDES) k.add('chrome', rbox(0.03, 0.07, 0.04, 0.01), [sd * 0.14, 0.11, tz - 0.04])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [sd * 0.2, 0.075, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.011, 14), [sd * 0.2, 0.075, tz - 0.0355], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
  void beam
}
