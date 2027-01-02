import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, pipe, sheet, tube, type V3 } from './kit'
import { bend, chassis, horn, ring, through, vane } from './apex'

// Thalvara Kraken (Roblox only): something from the bottom of the sea has hold of this car, and is it.
// Its head is the tail, two great eyes looking back; eight arms pour forward over the fenders, doors and
// hood, suckers and all, with a ship's wheel and an anchor still in their grip. Our own drawing.

export const KRAKEN = { len: 1.58, wid: 0.88, wheel: 0.154 }

export function krakenGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = KRAKEN.wheel, wz = KRAKEN.len * 0.33, fz = 0.8, tz = -0.78
  const { S, body } = chassis(k, h, {
    r, wz, lip: 'black',
    body: [
      ring(fz, 0.14, 0.12, 0.172, 0.186, 0.07, 0.194, true),
      ring(0.74, 0.26, 0.09, 0.19, 0.212, 0.12, 0.222, true),
      ring(0.63, 0.386, 0.076, 0.238, 0.268, 0.17, 0.246, true),
      ring(0.5, 0.43, 0.07, 0.276, 0.31, 0.2, 0.262, true),
      ring(0.34, 0.408, 0.07, 0.256, 0.287, 0.22, 0.276, true),
      ring(0.13, 0.366, 0.07, 0.242, 0.27, 0.24, 0.284, true),
      ring(-0.07, 0.36, 0.07, 0.248, 0.278, 0.25, 0.288, true),
      ring(-0.25, 0.39, 0.07, 0.274, 0.308, 0.26, 0.296, true),
      ring(-0.43, 0.442, 0.07, 0.304, 0.342, 0.27, 0.308, true),
      ring(-0.57, 0.44, 0.078, 0.306, 0.342, 0.26, 0.31, true),
      ring(-0.69, 0.384, 0.095, 0.282, 0.312, 0.22, 0.298, true),
      ring(tz, 0.29, 0.125, 0.25, 0.27, 0.17, 0.27, true),
    ],
    glass: [
      glassRing(0.31, 0.17, 0.264, 0.13, 0.28, true),
      glassRing(0.18, 0.252, 0.272, 0.192, 0.36, true),
      glassRing(0.05, 0.28, 0.28, 0.204, 0.414, true),
      glassRing(-0.1, 0.282, 0.286, 0.2, 0.424, true),
      glassRing(-0.26, 0.26, 0.294, 0.176, 0.4, true),
      glassRing(-0.4, 0.212, 0.3, 0.13, 0.35, true),
      glassRing(-0.49, 0.16, 0.302, 0.085, 0.314, true),
    ],
    roof: [0.12, -0.45], pillar: [0.29, 0.12], belt: [0.27, -0.46], mirror: [0.17, 0.29, 0.28], seat: [-0.08, 0.17],
  })
  const T = (x: number, z: number, up = 0): V3 => [x, S.y(Math.abs(x), z) + up, z]
  const F = (sd: number, z: number, y: number, out = 0): V3 => [sd * (flankX(body, z, y) + out), y, z]

  // An arm along `pts`, its suckers in two rows on the side `under(t)` faces.
  const arm = (pts: V3[], r0: number, r1: number, under: V3, n: number, part: 'paint' | 'dark' = 'dark', s0 = 0.12) => {
    const go = through(pts), rad = (t: number) => r0 + (r1 - r0) * t ** 0.8
    horn(k, part, go, (t) => (t > 0.97 ? rad(t) * (1 - t) / 0.03 : rad(t)), 26, 8)
    for (let i = 0; i < n; i++) {
      const t = s0 + (0.95 - s0) * (i / (n - 1)), p = go(t), q = go(Math.min(1, t + 0.01)), o = go(Math.max(0, t - 0.01))
      const d = [q[0] - o[0], q[1] - o[1], q[2] - o[2]], l = Math.hypot(...d) || 1, D = d.map((v) => v / l) as V3
      const dot = D[0] * under[0] + D[1] * under[1] + D[2] * under[2]
      let u = under.map((v, j) => v - D[j] * dot) as V3
      const ul = Math.hypot(...u) || 1; u = u.map((v) => v / ul) as V3
      const w: V3 = [D[1] * u[2] - D[2] * u[1], D[2] * u[0] - D[0] * u[2], D[0] * u[1] - D[1] * u[0]]
      const R = rad(t), e = (i % 2 ? 1 : -1) * 0.5
      const c = [0, 1, 2].map((j) => p[j] + (u[j] * Math.cos(e) + w[j] * Math.sin(e)) * R * 0.94) as V3
      k.add('pink', new SphereGeometry(R * 0.44, 7, 4), c, [0, 0, 0], [1, 1, 1])
      const c2 = [0, 1, 2].map((j) => p[j] + (u[j] * Math.cos(e) + w[j] * Math.sin(e)) * R * 1.24) as V3
      k.add('black', new SphereGeometry(R * 0.18, 5, 3), c2)
    }
  }
  for (const sd of SIDES) {
    // Along the door: from the head, down, along the sill, and curled up behind the front wheel.
    arm([T(sd * 0.3, -0.52, 0.02), F(sd, -0.32, 0.27, 0.03), F(sd, -0.17, 0.17, 0.03), F(sd, 0.0, 0.118, 0.026), F(sd, 0.16, 0.13, 0.024), F(sd, 0.265, 0.19, 0.02), F(sd, 0.24, 0.235, 0.016), F(sd, 0.185, 0.218, 0.014)], 0.046, 0.011, [sd, 0.25, 0], 18, 'dark')
    // Higher: over the shoulder to the mirror and round it.
    arm([T(sd * 0.27, -0.46, 0.03), F(sd, -0.24, 0.285, 0.022), F(sd, -0.04, 0.245, 0.02), F(sd, 0.12, 0.225, 0.018), F(sd, 0.06, 0.18, 0.018), F(sd, -0.03, 0.185, 0.014)], 0.034, 0.008, [sd, -0.2, 0], 15, 'paint')
    // From the nose's own side: over the front fender and down the hood to the lamp.
    if (!fit.hood) {
      arm([T(sd * 0.25, 0.25, 0.01), T(sd * 0.3, 0.36, 0.05), T(sd * 0.34, 0.48, 0.06), T(sd * 0.31, 0.61, 0.05), T(sd * 0.21, 0.665, 0.03), T(sd * 0.155, 0.59, 0.024), T(sd * 0.19, 0.51, 0.03), T(sd * 0.235, 0.545, 0.034)], 0.042, 0.011, [sd * 0.3, 1, 0], 15, 'dark')
      arm([T(sd * 0.14, 0.26, 0.006), T(sd * 0.1, 0.38, 0.022), T(sd * 0.075, 0.5, 0.022), T(sd * 0.04, 0.62, 0.02), T(sd * 0.075, 0.715, 0.018), T(sd * 0.13, 0.69, 0.016), T(sd * 0.115, 0.64, 0.014)], 0.034, 0.009, [0, 1, 0], 13, 'paint')
    }
    // Two arms raised behind, for a wing: curling out at their tips.
    if (!fit.spoiler) {
      arm([T(sd * 0.25, -0.6, 0), [sd * 0.3, 0.44, -0.66], [sd * 0.34, 0.57, -0.76], [sd * 0.42, 0.66, -0.8], [sd * 0.5, 0.64, -0.77], [sd * 0.5, 0.57, -0.76], [sd * 0.455, 0.56, -0.765]], 0.042, 0.009, [sd * 0.2, 0.1, -1], 18, 'dark')
      arm([T(sd * 0.12, -0.66, 0), [sd * 0.14, 0.42, -0.74], [sd * 0.11, 0.55, -0.85], [sd * 0.17, 0.66, -0.9], [sd * 0.23, 0.64, -0.88], [sd * 0.215, 0.585, -0.87]], 0.034, 0.008, [0, 0.1, -1], 15, 'paint')
    }
    // Its eyes, on the tail: gold, slit, lidded; the brake light burns behind them.
    k.add('black', new SphereGeometry(0.07, 22, 14), [sd * 0.235, 0.232, tz + 0.03], [0, 0, 0], [1.15, 0.78, 0.8])
    k.add('tail', new SphereGeometry(0.056, 22, 14), [sd * 0.24, 0.23, tz + 0.01], [0, 0, 0], [1.1, 0.72, 0.8])
    k.add('amber', new SphereGeometry(0.036, 18, 12), [sd * 0.24, 0.23, tz - 0.013], [0, 0, 0], [1.1, 0.8, 0.72])
    k.add('black', new SphereGeometry(0.02, 12, 8), [sd * 0.24, 0.23, tz - 0.034], [0, 0, 0], [1.7, 0.38, 0.4])
    horn(k, 'dark', bend([sd * 0.13, 0.262, tz - 0.012], [sd * 0.24, 0.322, tz - 0.05], [sd * 0.35, 0.262, tz + 0.045]), (t) => 0.02 * Math.sin(Math.PI * (0.12 + 0.76 * t)) + 0.004, 14, 8)

    // Lamps in front: an angler's light in a cage of brass, sunk in the fender.
    k.add('brass', new CylinderGeometry(0.046, 0.036, 0.07, 22), [sd * 0.265, 0.19, 0.705], [Math.PI / 2, 0, sd * -0.35])
    k.add('lamp', new SphereGeometry(0.038, 18, 10), [sd * 0.277, 0.19, 0.738], [0, sd * 0.35, 0], [1, 1, 0.5])
    k.add('brass', new TorusGeometry(0.0425, 0.006, 8, 26), [sd * 0.277, 0.19, 0.74], [0, sd * 0.35, 0])
    for (let i = 0; i < 3; i++) k.add('brass', box(0.005, 0.082, 0.006), [sd * (0.257 + i * 0.019), 0.19, 0.762 - i * 0.007], [0, sd * 0.35, 0])
    // Gills.
    for (let i = 0; i < 4; i++) vane(k, 'black', bend(F(sd, -0.62 - i * 0.026, 0.25, 0.004), F(sd, -0.63 - i * 0.026, 0.21, 0.008), F(sd, -0.62 - i * 0.026, 0.17, 0.003)), [0, 0, 1], (t) => 0.0075 * Math.sin(Math.PI * (0.1 + 0.8 * t)), 0.003, 7)
    if (!fit.exhaust) for (const q of [0, 1]) pipe(k, sd * (0.1 + q * 0.055), 0.115, tz - 0.005, 0.021, 0.07)
    horn(k, 'dark', through([[0, 0.084, 0.84], [sd * 0.16, 0.082, 0.815], [sd * 0.3, 0.084, 0.74], [sd * 0.385, 0.1, 0.63]]), (t) => 0.0165 - 0.004 * t, 14, 8)
    band(k, S, 'stripe', sd * 0.21, 0.02, 0.5, 0.3, 6, 0.004)
  }

  // Its mantle: a long ridged hood from the roof back to a point over the tail, with two fins.
  {
    const rows = [[-0.3, 0.16, 0.435], [-0.4, 0.2, 0.442], [-0.5, 0.215, 0.44], [-0.6, 0.2, 0.425], [-0.7, 0.16, 0.395], [-0.79, 0.1, 0.352], [-0.87, 0.03, 0.312]]
    k.add('paint', sheet(rows.map(([z, w, y]) => [-1, -0.75, -0.45, -0.15, 0.15, 0.45, 0.75, 1].map((q) => [q * w, y - (y - 0.285) * Math.abs(q) ** 3 + (Math.abs(q) < 0.5 ? 0.006 : 0), z] as V3)), [0, 1, 0]))
    k.add('dark', sheet(rows.map(([z, w, y]) => [-1, 1].map((q) => [q * w, y - (y - 0.285), z] as V3)), [0, -1, 0]))
    for (const q of [-0.5, -0.17, 0.17, 0.5]) tube(k, 'dark', rows.map(([z, w, y]) => [q * w, y - (y - 0.285) * Math.abs(q) ** 3 + 0.007, z] as V3), 0.005, 18, 5)
    for (const sd of SIDES) {
      // (Spots along it, and the fins.)
      for (let i = 0; i < 7; i++) { const [z, w, y] = rows[Math.min(6, 1 + (i % 5))], q = 0.33 + 0.09 * (i % 3); k.add('mint', new SphereGeometry(0.008 + 0.004 * (i % 2), 10, 6), [sd * q * w, y - (y - 0.285) * q ** 3 + 0.005, z - 0.03 * (i % 2)], [0, 0, 0], [1, 0.5, 1]) }
      vane(k, 'dark', bend([sd * 0.15, 0.35, -0.62], [sd * 0.33, 0.43, -0.76], [sd * 0.25, 0.37, -0.94]), [sd * 0.3, 0.1, 1], (t) => 0.055 * Math.sin(Math.PI * (0.12 + 0.86 * t)), 0.008, 12)
    }
  }
  // The maw, across the nose: a ring of lip, rings of teeth turned in, a red throat; feelers either side.
  {
    const at = (a: number, q: number, out: number): V3 => [Math.cos(a) * 0.15 * q, 0.143 + Math.sin(a) * 0.05 * q, fz + out - 0.07 * (Math.cos(a) * q) ** 2]
    k.add('black', sheet([-1, -0.5, 0, 0.5, 1].map((x) => [-1, 1].map((y) => [x * 0.14, 0.143 + y * 0.046 * Math.sqrt(1.02 - x * x), fz + 0.006 - 0.07 * x * x] as V3)), [0, 0, 1]))
    k.add('ember', sheet([-1, -0.5, 0, 0.5, 1].map((x) => [-1, 1].map((y) => [x * 0.085, 0.143 + y * 0.02 * Math.sqrt(1.02 - x * x), fz + 0.01 - 0.07 * (x * 0.6) ** 2] as V3)), [0, 0, 1]))
    horn(k, 'dark', (t) => at(t * Math.PI * 2, 1.03, 0.008), () => 0.015, 32, 8)
    for (let i = 0; i < 20; i++) { const a = ((i + 0.5) / 20) * Math.PI * 2; horn(k, 'salt', bend(at(a, 0.96, 0.012), at(a, 0.82, 0.034), at(a, 0.56, 0.018)), (t) => 0.0095 * (1 - t) + 0.0005, 5, 6) }
    for (const sd of SIDES) for (let i = 0; i < 3; i++) horn(k, i === 1 ? 'pink' : 'dark', through([[sd * 0.155, 0.165 - i * 0.022, fz - 0.07], [sd * (0.21 + i * 0.01), 0.165 - i * 0.03, fz - 0.015], [sd * (0.27 + i * 0.006), 0.14 - i * 0.024, fz - 0.035], [sd * (0.285 + i * 0.012), 0.155 - i * 0.024, fz - 0.075]]), (t) => 0.0135 * (1 - t) + 0.001, 10, 7)
  }
  // What it took from a ship: a wheel on the roof, an anchor at the back.
  {
    const c: V3 = [0, 0.438, -0.13]
    k.add('brass', new TorusGeometry(0.07, 0.0085, 8, 32), c, [Math.PI / 2, 0, 0])
    k.add('brass', new CylinderGeometry(0.018, 0.02, 0.02, 16), c)
    for (let i = 0; i < 4; i++) k.add('wood', new CylinderGeometry(0.0062, 0.0062, 0.216, 8), c, [Math.PI / 2, 0, (i * Math.PI) / 4])
    for (let i = 0; i < 8; i++) { const a = (i * Math.PI) / 4; k.add('wood', new SphereGeometry(0.0105, 8, 6), [c[0] + Math.sin(a) * 0.1, c[1], c[2] + Math.cos(a) * 0.1], [0, a, 0], [0.8, 0.8, 1.7]) }
  }
  {
    const z = tz - 0.014
    k.add('brass', box(0.011, 0.085, 0.009), [0, 0.172, z])
    tube(k, 'brass', [-1, -0.6, 0, 0.6, 1].map((q) => [q * 0.042, 0.137 + 0.022 * q * q, z] as V3), 0.0062, 12, 7)
    k.add('brass', box(0.046, 0.008, 0.008), [0, 0.2, z])
    k.add('brass', new TorusGeometry(0.0115, 0.0035, 6, 16), [0, 0.223, z])
  }
  k.add('black', poly([[0.13, 0.13], [-0.13, 0.13], [-0.12, 0.24], [0.12, 0.24]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  k.add('chrome', plane(0.1, 0.026), [0, 0.108, tz - 0.006], [0, Math.PI, 0])
  if (!fit.kit) k.add('black', box(0.52, 0.014, 0.16), [0, 0.096, tz + 0.07], [0.16, 0, 0])
}
