import { SphereGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, pipe, sheet, type V3 } from './kit'
import { bend, chassis, horn, leaf, onSwell, ring, through, vane } from './apex'

// Vorgath Dragon (Roblox only): the whole beast. A horned head for a nose, jaws open on a throat of fire;
// scales down every side; a saw of plates along its back; two wings on their finger bones over the
// haunches, and a tail with a blade at the end. Our own drawing.

export const DRAGON = { len: 1.6, wid: 0.88, wheel: 0.158 }

export function dragonGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = DRAGON.wheel, wz = DRAGON.len * 0.33, fz = 0.78, tz = -0.78
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass', fine: true,
    body: [
      ring(fz, 0.15, 0.14, 0.2, 0.216, 0.08, 0.226, true),
      ring(0.72, 0.25, 0.105, 0.214, 0.238, 0.13, 0.25, true),
      ring(0.62, 0.39, 0.084, 0.254, 0.286, 0.17, 0.268, true),
      ring(0.5, 0.436, 0.076, 0.29, 0.326, 0.2, 0.282, true),
      ring(0.34, 0.412, 0.076, 0.268, 0.3, 0.21, 0.292, true),
      ring(0.13, 0.364, 0.076, 0.248, 0.276, 0.23, 0.298, true),
      ring(-0.07, 0.36, 0.076, 0.254, 0.284, 0.24, 0.3, true),
      ring(-0.26, 0.396, 0.076, 0.28, 0.315, 0.25, 0.306, true),
      ring(-0.44, 0.446, 0.076, 0.31, 0.348, 0.26, 0.314, true),
      ring(-0.58, 0.438, 0.084, 0.306, 0.342, 0.24, 0.31, true),
      ring(-0.69, 0.36, 0.1, 0.27, 0.3, 0.2, 0.288, true),
      ring(tz, 0.26, 0.13, 0.23, 0.25, 0.14, 0.25, true),
    ],
    glass: [
      glassRing(0.26, 0.18, 0.282, 0.14, 0.298, true),
      glassRing(0.14, 0.252, 0.288, 0.19, 0.378, true),
      glassRing(0.02, 0.276, 0.292, 0.202, 0.43, true),
      glassRing(-0.12, 0.278, 0.298, 0.198, 0.44, true),
      glassRing(-0.27, 0.256, 0.304, 0.174, 0.412, true),
      glassRing(-0.41, 0.206, 0.31, 0.128, 0.358, true),
      glassRing(-0.5, 0.15, 0.31, 0.08, 0.322, true),
    ],
    roof: [0.1, -0.46], pillar: [0.24, 0.09], belt: [0.22, -0.47], mirror: [0.13, 0.29, 0.3], seat: [-0.1, 0.14],
  })
  const Y = (x: number, z: number) => S.y(Math.abs(x), z)
  const top = (a: number, b: number, out: number): V3 => [a, Y(a, b) + out, b]
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]

  for (const sd of SIDES) {
    // Scales: on the door, each row half a scale along; larger on the haunch and fender.
    for (let j = 0; j < 6; j++) for (let i = 8; i >= 0; i--) {
      const z = 0.27 - i * 0.058 - (j % 2) * 0.029, y = 0.114 + j * 0.0235
      leaf(k, j === 0 ? 'brass' : (i + j * 2) % 5 === 0 ? 'dark' : 'paint', side(sd), [z, y], Math.PI, 0.062, 0.0165, 0.005 + (i % 2) * 0.001, 0.005, [sd, 0, 0], 0.5)
    }
    for (const zz of [wz, -wz]) { const at = onSwell(sd, zz, r); for (let j = 3; j >= 0; j--) for (let i = 9; i >= 0; i--) leaf(k, j === 3 ? 'brass' : (i + j) % 4 === 0 ? 'dark' : 'paint', at, [0.1 + i * 0.045 + (j % 2) * 0.022, 0.016 + j * 0.031], 0, 0.068, 0.0195, 0.006 + (j % 2) * 0.0012, 0.007, [sd * 0.3, 1, 0], 0.5) }
    if (!fit.hood) for (let j = 0; j < 8; j++) for (let i = 0; i < 3; i++) leaf(k, (i + j) % 3 === 0 ? 'dark' : 'paint', top, [sd * (0.045 + i * 0.058 + (j % 2) * 0.026), 0.29 + j * 0.046], -Math.PI / 2 + sd * 0.12, 0.078, 0.027, 0.006 + (j % 2) * 0.0012, 0.006, [0, 1, 0], 0.5)

    // The head: brow, cheek spikes, a great horn swept back from behind each eye and a smaller one under it.
    if (!fit.hood) {
      horn(k, 'paint', through([[sd * 0.05, Y(0.05, 0.74) + 0.01, 0.755], [sd * 0.085, Y(0.08, 0.66) + 0.03, 0.665], [sd * 0.17, Y(0.17, 0.58) + 0.054, 0.57], [sd * 0.235, Y(0.23, 0.47) + 0.044, 0.465]]), (t) => 0.019 + 0.016 * Math.sin(Math.PI * t), 16, 8)
      horn(k, 'brass', through([[sd * 0.19, Y(0.19, 0.48) + 0.034, 0.5], [sd * 0.25, 0.4, 0.4], [sd * 0.315, 0.455, 0.25], [sd * 0.33, 0.55, 0.13]]), (t) => 0.03 * (1 - t) ** 0.75 + 0.0008, 20, 9)
      for (let i = 1; i < 6; i++) { const t = i * 0.1, go = through([[sd * 0.19, Y(0.19, 0.48) + 0.034, 0.5], [sd * 0.25, 0.4, 0.4], [sd * 0.315, 0.455, 0.25], [sd * 0.33, 0.55, 0.13]]); horn(k, 'dark', (q) => go(t + q * 0.022), () => 0.0315 * (1 - t) ** 0.75, 2, 9) }
      horn(k, 'brass', bend([sd * 0.27, 0.315, 0.52], [sd * 0.36, 0.375, 0.43], [sd * 0.42, 0.385, 0.3]), (t) => 0.02 * (1 - t) + 0.0008, 12, 8)
    }
    for (let i = 0; i < 4; i++) horn(k, 'brass', bend(side(sd)(0.655 - i * 0.022, 0.235 - i * 0.032, -0.006), side(sd)(0.62 - i * 0.02, 0.24 - i * 0.034, 0.035), [sd * (0.43 + 0.018 - i * 0.004), 0.255 - i * 0.04, 0.545 - i * 0.012]), (t) => 0.0125 * (1 - t) + 0.0008, 8, 7)
    // Eyes: burning amber with a slit, under the brow; a blade of white light along each lid for a lamp.
    k.add('black', new SphereGeometry(0.05, 20, 12), [sd * 0.212, 0.258, 0.648], [0.3, sd * 0.5, sd * 0.35], [1.4, 0.72, 0.8])
    k.add('amber', new SphereGeometry(0.036, 20, 12), [sd * 0.221, 0.262, 0.667], [0.3, sd * 0.5, sd * 0.35], [1.35, 0.66, 0.8])
    k.add('black', new SphereGeometry(0.02, 12, 8), [sd * 0.229, 0.265, 0.688], [0.3, sd * 0.5, sd * 0.35], [0.3, 1.1, 0.6])
    vane(k, 'lamp', bend([sd * 0.135, 0.222, 0.735], [sd * 0.24, 0.226, 0.728], [sd * 0.325, 0.262, 0.625]), [0, 1, 0.2], (t) => 0.0085 * Math.sin(Math.PI * (0.12 + 0.8 * t)), 0.006, 10)
    horn(k, 'paint', bend([sd * 0.13, 0.272, 0.715], [sd * 0.22, 0.318, 0.69], [sd * 0.31, 0.318, 0.585]), (t) => 0.0125 + 0.008 * Math.sin(Math.PI * t), 12, 8)
    // Nostrils, whiskers.
    horn(k, 'paint', bend([sd * 0.04, 0.226, 0.752], [sd * 0.07, 0.268, 0.79], [sd * 0.05, 0.234, 0.815]), (t) => 0.019 * Math.sin(Math.PI * (0.25 + 0.6 * t)), 8, 8)
    k.add('black', new SphereGeometry(0.0115, 10, 6), [sd * 0.062, 0.243, 0.812], [0, sd * 0.4, 0], [1, 0.8, 0.6])
    horn(k, 'brass', through([[sd * 0.1, 0.21, 0.79], [sd * 0.2, 0.2, 0.85], [sd * 0.34, 0.235, 0.82], [sd * 0.44, 0.3, 0.72], [sd * 0.47, 0.33, 0.6]]), (t) => 0.0068 * (1 - 0.85 * t), 22, 6)
    // Jaws: lips, teeth.
    horn(k, 'paint', through([[0, 0.2, 0.822], [sd * 0.1, 0.196, 0.808], [sd * 0.2, 0.2, 0.755], [sd * 0.3, 0.216, 0.68]]), (t) => 0.018 - 0.005 * t, 14, 8)
    horn(k, 'dark', through([[0, 0.098, 0.825], [sd * 0.12, 0.096, 0.805], [sd * 0.25, 0.1, 0.735], [sd * 0.38, 0.12, 0.6]]), (t) => 0.019 - 0.004 * t, 14, 8)
    for (let i = 0; i < 7; i++) {
      const t = i / 6, x = 0.02 + 0.25 * t, z = 0.823 - 0.13 * t ** 1.8, l = i === 1 ? 0.064 : 0.032 * (1 - 0.35 * t)
      horn(k, 'salt', bend([sd * x, 0.19, z], [sd * x, 0.17, z + 0.014], [sd * x, 0.188 - l, z + 0.002]), (q) => 0.0095 * (1 - q) + 0.0006, 6, 7)
      if (!fit.kit) horn(k, 'salt', bend([sd * (x + 0.018), 0.106, z - 0.004], [sd * (x + 0.018), 0.124, z + 0.012], [sd * (x + 0.018), 0.108 + l * 0.72, z]), (q) => 0.0088 * (1 - q) + 0.0006, 6, 7)
    }
    // Claws round the sills.
    if (!fit.kit) for (const z of [0.25, -0.29]) for (let i = 0; i < 3; i++) horn(k, 'brass', bend([sd * 0.36, 0.088, z - i * 0.028 * Math.sign(z)], [sd * 0.45, 0.112, z - i * 0.028 * Math.sign(z)], [sd * 0.455, 0.062, z + (0.02 - i * 0.028) * Math.sign(z)]), (t) => 0.0125 * (1 - t) + 0.0008, 8, 7)

    // The wing: an arm up from the shoulder, four fingers fanned back, skin stretched between them.
    if (!fit.spoiler) {
      const root: V3 = [sd * 0.33, 0.335, -0.33], wrist: V3 = [sd * 0.415, 0.66, -0.4]
      const tips: V3[] = [[sd * 0.495, 0.86, -0.72], [sd * 0.485, 0.72, -0.93], [sd * 0.44, 0.55, -1.0], [sd * 0.38, 0.42, -0.93]]
      const mids: V3[] = [[sd * 0.485, 0.84, -0.5], [sd * 0.485, 0.76, -0.66], [sd * 0.455, 0.63, -0.74], [sd * 0.415, 0.5, -0.7]]
      const fingers = tips.map((t, i) => bend(wrist, mids[i], t))
      const last = bend([root[0], root[1] + 0.005, root[2] - 0.05], [sd * 0.36, 0.36, -0.55], [sd * 0.33, 0.33, -0.72])
      horn(k, 'paint', bend(root, [sd * 0.36, 0.55, -0.27], wrist), (t) => 0.026 - 0.008 * t, 12, 9)
      horn(k, 'brass', bend(wrist, [wrist[0] + sd * 0.01, wrist[1] + 0.05, wrist[2] + 0.03], [wrist[0] + sd * 0.05, wrist[1] + 0.09, wrist[2] + 0.07]), (t) => 0.014 * (1 - t) + 0.0008, 7, 7)
      for (const f of fingers) horn(k, 'paint', f, (t) => 0.0135 * (1 - 0.75 * t), 14, 7)
      // (The skin hangs in a scallop from tip to tip; drawn on both faces.)
      const arm2 = bend(root, [sd * 0.36, 0.55, -0.27], wrist)
      const edges: ((t: number) => V3)[] = [...fingers, (t) => { const a = arm2(1 - t * 0.9), b = last(t); return [0, 1, 2].map((i) => a[i] + (b[i] - a[i]) * t) as V3 }]
      for (let i = 0; i < edges.length - 1; i++) {
        const part: Part = i % 2 ? 'ember' : 'orange'
        const rows = Array.from({ length: 9 }, (_, a) => { const t = a / 8; return Array.from({ length: 6 }, (_, c) => { const q = c / 5, pull = 1 - 0.2 * Math.sin(Math.PI * q) * t, A = edges[i](t * pull), B = edges[i + 1](t * pull); return [0, 1, 2].map((j) => A[j] + (B[j] - A[j]) * q) as V3 }) })
        for (const e of [1, -1]) k.add(part, sheet(rows.map((row) => row.map(([x, y, z]) => [x + e * sd * 0.0025, y + e * 0.0015, z] as V3)), [e * sd, 0.25 * e, 0.05]))
      }
    }
    // Behind: two embers for lamps in a scaled lid.
    k.add('black', new SphereGeometry(0.048, 18, 10), [sd * 0.2, 0.212, tz + 0.012], [0, 0, sd * 0.3], [1.5, 0.66, 0.6])
    k.add('tail', new SphereGeometry(0.036, 18, 10), [sd * 0.2, 0.212, tz - 0.004], [0, 0, sd * 0.3], [1.55, 0.56, 0.6])
    horn(k, 'paint', bend([sd * 0.11, 0.225, tz - 0.012], [sd * 0.2, 0.272, tz - 0.03], [sd * 0.3, 0.262, tz + 0.05]), (t) => 0.014 * (1 - 0.4 * t), 10, 8)
    if (!fit.exhaust) { pipe(k, sd * 0.14, 0.12, tz - 0.01, 0.025, 0.07); for (let i = 0; i < 5; i++) { const a = 0.3 + i * 0.64; horn(k, 'brass', bend([sd * 0.14 + Math.cos(a) * 0.03, 0.12 + Math.sin(a) * 0.03, tz - 0.0], [sd * 0.14 + Math.cos(a) * 0.045, 0.12 + Math.sin(a) * 0.045, tz - 0.03], [sd * 0.14 + Math.cos(a) * 0.033, 0.12 + Math.sin(a) * 0.033, tz - 0.06]), (t) => 0.0085 * (1 - t) + 0.0008, 6, 6) } }
    band(k, S, 'stripe', sd * 0.2, 0.02, 0.42, 0.3, 5, 0.004)
  }
  // The throat: dark, with a fire in it.
  k.add('black', sheet([-1, -0.5, 0, 0.5, 1].map((q) => [[q * 0.26, 0.102, 0.79 - 0.09 * q * q], [q * 0.26, 0.2, 0.79 - 0.09 * q * q]] as V3[]), [0, 0, 1]))
  for (let i = 0; i < 5; i++) { const x = (i - 2) * 0.042; vane(k, i % 2 ? 'amber' : 'ember', bend([x, 0.108, 0.796 - Math.abs(x) * 0.15], [x * 1.1, 0.135, 0.806 - Math.abs(x) * 0.15], [x * 0.8, 0.172 - Math.abs(i - 2) * 0.012, 0.797 - Math.abs(x) * 0.15]), [1, 0, 0], (t) => 0.017 * Math.sin(Math.PI * (0.25 + 0.72 * t)), 0.004, 7) }

  // Plates down its back, nose to tail; then the tail itself.
  const plate = (p: V3, s: number, back = 0.5) => vane(k, 'brass', bend(p, [p[0], p[1] + s * 0.55, p[2] + s * 0.1], [p[0], p[1] + s, p[2] - s * back]), [0, 0, 1], (t) => s * 0.33 * (1 - t) ** 0.7 + 0.0008, 0.007, 7)
  if (!fit.hood) for (let i = 0; i < 6; i++) { const z = 0.69 - i * 0.068; plate([0, Y(0, z) - 0.002, z], 0.03 + 0.006 * i) }
  for (let i = 0; i < 9; i++) { const z = 0.06 - i * 0.062; plate([0, roofY(z) - 0.004, z], 0.062 + 0.03 * Math.sin((i / 8) * Math.PI)) }
  if (!fit.spoiler) {
    const go = through([[0, 0.3, -0.54], [0, 0.305, -0.7], [0, 0.29, -0.86], [0.02, 0.32, -1.0], [0.05, 0.4, -1.09], [0.06, 0.48, -1.1]])
    horn(k, 'paint', go, (t) => 0.05 * (1 - t) ** 0.8 + 0.008, 24, 10)
    for (let i = 1; i < 9; i++) { const t = i / 10, p = go(t); plate([p[0], p[1] + 0.05 * (1 - t) ** 0.8, p[2]], 0.052 * (1 - 0.55 * t)) }
    for (const e of [-1, 1]) vane(k, 'brass', bend([0.06, 0.465, -1.1], [0.06 + e * 0.075, 0.5, -1.1], [0.06, 0.605, -1.105]), [e * 0.9, 0.3, 0], (t) => 0.02 * Math.sin(Math.PI * (0.1 + 0.85 * t)), 0.008, 9)
  }
  k.add('black', poly([[0.14, 0.14], [-0.14, 0.14], [-0.13, 0.2], [0.13, 0.2]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  k.add('chrome', plane(0.12, 0.03), [0, 0.165, tz - 0.004], [0, Math.PI, 0])
  if (!fit.kit) k.add('black', box(0.5, 0.014, 0.16), [0, 0.1, tz + 0.07], [0.16, 0, 0])
}
