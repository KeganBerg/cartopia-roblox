import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, slab, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, sheet, tube, wellX, type V3 } from './kit'

// Abyss Wraith: the Endless Depths' floor 50 prize (Roblox only). A ghost of a car: a long, low
// body drawn out into a tattered shroud, its hood a pointed cowl hanging over a hollow face with
// two burning cyan eyes; glowing ribs down each flank with the dark showing between them, two long
// torn sails of cloth trailing off the haunches for a wing, a bony spine down the deck, chains
// swept back along the sills and wisps of cold light curling off the tail. Our own drawing; the
// name is invented.

export const ABYSSWRAITH = { len: 1.52, wid: 0.88, wheel: 0.15 }

export function abysswraithGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = ABYSSWRAITH.wheel
  const wz = ABYSSWRAITH.len * 0.33
  const fz = 0.76
  const tz = -0.8

  // Body: a needle nose under high fenders, a tight waist, haunches running back to a long tail.
  const body = new Loft([
    bodyRing(fz, 0.2, 0.085, 0.112, 0.128, 0.1, 0.15, true),
    bodyRing(0.71, 0.31, 0.078, 0.15, 0.172, 0.13, 0.182, true),
    bodyRing(0.62, 0.41, 0.072, 0.21, 0.244, 0.16, 0.206, true),
    bodyRing(0.5, 0.438, 0.07, 0.246, 0.284, 0.18, 0.222, true),
    bodyRing(0.38, 0.432, 0.07, 0.242, 0.276, 0.19, 0.236, true),
    bodyRing(0.22, 0.398, 0.07, 0.218, 0.246, 0.2, 0.25, true),
    bodyRing(0.04, 0.374, 0.07, 0.21, 0.236, 0.22, 0.262, true),
    bodyRing(-0.14, 0.386, 0.07, 0.226, 0.254, 0.23, 0.27, true),
    bodyRing(-0.32, 0.428, 0.07, 0.262, 0.298, 0.23, 0.274, true),
    bodyRing(-0.48, 0.444, 0.072, 0.278, 0.314, 0.22, 0.274, true),
    bodyRing(-0.62, 0.424, 0.08, 0.27, 0.302, 0.2, 0.264, true),
    bodyRing(-0.73, 0.36, 0.1, 0.25, 0.278, 0.17, 0.25, true),
    bodyRing(tz, 0.28, 0.125, 0.232, 0.256, 0.14, 0.236, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A narrow canopy like a hooded head, running back in a long teardrop.
  const glass = new Loft([
    glassRing(0.26, 0.26, 0.246, 0.22, 0.258, true),
    glassRing(0.16, 0.275, 0.25, 0.21, 0.338, true),
    glassRing(0.05, 0.28, 0.256, 0.2, 0.392, true),
    glassRing(-0.06, 0.278, 0.262, 0.19, 0.408, true),
    glassRing(-0.18, 0.268, 0.268, 0.175, 0.398, true),
    glassRing(-0.3, 0.244, 0.274, 0.15, 0.366, true),
    glassRing(-0.42, 0.2, 0.276, 0.11, 0.326, true),
    glassRing(-0.52, 0.13, 0.276, 0.06, 0.294, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.06, -0.42], pillar: [0.26, 0.06], belt: [0.26, -0.5], mirror: [0.18, 0.27, 0.262], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.1, 0.14)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  // Cold light round each arch, held on the body's side where the fender dips under it.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const pts: V3[] = []
    for (let i = 0; i <= 18; i++) {
      const a = 0.3 + (i / 18) * (Math.PI - 0.6)
      const z = zz + Math.cos(a) * (R + 0.008)
      pts.push([sd * (S.side(z) + 0.004), Math.min(r + Math.sin(a) * (R + 0.008), S.wallTop(z) - 0.004), z])
    }
    tube(k, 'display', pts, 0.0035, 28, 5)
  }

  // The cowl: a pointed hood of black cloth thrown over the nose, open in front, its folds
  // falling back over the fenders, the hollow under it holding two burning eyes.
  if (!fit.hood) {
    const grid: V3[][] = []
    const n = 14
    for (let i = 0; i <= n; i++) {
      const u = i / n
      const a = -1 + 2 * u // across
      const row: V3[] = []
      for (let j = 0; j <= 10; j++) {
        const v = j / 10 // front edge back
        const z = 0.735 - 0.06 * Math.abs(a) ** 1.5 - v * (0.46 - 0.1 * Math.abs(a))
        const x = a * (0.17 + v * 0.13)
        const fold = Math.sin(u * Math.PI * 5) * 0.006 * v
        const lift = (1 - Math.abs(a) ** 2.2) * (0.09 * (1 - v) ** 1.5 + 0.012) + 0.004 + fold
        row.push([x, S.y(Math.abs(x), z) + Math.max(0.004, lift), z])
      }
      grid.push(row)
    }
    k.add('black', sheet(grid, [0, 1, 0]))
    // (Its underside, seen from the front through the opening.)
    k.add('dash', sheet(grid.map((row) => row.map(([x, y, z]) => [x, y - 0.003, z] as V3)), [0, -1, 0]))
    // The front hem, thick and pale at its edge.
    const hem = grid.map((row) => row[0])
    tube(k, 'chrome', hem, 0.005, 28, 6)
    // A centre seam, stitched.
    for (let j = 1; j < 10; j++) {
      const p = grid[n / 2][j]
      k.add('chrome', box(0.018, 0.003, 0.004), [p[0], p[1] + 0.002, p[2]])
    }
    // The hollow face and the eyes burning in it.
    k.add('black', new SphereGeometry(0.1, 18, 10), [0, S.y(0, 0.68) + 0.0, 0.665], [0, 0, 0], [1.25, 0.62, 0.5])
    for (const sd of SIDES) {
      k.add('display', new SphereGeometry(0.02, 12, 8), [sd * 0.052, S.y(0, 0.7) + 0.032, 0.712], [0, 0, sd * -0.35], [1.5, 0.55, 0.6])
      k.add('lamp', new SphereGeometry(0.009, 8, 6), [sd * 0.05, S.y(0, 0.7) + 0.032, 0.722])
    }
  }

  // Nose: a wide, thin mouth full of dark, stitched shut; slit lamps cut back along the fenders;
  // a split blade of a splitter.
  k.add('black', poly([[-0.17, 0.098], [0.17, 0.098], [0.13, 0.122], [-0.13, 0.122]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 7; i++) k.add('chrome', box(0.003, 0.03, 0.004), [-0.105 + i * 0.035, 0.11, fz + 0.004], [0, 0, i % 2 ? 0.25 : -0.25])
  for (const sd of SIDES) {
    const slit: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const t = i / 8
      const z = 0.68 - t * 0.15
      const x = 0.24 + t * 0.14
      slit.push([sd * x, S.y(x, z) + 0.004, z])
    }
    tube(k, 'lamp', slit, 0.0055, 16, 6)
    tube(k, 'black', slit.map(([x, y, z]) => [x, y + 0.008, z - 0.008] as V3), 0.007, 16, 6)
  }
  if (!fit.kit) {
    for (const sd of SIDES) {
      const blade: [number, number][] = [[0.015, 0], [0.33, 0.12], [0.36, 0.2], [0.015, 0.09]]
      k.add('black', slab(blade.map(([x, y]) => [sd * x, y] as [number, number]), 0.01), [0, 0.07, fz + 0.055], [-Math.PI / 2, 0, 0])
      beam(k, 'display', [sd * 0.02, 0.076, fz + 0.053], [sd * 0.325, 0.076, fz - 0.063], 0.004, 0.004)
    }
    k.add('black', box(0.6, 0.01, 0.12), [0, 0.07, fz - 0.07])
  }

  // The ribs: along each flank a dark hollow with five glowing ribs curving down round it.
  for (const sd of SIDES) {
    const z0 = 0.235, z1 = -0.215
    const grid: V3[][] = []
    for (let i = 0; i <= 10; i++) {
      const z = z0 + ((z1 - z0) * i) / 10
      const e = Math.sin((i / 10) * Math.PI) ** 0.5
      grid.push([0, 1, 2, 3].map((j) => [sd * (S.side(z) + 0.003), 0.155 + (j / 3 - 0.5) * 0.105 * e, z] as V3))
    }
    k.add('black', sheet(grid, [sd, 0, 0]))
    for (let i = 0; i < 6; i++) {
      const z = 0.17 - i * 0.064
      const pts: V3[] = []
      for (let j = 0; j <= 6; j++) {
        const t = j / 6
        const zz = z - Math.sin(t * Math.PI * 0.5) * 0.03
        pts.push([sd * (S.side(zz) + 0.004 + Math.sin(t * Math.PI) * 0.009), 0.2 - t * 0.09, zz])
      }
      tube(k, i % 2 ? 'chrome' : 'display', pts, i % 2 ? 0.005 : 0.0045, 10, 6)
    }
    // The breastbone over them.
    const bone: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const z = 0.23 - i * 0.055
      bone.push([sd * (S.side(z) + 0.006), 0.205, z])
    }
    tube(k, 'chrome', bone, 0.005, 16, 6)
    // Chains swept back along the sills.
    if (!fit.kit) {
      k.add('black', rbox(0.028, 0.022, 0.54, 0.008), [sd * (S.side(0) + 0.002), 0.08, 0])
      for (let i = 0; i < 22; i++) {
        const z = 0.24 - i * 0.0218
        k.add('chrome', new TorusGeometry(0.0125, 0.0035, 5, 10), [sd * (S.side(z) + 0.02), 0.085 - Math.abs(Math.sin(i * 0.5)) * 0.012, z], i % 2 ? [0, Math.PI / 2, 0] : [Math.PI / 2, 0, 0], [0.8, 1.3, 1])
      }
    }
    // Door line and a flush handle.
    S.wall('dark', plane(0.003, 0.05), sd, 0.24, 0.23, 0.004, 0)
  }

  // The spine: vertebrae down the deck, a cold line of light between them.
  const deckY = (z: number) => (z > -0.5 ? Math.max(S.y(0, z), roofY(z)) : S.y(0, z))
  for (let i = 0; i < 10; i++) {
    const z = 0.0 - i * 0.075
    const y = deckY(z)
    const s = 1 - Math.abs(i - 5) * 0.05
    k.add('chrome', new SphereGeometry(0.017 * s, 10, 7), [0, y + 0.008, z], [0, 0, 0], [1.1, 0.8, 1.2])
    k.add('chrome', new ConeGeometry(0.008 * s, 0.036 * s, 6), [0, y + 0.026, z - 0.008], [-0.7, 0, 0])
    for (const sd of SIDES) k.add('chrome', new ConeGeometry(0.006 * s, 0.034 * s, 5), [sd * 0.022, y + 0.008, z - 0.004], [-0.3, 0, -sd * 1.45])
  }
  for (const sd of SIDES) {
    vent(S, sd * 0.24, -0.55, 0.09, 0.14, 5, sd * 0.1)
  }

  // The shroud: two long torn sails of black cloth off the haunches, bones through them, their
  // back edges in tatters lined with cold light.
  if (!fit.spoiler) for (const sd of SIDES) {
    const n = 12, m = 6
    const at = (u: number, v: number): V3 => {
      // u along the car (0 front, 1 back), v up the sail.
      const tear = u > 0.99 ? 0.05 * Math.abs(Math.sin(v * 9.4)) : 0
      const z = -0.3 - u * 0.6 + tear - v * 0.07 * u
      const x = 0.345 + v * 0.05 * (1 - u) + Math.sin(u * 5 + v * 2) * 0.012 * u - v * 0.02
      const zz = Math.max(tz + 0.02, z)
      const base = S.y(Math.min(x, S.side(zz) - 0.03), zz)
      const top = 0.035 + Math.sin(Math.min(1, u * 1.25) * Math.PI * 0.62) * 0.2
      const ragged = 1 - 0.16 * Math.abs(Math.sin(u * 11))
      return [sd * x, base - 0.01 + v * top * ragged, z]
    }
    const grid: V3[][] = []
    for (let i = 0; i <= n; i++) grid.push(Array.from({ length: m + 1 }, (_, j) => at(i / n, j / m)))
    k.add('black', sheet(grid, [sd, 0.2, 0]))
    k.add('dark', sheet(grid.map((row) => row.map(([x, y, z]) => [x - sd * 0.004, y, z] as V3)), [-sd, 0.2, 0]))
    tube(k, 'display', grid.map((row) => row[m]), 0.0045, 40, 5)
    tube(k, 'display', grid[n].slice(1), 0.004, 16, 5)
    for (const u of [0.3, 0.55, 0.8]) tube(k, 'chrome', [at(u, 0), at(u + 0.03, 0.5), at(u + 0.05, 0.98)].map(([x, y, z]) => [x + sd * 0.004, y, z] as V3), 0.006, 10, 6)
  }

  // Tail: a hollow pit with a ring of red light, claws of light reaching out of it, wisps of
  // cold light curling away, the plate, twin pipes in bone rings and a finned diffuser.
  const ty = 0.196
  k.add('black', disc(0.052, 24), [0, ty, tz - 0.002], [0, Math.PI, 0], [1.6, 1, 1])
  k.add('tail', new TorusGeometry(0.052, 0.0065, 6, 32), [0, ty, tz - 0.004], [0, 0, 0], [1.6, 1, 1])
  for (const sd of SIDES) {
    for (const [dy, len] of [[0.022, 0.13], [0, 0.17], [-0.022, 0.13]]) {
      const pts: V3[] = []
      for (let i = 0; i <= 5; i++) {
        const t = i / 5
        const x = 0.09 + t * len
        const z = tz + Math.max(0, x - 0.2) * 0.9
        pts.push([sd * x, ty + dy * (1 + t * 0.6), z - 0.006])
      }
      tube(k, 'tail', pts, 0.005 * (1 - 0.0), 10, 5)
    }
    const wisp: V3[] = []
    for (let i = 0; i <= 10; i++) {
      const t = i / 10
      wisp.push([sd * (0.2 + Math.sin(t * 5) * 0.035), 0.15 + t * 0.09, tz - 0.01 - t * 0.12])
    }
    tube(k, 'display', wisp, 0.004, 24, 5)
  }
  k.add('chrome', rbox(0.1, 0.028, 0.004, 0.004), [0, 0.15, tz - 0.003], [0, 0, 0])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.024, 0.02, 0.05, 14), [sd * 0.13, 0.118, tz + 0.0], [Math.PI / 2, 0, 0])
    k.add('chrome', new TorusGeometry(0.025, 0.005, 6, 16), [sd * 0.13, 0.118, tz - 0.024])
    k.add('display', disc(0.018, 14), [sd * 0.13, 0.118, tz - 0.026], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.5, 0.014, 0.12), [0, 0.088, tz + 0.05])
    for (const x of [-0.2, -0.07, 0.07, 0.2]) k.add('black', box(0.008, 0.04, 0.12), [x, 0.08, tz + 0.04])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
