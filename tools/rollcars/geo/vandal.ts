import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, wellX, type V3 } from './kit'

// Vandal: the police chases' prize (Roblox only), Meridian's most wanted getaway car, won on a
// tenth five-star escape. A long, low black muscle fastback: a bandit's mask of a black visor
// across the nose with slit lamps in it, a gold V on the grille, a shaker scoop through the hood,
// gold pinstripes along every crease, louvres over the fastback glass, wide rear haunches, a
// ducktail, a full-width tail lamp bar and four pipes. Our own drawing; the name is invented.

export const VANDAL = { len: 1.48, wid: 0.82, wheel: 0.15 }

export function vandalGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = VANDAL.wheel
  const wz = VANDAL.len * 0.33
  const fz = 0.74
  const tz = -0.72

  // Body: a long flat hood, a wedge of a nose, the cabin set back and broad hips over the back
  // wheels.
  const body = new Loft([
    bodyRing(fz, 0.36, 0.086, 0.17, 0.196, 0.2, 0.204),
    bodyRing(0.7, 0.4, 0.082, 0.2, 0.226, 0.22, 0.226),
    bodyRing(0.6, 0.41, 0.08, 0.214, 0.24, 0.23, 0.238),
    bodyRing(0.44, 0.412, 0.078, 0.22, 0.246, 0.236, 0.246),
    bodyRing(0.26, 0.41, 0.078, 0.222, 0.25, 0.236, 0.252),
    bodyRing(0.08, 0.404, 0.078, 0.224, 0.252, 0.236, 0.256),
    bodyRing(-0.1, 0.41, 0.078, 0.228, 0.256, 0.236, 0.258),
    bodyRing(-0.28, 0.43, 0.078, 0.236, 0.264, 0.236, 0.262),
    bodyRing(-0.44, 0.44, 0.08, 0.24, 0.268, 0.234, 0.264),
    bodyRing(-0.58, 0.432, 0.084, 0.238, 0.266, 0.228, 0.264),
    bodyRing(-0.67, 0.41, 0.09, 0.236, 0.264, 0.222, 0.266),
    bodyRing(tz, 0.38, 0.098, 0.234, 0.262, 0.21, 0.264, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A low fastback cabin: a raked screen, a short roof and glass sweeping down to the tail.
  const glass = new Loft([
    glassRing(0.14, 0.3, 0.254, 0.27, 0.27),
    glassRing(0.06, 0.31, 0.256, 0.26, 0.34),
    glassRing(-0.04, 0.312, 0.258, 0.25, 0.37),
    glassRing(-0.16, 0.31, 0.26, 0.245, 0.372),
    glassRing(-0.28, 0.3, 0.262, 0.235, 0.35),
    glassRing(-0.4, 0.28, 0.264, 0.21, 0.316),
    glassRing(-0.52, 0.24, 0.265, 0.17, 0.286),
    glassRing(-0.6, 0.18, 0.266, 0.12, 0.272),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.04, -0.28], pillar: [0.14, -0.04], belt: [0.14, -0.6], mirror: [0.1, 0.3, 0.26], roofPart: 'paint' })
  const roofY = (z: number) => glass.near(z).pts[4][1]
  interior(k, h, -0.2, 0.06)

  const R = 0.178
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The bandit's mask: a black visor right across the nose, slit lamps in it, ringed in gold.
  const my = 0.17
  k.add('black', rbox(0.66, 0.05, 0.012, 0.014), [0, my, fz + 0.002])
  for (const sd of SIDES) {
    k.add('lamp', poly([[-0.09, -0.008], [0.08, -0.008], [0.09, 0.008], [-0.08, 0.008]]), [sd * 0.2, my, fz + 0.009])
    k.add('amber', box(0.03, 0.006, 0.004), [sd * 0.31, my - 0.012, fz + 0.009])
  }
  for (const dy of [-0.027, 0.027]) k.add('amber', box(0.64, 0.004, 0.004), [0, my + dy, fz + 0.009])
  // Under it a black egg-crate grille with a gold V in the middle, and a black chin splitter.
  k.add('black', rbox(0.5, 0.05, 0.01, 0.01), [0, 0.115, fz + 0.002])
  for (let i = 0; i < 11; i++) k.add('dark', box(0.004, 0.044, 0.006), [-0.2 + i * 0.04, 0.115, fz + 0.007])
  for (let i = 0; i < 3; i++) k.add('dark', box(0.48, 0.004, 0.006), [0, 0.1 + i * 0.015, fz + 0.007])
  {
    const v: [number, number][] = [[-0.035, 0.03], [-0.02, 0.03], [0, -0.012], [0.02, 0.03], [0.035, 0.03], [0, -0.032]]
    k.add('amber', poly(v), [0, 0.118, fz + 0.011])
  }
  if (!fit.kit) {
    k.add('black', box(0.72, 0.012, 0.07), [0, 0.076, fz - 0.015])
  }

  // The hood: a shaker scoop rising through it ringed in gold, two hood pins, gold pinstripes
  // down the creases either side.
  if (!fit.hood) {
    const hz = 0.36
    const hy = S.y(0, hz)
    k.add('black', rbox(0.16, 0.05, 0.16, 0.014), [0, hy + 0.02, hz])
    k.add('dark', box(0.13, 0.03, 0.004), [0, hy + 0.024, hz + 0.081])
    for (let i = 0; i < 3; i++) k.add('black', box(0.12, 0.003, 0.004), [0, hy + 0.014 + i * 0.01, hz + 0.084])
    for (const sd of SIDES) {
      k.add('amber', box(0.004, 0.004, 0.15), [sd * 0.079, hy + 0.046, hz])
      k.add('amber', box(0.15, 0.004, 0.004), [0, hy + 0.046, hz + sd * 0.079])
    }
    for (const sd of SIDES) {
      const x = sd * 0.25, z = 0.62
      k.add('chrome', new CylinderGeometry(0.01, 0.01, 0.006, 12), [x, S.y(Math.abs(x), z) + 0.003, z])
      k.add('black', new CylinderGeometry(0.003, 0.003, 0.014, 6), [x, S.y(Math.abs(x), z) + 0.008, z])
    }
  }
  for (const sd of SIDES) {
    const x = sd * 0.15
    for (let i = 0; i < 10; i++) {
      const z0 = 0.7 - i * 0.056, z1 = z0 - 0.056
      if (z1 < 0.14) break
      beam(k, 'amber', [x, S.y(Math.abs(x), z0) + 0.002, z0], [x, S.y(Math.abs(x), z1) + 0.002, z1], 0.006, 0.002)
    }
  }

  // Flanks: a gold pinstripe along each shoulder from the nose to the tail, kinking up over the
  // rear haunch, a black lower body band and sill between the wheels.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = fz - 0.03 - i * ((fz - 0.03 - (tz + 0.03)) / 14)
      pts.push([sd * (S.side(z) + 0.003), S.wallTop(z) - 0.012, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'amber', pts[i], pts[i + 1], 0.003, 0.006)
    for (let i = 0; i < 6; i++) {
      const z0 = wz - R - 0.03 - i * 0.07, z1 = z0 - 0.07
      if (z1 < -wz + R + 0.03) break
      beam(k, 'black', [sd * (S.side(z0) + 0.002), 0.11, z0], [sd * (S.side(z1) + 0.002), 0.11, z1], 0.005, 0.05)
    }
    if (!fit.kit) k.add('black', rbox(0.024, 0.03, wz * 2 - R * 2 - 0.06, 0.006), [sd * (S.side(0) - 0.002), 0.078, 0])
    // A black vent behind each front wheel, slatted.
    const vz = wz - R - 0.05
    for (let i = 0; i < 3; i++) k.add('black', box(0.004, 0.012, 0.05), [sd * (S.side(vz) + 0.003), 0.17 + i * 0.018, vz], [0, 0, 0])
  }

  // Louvres over the fastback glass, black.
  for (let i = 0; i < 8; i++) {
    const z = -0.33 - i * 0.032
    const p = glass.near(z).pts
    const w = p[2][0] * 1.6
    k.add('black', box(w, 0.004, 0.026), [0, roofY(z) + 0.006, z], [0.42, 0, 0])
  }

  // A police-scanner whip on the back deck: the getaway driver's ears.
  {
    const x = 0.24, z = -0.6
    const y = S.y(x, z)
    k.add('black', new CylinderGeometry(0.008, 0.01, 0.01, 10), [x, y + 0.005, z])
    k.add('black', new CylinderGeometry(0.0015, 0.0025, 0.26, 6), [x, y + 0.13, z - 0.02], [-0.15, 0, 0])
    k.add('amber', new SphereGeometry(0.004, 8, 6), [x, y + 0.26, z - 0.04])
  }

  // Ducktail: the deck's edge kicked up, a gold line along its lip.
  if (!fit.spoiler) {
    const y0 = S.y(0, tz + 0.03)
    k.add('paint', rbox(0.7, 0.026, 0.06, 0.01), [0, y0 + 0.01, tz + 0.03], [-0.3, 0, 0])
    k.add('amber', box(0.68, 0.004, 0.004), [0, y0 + 0.024, tz + 0.002])
  }

  // Tail: a black panel with a full-width red lamp bar, a gold V between, the plate, a diffuser
  // and four pipes.
  const ty = 0.2
  k.add('black', rbox(0.7, 0.07, 0.008, 0.012), [0, ty, tz - 0.001])
  for (const sd of SIDES) {
    k.add('tail', box(0.26, 0.018, 0.004), [sd * 0.2, ty + 0.012, tz - 0.006])
    k.add('tail', box(0.05, 0.03, 0.004), [sd * 0.32, ty - 0.002, tz - 0.006])
  }
  k.add('tail', box(0.12, 0.006, 0.004), [0, ty + 0.012, tz - 0.006])
  k.add('amber', poly([[-0.022, 0.018], [-0.012, 0.018], [0, -0.008], [0.012, 0.018], [0.022, 0.018], [0, -0.02]]), [0, ty - 0.012, tz - 0.006], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.135, tz - 0.003])
  if (!fit.kit) {
    k.add('black', box(0.66, 0.03, 0.06), [0, 0.09, tz + 0.02])
    for (let i = 0; i < 5; i++) k.add('dark', box(0.006, 0.026, 0.03), [-0.1 + i * 0.05, 0.088, tz - 0.01])
  }
  if (!fit.exhaust) for (const sd of SIDES) for (const dx of [0, 0.05]) {
    const x = sd * (0.22 + dx)
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [x, 0.09, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 14), [x, 0.09, tz - 0.038], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
