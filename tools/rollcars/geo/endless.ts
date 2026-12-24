import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, plane, poly, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// The Endless: the Endless Depths' floor 100 prize (Roblox only), for the few who go all the way
// down. A stone-dark hypercar with the pit itself in its back: behind the cabin a stair of glowing
// rings winds down into a black well; a great gold loop lying on its side (the endless sign) for a
// wing; steps cut into the flanks going down to the sills; the three lantern flames of a run
// burning in the nose, runes of light down the hood and a gate for a grille. Our own drawing; the
// name is invented.

export const ENDLESS = { len: 1.48, wid: 0.92, wheel: 0.15 }

export function endlessGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = ENDLESS.wheel
  const wz = ENDLESS.len * 0.33
  const fz = 0.73
  const tz = -0.73

  // Body: a broad, planted wedge, cab forward, the back half wide and flat to hold the well.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.082, 0.124, 0.142, 0.14, 0.15, true),
    bodyRing(0.68, 0.4, 0.075, 0.166, 0.188, 0.17, 0.176, true),
    bodyRing(0.59, 0.442, 0.07, 0.222, 0.252, 0.19, 0.194, true),
    bodyRing(0.48, 0.456, 0.07, 0.254, 0.286, 0.2, 0.21, true),
    bodyRing(0.36, 0.45, 0.07, 0.25, 0.28, 0.21, 0.228, true),
    bodyRing(0.2, 0.424, 0.07, 0.232, 0.26, 0.23, 0.248, true),
    bodyRing(0.04, 0.416, 0.07, 0.232, 0.26, 0.25, 0.262, true),
    bodyRing(-0.14, 0.434, 0.07, 0.256, 0.288, 0.27, 0.276, true),
    bodyRing(-0.32, 0.458, 0.07, 0.28, 0.312, 0.29, 0.288, true),
    bodyRing(-0.5, 0.464, 0.072, 0.286, 0.316, 0.29, 0.288, true),
    bodyRing(-0.64, 0.45, 0.08, 0.28, 0.308, 0.28, 0.282, true),
    bodyRing(tz, 0.42, 0.094, 0.266, 0.29, 0.26, 0.272, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A cab-forward bubble, cut short behind the seats for the well.
  const glass = new Loft([
    glassRing(0.36, 0.27, 0.228, 0.23, 0.24, true),
    glassRing(0.25, 0.295, 0.242, 0.225, 0.33, true),
    glassRing(0.13, 0.302, 0.254, 0.21, 0.394, true),
    glassRing(0.02, 0.3, 0.262, 0.2, 0.41, true),
    glassRing(-0.09, 0.292, 0.27, 0.19, 0.396, true),
    glassRing(-0.18, 0.272, 0.276, 0.17, 0.352, true),
    glassRing(-0.24, 0.24, 0.28, 0.14, 0.304, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.13, -0.18], pillar: [0.36, 0.13], belt: [0.36, -0.235], mirror: [0.27, 0.29, 0.252], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.04, 0.22)
  // A gold seam over the roof, front to back.
  for (let i = 0; i < 6; i++) {
    const z0 = 0.12 - i * 0.048, z1 = z0 - 0.048
    beam(k, 'amber', [0, roofY(z0) + 0.003, z0], [0, roofY(z1) + 0.003, z1], 0.01, 0.004)
  }

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  // Gold arch bands, held on the body's side where the fender dips under them.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const pts: V3[] = []
    for (let i = 0; i <= 18; i++) {
      const a = 0.25 + (i / 18) * (Math.PI - 0.5)
      const z = zz + Math.cos(a) * (R + 0.009)
      pts.push([sd * (S.side(z) + 0.004), Math.min(r + Math.sin(a) * (R + 0.009), S.wallTop(z) - 0.004), z])
    }
    tube(k, 'amber', pts, 0.0055, 28, 6)
  }

  // The well: a stone rim set in the deck, and inside it a stair of rings winding down into the
  // dark, each smaller and dimmer than the last. (Built standing on the deck, as a raised curb: the
  // black floor sits just over the paint and the rings step down toward it.)
  const oz = -0.44
  const oy = Math.max(S.y(0, oz), S.y(0.16, oz), S.y(0, oz + 0.17), S.y(0, oz - 0.17)) + 0.002
  const RW = 0.185
  k.add('dash', new CylinderGeometry(RW + 0.02, RW + 0.034, 0.05, 40, 1, true), [0, oy + 0.024, oz])
  k.add('chrome', new TorusGeometry(RW + 0.01, 0.012, 8, 44), [0, oy + 0.05, oz], [Math.PI / 2, 0, 0])
  k.add('black', disc(RW + 0.004, 40), [0, oy + 0.004, oz], [-Math.PI / 2, 0, 0])
  k.add('display', new TorusGeometry(RW - 0.004, 0.004, 5, 44), [0, oy + 0.044, oz], [Math.PI / 2, 0, 0])
  for (let q = 0; q < 4; q++) {
    const rr = RW - 0.028 - q * 0.034
    const y = oy + 0.034 - q * 0.008
    k.add(q % 2 ? 'dash' : 'black', new CylinderGeometry(rr + 0.014, rr + 0.014, 0.004, 36), [0, y - 0.006, oz])
    k.add(q % 2 ? 'amber' : 'display', new TorusGeometry(rr, 0.0036 - q * 0.0004, 5, 36), [0, y, oz], [Math.PI / 2, 0, 0])
  }
  k.add('black', disc(0.036, 24), [0, oy + 0.011, oz], [-Math.PI / 2, 0, 0])
  // The steps themselves: a winding flight of little treads round the rings.
  for (let i = 0; i < 18; i++) {
    const a = (i / 18) * Math.PI * 3.2
    const rr = RW - 0.014 - (i / 18) * 0.12
    k.add('chrome', box(0.032 - i * 0.0009, 0.006, 0.014), [Math.cos(a) * rr, oy + 0.046 - i * 0.0014, oz + Math.sin(a) * rr], [0, -a, 0])
  }
  // Rune stones round the rim.
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    k.add(i % 3 === 0 ? 'amber' : 'chrome', rbox(0.014, 0.014, 0.024, 0.003), [Math.cos(a) * (RW + 0.012), oy + 0.062, oz + Math.sin(a) * (RW + 0.012)], [0, -a, 0])
  }

  // The wing: a great gold endless sign (a loop lying on its side) standing over the tail on two
  // blades, a line of light running round inside it.
  if (!fit.spoiler) {
    const wy = 0.475, wz0 = -0.665
    const loop = (s: number, dz: number): V3[] => {
      const pts: V3[] = []
      for (let i = 0; i <= 48; i++) {
        const t = (i / 48) * Math.PI * 2
        const d = 1 + Math.sin(t) ** 2
        const x = (0.45 * s * Math.cos(t)) / d
        const y = (0.45 * s * 0.86 * Math.sin(t) * Math.cos(t)) / d
        // (Where it crosses itself, one arm passes behind the other.)
        pts.push([x, wy + y, wz0 + dz - Math.sin(t) * 0.022 + Math.abs(x) * 0.12])
      }
      return pts
    }
    tube(k, 'amber', loop(1, 0), 0.019, 84, 8)
    tube(k, 'display', loop(1, -0.021), 0.0055, 84, 5)
    tube(k, 'display', loop(1, 0.021), 0.0055, 84, 5)
    for (const sd of SIDES) {
      const x = sd * 0.27
      const b = S.y(0.27, wz0)
      const pts: [number, number][] = [[-0.045, 0], [0.045, 0], [0.02, wy - 0.125 - b], [-0.02, wy - 0.125 - b]]
      k.add('black', poly(pts), [x + 0.005, b, wz0 + 0.02], [0, Math.PI / 2, 0])
      k.add('black', poly(pts), [x - 0.005, b, wz0 + 0.02], [0, -Math.PI / 2, 0])
      beam(k, 'chrome', [x, b, wz0 + 0.062], [x, wy - 0.12, wz0 + 0.038], 0.012, 0.006)
      beam(k, 'chrome', [x, b, wz0 - 0.022], [x, wy - 0.12, wz0 + 0.002], 0.012, 0.006)
      k.add('chrome', new SphereGeometry(0.02, 10, 8), [x, wy - 0.128, wz0 + 0.02])
    }
  }

  // Flanks: a flight of steps cut down to the sill, each tread lit at its edge; a gold belt line.
  for (const sd of SIDES) {
    for (let i = 0; i < 6; i++) {
      const z = 0.2 - i * 0.066
      const y = 0.225 - i * 0.021
      const x = sd * (S.side(z) + 0.004)
      k.add('black', rbox(0.022, 0.018, 0.066, 0.004), [x, y - 0.009, z])
      k.add(i % 2 ? 'amber' : 'display', box(0.004, 0.0035, 0.06), [x + sd * 0.0115, y - 0.001, z])
      k.add('dash', box(0.012, y - 0.105, 0.06), [x - sd * 0.002, 0.095 + (y - 0.105) / 2 - 0.008, z])
    }
    const belt: V3[] = []
    for (let i = 0; i <= 18; i++) {
      const z = 0.36 - i * (0.72 / 18)
      belt.push([sd * (S.side(z) + 0.002), S.wallTop(z) - 0.006, z])
    }
    tube(k, 'amber', belt, 0.0035, 36, 5)
    if (!fit.kit) k.add('black', rbox(0.036, 0.022, 0.56, 0.008), [sd * (S.side(0) + 0.006), 0.08, 0])
    S.wall('dark', plane(0.003, 0.09), sd, 0.24, 0.2, 0.004, 0)
    // A gill ahead of the back wheel.
    for (let g = 0; g < 3; g++) S.wall('black', rbox(0.01, 0.07 - g * 0.012, 0.01, 0.003), sd, -0.235 - g * 0.022, 0.2, 0.004, 0.25)
  }

  // Hood: runes of light down its middle (each a floor), two deep vents.
  if (!fit.hood) {
    for (let i = 0; i < 6; i++) {
      const z = 0.655 - i * 0.05
      const s = 0.024 - i * 0.0012
      const y = S.y(0, z) + 0.004
      const p = i % 2 ? 'display' : 'amber'
      beam(k, p, [-s, S.y(s, z) + 0.004, z], [0, y, z - s * 0.8], 0.0045, 0.003)
      beam(k, p, [s, S.y(s, z) + 0.004, z], [0, y, z - s * 0.8], 0.0045, 0.003)
    }
    for (const sd of SIDES) vent(S, sd * 0.2, 0.5, 0.1, 0.13, 5, sd * 0.08)
  }
  S.top('black', box(0.46, 0.018, 0.004), 0, 0.375, 0.004)

  // Nose: a portcullis for a grille, the run's three lantern flames burning in gold cages across
  // it, slim blade lamps, a splitter.
  k.add('black', poly([[-0.24, 0.092], [0.24, 0.092], [0.2, 0.138], [-0.2, 0.138]]), [0, 0, fz + 0.002])
  honey(k, 0, 0.115, fz + 0.002, 0.38, 0.03, 0.006, 1)
  for (let i = 0; i < 3; i++) {
    const x = (i - 1) * 0.105
    k.add('dash', rbox(0.05, 0.05, 0.02, 0.006), [x, 0.117, fz + 0.008])
    k.add('amber', new SphereGeometry(0.013, 10, 8), [x, 0.114, fz + 0.018], [0, 0, 0], [1, 1.5, 0.6])
    k.add('lamp', new SphereGeometry(0.006, 8, 6), [x, 0.11, fz + 0.025], [0, 0, 0], [1, 1.5, 0.6])
    for (const dx of [-0.02, 0.02]) k.add('chrome', box(0.004, 0.05, 0.006), [x + dx, 0.117, fz + 0.02])
    for (const dy of [-0.024, 0.024]) k.add('chrome', box(0.05, 0.004, 0.006), [x, 0.117 + dy, fz + 0.02])
  }
  for (const sd of SIDES) {
    for (const [off, part] of [[0, 'lamp'], [0.022, 'amber']] as [number, 'lamp' | 'amber'][]) {
      const pts: V3[] = []
      for (let i = 0; i <= 8; i++) {
        const t = i / 8
        const x = 0.2 + t * 0.18
        const z = 0.7 - t * 0.09 - off
        pts.push([sd * x, S.y(x, z) + 0.004, z])
      }
      tube(k, part, pts, off ? 0.003 : 0.0058, 16, 6)
    }
  }
  if (!fit.kit) {
    k.add('black', box(0.74, 0.012, 0.08), [0, 0.072, fz - 0.01])
    for (const sd of SIDES) k.add('amber', box(0.1, 0.004, 0.004), [sd * 0.31, 0.08, fz + 0.03])
  }

  // Tail: a doorway of light into the dark (a gate's arch in red round a black hall, smaller
  // arches going away inside it), slim bars either side, the plate, four pipes and a diffuser.
  const ty = 0.158
  const gate = (s: number): V3[] => {
    const pts: V3[] = [[-0.085 * s, ty + 0.004, 0]]
    for (let i = 0; i <= 10; i++) {
      const a = Math.PI - (i / 10) * Math.PI
      pts.push([Math.cos(a) * 0.085 * s, ty + 0.03 * s + Math.sin(a) * 0.066 * s, 0])
    }
    pts.push([0.085 * s, ty + 0.004, 0])
    return pts.map(([x, y]) => [x, y, tz - 0.005] as V3)
  }
  k.add('black', poly(gate(1.08).map(([x, y]) => [x, y] as [number, number])), [0, 0, tz - 0.002], [0, 0, 0])
  k.add('black', poly(gate(1.08).map(([x, y]) => [-x, y] as [number, number]).reverse()), [0, 0, tz - 0.003], [0, Math.PI, 0])
  tube(k, 'tail', gate(1), 0.0065, 32, 6)
  tube(k, 'amber', gate(0.7), 0.004, 28, 5)
  tube(k, 'tail', gate(0.44), 0.0035, 24, 5)
  for (const sd of SIDES) {
    k.add('black', rbox(0.25, 0.03, 0.006, 0.004), [sd * 0.24, 0.236, tz - 0.001])
    k.add('tail', box(0.23, 0.009, 0.005), [sd * 0.24, 0.242, tz - 0.005])
    k.add('amber', box(0.23, 0.0035, 0.005), [sd * 0.24, 0.229, tz - 0.005])
  }
  k.add('chrome', rbox(0.11, 0.028, 0.004, 0.004), [0, 0.134, tz - 0.005])
  if (!fit.exhaust) for (const sd of SIDES) for (const dx of [0.15, 0.205]) {
    k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.045, 14), [sd * dx, 0.122, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.0175, 14), [sd * dx, 0.122, tz - 0.027], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.72, 0.016, 0.1), [0, 0.086, tz + 0.03])
    for (const x of [-0.31, -0.24, -0.08, 0.08, 0.24, 0.31]) k.add('black', box(0.008, 0.045, 0.1), [x, 0.078, tz + 0.02])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
