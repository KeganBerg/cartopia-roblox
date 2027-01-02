import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, decal, flankX, pipe, rbox, sheet, tube, type V3 } from './kit'
import { chassis, cog, hoop, ring } from './apex'

// Valmere Clockwork (Roblox only, 1 in 8.8B): a long-nosed coupe run by a watch. The hood is cut away
// over the movement (a gear train, a balance wheel on its bridge, ruby jewels), the roof is the dial,
// the grille is an escape wheel, and a winding key stands up out of the tail. Our own drawing.

export const CLOCKWORK = { len: 1.56, wid: 0.86, wheel: 0.152 }

export function clockworkGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = CLOCKWORK.wheel, wz = CLOCKWORK.len * 0.33, fz = 0.78, tz = -0.79
  const { S, body, roofY, glass } = chassis(k, h, {
    r, wz, lip: 'brass',
    body: [
      ring(fz, 0.17, 0.1, 0.2, 0.235, 0.1, 0.25, true),
      ring(0.73, 0.25, 0.085, 0.235, 0.265, 0.14, 0.278, true),
      ring(0.62, 0.385, 0.074, 0.262, 0.294, 0.18, 0.292, true),
      ring(0.5, 0.42, 0.07, 0.272, 0.306, 0.2, 0.3, true),
      ring(0.34, 0.4, 0.07, 0.25, 0.28, 0.21, 0.303, true),
      ring(0.14, 0.365, 0.07, 0.24, 0.27, 0.22, 0.305, true),
      ring(-0.06, 0.362, 0.07, 0.246, 0.276, 0.24, 0.3, true),
      ring(-0.26, 0.392, 0.07, 0.268, 0.302, 0.25, 0.3, true),
      ring(-0.44, 0.436, 0.07, 0.29, 0.326, 0.25, 0.304, true),
      ring(-0.58, 0.424, 0.078, 0.286, 0.318, 0.22, 0.296, true),
      ring(-0.7, 0.345, 0.095, 0.25, 0.276, 0.17, 0.264, true),
      ring(tz, 0.21, 0.125, 0.2, 0.216, 0.1, 0.214, true),
    ],
    glass: [
      glassRing(0.09, 0.23, 0.276, 0.19, 0.29, true),
      glassRing(-0.01, 0.276, 0.282, 0.214, 0.372, true),
      glassRing(-0.11, 0.288, 0.286, 0.22, 0.416, true),
      glassRing(-0.24, 0.284, 0.29, 0.214, 0.424, true),
      glassRing(-0.36, 0.256, 0.294, 0.188, 0.396, true),
      glassRing(-0.48, 0.206, 0.296, 0.14, 0.344, true),
      glassRing(-0.56, 0.15, 0.294, 0.09, 0.306, true),
    ],
    roof: [-0.02, -0.54], pillar: [0.07, -0.04], belt: [0.06, -0.53], mirror: [0.0, 0.3, 0.29], seat: [-0.22, 0.03],
  })
  void glass

  if (!fit.hood) {
    // The movement: a dark plate let into the hood inside a steel bezel, then wheels at three heights.
    k.add('black', decal(S, [[-0.118, 0.67], [0.118, 0.67], [0.178, 0.13], [-0.178, 0.13]], 0.003, 14))
    for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.116, S.y(0.116, 0.67) + 0.004, 0.668], [sd * 0.14, S.y(0.14, 0.45) + 0.005, 0.45], [sd * 0.162, S.y(0.162, 0.28) + 0.005, 0.28], [sd * 0.178, S.y(0.178, 0.13) + 0.004, 0.132]], 0.0075, 14, 6)
    for (const [z, x] of [[0.67, 0.118], [0.13, 0.18]]) tube(k, 'chrome', [-1, -0.5, 0, 0.5, 1].map((q) => [q * x, S.y(q * x, z) + 0.004, z] as V3), 0.0075, 10, 6)
    const flat = (part: 'brass' | 'chrome', x: number, z: number, lift: number, R: number, n: number, arms: number, turn = 0) => {
      const y = S.y(0, z) + lift
      k.add(part, cog(R, n, 0.007, arms), [x, y, z], [-Math.PI / 2, 0, turn])
      k.add(part === 'brass' ? 'chrome' : 'brass', new CylinderGeometry(R * 0.2, R * 0.24, 0.012, 14), [x, y + 0.005, z])
      // (Each on a ruby.)
      k.add('tail', new SphereGeometry(Math.max(0.006, R * 0.13), 10, 6), [x, y + 0.0115, z], [0, 0, 0], [1, 0.6, 1])
    }
    flat('brass', -0.052, 0.235, 0.012, 0.098, 32, 5)
    flat('chrome', 0.082, 0.3, 0.023, 0.062, 22, 4, 0.3)
    flat('brass', 0.052, 0.4, 0.034, 0.068, 24, 5, 0.1)
    flat('chrome', -0.07, 0.382, 0.014, 0.05, 18, 3, 0.5)
    flat('brass', 0.07, 0.53, 0.014, 0.046, 16, 4)
    flat('chrome', 0.106, 0.2, 0.012, 0.04, 14, 3)
    // The balance: a smooth rim with weights and a blued hairspring, under its own bridge.
    const by = S.y(0, 0.535) + 0.022
    k.add('brass', hoop(0.066, 0.0055, 32), [-0.03, by, 0.535], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 3; i++) k.add('brass', box(0.13, 0.005, 0.008), [-0.03, by, 0.535], [0, (i * Math.PI) / 3, 0])
    for (let i = 0; i < 8; i++) k.add('chrome', new CylinderGeometry(0.0052, 0.0052, 0.016, 8), [-0.03 + Math.cos(i * 0.785) * 0.066, by, 0.535 + Math.sin(i * 0.785) * 0.066])
    tube(k, 'display', Array.from({ length: 34 }, (_, i) => { const a = i * 0.55, q = 0.008 + i * 0.00115; return [-0.03 + Math.cos(a) * q, by + 0.009, 0.535 + Math.sin(a) * q] as V3 }), 0.0019, 46, 3)
    k.add('chrome', rbox(0.024, 0.009, 0.1, 0.004), [-0.03, by + 0.02, 0.58])
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.012, 16), [-0.03, by + 0.019, 0.535])
    k.add('tail', new SphereGeometry(0.0095, 12, 8), [-0.03, by + 0.026, 0.535], [0, 0, 0], [1, 0.7, 1])
    for (const z of [0.61]) k.add('brass', new CylinderGeometry(0.0055, 0.0055, 0.012, 6), [-0.03, by + 0.025, z])
    // Bridges: brushed steel arms screwed down over the train.
    for (const [x0, z0, x1, z1] of [[-0.14, 0.3, -0.05, 0.235], [0.125, 0.45, 0.052, 0.4]]) {
      const y = S.y(0, z0) + 0.032, l = Math.hypot(x1 - x0, z1 - z0)
      k.add('chrome', rbox(0.024, 0.007, l + 0.03, 0.003), [(x0 + x1) / 2, y + 0.012, (z0 + z1) / 2], [0, Math.atan2(x1 - x0, z1 - z0), 0])
      k.add('chrome', new CylinderGeometry(0.012, 0.014, 0.034, 10), [x0, y - 0.006, z0])
      k.add('brass', new CylinderGeometry(0.007, 0.007, 0.006, 6), [x0, y + 0.018, z0])
    }
    for (const [x, z] of [[-0.095, 0.64], [0.095, 0.64], [-0.15, 0.155], [0.15, 0.155]]) { k.add('brass', new CylinderGeometry(0.01, 0.01, 0.007, 14), [x, S.y(x, z) + 0.006, z]); k.add('black', box(0.016, 0.002, 0.003), [x, S.y(x, z) + 0.01, z], [0, 0.6, 0]) }
  }

  // The dial on the roof: a white enamel face in a stepped bezel, batons, a small seconds dial, blued hands.
  {
    const z = -0.215, y = roofY(z) - 0.002, tip = -0.012
    const on = (part: Parameters<Kit['add']>[0], g: Parameters<Kit['add']>[1], x: number, dz: number, up: number, turn = 0) => k.add(part, g, [x, y + up - dz * tip, z + dz], [0, turn, 0])
    k.add('chrome', new CylinderGeometry(0.136, 0.148, 0.018, 44), [0, y + 0.006, z])
    k.add('brass', hoop(0.13, 0.006, 44), [0, y + 0.016, z], [Math.PI / 2, 0, 0])
    k.add('salt', new CylinderGeometry(0.126, 0.126, 0.004, 44), [0, y + 0.015, z])
    for (let i = 0; i < 12; i++) {
      const a = (i * Math.PI) / 6, big = i % 3 === 0
      on(big ? 'black' : 'brass', box(big ? 0.011 : 0.006, 0.004, big ? 0.03 : 0.02), Math.sin(a) * 0.104, Math.cos(a) * 0.104, 0.019, a)
    }
    for (let i = 0; i < 60; i += 1) if (i % 5) on('black', box(0.0022, 0.002, 0.006), Math.sin(i * 0.10472) * 0.118, Math.cos(i * 0.10472) * 0.118, 0.018, i * 0.10472)
    k.add('chrome', hoop(0.03, 0.003, 24, 5), [0, y + 0.018, z - 0.055], [Math.PI / 2, 0, 0])
    on('tail', box(0.003, 0.003, 0.026), 0.006, -0.046, 0.021, 0.6)
    const hand = (a: number, l: number, w: number, up: number) => k.add('black', poly([[-w * 0.5, -0.018], [w * 0.5, -0.018], [w, l * 0.55], [0, l], [-w, l * 0.55]]), [0, y + up, z], [-Math.PI / 2, 0, a])
    // (Laid flat, its top toward the nose: ten past ten.)
    for (const [a, l, w, up] of [[Math.PI + 1.02, 0.068, 0.0075, 0.0225], [Math.PI - 1.05, 0.1, 0.0055, 0.0245]] as const) hand(a, l, w, up)
    k.add('brass', new CylinderGeometry(0.01, 0.01, 0.006, 16), [0, y + 0.025, z])
  }

  // The nose: an escape wheel for a grille in a steel ring, a pallet fork over it, lamps like pocket watches.
  const gy = 0.172
  k.add('black', disc(0.088, 32), [0, gy, fz + 0.003])
  k.add('chrome', new TorusGeometry(0.09, 0.0105, 8, 36), [0, gy, fz + 0.006])
  k.add('brass', cog(0.078, 18, 0.01, 6, 0.3, 0.2), [0, gy, fz + 0.01])
  k.add('chrome', new CylinderGeometry(0.02, 0.022, 0.014, 18), [0, gy, fz + 0.016], [Math.PI / 2, 0, 0])
  k.add('tail', new SphereGeometry(0.013, 14, 8), [0, gy, fz + 0.023], [0, 0, 0], [1, 1, 0.6])
  for (const sd of SIDES) {
    // (A white glass behind a brass cross, like a trench watch's guard.)
    k.add('chrome', new CylinderGeometry(0.05, 0.036, 0.1, 26), [sd * 0.272, 0.226, 0.692], [Math.PI / 2, 0, 0])
    k.add('lamp', new SphereGeometry(0.043, 20, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.272, 0.226, 0.746], [Math.PI / 2, 0, 0], [1, 0.34, 1])
    k.add('brass', new TorusGeometry(0.0475, 0.0062, 8, 30), [sd * 0.272, 0.226, 0.748])
    for (const q of [0, Math.PI / 2]) tube(k, 'brass', [-1, -0.5, 0, 0.5, 1].map((t) => [sd * 0.272 + Math.cos(q + 0.785) * t * 0.045, 0.226 + Math.sin(q + 0.785) * t * 0.045, 0.749 + 0.0155 * (1 - t * t)] as V3), 0.0024, 8, 5)
    // Vents by the grille, like the slots of a winding stem.
    for (let i = 0; i < 4; i++) k.add('black', rbox(0.05 - i * 0.004, 0.008, 0.012, 0.003), [sd * 0.2, 0.125 + i * 0.019, 0.735 - i * 0.002], [0, sd * 0.55, 0])
    k.add('amber', rbox(0.03, 0.012, 0.01, 0.004), [sd * 0.345, 0.155, 0.655], [0, sd * 0.9, 0])
    if (!fit.kit) {
      // Bumper blades and a running board of brushed steel with brass treads.
      tube(k, 'chrome', [[sd * 0.1, 0.1, 0.795], [sd * 0.2, 0.1, 0.765], [sd * 0.32, 0.105, 0.69]], 0.013, 12, 8)
      k.add('chrome', rbox(0.055, 0.02, 0.62, 0.008), [sd * 0.395, 0.082, 0.01])
      for (let i = 0; i < 9; i++) k.add('brass', box(0.036, 0.004, 0.012), [sd * 0.4, 0.094, 0.25 - i * 0.06])
    }
    // The gear train goes on down the flank: two wheels half sunk in the door and a rack under them.
    const on = (part: 'brass' | 'chrome', z: number, y: number, R: number, n: number, out: number, turn = 0) => {
      const x = sd * (flankX(body, z, y) + out)
      k.add('black', disc(R * 1.12, 30), [sd * (flankX(body, z, y) + 0.0035), y, z], [0, (sd * Math.PI) / 2, 0])
      k.add(part, cog(R, n, 0.008, 5), [x, y, z], [0, (sd * Math.PI) / 2, turn])
      k.add(part === 'brass' ? 'chrome' : 'brass', new CylinderGeometry(R * 0.2, R * 0.24, 0.012, 14), [x + sd * 0.005, y, z], [0, 0, Math.PI / 2])
      k.add('tail', new SphereGeometry(R * 0.12, 10, 6), [x + sd * 0.012, y, z], [0, 0, 0], [0.6, 1, 1])
    }
    on('brass', 0.235, 0.174, 0.058, 22, 0.011)
    on('chrome', 0.145, 0.15, 0.04, 16, 0.014, 0.2)
    // Shut lines, and the handle: a crown.
    k.add('black', box(0.002, 0.15, 0.004), [sd * (S.side(0.08) + 0.001), 0.17, 0.08])
    k.add('black', box(0.002, 0.16, 0.004), [sd * (S.side(-0.24) + 0.001), 0.18, -0.24])
    k.add('brass', cog(0.015, 14, 0.016, 0, 0.3, 0.12), [sd * (flankX(body, -0.2, 0.235) + 0.008), 0.235, -0.2], [0, (sd * Math.PI) / 2, 0])
    // A brass line from the lamp right along the shoulder to the tail.
    tube(k, 'brass', Array.from({ length: 13 }, (_, i) => { const z = 0.6 - i * 0.108, y = body.near(z).pts[3][1] - 0.008; return [sd * (flankX(body, z, y) + 0.002), y, z] as V3 }), 0.0042, 36, 5)
    // Tail lamps: three jewels in a brass setting.
    for (let i = 0; i < 3; i++) {
      const x = 0.255 + i * 0.034, z = -0.735 + i * 0.024, y = 0.215 + i * 0.006
      k.add('brass', new CylinderGeometry(0.0185, 0.0185, 0.022, 16), [sd * x, y, z], [Math.PI / 2, 0, sd * 0.5])
      k.add('tail', new SphereGeometry(0.0145, 12, 8), [sd * (x + 0.004), y, z - 0.011], [0, 0, 0], [1, 1, 0.55])
    }
    if (!fit.exhaust) for (const q of [0, 1]) pipe(k, sd * (0.13 + q * 0.05), 0.115, -0.77 + q * 0.02, 0.02, 0.07)
  }

  // The mainspring barrel in the tail, and the winding key standing up out of it.
  {
    const z = -0.63, y = S.y(0, z)
    k.add('chrome', new CylinderGeometry(0.088, 0.1, 0.026, 32), [0, y + 0.004, z], [-0.2, 0, 0])
    k.add('brass', cog(0.084, 30, 0.012, 0), [0, y + 0.02, z - 0.003], [-Math.PI / 2 - 0.2, 0, 0])
    k.add('black', disc(0.056, 26), [0, y + 0.0272, z - 0.0045], [-Math.PI / 2 - 0.2, 0, 0])
    k.add('display', sheet(Array.from({ length: 50 }, (_, i) => { const a = i * 0.42, q = 0.018 + i * 0.00072; return [0, 0.0016].map((w) => [Math.cos(a) * (q + w), y + 0.0285 + Math.sin(a) * (q + w) * 0.2, z - 0.0045 + Math.sin(a) * (q + w)] as V3) }), [0, 1, 0]))
    if (!fit.spoiler) {
      // (Leaning back, its two loops across the car.)
      const lean = -0.42, c = Math.cos(lean), s = Math.sin(lean)
      const up = (l: number): V3 => [0, y + 0.02 + l * c, z + l * s]
      const at = (x: number, l: number): V3 => { const p = up(l); return [x, p[1], p[2]] }
      k.add('brass', new CylinderGeometry(0.0135, 0.0165, 0.11, 16), up(0.055), [lean, 0, 0])
      k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.014, 18), up(0.1), [lean, 0, 0])
      k.add('brass', rbox(0.07, 0.05, 0.02, 0.008), up(0.135), [lean, 0, 0])
      for (const sd of SIDES) {
        k.add('brass', new TorusGeometry(0.058, 0.016, 10, 30), at(sd * 0.082, 0.165), [lean, 0, 0], [1, 1, 0.8])
      }
      k.add('tail', new SphereGeometry(0.014, 12, 8), at(0, 0.137), [0, 0, 0], [1, 1, 1.15])
    }
  }
  k.add('black', rbox(0.15, 0.045, 0.008, 0.003), [0, 0.165, tz - 0.003])
  k.add('chrome', plane(0.12, 0.03), [0, 0.165, tz - 0.0075], [0, Math.PI, 0])
  if (!fit.kit) { k.add('black', box(0.5, 0.03, 0.14), [0, 0.1, -0.7]); tube(k, 'chrome', [[-0.3, 0.13, -0.7], [-0.15, 0.125, -0.79], [0, 0.125, -0.81], [0.15, 0.125, -0.79], [0.3, 0.13, -0.7]], 0.012, 18, 8) }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.235, 0.03, 0.6, 0.2, 8, 0.006)
}
