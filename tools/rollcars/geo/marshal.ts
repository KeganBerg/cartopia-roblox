import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, flatWell, frame, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, flankX, sheet, tube, wellX, type V3 } from './kit'

// Grand Marshal: the City rank's prize (Roblox only, shared/TownRanks; the plan is Kegan's OK
// 2027-01-02, redrawn that day after Kegan found the first, an old-time car hung with bunting, too much like
// a toy). A modern state convertible for the head of the parade: one long clean body with a crisp
// shoulder running from lamp to lamp, a long level hood behind an upright chrome grille, slim lamps
// let into the corners, a raked wraparound windscreen and an open four-seat cabin sunk into the
// body, the back bench standing a little higher to wave from, then a long clean rear deck.
// Only the small pennants on its front wings say parade. Our own drawing; the name is invented.

export const MARSHAL = { len: 1.94, wid: 0.84, wheel: 0.165 }

// Half a ring at z: half width W, sill yb, shoulder ys, then in over the top: a point at (xr, yr),
// one at (xi, yi), and the middle at yc.
const ring = (z: number, W: number, yb: number, ys: number, xr: number, yr: number, xi: number, yi: number, yc: number, tub = false): Section => {
  const pts: Pt[] = [
    [0, yb], [W - 0.07, yb, true], [W - 0.016, yb + 0.03], [W, yb + 0.11], [W - 0.003, ys - 0.045], [W - 0.016, ys, true], [W - 0.05, ys + 0.006],
    [xr, yr, tub], [xi, yi, tub], [0, yc],
  ]
  return { z, pts }
}
const shut = (z: number, W: number, yb: number, ys: number, yc: number) => ring(z, W, yb, ys, W * 0.66, ys + (yc - ys) * 0.66, W * 0.34, ys + (yc - ys) * 0.9, yc)

export function marshalGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MARSHAL.wheel
  const wz = MARSHAL.len * 0.33
  const fz = 0.945
  const tz = -0.965
  const FLOOR = 0.15, RAIL = 0.298
  const open = (z: number, W: number, ys: number) => ring(z, W, 0.08, ys, RAIL, ys + 0.012, RAIL - 0.012, FLOOR, FLOOR, true)

  const loft = new Loft([
    shut(fz, 0.27, 0.11, 0.282, 0.296),
    shut(0.93, 0.318, 0.1, 0.29, 0.306),
    shut(0.895, 0.35, 0.09, 0.298, 0.316),
    shut(0.8, 0.374, 0.084, 0.31, 0.327),
    shut(wz, 0.384, 0.08, 0.32, 0.337),
    shut(0.46, 0.38, 0.08, 0.322, 0.345),
    shut(0.318, 0.374, 0.08, 0.32, 0.348),
    open(0.31, 0.374, 0.32),
    open(0.05, 0.37, 0.317),
    open(-0.22, 0.373, 0.318),
    open(-0.448, 0.385, 0.325),
    shut(-0.456, 0.385, 0.08, 0.325, 0.345),
    shut(-wz, 0.392, 0.08, 0.328, 0.342),
    shut(-0.8, 0.382, 0.088, 0.322, 0.334),
    shut(-0.9, 0.356, 0.1, 0.31, 0.322),
    shut(-0.945, 0.325, 0.115, 0.3, 0.312),
    shut(tz, 0.28, 0.13, 0.292, 0.302),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const P = (z: number, i: number) => loft.near(z).pts[i]

  // A panel let into the nose (dir 1) or tail (dir -1) round its corners: how far along the car the
  // skin is at each (x, y).
  const skinZ = (x: number, y: number, dir: 1 | -1) => {
    let a = dir > 0 ? fz : tz, b = a - dir * 0.3
    if (flankX(loft, a, y) >= x) return a
    for (let i = 0; i < 24; i++) { const m = (a + b) / 2; if (flankX(loft, m, y) >= x) b = m; else a = m }
    return b
  }
  const inlay = (part: Part, sd: number, x0: number, x1: number, y0: number, y1: number, dir: 1 | -1, out: number, rise = 0) => {
    const n = 12
    k.add(part, sheet(Array.from({ length: n + 1 }, (_, i) => {
      const u = i / n, x = x0 + (x1 - x0) * u
      return [y0, (y0 + y1) / 2, y1].map((y0r): V3 => {
        const y = y0r + rise * u
        return [sd * (x + out * u * 0.8), y, skinZ(x, y, dir) + dir * out]
      })
    }), [sd * 0.25, 0, dir]))
  }

  // ── The cabin, sunk into the body ──
  const t0 = 0.31, t1 = -0.45, mid = (t0 + t1) / 2, long = t0 - t1
  k.add('dash', box((RAIL - 0.014) * 2, 0.01, long - 0.004), [0, FLOOR + 0.006, mid])
  for (const sd of SIDES) {
    // Leather door cards with a wood cap and a chrome pull, and a padded leather roll along the rail.
    k.add('cabin', box(0.012, 0.15, long - 0.006), [sd * (RAIL - 0.017), 0.235, mid])
    k.add('wood', box(0.006, 0.022, long - 0.05), [sd * (RAIL - 0.025), 0.285, mid])
    for (const z of [0.1, -0.2]) k.add('chrome', rbox(0.006, 0.008, 0.06, 0.003), [sd * (RAIL - 0.029), 0.262, z])
  }
  k.add('cabin', box((RAIL - 0.014) * 2, 0.17, 0.012), [0, 0.245, t1 + 0.01])
  k.add('black', box((RAIL - 0.014) * 2, 0.15, 0.012), [0, 0.235, t0 - 0.01])
  // (The dash: a leather top, a full-width wood face, a wide screen.)
  k.add('dash', rbox((RAIL - 0.02) * 2, 0.05, 0.1, 0.02), [0, 0.296, 0.262])
  k.add('wood', box((RAIL - 0.03) * 2, 0.045, 0.006), [0, 0.264, 0.212])
  k.add('display', box(0.2, 0.034, 0.004), [0.06, 0.296, 0.209], [-0.15, 0, 0])
  h.steering(k, 0.14, 0.288, 0.16)
  for (const sd of SIDES) h.seat(k, sd * 0.14, 0.15, 0.03, 0.18, 0.16)
  k.add('wood', rbox(0.07, 0.07, 0.24, 0.015), [0, 0.19, 0.06])
  // The back bench: two deep chairs and an arm between them, higher than the front pair.
  for (const sd of SIDES) {
    k.add('cabin', rbox(0.22, 0.09, 0.2, 0.03), [sd * 0.145, 0.215, -0.31])
    for (let i = 0; i < 4; i++) k.add('cabin', rbox(0.052, 0.19, 0.05, 0.02), [sd * 0.145 + (i - 1.5) * 0.053, 0.3, -0.412], [-0.2, 0, 0])
    k.add('cabin', rbox(0.13, 0.045, 0.04, 0.018), [sd * 0.145, 0.405, -0.436], [-0.2, 0, 0])
  }
  k.add('wood', rbox(0.055, 0.03, 0.18, 0.01), [0, 0.275, -0.31])

  // A chrome line round the whole opening.
  {
    const pts: V3[] = []
    for (let i = 0; i <= 12; i++) { const z = 0.3 - (0.74 * i) / 12; pts.push([RAIL + 0.002, P(z, 7)[1] + 0.003, z]) }
    for (const sd of SIDES) tube(k, 'chrome', pts.map(([x, y, z]) => [sd * x, y, z] as V3), 0.005, 30, 6)
    tube(k, 'chrome', [[-RAIL, pts[12][1], -0.44], [-0.2, 0.344, -0.453], [0.2, 0.344, -0.453], [RAIL, pts[12][1], -0.44]], 0.005, 20, 6)
  }

  // The windscreen: one curved pane raked well back, in a slim bright frame on painted pillars.
  const glassAt = (u: number, v: number, out = 0): V3 => {
    const zb = 0.43 - 0.085 * u * u, zt = 0.225 - 0.06 * u * u
    const yb = S.y(Math.abs(0.315 * u), zb) - 0.003
    return [u * (0.315 - 0.05 * v), yb + (0.476 - yb) * v, zb + (zt - zb) * v + out]
  }
  const pane = (out: number) => Array.from({ length: 15 }, (_, i) => Array.from({ length: 5 }, (_, j) => glassAt(-1 + i / 7, j / 4, out)))
  k.add('glass', sheet(pane(0.002), [0, 0.6, 1]))
  k.add('glass', sheet(pane(-0.002), [0, -0.6, -1]))
  tube(k, 'chrome', Array.from({ length: 15 }, (_, i) => glassAt(-1 + i / 7, 1)), 0.0065, 28, 6)
  tube(k, 'black', Array.from({ length: 15 }, (_, i) => glassAt(-1 + i / 7, 0.01)), 0.006, 28, 6)
  for (const sd of SIDES) {
    tube(k, 'chrome', [0, 0.25, 0.5, 0.75, 1].map((v) => glassAt(sd, v)), 0.0075, 12, 6)
    // (Door mirrors: a slim stalk off the door, a smooth painted shell, the glass facing back.)
    beam(k, 'paint', [sd * 0.35, 0.326, 0.262], [sd * 0.392, 0.358, 0.262], 0.012, 0.022)
    k.add('paint', new SphereGeometry(1, 16, 10), [sd * 0.41, 0.37, 0.262], [0, 0, 0], [0.036, 0.021, 0.024])
    k.add('chrome', box(0.044, 0.022, 0.003), [sd * 0.41, 0.37, 0.2425])
  }

  // ── Wheels' openings ──
  const R = 0.186
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // ── The sides ── one bright line along the shoulder, lamp to lamp; two doors a side, hung at the
  // outer ends; flush handles side by side; a bright sill.
  for (const sd of SIDES) {
    const line: V3[] = []
    for (let i = 0; i <= 30; i++) { const z = 0.86 - (1.72 * i) / 30, p = P(z, 5); line.push([sd * (p[0] + 0.002), p[1] - 0.001, z]) }
    tube(k, 'chrome', line, 0.0042, 60, 5)
    for (const z of [0.365, -0.02, -0.4]) S.wall('dark', plane(0.0035, 0.19), sd, z, 0.212, 0.002)
    for (const z of [0.022, -0.062]) S.wall('chrome', rbox(0.046, 0.009, 0.006, 0.003), sd, z, 0.282, 0.003)
    if (!fit.kit) {
      k.add('black', rbox(0.014, 0.028, wz * 2 - R * 2.06, 0.006), [sd * (S.side(0) - 0.006), 0.096, 0])
      k.add('chrome', rbox(0.006, 0.007, wz * 2 - R * 2.06, 0.003), [sd * (S.side(0) + 0.002), 0.114, 0])
    }
    // (A slim bright vent behind the front wheel.)
    S.wall('black', rbox(0.014, 0.07, 0.004, 0.002), sd, 0.418, 0.235, 0.002)
    S.wall('chrome', rbox(0.005, 0.076, 0.006, 0.002), sd, 0.408, 0.235, 0.003)
  }

  // ── The hood ── its shut lines and a fine bright spine to a small city badge.
  for (const sd of SIDES) tube(k, 'dark', Array.from({ length: 12 }, (_, i) => { const z = 0.9 - i * 0.041, x = 0.2 + i * 0.0062; return [sd * x, S.y(x, z) + 0.0005, z] as V3 }), 0.002, 22, 4)
  if (!fit.hood) {
    tube(k, 'chrome', Array.from({ length: 12 }, (_, i) => { const z = 0.925 - i * 0.041; return [0, S.y(0, z) + 0.0015, z] as V3 }), 0.0035, 22, 5)
k.add('chrome', new SphereGeometry(1, 14, 8), [0, S.y(0, 0.925) + 0.003, 0.92], [0, 0, 0], [0.011, 0.006, 0.02])
  }

  // ── The face ── an upright grille of fine bars in a heavy bright frame, slim lamps let into the
  // corners, a dark lower mouth with a bright blade.
  const g: [number, number][] = [[-0.098, 0], [0.098, 0], [0.104, 0.118], [0.09, 0.138], [0, 0.146], [-0.09, 0.138], [-0.104, 0.118]]
  const gi = g.map(([x, y]) => [x * 0.89, 0.071 + (y - 0.071) * 0.86] as [number, number])
  k.add('chrome', frame(g, gi, 0.02), [0, 0.15, fz - 0.002])
  k.add('black', poly(gi), [0, 0.15, fz + 0.003])
  for (let i = -8; i <= 8; i++) k.add('chrome', box(0.0042, 0.118 - Math.abs(i) * 0.0008, 0.008), [i * 0.0102, 0.2205, fz + 0.008])
  for (const sd of SIDES) {
    inlay('black', sd, 0.125, 0.342, 0.222, 0.268, 1, 0.002, 0.004)
    inlay('lamp', sd, 0.135, 0.338, 0.256, 0.264, 1, 0.0045, 0.004)
    for (const [a, b] of [[0.14, 0.19], [0.2, 0.25]]) inlay('chrome', sd, a, b, 0.227, 0.25, 1, 0.004, 0.001)
    for (const [a, b] of [[0.145, 0.185], [0.205, 0.245]]) inlay('lamp', sd, a, b, 0.23, 0.247, 1, 0.006, 0.001)
    if (!fit.kit) {
      inlay('black', sd, 0, 0.3, 0.114, 0.14, 1, 0.003)
      inlay('chrome', sd, 0, 0.31, 0.141, 0.146, 1, 0.006)
    }
  }
  k.add('chrome', rbox(0.11, 0.026, 0.004, 0.003), [0, 0.127, fz + 0.007])

  // ── The tail ── one slim lamp right across, a bright strip under it, the plate and two pipes.
  for (const sd of SIDES) {
    inlay('black', sd, 0, 0.338, 0.246, 0.276, -1, 0.002)
    inlay('tail', sd, 0, 0.334, 0.262, 0.271, -1, 0.0045)
    inlay('tail', sd, 0.18, 0.33, 0.25, 0.257, -1, 0.0045)
    inlay('chrome', sd, 0, 0.3, 0.234, 0.239, -1, 0.004)
    if (!fit.kit) inlay('black', sd, 0, 0.29, 0.132, 0.16, -1, 0.003)
    if (!fit.exhaust) {
      k.add('chrome', rbox(0.07, 0.026, 0.03, 0.01), [sd * 0.19, 0.145, tz - 0.006])
      k.add('black', rbox(0.058, 0.016, 0.004, 0.006), [sd * 0.19, 0.145, tz - 0.0215])
    }
  }
  k.add('chrome', rbox(0.13, 0.04, 0.004, 0.004), [0, 0.2, tz - 0.003])
  for (const sd of SIDES) tube(k, 'dark', Array.from({ length: 8 }, (_, i) => { const z = -0.6 - i * 0.046; return [sd * 0.25, S.y(0.25, z) + 0.0005, z] as V3 }), 0.002, 14, 4)

  // ── The pennants ── one on each front wing, small, on a bright staff.
  for (const sd of SIDES) {
    const x = sd * 0.325, z0 = 0.86, y0 = S.y(0.325, z0), top = y0 + 0.115
    k.add('chrome', new CylinderGeometry(0.005, 0.008, 0.012, 10), [x, y0 + 0.004, z0])
    beam(k, 'chrome', [x, y0, z0], [x, top, z0], 0.0035)
    k.add('chrome', new SphereGeometry(0.006, 8, 6), [x, top + 0.003, z0])
    for (const face of [1, -1] as const) {
      const cloth = Array.from({ length: 9 }, (_, i) => {
        const u = i / 8, wave = Math.sin(u * Math.PI * 1.8) * 0.007 * (0.3 + u)
        return [0, 1].map((v): V3 => [x + wave + face * 0.0008, top - 0.004 - u * 0.008 - v * (0.05 - u * 0.022), z0 - 0.002 - u * 0.1])
      })
      k.add('scarlet', sheet(cloth, [face, 0, 0]))
    }
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
