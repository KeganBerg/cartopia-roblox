import { ConeGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, rbox, sheet, tube, type V3 } from './kit'
import { bend, chassis, leaf, ring, vane, type P2 } from './apex'

// Ignara Phoenix (Roblox only, 1 in 47T): a firebird settling to the road. A hooked beak for a nose
// under burning eyes, every fender laid with feathers, two folded wings standing off the haunches and a
// fan of long tail plumes going from crimson to fire, each with an eye at its tip. Our own drawing.

export const PHOENIX = { len: 1.56, wid: 0.88, wheel: 0.152 }
const FIRE = 'ember' as Part

export function phoenixGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PHOENIX.wheel, wz = PHOENIX.len * 0.33, fz = 0.82, tz = -0.76
  const { S, body, glass, roofY } = chassis(k, h, {
    r, wz, lip: 'brass',
    body: [
      ring(fz, 0.1, 0.13, 0.17, 0.182, 0.05, 0.19, true),
      ring(0.76, 0.22, 0.095, 0.178, 0.196, 0.09, 0.216, true),
      ring(0.66, 0.38, 0.078, 0.232, 0.262, 0.16, 0.24, true),
      ring(0.52, 0.432, 0.07, 0.284, 0.32, 0.2, 0.254, true),
      ring(0.36, 0.41, 0.07, 0.268, 0.3, 0.22, 0.266, true),
      ring(0.16, 0.362, 0.07, 0.24, 0.266, 0.24, 0.274, true),
      ring(-0.04, 0.35, 0.07, 0.242, 0.27, 0.25, 0.28, true),
      ring(-0.22, 0.385, 0.07, 0.272, 0.304, 0.26, 0.288, true),
      ring(-0.4, 0.44, 0.07, 0.304, 0.34, 0.27, 0.3, true),
      ring(-0.54, 0.446, 0.076, 0.31, 0.346, 0.26, 0.302, true),
      ring(-0.67, 0.4, 0.092, 0.296, 0.326, 0.23, 0.296, true),
      ring(tz, 0.31, 0.125, 0.268, 0.29, 0.18, 0.28, true),
    ],
    glass: [
      glassRing(0.34, 0.16, 0.256, 0.12, 0.27, true),
      glassRing(0.2, 0.246, 0.264, 0.186, 0.35, true),
      glassRing(0.07, 0.274, 0.272, 0.194, 0.4, true),
      glassRing(-0.07, 0.276, 0.28, 0.186, 0.414, true),
      glassRing(-0.22, 0.25, 0.288, 0.16, 0.392, true),
      glassRing(-0.36, 0.2, 0.294, 0.12, 0.346, true),
      glassRing(-0.47, 0.14, 0.296, 0.07, 0.308, true),
    ],
    roof: [0.06, -0.45], pillar: [0.32, 0.04], belt: [0.3, -0.45], mirror: [0.19, 0.28, 0.272], seat: [-0.09, 0.19],
  })
  void glass
  const top = (a: number, b: number, out: number): V3 => [a, S.y(a, b) + out, b]
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]

  for (const sd of SIDES) {
    // Feathers over the front fender and the haunch, in rows from the back forward so each lies on the next.
    const row = (z: number, x0: number, x1: number, n: number, len: number, part: Part, out: number, skew = 0) => {
      for (let i = 0; i < n; i++) {
        const x = x0 + ((x1 - x0) * i) / Math.max(1, n - 1)
        // (Angles run from straight back: -z.)
        leaf(k, part, top, [sd * x, z + skew * (x - x0)], -Math.PI / 2 + sd * (x - 0.3) * 0.5, len, 0.031, out, 0.005, [0, 1, 0])
      }
    }
    if (!fit.hood) {
      for (let j = 0; j < 7; j++) row(0.325 + j * 0.05, 0.27 - j * 0.004, 0.375, 3, 0.125, j === 0 ? 'brass' : j % 2 ? 'dark' : 'paint', 0.006 + (j % 2) * 0.0022, -0.1)
    }
    for (let j = 0; j < 6; j++) row(-0.66 + j * 0.055, 0.285, 0.385, 3, 0.13, j === 0 ? 'brass' : j % 2 ? 'dark' : 'paint', 0.006 + (j % 2) * 0.0022, -0.1)

    // A wing folded along the flank: three ranks, the long flight feathers lowest and last.
    const at = side(sd)
    const rank = (n: number, z0: number, dz: number, y: number, dy: number, len: number, wid: number, parts: Part[], out: number, ang: number) => {
      for (let i = n - 1; i >= 0; i--) leaf(k, parts[i % parts.length], at, [z0 - i * dz, y + dy * i], Math.PI + ang - i * 0.012, len, wid, out + (i % 2) * 0.0016, 0.008, [sd, 0, 0])
    }
    rank(6, 0.27, 0.05, 0.128, 0.0045, 0.27, 0.0185, [FIRE, 'amber'], 0.004, 0.02)
    rank(7, 0.285, 0.056, 0.17, 0.006, 0.19, 0.02, ['brass'], 0.0095, 0.03)
    rank(7, 0.3, 0.058, 0.204, 0.0068, 0.13, 0.019, ['paint'], 0.0165, 0.02)
    // The wing's leading edge, in brass from the wheel arch over the door.
    tube(k, 'brass', [[sd * (flankX(body, 0.3, 0.14) + 0.008), 0.14, 0.298], [sd * (flankX(body, 0.27, 0.2) + 0.014), 0.2, 0.29], [sd * (flankX(body, 0.18, 0.226) + 0.012), 0.228, 0.2], [sd * (flankX(body, 0, 0.234) + 0.01), 0.236, 0], [sd * (flankX(body, -0.16, 0.25) + 0.008), 0.256, -0.16]], 0.0062, 26, 6)
    k.add('brass', new SphereGeometry(0.013, 12, 8), [sd * (flankX(body, 0.27, 0.2) + 0.014), 0.2, 0.29])

    // Eyes: long slanted lamps in a brass lid that runs back into a plume over the fender.
    const eye: P2[] = [[-0.062, -0.032], [0.0, -0.022], [0.06, 0.026], [0.064, 0.046], [0.0, 0.016], [-0.052, -0.008]]
    const m = (p: P2[]) => (sd > 0 ? p : p.map(([x, y]) => [-x, y] as P2).reverse())
    S.top('black', poly(m(eye.map(([x, y]) => [x * 1.2, y * 1.25] as P2))), sd * 0.235, 0.68, 0.004, sd * 0.55)
    S.top('lamp', poly(m(eye)), sd * 0.235, 0.68, 0.0065, sd * 0.55)
    S.top('amber', poly(m(eye.map(([x, y]) => [x * 0.62 + 0.012, y * 0.3 + 0.0015] as P2))), sd * 0.235, 0.68, 0.0095, sd * 0.55)
    for (let i = 0; i < 3; i++) {
      const a: V3 = [sd * (0.27 + i * 0.022), S.y(0.27 + i * 0.022, 0.64) + 0.004, 0.645 - i * 0.02]
      vane(k, i === 1 ? FIRE : 'brass', bend(a, [a[0] + sd * 0.035, a[1] + 0.05, a[2] - 0.07], [a[0] + sd * (0.045 + i * 0.006), a[1] + 0.06 + i * 0.008, a[2] - 0.17 - i * 0.02]), [sd * 0.4, 0.9, 0.2], (t) => 0.014 * Math.sin(Math.PI * Math.min(1, 0.15 + 0.85 * t)), 0.004)
    }

    // A wing half raised off each haunch: seven blades, brass at the root, fire at the tips.
    if (!fit.spoiler) {
      const root: V3 = [sd * 0.355, 0.33, -0.36]
      for (let i = 0; i < 7; i++) {
        const t = i / 6, from: V3 = [root[0] - sd * 0.004 * i, root[1] - 0.006 * i, root[2] - 0.05 * i]
        const len = 0.42 - 0.15 * t
        const tip: V3 = [from[0] + sd * (0.075 + 0.03 * t), from[1] + len * (0.74 - 0.3 * t), from[2] - len * (0.62 + 0.24 * t)]
        const mid: V3 = [from[0] + sd * 0.085, from[1] + len * 0.5, from[2] - len * 0.06]
        const go = bend(from, mid, tip)
        vane(k, 'paint', go, [0, 0.55, 0.85], (q) => 0.034 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.16 + 0.84 * q)), 0.6), 0.006, 10)
        vane(k, i % 2 ? 'amber' : FIRE, (q) => go(0.66 + 0.345 * q), [0, 0.55, 0.85], (q) => 0.0355 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.22 + 0.33 * 0 + 0.78 * q)), 0.7) * (0.96 - 0.1 * q), 0.0075, 7)
        vane(k, 'brass', (q) => go(q * 0.8), [0, 0.55, 0.85], () => 0.0042, 0.0095, 8)
      }
      // (Covert feathers over their roots.)
      for (let i = 0; i < 6; i++) {
        const a: V3 = [sd * 0.364, 0.325 - i * 0.004, -0.34 - i * 0.055]
        vane(k, 'brass', bend(a, [a[0] + sd * 0.045, a[1] + 0.065, a[2] - 0.01], [a[0] + sd * 0.05, a[1] + 0.105 - i * 0.006, a[2] - 0.095]), [0, 0.5, 0.86], (q) => 0.03 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.2 + 0.8 * q)), 0.6), 0.006, 6)
      }
    }
  }

  // The beak: a hooked brass ridge down the nose, its point over the mouth; nostrils; a throat of fire.
  const ridge = [0.5, 0.58, 0.66, 0.74, 0.79, 0.815]
  k.add('brass', sheet(ridge.map((z, i) => [-1, -0.45, 0, 0.45, 1].map((q) => { const w = [0.006, 0.03, 0.052, 0.06, 0.05, 0.04][i]; return [q * w, S.y(Math.abs(q * w), z) + (Math.abs(q) === 1 ? -0.002 : 0.006 + 0.012 * (1 - q * q)), z] as V3 })), [0, 1, 0]))
  vane(k, 'brass', bend([0, 0.196, 0.79], [0, 0.205, 0.875], [0, 0.125, 0.862]), [1, 0, 0], (t) => 0.052 * (1 - t) ** 0.7 + 0.001, 0.02, 9)
  for (const sd of SIDES) {
    k.add('black', poly([[-0.016, -0.004], [0.014, -0.006], [0.016, 0.004], [-0.008, 0.006]]), [sd * 0.038, S.y(0.038, 0.75) + 0.014, 0.752], [-1.2, 0, sd * 1.1])
    const mouth: P2[] = [[0.02, 0.1], [0.1, 0.098], [0.235, 0.112], [0.21, 0.15], [0.09, 0.14], [0.02, 0.138]]
    const g = sheet([0, 1, 2, 3].map((i) => { const t = i / 3; const x = 0.04 + t * 0.24; return [[sd * x, 0.1 + t * 0.008, 0.815 - t * t * 0.13], [sd * x, 0.142 + t * 0.02, 0.822 - t * t * 0.13]] as V3[] }), [0, 0, 1])
    k.add('black', g)
    void mouth
    tube(k, FIRE, [[sd * 0.05, 0.121, 0.825], [sd * 0.13, 0.126, 0.804], [sd * 0.21, 0.133, 0.752], [sd * 0.27, 0.142, 0.708]], 0.0062, 14, 6)
    if (!fit.kit) {
      vane(k, 'brass', bend([sd * 0.05, 0.086, 0.83], [sd * 0.2, 0.084, 0.82], [sd * 0.4, 0.1, 0.64]), [0, 0.15, 1], (t) => 0.028 * (1 - 0.6 * t), 0.006, 8)
      k.add('black', rbox(0.04, 0.026, 0.6, 0.008), [sd * 0.372, 0.08, 0])
      tube(k, FIRE, [[sd * 0.394, 0.082, 0.28], [sd * 0.394, 0.082, -0.28]], 0.0038, 4, 5)
    }
  }
  // A crest over the roof: five short plumes laid back.
  for (let i = 0; i < 5; i++) {
    const z = 0.02 - i * 0.075, y = roofY(z)
    vane(k, i % 2 ? FIRE : 'brass', bend([0, y - 0.004, z], [0, y + 0.05, z - 0.02], [0, y + 0.058 - i * 0.004, z - 0.12]), [0, 0.9, 0.4], (t) => 0.015 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.2 + 0.8 * t)), 0.7), 0.0045, 7)
  }
  // Feathers along the hood's middle, a V of them either side of the beak.
  if (!fit.hood) for (let j = 0; j < 5; j++) for (const sd of SIDES) leaf(k, j % 2 ? 'dark' : 'brass', top, [sd * (0.045 + j * 0.006), 0.6 - j * 0.055], -Math.PI / 2 + sd * 0.42, 0.13, 0.021, 0.005 + (j % 2) * 0.002, 0.006, [0, 1, 0])

  // The engine: a nest of fire under glass ribs.
  {
    const z = -0.56
    k.add('black', sheet([-0.66, -0.6, -0.52, -0.47].map((q) => [-0.15, -0.07, 0, 0.07, 0.15].map((x) => [x, S.y(x, q) + 0.003, q] as V3)), [0, 1, 0]))
    for (let i = 0; i < 5; i++) k.add(i % 2 ? 'amber' : FIRE, rbox(0.024, 0.01, 0.16, 0.004), [-0.1 + i * 0.05, S.y(0, z) + 0.008, z])
    for (let i = 0; i < 4; i++) k.add('brass', rbox(0.3, 0.008, 0.012, 0.003), [0, S.y(0, z) + 0.017, z + 0.066 - i * 0.044])
  }

  // The tail: nine plumes fanned up and out, the middle longest.
  for (let i = 0; i < 9; i++) {
    const q = (i - 4) / 4, a = Math.abs(q)
    const from: V3 = [q * 0.2, 0.286 - a * 0.01, -0.69]
    const tip: V3 = [q * 0.43, 0.77 - a * a * 0.24, -0.99 + a * 0.06]
    const go = bend(from, [q * 0.25, 0.42, -1.0 + a * 0.05], tip)
    const across: V3 = [1, -q * 0.55, 0]
    const wide = (t: number) => 0.039 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.1 + 0.9 * t)), 0.75)
    vane(k, i % 2 ? 'paint' : FIRE, go, across, (t) => wide(t) * (i % 2 ? 1 : 0.85), 0.006, 12)
    vane(k, 'brass', (t) => go(t * 0.96), across, () => 0.0036, 0.0085, 8)
    // (Its eye: brass, fire and a white-hot heart, on both faces.)
    const e = go(0.76), f = go(0.84), d = [f[0] - e[0], f[1] - e[1], f[2] - e[2]], l = Math.hypot(...(d as V3))
    const tilt = Math.atan2(-d[2] / l, d[1] / l)
    for (const [part, R, th] of [['brass', 0.0265, 0.0105], [i % 2 ? FIRE : 'paint', 0.0205, 0.0125], ['amber', 0.0135, 0.0145], ['lamp', 0.007, 0.0165]] as [Part, number, number][]) k.add(part, new CylinderGeometry(R, R, th, 18), e, [Math.PI / 2 - tilt, 0, 0], [1, 1, 1.25])
  }

  // The back: a black face with two wings of red light meeting under the fan.
  k.add('black', poly([[0.29, 0.145], [-0.29, 0.145], [-0.305, 0.262], [-0.17, 0.276], [0.17, 0.276], [0.305, 0.262]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  for (const sd of SIDES) for (let i = 0; i < 4; i++) {
    const a: V3 = [sd * 0.05, 0.196 + i * 0.011, tz - 0.006]
    vane(k, i === 3 ? FIRE : 'tail', bend(a, [sd * 0.15, 0.19 + i * 0.016, tz - 0.01], [sd * (0.285 - i * 0.014), 0.205 + i * 0.022, tz - 0.004]), [0, 1, 0], (t) => 0.0052 * (1 - 0.7 * t), 0.003, 7)
  }
  k.add('chrome', plane(0.12, 0.03), [0, 0.166, tz - 0.004], [0, Math.PI, 0])
  if (!fit.exhaust) for (const sd of SIDES) for (let i = 0; i < 2; i++) {
    const x = sd * (0.17 + i * 0.062), g = new CylinderGeometry(0.024, 0.021, 0.07, 18, 1, true).rotateX(Math.PI / 2)
    k.add('brass', g, [x, 0.118, tz - 0.01])
    k.add('black', new CylinderGeometry(0.022, 0.019, 0.07, 18, 1, true).scale(-1, 1, 1).rotateX(Math.PI / 2), [x, 0.118, tz - 0.01])
    k.add(FIRE, disc(0.02, 16), [x, 0.118, tz - 0.018], [0, Math.PI, 0])
    k.add('amber', disc(0.011, 12), [x, 0.118, tz - 0.02], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.6, 0.012, 0.18), [0, 0.096, tz + 0.07], [0.18, 0, 0])
    for (const x of [-0.24, -0.08, 0.08, 0.24]) k.add('black', rbox(0.01, 0.045, 0.12, 0.003), [x, 0.09, tz + 0.03])
  }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.14, 0.03, 0.68, 0.4, 6, 0.016)
  void ConeGeometry
}
