import { ConeGeometry, CylinderGeometry, OctahedronGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, flatWell, glassRing, greenhouse, interior, poly, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, wellX, type V3 } from './kit'

// Glacier: Frostfall Cavern's prize (Roblox only), a hypercar cut out of the frozen falls. A
// sharp, faceted wedge with crystals of clear ice breaking out of its shoulders, roof and tail,
// icicles hanging off the nose and the back, light-bar eyes like cracks in the ice, a frost
// fringe along the sills and a wing of solid ice on two crystal struts. Our own drawing; the
// name is invented.

export const GLACIER = { len: 1.46, wid: 0.84, wheel: 0.15 }

export function glacierGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = GLACIER.wheel
  const wz = GLACIER.len * 0.33
  const fz = 0.73
  const tz = -0.71

  // Body: a knife of a nose, flat-topped fenders with crisp creases, a long low deck.
  const body = new Loft([
    bodyRing(fz, 0.22, 0.08, 0.1, 0.112, 0.08, 0.118),
    bodyRing(0.67, 0.32, 0.076, 0.14, 0.16, 0.12, 0.14),
    bodyRing(0.58, 0.39, 0.072, 0.19, 0.226, 0.15, 0.158),
    bodyRing(0.47, 0.416, 0.07, 0.226, 0.262, 0.18, 0.176),
    bodyRing(0.34, 0.42, 0.07, 0.234, 0.266, 0.19, 0.19),
    bodyRing(0.18, 0.4, 0.07, 0.226, 0.25, 0.2, 0.21),
    bodyRing(0.02, 0.39, 0.07, 0.224, 0.248, 0.22, 0.232),
    bodyRing(-0.14, 0.4, 0.07, 0.232, 0.258, 0.236, 0.246),
    bodyRing(-0.3, 0.424, 0.07, 0.256, 0.288, 0.246, 0.258),
    bodyRing(-0.46, 0.43, 0.072, 0.264, 0.296, 0.244, 0.26),
    bodyRing(-0.6, 0.42, 0.078, 0.26, 0.29, 0.235, 0.256),
    bodyRing(tz, 0.39, 0.09, 0.246, 0.272, 0.215, 0.244),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A sharp canopy.
  const glass = new Loft([
    glassRing(0.22, 0.27, 0.23, 0.23, 0.244),
    glassRing(0.12, 0.286, 0.238, 0.21, 0.32),
    glassRing(0.0, 0.29, 0.246, 0.2, 0.368),
    glassRing(-0.12, 0.288, 0.252, 0.19, 0.378),
    glassRing(-0.24, 0.278, 0.258, 0.17, 0.36),
    glassRing(-0.34, 0.256, 0.262, 0.14, 0.326),
    glassRing(-0.42, 0.21, 0.266, 0.1, 0.292),
    glassRing(-0.47, 0.15, 0.268, 0.07, 0.276),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.0, -0.34], pillar: [0.22, 0.0], belt: [0.22, -0.46], mirror: [0.17, 0.28, 0.25], roofPart: 'paint' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.15, 0.11)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Ice crystals: clusters of clear shards breaking out of the shoulders over each wheel, along
  // the roof's spine and off the tail.
  for (const sd of SIDES) {
    for (const [z, s] of [[0.36, 1], [-0.34, 1.15]] as const) {
      const x = sd * (S.side(z) - 0.06)
      const y = S.y(Math.abs(x), z)
      shard(k, [x, y, z], 0.11 * s, [0.3, 0, sd * -0.5])
      shard(k, [x - sd * 0.02, y, z + 0.05], 0.08 * s, [0.6, 0.4, sd * -0.3])
      shard(k, [x + sd * 0.01, y, z - 0.05], 0.07 * s, [-0.5, 0.2, sd * -0.6])
    }
  }
  for (let i = 0; i < 4; i++) {
    const z = -0.04 - i * 0.08
    shard(k, [0, roofY(z) - 0.004, z], 0.085 - i * 0.012, [-0.45, i * 0.6, 0])
  }

  // Icicles: hanging in a fringe off the nose's lip and the back.
  for (let i = 0; i < 11; i++) {
    const x = -0.25 + i * 0.05
    const l = 0.03 + ((i * 7) % 5) * 0.009
    k.add('glass', new ConeGeometry(0.008, l, 6), [x, 0.08 - l / 2, fz - 0.01], [Math.PI, 0, 0])
  }
  for (let i = 0; i < 9; i++) {
    const x = -0.2 + i * 0.05
    const l = 0.03 + ((i * 3) % 4) * 0.01
    k.add('glass', new ConeGeometry(0.008, l, 6), [x, 0.15 - l / 2, tz + 0.004], [Math.PI, 0, 0])
  }
  // A frost fringe along the sills: little white shards.
  for (const sd of SIDES) for (let i = 0; i < 9; i++) {
    const z = 0.26 - i * 0.065
    k.add('cream', new ConeGeometry(0.01, 0.028, 4), [sd * (S.side(z) + 0.004), 0.072, z], [Math.PI, 0, 0])
  }

  // Eyes: thin light bars broken like cracks in the ice, under a white brow.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 4; i++) {
      const t = i / 4
      const z = 0.66 - t * 0.08
      const x = sd * (0.1 + t * 0.2)
      pts.push([x, S.y(Math.abs(x), z) + 0.004 + (i % 2) * 0.008, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'lamp', pts[i], pts[i + 1], 0.009, 0.006)
    beam(k, 'cream', [pts[0][0], pts[0][1] + 0.016, pts[0][2] + 0.01], [pts[4][0], pts[4][1] + 0.02, pts[4][2]], 0.008, 0.012)
  }
  // Nose: a frozen grille, clear ice slabs in a black mouth.
  k.add('black', poly([[-0.16, 0.088], [0.16, 0.088], [0.13, 0.112], [-0.13, 0.112]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 6; i++) k.add('glass', box(0.03, 0.018, 0.01), [-0.1 + i * 0.04, 0.1, fz + 0.004])
  if (!fit.kit) k.add('cream', box(0.56, 0.01, 0.06), [0, 0.072, fz - 0.015])
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.18, 0.47, 0.08, 0.1, 4, sd * 0.05)

  // The wing: a slab of clear ice on two crystal struts.
  if (!fit.spoiler) {
    const wzc = -0.6, wy = 0.42
    for (const sd of SIDES) {
      const x = sd * 0.17
      const b0 = S.y(Math.abs(x), wzc)
      beam(k, 'glass', [x, b0, wzc + 0.03], [x, wy - 0.01, wzc - 0.02], 0.02, 0.05)
      shard(k, [x, wy + 0.004, wzc - 0.02], 0.035, [0, 0.4, sd * -0.8])
    }
    k.add('glass', rbox(0.64, 0.02, 0.11, 0.006), [0, wy, wzc - 0.03], [0.1, 0, 0])
    k.add('cream', box(0.64, 0.004, 0.01), [0, wy + 0.012, wzc + 0.022], [0.1, 0, 0])
  }

  // Back: two cracked light bars across a white panel, the plate, a diffuser, twin pipes.
  const ty = 0.2
  k.add('black', box(0.66, 0.07, 0.006), [0, ty, tz + 0.001])
  for (const sd of SIDES) {
    beam(k, 'lamp', [sd * 0.06, ty + 0.012, tz - 0.003], [sd * 0.16, ty - 0.004, tz - 0.003], 0.01, 0.006)
    beam(k, 'lamp', [sd * 0.16, ty - 0.004, tz - 0.003], [sd * 0.3, ty + 0.012, tz - 0.003], 0.01, 0.006)
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.kit) {
    k.add('black', box(0.66, 0.028, 0.07), [0, 0.085, tz + 0.03])
    for (const x of [-0.24, -0.16, 0.16, 0.24]) k.add('glass', box(0.006, 0.04, 0.07), [x, 0.08, tz + 0.03])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.04, 6), [sd * 0.08, 0.105, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', new CylinderGeometry(0.015, 0.015, 0.042, 6), [sd * 0.08, 0.105, tz - 0.011], [Math.PI / 2, 0, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}

// A shard of clear ice: a stretched octahedron standing at p, size s, turned by rot.
function shard(k: Kit, p: V3, s: number, rot: V3) {
  k.add('glass', new OctahedronGeometry(1, 0), [p[0], p[1] + s * 0.5, p[2]], rot, [s * 0.3, s * 0.9, s * 0.3])
}
