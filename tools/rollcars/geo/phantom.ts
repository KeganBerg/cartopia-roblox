import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, sheet, tube, wellX, type V3 } from './kit'

// Midway Phantom: Hollow Pines Funland's prize (Roblox only), a carnival hot rod that never
// left the midway when the park shut in 1987. A low, chopped roadster: a narrow nose with a tall
// chrome grille shell, a bare engine with a chrome blower and bug-catcher scoop and zoomie
// headers, the front wheels out in the open under cycle fenders on a dropped beam axle, and fat
// pontoon fenders over the back tyres. Over the open cockpit stands a circus tent top: red and
// cream gores rising to a peak on candy-striped poles, a scalloped valance round its edge, a
// pennant on top and a "PHANTOM" ticket-booth marquee over the windscreen. Rows of warm marquee
// bulbs run down the flanks, over the fenders and round the tent's eaves; gold pinstripe scrolls,
// a star medallion on each door and a little ghost on the tail. Our own drawing; the name is
// invented.

export const PHANTOM = { len: 1.5, wid: 0.8, wheel: 0.15 }

// A five-pointed star, its points ro out and its waist ri, as a 2D outline.
const star = (ro: number, ri: number): [number, number][] =>
  Array.from({ length: 10 }, (_, i) => {
    const a = Math.PI / 2 + (i * Math.PI) / 5
    const rr = i % 2 ? ri : ro
    return [Math.cos(a) * rr, Math.sin(a) * rr]
  })

// Letters for the marquee, as strokes on a grid 2 wide and 4 high.
const LETTERS: Record<string, [number, number, number, number][]> = {
  P: [[0, 0, 0, 4], [0, 4, 2, 4], [2, 4, 2, 2], [2, 2, 0, 2]],
  H: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 2, 2, 2]],
  A: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 4, 2, 4], [0, 2, 2, 2]],
  N: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 4, 2, 0]],
  T: [[1, 0, 1, 4], [0, 4, 2, 4]],
  O: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 0, 2, 0], [0, 4, 2, 4]],
  M: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 4, 1, 2], [1, 2, 2, 4]],
}

export function phantomGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PHANTOM.wheel
  const wz = PHANTOM.len * 0.33
  const fz = 0.74
  const tz = -0.74
  const wx = PHANTOM.wid / 2 - 0.02

  // Body: a slim nose under the engine (the front wheels stand clear of it), a cowl rising to
  // the tub, an open cockpit sunk into it, and a rounded rear deck.
  const body = new Loft([
    bodyRing(fz, 0.11, 0.1, 0.165, 0.185, 0.04, 0.188, true),
    bodyRing(0.7, 0.135, 0.095, 0.185, 0.205, 0.06, 0.208, true),
    bodyRing(0.6, 0.148, 0.09, 0.195, 0.212, 0.07, 0.214, true),
    bodyRing(0.38, 0.152, 0.09, 0.196, 0.214, 0.07, 0.216, true),
    bodyRing(0.31, 0.2, 0.088, 0.235, 0.262, 0.12, 0.27, true),
    bodyRing(0.24, 0.262, 0.086, 0.262, 0.292, 0.18, 0.304, true),
    bodyRing(0.19, 0.278, 0.085, 0.27, 0.3, 0.2, 0.31, true),
    bodyRing(0.14, 0.284, 0.085, 0.27, 0.3, 0.2, 0.212, true),
    bodyRing(-0.1, 0.288, 0.085, 0.27, 0.3, 0.2, 0.208, true),
    bodyRing(-0.36, 0.288, 0.085, 0.27, 0.3, 0.2, 0.212, true),
    bodyRing(-0.42, 0.285, 0.086, 0.27, 0.298, 0.2, 0.306, true),
    bodyRing(-0.6, 0.272, 0.09, 0.262, 0.29, 0.18, 0.3, true),
    bodyRing(-0.7, 0.245, 0.1, 0.245, 0.27, 0.16, 0.28, true),
    bodyRing(tz, 0.215, 0.11, 0.228, 0.25, 0.14, 0.258, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A marquee bulb: a warm amber ball in a chrome socket, its socket square to the direction
  // it faces (n: a unit vector out of the body).
  const bulb = (p: V3, n: V3 = [0, 1, 0], br = 0.0085) => {
    const turn: V3 = n[1] !== 0 ? [0, 0, 0] : n[0] !== 0 ? [0, 0, Math.PI / 2] : [Math.PI / 2, 0, 0]
    k.add('chrome', new CylinderGeometry(br * 1.35, br * 1.35, 0.005, 6), [p[0] - n[0] * br * 0.5, p[1] - n[1] * br * 0.5, p[2] - n[2] * br * 0.5], turn)
    k.add('amber', new SphereGeometry(br, 6, 4), [p[0] + n[0] * br * 0.4, p[1] + n[1] * br * 0.4, p[2] + n[2] * br * 0.4])
  }

  // Wheel wells behind the back tyres (the front ones stand out in the open).
  const R = 0.18
  flatWell(k, S, -wz, r - 0.004, R, r, wellX(S, -wz, R))

  // Rear pontoon fenders: fat, round shells over the big back tyres, each with a black skirt
  // inside, a chrome bead on its edge and a row of bulbs over its crown.
  const half = (ri: number, ro: number, drop = 0, seg = 16): [number, number][] => {
    const out: [number, number][] = []
    const at = (i: number) => -drop + (i / seg) * (Math.PI + 2 * drop)
    for (let i = 0; i <= seg; i++) out.push([Math.cos(at(i)) * ro, Math.sin(at(i)) * ro])
    for (let i = seg; i >= 0; i--) out.push([Math.cos(at(i)) * ri, Math.sin(at(i)) * ri])
    return out
  }
  const rIn = r + 0.022
  const rOut = r + 0.045
  for (const sd of SIDES) {
    const x0 = 0.25
    const x1 = 0.485
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(rIn, rOut, -0.02), x1 - x0), [sd * mid, r, -wz], [0, Math.PI / 2, 0])
    k.add('black', slab(half(rIn - 0.006, rIn + 0.001, -0.02), x1 - x0 - 0.012), [sd * (mid + 0.002), r, -wz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(half(rIn - 0.004, rIn + 0.012, 0.0), 0.006), [sd * (x1 + 0.002), r, -wz], [0, Math.PI / 2, 0])
    // A gold pinstripe round the fender's face, inside the bead.
    k.add('amber', slab(half(rOut - 0.012, rOut - 0.008, -0.1), 0.004), [sd * (x1 + 0.002), r, -wz], [0, Math.PI / 2, 0])
    for (let i = 0; i < 7; i++) {
      const a = 0.45 + (i / 6) * (Math.PI - 0.9)
      const n: V3 = [0, Math.sin(a), Math.cos(a)]
      const p: V3 = [sd * (x1 - 0.045), r + Math.sin(a) * (rOut + 0.002), -wz + Math.cos(a) * (rOut + 0.002)]
      k.add('chrome', new CylinderGeometry(0.0115, 0.0115, 0.005, 6), p, [-(Math.PI / 2 - a), 0, 0])
      k.add('amber', new SphereGeometry(0.0085, 6, 4), [p[0], p[1] + n[1] * 0.004, p[2] + n[2] * 0.004])
    }
  }

  // Front: cycle fenders over the open tyres on chrome stays, a chrome dropped beam axle with
  // hairpin radius rods back to the frame, and a shock on each side.
  for (const sd of SIDES) {
    const x0 = wx - 0.09
    const x1 = wx + 0.09
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(r + 0.02, r + 0.034, -0.32), x1 - x0), [sd * mid, r, wz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(half(r + 0.018, r + 0.036, -0.34), 0.005), [sd * (x1 + 0.001), r, wz], [0, Math.PI / 2, 0])
    for (let i = 0; i < 3; i++) {
      const a = Math.PI / 2 + (i - 1) * 0.5
      bulb([sd * mid, r + Math.sin(a) * (r + 0.036), wz + Math.cos(a) * (r + 0.036)], [0, Math.sin(a), Math.cos(a)].map((v) => (Math.abs(v) > 0.7 ? Math.sign(v) : 0)) as V3)
    }
    // Stays from the nose up to the fender's inside edge.
    // (High, over the tyre's top, so a front wheel on full lock never meets them.)
    for (const dz of [-1, 1]) beam(k, 'chrome', [sd * 0.145, 0.2, wz + dz * 0.05], [sd * (x0 + 0.004), r + 0.14, wz + dz * 0.1], 0.008)
    // Hairpin radius rods, from the axle back to the frame under the cowl.
    beam(k, 'chrome', [sd * (wx - 0.1), r - 0.01, wz], [sd * 0.13, 0.11, wz - 0.2], 0.008)
    beam(k, 'chrome', [sd * (wx - 0.1), r + 0.02, wz], [sd * 0.13, 0.11, wz - 0.2], 0.008)
    // The shock: a black body on a chrome rod.
    h.bar(k, 'black', [sd * (wx - 0.11), r + 0.01, wz + 0.02], [sd * 0.15, 0.2, wz + 0.04], 0.014)
    // The kingpin boss at the axle's end.
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 10), [sd * (wx - 0.095), r, wz])
  }
  k.add('chrome', new CylinderGeometry(0.01, 0.01, 2 * (wx - 0.09), 10), [0, r + 0.005, wz], [0, 0, Math.PI / 2])
  // The transverse leaf spring over the axle, ahead of the nose.
  for (let i = 0; i < 3; i++) k.add('chrome', box(0.36 - i * 0.07, 0.006, 0.03), [0, r + 0.03 + i * 0.007, wz + 0.0])

  // The engine, out in the air: a black block, chrome valve covers in a V, the blower with its
  // ribbed case and bug-catcher scoop (left off under a hood mod), the belt drive at its nose.
  const ez = 0.5
  const ey = S.y(0, ez)
  k.add('dash', rbox(0.18, 0.08, 0.27, 0.012), [0, ey + 0.035, ez])
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.05, 0.028, 0.25, 0.01), [sd * 0.07, ey + 0.088, ez], [0, 0, -sd * 0.55])
    for (let i = 0; i < 4; i++) k.add('black', new CylinderGeometry(0.004, 0.004, 0.012, 6), [sd * 0.083, ey + 0.11, ez + 0.09 - i * 0.06], [0, 0, -sd * 0.55])
  }
  if (!fit.hood) {
    k.add('chrome', rbox(0.1, 0.075, 0.22, 0.014), [0, ey + 0.125, ez - 0.005])
    for (let i = 0; i < 6; i++) k.add('black', box(0.104, 0.008, 0.006), [0, ey + 0.12, ez + 0.09 - i * 0.036])
    k.add('chrome', box(0.12, 0.012, 0.24), [0, ey + 0.165, ez - 0.005])
    // The bug-catcher: a chrome scoop with a black mouth and a mesh of bars over it.
    k.add('chrome', rbox(0.09, 0.06, 0.1, 0.01), [0, ey + 0.2, ez + 0.03])
    k.add('black', box(0.074, 0.044, 0.004), [0, ey + 0.2, ez + 0.081])
    for (let i = 0; i < 4; i++) k.add('chrome', box(0.003, 0.046, 0.004), [-0.027 + i * 0.018, ey + 0.2, ez + 0.084])
    k.add('chrome', box(0.08, 0.003, 0.004), [0, ey + 0.2, ez + 0.084])
    // The belt drive from the crank up to the blower's pulley.
    k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.012, 14), [0, ey + 0.12, ez + 0.125], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.034, 0.034, 0.012, 14), [0, ey + 0.035, ez + 0.14], [Math.PI / 2, 0, 0])
    k.add('black', box(0.056, 0.085, 0.008), [0, ey + 0.078, ez + 0.133])
  }
  // Zoomie headers: four chrome pipes out of each side of the block, sweeping up and back, open
  // at their black tips (a fitted exhaust mod takes their place).
  if (!fit.exhaust) for (const sd of SIDES) for (let i = 0; i < 4; i++) {
    const z = ez + 0.1 - i * 0.065
    const pts: V3[] = [[sd * 0.085, ey + 0.04, z], [sd * 0.15, ey + 0.035, z - 0.01], [sd * 0.19, ey + 0.06, z - 0.05], [sd * 0.215, ey + 0.1, z - 0.1]]
    tube(k, 'chrome', pts, 0.0085, 8, 5)
    k.add('black', new CircleGeometry(0.0075, 10), [sd * 0.215, ey + 0.1, z - 0.1], [Math.PI / 2 + 0.7, 0, 0])
  }

  // Grille: a tall chrome shell with a rounded top on the nose, upright bars in a black core and
  // a gold star at its crown; the radiator behind it. Headlamps on chrome stalks either side.
  const gz = fz + 0.006
  const gout: [number, number][] = [[-0.1, 0], [0.1, 0], [0.1, 0.17], [0.085, 0.2], [0.05, 0.215], [0, 0.22], [-0.05, 0.215], [-0.085, 0.2], [-0.1, 0.17]]
  const gin: [number, number][] = [[-0.08, 0.016], [0.08, 0.016], [0.08, 0.165], [0.06, 0.19], [0, 0.198], [-0.06, 0.19], [-0.08, 0.165]]
  k.add('chrome', frame(gout, gin, 0.024), [0, 0.1, gz])
  k.add('black', poly(gin), [0, 0.1, gz - 0.004])
  for (let i = 0; i < 9; i++) k.add('chrome', box(0.005, 0.17, 0.006), [-0.064 + i * 0.016, 0.1 + 0.1, gz - 0.002])
  k.add('black', box(0.17, 0.2, 0.06), [0, 0.2, gz - 0.045])
  k.add('amber', slab(star(0.022, 0.009), 0.006), [0, 0.345, gz + 0.004])
  k.add('chrome', new TorusGeometry(0.026, 0.003, 4, 16), [0, 0.345, gz + 0.004])
  for (const sd of SIDES) {
    h.bar(k, 'chrome', [sd * 0.1, 0.17, fz - 0.03], [sd * 0.17, 0.27, fz - 0.03], 0.01)
    lampPod(k, sd * 0.17, 0.3, fz - 0.03, 0.036, 1)
    // Gold scroll pinstripes curling over the nose either side of the grille.
    const scroll: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const t = i / 14
      const a = t * Math.PI * 2.4
      const rr = 0.03 * (1 - t * 0.75)
      const x = sd * (0.085 + 0.02 + rr * Math.cos(a) * 0.9)
      const z = 0.66 - rr * Math.sin(a) - t * 0.02
      scroll.push([x, S.y(Math.abs(x), z) + 0.003, z])
    }
    tube(k, 'amber', scroll, 0.0025, 20, 4)
    // A row of bulbs along the top edge of the nose's sides, below the engine.
    for (let i = 0; i < 6; i++) {
      const z = 0.66 - i * 0.055
      bulb([sd * (S.side(z) + 0.004), S.wallTop(z) - 0.022, z], [sd, 0, 0], 0.0075)
    }
  }
  // Front nerf bar (left off under a body kit).
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.2, 0.085, fz + 0.01], [-0.17, 0.085, fz + 0.04], [0, 0.085, fz + 0.05], [0.17, 0.085, fz + 0.04], [0.2, 0.085, fz + 0.01]], 0.011, 14, 6)
    for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.08, 0.085, fz + 0.048], [sd * 0.08, 0.11, fz - 0.02], 0.01)
  }

  // The chopped windscreen: a short, raked pane in a chrome frame on the cowl.
  const wsz = 0.205
  const wsy = S.y(0, wsz)
  k.add('glass', box(0.42, 0.11, 0.006), [0, wsy + 0.06, wsz], [-0.28, 0, 0])
  k.add('chrome', box(0.44, 0.012, 0.012), [0, wsy + 0.117, wsz - 0.016], [-0.28, 0, 0])
  k.add('chrome', box(0.44, 0.01, 0.012), [0, wsy + 0.006, wsz + 0.002])
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.215, wsy, wsz + 0.002], [sd * 0.215, wsy + 0.115, wsz - 0.03], 0.012)

  // The cockpit: a black padded roll round its rim, two low seats, a dash with three gauges, the
  // wheel and a chrome shifter.
  const rimY = 0.302
  const rim: V3[] = []
  for (let i = 0; i <= 20; i++) {
    const a = (i / 20) * Math.PI * 2
    rim.push([Math.cos(a) * 0.236, rimY, -0.11 + Math.sin(a) * 0.27])
  }
  // (A rounded rectangle rather than an oval: squared off along the sides.)
  for (const p of rim) {
    p[0] = Math.sign(p[0]) * Math.min(0.236, Math.abs(p[0]) * 1.35)
    p[2] = -0.11 + Math.sign(p[2] + 0.11) * Math.min(0.26, Math.abs(p[2] + 0.11) * 1.25)
  }
  tube(k, 'black', rim, 0.009, 28, 4)
  for (const sd of SIDES) h.seat(k, sd * 0.11, 0.215, -0.2, 0.15, 0.13)
  k.add('dash', rbox(0.44, 0.06, 0.07, 0.02), [0, 0.27, 0.13])
  for (const x of [-0.06, 0, 0.06]) {
    k.add('chrome', new TorusGeometry(0.016, 0.003, 4, 12), [x, 0.282, 0.094], [-0.3, 0, 0])
    k.add('cream', disc(0.014, 12), [x, 0.282, 0.093], [-0.3 + Math.PI, 0, Math.PI])
  }
  h.steering(k, 0.11, 0.3, 0.05)
  h.bar(k, 'chrome', [0, 0.215, -0.03], [0, 0.29, -0.06], 0.006)
  k.add('black', new SphereGeometry(0.014, 10, 8), [0, 0.296, -0.062])
  k.add('dash', box(0.46, 0.01, 0.5), [0, 0.215, -0.11])

  // The tent top: four candy-striped poles carry a peaked canopy of red and cream gores, a
  // scalloped valance round its eaves, bulbs all round the edge and a pennant on the peak.
  const ex = 0.275
  const ezF = 0.225
  const ezB = -0.455
  const eaveY = 0.565
  const apex: V3 = [0, 0.71, (ezF + ezB) / 2]
  const poleX = 0.255
  for (const sd of SIDES) for (const pz of [ezF - 0.02, ezB + 0.02]) {
    const y0 = S.y(poleX, pz) - 0.004
    const n = 8
    for (let i = 0; i < n; i++) {
      const a = y0 + ((eaveY - y0) * i) / n
      const b = y0 + ((eaveY - y0) * (i + 1)) / n
      k.add(i % 2 ? 'cream' : 'paint', new CylinderGeometry(0.0075, 0.0075, b - a, 6), [sd * poleX, (a + b) / 2, pz])
    }
    k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.01, 10), [sd * poleX, y0 + 0.004, pz])
    k.add('amber', new SphereGeometry(0.011, 10, 8), [sd * poleX, eaveY + 0.006, pz])
  }
  // The eaves: the canopy's edge, a rectangle round the poles' tops. Each side is cut into gores
  // that run up to the peak, sagging a little between, alternately paint and cream.
  const corners: [number, number][] = [[-ex, ezF], [ex, ezF], [ex, ezB], [-ex, ezB]]
  const goresPer = [6, 7, 6, 7]
  let g = 0
  for (let s = 0; s < 4; s++) {
    const [ax, az] = corners[s]
    const [bx, bz] = corners[(s + 1) % 4]
    const n = goresPer[s]
    for (let i = 0; i < n; i++) {
      const top: V3[][] = []
      const under: V3[][] = []
      const rows = 6
      for (let j = 0; j <= rows; j++) {
        const v = j / rows
        const rowT: V3[] = []
        const rowU: V3[] = []
        for (let c = 0; c <= 2; c++) {
          const u = (i + c / 2) / n
          const x = ax + (bx - ax) * u
          const z = az + (bz - az) * u
          // The cloth sags between the seams: lower mid-gore, most at mid-height.
          const sag = c === 1 ? 0.012 * Math.sin(v * Math.PI) : 0
          const y = eaveY + (apex[1] - eaveY) * (1 - v) ** 1.5 - sag
          const p: V3 = [apex[0] + (x - apex[0]) * v, y, apex[2] + (z - apex[2]) * v]
          rowT.push(p)
          rowU.push([p[0], p[1] - 0.006, p[2]])
        }
        top.push(rowT)
        under.push(rowU)
      }
      const part: Part = g % 2 ? 'cream' : 'paint'
      k.add(part, sheet(top, [0, 1, 0]))
      k.add(part, sheet(under, [0, -1, 0]))
      g++
    }
  }
  // The valance: scalloped flaps hanging from the eaves, alternately cream and paint, with a
  // bulb at every seam and a chrome rail along the top.
  const scallop = (w: number): [number, number][] => {
    const out: [number, number][] = [[-w / 2, 0], [w / 2, 0], [w / 2, -0.014]]
    for (let i = 1; i < 8; i++) {
      const a = (i / 8) * Math.PI
      out.push([Math.cos(a) * (w / 2), -0.014 - Math.sin(a) * (w / 2) * 0.75])
    }
    out.push([-w / 2, -0.014])
    return out
  }
  for (let s = 0; s < 4; s++) {
    const [ax, az] = corners[s]
    const [bx, bz] = corners[(s + 1) % 4]
    const len = Math.hypot(bx - ax, bz - az)
    const n = s % 2 ? 12 : 10
    const w = len / n
    // Outward normal of this side, and the turn that faces a flap along it.
    const nx = s === 1 ? 1 : s === 3 ? -1 : 0
    const nz = s === 0 ? 1 : s === 2 ? -1 : 0
    const rotY = Math.atan2(nx, nz)
    for (let i = 0; i < n; i++) {
      const u = (i + 0.5) / n
      const x = ax + (bx - ax) * u + nx * 0.004
      const z = az + (bz - az) * u + nz * 0.004
      k.add(i % 2 ? 'paint' : 'cream', slab(scallop(w * 1.02), 0.004), [x, eaveY - 0.002, z], [0, rotY, 0])
    }
    for (let i = 0; i < n; i += 2) {
      const u = i / n
      bulb([ax + (bx - ax) * u + nx * 0.012, eaveY - 0.004, az + (bz - az) * u + nz * 0.012], [nx, 0, nz])
    }
    beam(k, 'chrome', [ax + nx * 0.006, eaveY + 0.002, az + nz * 0.006], [bx + nx * 0.006, eaveY + 0.002, bz + nz * 0.006], 0.008)
  }
  // The peak: a gold ball on a chrome pole and a pennant flying back off it.
  k.add('amber', new SphereGeometry(0.014, 10, 8), [apex[0], apex[1] + 0.006, apex[2]])
  k.add('chrome', new CylinderGeometry(0.0045, 0.0045, 0.13, 8), [apex[0], apex[1] + 0.07, apex[2]])
  k.add('amber', new SphereGeometry(0.009, 8, 6), [apex[0], apex[1] + 0.138, apex[2]])
  k.add('paint', slab([[0, 0], [0, 0.04], [0.1, 0.022], [0.09, 0.016]], 0.004), [apex[0], apex[1] + 0.09, apex[2] - 0.004], [0, Math.PI / 2, 0])
  k.add('cream', slab(star(0.011, 0.005), 0.005), [0.0, apex[1] + 0.111, apex[2] - 0.022], [0, Math.PI / 2, 0])

  // The marquee over the windscreen: a ticket-booth sign standing on the front eave, "PHANTOM"
  // in red tube letters on cream, ringed with bulbs, a gold star on its crest.
  const mz = ezF + 0.012
  const my = eaveY + 0.048
  const mw = 0.36
  const mh = 0.085
  k.add('black', rbox(mw + 0.02, mh + 0.02, 0.012, 0.004), [0, my, mz - 0.002])
  k.add('cream', box(mw, mh, 0.004), [0, my, mz + 0.006])
  const crest: [number, number][] = [[-0.07, 0], [0.07, 0], [0.05, 0.022], [0.025, 0.034], [0, 0.038], [-0.025, 0.034], [-0.05, 0.022]]
  k.add('black', slab(crest, 0.012), [0, my + mh / 2 + 0.008, mz - 0.002])
  k.add('amber', slab(star(0.016, 0.007), 0.004), [0, my + mh / 2 + 0.028, mz + 0.006])
  const word = 'PHANTOM'
  const cell = 0.009
  const pitch = 0.044
  const x0 = -((word.length - 1) * pitch) / 2 - cell
  // The same word on its back, read from behind (mirrored, on a cream face).
  k.add('cream', box(mw, mh, 0.004), [0, my, mz - 0.01])
  for (const face of [1, -1]) for (let li = 0; li < word.length; li++) for (const [a, b, c, d] of LETTERS[word[li]]) {
    const ox = x0 + li * pitch
    const oy = my - 2 * cell
    const fz2 = face > 0 ? mz + 0.01 : mz - 0.014
    const p: V3 = [face * (ox + a * cell), oy + b * cell, fz2]
    const q: V3 = [face * (ox + c * cell), oy + d * cell, fz2]
    const len = Math.hypot(q[0] - p[0], q[1] - p[1])
    const ux = (q[0] - p[0]) / len, uy = (q[1] - p[1]) / len
    beam(k, 'tail', [p[0] - ux * 0.0025, p[1] - uy * 0.0025, p[2]], [q[0] + ux * 0.0025, q[1] + uy * 0.0025, q[2]], 0.005, 0.004)
  }
  for (let i = 0; i <= 6; i++) {
    const x = -mw / 2 + (i / 6) * mw
    bulb([x, my + mh / 2 + 0.002, mz + 0.008], [0, 0, 1], 0.0065)
    bulb([x, my - mh / 2 - 0.002, mz + 0.008], [0, 0, 1], 0.0065)
  }
  for (const sd of SIDES) bulb([sd * (mw / 2 + 0.004), my, mz + 0.008], [0, 0, 1], 0.0065)

  // Sides: a row of marquee bulbs between two gold pinstripes from the cowl to the fender, door
  // cuts, a cream medallion with a red star in a chrome ring, gold scrolls either side of it.
  for (const sd of SIDES) {
    for (const y of [0.258, 0.214]) S.wall('amber', plane(0.6, 0.004), sd, -0.02, y, 0.002)
    for (let i = 0; i < 10; i++) {
      const z = 0.255 - i * 0.056
      bulb([sd * (S.side(z) + 0.003), 0.236, z], [sd, 0, 0], 0.0075)
    }
    for (const z of [0.15, -0.3]) S.wall('dark', plane(0.004, 0.11), sd, z, 0.15, 0.003)
    S.wall('chrome', rbox(0.04, 0.009, 0.008, 0.004), sd, 0.11, 0.19, 0.003)
    S.wall('chrome', new TorusGeometry(0.046, 0.005, 4, 22), sd, -0.075, 0.148, 0.004)
    S.wall('cream', new CircleGeometry(0.043, 20), sd, -0.075, 0.148, 0.003)
    S.wall('tail', slab(star(0.032, 0.013), 0.003), sd, -0.075, 0.148, 0.005)
    for (const dir of [1, -1]) {
      const pts: V3[] = []
      for (let i = 0; i <= 16; i++) {
        const t = i / 16
        const a = t * Math.PI * 2.2
        const rr = 0.026 * (1 - t * 0.8)
        // Out from the medallion along a gentle curve, then curling in on itself.
        const z = -0.075 + dir * (0.07 + 0.05 * t + rr * Math.cos(a) * 0.9)
        const y = 0.148 + rr * Math.sin(a) - 0.015 * t
        pts.push([sd * (S.side(z) + 0.004), y, z])
      }
      pts.unshift([sd * (S.side(-0.075 + dir * 0.05) + 0.004), 0.148, -0.075 + dir * 0.05])
      tube(k, 'amber', pts, 0.0028, 24, 4)
    }
    // Chrome side mirror on the cowl.
    h.bar(k, 'chrome', [sd * 0.262, 0.29, 0.2], [sd * 0.3, 0.33, 0.19], 0.006)
    k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.01, 14), [sd * 0.305, 0.34, 0.188], [Math.PI / 2, 0, 0])
    k.add('glass', disc(0.018, 14), [sd * 0.305, 0.34, 0.182], [0, Math.PI, 0])
    if (!fit.kit) k.add('chrome', rbox(0.012, 0.018, 0.5, 0.005), [sd * (S.side(-0.05) + 0.002), 0.1, -0.05])
  }

  // The rear deck: a chrome filler cap, a gold star, bulbs along the tail's top edge.
  k.add('chrome', new CylinderGeometry(0.03, 0.032, 0.014, 16), [0, S.y(0, -0.56) + 0.004, -0.56])
  k.add('amber', slab(star(0.02, 0.008), 0.004), [0, S.y(0, -0.56) + 0.012, -0.56], [-Math.PI / 2, 0, 0])
  for (let i = 0; i <= 8; i++) {
    const x = -0.17 + (i / 8) * 0.34
    const z = tz + 0.012
    bulb([x, S.y(Math.abs(x), z) + 0.002, z], [0, 1, 0], 0.0075)
  }

  // Tail: round red lamps in chrome pods, a little ghost between them (round eyes, an "oh" of
  // a mouth), the plate, a chrome nerf bar.
  for (const sd of SIDES) lampPod(k, sd * 0.155, 0.19, tz - 0.004, 0.032, -1, 'tail')
  const ghost: [number, number][] = []
  for (let i = 0; i <= 10; i++) {
    const a = (i / 10) * Math.PI
    ghost.push([Math.cos(a) * 0.032, 0.012 + Math.sin(a) * 0.032])
  }
  for (let i = 0; i <= 6; i++) ghost.push([-0.032 + (i / 6) * 0.064, i % 2 ? -0.026 : -0.04])
  k.add('cream', slab(ghost, 0.004), [0, 0.19, tz - 0.003], [0, Math.PI, 0])
  for (const sd of SIDES) k.add('black', new CircleGeometry(0.007, 10), [sd * 0.012, 0.205, tz - 0.006], [0, Math.PI, 0], [1, 1.4, 1])
  k.add('black', new CircleGeometry(0.006, 10), [0, 0.18, tz - 0.006], [0, Math.PI, 0], [1, 1.3, 1])
  k.add('black', box(0.12, 0.05, 0.004), [0, 0.13, tz - 0.002])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, 0.13, tz - 0.004])
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.2, 0.09, tz - 0.005], [-0.17, 0.09, tz - 0.035], [0, 0.09, tz - 0.045], [0.17, 0.09, tz - 0.035], [0.2, 0.09, tz - 0.005]], 0.011, 14, 6)
  }

  h.brakes(k, (z) => (z > 0 ? wx - 0.095 : wellX(S, z, R) - 0.025), wz, r, 0.14)
}
