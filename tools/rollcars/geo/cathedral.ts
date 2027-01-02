import { ConeGeometry, CylinderGeometry, OctahedronGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, beam, flankX, rbox, tube, type V3 } from './kit'
import { bend, chassis, hoop, lancet, ring, type P2 } from './apex'

// Corvane Cathedral (Roblox only, 1 in 8.8B): a black gothic fastback. Lancet windows of stained glass
// down its sides and across its nose, a rose window on the tail deck, flying buttresses from the roof to
// the haunches, and pinnacles on every corner. Our own drawing.

export const CATHEDRAL = { len: 1.6, wid: 0.86, wheel: 0.152 }
// The panes: the game's lit colours.
const PANE: Part[] = ['violet' as Part, 'display', 'tail', 'amber', 'signal' as Part]

export function cathedralGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = CATHEDRAL.wheel, wz = CATHEDRAL.len * 0.33, fz = 0.8, tz = -0.8
  const { S, body, glass, roofY } = chassis(k, h, {
    r, wz, lip: 'brass',
    body: [
      ring(fz, 0.3, 0.085, 0.235, 0.255, 0.15, 0.275),
      ring(0.74, 0.37, 0.076, 0.25, 0.276, 0.17, 0.288),
      ring(0.62, 0.42, 0.07, 0.27, 0.3, 0.2, 0.298),
      ring(0.5, 0.43, 0.07, 0.28, 0.312, 0.21, 0.304),
      ring(0.34, 0.41, 0.07, 0.27, 0.3, 0.22, 0.306),
      ring(0.1, 0.392, 0.07, 0.27, 0.3, 0.24, 0.308),
      ring(-0.16, 0.394, 0.07, 0.278, 0.308, 0.25, 0.31),
      ring(-0.36, 0.42, 0.07, 0.298, 0.33, 0.25, 0.314),
      ring(-0.53, 0.438, 0.07, 0.31, 0.344, 0.25, 0.318),
      ring(-0.68, 0.42, 0.08, 0.308, 0.338, 0.25, 0.314),
      ring(tz, 0.385, 0.1, 0.296, 0.32, 0.24, 0.302),
    ],
    glass: [
      glassRing(0.3, 0.25, 0.29, 0.2, 0.3),
      glassRing(0.17, 0.29, 0.296, 0.214, 0.398),
      glassRing(0.05, 0.3, 0.3, 0.21, 0.452),
      glassRing(-0.1, 0.3, 0.303, 0.2, 0.47),
      glassRing(-0.24, 0.285, 0.308, 0.18, 0.452),
      glassRing(-0.37, 0.25, 0.312, 0.15, 0.404),
      glassRing(-0.47, 0.2, 0.314, 0.11, 0.342),
    ],
    roof: [0.06, -0.45], pillar: [0.28, 0.03], belt: [0.27, -0.45], mirror: [0.16, 0.31, 0.306], seat: [-0.08, 0.2],
  })

  // A window: brass frame, black leading, the panes lit behind it. Drawn in its own plane by `put`.
  const stained = (w: number, hh: number, put: (part: Part, pts: P2[], out: number) => void, n: number) => {
    const grow = (p: P2[], s: number): P2[] => p.map(([x, y]) => [x * (1 + (2 * s) / w), (y - hh / 2) * (1 + (2 * s) / hh) + hh / 2])
    put('brass', grow(lancet(w, hh), 0.0055), 0.002)
    put('black', lancet(w, hh), 0.0036)
    // (Quarries: a lozenge up the middle, corners round it, and the point of the arch.)
    const g = 0.0016, a = w / 2 - 0.0035, s = hh - w * 0.866, m = s * 0.5
    put(PANE[n % 5], [[0, 0.006], [a * 0.62, m], [0, s - g], [-a * 0.62, m]], 0.005)
    for (const q of [-1, 1]) {
      const order = (p: P2[]): P2[] => (q > 0 ? p : p.map(([x, y]) => [-x, y] as P2).reverse())
      put(PANE[(n + 1) % 5], order([[g * 2, 0.0035], [a, 0.0035], [a, m - g], [a * 0.62 + g * 2, m - g]]), 0.005)
      put(PANE[(n + 2) % 5], order([[a * 0.62 + g * 2, m + g], [a, m + g], [a, s - g], [g * 3, s - g]]), 0.005)
    }
    put(PANE[(n + 3) % 5], grow(lancet(w * 0.84, w * 0.86 * 0.84), -0.001).map(([x, y]) => [x, y + s + g] as P2), 0.005)
  }

  for (const sd of SIDES) {
    // The nave: six tall windows between the wheels, colours changing down the row.
    for (let i = 0; i < 6; i++) {
      const z = 0.25 - i * 0.1, hh = 0.142, y0 = 0.116
      stained(0.066, hh, (part, pts, out) => {
        const g = poly(sd > 0 ? pts : pts.map(([x, y]) => [-x, y] as P2).reverse())
        k.add(part, g, [sd * (flankX(body, z, 0.18) + out), y0, z], [0, (sd * Math.PI) / 2, 0])
      }, i)
      // A buttress pier between each, with a sloped cap.
      if (i < 5) {
        const pz = z - 0.05, x = flankX(body, pz, 0.18)
        k.add('black', rbox(0.02, 0.15, 0.015, 0.003), [sd * (x + 0.004), 0.18, pz])
        k.add('brass', new ConeGeometry(0.0115, 0.03, 4), [sd * (x + 0.005), 0.268, pz], [0, Math.PI / 4, 0])
      }
    }
    tube(k, 'brass', Array.from({ length: 9 }, (_, i) => { const z = 0.34 - i * 0.082; return [sd * (flankX(body, z, 0.108) + 0.003), 0.107, z] as V3 }), 0.004, 20, 5)
    k.add('chrome', rbox(0.01, 0.01, 0.05, 0.003), [sd * (flankX(body, -0.03, 0.276) + 0.004), 0.28, -0.03])
    if (!fit.kit) {
      k.add('black', rbox(0.05, 0.028, 0.66, 0.008), [sd * 0.4, 0.078, 0])
      for (let i = 0; i < 11; i++) k.add('brass', new OctahedronGeometry(0.007, 0), [sd * 0.426, 0.084, 0.3 - i * 0.06])
    }

    // Flying buttresses: two ribs each side leaping from the roof to the haunch, each landing on a pinnacle.
    for (const [z, hi, top] of [[-0.25, 0.075, 0.445], [-0.37, 0.068, 0.4]] as const) {
      const x0 = glass.near(z).pts[2][0] - 0.01, foot: V3 = [sd * 0.385, S.y(0.385, z - 0.03) + 0.045, z - 0.03]
      const a: V3 = [sd * x0, top, z], b: V3 = [sd * 0.33, top + 0.02, z - 0.015]
      const curve = bend(a, b, foot)
      for (let i = 0; i < 7; i++) beam(k, 'black', curve(i / 7), curve((i + 1.08) / 7), 0.0125, 0.017)
      for (let i = 0; i < 7; i++) { const p = curve(i / 7), q = curve((i + 1.05) / 7); beam(k, 'brass', [p[0], p[1] + 0.0085, p[2]], [q[0], q[1] + 0.0085, q[2]], 0.005, 0.006) }
      pinnacle(k, [sd * 0.388, S.y(0.388, z - 0.03) - 0.008, z - 0.03], 0.021, 0.055, hi)
    }
    // The west towers: tall pinnacles on the tail's corners, lit from inside.
    if (!fit.spoiler) {
      const z = -0.7, x = 0.335, y = S.y(x, z) - 0.01
      pinnacle(k, [sd * x, y, z], 0.046, 0.1, 0.17)
      for (const [dx, dz, ry] of [[0, 0.0465, 0], [0, -0.0465, Math.PI], [0.0465, 0, Math.PI / 2], [-0.0465, 0, -Math.PI / 2]]) {
        const at = (out: number): V3 => [sd * x + dx * (1 + out), y + 0.022, z + dz * (1 + out)]
        k.add('brass', poly(lancet(0.034, 0.074)), at(0.02), [0, ry, 0])
        k.add('amber', poly(lancet(0.023, 0.06)).translate(0, 0.004, 0), at(0.05), [0, ry, 0])
        k.add('black', box(0.003, 0.06, 0.002), [at(0.07)[0], y + 0.055, at(0.07)[2]], [0, ry, 0])
      }
      for (const a of SIDES) for (const b of SIDES) pinnacle(k, [sd * x + a * 0.043, y + 0.07, z + b * 0.043], 0.011, 0.034, 0.045)
    }
  }

  // The nose: a great doorway of five lancets, the middle one tallest, and lamps set in quatrefoils.
  const nave = [0.088, 0.104, 0.122, 0.104, 0.088]
  nave.forEach((hh, i) => stained(0.046, hh, (part, pts, out) => k.add(part, poly(pts), [(i - 2) * 0.057, 0.106, fz + out]), i + 2))
  tube(k, 'brass', [[-0.165, 0.1, fz + 0.005], [-0.16, 0.19, fz + 0.005], [-0.09, 0.235, fz + 0.006], [0, 0.262, fz + 0.007], [0.09, 0.235, fz + 0.006], [0.16, 0.19, fz + 0.005], [0.165, 0.1, fz + 0.005]], 0.006, 36, 6)
  for (const sd of SIDES) {
    const x = sd * 0.23, y = 0.2
    k.add('black', disc(0.05, 24), [x, y, fz + 0.002])
    for (let i = 0; i < 4; i++) {
      const a = (i * Math.PI) / 2 + Math.PI / 4, q = 0.022
      k.add('lamp', disc(0.0175, 16), [x + Math.cos(a) * q, y + Math.sin(a) * q, fz + 0.006])
      k.add('brass', hoop(0.0195, 0.0035, 18, 5), [x + Math.cos(a) * q, y + Math.sin(a) * q, fz + 0.006])
    }
    k.add('brass', hoop(0.05, 0.0045, 28, 5), [x, y, fz + 0.004])
    k.add('amber', poly(lancet(0.016, 0.034)), [sd * 0.3 - sd * 0.012, 0.115, fz + 0.004])
  }
  if (!fit.kit) {
    k.add('black', rbox(0.74, 0.016, 0.1, 0.006), [0, 0.078, fz - 0.025])
    tube(k, 'brass', [[-0.37, 0.08, fz - 0.04], [-0.2, 0.08, fz + 0.022], [0, 0.08, fz + 0.028], [0.2, 0.08, fz + 0.022], [0.37, 0.08, fz - 0.04]], 0.0045, 24, 5)
  }

  // Hood: the ribs of a vault, crossing at brass bosses.
  if (!fit.hood) {
    const on = (x: number, z: number): V3 => [x, S.y(x, z) + 0.002, z]
    const rib = (x0: number, z0: number, x1: number, z1: number) => tube(k, 'brass', Array.from({ length: 7 }, (_, i) => on(x0 + ((x1 - x0) * i) / 6, z0 + ((z1 - z0) * i) / 6)), 0.0036, 14, 5)
    for (const [a, b] of [[0.72, 0.535], [0.535, 0.35]]) {
      rib(-0.19, a, 0.19, b); rib(0.19, a, -0.19, b)
      k.add('brass', new OctahedronGeometry(0.015, 0), on(0, (a + b) / 2), [0, Math.PI / 4, 0], [1, 0.6, 1])
      rib(-0.19, b, 0.19, b)
    }
    rib(-0.19, 0.72, 0.19, 0.72)
    for (const sd of SIDES) rib(sd * 0.19, 0.72, sd * 0.19, 0.35)
  }

  // A crest of little brass arches along the roof's ridge.
  for (let i = 0; i < 8; i++) {
    const z = 0.02 - i * 0.046, y = roofY(z)
    k.add('brass', hoop(0.0155, 0.0028, 12, 4), [0, y + 0.01, z], [0, Math.PI / 2, 0])
    k.add('brass', new ConeGeometry(0.0042, 0.02, 4), [0, y + 0.033, z])
  }

  // The rose window on the tail deck: two rings of petals round a heart, all lit.
  {
    const c: V3 = [0, 0.332, -0.645], lean = -Math.PI / 2 - 0.2, R = 0.142
    k.add('black', new CylinderGeometry(R + 0.01, R + 0.022, 0.03, 40), [c[0], c[1] - 0.012, c[2]], [-0.2, 0, 0])
    const flat = (part: Part, g: ReturnType<typeof poly>, out: number, turn: number) => {
      g.rotateZ(turn).translate(0, 0, out).rotateX(lean).translate(...c)
      k.add(part, g)
    }
    for (let i = 0; i < 12; i++) {
      const a = (i * Math.PI) / 6
      // (An inner petal, an outer one, and a round light between each pair.)
      const petal = (r0: number, r1: number, w: number): P2[] => [[-w * 0.35, r0], [w * 0.35, r0], [w, r0 + (r1 - r0) * 0.72], [w * 0.62, r0 + (r1 - r0) * 0.92], [0, r1], [-w * 0.62, r0 + (r1 - r0) * 0.92], [-w, r0 + (r1 - r0) * 0.72]]
      flat(PANE[i % 2 ? 1 : 0], poly(petal(0.03, 0.084, 0.016)), 0.006, a)
      flat(PANE[i % 2 ? 2 : 3], poly(petal(0.088, 0.137, 0.0235)), 0.006, a)
      flat(PANE[i % 2 ? 4 : 1], disc(0.0085, 12).translate(0, 0.127, 0), 0.006, a + Math.PI / 12)
      flat('brass', box(0.0034, 0.108, 0.004).translate(0, 0.085, 0) as never, 0.006, a + Math.PI / 12)
    }
    flat('tail', disc(0.022, 20), 0.007, 0)
    for (const [q, t] of [[R, 0.007], [0.086, 0.0034], [0.0265, 0.004]]) flat('brass', hoop(q, t, 48, 6) as never, 0.006, 0)
  }

  // The tail: tall red lancets either side of the plate.
  k.add('black', poly([[0.36, 0.13], [-0.36, 0.13], [-0.37, 0.285], [0.37, 0.285]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  for (const sd of SIDES) for (let i = 0; i < 4; i++) {
    const x = sd * (0.145 + i * 0.056), hh = 0.1 + (i === 1 || i === 2 ? 0.018 : 0)
    k.add('brass', poly(lancet(0.043, hh + 0.01)), [x, 0.15, tz - 0.003], [0, Math.PI, 0])
    k.add('black', poly(lancet(0.035, hh)), [x, 0.154, tz - 0.0042], [0, Math.PI, 0])
    k.add('tail', poly(lancet(0.026, hh - 0.012)), [x, 0.159, tz - 0.0055], [0, Math.PI, 0])
  }
  k.add('chrome', plane(0.13, 0.036), [0, 0.2, tz - 0.004], [0, Math.PI, 0])
  k.add('brass', hoop(0.014, 0.003, 16, 5), [0, 0.25, tz - 0.004])
  // Organ pipes for exhausts.
  if (!fit.exhaust) for (const sd of SIDES) for (let i = 0; i < 4; i++) {
    const R = 0.017 - i * 0.0018, x = sd * (0.12 + i * 0.038), y = 0.108
    k.add('brass', new CylinderGeometry(R, R, 0.08 + i * 0.012, 14, 1, true), [x, y, tz + 0.01], [Math.PI / 2, 0, 0])
    k.add('brass', hoop(R, 0.0028, 14, 5), [x, y, tz - 0.03 - i * 0.006])
    k.add('black', disc(R * 0.96, 14), [x, y, tz - 0.02], [0, Math.PI, 0])
  }
  if (!fit.kit) k.add('black', box(0.72, 0.014, 0.16), [0, 0.088, tz + 0.06], [0.1, 0, 0])
  for (const sd of SIDES) band(k, S, 'stripe', sd * 0.24, 0.03, 0.7, 0.36, 8, 0.006)
}

// A pinnacle: a square shaft, a gable on each face, a steep spire with crockets up its corners and a
// brass finial.
function pinnacle(k: Kit, [x, y, z]: V3, w: number, shaft: number, spire: number) {
  k.add('paint', box(w * 2, shaft, w * 2), [x, y + shaft / 2, z])
  k.add('brass', box(w * 2.3, w * 0.24, w * 2.3), [x, y + shaft, z])
  const g = new ConeGeometry(w * 1.32, spire, 4, 1).toNonIndexed()
  g.computeVertexNormals()
  k.add('paint', g, [x, y + shaft + w * 0.1 + spire / 2, z], [0, Math.PI / 4, 0])
  const n = w > 0.03 ? 5 : w > 0.015 ? 3 : 0
  for (let i = 1; i <= n; i++) for (const a of SIDES) for (const b of SIDES) {
    const t = i / (n + 1), q = w * 0.95 * (1 - t)
    k.add('brass', new OctahedronGeometry(w * 0.13, 0), [x + a * q, y + shaft + spire * t + w * 0.1, z + b * q])
  }
  k.add('brass', new OctahedronGeometry(w * 0.3, 0), [x, y + shaft + spire + w * 0.15, z], [0, 0, 0], [1, 1.6, 1])
}
