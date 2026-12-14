import { CircleGeometry, CylinderGeometry, ExtrudeGeometry, LatheGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { box, disc, glassRing, plane, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, tube, type V3 } from './kit'

// Saltflat Lancer: a land-speed record car. A long, smooth needle of a fuselage with a pitot
// probe on its nose, an air intake scooped into each flank, a small bubble for the driver
// with a chrome rim, each wheel shut in its own streamlined spat out on a pair of airfoil
// struts, one tall swept fin at the tail with the race number, a red light on its tip and a
// parachute canister under it, and a long racing stripe from nose to tail. Our own drawing;
// the name is invented.

export const LANCER = { len: 1.7, wid: 0.72, wheel: 0.14 }

// A round section of the fuselage: a half ellipse w wide and h high round height yc.
const round = (z: number, w: number, h: number, yc: number): Section => {
  const pts: Pt[] = []
  for (let i = 0; i <= 10; i++) {
    const a = -Math.PI / 2 + (i / 10) * Math.PI
    pts.push([i === 0 || i === 10 ? 0 : Math.cos(a) * w, yc + Math.sin(a) * h])
  }
  return { z, pts }
}

// A streamlined spat along z: a round nose and a long, fine tail, r across.
function spat(r: number, l: number) {
  const p: [number, number][] = []
  for (let i = 0; i <= 32; i++) {
    const t = i / 32
    const y = l / 2 - t * l
    const rr = t < 0.25 ? r * Math.sqrt(Math.sin((t / 0.25) * Math.PI / 2)) : r * (1 - ((t - 0.25) / 0.75) ** 2 * 0.85)
    p.push([Math.max(0.001, rr), y])
  }
  const g = new LatheGeometry(p.reverse().map(([x, y]) => new Vector2(x, y)), 32)
  g.rotateX(Math.PI / 2)
  return g
}

export function lancerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = LANCER.wheel
  const wz = LANCER.len * 0.33
  const fz = 0.85
  const tz = -0.84

  // Fuselage: a needle nose swelling to its widest behind the cockpit, tapering to the tail.
  const fus = new Loft([
    round(fz, 0.004, 0.004, 0.23),
    round(0.8, 0.03, 0.028, 0.228),
    round(0.66, 0.075, 0.068, 0.23),
    round(0.45, 0.115, 0.1, 0.235),
    round(0.2, 0.14, 0.12, 0.24),
    round(-0.1, 0.15, 0.13, 0.245),
    round(-0.4, 0.14, 0.12, 0.25),
    round(-0.65, 0.11, 0.095, 0.255),
    round(-0.8, 0.075, 0.07, 0.26),
    round(tz, 0.055, 0.055, 0.262),
  ], 6)
  k.add('paint', fus.geometry({ capFront: true, capBack: true }))
  const at = (z: number, i: number): V3 => {
    const p = fus.near(z).pts[i]
    return [p[0], p[1], z]
  }

  // Pitot probe on the nose.
  k.add('chrome', new CylinderGeometry(0.0025, 0.004, 0.03, 8), [0, 0.23, fz + 0.012], [Math.PI / 2, 0, 0])
  // Intakes scooped into the flanks: a black mouth in a body-colour lip.
  for (const sd of SIDES) {
    const [x, y] = at(0.3, 5)
    k.add('paint', new TorusGeometry(0.035, 0.008, 8, 18), [sd * (x + 0.004), y, 0.3], [0, sd * 0.25, 0], [0.7, 1, 1])
    k.add('black', new CircleGeometry(0.034, 18), [sd * (x + 0.002), y, 0.298], [0, sd * 0.25, 0], [0.7, 1, 1])
  }

  // Cockpit: a small bubble with a chrome rim, the driver in a white helmet.
  const glass = new Loft([
    glassRing(0.2, 0.06, 0.34, 0.05, 0.345, true),
    glassRing(0.14, 0.085, 0.346, 0.075, 0.4, true),
    glassRing(0.06, 0.09, 0.352, 0.08, 0.428, true),
    glassRing(-0.04, 0.088, 0.356, 0.075, 0.424, true),
    glassRing(-0.12, 0.07, 0.36, 0.055, 0.395, true),
    glassRing(-0.17, 0.04, 0.362, 0.03, 0.37, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const rim: V3[] = []
  for (let i = 0; i <= 24; i++) {
    const a = (i / 24) * Math.PI * 2
    rim.push([Math.sin(a) * 0.09, 0.352 + Math.cos(a) * 0.006, 0.015 + Math.cos(a) * 0.19])
  }
  tube(k, 'chrome', rim, 0.005, 48, 6)
  k.add('cream', new SphereGeometry(0.04, 18, 12), [0, 0.38, -0.02])
  k.add('black', new SphereGeometry(0.041, 18, 8, -Math.PI / 2.4, Math.PI / 1.2, Math.PI / 2.6, Math.PI / 4), [0, 0.38, -0.02])

  // Spats: each wheel shut inside a streamlined spat out on two airfoil struts, a black slot
  // underneath for the tyre, a red light at each spat's tail.
  const sx = 0.29, sy = 0.17, sr = 0.124
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    k.add('paint', spat(sr, 0.5), [sd * sx, sy, zz])
    k.add('black', box(0.15, 0.004, 0.34), [sd * sx, sy - sr + 0.012, zz])
    if (zz < 0) k.add('tail', new SphereGeometry(0.008, 10, 6), [sd * sx, sy + 0.01, zz - 0.27])
    else k.add('lamp', new SphereGeometry(0.028, 16, 10), [sd * sx, sy + 0.035, zz + 0.2], [0, 0, 0], [1, 0.7, 1.2])
    for (const dz of [0.06, -0.05]) {
      const foil: [number, number][] = [[0.035, 0], [0.02, 0.008], [-0.035, 0.003], [-0.04, 0], [-0.035, -0.003], [0.02, -0.008]]
      const len = sx - 0.08
      k.add('paint', slab(foil.map(([z, y]) => [y, z]), len), [sd * (0.08 + len / 2), sy + 0.03, zz + dz], [0, Math.PI / 2, 0])
    }
    k.add('stripe', new TorusGeometry(sr * 0.98, 0.004, 4, 24), [sd * sx, sy, zz + 0.12], [0, 0, 0], [1, 1, 1])
  }

  // Fin: tall and swept, extruded with rounded edges, the race number on a cream roundel,
  // a red light on its tip; the parachute canister under it.
  if (!fit.spoiler) {
    const base = 0.3
    const fin = new ExtrudeGeometry(new Shape([[-0.42, base], [-0.83, base], [-0.88, 0.58], [-0.78, 0.58]].map(([a, b]) => new Vector2(a, b))), { depth: 0.006, bevelEnabled: true, bevelThickness: 0.005, bevelSize: 0.005, bevelSegments: 3 })
    fin.translate(0, 0, -0.003)
    k.add('paint', fin, [0, 0, 0], [0, -Math.PI / 2, 0])
    for (const sd of SIDES) {
      k.add('cream', new CircleGeometry(0.05, 20), [sd * 0.0115, 0.43, -0.72], [0, sd * Math.PI / 2, 0])
      k.add('black', slab([[-0.012, -0.03], [0.012, -0.03], [0.012, 0.03], [-0.012, 0.03]], 0.002), [sd * 0.0135, 0.43, -0.72], [0, Math.PI / 2, 0])
    }
    k.add('tail', new SphereGeometry(0.01, 10, 6), [0, 0.586, -0.83])
  }
  k.add('dark', new CylinderGeometry(0.045, 0.05, 0.05, 18), [0, 0.262, tz - 0.02], [Math.PI / 2, 0, 0])
  k.add('tail', new SphereGeometry(0.044, 18, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, 0.262, tz - 0.045], [-Math.PI / 2, 0, 0], [1, 0.4, 1])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.018, 0.016, 0.05, 14), [sd * 0.07, 0.2, tz + 0.03], [Math.PI / 2, 0, 0])
    k.add('amber', disc(0.014, 14), [sd * 0.07, 0.2, tz + 0.012], [0, Math.PI, 0])
  }

  // A long racing stripe down the top of the fuselage, and black panel lines.
  const top: V3[] = []
  for (let i = 0; i <= 24; i++) {
    const z = 0.8 - (1.6 * i) / 24
    if (z < 0.22 && z > -0.2) continue
    top.push(at(z, 10))
  }
  for (const [z0, z1] of [[0.8, 0.22], [-0.2, -0.82]]) {
    for (let i = 0; i < 8; i++) {
      const za = z0 + ((z1 - z0) * i) / 8, zb = z0 + ((z1 - z0) * (i + 1)) / 8
      const ya = at(za, 10)[1], yb = at(zb, 10)[1]
      const w = Math.min(0.05, fus.near((za + zb) / 2).pts[9][0] * 2)
      k.add('stripe', box(w, 0.003, Math.hypot(zb - za, yb - ya) + 0.002), [0, (ya + yb) / 2 + 0.002, (za + zb) / 2], [Math.atan2(yb - ya, za - zb), 0, 0])
    }
  }
  for (const z of [0.55, -0.3, -0.6]) k.add('dark', new TorusGeometry(1, 0.003, 4, 24, Math.PI), [0, fus.near(z).pts[5][1], z], [0, 0, -Math.PI / 2], [fus.near(z).pts[5][0] + 0.002, fus.near(z).pts[10][1] - fus.near(z).pts[5][1] + 0.002, 1])
  void plane
  void rbox
  h.brakes(k, sx - 0.02, wz, r, 0.1)
}
