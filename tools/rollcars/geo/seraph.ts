import { CylinderGeometry, OctahedronGeometry, SphereGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, rbox, sheet, tube, type V3 } from './kit'
import { bend, chassis, hoop, leaf, ring, vane, type P2 } from './apex'

// Empyrean Seraph (Roblox only, 1 in 1 Qi: the rarest thing in the game): a white car with six wings.
// Two cover its tail, two its flanks and two lift off its haunches; a halo hangs over it with its rays
// out, an eye of light opens in its nose, and gold runs down every edge. Our own drawing.

export const SERAPH = { len: 1.6, wid: 0.88, wheel: 0.154 }

export function seraphGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SERAPH.wheel, wz = SERAPH.len * 0.33, fz = 0.84, tz = -0.79
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass', roofPart: 'black',
    body: [
      ring(fz, 0.12, 0.096, 0.126, 0.138, 0.06, 0.148),
      ring(0.77, 0.27, 0.08, 0.154, 0.176, 0.11, 0.182),
      ring(0.66, 0.4, 0.072, 0.226, 0.258, 0.17, 0.212),
      ring(0.53, 0.436, 0.068, 0.284, 0.32, 0.21, 0.234),
      ring(0.38, 0.418, 0.068, 0.27, 0.304, 0.23, 0.25),
      ring(0.18, 0.37, 0.068, 0.24, 0.268, 0.25, 0.262),
      ring(-0.02, 0.356, 0.068, 0.242, 0.27, 0.26, 0.27),
      ring(-0.2, 0.384, 0.068, 0.27, 0.302, 0.26, 0.28),
      ring(-0.38, 0.436, 0.068, 0.302, 0.338, 0.26, 0.294),
      ring(-0.53, 0.446, 0.072, 0.312, 0.348, 0.25, 0.3),
      ring(-0.67, 0.42, 0.086, 0.306, 0.336, 0.24, 0.296),
      ring(tz, 0.36, 0.12, 0.288, 0.31, 0.22, 0.284),
    ],
    glass: [
      glassRing(0.4, 0.15, 0.244, 0.11, 0.254, true),
      glassRing(0.25, 0.25, 0.256, 0.18, 0.338, true),
      glassRing(0.1, 0.276, 0.264, 0.188, 0.392, true),
      glassRing(-0.05, 0.278, 0.272, 0.18, 0.404, true),
      glassRing(-0.2, 0.25, 0.28, 0.15, 0.378, true),
      glassRing(-0.34, 0.19, 0.29, 0.1, 0.33, true),
      glassRing(-0.44, 0.12, 0.294, 0.05, 0.302, true),
    ],
    roof: [0.08, -0.42], pillar: [0.38, 0.06], belt: [0.36, -0.42], mirror: [0.22, 0.28, 0.262], seat: [-0.08, 0.2],
  })
  const top = (a: number, b: number, out: number): V3 => [a, S.y(a, b) + out, b]
  const gold = (pts: V3[], t = 0.0042, n = 28) => tube(k, 'brass', pts, t, n, 6)

  // One wing: n flight feathers fanned from a root, white with a gold quill and a tip of light, and
  // two ranks of shorter coverts over them.
  const wing = (sd: number, o: { root: V3; n: number; dz: number; len: [number, number]; rise: [number, number]; out: [number, number]; side: V3; wide: number }) => {
    const mix = (q: [number, number], t: number) => q[0] + (q[1] - q[0]) * t
    for (const [rank, share, wid, lift] of [[0, 1, 1, 0], [1, 0.58, 0.95, 0.012], [2, 0.32, 0.9, 0.022]]) for (let i = 0; i < o.n; i++) {
      const t = i / (o.n - 1), a = mix(o.rise, t), len = mix(o.len, t) * share
      const from: V3 = [sd * (o.root[0] + lift), o.root[1] - 0.004 * i, o.root[2] - o.dz * i]
      const w = mix(o.out, t)
      const tip: V3 = [from[0] + sd * w * share, from[1] + Math.sin(a) * len, from[2] - Math.cos(a) * len]
      // (Each bows up and out before it sweeps back.)
      const mid: V3 = [from[0] + sd * w * 0.85 * share, from[1] + Math.sin(a + 0.5) * len * 0.56, from[2] - Math.cos(a + 0.5) * len * 0.42]
      const go = bend(from, mid, tip)
      const shape = (q: number) => o.wide * wid * Math.pow(Math.sin(Math.PI * Math.min(1, 0.17 + 0.83 * q)), 0.55)
      vane(k, 'paint', go, o.side, shape, 0.0055, rank ? 6 : 10)
      if (!rank) {
        vane(k, 'brass', (q) => go(0.8 + 0.205 * q), o.side, (q) => shape(0.8 + 0.2 * q) * 1.07 + 0.0008, 0.0068, 5)
        vane(k, 'brass', (q) => go(q * 0.9), o.side, () => 0.0034, 0.0085, 8)
      }
    }
    // (The arm they grow from, in gold.)
    gold([[sd * (o.root[0] + 0.004), o.root[1] - 0.012, o.root[2] + 0.05], [sd * (o.root[0] + 0.03), o.root[1] + 0.012, o.root[2] + 0.02], [sd * (o.root[0] + 0.03), o.root[1] + 0.008, o.root[2] - o.dz * o.n * 0.5], [sd * (o.root[0] + 0.012), o.root[1] - 0.008, o.root[2] - o.dz * o.n]], 0.011, 18)
  }
  for (const sd of SIDES) {
    if (!fit.spoiler) {
      // The raised pair, and the pair that covers the tail.
      wing(sd, { root: [0.325, 0.335, -0.36], n: 8, dz: 0.036, len: [0.6, 0.36], rise: [1.06, 0.5], out: [0.13, 0.17], side: [0, 0.6, 0.8], wide: 0.036 })
      wing(sd, { root: [0.215, 0.305, -0.56], n: 5, dz: 0.03, len: [0.36, 0.26], rise: [0.62, 0.2], out: [0.04, 0.02], side: [0, 0.75, 0.66], wide: 0.027 })
    }
    // The pair folded down the flanks.
    const at = (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]
    const rank = (n: number, z0: number, dz: number, y: number, dy: number, len: number, wid: number, part: Part, out: number) => {
      for (let i = n - 1; i >= 0; i--) leaf(k, part, at, [z0 - i * dz, y + dy * i], Math.PI - i * 0.01, len, wid, out + (i % 2) * 0.0018, 0.008, [sd, 0, 0])
    }
    rank(6, 0.27, 0.052, 0.124, 0.004, 0.27, 0.0165, 'brass', 0.0035)
    rank(6, 0.278, 0.052, 0.14, 0.005, 0.25, 0.0175, 'paint', 0.0085)
    rank(7, 0.285, 0.056, 0.176, 0.006, 0.17, 0.0185, 'paint', 0.0145)
    rank(7, 0.3, 0.058, 0.207, 0.0066, 0.105, 0.0165, 'paint', 0.0205)
    gold([at(0.305, 0.13, 0.01), at(0.29, 0.196, 0.018), at(0.2, 0.226, 0.016), at(0, 0.234, 0.013), at(-0.17, 0.256, 0.01)], 0.0068)
    k.add('lamp', new OctahedronGeometry(0.013, 0), at(0.29, 0.196, 0.026), [0, 0, 0], [0.7, 1.4, 1])

    // Gold down the fender's crest from the lamp to the tail, and round the hood.
    gold(Array.from({ length: 9 }, (_, i) => top(sd * 0.386, 0.6 - i * 0.034, 0.003)), 0.0036)
    gold([top(sd * 0.05, 0.79, 0.003), top(sd * 0.1, 0.7, 0.003), top(sd * 0.19, 0.58, 0.003), top(sd * 0.215, 0.46, 0.003), top(sd * 0.17, 0.4, 0.003)], 0.0042)

    // Headlamps: three long feathers of light under a gold brow.
    const beam = (g: number): P2[] => { const p: P2[] = [[-0.075 - g * 1.6, -0.034 - g], [0.0, -0.022 - g], [0.072 + g, 0.03 - g], [0.078 + g, 0.052 + g], [0.0, 0.014 + g], [-0.06, -0.012 + g]]; return sd > 0 ? p : p.map(([x, y]) => [-x, y] as P2).reverse() }
    S.top('brass', poly(beam(0.009)), sd * 0.235, 0.685, 0.004, sd * 0.55)
    S.top('black', poly(beam(0.005)), sd * 0.235, 0.685, 0.007, sd * 0.55)
    S.top('lamp', poly(beam(0)), sd * 0.235, 0.685, 0.0105, sd * 0.55)
    // Cheek intakes, a gold blade in each.
    k.add('black', sheet([0, 1, 2, 3].map((i) => { const t = i / 3, x = 0.12 + t * 0.2; return [[sd * x, 0.094, 0.836 - 0.03 * t - t * t * 0.13], [sd * x, 0.12 + t * 0.03, 0.836 - 0.03 * t - t * t * 0.13]] as V3[] }), [0, 0, 1]))
    gold([[sd * 0.13, 0.107, 0.842], [sd * 0.22, 0.112, 0.79], [sd * 0.31, 0.122, 0.69]], 0.005, 14)
    if (!fit.kit) {
      vane(k, 'brass', bend([sd * 0.02, 0.078, 0.872], [sd * 0.22, 0.076, 0.85], [sd * 0.41, 0.09, 0.66]), [0, 0.1, 1], (t) => 0.026 * (1 - 0.5 * t), 0.005, 9)
      k.add('black', rbox(0.045, 0.026, 0.62, 0.008), [sd * 0.376, 0.078, 0])
      tube(k, 'lamp', [[sd * 0.4, 0.082, 0.3], [sd * 0.4, 0.082, -0.3]], 0.0042, 4, 6)
    }
  }

  // The crest in the nose: a cut stone of light in a gold setting, a fan of gold rays running up the hood.
  {
    const z = 0.7
    const gem = (w: number, l: number): P2[] => [[0, -l], [w, -l * 0.12], [w * 0.62, l * 0.3], [0, l * 0.62], [-w * 0.62, l * 0.3], [-w, -l * 0.12]]
    S.top('brass', poly(gem(0.046, 0.076)), 0, z, 0.004)
    S.top('black', poly(gem(0.038, 0.064)), 0, z, 0.0056)
    S.top('lamp', poly(gem(0.031, 0.053)), 0, z, 0.0072)
    S.top('display', poly(gem(0.014, 0.025)), 0, z, 0.0088)
    if (!fit.hood) for (let i = 0; i < 9; i++) {
      const q = (i - 4) / 4, len = (i % 2 ? 0.16 : 0.25) - Math.abs(q) * 0.07
      leaf(k, 'brass', top, [q * 0.066, z - 0.05 + Math.abs(q) * 0.03], -Math.PI / 2 + q * 0.5, len, i % 2 ? 0.0055 : 0.0082, 0.0035, 0.001, [0, 1, 0])
    }
  }

  // The halo over the tail of the cabin: a ring of light inside a gold one, twenty-four rays, nothing holding it.
  {
    const c: V3 = [0, 0.66, -0.27], lean = -0.24
    const on = (a: number, R: number): V3 => [c[0] + Math.cos(a) * R, c[1] + Math.sin(a) * R * Math.sin(-lean) * -1, c[2] + Math.sin(a) * R * Math.cos(lean)]
    const loop = (part: Part, R: number, t: number) => tube(k, part, Array.from({ length: 41 }, (_, i) => on((i / 40) * Math.PI * 2, R)), t, 60, 8)
    loop('lamp', 0.146, 0.0115)
    loop('brass', 0.17, 0.0058)
    loop('brass', 0.126, 0.0042)
    for (let i = 0; i < 24; i++) {
      const a = (i * Math.PI) / 12, p = on(a, 0.172), q = on(a, i % 2 ? 0.198 : 0.232)
      vane(k, i % 2 ? 'lamp' : 'brass', (t) => [0, 1, 2].map((j) => p[j] + (q[j] - p[j]) * t) as V3, [-Math.sin(a), 0, Math.cos(a)], (t) => 0.0078 * (1 - t) + 0.0006, 0.004, 3)
    }
  }

  // Down the roof and the spine: a gold keel with lights set in it.
  gold([[0, roofY(0.07) + 0.003, 0.07], [0, roofY(-0.1) + 0.003, -0.1], [0, roofY(-0.25) + 0.003, -0.25], [0, roofY(-0.4) + 0.003, -0.4]], 0.006)
  for (let i = 0; i < 5; i++) { const z = 0.04 - i * 0.09; k.add('lamp', new OctahedronGeometry(0.0125, 0), [0, roofY(z) + 0.005, z], [0, 0, 0], [0.8, 0.6, 1.4]) }

  // The engine: a heart of light behind gold ribs.
  {
    const z = -0.58
    k.add('black', sheet([-0.7, -0.62, -0.54, -0.47].map((q) => [-0.135, -0.07, 0, 0.07, 0.135].map((x) => [x, S.y(x, q) + 0.003, q] as V3)), [0, 1, 0]))
    k.add('lamp', new SphereGeometry(0.046, 24, 12), [0, S.y(0, z) + 0.008, z], [0, 0, 0], [1, 0.6, 1.3])
    for (let i = 0; i < 5; i++) gold([-1, -0.5, 0, 0.5, 1].map((q) => [q * 0.125, S.y(0, z) + 0.008 + 0.036 * (1 - q * q), z + 0.088 - i * 0.044] as V3), 0.0054, 14)
  }

  // The tail: a white arc of feathers over two wings of red, a gold keel between.
  k.add('black', poly([[0.33, 0.14], [-0.33, 0.14], [-0.35, 0.272], [0.35, 0.272]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  for (const sd of SIDES) for (let i = 0; i < 5; i++) {
    vane(k, 'tail', bend([sd * (0.055 + i * 0.006), 0.184 + i * 0.011, tz - 0.006], [sd * 0.19, 0.175 + i * 0.016, tz - 0.011], [sd * (0.33 - i * 0.018), 0.196 + i * 0.0185, tz - 0.003]), [0, 1, 0], (t) => 0.0046 * (1 - 0.6 * t), 0.003, 8)
  }
  k.add('brass', hoop(0.03, 0.0052, 26, 6), [0, 0.222, tz - 0.005])
  k.add('lamp', new OctahedronGeometry(0.0165, 0), [0, 0.222, tz - 0.006], [0, 0, 0], [0.7, 1.3, 0.5])
  k.add('chrome', plane(0.12, 0.028), [0, 0.162, tz - 0.004], [0, Math.PI, 0])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('brass', new CylinderGeometry(0.034, 0.028, 0.07, 24, 1, true).rotateX(Math.PI / 2), [sd * 0.2, 0.116, tz - 0.01])
    k.add('black', new CylinderGeometry(0.032, 0.026, 0.07, 24, 1, true).scale(-1, 1, 1).rotateX(Math.PI / 2), [sd * 0.2, 0.116, tz - 0.01])
    k.add('lamp', disc(0.027, 20), [sd * 0.2, 0.116, tz - 0.012], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.66, 0.012, 0.18), [0, 0.094, tz + 0.07], [0.18, 0, 0])
    for (const x of [-0.28, -0.1, 0, 0.1, 0.28]) k.add('brass', rbox(0.008, 0.042, 0.11, 0.003), [x, 0.09, tz + 0.03])
  }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.29, 0.03, 0.62, 0.4, 6, 0.006)
}
