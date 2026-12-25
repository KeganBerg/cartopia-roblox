import { ConeGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Dune Wraith: the Sandglass City secret's prize in the Sundown Badlands (Roblox only). A long,
// low desert hypercar that looks scoured by a sandstorm: a sand-coloured body (its paint) with
// three wind-swept blades streaming back along each flank like sand blown off a dune crest, each
// edged with a glowing seam; a glowing hourglass set into the hood; narrow hooded eye-slit lamps
// over a mesh mouth; a dorsal shroud running from the roof down the engine cover to the tail;
// bone-pale ribs over the rear haunches; and a dune-crest wing whose tips curl up and over. The
// tail carries two hourglass-shaped light clusters, a mesh panel and four round pipes in a row.
// Our own drawing; the name is invented.

export const DUNEWRAITH = { len: 1.5, wid: 0.88, wheel: 0.15 }

export function dunewraithGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = DUNEWRAITH.wheel
  const wz = DUNEWRAITH.len * 0.33
  const fz = 0.74
  const tz = -0.74

  // Body: a long, flat nose, a pinched waist and wide haunches swept down to a short tail.
  const body = new Loft([
    bodyRing(fz, 0.25, 0.088, 0.112, 0.128, 0.1, 0.13, true),
    bodyRing(0.7, 0.33, 0.08, 0.14, 0.16, 0.14, 0.142, true),
    bodyRing(0.62, 0.4, 0.074, 0.19, 0.222, 0.17, 0.16, true),
    bodyRing(0.5, 0.43, 0.07, 0.232, 0.266, 0.2, 0.182, true),
    bodyRing(0.38, 0.432, 0.07, 0.24, 0.272, 0.21, 0.2, true),
    bodyRing(0.22, 0.4, 0.07, 0.226, 0.252, 0.22, 0.222, true),
    bodyRing(0.06, 0.384, 0.07, 0.22, 0.244, 0.24, 0.24, true),
    bodyRing(-0.1, 0.39, 0.07, 0.228, 0.254, 0.25, 0.252, true),
    bodyRing(-0.26, 0.428, 0.07, 0.258, 0.29, 0.26, 0.262, true),
    bodyRing(-0.42, 0.446, 0.072, 0.276, 0.306, 0.26, 0.268, true),
    bodyRing(-0.56, 0.44, 0.076, 0.272, 0.3, 0.25, 0.264, true),
    bodyRing(-0.67, 0.41, 0.09, 0.262, 0.288, 0.24, 0.258, true),
    bodyRing(tz, 0.37, 0.104, 0.25, 0.272, 0.22, 0.25, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A teardrop cabin of dark glass set well back, with a black roof.
  const glass = new Loft([
    glassRing(0.24, 0.29, 0.234, 0.25, 0.246, true),
    glassRing(0.13, 0.3, 0.244, 0.23, 0.326, true),
    glassRing(0.0, 0.3, 0.252, 0.21, 0.378, true),
    glassRing(-0.12, 0.298, 0.258, 0.2, 0.392, true),
    glassRing(-0.24, 0.29, 0.264, 0.188, 0.378, true),
    glassRing(-0.34, 0.274, 0.27, 0.166, 0.344, true),
    glassRing(-0.42, 0.236, 0.274, 0.13, 0.308, true),
    glassRing(-0.48, 0.17, 0.278, 0.09, 0.288, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.0, -0.34], pillar: [0.24, 0.0], belt: [0.24, -0.47], mirror: [0.18, 0.29, 0.24], roofPart: 'black' })
  interior(k, h, -0.16, 0.12)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Dorsal shroud: a black blade from the roof's back edge down the engine cover to the tail,
  // with a glowing seam along its crest.
  spine(k, 'black', -0.32, tz + 0.02, (z) => (z > -0.47 ? glass.near(z).pts[4][1] - 0.004 : S.y(0, z)), (z) => 0.012 + 0.02 * Math.max(0, Math.min(1, (-0.4 - z) / 0.2)), 0.018)
  tube(k, 'amber', [[0, S.y(0, -0.5) + 0.034, -0.5], [0, S.y(0, -0.6) + 0.032, -0.6], [0, S.y(0, -0.7) + 0.026, -0.7]], 0.0035, 12, 5)

  for (const sd of SIDES) {
    // Three wind-swept blades streaming back along the flank: each a thin body-colour fin that
    // starts at the front arch and fans back and up over the rear arch, edged with a glow.
    for (let b = 0; b < 3; b++) {
      const pts: V3[] = []
      const glow: V3[] = []
      for (let i = 0; i <= 14; i++) {
        const t = i / 14
        const z = 0.34 - b * 0.06 - t * (0.86 - b * 0.08)
        const y = 0.12 + b * 0.04 + t * (0.05 + b * 0.02) + 0.02 * Math.sin(t * Math.PI)
        const x = sd * (S.side(z) + 0.006 + 0.012 * Math.sin(t * Math.PI))
        pts.push([x, y, z])
        glow.push([x + sd * 0.006, y + 0.006, z])
      }
      tube(k, 'paint', pts, 0.008, 28, 5)
      tube(k, 'amber', glow, 0.0025, 28, 4)
    }
    // Black sill blade and a deep intake behind the doors, its mouth glowing.
    if (!fit.kit) k.add('black', rbox(0.03, 0.026, 0.6, 0.008), [sd * (S.side(0) + 0.002), 0.086, 0])
    S.wall('black', rbox(0.014, 0.08, 0.1, 0.01), sd, -0.22, 0.2, 0.004)
    S.wall('amber', box(0.004, 0.05, 0.07), sd, -0.22, 0.2, 0.012)
    // Bone-pale ribs arching over the rear haunch, like a skeleton showing through the sand.
    for (let i = 0; i < 5; i++) {
      const z = -0.38 - i * 0.055
      const pts: V3[] = []
      for (let j = 0; j <= 6; j++) {
        const t = j / 6
        const x = sd * (0.12 + t * (S.side(z) - 0.1))
        pts.push([x, S.y(Math.abs(x), z) + 0.006 - 0.004 * t, z + 0.01 * t])
      }
      tube(k, 'cream', pts, 0.006 - i * 0.0006, 10, 5)
    }
  }

  // The hood's hourglass: two glowing cones point to point in a black frame with two bars.
  const hz = 0.44, hy = S.y(0, hz) + 0.006
  k.add('black', rbox(0.11, 0.008, 0.2, 0.01), [0, hy - 0.002, hz])
  for (const dz of [-1, 1]) {
    k.add('amber', new ConeGeometry(0.04, 0.08, 3), [0, hy + 0.004, hz + dz * 0.045], [-dz * Math.PI / 2, 0, 0], [1, 1, 0.16])
    k.add('chrome', box(0.09, 0.006, 0.01), [0, hy + 0.004, hz + dz * 0.092])
  }
  for (const sd of SIDES) k.add('chrome', box(0.006, 0.006, 0.19), [sd * 0.045, hy + 0.004, hz])
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.21, 0.4, 0.06, 0.12, 5, sd * 0.08)
  S.top('black', box(0.52, 0.02, 0.004), 0, 0.28, 0.004)

  // Nose: hooded eye-slit lamps angled up toward the fenders, a mesh mouth, a black splitter.
  k.add('black', poly([[-0.17, 0.09], [0.17, 0.09], [0.13, 0.13], [-0.13, 0.13]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 6; i++) k.add('dark', box(0.3 - i * 0.02, 0.003, 0.004), [0, 0.097 + i * 0.006, fz + 0.005])
  for (let i = 0; i < 9; i++) k.add('dark', box(0.003, 0.034, 0.004), [-0.12 + i * 0.03, 0.111, fz + 0.006])
  for (const sd of SIDES) {
    const lamp: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const t = i / 8
      const z = 0.66 - t * 0.08
      const x = sd * (0.12 + t * 0.17)
      lamp.push([x, S.y(Math.abs(x), z) - 0.01 + t * 0.008, z + 0.006])
    }
    tube(k, 'lamp', lamp, 0.005, 16, 6)
    // The hood over each eye: a body-colour brow.
    tube(k, 'paint', lamp.map(([x, y, z]) => [x, y + 0.012, z - 0.004] as V3), 0.006, 16, 5)
    k.add('amber', new SphereGeometry(0.006, 10, 6), lamp[8])
  }
  if (!fit.kit) k.add('black', box(0.6, 0.012, 0.07), [0, 0.075, fz - 0.02])

  // Dune-crest wing: a curved plank on two slim pylons, its tips curling up and over like a
  // dune's lip, a glowing edge along the back.
  if (!fit.spoiler) {
    const wzc = -0.63, wy = 0.4
    for (const sd of SIDES) {
      const x = sd * 0.17
      const base = S.y(Math.abs(x), wzc + 0.04)
      tube(k, 'black', [[x, base - 0.01, wzc + 0.04], [x, base + 0.05, wzc + 0.02], [x, wy - 0.02, wzc]], 0.01, 10, 6)
    }
    const plank: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const t = i / 12 - 0.5
      plank.push([t * 0.62, wy + 0.03 * t * t * 4, wzc - 0.02])
    }
    for (let i = 0; i < plank.length - 1; i++) beam(k, 'paint', plank[i], plank[i + 1], 0.016, 0.11)
    tube(k, 'amber', plank.map(([x, y, z]) => [x, y + 0.002, z - 0.058] as V3), 0.003, 20, 4)
    for (const sd of SIDES) {
      tube(k, 'paint', [[sd * 0.31, wy + 0.03, wzc - 0.02], [sd * 0.34, wy + 0.07, wzc - 0.03], [sd * 0.32, wy + 0.1, wzc - 0.06], [sd * 0.29, wy + 0.09, wzc - 0.09]], 0.012, 12, 6)
    }
  }

  // Tail: a black panel of mesh, two hourglass light clusters, the plate, a stepped diffuser and
  // four round pipes in a row.
  const ty = 0.2
  k.add('black', box(0.66, 0.08, 0.006), [0, ty, tz + 0.001])
  for (let i = 0; i < 5; i++) k.add('dark', box(0.3, 0.003, 0.004), [0, ty - 0.03 + i * 0.015, tz - 0.003])
  for (const sd of SIDES) {
    const x = sd * 0.24
    for (const dy of [-1, 1]) k.add('tail', new ConeGeometry(0.03, 0.05, 3), [x, ty + dy * 0.022, tz - 0.004], [0, 0, dy > 0 ? Math.PI : 0], [1, 1, 0.16])
    k.add('chrome', box(0.07, 0.004, 0.004), [x, ty + 0.05, tz - 0.004])
    k.add('chrome', box(0.07, 0.004, 0.004), [x, ty - 0.05, tz - 0.004])
    k.add('tail', box(0.12, 0.004, 0.004), [sd * 0.12, ty + 0.032, tz - 0.004])
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.12, -0.04, 0.04, 0.12]) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.04, 14), [x, 0.105, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 12), [x, 0.105, tz - 0.0245], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    for (let s = 0; s < 3; s++) k.add('black', box(0.7 - s * 0.12, 0.012, 0.08 - s * 0.012), [0, 0.078 + s * 0.012, tz + 0.03 - s * 0.006])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
