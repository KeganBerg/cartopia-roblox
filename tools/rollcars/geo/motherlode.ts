import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry, type BufferGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, box, disc, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, beam, brakes, cabin, dome, oval, rbox, sheet, stripes, tube, type V3 } from './kit'

// The Motherlode: Canary Deep's prize (Roblox only, Kegan's approved plan 2026-12-28). Birdie
// Pettibone's 1928 record car, hidden in the mine she dug it out of: a low copper torpedo hammered
// from boiler plate and riveted, four clamshell fenders, a brass-barred oval mouth between two miner's
// lanterns, six pipes a side, a bubble over the cockpit, and, after a hundred years under the
// mountain, crystal grown up through her back. Our own drawing; the names are invented.

export const MOTHERLODE = { len: 1.62, wid: 0.92, wheel: 0.182 }

// Brass is the kit's 'waffle' colour; the crystal is 'violet' (it glows) and 'pink'.
const BRASS: Part = 'waffle'

// Facets, not a smooth round: every face flat.
const flat = (g: BufferGeometry) => {
  const n = g.index ? g.toNonIndexed() : g
  n.computeVertexNormals()
  return n
}
// A crystal: a six-sided shaft, a little wider at its shoulder, cut to a point.
function crystal(k: Kit, part: Part, at: V3, l: number, w: number, turn: V3) {
  const g = flat(new CylinderGeometry(w, w * 0.78, l * 0.72, 6, 1)).translate(0, l * 0.36, 0)
  const tip = flat(new ConeGeometry(w, l * 0.3, 6, 1)).translate(0, l * 0.72 + l * 0.15, 0)
  k.add(part, g, at, turn)
  k.add(part, tip, at, turn)
}

// Painted numerals: straight strokes on a grid 2 wide and 4 high.
const STROKES: Record<string, [number, number, number, number][]> = {
  '2': [[0, 4, 2, 4], [2, 4, 2, 2], [0, 2, 2, 2], [0, 2, 0, 0], [0, 0, 2, 0]],
  '8': [[0, 0, 0, 4], [2, 0, 2, 4], [0, 0, 2, 0], [0, 2, 2, 2], [0, 4, 2, 4]],
}

export function motherlodeGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MOTHERLODE.wheel
  const wz = MOTHERLODE.len * 0.33
  const fz = 0.74
  const tz = -0.82

  // The torpedo: a blunt round nose, fullest at the cockpit, drawn out to a point behind.
  const ring = (z: number, w: number, yc: number, hh: number) => oval(z, w, yc, hh)
  const body = new Loft([
    ring(fz, 0.135, 0.3, 0.118),
    ring(0.715, 0.158, 0.301, 0.139),
    ring(0.66, 0.176, 0.302, 0.153),
    ring(0.5, 0.194, 0.305, 0.166),
    ring(0.3, 0.212, 0.308, 0.176),
    ring(0.12, 0.23, 0.308, 0.182),
    ring(-0.06, 0.244, 0.305, 0.183),
    ring(-0.24, 0.246, 0.302, 0.18),
    ring(-0.42, 0.226, 0.302, 0.17),
    ring(-0.58, 0.18, 0.306, 0.142),
    ring(-0.72, 0.108, 0.314, 0.092),
    ring(tz, 0.03, 0.322, 0.026),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)
  // (Half-width and half-height there, to lay bands and rivets on.)
  const at = (z: number) => {
    const p = body.near(z).pts
    let w = 0, y0 = 9, y1 = -9
    for (const [x, y] of p) { w = Math.max(w, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y) }
    return { w, yc: (y0 + y1) / 2, h: (y1 - y0) / 2 }
  }
  // A point round the body at angle a (0 at its side, a quarter turn at the top), `out` proud of
  // it: where a ray at that angle meets the body's real outline there, not a smooth oval's.
  const round = (z: number, a: number, out = 0): V3 => {
    const q = at(z)
    const dx = Math.abs(Math.cos(a)) * q.w, dy = Math.sin(a) * q.h
    const p = body.near(z).pts
    let t = 1
    for (let i = 0; i + 1 < p.length; i++) {
      const [ax, ay] = p[i], [bx, by] = p[i + 1]
      const ex = bx - ax, ey = by - ay
      const det = dx * ey - dy * ex
      if (Math.abs(det) < 1e-9) continue
      const u = (ax * dy - (ay - q.yc) * dx) / det
      const s = (ax * ey - (ay - q.yc) * ex) / det
      if (u >= -1e-6 && u <= 1 + 1e-6 && s > 0) t = s
    }
    const l = Math.hypot(dx, dy)
    const k0 = t + out / l
    return [Math.sign(Math.cos(a)) * dx * k0, q.yc + dy * k0, z]
  }

  // Boiler bands, each with its row of rivets; the two by the cockpit are brass.
  const band = (z: number, part: Part, t: number, from: number, to: number) => {
    const grid: V3[][] = []
    const n = 40
    for (let i = 0; i <= n; i++) {
      const a = from + ((to - from) * i) / n
      grid.push([round(z + t, a, 0.005), round(z, a, 0.0085), round(z - t, a, 0.005)])
    }
    // (In two halves, each facing the way it lies.)
    k.add(part, sheet(grid.slice(0, n / 2 + 1), [1, 0.4, 0]))
    k.add(part, sheet(grid.slice(n / 2), [-1, 0.4, 0]))
  }
  const rivets = (z: number, n: number, from: number, to: number, part: Part = BRASS) => {
    for (let i = 0; i <= n; i++) {
      const p = round(z, from + ((to - from) * i) / n, 0.0085)
      k.add(part, new SphereGeometry(0.0056, 6, 4), p)
    }
  }
  const LOW = -0.35, HIGH = Math.PI + 0.35
  for (const z of [0.62, 0.17, -0.5]) {
    band(z, 'black', 0.016, LOW, HIGH)
    rivets(z, 17, LOW, HIGH)
  }
  band(-0.36, BRASS, 0.011, LOW, HIGH)
  // Leather bonnet straps with brass buckles.
  if (!fit.hood) for (const z of [0.5, 0.3]) {
    band(z, 'black', 0.01, 0.1, Math.PI - 0.1)
    for (const sd of SIDES) {
      const p = round(z, sd > 0 ? 0.55 : Math.PI - 0.55, 0.012)
      k.add(BRASS, rbox(0.012, 0.03, 0.03, 0.004), p, [0, 0, sd * 0.55])
    }
  }
  // Louvres down both sides of the bonnet, and a brass hinge along its spine.
  if (!fit.hood) {
    for (const sd of SIDES) for (let i = 0; i < 7; i++) {
      const z = 0.465 - i * 0.022
      for (const a0 of [0.98]) {
        const a = sd > 0 ? a0 : Math.PI - a0
        const p = round(z, a, 0.002)
        k.add('black', rbox(0.07, 0.007, 0.01, 0.002), p, [0, 0, sd * (a0 - Math.PI / 2)])
      }
    }
    const p0 = round(0.6, Math.PI / 2, 0.004), p1 = round(0.19, Math.PI / 2, 0.004)
    beam(k, BRASS, p0, p1, 0.008)
  }

  // The mouth: a brass oval, dark inside, nine upright bars, the maker's bird on top.
  const mw = 0.128, mh = 0.112, my = 0.3
  k.add('black', disc(1, 30), [0, my, fz + 0.002], [0, 0, 0], [mw * 0.97, mh * 0.97, 1])
  k.add(BRASS, new TorusGeometry(1, 0.13, 8, 34), [0, my, fz + 0.004], [0, 0, 0], [mw, mh, 0.13])
  for (let i = -4; i <= 4; i++) {
    const x = i * 0.0255
    const half = mh * Math.sqrt(Math.max(0, 1 - (x / mw) ** 2)) * 0.94
    k.add(BRASS, rbox(0.0085, half * 2, 0.012, 0.003), [x, my, fz + 0.009 + 0.012 * (1 - Math.abs(i) / 4)])
  }
  k.add(BRASS, rbox(0.2, 0.01, 0.01, 0.003), [0, my, fz + 0.013])
  {
    // A brass canary for a mascot, singing: chest out, head up, beak open, wings folded, tail cocked.
    const y = my + mh + 0.04, z = fz - 0.012
    k.add(BRASS, new CylinderGeometry(0.01, 0.018, 0.022, 12), [0, y - 0.028, z])
    k.add(BRASS, new SphereGeometry(0.018, 14, 10), [0, y, z], [-0.55, 0, 0], [0.82, 0.9, 1.45])
    k.add(BRASS, new SphereGeometry(0.0125, 12, 9), [0, y + 0.024, z + 0.02])
    k.add('black', new ConeGeometry(0.0042, 0.016, 6), [0, y + 0.031, z + 0.034], [1.1, 0, 0])
    k.add('black', new ConeGeometry(0.0036, 0.012, 6), [0, y + 0.024, z + 0.034], [1.75, 0, 0])
    beam(k, BRASS, [0, y - 0.008, z - 0.018], [0, y - 0.03, z - 0.062], 0.014, 0.004)
    for (const sd of SIDES) {
      k.add('black', new SphereGeometry(0.0026, 6, 5), [sd * 0.0108, y + 0.027, z + 0.025])
      k.add(BRASS, new SphereGeometry(0.013, 10, 7), [sd * 0.0135, y - 0.001, z - 0.01], [-0.6, sd * 0.12, 0], [0.32, 0.8, 1.9])
    }
  }

  // The chassis: two riveted rails, an axle and a leaf spring at each end.
  for (const sd of SIDES) {
    k.add('black', rbox(0.045, 0.05, 1.36, 0.008), [sd * 0.17, 0.15, -0.02])
    for (let i = 0; i < 16; i++) k.add('chrome', new SphereGeometry(0.004, 6, 4), [sd * 0.194, 0.152, 0.6 - i * 0.083])
  }
  for (const zz of [wz, -wz]) {
    k.add('black', new CylinderGeometry(0.022, 0.022, 0.74, 12), [0, r, zz], [0, 0, Math.PI / 2])
    for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('dark', box(0.036, 0.007, 0.26 - i * 0.07), [sd * 0.255, r - 0.026 - i * 0.008, zz])
  }

  // The fenders: a deep clamshell over each wheel, crowned right across, its brass edge riveted.
  const R = 0.218
  const x0 = 0.262, x1 = 0.468
  const N = 6
  const across = (z: number, y: number, nz: number, ny: number, sd: number, lift = 0): V3[] => Array.from({ length: N + 1 }, (_, j) => {
    // (An arch across the tyre: its middle stands highest, both edges turn down round it.)
    const t = j / N
    const c = Math.sin(t * Math.PI) ** 0.62 * 0.034 - 0.012 + lift
    return [sd * (x0 + (x1 - x0) * t), y + ny * c, z + nz * c]
  })
  const fender = (zz: number, a0: number, a1: number, sd: number) => {
    const n = 26
    const top: V3[][] = [], under: V3[][] = [], rim: V3[] = [], inner: V3[] = []
    for (let i = 0; i <= n; i++) {
      const a = a0 + ((a1 - a0) * i) / n
      const c = Math.cos(a), s = Math.sin(a)
      // (Flicked out a little at each end.)
      const e = 0.018 * Math.max(0, Math.abs(i / n - 0.5) * 2 - 0.75) * 4
      const z = zz + c * (R + e), y = r + s * (R + e)
      top.push(across(z, y, c, s, sd))
      under.push(across(z, y, c, s, sd, -0.009))
      rim.push([sd * x1, y - s * 0.012, z - c * 0.012])
      inner.push([sd * x0, y - s * 0.012, z - c * 0.012])
      if (i % 3 === 1) k.add(BRASS, new SphereGeometry(0.0052, 6, 4), [sd * (x1 - 0.012), y + s * 0.0095, z + c * 0.0095])
    }
    // (Turned to face out from the wheel all the way round: its middle's way out is within a quarter turn of both ends.)
    const mid = (a0 + a1) / 2
    k.add('paint', sheet(top, [0, Math.sin(mid), Math.cos(mid)]))
    k.add('black', sheet(under, [0, -Math.sin(mid), -Math.cos(mid)]))
    tube(k, BRASS, rim, 0.0065, 30, 6)
    tube(k, BRASS, inner, 0.005, 26, 5)
    // Two iron stays to the chassis.
    for (const a of [a0 + 0.5, a1 - 0.5]) beam(k, 'black', [sd * x0, r + Math.sin(a) * R, zz + Math.cos(a) * R], [sd * 0.2, 0.18, zz + Math.cos(a) * 0.06], 0.012)
  }
  for (const sd of SIDES) {
    fender(wz, -0.12, Math.PI - 0.3, sd)
    fender(-wz, 0.3, Math.PI + 0.12, sd)
  }

  // Running boards of mine sleepers between them, iron-edged.
  for (const sd of SIDES) {
    k.add('wood', rbox(0.15, 0.02, 0.5, 0.005), [sd * 0.375, 0.15, 0])
    for (let i = 0; i < 2; i++) k.add('black', box(0.004, 0.003, 0.5), [sd * (0.35 + i * 0.05), 0.1615, 0])
    k.add('black', rbox(0.012, 0.03, 0.52, 0.004), [sd * 0.453, 0.149, 0])
    for (let i = 0; i < 7; i++) k.add(BRASS, new SphereGeometry(0.005, 6, 4), [sd * 0.4595, 0.152, 0.225 - i * 0.075])
    for (const z of [0.17, -0.17]) k.add('black', box(0.2, 0.014, 0.03), [sd * 0.28, 0.136, z])
  }

  // Six pipes a side, out of the bonnet and down into one long silencer.
  if (!fit.exhaust) for (const sd of SIDES) {
    for (let i = 0; i < 6; i++) {
      const z = 0.445 - i * 0.05
      const w = at(z).w
      tube(k, 'chrome', [[sd * (w - 0.012), 0.3, z], [sd * (w + 0.035), 0.29, z - 0.008], [sd * (w + 0.05), 0.24, z - 0.04], [sd * 0.292, 0.205, z - 0.085]], 0.0125, 12, 8)
      k.add(BRASS, new TorusGeometry(0.0155, 0.0036, 5, 14), [sd * (w + 0.004), 0.3, z], [0, Math.PI / 2, 0])
    }
    k.add('chrome', new CylinderGeometry(0.027, 0.027, 0.56, 18), [sd * 0.294, 0.2, 0.05], [Math.PI / 2, 0, 0])
    for (const z of [0.325, 0.13, -0.06, -0.226]) k.add(BRASS, new TorusGeometry(0.028, 0.0042, 6, 20), [sd * 0.294, 0.2, z])
    tube(k, 'chrome', [[sd * 0.294, 0.2, -0.22], [sd * 0.268, 0.21, -0.33], [sd * 0.235, 0.2, -0.5], [sd * 0.23, 0.19, -0.76]], 0.018, 20, 10)
    k.add('black', disc(0.014, 12), [sd * 0.23, 0.19, -0.7612], [0, Math.PI, 0])
    k.add(BRASS, new TorusGeometry(0.0185, 0.0038, 5, 16), [sd * 0.23, 0.19, -0.758])
  }

  // The lamps: two miner's lanterns, each on a brass arm beside the mouth.
  for (const sd of SIDES) {
    const x = sd * 0.235, y = 0.305, z = 0.7
    tube(k, BRASS, [[sd * 0.15, 0.24, z - 0.05], [sd * 0.2, 0.222, z - 0.02], [x, y - 0.07, z]], 0.011, 12, 7)
    k.add(BRASS, new CylinderGeometry(0.05, 0.057, 0.026, 18), [x, y - 0.056, z])
    k.add('black', new CylinderGeometry(0.046, 0.046, 0.008, 18), [x, y - 0.039, z])
    k.add('lamp', new CylinderGeometry(0.037, 0.037, 0.084, 18), [x, y + 0.004, z])
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + 0.52
      k.add(BRASS, new CylinderGeometry(0.0038, 0.0038, 0.088, 6), [x + Math.cos(a) * 0.043, y + 0.004, z + Math.sin(a) * 0.043])
    }
    k.add(BRASS, new TorusGeometry(0.043, 0.0032, 5, 20), [x, y + 0.004, z], [Math.PI / 2, 0, 0])
    k.add(BRASS, new CylinderGeometry(0.036, 0.055, 0.022, 18), [x, y + 0.057, z])
    k.add(BRASS, new CylinderGeometry(0.02, 0.034, 0.018, 16), [x, y + 0.076, z])
    k.add('black', new CylinderGeometry(0.0205, 0.0205, 0.006, 14), [x, y + 0.088, z])
    k.add(BRASS, new TorusGeometry(0.03, 0.0042, 6, 18, Math.PI), [x, y + 0.086, z])
  }

  // The cockpit: a seat sunk in the body under a brass-framed bubble, the bubble bolted to a wide
  // brass collar like a diving helmet's. (The collar also covers the corners of the square hole
  // the cabin's cut through, tools/interiors.)
  const cz = -0.11
  const sill = S.y(0, cz) + 0.006
  {
    const n = 40
    const grid: V3[][] = []
    for (let i = 0; i <= n; i++) {
      const a = (i / n) * Math.PI * 2
      const c = Math.cos(a), q = Math.sin(a)
      const foot = S.y(Math.abs(c) * 0.226, cz + q * 0.268) - 0.002
      grid.push([0, 0.35, 0.6, 0.78, 0.9, 1].map((t): V3 => [c * (0.153 + 0.073 * t), sill + (foot - sill) * t ** 3.6, cz + q * (0.176 + 0.092 * t)]))
      if (i < n && i % 2 === 0) k.add('chrome', new SphereGeometry(0.0062, 6, 4), [c * 0.183, sill + (foot - sill) * 0.41 ** 3.6 + 0.001, cz + q * 0.214])
    }
    k.add(BRASS, sheet(grid, [0, 1, 0]))
    tube(k, BRASS, grid.map((g) => [g[5][0], g[5][1] + 0.002, g[5][2]] as V3), 0.005, 60, 5)
  }
  cabin(k, h, { seatY: 0.47, seatZ: -0.17, dashZ: 0.02, dashY: 0.505, seats: 1, w: 0.12, back: 0.09 })
  dome(k, [0, sill - 0.006, cz], [0.151, 0.126, 0.174])
  k.add(BRASS, new TorusGeometry(1, 0.045, 7, 36), [0, sill + 0.001, cz], [Math.PI / 2, 0, 0], [0.157, 0.18, 0.17])
  for (const z of [0.0, -0.09]) {
    const k0 = Math.sqrt(Math.max(0, 1 - (z / 0.174) ** 2))
    k.add(BRASS, new TorusGeometry(1, 0.03, 5, 26, Math.PI), [0, sill - 0.004, cz + z], [0, 0, 0], [0.154 * k0, 0.129 * k0, 0.16])
  }
  beam(k, BRASS, [0, sill + 0.123, cz], [0, sill + 0.106, cz - 0.09], 0.007)

  // The number on both flanks: a cream roundel, 28.
  for (const sd of SIDES) {
    const z = -0.05, y = 0.33
    S.wall('black', disc(0.066, 28), sd, z, y, 0.006)
    S.wall('cream', disc(0.06, 28), sd, z, y, 0.0075)
    ;['2', '8'].forEach((c, i) => {
      const u = 0.0155
      for (const [xa, ya, xb, yb] of STROKES[c]) {
        const len = Math.hypot(xb - xa, yb - ya) * u + 0.008
        const dx = (i - 0.5) * 0.048 + ((xa + xb) / 2 - 1) * u * 0.95
        const dy = ((ya + yb) / 2 - 2) * u
        S.wall('black', box(0.0085, len, 0.003), sd, z - sd * dx, y + dy, 0.0085, Math.atan2(-(xb - xa), yb - ya))
      }
    })
  }

  // The crystal: grown up through her back, the copper split and curled round it, with a few shards
  // that found their way out by the bonnet and through a rear fender.
  const deck = (x: number, z: number) => S.y(Math.abs(x), z)
  const grow = (list: [Part, number, number, number, number, number, number][]) => {
    for (const [part, x, z, l, w, tx, tzz] of list) crystal(k, part, [x, deck(x, z) - 0.03, z], l, w, [tx, x * 9, tzz])
  }
  grow([
    ['violet', 0.0, -0.46, 0.31, 0.042, -0.38, 0.04],
    ['pink', 0.066, -0.42, 0.22, 0.032, -0.2, -0.42],
    ['pink', -0.07, -0.45, 0.24, 0.034, -0.34, 0.44],
    ['violet', 0.085, -0.52, 0.18, 0.027, -0.6, -0.72],
    ['violet', -0.092, -0.53, 0.16, 0.025, -0.52, 0.8],
    ['pink', 0.012, -0.57, 0.23, 0.031, -0.86, -0.1],
    ['violet', -0.03, -0.63, 0.15, 0.022, -1.12, 0.22],
    ['pink', 0.045, -0.64, 0.12, 0.018, -1.0, -0.4],
    ['pink', -0.03, -0.39, 0.13, 0.02, 0.18, 0.2],
    ['violet', 0.04, -0.385, 0.1, 0.017, 0.3, -0.25],
  ])
  for (let i = 0; i < 9; i++) {
    // (Torn copper round the hole.)
    const a = (i / 9) * Math.PI * 2 + 0.3
    const x = Math.cos(a) * 0.115, z = -0.5 + Math.sin(a) * 0.15
    k.add('paint', flat(new ConeGeometry(0.03, 0.05, 3)), [x, deck(x, z) + 0.008, z], [Math.sin(a) * 0.9, a, -Math.cos(a) * 0.9], [1, 1, 0.35])
  }
  for (const [part, sd, z, l, w, lean] of [['violet', 1, 0.235, 0.1, 0.017, -0.9], ['pink', 1, 0.205, 0.07, 0.013, -1.2], ['pink', -1, 0.12, 0.085, 0.015, 1.0]] as [Part, number, number, number, number, number][]) {
    const p = round(z, sd > 0 ? 0.75 : Math.PI - 0.75, -0.012)
    crystal(k, part, p, l, w, [0.1, 0, lean])
  }
  crystal(k, 'violet', [0.4, r + R + 0.01, -wz - 0.07], 0.1, 0.018, [-0.5, 0, -0.35])
  crystal(k, 'pink', [0.372, r + R + 0.012, -wz - 0.04], 0.075, 0.014, [-0.2, 0, 0.3])

  // The tail: two small red lanterns on brass arms, and a canary-yellow plate.
  for (const sd of SIDES) {
    const x = sd * 0.16, y = 0.3, z = -0.72
    beam(k, BRASS, [sd * 0.07, 0.29, -0.69], [x, y - 0.03, z], 0.01)
    k.add(BRASS, new CylinderGeometry(0.026, 0.029, 0.014, 14), [x, y - 0.028, z])
    k.add('tail', new CylinderGeometry(0.021, 0.021, 0.042, 14), [x, y, z])
    k.add(BRASS, new CylinderGeometry(0.014, 0.028, 0.02, 14), [x, y + 0.031, z])
    k.add(BRASS, new TorusGeometry(0.012, 0.0028, 5, 12, Math.PI), [x, y + 0.04, z])
  }
  if (!fit.kit) {
    // Bumpers: a length of mine rail at each end.
    for (const [z, y] of [[fz + 0.05, 0.15], [-0.79, 0.13]] as const) {
      k.add('chrome', rbox(0.44, 0.012, 0.03, 0.004), [0, y + 0.018, z])
      k.add('black', box(0.43, 0.03, 0.009), [0, y, z])
      k.add('black', rbox(0.44, 0.01, 0.042, 0.004), [0, y - 0.018, z])
      for (const sd of SIDES) k.add('black', box(0.03, 0.026, 0.12), [sd * 0.17, y, z - Math.sign(z) * 0.065])
    }
  }
  stripes(k, S, 0.58, 0.2, 0.05, 0.035, 8)
  brakes(k, h, 0.37, wz, r)
}
