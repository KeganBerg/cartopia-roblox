import { CylinderGeometry, OctahedronGeometry, SphereGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, rbox, sheet, tube, type V3 } from './kit'
import { chassis, cog, hoop, ring, vane, bend, type P2 } from './apex'

// Astraea Orrery (Roblox only, 1 in 77B): a midnight-blue streamliner carrying the heavens. Its tail
// holds an armillary sphere: a lit sun with worlds on brass rings round it. The constellations are laid
// into its hood, the moon waxes and wanes down its doors, and it looks out through two crescents.
// Our own drawing.

export const ORRERY = { len: 1.6, wid: 0.88, wheel: 0.152 }

export function orreryGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = ORRERY.wheel, wz = ORRERY.len * 0.33, fz = 0.82, tz = -0.86
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'brass',
    body: [
      ring(fz, 0.16, 0.1, 0.15, 0.17, 0.08, 0.186, true),
      ring(0.77, 0.27, 0.085, 0.192, 0.22, 0.12, 0.232, true),
      ring(0.66, 0.39, 0.074, 0.25, 0.284, 0.17, 0.27, true),
      ring(0.53, 0.434, 0.07, 0.282, 0.318, 0.2, 0.286, true),
      ring(0.36, 0.416, 0.07, 0.268, 0.302, 0.22, 0.294, true),
      ring(0.14, 0.385, 0.07, 0.258, 0.29, 0.24, 0.296, true),
      ring(-0.08, 0.38, 0.07, 0.262, 0.294, 0.25, 0.296, true),
      ring(-0.28, 0.405, 0.07, 0.284, 0.318, 0.25, 0.298, true),
      ring(-0.47, 0.442, 0.07, 0.302, 0.338, 0.24, 0.3, true),
      ring(-0.62, 0.42, 0.08, 0.292, 0.324, 0.22, 0.294, true),
      ring(-0.76, 0.32, 0.1, 0.25, 0.276, 0.16, 0.262, true),
      ring(tz, 0.17, 0.13, 0.196, 0.21, 0.08, 0.212, true),
    ],
    glass: [
      glassRing(0.41, 0.17, 0.284, 0.13, 0.296, true),
      glassRing(0.28, 0.25, 0.29, 0.19, 0.384, true),
      glassRing(0.15, 0.276, 0.292, 0.2, 0.434, true),
      glassRing(0.02, 0.278, 0.294, 0.194, 0.446, true),
      glassRing(-0.1, 0.258, 0.296, 0.172, 0.424, true),
      glassRing(-0.2, 0.216, 0.298, 0.136, 0.374, true),
      glassRing(-0.27, 0.16, 0.298, 0.09, 0.316, true),
    ],
    roof: [0.14, -0.25], pillar: [0.39, 0.12], belt: [0.38, -0.26], mirror: [0.27, 0.28, 0.298], seat: [0.0, 0.27],
  })
  const top = (x: number, z: number, out: number): V3 => [x, S.y(x, z) + out, z]

  // The armillary sphere, in a brass-rimmed well in the tail deck.
  const c: V3 = [0, 0.485, -0.53]
  {
    const y = S.y(0, c[2])
    k.add('brass', new CylinderGeometry(0.192, 0.21, 0.022, 44), [0, y + 0.012, c[2]])
    k.add('black', disc(0.178, 40), [0, y + 0.024, c[2]], [-Math.PI / 2, 0, 0])
    k.add('chrome', hoop(0.18, 0.006, 48, 6), [0, y + 0.024, c[2]], [Math.PI / 2, 0, 0])
    // (Hour marks round the rim, and a compass star under the sun.)
    for (let i = 0; i < 24; i++) { const a = (i * Math.PI) / 12; k.add(i % 6 ? 'brass' : 'lamp', box(0.005, 0.003, i % 2 ? 0.01 : 0.018), [Math.sin(a) * 0.163, y + 0.026, c[2] + Math.cos(a) * 0.163], [0, a, 0]) }
    for (let i = 0; i < 8; i++) k.add(i % 2 ? 'chrome' : 'brass', poly([[-0.013, 0.03], [0, 0], [0.013, 0.03], [0, i % 2 ? 0.085 : 0.13]]), [0, y + 0.0255 + (i % 2 ? 0 : 0.0008), c[2]], [-Math.PI / 2, 0, (i * Math.PI) / 4])
    if (!fit.spoiler) {
      // A stand of two arms holds the meridian ring; inside it the rings of the worlds, each at its own lean.
      k.add('brass', new CylinderGeometry(0.014, 0.034, 0.05, 18), [0, y + 0.045, c[2]])
      const M = 0.172
      k.add('brass', hoop(M, 0.0085, 52, 8), c, [0, Math.PI / 2, 0])
      for (let i = 0; i < 36; i++) { const a = (i * Math.PI) / 18; k.add('black', box(0.0035, 0.0022, i % 3 ? 0.006 : 0.012), [0.0086, c[1] + Math.sin(a) * M, c[2] + Math.cos(a) * M], [Math.PI / 2 - a, 0, Math.PI / 2]) }
      // The ecliptic: a broad band studded with stars.
      const ecl = 0.41, E = 0.157
      const spin = (x: number, yy: number, z: number, rx: number, rz: number): V3 => {
        const y1 = yy * Math.cos(rx) - z * Math.sin(rx), z1 = yy * Math.sin(rx) + z * Math.cos(rx)
        return [c[0] + x * Math.cos(rz) - y1 * Math.sin(rz), c[1] + x * Math.sin(rz) + y1 * Math.cos(rz), c[2] + z1]
      }
      const bandOf = (R: number, w: number, dir: 1 | -1) => sheet(Array.from({ length: 45 }, (_, i) => { const a = (i / 44) * Math.PI * 2; return [-w, w].map((v) => spin(Math.cos(a) * R, v, Math.sin(a) * R, ecl, 0.2)) }), [0, 0, 0])
      // (Both faces, each turned its own way.)
      for (const dir of [1, -1] as const) {
        const g = bandOf(E + dir * 0.0015, 0.0135, dir), idx = g.getIndex()!
        const p = g.getAttribute('position'), t = [0, 1, 2].map((i) => [p.getX(idx.getX(i)) - c[0], p.getY(idx.getX(i)) - c[1], p.getZ(idx.getX(i)) - c[2]])
        const u = t[1].map((v, i) => v - t[0][i]), w = t[2].map((v, i) => v - t[0][i])
        const n = (u[1] * w[2] - u[2] * w[1]) * t[0][0] + (u[2] * w[0] - u[0] * w[2]) * t[0][1] + (u[0] * w[1] - u[1] * w[0]) * t[0][2]
        if (n * dir < 0) { for (let i = 0; i < idx.count; i += 3) { const a = idx.getX(i); idx.setX(i, idx.getX(i + 1)); idx.setX(i + 1, a) } g.computeVertexNormals() }
        k.add('brass', g)
      }
      for (let i = 0; i < 12; i++) { const a = (i * Math.PI) / 6; k.add('lamp', new OctahedronGeometry(0.0065, 0), spin(Math.cos(a) * (E + 0.003), 0, Math.sin(a) * (E + 0.003), ecl, 0.2)) }
      // The worlds: [ring radius, lean x, lean z, size, where on it, colour, own ring].
      const worlds: [number, number, number, number, number, Part, boolean?][] = [
        [0.066, 0.35, -0.3, 0.0115, 0.7, 'chrome'], [0.088, -0.25, 0.25, 0.0165, 2.5, 'orange' as Part], [0.11, 0.18, 0.5, 0.0195, 4.2, 'display'],
        [0.132, -0.5, -0.15, 0.027, 0.35, 'waffle' as Part, true], [0.132, -0.5, -0.15, 0.013, 3.5, 'tail'],
      ]
      for (const [R, rx, rz, s, a, part, own] of worlds) {
        tube(k, 'brass', Array.from({ length: 41 }, (_, i) => { const q = (i / 40) * Math.PI * 2; return spin(Math.cos(q) * R, 0, Math.sin(q) * R, rx, rz) }), 0.0024, 44, 5)
        const p = spin(Math.cos(a) * R, 0, Math.sin(a) * R, rx, rz)
        k.add(part, new SphereGeometry(s, 16, 12), p)
        if (own) { k.add('chrome', hoop(s * 1.6, s * 0.12, 26, 4), p, [1.2, 0.35, 0]); k.add('brass', hoop(s * 1.9, s * 0.08, 26, 4), p, [1.2, 0.35, 0]) }
      }
      // The sun, with a corona of little points.
      k.add('amber', new SphereGeometry(0.036, 20, 14), c)
      for (let i = 0; i < 14; i++) { const a = i * 2.4, v = 1 - (2 * (i + 0.5)) / 14, q = Math.sqrt(1 - v * v); k.add('lamp', new OctahedronGeometry(0.0085, 0), [c[0] + Math.cos(a) * q * 0.039, c[1] + v * 0.039, c[2] + Math.sin(a) * q * 0.039]) }
      k.add('brass', new CylinderGeometry(0.0035, 0.0035, M * 2, 8), c, [0.41, 0, 0])
      for (const q of SIDES) k.add('brass', new SphereGeometry(0.0135, 12, 8), [0, c[1] + q * M * Math.cos(0.41), c[2] + q * M * Math.sin(0.41)])
      // Two curved arms reach up from the haunches and hold it at the sides.
      for (const sd of SIDES) {
        tube(k, 'brass', [[sd * 0.3, S.y(0.3, c[2]) - 0.004, c[2]], [sd * 0.285, y + 0.1, c[2]], [sd * 0.235, c[1] - 0.02, c[2]], [sd * 0.17, c[1], c[2]]], 0.0098, 20, 8)
        k.add('chrome', new SphereGeometry(0.018, 14, 10), [sd * 0.172, c[1], c[2]])
        k.add('brass', cog(0.03, 16, 0.008, 0), [sd * 0.19, c[1], c[2]], [0, Math.PI / 2, 0])
        k.add('brass', new CylinderGeometry(0.022, 0.03, 0.014, 18), [sd * 0.3, S.y(0.3, c[2]) + 0.002, c[2]])
      }
      tube(k, 'brass', Array.from({ length: 41 }, (_, i) => { const a = (i / 40) * Math.PI * 2; return [Math.cos(a) * M, c[1], c[2] + Math.sin(a) * M] as V3 }), 0.006, 48, 6)
    }
  }

  // The hood: constellations, lit stars joined by brass lines, inside a great brass circle.
  if (!fit.hood) {
    const Q = 0.8, zc = 0.555
    const stars = [
      [-0.15, 0.7, 2], [-0.1, 0.655, 1], [-0.125, 0.6, 1], [-0.055, 0.585, 3], [-0.02, 0.53, 1], [-0.085, 0.5, 2], [-0.15, 0.475, 1],
      [0.05, 0.69, 1], [0.1, 0.64, 3], [0.16, 0.61, 1], [0.115, 0.55, 1], [0.06, 0.5, 2], [0.13, 0.465, 1], [0.0, 0.645, 1],
    ].map(([x, z, s]) => [x * Q, zc + (z - 0.585) * Q, s])
    for (const [a, b] of [[0, 1], [1, 2], [2, 3], [1, 3], [3, 4], [4, 5], [5, 6], [7, 8], [8, 9], [8, 10], [10, 11], [10, 12], [13, 7]]) {
      const p = stars[a], q = stars[b]
      tube(k, 'brass', [0, 0.33, 0.67, 1].map((t) => top(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, 0.0025)), 0.0021, 6, 4)
    }
    for (const [x, z, s] of stars) for (let i = 0; i < (s > 1 ? 2 : 1); i++) S.top('lamp', poly([0, 1, 2, 3, 4, 5, 6, 7].map((j) => { const a = (j * Math.PI) / 4 + i * 0.785, q = (j % 2 ? 0.28 : 1) * (0.0085 + s * 0.0042) * (i ? 0.55 : 1); return [Math.cos(a) * q, Math.sin(a) * q] as P2 })), x, z, 0.0058 + i * 0.0006)
    for (const R of [0.16, 0.171]) tube(k, 'brass', Array.from({ length: 33 }, (_, i) => { const a = (i / 32) * Math.PI * 2; return top(Math.cos(a) * R, zc + Math.sin(a) * R * 0.78, 0.0025) }), 0.0026, 48, 4)
    for (let i = 0; i < 32; i++) { const a = (i * Math.PI) / 16; S.top('brass', box(0.0026, 0.012, 0.002), Math.cos(a) * 0.1655, zc + Math.sin(a) * 0.1655 * 0.78, 0.003, a - Math.PI / 2) }
  }

  for (const sd of SIDES) {
    // The moon down the doors, from new to full and back.
    for (let i = 0; i < 7; i++) {
      const z = 0.27 - i * 0.09, y = 0.182, R = 0.033 - Math.abs(i - 3) * 0.002, x = flankX(body, z, y)
      const put = (part: Part, pts: P2[], out: number) => k.add(part, poly(sd > 0 ? pts : pts.map(([a, b]) => [-a, b] as P2).reverse()), [sd * (x + out), y, z], [0, (sd * Math.PI) / 2, 0])
      const ringPts = Array.from({ length: 24 }, (_, j) => [Math.cos((j * Math.PI) / 12) * R, Math.sin((j * Math.PI) / 12) * R] as P2)
      put('black', ringPts, 0.005)
      k.add('brass', hoop(R + 0.002, 0.0034, 26, 5), [sd * (x + 0.005), y, z], [0, Math.PI / 2, 0])
      // (Lit from one side, its edge the curve of a shadow.)
      const f = (i - 3) / 3, lit = 1 - Math.abs(f), pts: P2[] = [], Q = R * 0.86
      const s = f > 0 ? 1 : -1
      for (let j = 0; j <= 10; j++) { const a = -Math.PI / 2 + (j / 10) * Math.PI; pts.push([Math.cos(a) * Q, Math.sin(a) * Q]) }
      for (let j = 9; j > 0; j--) { const a = -Math.PI / 2 + (j / 10) * Math.PI; pts.push([Math.cos(a) * Q * (1 - 2 * (0.12 + 0.88 * lit)), Math.sin(a) * Q]) }
      put('lamp', s > 0 ? pts : pts.map(([a, b]) => [-a, b] as P2).reverse(), 0.0075)
    }
    for (const y of [0.132, 0.232]) tube(k, 'brass', Array.from({ length: 9 }, (_, i) => { const z = 0.31 - i * 0.0775; return [sd * (flankX(body, z, y) + 0.003), y, z] as V3 }), 0.0032, 20, 5)
    k.add('brass', rbox(0.012, 0.011, 0.05, 0.004), [sd * (flankX(body, -0.06, 0.25) + 0.006), 0.25, -0.06])
    if (!fit.kit) {
      k.add('black', rbox(0.045, 0.026, 0.64, 0.008), [sd * 0.388, 0.08, 0])
      tube(k, 'brass', [[sd * 0.412, 0.084, 0.31], [sd * 0.412, 0.084, -0.31]], 0.005, 4, 6)
    }

    // Headlamps: a long thin crescent moon lying along each fender, one star at its horn.
    const hx = 0.232, hz = 0.705, turn = sd * 0.9
    const crescent = (L: number, fat: number, g: number): P2[] => {
      const p: P2[] = []
      for (let j = 0; j <= 5; j++) { const t = j / 5; p.push([-0.03 * Math.sin(Math.PI * t) - g, (t - 0.5) * (L + 2 * g)]) }
      for (let j = 4; j > 0; j--) { const t = j / 5; p.push([(-0.03 + fat) * Math.sin(Math.PI * t) + g, (t - 0.5) * (L + 2 * g)]) }
      return sd > 0 ? p.reverse() : p.map(([x, y]) => [-x, y] as P2)
    }
    S.top('brass', poly(crescent(0.19, 0.031, 0.008)), sd * hx, hz, 0.0045, turn)
    S.top('black', poly(crescent(0.19, 0.031, 0.0045)), sd * hx, hz, 0.0068, turn)
    S.top('lamp', poly(crescent(0.182, 0.027, 0)), sd * hx, hz, 0.0102, turn)
    S.top('display', poly([0, 1, 2, 3, 4, 5, 6, 7].map((j) => { const a = (j * Math.PI) / 4, q = j % 2 ? 0.0045 : 0.0155; return [Math.cos(a) * q, Math.sin(a) * q] as P2 })), sd * (hx + 0.012), hz - 0.034, 0.0062)

    // Fins like a comet's tail, a star at the end of each (a garage wing stands where they do).
    if (!fit.spoiler) {
      const from: V3 = [sd * 0.34, 0.318, -0.6]
      vane(k, 'paint', bend(from, [sd * 0.38, 0.42, -0.78], [sd * 0.4, 0.45, -0.98]), [0, 1, 0.3], (t) => 0.052 * Math.pow(1 - t, 0.8) + 0.002, 0.01, 10)
      vane(k, 'brass', bend([sd * 0.345, 0.36, -0.6], [sd * 0.383, 0.465, -0.79], [sd * 0.4, 0.452, -0.98]), [0, 1, 0.3], () => 0.004, 0.005, 10)
      k.add('tail', new OctahedronGeometry(0.021, 0), [sd * 0.4, 0.451, -0.985], [0, 0, 0], [0.7, 1, 1.5])
    }
  }

  // The nose: a sunburst grille. The tail: three arcs of red like a comet's trail.
  for (let i = 0; i < 15; i++) {
    const a = Math.PI * (0.06 + (0.88 * i) / 14), R = i % 2 ? 0.07 : 0.095
    k.add('brass', box(0.0055, R, 0.007), [Math.cos(a) * (0.03 + R / 2) * 1.35, 0.086 + Math.sin(a) * (0.03 + R / 2) * 0.72, fz + 0.007], [0, 0, a - Math.PI / 2])
  }
  k.add('black', poly(Array.from({ length: 21 }, (_, i) => { const a = (i / 20) * Math.PI; return [Math.cos(a) * 0.168, 0.084 + Math.sin(a) * 0.09] as P2 })), [0, 0, fz + 0.002])
  k.add('amber', disc(0.026, 20), [0, 0.094, fz + 0.011])
  k.add('brass', hoop(0.027, 0.0042, 22, 6), [0, 0.094, fz + 0.011])
  tube(k, 'brass', Array.from({ length: 21 }, (_, i) => { const a = (i / 20) * Math.PI; return [Math.cos(a) * 0.168, 0.084 + Math.sin(a) * 0.09, fz + 0.004] as V3 }), 0.0052, 28, 6)
  if (!fit.kit) tube(k, 'chrome', [[-0.38, 0.098, 0.64], [-0.28, 0.084, 0.79], [0, 0.076, 0.85], [0.28, 0.084, 0.79], [0.38, 0.098, 0.64]], 0.0125, 24, 8)
  for (const sd of SIDES) for (let i = 0; i < 3; i++) tube(k, 'tail', Array.from({ length: 6 }, (_, j) => { const z = -0.845 + j * 0.032, y = 0.166 + i * 0.022; return [sd * (flankX(body, z, y) + 0.004), y, z] as V3 }), 0.0052 - i * 0.0007, 12, 6)
  k.add('black', rbox(0.15, 0.042, 0.008, 0.003), [0, 0.166, tz - 0.003])
  k.add('chrome', plane(0.12, 0.028), [0, 0.166, tz - 0.0075], [0, Math.PI, 0])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('brass', new CylinderGeometry(0.029, 0.024, 0.06, 20, 1, true).rotateX(Math.PI / 2), [sd * 0.16, 0.112, -0.845])
    k.add('black', new CylinderGeometry(0.027, 0.022, 0.06, 20, 1, true).scale(-1, 1, 1).rotateX(Math.PI / 2), [sd * 0.16, 0.112, -0.845])
    k.add('display', disc(0.0225, 18), [sd * 0.16, 0.112, -0.84], [0, Math.PI, 0])
  }
  if (!fit.kit) k.add('black', box(0.5, 0.014, 0.18), [0, 0.1, -0.76], [0.12, 0, 0])
  // The roof: a line of stars down its middle.
  for (let i = 0; i < 6; i++) { const z = 0.1 - i * 0.06; k.add('lamp', new OctahedronGeometry(0.0085 - Math.abs(i - 2) * 0.001, 0), [0, roofY(z) + 0.001, z], [0, Math.PI / 4, 0], [1, 0.4, 1]) }
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.25, 0.03, 0.62, 0.4, 6, 0.006)
}
