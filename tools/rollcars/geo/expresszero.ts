import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, bodyRing, box, disc, glassRing, plane, wellGeo, wellOutline, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, beam, brakes, canopy, oval, pipe, rbox, sheet, tube, wellX, type V3 } from './kit'

// Express Zero: Station 13's prize (Roblox only, the Citywide Mystery "Line Zero", Kegan's
// approved plan 2026-12-27). A low, wide coupe built like the last train itself: bright stainless
// steel with ribs pressed along its flanks and down its back, one big round headlamp in the
// middle of its nose with its barrel running back over the hood to a wrap-round windscreen, a
// row of buffer plates under it, and Line Zero's green glowing from nose to tail along each side.
// A green ring, the line's "0", stands on each door and lights the middle of the tail between two
// red marker lamps; copper third-rail shoes hang under its sills. Our own drawing, invented name.

export const EXPRESSZERO = { len: 1.6, wid: 0.88, wheel: 0.145 }

// bodyRing with its shoulder drawn round (a curve through its points, three steps to each), so the
// fenders' crowns are smooth in Roblox too. Point 3 is still the shoulder; the crown is point 9.
function ring(...a: Parameters<typeof bodyRing>): Section {
  const { z, pts: p } = bodyRing(...a)
  const out: Pt[] = p.slice(0, 4).map(([x, y], i) => [x, y, i === 1 || i === 2] as Pt)
  for (let i = 3; i < 7; i++) {
    const [q0, q1, q2, q3] = [i === 3 ? p[3] : p[i - 1], p[i], p[i + 1], p[Math.min(7, i + 2)]]
    for (const t of [1 / 3, 2 / 3, 1]) {
      const at = (c: 0 | 1) => 0.5 * (2 * q1[c] + (q2[c] - q0[c]) * t + (2 * q0[c] - 5 * q1[c] + 4 * q2[c] - q3[c]) * t * t + (3 * q1[c] - q0[c] - 3 * q2[c] + q3[c]) * t ** 3)
      out.push([Math.max(0, at(0)), at(1)])
    }
  }
  return { z, pts: out }
}

export function expresszeroGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = EXPRESSZERO.wheel
  const wz = EXPRESSZERO.len * 0.33
  const fz = 0.79
  const tz = -0.81

  // Body: a blunt round nose, full fenders over all four wheels with the hood lying between them,
  // and a boat tail rounded off as smoothly as the back of an observation car.
  const loft = new Loft([
    ring(fz, 0.27, 0.125, 0.205, 0.24, 0.17, 0.25, true),
    ring(0.765, 0.335, 0.1, 0.235, 0.272, 0.22, 0.27, true),
    ring(0.7, 0.392, 0.08, 0.285, 0.32, 0.27, 0.29, true),
    ring(0.6, 0.422, 0.072, 0.33, 0.36, 0.29, 0.302, true),
    ring(wz, 0.43, 0.07, 0.341, 0.369, 0.29, 0.306, true),
    ring(0.4, 0.43, 0.07, 0.324, 0.352, 0.29, 0.31, true),
    ring(0.24, 0.424, 0.07, 0.282, 0.318, 0.29, 0.314, true),
    ring(0.04, 0.422, 0.07, 0.274, 0.312, 0.29, 0.318, true),
    ring(-0.18, 0.426, 0.07, 0.284, 0.322, 0.3, 0.326, true),
    ring(-0.38, 0.43, 0.07, 0.324, 0.358, 0.3, 0.338, true),
    ring(-wz, 0.431, 0.07, 0.348, 0.378, 0.3, 0.342, true),
    ring(-0.64, 0.424, 0.08, 0.33, 0.362, 0.29, 0.336, true),
    ring(-0.73, 0.398, 0.1, 0.292, 0.33, 0.26, 0.32, true),
    ring(-0.785, 0.345, 0.12, 0.252, 0.292, 0.22, 0.298, true),
    ring(tz, 0.28, 0.145, 0.218, 0.256, 0.17, 0.27, true),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 9, 3)
  // Black wheel wells (the flares below cover their edges, so they're whole half discs).
  const wx = (zz: number) => wellX(S, zz, r * 1.15)
  for (const zz of [wz, -wz]) for (const sd of SIDES) k.add('black', wellGeo(wellOutline(r * 1.15 + 0.004, r, () => true, 20)), [sd * wx(zz), r - 0.004, zz], [0, (sd * Math.PI) / 2, 0])
  // (And black behind the open spokes, down to the ground.)
  for (const zz of [wz, -wz]) for (const sd of SIDES) k.add('black', new CircleGeometry(r * 0.94, 18, Math.PI, Math.PI), [sd * wx(zz), r - 0.004, zz], [0, (sd * Math.PI) / 2, 0])

  // Cabin: a train's wrap-round windscreen, a low round roof running down into the tail.
  const glass = new Loft([
    glassRing(0.32, 0.27, 0.306, 0.2, 0.33, true),
    glassRing(0.24, 0.305, 0.308, 0.235, 0.392, true),
    glassRing(0.13, 0.325, 0.31, 0.252, 0.444, true),
    glassRing(0.0, 0.33, 0.312, 0.258, 0.464, true),
    glassRing(-0.15, 0.33, 0.318, 0.254, 0.462, true),
    glassRing(-0.32, 0.316, 0.326, 0.234, 0.434, true),
    glassRing(-0.48, 0.28, 0.332, 0.19, 0.392, true),
    glassRing(-0.6, 0.23, 0.33, 0.14, 0.353, true),
    glassRing(-0.69, 0.16, 0.3, 0.08, 0.312, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.1, -0.69], pillar: [0.3, 0.1], belt: [0.31, -0.24], roofPart: 'paint', inset: 0.008 })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // (The wheel stands over the body's top: tools/interiors looks down from it for the lid to cut.)
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.19, -0.08, 0.15, 0.15)
  k.add('dash', rbox(0.5, 0.05, 0.09, 0.02), [0, 0.315, 0.16])
  k.add('display', plane(0.06, 0.035), [0, 0.338, 0.112], [-0.4, 0, 0])
  h.steering(k, 0.13, 0.345, 0.06)
  // The steel quarter behind each side window, over the glass.
  for (const sd of SIDES) {
    const on = (z: number, v: number, out: number): V3 => {
      const p = glass.near(z).pts
      return [sd * (p[1][0] + (p[2][0] - p[1][0]) * v + out), p[1][1] + (p[2][1] - p[1][1]) * v, z]
    }
    const grid: V3[][] = []
    for (let i = 0; i <= 8; i++) {
      const z = -0.2 - (i / 8) * 0.485
      const lean = (1 - i / 8) * 0.05 // its front edge leans with the glass
      const top = glass.near(z).pts[3]
      grid.push([...[0, 0.33, 0.66, 1].map((v) => on(z - lean * (1 - v), v, 0.01)), [sd * top[0], top[1] + 0.006, z]])
    }
    k.add('paint', sheet(grid, [sd, 0.35, 0]))
    // Three slots in it, a carriage's vents.
    for (let i = 0; i < 3; i++) beam(k, 'black', on(-0.3 - i * 0.045, 0.25, 0.013), on(-0.285 - i * 0.045, 0.72, 0.013), 0.012, 0.008)
    // The door's pillar.
    beam(k, 'black', on(-0.075, 0.02, 0.004), on(-0.07, 0.98, 0.004), 0.008, 0.014)
  }

  // Ribs pressed into the steel: six along each flank between the wheels, seven over the roof and down the back.
  const flank = (y: number, za: number, zb: number, n = 6) => {
    for (const sd of SIDES) {
      const pts: V3[] = []
      for (let i = 0; i <= n; i++) { const z = za + ((zb - za) * i) / n; pts.push([sd * (S.side(z) + 0.001), y, z]) }
      tube(k, 'chrome', pts, 0.0082, n * 2, 6)
    }
  }
  for (let i = 0; i < 6; i++) {
    const y = 0.112 + i * 0.0205
    const dy = y - (r - 0.004)
    const arch = Math.sqrt(Math.max(0, (r * 1.15 + 0.022) ** 2 - dy * dy))
    flank(y, wz - arch, -wz + arch)
  }
  for (let i = -3; i <= 3; i++) {
    const pts: V3[] = []
    for (let j = 0; j <= 10; j++) {
      const z = 0.075 - (j / 10) * 0.72
      const half = glass.near(z).pts[3][0]
      pts.push([(i / 3) * half * 0.8, roofY(z) - 0.0005, z])
    }
    tube(k, 'chrome', pts, 0.005, 20, 6)
  }

  // Flares over the tyres: a round steel lip standing out over each wheel.
  const R = r * 1.15 + 0.004
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    const grid: V3[][] = []
    const n = 22
    for (let i = 0; i <= n; i++) {
      const a = -0.12 + (i / n) * (Math.PI + 0.24)
      const swell = Math.sin(Math.max(0, Math.min(1, i / n)) * Math.PI) ** 0.6 // tapers into the flank at both feet
      const x0 = S.side(zz + Math.cos(a) * R)
      const row: V3[] = []
      for (const [out, up] of [[-0.02, 0.019], [0.012, 0.0165], [0.026, 0.01], [0.031, 0.002], [0.026, -0.006], [-0.06, -0.006]]) {
        const rr = R + up * swell
        row.push([sd * (x0 + (out > 0 ? out * swell : out)), r - 0.004 + Math.sin(a) * rr, zz + Math.cos(a) * rr])
      }
      grid.push(row)
    }
    // (Its outside faces out; the last strip is its underside, over the tyre.)
    k.add('paint', sheet(grid.map((g) => g.slice(0, 5)), [sd, 0.05, 0]))
    for (let i = 0; i < n; i++) {
      const m = -0.12 + ((i + 0.5) / n) * (Math.PI + 0.24)
      k.add('black', sheet([grid[i].slice(4), grid[i + 1].slice(4)], [0, -Math.sin(m), -Math.cos(m)]))
    }
  }

  // Line Zero's green: one unbroken lit line along each shoulder, nose to tail.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 28; i++) {
      const z = 0.765 - (i / 28) * 1.55
      const p = loft.near(z).pts[3]
      pts.push([sd * (p[0] + 0.001), p[1] + 0.004, z])
    }
    tube(k, 'signal', pts, 0.0095, 56, 6)
  }

  // The headlamp: one great round lamp in a steel barrel that runs back up the hood.
  const ly = 0.212
  const barrel = new Loft([
    oval(0.835, 0.098, ly, 0.098),
    oval(0.8, 0.106, ly, 0.106),
    oval(0.7, 0.108, ly + 0.012, 0.106),
    oval(0.55, 0.1, ly + 0.026, 0.094),
    oval(0.4, 0.08, ly + 0.05, 0.068),
    oval(0.3, 0.05, ly + 0.08, 0.034),
  ], 4)
  k.add('paint', barrel.geometry({ capFront: true, capBack: true }))
  const lz = 0.836
  k.add('chrome', new TorusGeometry(0.094, 0.012, 8, 32), [0, ly, lz])
  k.add('black', disc(0.09, 28), [0, ly, lz + 0.001])
  k.add('signal', new TorusGeometry(0.078, 0.0055, 6, 32), [0, ly, lz + 0.004])
  k.add('lamp', disc(0.066, 32), [0, ly, lz + 0.006])
  k.add('chrome', new TorusGeometry(0.068, 0.005, 6, 28), [0, ly, lz + 0.004])
  // (A fin of trim along the barrel, up to the glass.)
  if (!fit.hood) {
    const pts: V3[] = []
    for (let i = 0; i <= 8; i++) { const z = 0.8 - (i / 8) * 0.46; const p = barrel.near(z).pts[7]; pts.push([0, p[1] + 0.002, z]) }
    tube(k, 'chrome', pts, 0.007, 16, 6)
  }
  // Two small marker lamps out on the fenders' noses.
  for (const sd of SIDES) {
    k.add('chrome', new SphereGeometry(0.024, 14, 8), [sd * 0.277, 0.187, 0.776], [0, 0, 0], [1, 1, 0.7])
    k.add('lamp', new SphereGeometry(0.0175, 14, 8), [sd * 0.28, 0.187, 0.785], [0, 0, 0], [1, 1, 0.75])
  }
  // Air intakes either side of it: black, with four steel slats.
  for (const sd of SIDES) {
    k.add('black', rbox(0.13, 0.082, 0.02, 0.008), [sd * 0.17, 0.187, 0.784])
    for (let i = 0; i < 4; i++) k.add('chrome', rbox(0.13, 0.0085, 0.016, 0.003), [sd * 0.17, 0.158 + i * 0.0195, 0.79])
  }
  // Buffer plates under the lamp, as on a carriage's end, over a black skirt.
  if (!fit.kit) {
    for (let i = 0; i < 3; i++) k.add('chrome', rbox(0.5 - i * 0.03, 0.011, 0.07, 0.004), [0, 0.116 - i * 0.02, 0.79 - i * 0.004])
    k.add('black', rbox(0.46, 0.05, 0.05, 0.008), [0, 0.096, 0.772])
    for (const sd of SIDES) k.add('black', rbox(0.02, 0.03, 0.62, 0.006), [sd * 0.415, 0.078, 0])
  }

  for (const sd of SIDES) {
    // Doors: their shut lines and a pull handle.
    for (const [z, y1] of [[0.235, 0.27], [-0.14, 0.268]]) S.wall('black', box(0.004, y1 - 0.09, 0.002), sd, z, (y1 + 0.09) / 2, 0.0075)
    S.wall('chrome', rbox(0.06, 0.01, 0.01, 0.003), sd, -0.085, 0.25, 0.006)
    // The line's "0" on a black disc.
    const x = sd * (S.side(0.06) + 0.0075)
    k.add('black', new CylinderGeometry(0.052, 0.052, 0.006, 28), [x, 0.172, 0.06], [0, 0, Math.PI / 2])
    k.add('chrome', new TorusGeometry(0.052, 0.005, 6, 28), [x, 0.172, 0.06], [0, Math.PI / 2, 0])
    k.add('signal', new TorusGeometry(0.027, 0.0075, 6, 24), [x + sd * 0.003, 0.172, 0.06], [0, Math.PI / 2, 0], [0.76, 1, 1])
    // Third-rail shoe: a copper paddle on a black arm under the sill.
    k.add('black', rbox(0.03, 0.022, 0.12, 0.004), [sd * 0.425, 0.068, -0.2])
    k.add('waffle', rbox(0.028, 0.009, 0.11, 0.003), [sd * 0.434, 0.055, -0.2])
    // Mirrors: round, on short stalks.
    beam(k, 'chrome', [sd * 0.3, 0.32, 0.2], [sd * 0.375, 0.362, 0.205], 0.01)
    k.add('paint', new SphereGeometry(0.034, 14, 10), [sd * 0.386, 0.368, 0.205], [0, 0, 0], [0.85, 0.6, 1.15])
    k.add('chrome', disc(0.021, 14), [sd * 0.386, 0.368, 0.176], [0, Math.PI, 0], [1, 0.7, 1])
  }

  // The tail: a black end panel with the "0" lit in its middle, a red marker lamp each side.
  k.add('black', new CylinderGeometry(0.07, 0.07, 0.014, 30), [0, 0.212, tz - 0.004], [Math.PI / 2, 0, 0])
  k.add('chrome', new TorusGeometry(0.07, 0.007, 8, 30), [0, 0.212, tz - 0.01])
  k.add('signal', new TorusGeometry(0.038, 0.0095, 8, 28), [0, 0.212, tz - 0.013], [0, 0, 0], [0.76, 1, 1])
  for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.046, 0.046, 0.03, 24), [sd * 0.2, 0.212, tz + 0.004], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.038, 20, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.2, 0.212, tz - 0.011], [-Math.PI / 2, 0, 0], [1, 0.4, 1])
  }
  if (!fit.kit) {
    for (let i = 0; i < 2; i++) k.add('chrome', rbox(0.52 - i * 0.03, 0.011, 0.06, 0.004), [0, 0.13 - i * 0.02, tz + 0.012 + i * 0.004])
    k.add('black', rbox(0.48, 0.045, 0.05, 0.008), [0, 0.108, tz + 0.034])
  }
  if (!fit.exhaust) for (const sd of SIDES) for (const e of [0, 1]) pipe(k, sd * (0.15 + e * 0.05), 0.09, tz - 0.002, 0.018, 0.06)

  // A black tray underneath.
  k.add('black', box(0.6, 0.006, 1.2), [0, 0.067, 0])
  brakes(k, h, wx, wz, r)
}
