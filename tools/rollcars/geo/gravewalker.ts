import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, interior, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, lampPod, sheet, tube, wellX, type V3 } from './kit'

// Gravewalker: the Endless Depths' floor 25 prize (Roblox only). A grave digger's pickup, jacked up
// on big tyres: a chopped cab, a V8 standing out of the hood with a skull for its air cleaner, a
// coffin strapped down in a bed fenced with iron cemetery railings, shovels and a pickaxe lashed to
// the cab's back, a lantern on each side of a roof rack, a grille of ribs between round lamps, a
// winch and hooks on the bumper, and a headstone for a tailgate. Our own drawing; the name is
// invented.

export const GRAVEWALKER = { len: 1.46, wid: 0.8, wheel: 0.18 }

export function gravewalkerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = GRAVEWALKER.wheel
  const wz = GRAVEWALKER.len * 0.33
  const fz = 0.7
  const tz = -0.74

  // A square-shouldered, high-riding body: a blunt nose, a level beltline, the bed's flanks tall.
  const body = new Loft([
    bodyRing(fz, 0.29, 0.17, 0.29, 0.312, 0.23, 0.32, true),
    bodyRing(0.67, 0.34, 0.155, 0.304, 0.33, 0.25, 0.336, true),
    bodyRing(0.56, 0.37, 0.145, 0.312, 0.34, 0.26, 0.346, true),
    bodyRing(0.4, 0.376, 0.145, 0.314, 0.342, 0.26, 0.35, true),
    bodyRing(0.24, 0.368, 0.145, 0.316, 0.342, 0.27, 0.352, true),
    bodyRing(0.0, 0.364, 0.145, 0.318, 0.342, 0.28, 0.35, true),
    bodyRing(-0.18, 0.366, 0.145, 0.32, 0.342, 0.28, 0.348, true),
    bodyRing(-0.36, 0.376, 0.145, 0.322, 0.344, 0.28, 0.346, true),
    bodyRing(-0.56, 0.376, 0.15, 0.322, 0.344, 0.28, 0.346, true),
    bodyRing(-0.7, 0.362, 0.16, 0.32, 0.34, 0.28, 0.344, true),
    bodyRing(tz, 0.35, 0.17, 0.316, 0.336, 0.27, 0.34, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The chopped cab: a narrow slit of glass all round under a heavy painted roof.
  const glass = new Loft([
    glassRing(0.27, 0.32, 0.342, 0.29, 0.352, true),
    glassRing(0.2, 0.322, 0.344, 0.284, 0.438, true),
    glassRing(0.12, 0.324, 0.344, 0.284, 0.478, true),
    glassRing(0.0, 0.324, 0.344, 0.286, 0.486, true),
    glassRing(-0.1, 0.322, 0.344, 0.284, 0.482, true),
    glassRing(-0.15, 0.316, 0.344, 0.278, 0.466, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.13, -0.15], pillar: [0.27, 0.13], belt: [0.27, -0.145] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.02, 0.2)
  for (const sd of SIDES) {
    // The cab's back corners in paint, and a round mirror on a stalk.
    h.bar(k, 'paint', [sd * 0.326, 0.345, -0.12], [sd * 0.288, roofY(-0.12) - 0.012, -0.12], 0.05)
    h.bar(k, 'black', [sd * 0.33, 0.35, 0.2], [sd * 0.41, 0.4, 0.19], 0.008)
    k.add('black', new CylinderGeometry(0.03, 0.03, 0.014, 16), [sd * 0.415, 0.41, 0.19], [Math.PI / 2, 0, 0])
    k.add('chrome', disc(0.025, 16), [sd * 0.415, 0.41, 0.182], [0, Math.PI, 0])
  }

  const R = 0.212
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  // Big round fenders standing out over every wheel, in paint, with a riveted iron lip.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const out = wellX(S, zz, R) + 0.022
    const at = (i: number, x: number, up: number): V3 => {
      const a = 0.16 + (i / 14) * (Math.PI - 0.32)
      return [sd * x, r + Math.sin(a) * (R + up), zz + Math.cos(a) * (R + up)]
    }
    const top: V3[][] = []
    const under: V3[][] = []
    for (let i = 0; i <= 14; i++) {
      top.push([at(i, 0.26, 0.004), at(i, 0.33, 0.02), at(i, out - 0.02, 0.02), at(i, out, 0.008)])
      under.push([at(i, 0.26, 0.0), at(i, out, 0.002)])
    }
    k.add('paint', sheet(top, [0, 1, 0]))
    k.add('black', sheet(under, [0, -1, 0]))
    const lip = Array.from({ length: 15 }, (_, i) => at(i, out, 0.006))
    tube(k, 'black', lip, 0.011, 24, 6)
    for (let i = 1; i < 14; i += 2) k.add('chrome', new SphereGeometry(0.006, 6, 5), at(i, out + 0.01, 0.006))
  }

  // The V8 standing out of the hood: block, finned heads, four short stacks a side, and on top a
  // skull for its air cleaner, embers in its eyes.
  if (!fit.hood) {
    const ez = 0.46
    const y0 = S.y(0, ez)
    k.add('black', rbox(0.22, 0.05, 0.24, 0.01), [0, y0 + 0.012, ez])
    k.add('dash', rbox(0.13, 0.09, 0.2, 0.012), [0, y0 + 0.05, ez])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.052, 0.036, 0.21, 0.01), [sd * 0.085, y0 + 0.062, ez], [0, 0, sd * -0.6])
      for (let i = 0; i < 4; i++) {
        const z = ez + 0.075 - i * 0.05
        tube(k, 'chrome', [[sd * 0.1, y0 + 0.045, z], [sd * 0.15, y0 + 0.05, z], [sd * 0.175, y0 + 0.095, z - 0.012]], 0.011, 8, 7)
        k.add('black', disc(0.008, 8), [sd * 0.1755, y0 + 0.0975, z - 0.0125], [-Math.PI / 2, 0, 0])
      }
    }
    const sy = y0 + 0.145
    k.add('chrome', new CylinderGeometry(0.055, 0.065, 0.02, 20), [0, y0 + 0.1, ez])
    k.add('cream', new SphereGeometry(0.062, 18, 14), [0, sy + 0.008, ez - 0.006], [0, 0, 0], [1, 0.92, 1.12])
    k.add('cream', rbox(0.07, 0.044, 0.05, 0.012), [0, sy - 0.034, ez + 0.04])
    for (const sd of SIDES) {
      k.add('black', new SphereGeometry(0.018, 10, 8), [sd * 0.025, sy + 0.004, ez + 0.054], [0, 0, 0], [1, 1.05, 0.6])
      k.add('tail', new SphereGeometry(0.007, 8, 6), [sd * 0.025, sy + 0.003, ez + 0.063])
      k.add('cream', rbox(0.012, 0.016, 0.05, 0.004), [sd * 0.046, sy - 0.016, ez + 0.036])
    }
    k.add('black', poly([[-0.007, 0], [0.007, 0], [0, 0.018]]), [0, sy - 0.024, ez + 0.0665])
    for (let i = 0; i < 6; i++) k.add('black', box(0.0025, 0.02, 0.003), [-0.0225 + i * 0.009, sy - 0.044, ez + 0.066])
    // Louvres down both sides of the hood.
    for (const sd of SIDES) for (let i = 0; i < 6; i++) S.top('black', box(0.07, 0.01, 0.006), sd * 0.27, 0.58 - i * 0.045, 0.004)
  }

  // Nose: a tall grille of ribs round a spine, round lamps in iron buckets, a timber-and-iron
  // bumper with a winch, its hook and two tow rings.
  const gy = 0.24
  k.add('black', rbox(0.26, 0.13, 0.014, 0.012), [0, gy, fz + 0.002])
  k.add('chrome', rbox(0.018, 0.13, 0.014, 0.005), [0, gy, fz + 0.012])
  for (const sd of SIDES) for (let i = 0; i < 5; i++) {
    const y = gy + 0.046 - i * 0.023
    const w = 0.1 - Math.abs(i - 1.6) * 0.008
    tube(k, 'cream', [[sd * 0.006, y + 0.008, fz + 0.014], [sd * w * 0.6, y + 0.01, fz + 0.022], [sd * w, y - 0.004, fz + 0.01]], 0.0055, 8, 6)
  }
  for (const sd of SIDES) {
    lampPod(k, sd * 0.215, 0.262, fz + 0.022, 0.048, 1)
    k.add('amber', disc(0.014, 12), [sd * 0.29, 0.2, fz - 0.004])
  }
  if (!fit.kit) {
    k.add('wood', rbox(0.74, 0.05, 0.05, 0.008), [0, 0.15, fz + 0.045])
    for (const x of [-0.33, -0.17, 0.17, 0.33]) k.add('black', box(0.03, 0.058, 0.056), [x, 0.15, fz + 0.046])
    k.add('black', rbox(0.17, 0.05, 0.05, 0.008), [0, 0.198, fz + 0.045])
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.12, 12), [0, 0.202, fz + 0.056], [0, 0, Math.PI / 2])
    k.add('tail', new TorusGeometry(0.014, 0.005, 6, 12, 4.4), [0, 0.146, fz + 0.078])
    for (const sd of SIDES) k.add('chrome', new TorusGeometry(0.02, 0.006, 6, 14), [sd * 0.25, 0.142, fz + 0.078])
    // Side steps of pipe, on brackets.
    for (const sd of SIDES) {
      const x = sd * (S.side(0) + 0.03)
      tube(k, 'black', [[x - sd * 0.05, 0.15, 0.22], [x, 0.125, 0.18], [x, 0.125, -0.18], [x - sd * 0.05, 0.15, -0.22]], 0.013, 20, 7)
      for (const z of [0.1, 0, -0.1]) k.add('chrome', box(0.026, 0.004, 0.05), [x, 0.139, z])
    }
  }

  // Doors: seams, iron strap hinges and ring handles, a pale skull painted on each.
  for (const sd of SIDES) {
    for (const z of [0.2, -0.13]) S.wall('dark', plane(0.004, 0.15), sd, z, 0.24, 0.004, 0)
    for (const y of [0.29, 0.2]) S.wall('black', rbox(0.1, 0.014, 0.008, 0.003), sd, 0.14, y, 0.005)
    k.add('chrome', new TorusGeometry(0.012, 0.0035, 5, 12), [sd * (S.side(-0.09) + 0.007), 0.28, -0.09], [0, Math.PI / 2, 0])
    S.wall('cream', new CylinderGeometry(0.036, 0.036, 0.004, 20).rotateX(Math.PI / 2), sd, 0.03, 0.254, 0.004)
    S.wall('cream', box(0.036, 0.026, 0.004), sd, 0.03, 0.214, 0.004)
    for (const dx of [-0.014, 0.014]) S.wall('black', new CylinderGeometry(0.009, 0.009, 0.004, 12).rotateX(Math.PI / 2), sd, 0.03 + dx, 0.25, 0.0065)
    for (const dx of [-0.009, 0, 0.009]) S.wall('black', box(0.0025, 0.016, 0.004), sd, 0.03 + dx, 0.208, 0.0065)
  }

  // The bed: a dark timber floor inside iron cemetery railings, spiked, with a taller post and a
  // ball at each corner.
  const by = 0.35
  const bz0 = -0.21, bz1 = -0.7
  k.add('wood', box(0.62, 0.012, bz0 - bz1), [0, by, (bz0 + bz1) / 2])
  for (let i = 0; i < 5; i++) k.add('black', box(0.004, 0.003, bz0 - bz1), [-0.2 + i * 0.1, by + 0.0075, (bz0 + bz1) / 2])
  for (const sd of SIDES) {
    const x = sd * 0.325
    for (const y of [by + 0.03, by + 0.1]) k.add('black', box(0.008, 0.008, bz0 - bz1), [x, y, (bz0 + bz1) / 2])
    for (let i = 0; i <= 10; i++) {
      const z = bz0 + ((bz1 - bz0) * i) / 10
      const post = i === 0 || i === 10
      const top = post ? 0.16 : 0.13
      k.add('black', post ? box(0.018, top, 0.018) : new CylinderGeometry(0.0035, 0.0035, top, 6), [x, by + top / 2, z])
      if (post) k.add('black', new SphereGeometry(0.014, 10, 8), [x, by + top + 0.01, z])
      else k.add('black', new ConeGeometry(0.008, 0.024, 4), [x, by + top + 0.01, z])
    }
  }

  // The coffin, strapped down with two iron bands, brass handles and a brass lozenge on its lid.
  const cof: [number, number][] = [[-0.07, 0], [0.07, 0], [0.12, 0.14], [0.075, 0.44], [-0.075, 0.44], [-0.12, 0.14]]
  const cz = -0.235
  k.add('wood', slab(cof, 0.09), [0, by + 0.052, cz], [-Math.PI / 2, 0, 0])
  k.add('dark', slab(cof.map(([a, b]) => [a * 1.05, (b - 0.22) * 1.03 + 0.22] as [number, number]), 0.012), [0, by + 0.103, cz], [-Math.PI / 2, 0, 0])
  k.add('wood', slab(cof.map(([a, b]) => [a * 0.9, (b - 0.22) * 0.93 + 0.22] as [number, number]), 0.02), [0, by + 0.118, cz], [-Math.PI / 2, 0, 0])
  k.add('amber', slab([[0, -0.07], [0.036, 0], [0, 0.07], [-0.036, 0]], 0.006), [0, by + 0.129, cz - 0.19], [-Math.PI / 2, 0, 0])
  k.add('dark', slab([[0, -0.05], [0.025, 0], [0, 0.05], [-0.025, 0]], 0.006), [0, by + 0.131, cz - 0.19], [-Math.PI / 2, 0, 0])
  for (const z of [cz - 0.055, cz - 0.33]) {
    const w = z > cz - 0.1 ? 0.2 : 0.18
    k.add('black', box(w + 0.03, 0.005, 0.022), [0, by + 0.131, z])
    for (const sd of SIDES) k.add('black', box(0.005, 0.12, 0.022), [sd * (w / 2 + 0.014), by + 0.07, z])
  }
  for (const sd of SIDES) for (const t of [0.19, 0.34]) {
    const hw = 0.12 - (0.045 * (t - 0.14)) / 0.3
    k.add('amber', new TorusGeometry(0.016, 0.0035, 5, 12, Math.PI), [sd * (hw + 0.004), by + 0.062, cz - t], [Math.PI, Math.PI / 2, 0])
  }

  // Lashed to the cab's back: two shovels and a pickaxe, blades up.
  const backZ = -0.185
  for (const [x, lean] of [[-0.2, 0.14], [0.2, -0.14]] as [number, number][]) {
    const top: V3 = [x + lean * 0.35, by + 0.2, backZ]
    beam(k, 'wood', [x - lean * 0.1, by + 0.01, backZ], top, 0.012)
    k.add('chrome', slab([[-0.032, 0], [0.032, 0], [0.036, 0.045], [0, 0.085], [-0.036, 0.045]], 0.006), [top[0], top[1] - 0.004, backZ], [0, 0, -lean * 0.9])
  }
  beam(k, 'wood', [0, by + 0.01, backZ], [0, by + 0.23, backZ], 0.013)
  tube(k, 'chrome', [[-0.085, by + 0.185, backZ], [0, by + 0.226, backZ], [0.085, by + 0.185, backZ]], 0.008, 12, 6)
  k.add('black', box(0.56, 0.014, 0.012), [0, by + 0.085, backZ - 0.01])

  // The roof rack: four lamps along its front and an old iron lantern hung at each side.
  const rz = 0.085
  const ry = roofY(rz) + 0.03
  k.add('black', box(0.52, 0.012, 0.012), [0, ry, rz])
  for (const x of [-0.2, 0.2]) k.add('black', box(0.012, 0.034, 0.012), [x, ry - 0.016, rz])
  for (let i = 0; i < 4; i++) lampPod(k, -0.165 + i * 0.11, ry + 0.032, rz + 0.012, 0.03, 1, i === 0 || i === 3 ? 'amber' : 'lamp')
  for (const sd of SIDES) {
    const x = sd * 0.33
    beam(k, 'black', [sd * 0.24, ry, rz], [x, ry + 0.012, rz], 0.009)
    k.add('chrome', new TorusGeometry(0.012, 0.003, 5, 10), [x, ry, rz])
    k.add('black', new ConeGeometry(0.026, 0.022, 6), [x, ry - 0.022, rz])
    k.add('amber', new CylinderGeometry(0.014, 0.014, 0.04, 8), [x, ry - 0.052, rz])
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + 0.78
      k.add('black', box(0.004, 0.042, 0.004), [x + Math.cos(a) * 0.02, ry - 0.052, rz + Math.sin(a) * 0.02])
    }
    k.add('black', new CylinderGeometry(0.024, 0.026, 0.01, 8), [x, ry - 0.077, rz])
  }

  // Tail: a headstone for a tailgate (rounded top, a carved skull and worn lines), red lanterns
  // either side, the bumper, a chain and two stacks up the cab's corners.
  const stone: [number, number][] = [[-0.2, 0.18], [0.2, 0.18], [0.2, 0.42]]
  for (let i = 1; i < 10; i++) {
    const a = (i / 10) * Math.PI
    stone.push([Math.cos(a) * 0.2, 0.42 + Math.sin(a) * 0.1])
  }
  stone.push([-0.2, 0.42])
  k.add('dash', slab(stone, 0.034), [0, 0, tz - 0.012])
  k.add('chrome', slab(stone.map(([x, y]) => [x * 0.88, (y - 0.34) * 0.9 + 0.34] as [number, number]), 0.008), [0, 0, tz - 0.03])
  k.add('cream', new SphereGeometry(0.042, 16, 10), [0, 0.434, tz - 0.034], [0, 0, 0], [1, 0.95, 0.4])
  k.add('cream', rbox(0.044, 0.03, 0.014, 0.005), [0, 0.39, tz - 0.037])
  for (const sd of SIDES) k.add('black', new SphereGeometry(0.011, 10, 8), [sd * 0.017, 0.43, tz - 0.049], [0, 0, 0], [1, 1.1, 0.5])
  for (let i = 0; i < 4; i++) k.add('black', box(0.0025, 0.018, 0.004), [-0.0135 + i * 0.009, 0.385, tz - 0.0435])
  for (let i = 0; i < 3; i++) k.add('black', box(0.2 - i * 0.05, 0.009, 0.006), [0, 0.33 - i * 0.026, tz - 0.0355])
  k.add('chrome', rbox(0.11, 0.032, 0.005, 0.004), [0, 0.222, tz - 0.037])
  for (const sd of SIDES) {
    k.add('black', rbox(0.066, 0.09, 0.02, 0.006), [sd * 0.29, 0.262, tz - 0.004])
    for (const y of [0.284, 0.24]) k.add('tail', disc(0.018, 14), [sd * 0.29, y, tz - 0.0155], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('wood', rbox(0.72, 0.045, 0.045, 0.008), [0, 0.148, tz - 0.035])
    for (const x of [-0.32, 0.32]) k.add('black', box(0.03, 0.052, 0.052), [x, 0.148, tz - 0.036])
    for (let i = 0; i < 21; i++) {
      const t = i / 20
      k.add('chrome', new TorusGeometry(0.0115, 0.0035, 4, 8), [-0.2 + t * 0.4, 0.128 - Math.sin(t * Math.PI) * 0.034, tz - 0.058], [0, i % 2 ? Math.PI / 2 : 0, Math.PI / 2])
    }
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    const x = sd * 0.285
    tube(k, 'chrome', [[x, 0.34, -0.185], [x, 0.52, -0.185], [x, 0.555, -0.215]], 0.018, 12, 10)
    k.add('black', disc(0.014, 10), [x, 0.5555, -0.2165], [-Math.PI / 2 - 0.9, 0, 0])
    for (const y of [0.42, 0.47]) k.add('black', new TorusGeometry(0.0195, 0.003, 5, 12), [x, y, -0.185], [Math.PI / 2, 0, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
