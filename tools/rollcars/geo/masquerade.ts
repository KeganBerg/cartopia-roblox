import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell, plane, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, decal, rbox, sheet, tube, wellX, type V3 } from './kit'

// The Masquerade: the Velora Motor Museum's prize (Roblox only, Kegan's approved plan 2026-12-28).
// The show car nobody could find, since it spent fifty years on its plinth dressed up as one of the
// others: a low violet teardrop, a carnival mask for a face (a brass brow over two almond eyes), a
// glass cabin with a painted spine, brass wire wheels, its old plinth number on the doors and a fan of
// red plumes for tail lamps. Our own drawing.

export const MASQUERADE = { len: 1.44, wid: 0.84, wheel: 0.16 }

// Brass is the kit's 'waffle' colour.
const BRASS = 'waffle' as const

// The body's half ring at z: half width W, bottom yb, the wall's top ysh, the wing's crest yd (its
// inner foot at wc) and the middle's height yc. Soft all round.
const ring = (z: number, W: number, yb: number, ysh: number, yd: number, wc: number, yc: number): Section => {
  const u = Math.min(0.05, W * 0.3)
  const w = Math.min(wc, W * 0.6)
  const pts: Pt[] = [
    [0, yb], [W - u, yb], [W - u * 0.24, yb + Math.min(0.018, (ysh - yb) * 0.25)], [W, yb + Math.min(0.05, (ysh - yb) * 0.6)], [W, ysh], [W - u * 0.3, ysh + (yd - ysh) * 0.62],
    [W - u * 1.05, yd], [W - u * 1.9, yd + (yc - yd) * 0.12], [w, yc + (yd - yc) * 0.1], [0, yc],
  ]
  return { z, pts }
}

// The glass's half ring: b half width at the belt, from y0 up to y1, round like a drop of water.
const drop = (z: number, b: number, y0: number, y1: number): Section => {
  const h = y1 - y0
  return { z, pts: [[0, y0], [b, y0], [b * 0.985, y0 + h * 0.34], [b * 0.9, y0 + h * 0.64], [b * 0.7, y0 + h * 0.87], [b * 0.38, y0 + h * 0.975], [0, y1]] }
}

// A long tapering blade through the points, h tall and t thick, facing out to side sd.
function blade(pts: V3[], h: number[], t: number, sd: number) {
  const grid = pts.map(([x, y, z], i): V3[] => [[x, y - h[i] / 2, z], [x + sd * t * 0.75, y - h[i] * 0.3, z], [x + sd * t, y, z], [x + sd * t * 0.75, y + h[i] * 0.3, z], [x, y + h[i] / 2, z]])
  return sheet(grid, [sd, 0, 0])
}

// The number 17, its strokes as [x, y, w, h, turn] in a box 2 wide and 2 tall.
const SEVENTEEN: [number, number, number, number, number][] = [[-0.52, 0, 0.3, 1.5, 0], [-0.74, 0.55, 0.42, 0.22, 0.7], [0.36, 0.63, 0.92, 0.26, 0], [0.42, -0.1, 0.3, 1.42, -0.36]]

export function masqueradeGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MASQUERADE.wheel
  const wz = MASQUERADE.len * 0.33
  const tz = -0.785

  const body = new Loft([
    ring(0.815, 0.07, 0.112, 0.148, 0.16, 0.03, 0.162),
    ring(0.804, 0.155, 0.1, 0.152, 0.166, 0.07, 0.17),
    ring(0.78, 0.24, 0.09, 0.166, 0.184, 0.1, 0.186),
    ring(0.732, 0.316, 0.083, 0.204, 0.224, 0.13, 0.214),
    ring(0.665, 0.374, 0.078, 0.258, 0.284, 0.16, 0.246),
    ring(0.575, 0.416, 0.074, 0.328, 0.352, 0.18, 0.278),
    ring(wz, 0.424, 0.074, 0.35, 0.378, 0.19, 0.298),
    ring(0.375, 0.414, 0.073, 0.326, 0.354, 0.2, 0.308),
    ring(0.275, 0.376, 0.071, 0.276, 0.306, 0.21, 0.314),
    ring(0.15, 0.354, 0.07, 0.252, 0.284, 0.22, 0.318),
    ring(0, 0.348, 0.07, 0.25, 0.286, 0.23, 0.322),
    ring(-0.14, 0.354, 0.071, 0.264, 0.302, 0.23, 0.328),
    ring(-0.265, 0.38, 0.072, 0.308, 0.346, 0.23, 0.336),
    ring(-0.375, 0.42, 0.074, 0.352, 0.392, 0.23, 0.346),
    ring(-wz, 0.43, 0.078, 0.368, 0.412, 0.23, 0.352),
    ring(-0.58, 0.42, 0.086, 0.35, 0.396, 0.22, 0.348),
    ring(-0.68, 0.376, 0.104, 0.31, 0.352, 0.2, 0.334),
    ring(-0.75, 0.33, 0.128, 0.276, 0.312, 0.17, 0.314),
    ring(tz, 0.276, 0.15, 0.246, 0.278, 0.13, 0.288),
  ], 4)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 6, 4)

  // The cabin: one drop of dark glass, with the painted spine over it from the bonnet to the tail.
  const glass = new Loft([
    drop(0.285, 0.16, 0.3, 0.318),
    drop(0.215, 0.216, 0.3, 0.368),
    drop(0.12, 0.254, 0.298, 0.43),
    drop(0.02, 0.27, 0.296, 0.478),
    drop(-0.09, 0.272, 0.296, 0.505),
    drop(-0.2, 0.264, 0.298, 0.508),
    drop(-0.32, 0.24, 0.304, 0.488),
    drop(-0.44, 0.2, 0.312, 0.45),
    drop(-0.56, 0.142, 0.316, 0.402),
    drop(-0.67, 0.07, 0.31, 0.35),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const over = (x: number, z: number) => glass.top(x, z, 1)
  const strip = (z0: number, z1: number, x0: (t: number) => number, x1: (t: number) => number, out: number, n = 18, m = 4) => {
    const grid: V3[][] = []
    for (let i = 0; i <= n; i++) {
      const t = i / n
      const z = z0 + (z1 - z0) * t
      const row: V3[] = []
      for (let j = 0; j <= m; j++) {
        const x = x0(t) + (x1(t) - x0(t)) * (j / m)
        row.push([x, Math.max(over(x, z), S.y(x, z)) + out, z])
      }
      grid.push(row)
    }
    return sheet(grid, [0, 1, 0])
  }
  const half = (t: number) => 0.024 + 0.03 * Math.sin(Math.PI * Math.min(1, t * 1.05)) ** 0.8
  k.add('paint', strip(0.3, -0.7, (t) => -half(t), half, 0.009, 24, 6))
  for (const sd of SIDES) {
    const edge: V3[] = []
    for (let i = 0; i <= 22; i++) {
      const t = i / 22
      const z = 0.3 - t
      const x = half(t) + 0.002
      edge.push([sd * x, Math.max(over(x, z), S.y(x, z)) + 0.006, z])
    }
    tube(k, BRASS, edge, 0.0042, 44, 6)
    // The hoop the windscreen stands in, and a brass bead where the glass meets the body.
    const hoop: V3[] = []
    for (let i = 0; i <= 10; i++) {
      const p = glass.near(0.115 - (i / 10) * 0.07).pts
      const q = 1 + (i / 10) * 4.7
      const a = Math.floor(q), f = q - a
      const b = p[Math.min(6, a + 1)]
      hoop.push([sd * (p[a][0] + (b[0] - p[a][0]) * f + 0.002), p[a][1] + (b[1] - p[a][1]) * f + 0.003, 0.115 - (i / 10) * 0.07])
    }
    tube(k, 'paint', hoop, 0.0085, 24, 7)
    const bead: V3[] = []
    for (let i = 0; i <= 26; i++) {
      const z = 0.278 - (i / 26) * 0.93
      const x = glass.near(z).pts[1][0] + 0.003
      bead.push([sd * x, S.y(x, z) + 0.002, z])
    }
    tube(k, BRASS, bead, 0.0048, 52, 6)
  }
  for (const sd of SIDES) h.seat(k, sd * 0.115, 0.16, -0.14, 0.14, 0.15)
  k.add('dash', rbox(0.42, 0.05, 0.08, 0.02), [0, 0.312, 0.09])
  for (const x of [-0.05, 0, 0.05]) {
    k.add(BRASS, new TorusGeometry(0.017, 0.003, 5, 16), [x, 0.33, 0.046], [-0.3, 0, 0])
    k.add('cream', disc(0.015, 14), [x, 0.33, 0.046], [-0.3, Math.PI, 0])
  }
  h.steering(k, 0.115, 0.322, 0.0)

  // Wheel wells, a round flare standing out over each tyre and a brass bead along its edge.
  const R = 0.18
  for (const zz of [wz, -wz]) {
    const x = wellX(S, zz, R)
    flatWell(k, S, zz, r - 0.004, R, r, x, 'black', 0.01)
    for (const sd of SIDES) {
      k.add('paint', new TorusGeometry(R + 0.007, 0.016, 8, 34, Math.PI * 1.04), [sd * (x - 0.004), r - 0.01, zz], [0, Math.PI / 2, 0], [1, 1, 1.9])
      k.add(BRASS, new TorusGeometry(R - 0.004, 0.0055, 6, 34, Math.PI * 1.04), [sd * (x + 0.016), r - 0.01, zz], [0, Math.PI / 2, 0])
    }
  }

  // The mask: two almond eyes swept back over the wings, each lit glass in a dark socket with a brass
  // rim, its upper edge a heavy brow that flicks out past the corner.
  if (!fit.hood) {
    const N = 24
    // Along the eye (t 0 at the nose, 1 at the temple) and across it (v -1 the lower lid, 1 the brow).
    const eye = (t: number, v: number, wide = 1): [number, number] => {
      const w = 0.047 * Math.sin(Math.PI * Math.min(1, Math.max(0, t)) ** 0.72) * wide * v
      return [0.052 + 0.272 * t - w * 0.62, 0.762 - 0.158 * t ** 1.35 - w * 0.78]
    }
    const on = ([x, z]: [number, number], sd: number, out: number): V3 => [sd * x, S.y(x, z) + out, z]
    for (const sd of SIDES) {
      const brow: V3[] = [], lid: V3[] = []
      for (let i = 0; i <= N; i++) {
        brow.push(on(eye((i / N) * 1.13, 1), sd, 0.009))
        lid.push(on(eye(i / N, -1), sd, 0.003))
      }
      tube(k, BRASS, brow, 0.0112, 44, 9)
      tube(k, BRASS, lid, 0.0062, 40, 7)
      k.add(BRASS, new SphereGeometry(0.0135, 12, 8), on(eye(0, 0), sd, 0.005))
      const patch = (t0: number, t1: number, wide: number, out: number) => {
        const grid: V3[][] = []
        for (let i = 0; i <= 20; i++) {
          const row: V3[] = []
          for (let j = 0; j <= 6; j++) {
            const s = i / 20
            row.push(on(eye(t0 + (t1 - t0) * s, -1 + j / 3, wide * (t0 === 0 ? 1 : Math.min(1, 6 * s, 6 * (1 - s)))), sd, out))
          }
          grid.push(row)
        }
        return sheet(grid, [0, 1, 0.4])
      }
      k.add('black', patch(0, 1, 1, 0.0025))
      k.add('lamp', patch(0.11, 0.92, 0.66, 0.0055))
    }
    // The jewel between the eyes, and three plumes of brass swept back from it over the bonnet.
    k.add('violet', new SphereGeometry(0.017, 14, 10), [0, S.y(0, 0.772) + 0.008, 0.772], [0, 0, 0], [1, 0.75, 1.5])
    k.add(BRASS, new TorusGeometry(0.018, 0.004, 6, 18), [0, S.y(0, 0.772) + 0.005, 0.772], [Math.PI / 2 - 0.4, 0, 0], [1, 1.4, 1])
    for (const [x, z, len, w] of [[0, 0.74, 0.44, 0.011], [0.05, 0.705, 0.25, 0.008], [-0.05, 0.705, 0.25, 0.008]] as const) {
      const pts: V3[][] = []
      for (let i = 0; i <= 14; i++) {
        const t = i / 14
        const zz = z - len * t
        const xx = x * (1 + t * 1.3)
        const ww = w * Math.sin(Math.PI * Math.min(1, 0.12 + t * 0.88)) + 0.0008
        pts.push([[xx - ww, S.y(xx - ww, zz) + 0.001, zz], [xx, S.y(xx, zz) + 0.009 * (1 - t * 0.6), zz], [xx + ww, S.y(xx + ww, zz) + 0.001, zz]])
      }
      k.add(BRASS, sheet(pts, [0, 1, 0]))
    }
    // Louvres either side of the bonnet.
    for (const sd of SIDES) for (let i = 0; i < 6; i++) k.add('black', decal(S, [[sd * 0.115, 0.44 - i * 0.022], [sd * 0.18, 0.432 - i * 0.022], [sd * 0.18, 0.422 - i * 0.022], [sd * 0.115, 0.43 - i * 0.022]], 0.0024, 3))
  }
  // The mouth: a dark slot barred with brass, and a brass lip under it.
  k.add(BRASS, rbox(0.172, 0.05, 0.02, 0.022), [0, 0.137, 0.81])
  k.add('black', rbox(0.156, 0.035, 0.02, 0.016), [0, 0.137, 0.8125])
  for (let i = -4; i <= 4; i++) k.add(BRASS, new CylinderGeometry(0.0026, 0.0026, 0.034, 6), [i * 0.0165, 0.137, 0.824])
  if (!fit.kit) tube(k, BRASS, [[-0.3, 0.1, 0.715], [-0.17, 0.092, 0.784], [0, 0.092, 0.82], [0.17, 0.092, 0.784], [0.3, 0.1, 0.715]], 0.0085, 30, 7)

  for (const sd of SIDES) {
    // The brass blade from wing to wing, and the running board tube along the sill.
    const at: V3[] = [], tall: number[] = []
    for (let i = 0; i <= 20; i++) {
      const t = i / 20
      const z = 0.285 - t * 0.57
      at.push([sd * (S.side(z) - 0.001), 0.206 + 0.012 * t, z])
      tall.push(0.007 + 0.017 * Math.sin(Math.PI * t) ** 0.7)
    }
    k.add(BRASS, blade(at, tall, 0.011, sd))
    if (!fit.exhaust) {
      const x = sd * (S.side(0) + 0.012)
      tube(k, BRASS, [[x - sd * 0.02, 0.1, 0.27], [x, 0.092, 0.2], [x, 0.09, 0], [x, 0.092, -0.2], [x - sd * 0.02, 0.1, -0.27]], 0.0185, 26, 10)
      for (const z of [0.12, 0, -0.12]) k.add('black', new TorusGeometry(0.019, 0.0026, 5, 16), [x, 0.0905, z])
    }
    // The door: its two cuts and a flush brass handle, and plinth 17's roundel.
    for (const z of [0.185, -0.17]) S.wall('dark', plane(0.0042, 0.15), sd, z, 0.176, 0.0026)
    S.wall(BRASS, rbox(0.046, 0.009, 0.01, 0.004), sd, -0.125, 0.25, 0.003)
    const mid = 0.012, up = 0.182
    S.wall(BRASS, new CylinderGeometry(0.069, 0.069, 0.012, 34).rotateX(Math.PI / 2), sd, mid, up, 0.009)
    S.wall('cream', disc(0.0615, 34), sd, mid, up, 0.0158)
    for (const [x, y, w, hh, turn] of SEVENTEEN) {
      const g = box(w * 0.043, hh * 0.043, 0.003)
      g.rotateZ(turn)
      g.translate(x * 0.043, y * 0.043, 0)
      // (Drawn to read from outside on both sides: the left side's copy is flipped back.)
      k.add('black', g, [sd * (S.side(mid) + 0.017), up, mid], [0, sd * Math.PI / 2, 0])
    }
    // A teardrop mirror on a brass stalk.
    const root: V3 = [sd * 0.3, S.y(0.3, 0.13), 0.13]
    tube(k, BRASS, [root, [sd * 0.335, root[1] + 0.034, 0.128], [sd * 0.368, root[1] + 0.052, 0.12]], 0.0052, 10, 6)
    k.add('paint', new SphereGeometry(0.03, 16, 10), [sd * 0.386, root[1] + 0.057, 0.13], [0, 0, 0], [1.05, 0.68, 1.35])
    k.add('chrome', disc(0.024, 16), [sd * 0.386, root[1] + 0.057, 0.0945], [0, Math.PI, 0], [1.05, 0.68, 1])
  }

  // The tail: a fan of seven red plumes in brass, a blade of a spoiler over them, two pipes under.
  k.add('black', rbox(0.5, 0.1, 0.012, 0.03), [0, 0.216, tz - 0.001])
  for (let i = -3; i <= 3; i++) {
    const a = Math.abs(i)
    const at: V3 = [i * 0.062, 0.222 - a * 0.004, tz - 0.008]
    const roll = i * 0.17
    k.add(BRASS, rbox(0.036, 0.1 - a * 0.009, 0.014, 0.016), at, [0, 0, roll])
    k.add('tail', rbox(0.024, 0.086 - a * 0.009, 0.014, 0.0115), [at[0], at[1], at[2] - 0.004], [0, 0, roll])
  }
  if (!fit.spoiler) {
    const grid: V3[][] = [], under: V3[][] = []
    for (let i = 0; i <= 20; i++) {
      const x = -0.33 + i * 0.033
      const c = 1 - (x / 0.33) ** 2
      const y = 0.392 + 0.012 * c
      const back = -0.775 - 0.052 * c, front = -0.722 + 0.012 * c
      grid.push([[x, y, front], [x, y + 0.011 * (0.4 + c * 0.6), (front + back) / 2], [x, y + 0.012, back]])
      under.push([[x, y, front], [x, y - 0.001, (front + back) / 2], [x, y + 0.012, back]])
    }
    k.add(BRASS, sheet(grid, [0, 1, 0]))
    k.add(BRASS, sheet(under, [0, -1, 0]))
    for (const sd of SIDES) tube(k, BRASS, [[sd * 0.2, S.y(0.2, -0.7) - 0.004, -0.7], [sd * 0.205, 0.37, -0.725], [sd * 0.21, 0.398, -0.76]], 0.0062, 10, 7)
  }
  if (!fit.kit) {
    tube(k, BRASS, [[-0.33, 0.15, tz + 0.05], [-0.27, 0.148, tz - 0.012], [0, 0.146, tz - 0.026], [0.27, 0.148, tz - 0.012], [0.33, 0.15, tz + 0.05]], 0.0082, 30, 7)
    k.add('black', rbox(0.13, 0.044, 0.008, 0.005), [0, 0.126, tz - 0.03])
    k.add('cream', box(0.118, 0.033, 0.003), [0, 0.126, tz - 0.0345])
    for (let i = 0; i < 5; i++) k.add('violet', box(0.012, 0.02, 0.002), [-0.04 + i * 0.02, 0.126, tz - 0.0365])
  }
  for (const sd of SIDES) {
    k.add(BRASS, new CylinderGeometry(0.023, 0.019, 0.07, 18), [sd * 0.16, 0.108, tz + 0.012], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.0165, 16), [sd * 0.16, 0.108, tz - 0.0236], [0, Math.PI, 0])
  }

  // Stripes (only when painted on) down the bonnet.
  for (const sd of SIDES) k.add('stripe', decal(S, [[sd * 0.075, 0.66], [sd * 0.105, 0.66], [sd * 0.105, 0.3], [sd * 0.075, 0.3]], 0.004, 10))
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
