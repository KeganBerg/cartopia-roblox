import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, decal, flankX, rbox, sheet, tube, type V3 } from './kit'
import { bend, chassis, horn, leaf, ring, vane, type P2 } from './apex'

// Anuket Pharaoh (Roblox only): a royal barge on wheels. A striped headcloth falls from the roof over
// the tail, a cobra rears at the nose, a winged scarab holds the sun on the hood, and the doors are
// wings of turquoise and coral. Two obelisks stand at the back. Our own drawing.

export const PHARAOH = { len: 1.6, wid: 0.86, wheel: 0.152 }

export function pharaohGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PHARAOH.wheel, wz = PHARAOH.len * 0.33, fz = 0.82, tz = -0.8
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass', roofPart: 'brass',
    body: [
      ring(fz, 0.13, 0.12, 0.2, 0.226, 0.07, 0.236, true),
      ring(0.77, 0.21, 0.095, 0.222, 0.25, 0.11, 0.262, true),
      ring(0.66, 0.36, 0.078, 0.25, 0.28, 0.16, 0.276, true),
      ring(0.53, 0.426, 0.07, 0.272, 0.305, 0.2, 0.284, true),
      ring(0.37, 0.404, 0.07, 0.256, 0.285, 0.21, 0.29, true),
      ring(0.16, 0.366, 0.07, 0.244, 0.272, 0.23, 0.294, true),
      ring(-0.05, 0.362, 0.07, 0.25, 0.28, 0.24, 0.296, true),
      ring(-0.25, 0.39, 0.07, 0.272, 0.305, 0.25, 0.3, true),
      ring(-0.44, 0.434, 0.07, 0.296, 0.332, 0.26, 0.306, true),
      ring(-0.6, 0.428, 0.078, 0.292, 0.326, 0.24, 0.302, true),
      ring(-0.72, 0.366, 0.095, 0.262, 0.29, 0.2, 0.282, true),
      ring(tz, 0.28, 0.125, 0.23, 0.25, 0.15, 0.252, true),
    ],
    glass: [
      glassRing(0.2, 0.2, 0.276, 0.16, 0.292, true),
      glassRing(0.09, 0.262, 0.284, 0.2, 0.378, true),
      glassRing(-0.03, 0.28, 0.29, 0.21, 0.428, true),
      glassRing(-0.17, 0.28, 0.294, 0.206, 0.438, true),
      glassRing(-0.32, 0.256, 0.298, 0.182, 0.408, true),
      glassRing(-0.46, 0.21, 0.3, 0.138, 0.352, true),
      glassRing(-0.55, 0.16, 0.3, 0.09, 0.314, true),
    ],
    roof: [0.05, -0.5], pillar: [0.18, 0.05], belt: [0.16, -0.52], mirror: [0.08, 0.3, 0.3], seat: [-0.14, 0.1],
  })
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]
  const top = (a: number, b: number, out: number): V3 => [a, S.y(Math.abs(a), b) + out, b]
  const COLORS: Part[] = ['brass', 'mint', 'cobalt', 'ember']

  for (const sd of SIDES) {
    // The wing on the door: three fans of long feathers out of a jewelled shoulder.
    const at = side(sd)
    const fan = (n: number, len: number, out: number, y0: number, spread: number, parts: Part[], wid: number) => {
      for (let i = n - 1; i >= 0; i--) { const t = i / (n - 1); leaf(k, parts[i % parts.length], at, [0.25 - 0.3 * t * (1 - spread), y0 + 0.018 * t], Math.PI + 0.33 - 0.36 * t, len * (1 - 0.16 * t), wid, out + (i % 2) * 0.0015, 0.005, [sd, 0, 0], 0.4) }
    }
    fan(8, 0.3, 0.004, 0.165, 0.1, ['cobalt', 'mint'], 0.0135)
    fan(8, 0.2, 0.0095, 0.18, 0.1, ['ember', 'brass'], 0.0125)
    fan(8, 0.11, 0.015, 0.196, 0.1, ['mint', 'cobalt'], 0.0125)
    tube(k, 'brass', [0.285, 0.2, 0.08, -0.05, -0.18, -0.26].map((z, i) => [sd * (flankX(body, z, 0.226 + i * 0.004) + 0.006), 0.226 + i * 0.004, z] as V3), 0.0075, 22, 7)
    k.add('brass', new CylinderGeometry(0.03, 0.03, 0.016, 22), [sd * (flankX(body, 0.27, 0.2) + 0.008), 0.202, 0.268], [0, 0, Math.PI / 2])
    k.add('ember', new SphereGeometry(0.021, 16, 8), [sd * (flankX(body, 0.27, 0.2) + 0.015), 0.202, 0.268], [0, 0, 0], [0.5, 1, 1])

    // Eyes: the painted eye with its tail and its tear, round a lamp.
    const E = (p: P2[], out: number, part: Part) => S.top(part, poly(sd > 0 ? p : p.map(([x, y]) => [-x, y] as P2).reverse()), sd * 0.262, 0.655, out, sd * 0.62)
    E([[-0.085, -0.014], [-0.03, -0.042], [0.045, -0.034], [0.1, 0.012], [0.05, 0.032], [-0.02, 0.034]], 0.004, 'brass')
    E([[-0.074, -0.012], [-0.028, -0.034], [0.04, -0.027], [0.084, 0.01], [0.044, 0.024], [-0.018, 0.026]], 0.0062, 'black')
    E([[-0.05, -0.008], [-0.02, -0.024], [0.032, -0.018], [0.05, 0.006], [0.026, 0.016], [-0.014, 0.017]], 0.0085, 'lamp')
    tube(k, 'brass', [0, 1, 2, 3, 4].map((i) => top(sd * (0.31 + i * 0.017), 0.62 - i * 0.06, 0.006)), 0.0055, 12, 6)

    // Collar: broad bands of beads round the front fender.
    if (!fit.hood) for (let j = 0; j < 5; j++) {
      const n = 10 + j
      for (let i = 0; i < n; i++) { const a = -0.2 + (1.9 * i) / (n - 1), R = 0.05 + j * 0.019, p = top(sd * (0.33 + Math.sin(a) * R * 0.5), 0.47 - Math.cos(a) * R, 0.002); k.add(COLORS[j % 4], new SphereGeometry(0.0078, 8, 5), p, [0, 0, 0], [1, 0.7, 1]) }
    }
    // An obelisk on each haunch.
    if (!fit.spoiler) {
      const x = sd * 0.315, z = -0.62, y = 0.318
      k.add('brass', rbox(0.1, 0.026, 0.1, 0.005), [x, y, z])
      k.add('paint', new CylinderGeometry(0.026, 0.044, 0.26, 4), [x, y + 0.14, z], [0, Math.PI / 4, 0])
      k.add('brass', new CylinderGeometry(0.0006, 0.0272, 0.05, 4), [x, y + 0.295, z], [0, Math.PI / 4, 0])
      for (const e of [-1, 1]) for (let i = 0; i < 6; i++) {
        // (Signs cut down its faces: eye, water, sun, reed.)
        const yy = y + 0.05 + i * 0.033, d = (0.0445 - (0.018 * (yy - y - 0.01)) / 0.26) * 0.7071 + 0.0012
        const g = i % 3 === 0 ? new CylinderGeometry(0.0062, 0.0062, 0.002, 12).rotateX(Math.PI / 2) : i % 3 === 1 ? box(0.022, 0.0035, 0.002) : box(0.005, 0.018, 0.002)
        k.add('brass', g, [x, yy, z + e * d])
        k.add('brass', i % 3 === 0 ? new CylinderGeometry(0.0062, 0.0062, 0.002, 12).rotateZ(Math.PI / 2) : i % 3 === 1 ? box(0.002, 0.0035, 0.022) : box(0.002, 0.018, 0.005), [x + e * d, yy, z])
      }
    }
    // Tail lamps: lotus flowers.
    for (let i = 0; i < 5; i++) { const a = (i - 2) * 0.5; vane(k, i % 2 ? 'brass' : 'tail', bend([sd * 0.19, 0.175, tz - 0.003], [sd * 0.19 + Math.sin(a) * 0.035, 0.175 + Math.cos(a) * 0.035, tz - 0.022], [sd * 0.19 + Math.sin(a) * 0.066, 0.175 + Math.cos(a) * 0.062, tz - 0.004]), [Math.cos(a), -Math.sin(a), 0], (t) => 0.014 * Math.sin(Math.PI * Math.min(1, 0.15 + 0.85 * t)), 0.005, 7) }
    k.add('brass', new SphereGeometry(0.014, 12, 8), [sd * 0.19, 0.172, tz - 0.01])
    if (!fit.exhaust) { k.add('brass', new CylinderGeometry(0.03, 0.022, 0.08, 16, 1, true), [sd * 0.15, 0.118, tz - 0.005], [-Math.PI / 2, 0, 0]); k.add('black', new CylinderGeometry(0.026, 0.02, 0.06, 16), [sd * 0.15, 0.118, tz - 0.005], [-Math.PI / 2, 0, 0]) }
    if (!fit.kit) {
      // Crook and flail for sills.
      tube(k, 'brass', [[sd * 0.4, 0.084, 0.3], [sd * 0.402, 0.082, 0.1], [sd * 0.402, 0.082, -0.1], [sd * 0.4, 0.084, -0.29]], 0.013, 12, 8)
      for (let i = 0; i < 9; i++) k.add(i % 2 ? 'mint' : 'cobalt', new CylinderGeometry(0.0145, 0.0145, 0.03, 12), [sd * 0.402, 0.083, 0.26 - i * 0.063], [Math.PI / 2, 0, 0])
      vane(k, 'brass', bend([sd * 0.06, 0.1, 0.845], [sd * 0.2, 0.09, 0.82], [sd * 0.38, 0.096, 0.66]), [0, 0.2, 1], (t) => 0.024 * (1 - 0.5 * t), 0.006, 8)
    }
  }

  // The scarab on the hood, wings out, rolling the sun before it.
  if (!fit.hood) {
    for (const sd of SIDES) {
      for (let j = 0; j < 3; j++) for (let i = 7; i >= 0; i--) { const t = i / 7; leaf(k, COLORS[(i + j) % 2 ? 1 + j % 3 : 0], top, [sd * (0.03 + 0.014 * i), 0.425 + 0.006 * i - j * 0.0], sd > 0 ? -0.75 + 0.95 * t : Math.PI + 0.75 - 0.95 * t, (0.14 - j * 0.04) * (0.72 + 0.28 * Math.sin(t * 2.4)), 0.0105, 0.004 + j * 0.0045, 0.004, [0, 1, 0], 0.4) }
      for (let i = 0; i < 3; i++) tube(k, 'brass', [top(sd * 0.03, 0.47 - i * 0.045, 0.012), top(sd * 0.062, 0.49 - i * 0.05, 0.02), top(sd * 0.07, 0.52 - i * 0.06, 0.006)], 0.0036, 8, 5)
    }
    const y = S.y(0, 0.43)
    k.add('cobalt', new SphereGeometry(0.047, 22, 12), [0, y + 0.01, 0.415], [0, 0, 0], [0.86, 0.6, 1.22])
    tube(k, 'brass', [[0, y + 0.041, 0.44], [0, y + 0.04, 0.4], [0, y + 0.022, 0.362]], 0.0025, 8, 5)
    tube(k, 'brass', [-1, -0.5, 0, 0.5, 1].map((q) => [q * 0.038, y + 0.038 - 0.02 * q * q, 0.45] as V3), 0.003, 8, 5)
    k.add('mint', new SphereGeometry(0.026, 16, 10), [0, y + 0.012, 0.478], [0, 0, 0], [1.1, 0.7, 0.8])
    k.add('brass', new TorusGeometry(0.043, 0.006, 8, 30), [0, S.y(0, 0.56) + 0.014, 0.555], [-Math.PI / 2 + 0.08, 0, 0])
    k.add('ember', new SphereGeometry(0.04, 24, 12), [0, S.y(0, 0.56) + 0.008, 0.555], [0, 0, 0], [1, 0.5, 1])
  }
  // The cobra: rearing out of the nose, its hood spread, banded in enamel.
  {
    const go = bend([0, 0.235, 0.765], [0, 0.31, 0.9], [0, 0.4, 0.83])
    horn(k, 'brass', go, (t) => 0.019 - 0.004 * t, 14, 10)
    vane(k, 'brass', (t) => go(0.25 + 0.72 * t), [1, 0, 0], (t) => 0.016 + 0.04 * Math.sin(Math.PI * Math.min(1, t * 1.02)) ** 0.8, 0.007, 12)
    for (let i = 0; i < 5; i++) { const t = 0.4 + i * 0.1, p = go(t), q = go(t + 0.03), a = Math.atan2(q[1] - p[1], q[2] - p[2]); k.add(i % 2 ? 'ember' : 'cobalt', rbox(0.05 - Math.abs(i - 1.5) * 0.007, 0.006, 0.014, 0.002), [0, p[1] + 0.0155 * Math.cos(a) - 0.0, p[2] + 0.0165 * Math.sin(a)], [-a, 0, 0]) }
    k.add('brass', new SphereGeometry(0.024, 16, 10), [0, 0.408, 0.842], [0.35, 0, 0], [0.9, 0.62, 1.35])
    for (const sd of SIDES) k.add('ember', new SphereGeometry(0.0055, 8, 6), [sd * 0.016, 0.416, 0.855])
  }
  // The headcloth: gold and lapis stripes over the roof and down in two lappets by the windows.
  for (let i = 0; i < 9; i++) {
    const z = 0.0 - i * 0.055, w = 0.14 - i * 0.004
    if (i % 2) k.add('cobalt', sheet([0, 1].map((e) => [-1, -0.5, 0, 0.5, 1].map((q) => [q * w, roofY(z - e * 0.05) + 0.006 - 0.004 * q * q, z - e * 0.05] as V3)), [0, 1, 0]))
  }
  for (const q of [-1, 0, 1]) { const z = 0.03; k.add(q ? 'mint' : 'ember', new SphereGeometry(q ? 0.01 : 0.014, 12, 8), [q * 0.07, roofY(z) + 0.002 - 0.01 * Math.abs(q), z], [0, 0, 0], [1, 0.7, 1]) }
  for (let j = 0; j < 6; j++) {
    const z = -0.52 - j * 0.04, w = 0.17 + j * 0.006
    k.add(j % 2 ? 'brass' : 'cobalt', sheet([0, 1].map((e) => [-1, -0.5, 0, 0.5, 1].map((q) => [q * w, S.y(Math.abs(q * w), z - e * 0.036) + 0.006, z - e * 0.036] as V3)), [0, 1, 0]))
  }
  // (Its braid, bound in gold, running off the tail.)
  horn(k, 'brass', bend([0, S.y(0, -0.74) + 0.008, -0.74], [0, 0.29, -0.84], [0, 0.2, tz - 0.035]), (t) => 0.02 - 0.006 * t, 10, 8)

  // The grille: a temple door, columns either side.
  k.add('black', poly([[-0.1, 0.105], [0.1, 0.105], [0.085, 0.19], [-0.085, 0.19]]), [0, 0, fz + 0.002])
  for (const q of [-2, -1, 0, 1, 2]) { k.add('brass', new CylinderGeometry(0.0065, 0.0075, 0.076, 10), [q * 0.037, 0.147, fz + 0.006]); k.add('mint', new CylinderGeometry(0.0115, 0.007, 0.013, 10), [q * 0.037, 0.186, fz + 0.006]) }
  k.add('brass', rbox(0.21, 0.014, 0.022, 0.003), [0, 0.199, fz + 0.004])
  k.add('brass', rbox(0.23, 0.012, 0.022, 0.003), [0, 0.104, fz + 0.004])
  k.add('black', rbox(0.15, 0.042, 0.008, 0.003), [0, 0.12, tz - 0.003])
  k.add('chrome', plane(0.12, 0.03), [0, 0.12, tz - 0.0075], [0, Math.PI, 0])
  if (!fit.kit) k.add('black', box(0.5, 0.014, 0.16), [0, 0.098, tz + 0.07], [0.16, 0, 0])
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.14, 0.022, 0.7, 0.28, 8, 0.006)
  void decal
}
