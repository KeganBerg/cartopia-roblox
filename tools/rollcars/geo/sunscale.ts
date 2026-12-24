import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Sunscale: the Temple of the Sun's prize on Mango Key (Roblox only). A low, wide hypercar made
// like a temple's sun idol: a gold body (its paint) whose haunches and fenders are laid with rows
// of overlapping scales, a glowing sun disc set into the hood with rays fanning out from it, a
// stepped temple brow over slit lamps, a sun-mouth intake glowing orange, black obsidian sills
// and stepped side intakes, and a wing shaped like a rising sun: a half disc on two pylons with
// rays round its rim, each tipped with a glowing ember. The tail is a sunset of curved light bars
// over a stepped diffuser and two square temple pipes. Our own drawing; the name is invented.

export const SUNSCALE = { len: 1.48, wid: 0.86, wheel: 0.15 }

export function sunscaleGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SUNSCALE.wheel
  const wz = SUNSCALE.len * 0.33
  const fz = 0.73
  const tz = -0.73

  // Body: a low wedge nose, fenders standing proud, a narrow waist and broad haunches.
  const body = new Loft([
    bodyRing(fz, 0.27, 0.085, 0.12, 0.136, 0.1, 0.142, true),
    bodyRing(0.69, 0.34, 0.078, 0.152, 0.172, 0.14, 0.154, true),
    bodyRing(0.61, 0.4, 0.072, 0.202, 0.234, 0.17, 0.17, true),
    bodyRing(0.5, 0.425, 0.07, 0.244, 0.278, 0.2, 0.192, true),
    bodyRing(0.38, 0.428, 0.07, 0.252, 0.284, 0.21, 0.208, true),
    bodyRing(0.24, 0.408, 0.07, 0.238, 0.264, 0.22, 0.228, true),
    bodyRing(0.08, 0.392, 0.07, 0.23, 0.254, 0.24, 0.246, true),
    bodyRing(-0.08, 0.398, 0.07, 0.238, 0.264, 0.25, 0.258, true),
    bodyRing(-0.24, 0.426, 0.07, 0.266, 0.298, 0.26, 0.268, true),
    bodyRing(-0.4, 0.44, 0.072, 0.282, 0.312, 0.26, 0.272, true),
    bodyRing(-0.54, 0.436, 0.076, 0.28, 0.308, 0.25, 0.27, true),
    bodyRing(-0.65, 0.41, 0.088, 0.27, 0.296, 0.24, 0.264, true),
    bodyRing(tz, 0.38, 0.1, 0.258, 0.282, 0.22, 0.256, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low cabin of tinted glass with a black roof.
  const glass = new Loft([
    glassRing(0.26, 0.29, 0.24, 0.25, 0.252, true),
    glassRing(0.15, 0.3, 0.25, 0.23, 0.332, true),
    glassRing(0.03, 0.3, 0.258, 0.21, 0.386, true),
    glassRing(-0.1, 0.298, 0.264, 0.2, 0.4, true),
    glassRing(-0.22, 0.29, 0.27, 0.19, 0.386, true),
    glassRing(-0.32, 0.276, 0.274, 0.17, 0.352, true),
    glassRing(-0.4, 0.24, 0.278, 0.13, 0.314, true),
    glassRing(-0.46, 0.18, 0.28, 0.09, 0.292, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.03, -0.32], pillar: [0.26, 0.03], belt: [0.26, -0.45], mirror: [0.2, 0.29, 0.25], roofPart: 'black' })
  interior(k, h, -0.14, 0.14)

  const R = 0.178
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Scales: rows of overlapping rounded plates over the rear haunches and front fenders, each a
  // flattened dome in the body's gold with a thin dark edge, every other row offset by half.
  for (const sd of SIDES) {
    for (const [z0, z1, y0, rows] of [[-0.24, -0.64, 0.13, 5], [0.6, 0.3, 0.15, 3]] as [number, number, number, number][]) {
      for (let row = 0; row < rows; row++) {
        const y = y0 + row * 0.024
        const step = 0.04
        const off = row % 2 === 0 ? 0 : step / 2
        for (let z = z0 - off; z > z1 + 0.01 && z < z0 + 0.01; z -= step) {
          S.wall('paint', new SphereGeometry(0.023, 10, 6).scale(1, 0.8, 0.3), sd, z, y, 0.001)
          S.wall('dark', new TorusGeometry(0.021, 0.002, 4, 14).scale(1, 0.8, 1), sd, z, y, 0.006)
        }
      }
    }
    // Obsidian sill blade and stepped temple intakes behind the doors.
    if (!fit.kit) k.add('black', rbox(0.03, 0.026, 0.58, 0.008), [sd * (S.side(0) + 0.002), 0.086, 0])
    for (let g = 0; g < 3; g++) S.wall('black', rbox(0.012, 0.075 - g * 0.018, 0.04 - g * 0.006, 0.004), sd, -0.2 - g * 0.035, 0.175 + g * 0.008, 0.004)
    // A glowing ember seam from the nose along the flank, up over the haunch.
    const pts: V3[] = []
    for (let i = 0; i <= 16; i++) {
      const t = i / 16
      const z = 0.52 - t * 1.06
      pts.push([sd * (S.side(z) + 0.004), 0.148 + 0.016 * Math.sin(t * Math.PI), z])
    }
    tube(k, 'amber', pts, 0.003, 32, 5)
    S.wall('dark', plane(0.004, 0.14), sd, -0.02, 0.2, 0.006, 0.12)
  }

  // The hood's sun: a glowing disc in a gold ring, a ring of rays fanning out round it, and a
  // black spine running back from it.
  const sz = 0.46, sy = S.y(0, sz) + 0.004
  k.add('black', new CylinderGeometry(0.07, 0.07, 0.006, 28), [0, sy - 0.002, sz])
  k.add('amber', new CylinderGeometry(0.05, 0.05, 0.008, 28), [0, sy + 0.001, sz])
  k.add('chrome', new TorusGeometry(0.058, 0.006, 6, 28), [0, sy + 0.003, sz], [Math.PI / 2, 0, 0])
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    const d = 0.088 + (i % 2) * 0.012
    const x = Math.cos(a) * d, z = sz + Math.sin(a) * d
    k.add(i % 2 ? 'chrome' : 'amber', new ConeGeometry(0.012, 0.04 + (i % 2) * 0.016, 3), [x, S.y(Math.abs(x), z) + 0.004, z], [Math.PI / 2, -a + Math.PI / 2, 0], [1, 1, 0.25])
  }
  spine(k, 'black', sz - 0.1, 0.3, (z) => S.y(0, z), () => 0.008, 0.016)
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.2, 0.36, 0.06, 0.1, 4, sd * 0.06)
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.29, 0.004)
  // A slatted deck over the engine, glowing between the slats.
  for (let i = 0; i < 6; i++) {
    const z = -0.5 - i * 0.025
    S.top('black', box(0.3, 0.006, 0.012), 0, z, 0.006)
  }
  S.top('amber', box(0.28, 0.002, 0.13), 0, -0.56, 0.002)

  // Nose: a sun-mouth intake (a half sun with its rays in black over orange glow), slit lamps under
  // stepped temple brows, an obsidian splitter.
  k.add('black', poly([[-0.18, 0.092], [0.18, 0.092], [0.15, 0.135], [-0.15, 0.135]]), [0, 0, fz + 0.002])
  k.add('amber', new CylinderGeometry(0.036, 0.036, 0.004, 20, 1, false, -Math.PI / 2, Math.PI), [0, 0.094, fz + 0.004], [-Math.PI / 2, 0, 0])
  for (let i = 1; i < 8; i++) {
    const a = (i / 8) * Math.PI
    k.add('amber', box(0.006, 0.026, 0.003), [Math.cos(a) * 0.07, 0.096 + Math.sin(a) * 0.026, fz + 0.004], [0, 0, a - Math.PI / 2])
  }
  for (const sd of SIDES) {
    const lamp: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const t = i / 8
      const z = 0.65 - t * 0.06
      const x = sd * (0.14 + t * 0.15)
      lamp.push([x, S.y(Math.abs(x), z) - 0.012, z + 0.006])
    }
    tube(k, 'lamp', lamp, 0.006, 16, 6)
    for (let s = 0; s < 3; s++) beam(k, 'black', [sd * (0.13 + s * 0.05), lamp[0][1] + 0.014 + s * 0.002, 0.652 - s * 0.02], [sd * (0.18 + s * 0.05), lamp[0][1] + 0.014 + s * 0.002, 0.648 - s * 0.02], 0.007, 0.007)
  }
  if (!fit.kit) k.add('black', box(0.6, 0.012, 0.07), [0, 0.075, fz - 0.02])

  // The rising-sun wing: two pylons holding a half disc, rays round its rim, each tipped with a
  // glowing ember, and a glowing arc along its edge.
  if (!fit.spoiler) {
    const wzc = -0.62, wy = 0.43
    for (const sd of SIDES) {
      const x = sd * 0.16
      const base = S.y(Math.abs(x), wzc + 0.04)
      tube(k, 'black', [[x, base - 0.01, wzc + 0.05], [x, base + 0.05, wzc + 0.03], [x, wy - 0.02, wzc]], 0.011, 10, 6)
    }
    k.add('paint', rbox(0.62, 0.016, 0.1, 0.006), [0, wy, wzc - 0.02], [0.1, 0, 0])
    const back = wzc - 0.07
    k.add('paint', new CylinderGeometry(0.15, 0.15, 0.014, 30, 1, false, -Math.PI / 2, Math.PI), [0, wy + 0.008, back], [-Math.PI / 2, 0, 0])
    k.add('amber', new CylinderGeometry(0.07, 0.07, 0.018, 24, 1, false, -Math.PI / 2, Math.PI), [0, wy + 0.008, back], [-Math.PI / 2, 0, 0])
    k.add('amber', new TorusGeometry(0.15, 0.004, 5, 30, Math.PI), [0, wy + 0.008, back - 0.008])
    for (let i = 0; i <= 8; i++) {
      const a = (i / 8) * Math.PI
      const x = Math.cos(a) * 0.19, y = wy + 0.008 + Math.sin(a) * 0.19
      k.add('paint', new ConeGeometry(0.02, 0.06, 4), [Math.cos(a) * 0.175, wy + 0.008 + Math.sin(a) * 0.175, back], [0, 0, a - Math.PI / 2], [1, 1, 0.4])
      k.add('amber', new SphereGeometry(0.014, 12, 8), [x * 1.04, wy + 0.008 + (y - wy - 0.008) * 1.04, back])
    }
    for (const sd of SIDES) k.add('black', box(0.008, 0.06, 0.12), [sd * 0.314, wy + 0.008, wzc - 0.02])
  }

  // Tail: a sunset of three curved light bars over a black panel, the plate, a stepped diffuser
  // and two square temple pipes.
  const ty = 0.21
  k.add('black', box(0.68, 0.075, 0.006), [0, ty, tz + 0.001])
  for (const [rad, dy, part] of [[1.6, 0.03, 'tail'], [1.6, 0.014, 'amber'], [1.6, -0.002, 'tail']] as [number, number, 'tail' | 'amber'][]) {
    const span = 0.62 / rad
    k.add(part, new TorusGeometry(rad, 0.0045, 5, 48, span), [0, ty + dy - rad, tz - 0.004], [0, 0, Math.PI / 2 - span / 2])
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.14, 0.14]) {
    k.add('chrome', rbox(0.05, 0.034, 0.04, 0.004), [x, 0.11, tz - 0.004])
    k.add('black', box(0.04, 0.024, 0.003), [x, 0.11, tz - 0.0245])
  }
  if (!fit.kit) {
    for (let s = 0; s < 3; s++) k.add('black', box(0.7 - s * 0.12, 0.012, 0.08 - s * 0.012), [0, 0.078 + s * 0.012, tz + 0.03 - s * 0.006])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
