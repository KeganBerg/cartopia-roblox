import { CylinderGeometry, LatheGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, flatWell, glassRing, greenhouse, interior, plane, poly, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, sheet, tube, wellX, type V3 } from './kit'

// Spindrift: Snowcrest Peaks' ice racing prize (Roblox only, shared/Snowcrest: Gold on all three
// ice races and the Championship, Kegan's approved plan 2026-12-26). A short, wide ice-rally hatch:
// boxy flared arches over every wheel, a roof scoop, a pod of four rally lamps on the bonnet and two
// more on the bumper, a tall wing on swan-neck stays, a towing eye and a snow shovel clipped to the
// tailgate, a roof rack with a pair of skis, mud flaps, and a white stripe down its ice-blue paint
// with a snowflake on each door. Our own drawing; the name is invented.

export const SPINDRIFT = { len: 1.3, wid: 0.84, wheel: 0.16 }

// A flared arch: a half ring round the axle from x0 out to x1, its inside at radius R, its outside
// falling from R + t0 at the body to R + t1 at the lip.
function flare(k: Kit, part: Part, sd: number, zz: number, cy: number, R: number, x0: number, x1: number, t0: number, t1: number) {
  const prof = [[R + t0, x0], [R + t1, x1], [R, x1], [R, x0 + 0.005], [R - 0.07, x0 + 0.005], [R - 0.07, x0], [R + t0, x0]].map(([a, b]) => new Vector2(a, b))
  const g = new LatheGeometry(prof, 24, sd > 0 ? Math.PI * 0.96 : -Math.PI * 0.04, Math.PI * 1.08).rotateZ((-sd * Math.PI) / 2)
  k.add(part, g, [0, cy, zz])
}

export function spindriftGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SPINDRIFT.wheel
  const wz = SPINDRIFT.len * 0.33
  const fz = 0.64
  const tz = -0.6

  // Body: a short blunt nose, boxy flared arches front and back, a near-flat tail.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.1, 0.2, 0.22, 0.18, 0.226, true),
    bodyRing(0.6, 0.38, 0.09, 0.23, 0.256, 0.22, 0.25, true),
    bodyRing(0.5, 0.415, 0.085, 0.26, 0.29, 0.26, 0.27, true),
    bodyRing(0.36, 0.42, 0.085, 0.265, 0.295, 0.28, 0.285, true),
    bodyRing(0.24, 0.39, 0.085, 0.27, 0.3, 0.3, 0.31, true),
    bodyRing(0.02, 0.385, 0.085, 0.275, 0.305, 0.3, 0.315, true),
    bodyRing(-0.2, 0.405, 0.085, 0.28, 0.31, 0.3, 0.318, true),
    bodyRing(-0.34, 0.425, 0.085, 0.285, 0.315, 0.3, 0.32, true),
    bodyRing(-0.5, 0.42, 0.09, 0.285, 0.315, 0.29, 0.318, true),
    bodyRing(tz, 0.4, 0.1, 0.28, 0.31, 0.27, 0.312, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A tall hatchback cabin: an upright screen, a long roof, the hatch glass nearly vertical.
  const glass = new Loft([
    glassRing(0.26, 0.31, 0.31, 0.27, 0.33, true),
    glassRing(0.14, 0.32, 0.315, 0.28, 0.48, true),
    glassRing(0.02, 0.322, 0.318, 0.28, 0.53, true),
    glassRing(-0.2, 0.322, 0.32, 0.282, 0.54, true),
    glassRing(-0.42, 0.318, 0.322, 0.28, 0.535, true),
    glassRing(-0.54, 0.312, 0.32, 0.274, 0.52, true),
    glassRing(-0.585, 0.3, 0.318, 0.262, 0.495, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.08, -0.585], pillar: [0.26, 0.1], belt: [0.26, -0.58], mirror: [0.22, 0.33, 0.33], roofPart: 'paint' })
  interior(k, h, -0.12, 0.16)
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.012

  // Painted door posts and rear quarters over the side glass, so it reads as three windows.
  for (const sd of SIDES) for (const [z0, z1] of [[-0.09, -0.12], [-0.34, -0.375], [-0.51, -0.585]]) {
    const post: V3[][] = [z0, (z0 + z1) / 2, z1].map((z) => [0, 0.5, 1].map((v): V3 => {
      const p = glass.near(z).pts
      return [sd * (p[1][0] + (p[2][0] - p[1][0]) * v + 0.003), p[1][1] + (p[2][1] - p[1][1]) * v, z]
    }))
    k.add('paint', sheet(post, [sd, 0.2, 0]))
  }
  // The hatch: a painted frame round the rear glass, a lip under it with the badge, a high brake
  // lamp and a wiper.
  {
    const bz = -0.588
    for (const sd of SIDES) beam(k, 'paint', [sd * 0.284, 0.32, bz], [sd * 0.25, 0.485, bz], 0.034, 0.012)
    k.add('paint', rbox(0.5, 0.026, 0.012, 0.004), [0, 0.482, bz])
    k.add('paint', rbox(0.58, 0.05, 0.016, 0.006), [0, 0.335, bz])
    k.add('tail', rbox(0.14, 0.012, 0.008, 0.003), [0, 0.482, bz - 0.008])
    k.add('chrome', box(0.05, 0.012, 0.004), [0, 0.335, bz - 0.009])
    beam(k, 'black', [0, 0.362, bz - 0.006], [0.15, 0.41, bz - 0.006], 0.005)
  }

  const R = 0.19
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Flared arches out over every tyre with a black lip, mud flaps behind, a black sill between.
  for (const sd of SIDES) {
    for (const zz of [wz, -wz]) {
      const x0 = 0.31
      flare(k, 'paint', sd, zz, r, 0.174, x0, 0.472, 0.036, 0.014)
      flare(k, 'black', sd, zz, r, 0.17, 0.462, 0.48, 0.02, 0.018)
      if (!fit.kit) k.add('black', box(0.1, 0.1, 0.008), [sd * (wellX(S, zz, R) - 0.05), 0.11, zz - R - 0.02])
    }
    if (!fit.kit) k.add('black', rbox(0.024, 0.03, 0.42, 0.008), [sd * (S.side(0) + 0.004), 0.1, 0.0])
    // The white stripe from nose to tail along the waist, a snowflake on each door.
    const pts: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const z = 0.58 - (i / 12) * 1.12
      pts.push([sd * (S.side(z) + 0.003), 0.245, z])
    }
    tube(k, 'cream', pts, 0.008, 24, 4)
    const fx = sd * (S.side(0.08) + 0.004)
    for (let a = 0; a < 6; a++) {
      const ang = (a / 6) * Math.PI * 2
      const at = (d: number, off: number): V3 => [fx, 0.175 + Math.sin(ang) * d + Math.cos(ang) * off, 0.08 + Math.cos(ang) * d - Math.sin(ang) * off]
      beam(k, 'cream', at(0, 0), at(0.048, 0), 0.006)
      for (const s of SIDES) beam(k, 'cream', at(0.026, 0), at(0.04, s * 0.014), 0.005)
    }
    // Door handle and shut line.
    S.wall('chrome', rbox(0.04, 0.01, 0.008, 0.004), sd, -0.1, 0.27, 0.004)
    S.wall('dark', plane(0.004, 0.2), sd, -0.02, 0.21, 0.003)
  }

  // Bonnet: a scoop, two vent strips, and a pod of four rally lamps across the front of it.
  if (!fit.hood) {
    S.top('black', rbox(0.14, 0.03, 0.1, 0.01), 0, 0.42, 0.012)
    k.add('black', box(0.12, 0.02, 0.004), [0, S.y(0, 0.47) + 0.022, 0.472])
    for (const sd of SIDES) vent(S, sd * 0.2, 0.4, 0.05, 0.12, 4, 0)
  }
  const podY = S.y(0, 0.55) + 0.05
  k.add('black', rbox(0.46, 0.012, 0.03, 0.005), [0, podY - 0.04, 0.55])
  for (let i = 0; i < 4; i++) {
    const x = -0.18 + i * 0.12
    beam(k, 'black', [x, S.y(Math.abs(x), 0.55), 0.55], [x, podY - 0.03, 0.555], 0.008)
    lampPod(k, x, podY, 0.56, 0.042, 1)
  }

  // Nose: a mesh grille, slim lamps, a deep bumper with two fog lamps, a towing eye, a skid plate.
  k.add('black', poly([[-0.22, 0.15], [0.22, 0.15], [0.2, 0.2], [-0.2, 0.2]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 6; i++) k.add('dark', box(0.4, 0.003, 0.003), [0, 0.157 + i * 0.008, fz + 0.004])
  for (const sd of SIDES) {
    k.add('lamp', rbox(0.1, 0.03, 0.01, 0.008), [sd * 0.26, 0.205, fz - 0.012])
    lampPod(k, sd * 0.18, 0.12, fz + 0.004, 0.026, 1)
  }
  k.add('dark', rbox(0.6, 0.05, 0.02, 0.01), [0, 0.1, fz - 0.004])
  k.add('amber', new TorusGeometry(0.014, 0.004, 5, 12), [0.06, 0.1, fz + 0.01])
  if (!fit.kit) k.add('chrome', box(0.36, 0.01, 0.12), [0, 0.07, fz - 0.05], [-0.2, 0, 0])

  // Roof: a scoop at the front edge, a rack of two bars with a pair of skis strapped on.
  k.add('black', rbox(0.1, 0.03, 0.08, 0.01), [0, roofY(0.04) + 0.01, 0.04])
  for (const z of [-0.06, -0.38]) {
    k.add('black', rbox(0.56, 0.012, 0.02, 0.005), [0, roofY(z) + 0.026, z])
    for (const sd of SIDES) k.add('black', box(0.014, 0.026, 0.024), [sd * 0.26, roofY(z) + 0.012, z])
  }
  for (const x of [-0.07, 0.07]) {
    const y = roofY(-0.22) + 0.04
    k.add('amber', box(0.04, 0.008, 0.7), [x, y, -0.22])
    // (Their tips turned up at the front.)
    k.add('amber', box(0.04, 0.008, 0.06), [x, y + 0.012, 0.15], [-0.5, 0, 0])
    k.add('dark', box(0.03, 0.02, 0.05), [x, y + 0.012, -0.24])
  }

  // The wing on two swan-neck stays from the hatch, end plates either side.
  if (!fit.spoiler) {
    const wzc = -0.6, wy = roofY(-0.5) + 0.04
    for (const sd of SIDES) {
      tube(k, 'black', [[sd * 0.2, roofY(-0.52) - 0.005, -0.52], [sd * 0.2, wy + 0.03, -0.56], [sd * 0.2, wy + 0.01, wzc]], 0.009, 10, 6)
      k.add('black', box(0.008, 0.07, 0.12), [sd * 0.33, wy, wzc - 0.01])
    }
    k.add('paint', rbox(0.66, 0.014, 0.11, 0.005), [0, wy, wzc - 0.01], [0.12, 0, 0])
    k.add('cream', box(0.66, 0.004, 0.02), [0, wy + 0.004, wzc - 0.06], [0.12, 0, 0])
  }

  // Tail: wraparound lamps, the plate, a shovel clipped to the tailgate, a twin pipe and a bash bar.
  for (const sd of SIDES) k.add('tail', rbox(0.1, 0.05, 0.012, 0.008), [sd * 0.25, 0.265, tz - 0.004])
  k.add('black', box(0.12, 0.05, 0.006), [0, 0.2, tz - 0.006])
  k.add('cream', box(0.1, 0.035, 0.007), [0, 0.2, tz - 0.008])
  if (!fit.kit) {
    k.add('dark', box(0.016, 0.18, 0.012), [-0.18, 0.25, tz - 0.012])
    k.add('chrome', poly([[-0.05, 0], [0.05, 0], [0.04, 0.08], [-0.04, 0.08]]), [-0.18, 0.11, tz - 0.016])
    k.add('dark', box(0.06, 0.012, 0.012), [-0.18, 0.342, tz - 0.012])
    k.add('dark', rbox(0.6, 0.04, 0.03, 0.01), [0, 0.11, tz - 0.006])
  }
  if (!fit.exhaust) {
    k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.05, 14).rotateX(Math.PI / 2), [0.2, 0.1, tz - 0.02])
    k.add('black', new CylinderGeometry(0.016, 0.016, 0.052, 14).rotateX(Math.PI / 2), [0.2, 0.1, tz - 0.02])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.13)
}
