import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, slab, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Hellhound: the Catacombs' last prize (Roblox only), a hypercar out of the Inferno Gate. A low,
// broad wedge with cracks of molten light running through its black skin, two curled horns
// sweeping back off the front fenders, a snarling nose: a fanged splitter, slit eyes burning red
// under heavy brows, a glowing maw; a ridge of spines down the spine of the roof and the engine
// deck, a wing like a pair of bat's wings on bony struts, and four pipes breathing fire out of a
// tail of three red claw-marks. Rebuilt with a blower through the hood and glowing arches
// (2026-12-18, the secret's prize bundle). Our own drawing; the name is invented.

export const HELLHOUND = { len: 1.46, wid: 0.86, wheel: 0.15 }

export function hellhoundGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = HELLHOUND.wheel
  const wz = HELLHOUND.len * 0.33
  const fz = 0.72
  const tz = -0.72

  // Body: a sharp, low nose, fenders standing proud, a pinched waist and broad haunches.
  const body = new Loft([
    bodyRing(fz, 0.24, 0.082, 0.112, 0.128, 0.09, 0.132, true),
    bodyRing(0.67, 0.33, 0.076, 0.15, 0.17, 0.13, 0.15, true),
    bodyRing(0.58, 0.4, 0.072, 0.2, 0.236, 0.16, 0.166, true),
    bodyRing(0.48, 0.425, 0.07, 0.24, 0.28, 0.19, 0.186, true),
    bodyRing(0.36, 0.428, 0.07, 0.25, 0.286, 0.2, 0.2, true),
    bodyRing(0.22, 0.408, 0.07, 0.236, 0.266, 0.21, 0.222, true),
    bodyRing(0.06, 0.394, 0.07, 0.228, 0.254, 0.23, 0.242, true),
    bodyRing(-0.1, 0.402, 0.07, 0.238, 0.266, 0.245, 0.254, true),
    bodyRing(-0.26, 0.428, 0.07, 0.266, 0.298, 0.255, 0.266, true),
    bodyRing(-0.42, 0.44, 0.072, 0.28, 0.312, 0.255, 0.27, true),
    bodyRing(-0.56, 0.434, 0.076, 0.278, 0.308, 0.245, 0.268, true),
    bodyRing(-0.66, 0.41, 0.088, 0.266, 0.292, 0.235, 0.262, true),
    bodyRing(tz, 0.38, 0.1, 0.254, 0.278, 0.215, 0.254, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low, sharp canopy, its roof black.
  const glass = new Loft([
    glassRing(0.24, 0.28, 0.236, 0.24, 0.25, true),
    glassRing(0.14, 0.29, 0.246, 0.22, 0.33, true),
    glassRing(0.02, 0.29, 0.254, 0.2, 0.378, true),
    glassRing(-0.1, 0.288, 0.26, 0.19, 0.39, true),
    glassRing(-0.22, 0.28, 0.266, 0.18, 0.374, true),
    glassRing(-0.32, 0.266, 0.27, 0.16, 0.34, true),
    glassRing(-0.4, 0.23, 0.274, 0.12, 0.304, true),
    glassRing(-0.46, 0.17, 0.276, 0.08, 0.284, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.02, -0.32], pillar: [0.24, 0.02], belt: [0.24, -0.45], mirror: [0.18, 0.28, 0.25], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.14, 0.12)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Molten cracks: jagged glowing lines across the hood, down the flanks and over the haunches.
  const crack = (pts: V3[], part: 'tail' | 'amber' = 'amber', t = 0.0035) => {
    for (let i = 0; i + 1 < pts.length; i++) beam(k, part, pts[i], pts[i + 1], t, t)
  }
  for (const sd of SIDES) {
    const hood: V3[] = []
    for (let i = 0; i <= 6; i++) {
      const z = 0.64 - i * 0.07
      const x = sd * (0.1 + 0.03 * Math.sin(i * 2.3) + i * 0.012)
      hood.push([x, S.y(Math.abs(x), z) + 0.003, z])
    }
    crack(hood)
    const flank: V3[] = []
    for (let i = 0; i <= 10; i++) {
      const z = 0.5 - i * 0.1
      const y = 0.16 + 0.025 * Math.sin(i * 1.9) + (i > 6 ? (i - 6) * 0.018 : 0)
      flank.push([sd * (S.side(z) + 0.004), y, z])
    }
    crack(flank, 'tail', 0.004)
    // A branch off it, forking up toward the haunch.
    crack([flank[6], [sd * (S.side(-0.12) + 0.004), 0.22, -0.12], [sd * (S.side(-0.2) + 0.004), 0.245, -0.2]], 'amber')
    // Gills behind the front wheels, glowing inside.
    for (let g = 0; g < 4; g++) {
      S.wall('black', rbox(0.012, 0.075 - g * 0.008, 0.012, 0.004), sd, 0.22 - g * 0.035, 0.17, 0.004, -0.35)
      S.wall('tail', box(0.004, 0.05 - g * 0.006, 0.004), sd, 0.22 - g * 0.035, 0.17, 0.0075, -0.35)
    }
    if (!fit.kit) k.add('black', rbox(0.03, 0.024, 0.56, 0.008), [sd * (S.side(0) + 0.002), 0.085, 0])
  }

  // Horns: off each front fender, thick at the root, curling up, out and back, black fading to
  // bone at the tips.
  for (const sd of SIDES) {
    const bz = 0.34
    const base: V3 = [sd * 0.3, S.y(0.3, bz) - 0.006, bz]
    const pts: V3[] = [
      base,
      [sd * 0.33, base[1] + 0.06, bz - 0.01],
      [sd * 0.38, base[1] + 0.12, bz - 0.04],
      [sd * 0.44, base[1] + 0.16, bz - 0.1],
      [sd * 0.48, base[1] + 0.17, bz - 0.17],
      [sd * 0.5, base[1] + 0.15, bz - 0.23],
    ]
    for (let i = 0; i + 1 < pts.length; i++) {
      const t0 = i / (pts.length - 1), t1 = (i + 1) / (pts.length - 1)
      const r0 = 0.042 * (1 - t0) + 0.006, r1 = 0.042 * (1 - t1) + 0.006
      const a = pts[i], b = pts[i + 1]
      const len = Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2])
      const part = i < 3 ? 'black' : 'cream'
      k.add(part, new CylinderGeometry(r1, r0, len, 12), [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], dirEuler(a, b))
      k.add(part, new SphereGeometry(r1 * 1.02, 12, 8), b)
    }
    const tip = pts[pts.length - 1]
    k.add('cream', new ConeGeometry(0.008, 0.04, 10), [tip[0], tip[1] - 0.012, tip[2] - 0.02], dirEuler(pts[4], [tip[0] + sd * 0.005, tip[1] - 0.04, tip[2] - 0.05]))
    // Its root: rings of black scales on the fender.
    k.add('black', new TorusGeometry(0.044, 0.01, 6, 16), [base[0], base[1] + 0.008, base[2]], [Math.PI / 2, 0, 0])
    for (const dy of [0.04, 0.08]) k.add('dash', new TorusGeometry(0.04 - dy * 0.15, 0.005, 5, 14), pts[1].map((v, j) => (j === 1 ? v - 0.06 + dy : v)) as V3, [Math.PI / 2 - 0.2, 0, -sd * 0.3])
  }

  // A ridge of spines: down the hood's middle, along the roof and down the engine deck.
  spine(k, 'black', fz - 0.04, 0.3, (z) => S.y(0, z), () => 0.01, 0.018)
  for (let i = 0; i < 6; i++) {
    const z = 0.0 - i * 0.065
    k.add('black', new ConeGeometry(0.012, 0.045 - i * 0.003, 4), [0, roofY(z) + 0.018, z], [-0.5, 0, 0])
  }
  for (let i = 0; i < 6; i++) {
    const z = -0.44 - i * 0.04
    const y = S.y(0, z)
    k.add('black', new ConeGeometry(0.012, 0.04, 4), [0, y + 0.018, z], [-0.5, 0, 0])
    k.add('amber', box(0.26 - i * 0.02, 0.004, 0.008), [0, y + 0.003, z - 0.02])
  }
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.2, 0.46, 0.08, 0.1, 4, sd * 0.06)

  // The wing: two bony struts, and a pair of bat's wings spread across them, ribbed in bone.
  if (!fit.spoiler) {
    const wzc = -0.62, wy = 0.44
    for (const sd of SIDES) {
      const x = sd * 0.16
      const b0 = S.y(Math.abs(x), wzc + 0.04)
      tube(k, 'cream', [[x, b0 - 0.01, wzc + 0.05], [x, b0 + 0.08, wzc + 0.02], [x, wy - 0.02, wzc - 0.02]], 0.011, 12, 6)
      k.add('cream', new SphereGeometry(0.016, 10, 8), [x, wy - 0.02, wzc - 0.02])
      // The wing: a membrane from the strut's top out to three bony fingers, scalloped between.
      const tipX = sd * 0.44
      const fingers: V3[] = [[tipX, wy + 0.06, wzc - 0.08], [sd * 0.38, wy - 0.01, wzc - 0.14], [sd * 0.28, wy - 0.03, wzc - 0.16]]
      const root: V3 = [x, wy, wzc - 0.02]
      for (const f of fingers) tube(k, 'cream', [root, [(root[0] + f[0]) / 2, (root[1] + f[1]) / 2 + 0.025, (root[2] + f[2]) / 2], f], 0.006, 10, 5)
      k.add('cream', new ConeGeometry(0.008, 0.03, 6), fingers[0], [0, 0, -sd * 1.1])
      // (Lying flat, a little tipped: shape y runs back along the car.)
      const d0 = Math.abs(tipX - x), d1 = 0.22, d2 = 0.12
      const mem: [number, number][] = [[0, -0.02], [d0, 0.06], [d0 - 0.05, 0.09], [d1, 0.12], [d1 - 0.04, 0.13], [d2, 0.14], [0.02, 0.1]]
      k.add('black', slab(mem.map(([a, b]) => [sd * a, b] as [number, number]), 0.006), [x, wy + 0.01, wzc - 0.02], [-Math.PI / 2 + 0.25, 0, 0])
    }
    k.add('black', rbox(0.34, 0.016, 0.1, 0.006), [0, wy, wzc - 0.04], [0.12, 0, 0])
    k.add('tail', box(0.3, 0.005, 0.005), [0, wy + 0.005, wzc - 0.092])
  }

  // Nose: a snarling maw (a glowing slot behind black fangs), slit eyes under heavy brows, a
  // splitter with teeth.
  k.add('black', poly([[-0.17, 0.09], [0.17, 0.09], [0.15, 0.13], [0.06, 0.118], [0, 0.128], [-0.06, 0.118], [-0.15, 0.13]]), [0, 0, fz + 0.002])
  k.add('tail', box(0.26, 0.016, 0.004), [0, 0.106, fz + 0.001])
  for (let i = 0; i < 7; i++) {
    const x = -0.12 + i * 0.04
    k.add('cream', new ConeGeometry(0.008, 0.026, 4), [x, 0.118, fz + 0.006], [Math.PI, 0, 0])
    k.add('cream', new ConeGeometry(0.007, 0.022, 4), [x + 0.02, 0.095, fz + 0.006])
  }
  for (const sd of SIDES) {
    const eye: V3[] = []
    for (let i = 0; i <= 6; i++) {
      const t = i / 6
      const z = 0.64 - t * 0.07
      const x = sd * (0.13 + t * 0.15)
      eye.push([x, S.y(Math.abs(x), z) - 0.012 + t * 0.008, z + 0.006])
    }
    tube(k, 'tail', eye, 0.006, 12, 6)
    beam(k, 'black', [sd * 0.12, eye[0][1] + 0.016, 0.652], [sd * 0.3, eye[6][1] + 0.022, 0.578], 0.012, 0.016)
  }
  if (!fit.kit) {
    k.add('black', box(0.62, 0.012, 0.07), [0, 0.075, fz - 0.02])
    for (const x of [-0.27, -0.2, 0.2, 0.27]) k.add('cream', new ConeGeometry(0.008, 0.024, 4), [x, 0.06, fz + 0.01], [Math.PI, 0, 0])
  }

  // Tail: three red claw-marks torn across a black panel, a horned crest, the plate, four pipes
  // breathing flame, a finned diffuser.
  const ty = 0.21
  k.add('black', box(0.7, 0.075, 0.006), [0, ty, tz + 0.001])
  for (const dx of [-0.05, 0, 0.05]) k.add('tail', box(0.012, 0.064, 0.006), [dx, ty, tz - 0.003], [0, 0, 0.35])
  for (const sd of SIDES) k.add('tail', box(0.2, 0.01, 0.006), [sd * 0.23, ty + 0.01, tz - 0.003], [0, 0, sd * -0.12])
  for (const sd of SIDES) k.add('black', new ConeGeometry(0.012, 0.05, 6), [sd * 0.12, 0.272, tz + 0.01], [0, 0, -sd * 0.5])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.18, -0.12, 0.12, 0.18]) {
    k.add('black', new CylinderGeometry(0.019, 0.019, 0.04, 14), [x, 0.11, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('tail', disc(0.014, 14), [x, 0.11, tz - 0.0245], [0, Math.PI, 0])
    k.add('amber', new ConeGeometry(0.012, 0.05, 10), [x, 0.11, tz - 0.05], [-Math.PI / 2, 0, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.72, 0.03, 0.08), [0, 0.085, tz + 0.03])
    for (const x of [-0.27, -0.2, 0.2, 0.27]) k.add('black', slab([[0, 0], [0.08, 0], [0.08, 0.05]], 0.008), [x, 0.07, tz + 0.06], [0, Math.PI / 2, 0])
  }
  // A glowing ring set in the engine deck: the heart of the fire.
  k.add('amber', new TorusGeometry(0.035, 0.005, 6, 24), [0, S.y(0, -0.4) + 0.012, -0.4], [Math.PI / 2, 0, 0])

  // Rebuilt for the bundle (2026-12-18, PI 140): a blower burning through the hood, its intake
  // glowing, with two stacks breathing fire; molten light round every wheel arch.
  if (!fit.hood) {
    const bz = 0.4
    const by = S.y(0, bz)
    k.add('black', rbox(0.13, 0.06, 0.16, 0.012), [0, by + 0.02, bz])
    for (let i = 0; i < 5; i++) k.add('dark', box(0.135, 0.004, 0.006), [0, by + 0.005 + i * 0.01, bz + 0.081])
    k.add('black', rbox(0.15, 0.03, 0.09, 0.01), [0, by + 0.065, bz + 0.02])
    k.add('amber', box(0.12, 0.016, 0.004), [0, by + 0.065, bz + 0.066])
    for (const sd of SIDES) {
      k.add('black', new CylinderGeometry(0.014, 0.017, 0.08, 12), [sd * 0.05, by + 0.1, bz - 0.04])
      k.add('tail', disc(0.011, 12), [sd * 0.05, by + 0.141, bz - 0.04], [-Math.PI / 2, 0, 0])
      k.add('amber', new ConeGeometry(0.01, 0.04, 8), [sd * 0.05, by + 0.16, bz - 0.04])
    }
  }
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const pts: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const a = (i / 8) * Math.PI
      pts.push([sd * (wellX(S, zz, R) + 0.006), r + Math.sin(a) * (R + 0.006), zz + Math.cos(a) * (R + 0.006)])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'amber', pts[i], pts[i + 1], 0.004, 0.004)
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}

// The turn that points a cylinder (along y) from a to b.
function dirEuler(a: V3, b: V3): V3 {
  const dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2]
  const len = Math.hypot(dx, dy, dz) || 1
  // Pitch about x tips y toward z; then roll about z tips it toward x.
  const pitch = Math.atan2(dz, dy)
  const roll = -Math.asin(Math.max(-1, Math.min(1, dx / len)))
  return [pitch, 0, roll]
}
