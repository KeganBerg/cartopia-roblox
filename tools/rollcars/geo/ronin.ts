import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, rbox, sheet, tube, type V3 } from './kit'
import { bend, chassis, horn, onSwell, ring, vane } from './apex'

// Kuroda Ronin (Roblox only): a car in full armour. Lacquered plates laced with cord step down over its
// fenders and doors, its grille is a war mask with a gilt crescent over it, a sword is its sill on either
// side, and two more hold up its wing. Our own drawing.

export const RONIN = { len: 1.56, wid: 0.88, wheel: 0.154 }

export function roninGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = RONIN.wheel, wz = RONIN.len * 0.33, fz = 0.78, tz = -0.78
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass', fine: true,
    body: [
      ring(fz, 0.3, 0.1, 0.19, 0.208, 0.17, 0.212),
      ring(0.72, 0.378, 0.084, 0.222, 0.244, 0.19, 0.234),
      ring(0.6, 0.42, 0.074, 0.262, 0.29, 0.2, 0.254),
      ring(0.48, 0.432, 0.07, 0.274, 0.304, 0.21, 0.266),
      ring(0.32, 0.408, 0.07, 0.256, 0.284, 0.22, 0.276),
      ring(0.1, 0.382, 0.07, 0.25, 0.278, 0.23, 0.284),
      ring(-0.1, 0.382, 0.07, 0.256, 0.286, 0.24, 0.288),
      ring(-0.28, 0.404, 0.07, 0.276, 0.308, 0.25, 0.296),
      ring(-0.46, 0.44, 0.07, 0.298, 0.332, 0.26, 0.306),
      ring(-0.6, 0.436, 0.078, 0.302, 0.334, 0.26, 0.31),
      ring(-0.7, 0.41, 0.095, 0.296, 0.322, 0.25, 0.304),
      ring(tz, 0.37, 0.12, 0.276, 0.296, 0.24, 0.29),
    ],
    glass: [
      glassRing(0.27, 0.19, 0.268, 0.15, 0.284, true),
      glassRing(0.15, 0.264, 0.274, 0.204, 0.364, true),
      glassRing(0.03, 0.286, 0.28, 0.212, 0.412, true),
      glassRing(-0.12, 0.288, 0.286, 0.208, 0.42, true),
      glassRing(-0.28, 0.266, 0.292, 0.186, 0.398, true),
      glassRing(-0.44, 0.226, 0.3, 0.15, 0.356, true),
      glassRing(-0.56, 0.18, 0.304, 0.11, 0.318, true),
    ],
    roof: [0.1, -0.52], pillar: [0.25, 0.1], belt: [0.23, -0.53], mirror: [0.14, 0.3, 0.29], seat: [-0.09, 0.16],
  })

  // A plate of armour on the car's skin, its lower edge lifted and bound in brass, laced with cord.
  const plateOn = (at: (a: number, b: number, out: number) => V3, a0: number, a1: number, b0: number, b1: number, out: number, dir: V3, part: Part, laces: number) => {
    const grid = Array.from({ length: 7 }, (_, i) => [0, 0.3, 0.7, 1].map((q) => at(a0 + ((a1 - a0) * i) / 6, b0 + (b1 - b0) * q, out * (0.35 + 0.75 * q))))
    k.add(part, sheet(grid, dir))
    k.add('black', sheet(Array.from({ length: 7 }, (_, i) => [0, 1].map((q) => at(a0 + ((a1 - a0) * i) / 6, b1, out * 1.1 * (1 - q)))), dir))
    tube(k, 'brass', Array.from({ length: 7 }, (_, i) => at(a0 + ((a1 - a0) * i) / 6, b1, out * 1.1)), 0.0034, 12, 5)
    for (let i = 0; i < laces; i++) {
      const a = a0 + ((a1 - a0) * (i + 0.5)) / laces
      for (const e of [-1, 1]) tube(k, 'ember', [at(a + e * 0.005, b0 + (b1 - b0) * 0.1, out * 0.6 + 0.002), at(a - e * 0.005, b0 + (b1 - b0) * 0.62, out * 0.95 + 0.002)], 0.003, 2, 4)
    }
  }
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]
  for (const sd of SIDES) {
    // The doors: four rows, each lapping the one under it.
    for (let j = 3; j >= 0; j--) plateOn(side(sd), 0.285, -0.265, 0.25 - j * 0.037, 0.206 - j * 0.037, 0.02, [sd, 0, 0], j % 2 ? 'black' : 'paint', 9)
    // Shoulder guards round over the wheels, plate under plate, stepping outward.
    for (const zz of [wz, -wz]) { const at = onSwell(sd, zz, r); for (let j = 0; j < 4; j++) plateOn(at, 0.11, 0.53, -0.004 + j * 0.031, 0.034 + j * 0.031, 0.013, [sd * 0.3, 1, 0], j % 2 ? 'paint' : 'black', 9) }

    // A sword in its scabbard along the sill: lacquer, cord, guard, wrapped hilt.
    if (!fit.kit) {
      const x = 0.418, y = 0.082, curve = (z: number) => y + 0.02 * ((z + 0.05) / 0.35) ** 2
      tube(k, 'black', Array.from({ length: 8 }, (_, i) => { const z = 0.16 - i * 0.075; return [sd * x, curve(z), z] as V3 }), 0.0145, 20, 8)
      for (const z of [0.1, -0.02, -0.3]) k.add('brass', new CylinderGeometry(0.0165, 0.0165, 0.014, 14), [sd * x, curve(z), z], [Math.PI / 2, 0, 0])
      k.add('brass', new CylinderGeometry(0.034, 0.034, 0.008, 20), [sd * x, curve(0.172), 0.172], [Math.PI / 2, 0, 0])
      tube(k, 'salt', [[sd * x, curve(0.18), 0.18], [sd * x, curve(0.24), 0.24], [sd * x, curve(0.3), 0.3]], 0.012, 6, 8)
      for (let i = 0; i < 6; i++) for (const e of [-1, 1]) tube(k, 'black', [[sd * (x + 0.013), curve(0.19) - e * 0.009, 0.186 + i * 0.019], [sd * (x + 0.0135), curve(0.2) + e * 0.009, 0.202 + i * 0.019]], 0.0028, 2, 4)
      k.add('brass', new SphereGeometry(0.0145, 12, 8), [sd * x, curve(0.305), 0.306], [0, 0, 0], [1, 1, 0.7])
      // (The knot that ties it on.)
      tube(k, 'ember', [[sd * (x + 0.012), curve(0.06) + 0.012, 0.06], [sd * (x + 0.02), curve(0.05) - 0.004, 0.05], [sd * (x + 0.018), 0.066, 0.02], [sd * (x + 0.016), 0.07, -0.06]], 0.004, 12, 5)
    }

    // Eyes: slits of white light under a scowling brow.
    const brow: V3[] = [[sd * 0.1, 0.2, 0.775], [sd * 0.2, 0.226, 0.772], [sd * 0.3, 0.252, 0.735], [sd * 0.37, 0.276, 0.66]]
    k.add('black', sheet([[sd * 0.115, 0.172, 0.792], [sd * 0.2, 0.184, 0.785], [sd * 0.29, 0.198, 0.755], [sd * 0.37, 0.215, 0.69]].map((p, i) => [p as V3, [p[0], p[1] + 0.02 + i * 0.01, p[2] - 0.012] as V3]), [0, 0.2, 1]))
    vane(k, 'lamp', bend([sd * 0.14, 0.183, 0.795], [sd * 0.25, 0.196, 0.782], [sd * 0.355, 0.228, 0.706]), [0, 1, -0.1], (t) => 0.0045 + 0.007 * Math.sin(Math.PI * t), 0.004, 8)
    tube(k, 'brass', brow, 0.0085, 16, 7)
    // The mask's cheeks, and its moustache.
    for (let i = 0; i < 4; i++) tube(k, 'chrome', [[sd * (0.05 + i * 0.012), 0.162 - i * 0.011, 0.8], [sd * (0.15 + i * 0.012), 0.155 - i * 0.014, 0.794], [sd * (0.25 + i * 0.01), 0.166 - i * 0.02, 0.762], [sd * (0.335 + i * 0.004), 0.18 - i * 0.027, 0.706]], 0.0046, 14, 6)
    for (let i = 0; i < 5; i++) horn(k, 'salt', bend([sd * (0.018 + i * 0.022), i % 2 ? 0.14 : 0.096, 0.803], [sd * (0.018 + i * 0.022), 0.118, 0.818], [sd * (0.018 + i * 0.022), i % 2 ? 0.112 : 0.124, 0.806]), (t) => 0.008 * (1 - t) + 0.0006, 5, 6)
    k.add('amber', rbox(0.05, 0.012, 0.012, 0.004), [sd * 0.345, 0.12, 0.722], [0, sd * 0.7, 0])

    // Tail: four red bars behind a lattice, like a paper screen.
    k.add('black', rbox(0.19, 0.06, 0.012, 0.004), [sd * 0.235, 0.235, tz - 0.004])
    for (let i = 0; i < 4; i++) k.add('tail', rbox(0.037, 0.044, 0.01, 0.003), [sd * (0.166 + i * 0.046), 0.235, tz - 0.0095])
    k.add('brass', box(0.19, 0.0045, 0.004), [sd * 0.235, 0.235, tz - 0.0155])
    if (!fit.exhaust) for (const q of [0, 1]) {
      // (Bamboo pipes.)
      const x = sd * (0.12 + q * 0.062)
      k.add('brass', new CylinderGeometry(0.0245, 0.0245, 0.09, 14, 1, true), [x, 0.118, tz - 0.01], [Math.PI / 2, 0, 0])
      k.add('black', new CylinderGeometry(0.0215, 0.0215, 0.07, 14), [x, 0.118, tz - 0.016], [Math.PI / 2, 0, 0])
      for (const z of [0.02, -0.035]) k.add('brass', new TorusGeometry(0.0248, 0.0034, 6, 18), [x, 0.118, tz + z])
    }
  }
  // The mouth, and the nose over it.
  k.add('black', sheet([-1, -0.5, 0, 0.5, 1].map((q) => [[q * 0.25, 0.088, 0.784 - 0.03 * q * q], [q * 0.3, 0.172, 0.782 - 0.045 * q * q]] as V3[]), [0, 0, 1]))
  k.add('black', poly([[-0.03, 0.15], [0.03, 0.15], [0.018, 0.2], [-0.018, 0.2]]), [0, 0, 0.806])
  horn(k, 'chrome', bend([0, 0.212, 0.776], [0, 0.18, 0.82], [0, 0.155, 0.812]), (t) => 0.012 + 0.012 * t, 8, 8)

  // The helmet's crest on the nose: a gilt crescent with a disc between its horns.
  {
    const y = 0.232, z = 0.752
    for (const sd of SIDES) vane(k, 'brass', bend([0, y, z], [sd * 0.17, y + 0.015, z + 0.02], [sd * 0.19, y + 0.2, z - 0.05]), [0, 0.85, -0.2], (t) => 0.028 * (1 - t) ** 0.6 + 0.0015, 0.0075, 14)
    k.add('brass', new CylinderGeometry(0.037, 0.037, 0.014, 26), [0, y + 0.05, z - 0.004], [Math.PI / 2 - 0.15, 0, 0])
    k.add('ember', new CylinderGeometry(0.028, 0.028, 0.018, 26), [0, y + 0.05, z - 0.004], [Math.PI / 2 - 0.15, 0, 0])
  }
  // Ribs of the helmet back over the hood and roof, studs down each.
  if (!fit.hood) for (const q of [-2, -1, 0, 1, 2]) {
    const x = (z: number) => q * (0.03 + 0.045 * (0.72 - z))
    tube(k, 'brass', [0.7, 0.6, 0.5, 0.4, 0.3].map((z) => [x(z), S.y(Math.abs(x(z)), z) + 0.004, z] as V3), 0.0036, 14, 5)
    for (let i = 0; i < 6; i++) { const z = 0.68 - i * 0.07, xx = x(z) + 0.5 * (0.03 + 0.045 * (0.72 - z)); if (q < 2) k.add('brass', new SphereGeometry(0.0058, 8, 6), [xx, S.y(Math.abs(xx), z) + 0.002, z]) }
  }
  for (const q of [-1, 0, 1]) tube(k, 'brass', [0.08, -0.05, -0.2, -0.35, -0.5].map((z) => [q * (0.09 + 0.04 * z), roofY(z) + 0.005 - Math.abs(q) * 0.003, z] as V3), 0.0036, 14, 5)
  // The neck guard: four curved lames stepping down the tail.
  for (let j = 0; j < 4; j++) {
    const z = -0.5 - j * 0.062, w = 0.2 + j * 0.022
    k.add(j % 2 ? 'paint' : 'black', sheet([0, 1].map((q) => [-1, -0.6, -0.2, 0.2, 0.6, 1].map((u) => [u * w, Math.max(S.y(Math.abs(u * w), z - q * 0.066), roofY(z - q * 0.066) - 0.01 - 0.03 * u * u) + 0.012 + 0.012 * q, z - q * 0.072] as V3)), [0, 1, 0]))
    tube(k, 'brass', [-1, -0.6, -0.2, 0.2, 0.6, 1].map((u) => [u * w, Math.max(S.y(Math.abs(u * w), z - 0.066), roofY(z - 0.066) - 0.01 - 0.03 * u * u) + 0.024, z - 0.072] as V3), 0.0036, 12, 5)
  }
  // The wing: two drawn swords, point up and out, a lacquered blade laid across their guards.
  if (!fit.spoiler) {
    for (const sd of SIDES) {
      const a: V3 = [sd * 0.24, 0.31, -0.6], b: V3 = [sd * 0.3, 0.43, -0.74]
      tube(k, 'black', [a, b], 0.0115, 4, 8)
      for (let i = 0; i < 5; i++) k.add('ember', new TorusGeometry(0.0118, 0.0025, 5, 12), a.map((q, j) => q + (b[j] - q) * (0.15 + i * 0.17)) as V3, [0.8, sd * 0.3, 0])
      k.add('brass', new CylinderGeometry(0.03, 0.03, 0.008, 20), b, [-0.86, 0, -sd * 0.35])
      vane(k, 'chrome', bend(b, [sd * 0.345, 0.57, -0.86], [sd * 0.44, 0.69, -0.9]), [0, 0.5, 0.86], (t) => 0.015 * (1 - 0.35 * t) * (t > 0.93 ? (1 - t) / 0.07 + 0.05 : 1), 0.0042, 16)
    }
    vane(k, 'paint', (t) => [(t - 0.5) * 0.74, 0.452 + 0.02 * (2 * t - 1) ** 2, -0.765], [0, 0.18, 1], (t) => 0.06 * Math.min(1, 0.55 + 6 * Math.min(t, 1 - t)), 0.009, 14)
    tube(k, 'brass', Array.from({ length: 9 }, (_, i) => { const t = i / 8; return [(t - 0.5) * 0.73, 0.444 + 0.02 * (2 * t - 1) ** 2, -0.765 - 0.06] as V3 }), 0.004, 16, 5)
  }
  k.add('black', rbox(0.17, 0.05, 0.008, 0.003), [0, 0.195, tz - 0.003])
  k.add('chrome', plane(0.12, 0.03), [0, 0.195, tz - 0.0075], [0, Math.PI, 0])
  if (!fit.kit) { k.add('black', box(0.62, 0.014, 0.17), [0, 0.098, tz + 0.07], [0.16, 0, 0]); for (const x of [-0.26, -0.09, 0.09, 0.26]) k.add('brass', rbox(0.009, 0.045, 0.12, 0.003), [x, 0.09, tz + 0.03]) }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.16, 0.025, 0.62, 0.32, 6, 0.006)
}
