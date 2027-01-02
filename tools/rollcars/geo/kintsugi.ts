import { BufferGeometry, CylinderGeometry, Float32BufferAttribute, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, decal, flankX, rbox, tube, type V3 } from './kit'
import { bend, chassis, hoop, leaf, ring, vane } from './apex'

// Shirogane Kintsugi (Roblox only): a porcelain car that was broken once and put back together with
// gold. Every crack is a seam of it, running over the body like lightning; blue peonies and waves are painted
// between them; at the tail the last shards are still coming home. Our own drawing.

export const KINTSUGI = { len: 1.58, wid: 0.87, wheel: 0.154 }

export function kintsugiGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = KINTSUGI.wheel, wz = KINTSUGI.len * 0.33, fz = 0.8, tz = -0.78
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass',
    body: [
      ring(fz, 0.16, 0.115, 0.166, 0.18, 0.08, 0.188, true),
      ring(0.74, 0.28, 0.09, 0.184, 0.206, 0.13, 0.214, true),
      ring(0.63, 0.392, 0.074, 0.234, 0.264, 0.17, 0.238, true),
      ring(0.5, 0.428, 0.068, 0.272, 0.306, 0.2, 0.252, true),
      ring(0.33, 0.402, 0.068, 0.248, 0.278, 0.22, 0.266, true),
      ring(0.12, 0.352, 0.068, 0.23, 0.256, 0.24, 0.274, true),
      ring(-0.08, 0.346, 0.068, 0.236, 0.264, 0.25, 0.278, true),
      ring(-0.26, 0.384, 0.068, 0.268, 0.302, 0.26, 0.288, true),
      ring(-0.44, 0.436, 0.068, 0.302, 0.34, 0.26, 0.3, true),
      ring(-0.58, 0.43, 0.076, 0.3, 0.335, 0.24, 0.3, true),
      ring(-0.7, 0.366, 0.094, 0.27, 0.298, 0.2, 0.28, true),
      ring(tz, 0.27, 0.125, 0.232, 0.25, 0.15, 0.246, true),
    ],
    glass: [
      glassRing(0.33, 0.16, 0.254, 0.12, 0.268, true),
      glassRing(0.19, 0.246, 0.262, 0.184, 0.35, true),
      glassRing(0.05, 0.27, 0.27, 0.196, 0.404, true),
      glassRing(-0.1, 0.27, 0.278, 0.19, 0.414, true),
      glassRing(-0.26, 0.248, 0.286, 0.166, 0.388, true),
      glassRing(-0.42, 0.2, 0.294, 0.124, 0.34, true),
      glassRing(-0.54, 0.14, 0.298, 0.07, 0.306, true),
    ],
    roof: [0.1, -0.5], pillar: [0.31, 0.1], belt: [0.29, -0.5], mirror: [0.17, 0.28, 0.27], seat: [-0.08, 0.17],
  })
  const top = (a: number, b: number, out: number): V3 => [a, S.y(Math.abs(a), b) + out, b]
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]
  const rand = (i: number) => { const x = Math.sin(i * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x) }

  // A seam of gold: a jagged way between corners, thick where it began, with offshoots.
  let seed = 1
  const crack = (at: (a: number, b: number, out: number) => V3, pts: [number, number][], r0: number, forks: number) => {
    const way: [number, number][] = []
    for (let i = 0; i < pts.length - 1; i++) for (let j = 0; j < 3; j++) {
      const t = j / 3, [ax, ay] = pts[i], [bx, by] = pts[i + 1], l = Math.hypot(bx - ax, by - ay), off = j ? (rand(seed++) - 0.5) * l * 0.34 : 0
      way.push([ax + (bx - ax) * t - ((by - ay) / l) * off, ay + (by - ay) * t + ((bx - ax) / l) * off])
    }
    way.push(pts[pts.length - 1])
    for (let i = 0; i < way.length - 1; i++) {
      const R = r0 * (1 - 0.55 * (i / way.length))
      const a = at(way[i][0], way[i][1], R * 0.25), b = at(way[i + 1][0], way[i + 1][1], R * 0.25), m = at((way[i][0] + way[i + 1][0]) / 2, (way[i][1] + way[i + 1][1]) / 2, R * 0.25)
      tube(k, 'brass', [a, m, b], R, 3, 6)
      k.add('brass', new SphereGeometry(R * 1.02, 8, 6), b)
      if (forks > 0 && i % 2 === 1 && i < way.length - 2) {
        forks--
        const d = Math.atan2(way[i + 1][1] - way[i][1], way[i + 1][0] - way[i][0]) + (rand(seed++) > 0.5 ? 1 : -1) * (0.7 + 0.5 * rand(seed++)), L = 0.045 + 0.06 * rand(seed++)
        const e: [number, number] = [way[i][0] + Math.cos(d) * L, way[i][1] + Math.sin(d) * L], f: [number, number] = [e[0] + Math.cos(d + 0.6) * L * 0.6, e[1] + Math.sin(d + 0.6) * L * 0.6]
        const A = way[i]
        tube(k, 'brass', [at(...A, R * 0.2), at((A[0] + e[0]) / 2, (A[1] + e[1]) / 2, R * 0.2), at(...e, R * 0.2)], R * 0.62, 3, 5)
        tube(k, 'brass', [at(...e, R * 0.2), at(...f, R * 0.1)], R * 0.42, 2, 5)
      }
    }
  }
  if (!fit.hood) {
    crack(top, [[-0.1, 0.72], [-0.02, 0.6], [-0.11, 0.46], [0.03, 0.34]], 0.0062, 4)
    crack(top, [[-0.02, 0.6], [0.14, 0.53], [0.21, 0.42], [0.35, 0.37]], 0.0054, 3)
    crack(top, [[-0.11, 0.46], [-0.24, 0.5], [-0.34, 0.42]], 0.0048, 2)
    crack(top, [[0.14, 0.53], [0.2, 0.64], [0.3, 0.62]], 0.0044, 1)
  }
  for (const sd of SIDES) {
    crack(side(sd), [[0.28, 0.12], [0.2, 0.2], [0.05, 0.15], [-0.08, 0.215], [-0.25, 0.14]], 0.0058, 5)
    crack(side(sd), [[0.05, 0.15], [0.0, 0.085]], 0.0042, 0)
    crack(side(sd), [[0.2, 0.2], [0.13, 0.235]], 0.004, 0)
    crack(top, [[sd * 0.3, -0.3], [sd * 0.37, -0.42], [sd * 0.28, -0.52], [sd * 0.34, -0.64]], 0.0056, 3)
    crack(side(sd), [[-0.62, 0.27], [-0.68, 0.2], [-0.64, 0.14]], 0.0045, 1)

    // Blue and white: waves along the sill, curling.
    for (let i = 0; i < 6; i++) {
      const z = 0.24 - i * 0.088, n = 15
      tube(k, 'cobalt', Array.from({ length: n }, (_, j) => { const a = (j / (n - 1)) * 4.6, R = 0.023 * (1 - 0.62 * (j / (n - 1))); return side(sd)(z - 0.02 + Math.cos(a) * R, 0.102 + Math.sin(a) * R * 0.85, 0.0012) }), 0.0029, 22, 4)
      tube(k, 'cobalt', [0, 1, 2, 3].map((j) => side(sd)(z + 0.01 - j * 0.026, 0.086 + 0.004 * Math.sin(j), 0.001)), 0.0024, 6, 4)
    }
    // A peony on the haunch, another on the fender: petals in rings, leaves, a gold heart.
    const flower = (x: number, z: number, R: number, lift: number) => {
      const at = (a: number, b: number, out: number) => top(x + a * 0.85, z + b, out + lift)
      for (let j = 0; j < 4; j++) { const a = j * 1.57 + 0.5; leaf(k, 'mint', at, [Math.cos(a) * R * 0.7, Math.sin(a) * R * 0.7], a, R * 0.85, R * 0.24, 0.002, 0.003, [0, 1, 0]) }
      for (const [n, q, part] of [[9, 1, 'cobalt'], [7, 0.74, 'salt'], [6, 0.52, 'cobalt']] as const) for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2 + q * 3; leaf(k, part, at, [Math.cos(a) * R * q * 0.15, Math.sin(a) * R * q * 0.15], a, R * q * 0.9, R * q * 0.34, 0.003 + (1 - q) * 0.012, 0.005, [0, 1, 0], 0.8) }
      k.add('brass', new SphereGeometry(R * 0.17, 12, 8), at(0, 0, 0.012), [0, 0, 0], [1, 0.6, 1])
    }
    flower(sd * 0.33, -0.44, 0.08, 0.014)
    if (!fit.hood) flower(sd * 0.29, 0.5, 0.07, 0.022)

    // Lamps: crescents under a porcelain lid, rimmed in gold.
    vane(k, 'black', bend([sd * 0.13, 0.187, 0.79], [sd * 0.27, 0.206, 0.765], [sd * 0.38, 0.258, 0.62]), [0, 0.8, 0.5], (t) => 0.02 * Math.sin(Math.PI * (0.14 + 0.75 * t)), 0.008, 12)
    vane(k, 'lamp', bend([sd * 0.145, 0.188, 0.795], [sd * 0.27, 0.207, 0.772], [sd * 0.37, 0.254, 0.64]), [0, 0.8, 0.5], (t) => 0.0115 * Math.sin(Math.PI * (0.14 + 0.75 * t)), 0.0115, 12)
    tube(k, 'brass', [[sd * 0.12, 0.196, 0.786], [sd * 0.25, 0.217, 0.752], [sd * 0.35, 0.256, 0.66], [sd * 0.39, 0.276, 0.6]], 0.0045, 16, 6)
    if (!fit.kit) {
      vane(k, 'brass', bend([sd * 0.05, 0.096, 0.82], [sd * 0.2, 0.09, 0.805], [sd * 0.4, 0.1, 0.63]), [0, 0.15, 1], (t) => 0.024 * (1 - 0.5 * t), 0.005, 9)
      k.add('cobalt', rbox(0.045, 0.022, 0.6, 0.008), [sd * 0.376, 0.078, 0]); tube(k, 'brass', [[sd * 0.4, 0.08, 0.28], [sd * 0.4, 0.08, -0.28]], 0.0045, 4, 6)
    }
    // Tail: a brushstroke of red, thick to thin.
    vane(k, 'black', bend([sd * 0.03, 0.214, tz - 0.004], [sd * 0.2, 0.208, tz - 0.012], [sd * 0.345, 0.262, tz + 0.066]), [0, 1, 0], (t) => 0.021 * Math.sin(Math.PI * (0.2 + 0.68 * t)), 0.004, 10)
    vane(k, 'tail', bend([sd * 0.04, 0.214, tz - 0.0095], [sd * 0.2, 0.208, tz - 0.018], [sd * 0.33, 0.257, tz + 0.05]), [0, 1, 0], (t) => 0.0125 * Math.sin(Math.PI * (0.2 + 0.7 * t)), 0.005, 10)
    if (!fit.exhaust) for (const q of [0, 1]) {
      const x = sd * (0.11 + q * 0.07)
      k.add('cobalt', new CylinderGeometry(0.0275, 0.021, 0.07, 20, 1, true), [x, 0.12, tz - 0.01], [-Math.PI / 2, 0, 0])
      k.add('brass', new TorusGeometry(0.0272, 0.0036, 6, 22), [x, 0.12, tz - 0.045])
      k.add('black', disc(0.025, 18), [x, 0.12, tz - 0.036], [0, Math.PI, 0])
    }
  }
  // Seams over the roof.
  const roof = (a: number, b: number, out: number): V3 => [a, roofY(b) - 1.1 * a * a + out, b]
  crack(roof, [[0.07, 0.07], [-0.02, -0.06], [0.07, -0.2], [-0.05, -0.33], [0.02, -0.46]], 0.0052, 4)
  // The nose: a bowl's foot-ring for a badge, a mouth of three gold bars.
  k.add('brass', hoop(0.022, 0.0038, 22, 6), [0, 0.184, 0.8], [-0.7, 0, 0])
  k.add('cobalt', new CylinderGeometry(0.02, 0.02, 0.008, 20), [0, 0.184, 0.8], [Math.PI / 2 - 0.7, 0, 0])
  k.add('black', poly([[-0.14, 0.108], [0.14, 0.108], [0.115, 0.158], [-0.115, 0.158]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 3; i++) k.add('brass', rbox(0.25 - i * 0.012, 0.0055, 0.01, 0.002), [0, 0.118 + i * 0.015, fz + 0.006])

  // The shards: standing off the tail like the rim of a broken bowl, gold on every broken edge.
  if (!fit.spoiler) {
    for (let i = 0; i < 11; i++) {
      const q = (i - 5) / 5, a = Math.abs(q)
      const H = 0.17 + 0.1 * rand(i + 40) - 0.05 * a, x0 = q * 0.37, z0 = -0.63 - 0.13 * (1 - a * a), y0 = 0.325 - 0.035 * (1 - a) + 0.02 * rand(i + 60)
      const lean = (p: [number, number]): V3 => { const t = p[1] / 0.27; return [x0 + p[0] * (1 + 0.12 * t) + q * 0.07 * t * t, y0 + p[1], z0 - 0.02 - 0.16 * t * (1 - 0.35 * t) + a * p[0] * Math.sign(q) * 0.5] }
      const w = 0.036, j1 = (rand(i + 1) - 0.5) * 0.02, j2 = (rand(i + 9) - 0.5) * 0.03
      const P: [number, number][] = [[-w * 0.8, 0], [w * 0.75, 0.006], [w, H * 0.5 + j1], [w * 0.55, H * 0.82], [j2, H], [-w * 0.75, H * 0.72 + j2], [-w, H * 0.34]]
      const f = P.map((p) => lean(p)), th = 0.007
      const geo: V3[][] = []
      const c: V3 = [0, 1, 2].map((d) => f.reduce((s, p) => s + p[d], 0) / f.length) as V3
      for (let j = 0; j < P.length; j++) geo.push([c, f[j], f[(j + 1) % P.length]])
      for (const [part, e] of [['paint', -1], ['salt', 1]] as const) for (const t of geo) tri(k, part, t.map((p) => [p[0], p[1] + e * th * 0.3, p[2] + e * th] as V3), e)
      for (let j = 0; j < P.length; j++) tube(k, 'brass', [f[j], f[(j + 1) % P.length]], 0.0072, 1, 6)
      for (const p of f) k.add('brass', new SphereGeometry(0.0076, 7, 5), p)
      if (i % 2 === 0) for (const e of [-1, 1]) for (let j = 0; j < 6; j++) { const b = j * 1.047, R = 0.017; vane(k, 'cobalt', bend([c[0], c[1], c[2] + e * 0.0085], [c[0] + Math.cos(b) * R * 0.6, c[1] + Math.sin(b) * R * 0.6, c[2] + e * 0.011 - Math.sin(b) * R * 0.3], [c[0] + Math.cos(b) * R, c[1] + Math.sin(b) * R, c[2] + e * 0.0085 - Math.sin(b) * R * 0.52]), [-Math.sin(b), Math.cos(b), 0], (t) => 0.0055 * Math.sin(Math.PI * (0.1 + 0.85 * t)), 0.0015, 4) }
    }
  }
  k.add('black', rbox(0.15, 0.042, 0.008, 0.003), [0, 0.166, tz - 0.003])
  k.add('chrome', plane(0.12, 0.03), [0, 0.166, tz - 0.0075], [0, Math.PI, 0])
  if (!fit.kit) { k.add('black', box(0.52, 0.014, 0.16), [0, 0.096, tz + 0.07], [0.16, 0, 0]); for (const x of [-0.2, -0.07, 0.07, 0.2]) k.add('brass', rbox(0.007, 0.04, 0.11, 0.002), [x, 0.09, tz + 0.03]) }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.15, 0.022, 0.64, 0.34, 6, 0.004)
  void decal
}

// One flat triangle facing back (e < 0) or forward (e > 0).
function tri(k: Kit, part: Part, t: V3[], e: number) {
  const [a, b, c] = t, nz = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
  const q = nz * e > 0 ? [a, b, c] : [a, c, b], g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(q.flat(), 3))
  g.setAttribute('uv', new Float32BufferAttribute([0, 0, 0, 0, 0, 0], 2))
  g.computeVertexNormals()
  k.add(part, g)
}
