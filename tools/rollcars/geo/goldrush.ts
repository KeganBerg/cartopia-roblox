import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, interior, plane, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, lampPod, sheet, tube, wellX, type V3 } from './kit'

// Gold Rush: the Daily Treasure Hunt's 50-chest prize (Roblox only, shared/TreasureHunt
// MILESTONES, Kegan's "Build it as planned" 2026-12-23). A prospector's off-roader trimmed in
// gold: a square, high-riding body on big tyres, a cab with a gold roll hoop and a light bar, gold
// pinstripes down the beltline, gold-lipped fenders, a gold grille of upright bars between round
// lamps, a snorkel, a winch on a tube bumper, and in the bed an ore crate heaped with gold nuggets,
// a gold pan, a pickaxe and a shovel lashed down, a lantern on the rack and a spare tyre with a gold
// rim on the tailgate. Our own drawing; the name is invented.

export const GOLDRUSH = { len: 1.46, wid: 0.8, wheel: 0.18 }

const GOLD: Part = 'amber'

export function goldrushGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = GOLDRUSH.wheel
  const wz = GOLDRUSH.len * 0.33
  const fz = 0.7
  const tz = -0.74

  // A square-shouldered, high-riding body: a blunt nose, a level beltline, tall bed sides.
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

  // The cab: an upright glasshouse, taller than a pickup's, under a painted roof.
  const glass = new Loft([
    glassRing(0.27, 0.32, 0.342, 0.29, 0.352, true),
    glassRing(0.2, 0.322, 0.344, 0.282, 0.47, true),
    glassRing(0.12, 0.324, 0.344, 0.28, 0.52, true),
    glassRing(0.0, 0.324, 0.344, 0.282, 0.53, true),
    glassRing(-0.1, 0.322, 0.344, 0.282, 0.526, true),
    glassRing(-0.15, 0.316, 0.344, 0.276, 0.508, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.13, -0.15], pillar: [0.27, 0.13], belt: [0.27, -0.145] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.02, 0.2)
  for (const sd of SIDES) {
    // The cab's back corners in paint, a square mirror on a gold stalk.
    h.bar(k, 'paint', [sd * 0.326, 0.345, -0.12], [sd * 0.286, roofY(-0.12) - 0.012, -0.12], 0.05)
    h.bar(k, GOLD, [sd * 0.33, 0.35, 0.2], [sd * 0.41, 0.4, 0.19], 0.008)
    k.add('black', rbox(0.05, 0.04, 0.014, 0.006), [sd * 0.415, 0.41, 0.19])
    k.add('chrome', box(0.042, 0.032, 0.002), [sd * 0.415, 0.41, 0.1825])
  }

  // Wheel wells and big square-shouldered fenders, each lipped in gold with rivets.
  const R = 0.212
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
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
    tube(k, GOLD, lip, 0.011, 24, 6)
    for (let i = 1; i < 14; i += 2) k.add('chrome', new SphereGeometry(0.006, 6, 5), at(i, out + 0.01, 0.006))
  }

  // The hood: a raised power bulge with gold louvres and two gold hood pins, a snorkel up the
  // right-hand pillar.
  if (!fit.hood) {
    const ez = 0.47
    const y0 = S.y(0, ez)
    k.add('paint', rbox(0.24, 0.04, 0.3, 0.018), [0, y0 + 0.012, ez])
    for (let i = 0; i < 5; i++) k.add(GOLD, box(0.16, 0.006, 0.01), [0, y0 + 0.034, ez + 0.1 - i * 0.045])
    for (const sd of SIDES) {
      k.add(GOLD, new CylinderGeometry(0.012, 0.012, 0.008, 12), [sd * 0.22, S.y(sd * 0.22, 0.62) + 0.004, 0.62])
      k.add('chrome', new TorusGeometry(0.01, 0.0025, 5, 10), [sd * 0.22, S.y(sd * 0.22, 0.62) + 0.012, 0.62], [Math.PI / 2, 0, 0])
    }
  }
  if (!fit.exhaust) {
    const x = 0.345
    tube(k, 'black', [[x, 0.3, 0.42], [x + 0.012, 0.34, 0.33], [x - 0.008, 0.44, 0.27], [x - 0.04, 0.53, 0.22], [x - 0.04, 0.57, 0.22]], 0.017, 16, 10)
    k.add('black', rbox(0.05, 0.034, 0.06, 0.01), [x - 0.04, 0.585, 0.235])
    k.add(GOLD, box(0.052, 0.006, 0.062), [x - 0.04, 0.57, 0.235])
    for (const y of [0.4, 0.48]) k.add(GOLD, new TorusGeometry(0.019, 0.003, 5, 12), [x - 0.015, y, 0.255], [Math.PI / 2 - 0.5, 0, 0])
  }

  // Nose: a gold grille of upright bars in a black surround, round lamps in gold rings, amber
  // markers, a tube bumper with a winch, its hook and two gold tow rings.
  const gy = 0.24
  k.add('black', rbox(0.27, 0.13, 0.014, 0.012), [0, gy, fz + 0.002])
  k.add(GOLD, rbox(0.28, 0.012, 0.016, 0.004), [0, gy + 0.066, fz + 0.006])
  k.add(GOLD, rbox(0.28, 0.012, 0.016, 0.004), [0, gy - 0.066, fz + 0.006])
  for (let i = 0; i < 7; i++) k.add(GOLD, box(0.012, 0.12, 0.012), [-0.105 + i * 0.035, gy, fz + 0.012])
  for (const sd of SIDES) {
    k.add(GOLD, new TorusGeometry(0.05, 0.007, 6, 20), [sd * 0.215, 0.262, fz + 0.02])
    lampPod(k, sd * 0.215, 0.262, fz + 0.022, 0.048, 1)
    k.add('amber', disc(0.014, 12), [sd * 0.29, 0.2, fz - 0.004])
  }
  if (!fit.kit) {
    tube(k, 'black', [[-0.36, 0.15, fz + 0.02], [-0.34, 0.15, fz + 0.05], [0.34, 0.15, fz + 0.05], [0.36, 0.15, fz + 0.02]], 0.02, 20, 10)
    tube(k, 'black', [[-0.18, 0.15, fz + 0.05], [-0.15, 0.24, fz + 0.06], [0.15, 0.24, fz + 0.06], [0.18, 0.15, fz + 0.05]], 0.012, 16, 8)
    k.add('black', rbox(0.17, 0.05, 0.05, 0.008), [0, 0.19, fz + 0.045])
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.12, 12), [0, 0.194, fz + 0.056], [0, 0, Math.PI / 2])
    k.add(GOLD, rbox(0.03, 0.03, 0.016, 0.006), [0, 0.194, fz + 0.08])
    k.add('tail', new TorusGeometry(0.014, 0.005, 6, 12, 4.4), [0, 0.15, fz + 0.08])
    for (const sd of SIDES) k.add(GOLD, new TorusGeometry(0.02, 0.006, 6, 14), [sd * 0.25, 0.142, fz + 0.075])
    // Rock sliders of pipe down each sill, on brackets, gold step plates.
    for (const sd of SIDES) {
      const x = sd * (S.side(0) + 0.03)
      tube(k, 'black', [[x - sd * 0.05, 0.15, 0.22], [x, 0.125, 0.18], [x, 0.125, -0.18], [x - sd * 0.05, 0.15, -0.22]], 0.013, 20, 7)
      for (const z of [0.1, 0, -0.1]) k.add(GOLD, box(0.026, 0.004, 0.05), [x, 0.139, z])
    }
  }

  // Doors: seams, black handles, a gold pinstripe down the beltline and a gold coin badge.
  for (const sd of SIDES) {
    for (const z of [0.2, -0.13]) S.wall('dark', plane(0.004, 0.15), sd, z, 0.24, 0.004, 0)
    S.wall('black', rbox(0.05, 0.012, 0.008, 0.004), sd, -0.08, 0.29, 0.005)
    S.wall(GOLD, box(1.32, 0.008, 0.004), sd, -0.02, 0.31, 0.004)
    S.wall(GOLD, box(1.2, 0.004, 0.004), sd, -0.02, 0.296, 0.004)
    S.wall('black', new CylinderGeometry(0.04, 0.04, 0.004, 20).rotateX(Math.PI / 2), sd, 0.04, 0.23, 0.004)
    S.wall(GOLD, new CylinderGeometry(0.034, 0.034, 0.004, 20).rotateX(Math.PI / 2), sd, 0.04, 0.23, 0.006)
    S.wall('black', new CylinderGeometry(0.025, 0.025, 0.004, 20).rotateX(Math.PI / 2), sd, 0.04, 0.23, 0.008)
    S.wall(GOLD, new CylinderGeometry(0.021, 0.021, 0.004, 20).rotateX(Math.PI / 2), sd, 0.04, 0.23, 0.01)
  }

  // A gold roll hoop over the bed's front, a light bar of five lamps on the roof.
  const rz = 0.06
  const ry = roofY(rz) + 0.028
  k.add('black', box(0.5, 0.034, 0.04), [0, ry, rz])
  for (let i = 0; i < 5; i++) lampPod(k, -0.18 + i * 0.09, ry, rz + 0.022, 0.016, 1)
  for (const x of [-0.22, 0.22]) k.add(GOLD, box(0.014, 0.03, 0.014), [x, ry - 0.026, rz])
  const by = 0.35
  const hz = -0.24
  for (const sd of SIDES) beam(k, GOLD, [sd * 0.3, by, hz], [sd * 0.27, by + 0.2, hz], 0.022)
  tube(k, GOLD, [[-0.27, by + 0.2, hz], [-0.2, by + 0.235, hz], [0.2, by + 0.235, hz], [0.27, by + 0.2, hz]], 0.012, 16, 10)
  for (const sd of SIDES) beam(k, GOLD, [sd * 0.27, by + 0.2, hz], [sd * 0.3, by, -0.42], 0.016)

  // The bed: a timber floor inside black side rails, with gold-capped corner posts.
  const bz0 = -0.2, bz1 = -0.7
  k.add('wood', box(0.62, 0.012, bz0 - bz1), [0, by, (bz0 + bz1) / 2])
  for (let i = 0; i < 5; i++) k.add('black', box(0.004, 0.003, bz0 - bz1), [-0.2 + i * 0.1, by + 0.0075, (bz0 + bz1) / 2])
  for (const sd of SIDES) {
    const x = sd * 0.325
    k.add('black', box(0.018, 0.014, bz0 - bz1), [x, by + 0.07, (bz0 + bz1) / 2])
    for (const z of [bz0, (bz0 + bz1) / 2, bz1]) {
      k.add('black', box(0.016, 0.07, 0.016), [x, by + 0.035, z])
      k.add(GOLD, new SphereGeometry(0.011, 10, 8), [x, by + 0.085, z])
    }
  }

  // The ore crate: planked, iron corners and bands, heaped with gold nuggets.
  const cz = -0.5
  const cw = 0.34, cd = 0.2, ch = 0.11
  k.add('wood', box(cw, ch, cd), [0, by + 0.006 + ch / 2, cz])
  for (let i = 1; i < 4; i++) {
    for (const sd of SIDES) k.add('dark', box(0.004, ch - 0.01, 0.003), [sd * (cw / 2 + 0.0015), by + 0.006 + ch / 2, cz - cd / 2 + (cd * i) / 4], [0, Math.PI / 2, 0])
    k.add('dark', box(cw - 0.01, 0.003, 0.004), [0, by + 0.006 + (ch * i) / 4, cz + cd / 2 + 0.0015])
    k.add('dark', box(cw - 0.01, 0.003, 0.004), [0, by + 0.006 + (ch * i) / 4, cz - cd / 2 - 0.0015])
  }
  for (const sx of SIDES) for (const sz of SIDES) k.add('black', box(0.016, ch + 0.004, 0.016), [sx * (cw / 2 - 0.004), by + 0.006 + ch / 2, cz + sz * (cd / 2 - 0.004)])
  for (const y of [0.025, 0.085]) {
    k.add('black', box(cw + 0.006, 0.01, 0.004), [0, by + y, cz + cd / 2 + 0.002])
    k.add('black', box(cw + 0.006, 0.01, 0.004), [0, by + y, cz - cd / 2 - 0.002])
  }
  const heapY = by + 0.006 + ch
  k.add(GOLD, new SphereGeometry(0.1, 18, 10, 0, Math.PI * 2, 0, Math.PI / 2), [0, heapY - 0.01, cz], [0, 0, 0], [1.6, 0.5, 0.95])
  const nuggets: [number, number, number][] = [
    [-0.11, 0.02, -0.04], [-0.06, 0.04, 0.05], [0.0, 0.05, -0.02], [0.06, 0.04, 0.04], [0.11, 0.02, -0.05],
    [-0.03, 0.05, 0.0], [0.03, 0.045, -0.06], [-0.13, 0.012, 0.06], [0.13, 0.012, 0.06], [0.08, 0.03, -0.07],
    [-0.08, 0.03, -0.07], [0.0, 0.035, 0.07],
  ]
  for (const [i, [x, y, z]] of nuggets.entries()) {
    const s = 0.016 + (i % 3) * 0.004
    k.add(GOLD, new SphereGeometry(s, 7, 5), [x, heapY + y, cz + z], [i * 0.7, i * 1.3, 0], [1.2, 0.8, 1])
  }

  // Lashed beside it: a gold pan on the right, a pickaxe and a shovel on the left, a strap over.
  k.add('dark', new CylinderGeometry(0.075, 0.05, 0.02, 20), [0.24, by + 0.075, -0.33], [0, 0, Math.PI / 2 - 0.2])
  k.add(GOLD, new CylinderGeometry(0.066, 0.042, 0.004, 20), [0.229, by + 0.077, -0.33], [0, 0, Math.PI / 2 - 0.2])
  k.add('chrome', new TorusGeometry(0.075, 0.004, 5, 24), [0.248, by + 0.074, -0.33], [0, Math.PI / 2, 0.2])
  beam(k, 'wood', [-0.25, by + 0.03, -0.22], [-0.25, by + 0.03, -0.66], 0.012)
  tube(k, 'chrome', [[-0.25, by + 0.03 - 0.075, -0.64], [-0.25, by + 0.045, -0.66], [-0.25, by + 0.03 + 0.075, -0.64]], 0.008, 12, 6)
  beam(k, 'wood', [-0.2, by + 0.025, -0.23], [-0.2, by + 0.025, -0.58], 0.01)
  k.add('chrome', slab([[-0.032, 0], [0.032, 0], [0.036, 0.045], [0, 0.085], [-0.036, 0.045]], 0.006), [-0.2, by + 0.025, -0.58], [Math.PI / 2, 0, 0])
  k.add('black', box(0.62, 0.006, 0.02), [0, by + 0.06, -0.45])

  // A miner's lantern hung off the roll hoop.
  {
    const x = 0, y = by + 0.2, z = hz - 0.03
    k.add('black', new TorusGeometry(0.012, 0.003, 5, 10), [x, y + 0.02, z])
    k.add('black', new ConeGeometry(0.026, 0.022, 6), [x, y - 0.0, z])
    k.add('lamp', new CylinderGeometry(0.014, 0.014, 0.038, 8), [x, y - 0.03, z])
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + 0.78
      k.add(GOLD, box(0.004, 0.04, 0.004), [x + Math.cos(a) * 0.02, y - 0.03, z + Math.sin(a) * 0.02])
    }
    k.add('black', new CylinderGeometry(0.024, 0.026, 0.01, 8), [x, y - 0.054, z])
  }

  // Tail: a black tailgate with a gold bar across it, the spare on a swing-out carrier with a gold
  // rim, red lamps in black housings, the bumper and two gold tow rings.
  k.add('black', rbox(0.6, 0.15, 0.012, 0.006), [0, 0.3, tz - 0.006])
  k.add(GOLD, box(0.56, 0.012, 0.004), [0, 0.345, tz - 0.013])
  for (const sd of SIDES) {
    k.add('black', rbox(0.066, 0.09, 0.02, 0.006), [sd * 0.29, 0.262, tz - 0.004])
    for (const y of [0.284, 0.24]) k.add('tail', disc(0.018, 14), [sd * 0.29, y, tz - 0.0155], [0, Math.PI, 0])
  }
  {
    const sy = 0.33, sz = tz - 0.07
    k.add('black', new CylinderGeometry(0.11, 0.11, 0.07, 24), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('black', new TorusGeometry(0.11, 0.025, 8, 24), [0, sy, sz])
    k.add(GOLD, new CylinderGeometry(0.065, 0.065, 0.074, 20), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.078, 12), [0, sy, sz], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2
      k.add('chrome', new SphereGeometry(0.006, 6, 5), [Math.cos(a) * 0.04, sy + Math.sin(a) * 0.04, sz - 0.038])
    }
    for (let i = 0; i < 16; i++) {
      const a = (i / 16) * Math.PI * 2
      k.add('black', box(0.022, 0.012, 0.076), [Math.cos(a) * 0.132, sy + Math.sin(a) * 0.132, sz], [0, 0, a])
    }
    beam(k, 'black', [0, sy, tz - 0.012], [0, sy, sz + 0.036], 0.03)
    beam(k, 'black', [0.27, 0.2, tz - 0.02], [0, sy - 0.06, sz + 0.03], 0.016)
  }
  if (!fit.kit) {
    tube(k, 'black', [[-0.36, 0.15, tz - 0.01], [-0.34, 0.15, tz - 0.04], [0.34, 0.15, tz - 0.04], [0.36, 0.15, tz - 0.01]], 0.02, 20, 10)
    for (const sd of SIDES) k.add(GOLD, new TorusGeometry(0.02, 0.006, 6, 14), [sd * 0.22, 0.142, tz - 0.065])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
