import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Highway Phantom: the Phantom of the Highway's prize (Roblox only), Danny Vale's car, left by his
// memorial after the third midnight race. A 1987 wedge-nosed coupe the pale pearl of a ghost:
// pop-up headlamps standing up from a knife-edge nose, a slatted black grille slot, ghost-blue
// pinstripes from nose to tail, a louvred rear window, a tall rear wing on two struts, a full-width
// tail lamp bar, a ghost-blue glow strip under each sill and twin pipes. Our own drawing; the name
// is invented.

export const HWYPHANTOM = { len: 1.5, wid: 0.84, wheel: 0.15 }

export function hwyphantomGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = HWYPHANTOM.wheel
  const wz = HWYPHANTOM.len * 0.33
  const fz = 0.74
  const tz = -0.74

  // Body: a long wedge, the nose low and sharp, the deck flat and square at the tail.
  const body = new Loft([
    bodyRing(fz, 0.27, 0.078, 0.104, 0.116, 0.09, 0.122, true),
    bodyRing(0.68, 0.35, 0.074, 0.146, 0.164, 0.12, 0.142, true),
    bodyRing(0.58, 0.402, 0.072, 0.19, 0.222, 0.15, 0.16, true),
    bodyRing(0.46, 0.418, 0.07, 0.222, 0.256, 0.17, 0.176, true),
    bodyRing(0.32, 0.416, 0.07, 0.232, 0.266, 0.184, 0.19, true),
    bodyRing(0.18, 0.41, 0.07, 0.236, 0.264, 0.196, 0.204, true),
    bodyRing(0.02, 0.408, 0.07, 0.24, 0.266, 0.206, 0.216, true),
    bodyRing(-0.16, 0.414, 0.07, 0.246, 0.272, 0.214, 0.226, true),
    bodyRing(-0.34, 0.42, 0.072, 0.252, 0.28, 0.22, 0.232, true),
    bodyRing(-0.52, 0.418, 0.074, 0.254, 0.282, 0.222, 0.232, true),
    bodyRing(-0.66, 0.41, 0.08, 0.254, 0.28, 0.22, 0.23, true),
    bodyRing(tz, 0.4, 0.088, 0.25, 0.274, 0.214, 0.226, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low glasshouse, steeply raked at the front, the back a long louvred slope.
  const glass = new Loft([
    glassRing(0.24, 0.25, 0.22, 0.22, 0.25, true),
    glassRing(0.12, 0.272, 0.226, 0.238, 0.31, true),
    glassRing(-0.02, 0.28, 0.23, 0.244, 0.34, true),
    glassRing(-0.16, 0.278, 0.236, 0.24, 0.338, true),
    glassRing(-0.3, 0.262, 0.24, 0.21, 0.31, true),
    glassRing(-0.44, 0.22, 0.244, 0.14, 0.282, true),
    glassRing(-0.54, 0.15, 0.248, 0.08, 0.262, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.04, -0.2], pillar: [0.24, -0.04], belt: [0.24, -0.5], mirror: [0.18, 0.26, 0.24], roofPart: 'paint' })
  const top = (z: number) => glass.near(z).pts[4][1]
  interior(k, h, -0.12, 0.12)

  // The louvres over the rear glass: black slats across its slope.
  for (let i = 0; i < 6; i++) {
    const z = -0.32 - i * 0.04
    k.add('black', rbox(0.3 - i * 0.02, 0.008, 0.022, 0.003), [0, top(z) + 0.008, z], [0.5, 0, 0])
  }

  const R = 0.174
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Ghost-blue pinstripes: one long line down each flank, a short double one over each haunch.
  for (const sd of SIDES) {
    const run: V3[] = []
    for (const z of [0.64, 0.48, 0.3, 0.12, -0.06, -0.24, -0.42, -0.62]) run.push([sd * 0.33, S.y(0.33, z) + 0.003, z])
    tube(k, 'lamp', run, 0.0032, 10, 4)
    for (const off of [0.37, 0.385]) {
      const haunch: V3[] = []
      for (const z of [-0.14, -0.3, -0.46, -0.6]) haunch.push([sd * off, S.y(off, z) + 0.003, z])
      tube(k, 'lamp', haunch, 0.0025, 8, 4)
    }
  }
  // A centre stripe pair over the hood and roof.
  for (const sd of SIDES) {
    const hood: V3[] = []
    for (const z of [0.7, 0.58, 0.46, 0.34]) hood.push([sd * 0.04, S.y(0.04, z) + 0.003, z])
    tube(k, 'lamp', hood, 0.003, 8, 4)
  }

  // The pop-up headlamps, standing up from the nose: square pods, a lamp face in each.
  for (const sd of SIDES) {
    const x = sd * 0.25
    const y = S.y(0.25, 0.6) + 0.024
    k.add('paint', rbox(0.11, 0.05, 0.07, 0.006), [x, y, 0.6])
    k.add('lamp', box(0.09, 0.034, 0.004), [x, y, 0.637])
    k.add('black', box(0.1, 0.004, 0.06), [x, y - 0.026, 0.598])
  }
  // The grille slot under the knife-edge, slatted.
  k.add('black', rbox(0.44, 0.03, 0.012, 0.005), [0, 0.13, fz - 0.002])
  for (let i = -3; i <= 3; i++) k.add('dark', box(0.004, 0.024, 0.006), [i * 0.055, 0.13, fz + 0.004])
  // Indicators at the nose's corners.
  for (const sd of SIDES) k.add('lamp', rbox(0.06, 0.012, 0.006, 0.002), [sd * 0.19, 0.105, fz - 0.002])
  if (!fit.kit) k.add('black', box(0.52, 0.012, 0.06), [0, 0.074, fz - 0.02])

  // The rear wing: a wide flat blade on two struts, end plates.
  if (!fit.spoiler) {
    const wzc = -0.64, wy = 0.34
    for (const sd of SIDES) beam(k, 'black', [sd * 0.2, S.y(0.2, wzc), wzc], [sd * 0.2, wy, wzc - 0.01], 0.01, 0.024)
    k.add('paint', rbox(0.66, 0.016, 0.11, 0.006), [0, wy + 0.008, wzc - 0.02])
    for (const sd of SIDES) k.add('black', rbox(0.008, 0.05, 0.12, 0.003), [sd * 0.33, wy + 0.014, wzc - 0.02])
    k.add('lamp', box(0.6, 0.004, 0.004), [0, wy + 0.018, wzc - 0.076])
  }

  // Back: a full-width tail lamp bar in a black panel, a badge, a diffuser, twin pipes.
  const ty = 0.2
  k.add('black', box(0.7, 0.06, 0.006), [0, ty, tz + 0.001])
  k.add('tail', box(0.66, 0.03, 0.004), [0, ty + 0.004, tz - 0.004])
  for (const sd of SIDES) k.add('lamp', box(0.06, 0.016, 0.004), [sd * 0.25, ty - 0.02, tz - 0.004])
  k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.006, 20), [0, 0.15, tz - 0.003], [Math.PI / 2, 0, 0])
  k.add('lamp', new SphereGeometry(0.006, 8, 6), [0, 0.15, tz - 0.007])
  if (!fit.kit) {
    k.add('black', box(0.6, 0.026, 0.06), [0, 0.088, tz + 0.025])
    for (let i = -2; i <= 2; i++) k.add('dark', box(0.004, 0.022, 0.05), [i * 0.09, 0.09, tz + 0.02])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.04, 14), [sd * 0.2, 0.1, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.014, 14), [sd * 0.2, 0.1, tz - 0.031], [0, Math.PI, 0])
  }

  // The ghost-blue glow strip under each sill.
  for (const sd of SIDES) {
    const x = sd * (wellX(S, 0, R) - 0.01)
    k.add('lamp', box(0.006, 0.006, 0.5), [x, 0.06, 0])
  }
  // A little ghost decal on each door: a pale outline (a poly in the paint's lamp colour).
  for (const sd of SIDES) {
    const ghost = poly([[-0.03, -0.03], [-0.03, 0.01], [-0.02, 0.03], [0, 0.04], [0.02, 0.03], [0.03, 0.01], [0.03, -0.03], [0.015, -0.02], [0, -0.03], [-0.015, -0.02]])
    S.top('lamp', ghost, sd * 0.36, 0.06, 0.003, sd * 0.2)
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
