import { CircleGeometry, CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, plane, poly, rbox, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, beam, cabin, canopy, lampPod, tube, wellX } from './kit'

// Kipper Kei Box: a tiny cab-over work truck. A tall, soft-cornered cab stands right over the
// front wheels with a big raked windscreen under a sun visor, round lamps in chrome buckets on
// its face either side of a slatted grille, a wrap-round bumper and corner mirrors on stalks.
// Behind it a flat bed with drop sides pressed with ribs, hinges and latches, a tubular guard
// over the cab's back window, two wooden crates roped down, combination lamps under the bed's
// corners, mud flaps, and the ladder frame, leaf springs and axle in the open underneath.
// Our own drawing; the name and badge are invented.

export const KEIBOX = { len: 1.0, wid: 0.64, wheel: 0.13 }

export function keiboxGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = KEIBOX.wheel
  const wz = KEIBOX.len * 0.33
  const fz = 0.505

  // Cab, below the glass: z, half width, bottom, shoulder, wall top, crease x, middle height.
  // A soft, nearly flat face, straight sides, a gentle round at the back corners.
  const body = new Loft([
    bodyRing(fz, 0.262, 0.135, 0.3, 0.326, 0.17, 0.334, true),
    bodyRing(0.498, 0.296, 0.118, 0.318, 0.342, 0.22, 0.348, true),
    bodyRing(0.484, 0.31, 0.106, 0.324, 0.348, 0.24, 0.354, true),
    bodyRing(0.45, 0.316, 0.1, 0.326, 0.35, 0.246, 0.356, true),
    bodyRing(0.33, 0.318, 0.1, 0.326, 0.35, 0.246, 0.356, true),
    bodyRing(0.2, 0.318, 0.1, 0.326, 0.35, 0.246, 0.356, true),
    bodyRing(0.105, 0.317, 0.1, 0.326, 0.35, 0.246, 0.356, true),
    bodyRing(0.088, 0.312, 0.104, 0.324, 0.348, 0.24, 0.354, true),
    bodyRing(0.078, 0.298, 0.112, 0.318, 0.342, 0.22, 0.348, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Glass: a big windscreen raked back from the face, flat side windows leaning in a touch,
  // a flat roof, and an upright back window.
  const glass = new Loft([
    glassRing(0.47, 0.296, 0.352, 0.286, 0.37, true),
    glassRing(0.455, 0.3, 0.352, 0.284, 0.45, true),
    glassRing(0.432, 0.302, 0.352, 0.28, 0.54, true),
    glassRing(0.408, 0.303, 0.352, 0.276, 0.606, true),
    glassRing(0.38, 0.303, 0.352, 0.274, 0.628, true),
    glassRing(0.25, 0.303, 0.352, 0.274, 0.634, true),
    glassRing(0.12, 0.303, 0.352, 0.274, 0.63, true),
    glassRing(0.097, 0.302, 0.352, 0.276, 0.612, true),
    glassRing(0.087, 0.298, 0.352, 0.278, 0.4, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.4, 0.097], pillar: [0.47, 0.405], belt: [0.462, 0.09] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // B pillar: a black post down the back edge of each door window.
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.304, 0.358, 0.112], [sd * 0.277, 0.622, 0.112], 0.014)
  // Sun visor over the windscreen, a body-colour peak.
  k.add('paint', rbox(0.56, 0.01, 0.06, 0.004), [0, roofY(0.4) - 0.002, 0.43], [0.12, 0, 0])
  // Amber beacon on the roof, in a black base.
  k.add('black', new CylinderGeometry(0.022, 0.026, 0.014, 14), [0, roofY(0.25) + 0.007, 0.25])
  k.add('amber', new SphereGeometry(0.019, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, roofY(0.25) + 0.013, 0.25], [0, 0, 0], [1, 1.3, 1])
  // Wipers parked along the foot of the windscreen.
  for (const x of [-0.13, 0.11]) h.bar(k, 'black', [x - 0.1, 0.372, 0.466], [x + 0.08, 0.372, 0.466], 0.006)

  // Front wheel arches cut into the cab sides.
  const R = 0.156
  flatWell(k, S, wz, r - 0.004, R, r, wellX(S, wz, R))

  // Cab sides: door seams round the window and down behind the arch, a flush handle, a key
  // slot, a ribbed step below the door, an amber marker on the front corner and a stripe.
  for (const sd of SIDES) {
    S.wall('dark', plane(0.004, 0.24), sd, 0.106, 0.23, 0.003)
    S.wall('dark', plane(0.004, 0.06), sd, 0.452, 0.32, 0.003)
    S.wall('dark', plane(0.17, 0.004), sd, 0.19, 0.115, 0.003)
    S.wall('black', rbox(0.05, 0.012, 0.008, 0.004), sd, 0.15, 0.31, 0.003)
    S.wall('chrome', new CircleGeometry(0.006, 10), sd, 0.12, 0.31, 0.004)
    S.wall('amber', rbox(0.03, 0.016, 0.006, 0.004), sd, 0.47, 0.28, 0.002)
    S.wall('stripe', plane(0.36, 0.026), sd, 0.29, 0.336, 0.003)
    // Step under the door, behind the arch: a black plate with three ribs.
    k.add('black', rbox(0.04, 0.012, 0.1, 0.004), [sd * 0.31, 0.098, 0.13])
    for (const dz of [-0.03, 0, 0.03]) k.add('dark', box(0.03, 0.004, 0.012), [sd * 0.31, 0.106, 0.13 + dz])
    // Corner mirror on a bent stalk off the front of the cab.
    tube(k, 'black', [[sd * 0.3, 0.37, 0.47], [sd * 0.33, 0.4, 0.49], [sd * 0.345, 0.45, 0.49]], 0.0055, 10, 6)
    k.add('black', rbox(0.022, 0.06, 0.036, 0.008), [sd * 0.35, 0.47, 0.49], [0, sd * 0.3, 0])
    k.add('glass', plane(0.028, 0.05), [sd * 0.346, 0.47, 0.4715], [0, Math.PI + sd * 0.3, 0])
  }
  cabin(k, h, { seatY: 0.27, seatZ: 0.2, dashZ: 0.43, dashY: 0.38, x: 0.12 })

  // Face: round lamps in chrome buckets, amber indicators under them, a chrome-slatted grille
  // between them with the badge, a slot vent across the top of the face and a plate.
  for (const sd of SIDES) {
    lampPod(k, sd * 0.185, 0.262, fz, 0.042, 1)
    k.add('black', rbox(0.06, 0.026, 0.008, 0.008), [sd * 0.185, 0.19, fz + 0.002])
    k.add('amber', rbox(0.052, 0.018, 0.006, 0.006), [sd * 0.185, 0.19, fz + 0.005])
  }
  k.add('black', rbox(0.2, 0.08, 0.01, 0.012), [0, 0.252, fz + 0.002])
  for (const y of [0.228, 0.244, 0.26, 0.276]) k.add('chrome', rbox(0.184, 0.007, 0.006, 0.0025), [0, y, fz + 0.007])
  // Badge: a chrome fish over the grille.
  k.add('chrome', poly([[-0.022, 0], [0.008, 0.01], [0.02, 0.0], [0.03, 0.01], [0.03, -0.01], [0.02, 0.0], [0.008, -0.01]]), [0, 0.302, fz + 0.002])
  k.add('black', rbox(0.34, 0.012, 0.006, 0.004), [0, 0.322, fz - 0.001])
  for (let i = 0; i < 6; i++) k.add('dark', box(0.04, 0.003, 0.004), [-0.125 + i * 0.05, 0.322, fz + 0.002])
  if (!fit.kit) {
    // Wrap-round bumper with rubber end caps and a plate.
    k.add('black', rbox(0.6, 0.05, 0.05, 0.016), [0, 0.138, fz + 0.01])
    for (const sd of SIDES) k.add('dark', rbox(0.05, 0.05, 0.08, 0.016), [sd * 0.28, 0.138, fz - 0.01])
    k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.142, fz + 0.036])
    k.add('black', box(0.11, 0.024, 0.002), [0, 0.142, fz + 0.0385])
  }

  // Chassis: a black ladder frame from the front bumper to the tail, crossmembers, the rear
  // axle on leaf springs with shocks, a fuel tank and the exhaust running back on the left.
  for (const sd of SIDES) beam(k, 'black', [sd * 0.17, 0.165, 0.44], [sd * 0.17, 0.165, -0.49], 0.035, 0.05)
  for (const z of [0.3, 0.02, -0.2, -0.46]) k.add('black', box(0.34, 0.03, 0.035), [0, 0.165, z])
  k.add('dark', new CylinderGeometry(0.03, 0.03, 0.56, 12), [0, r - 0.005, -wz], [0, 0, Math.PI / 2])
  k.add('dark', new SphereGeometry(0.055, 14, 10), [0, r - 0.005, -wz], [0, 0, 0], [0.9, 1, 1])
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) k.add('dark', box(0.04, 0.008, 0.26 - i * 0.05), [sd * 0.22, r + 0.02 + i * 0.009, -wz])
    h.bar(k, 'chrome', [sd * 0.2, r - 0.01, -wz + 0.06], [sd * 0.2, 0.17, -wz + 0.12], 0.008)
  }
  k.add('dark', rbox(0.18, 0.08, 0.14, 0.02), [0.15, 0.17, -0.05])
  tube(k, 'chrome', [[-0.1, 0.13, 0.1], [-0.2, 0.12, -0.1], [-0.2, 0.12, -0.42], [-0.18, 0.125, -0.5]], 0.012, 14, 8)
  if (!fit.exhaust) k.add('black', disc(0.009, 12), [-0.18, 0.125, -0.5065], [0, Math.PI, 0])

  // Bed: the deck with ribs pressed along it, drop sides and tailgate pressed with two ribs
  // each, hinges along their foot, latches at the corners, rope hooks along the sides.
  const bz0 = 0.064
  const bz1 = -0.5
  const bl = bz0 - bz1
  const bc = (bz0 + bz1) / 2
  const by = 0.3
  k.add('paint', box(0.62, 0.03, bl), [0, by, bc])
  for (let i = 0; i < 7; i++) k.add('dark', rbox(0.018, 0.008, bl - 0.04, 0.003), [-0.24 + i * 0.08, by + 0.017, bc])
  const gate = 0.1
  for (const sd of SIDES) {
    const x = sd * 0.302
    k.add('paint', rbox(0.016, gate, bl, 0.005), [x, by + 0.015 + gate / 2, bc])
    for (const y of [by + 0.05, by + 0.085]) k.add('paint', rbox(0.006, 0.012, bl - 0.08, 0.003), [sd * 0.311, y, bc])
    for (const z of [bz0 - 0.08, bc, bz1 + 0.08]) k.add('dark', new CylinderGeometry(0.007, 0.007, 0.05, 10), [sd * 0.31, by + 0.01, z], [Math.PI / 2, 0, 0])
    for (const z of [bz0 - 0.005, bz1 + 0.005]) k.add('chrome', rbox(0.01, 0.03, 0.012, 0.003), [sd * 0.311, by + 0.08, z])
    for (const z of [-0.02, -0.2, -0.38]) k.add('black', new CylinderGeometry(0.004, 0.004, 0.02, 6), [sd * 0.314, by - 0.012, z], [0, 0, Math.PI / 2])
  }
  k.add('paint', rbox(0.62, gate, 0.016, 0.005), [0, by + 0.015 + gate / 2, bz1])
  for (const y of [by + 0.05, by + 0.085]) k.add('paint', rbox(0.52, 0.012, 0.006, 0.003), [0, y, bz1 - 0.011])
  for (const sd of SIDES) k.add('chrome', rbox(0.03, 0.012, 0.008, 0.003), [sd * 0.26, by + 0.1, bz1 - 0.011])
  // Front of the bed and the guard over the back window: a frame of black tubes with
  // uprights in it, standing a little above the roof line.
  k.add('paint', rbox(0.62, gate, 0.016, 0.005), [0, by + 0.015 + gate / 2, bz0])
  const gy = 0.66
  for (const sd of SIDES) tube(k, 'black', [[sd * 0.29, by + 0.11, bz0 - 0.004], [sd * 0.29, gy - 0.03, bz0 - 0.004], [sd * 0.26, gy, bz0 - 0.004]], 0.011, 12, 8)
  h.bar(k, 'black', [-0.26, gy, bz0 - 0.004], [0.26, gy, bz0 - 0.004], 0.011)
  h.bar(k, 'black', [-0.29, 0.5, bz0 - 0.004], [0.29, 0.5, bz0 - 0.004], 0.009)
  for (let i = 1; i < 8; i++) h.bar(k, 'black', [-0.29 + i * 0.0725, by + 0.11, bz0 - 0.004], [-0.29 + i * 0.0725, gy, bz0 - 0.004], 0.005)

  // Load: two wooden crates and a sack, with a rope over them.
  const crate = (x: number, z: number, s: number, turn: number) => {
    k.add('wood', box(s, s * 0.8, s), [x, by + 0.015 + s * 0.4, z], [0, turn, 0])
    for (const dy of [-0.25, 0.05, 0.3]) k.add('dark', box(s + 0.004, 0.004, s + 0.004), [x, by + 0.015 + s * 0.4 + dy * s, z], [0, turn, 0])
  }
  crate(-0.13, -0.12, 0.17, 0.08)
  crate(0.14, -0.34, 0.15, -0.12)
  k.add('cream', new SphereGeometry(0.07, 14, 10), [0.13, by + 0.06, -0.08], [0, 0.3, 0], [1.1, 0.7, 1.4])
  tube(k, 'cream', [[-0.31, by + 0.11, -0.08], [-0.2, by + 0.16, -0.1], [-0.05, by + 0.165, -0.12], [0.08, by + 0.15, -0.14], [0.31, by + 0.11, -0.16]], 0.005, 16, 5)

  // Rear fenders over each back wheel, under the bed, and mud flaps.
  for (const sd of SIDES) {
    k.add('black', new CylinderGeometry(r + 0.018, r + 0.018, 0.07, 16, 1, true, Math.PI * 0.12, Math.PI * 0.76), [sd * 0.275, r - 0.004, -wz], [0, 0, Math.PI / 2])
    k.add('black', rbox(0.06, 0.07, 0.006, 0.003), [sd * 0.275, 0.1, -wz - 0.15])
  }

  // Tail: a combination lamp under each corner of the bed (tail, indicator, reversing), a
  // step bumper, a plate with its lamp and a tow ball.
  const tz = bz1 - 0.012
  for (const sd of SIDES) {
    k.add('black', rbox(0.11, 0.05, 0.035, 0.008), [sd * 0.24, 0.255, tz + 0.01])
    k.add('tail', rbox(0.04, 0.038, 0.006, 0.004), [sd * 0.265, 0.255, tz - 0.008])
    k.add('amber', rbox(0.028, 0.038, 0.006, 0.004), [sd * 0.228, 0.255, tz - 0.008])
    k.add('lamp', rbox(0.018, 0.038, 0.006, 0.004), [sd * 0.203, 0.255, tz - 0.008])
  }
  if (!fit.kit) {
    k.add('black', rbox(0.52, 0.035, 0.04, 0.01), [0, 0.165, tz])
  }
  k.add('chrome', rbox(0.1, 0.034, 0.004, 0.004), [0, 0.225, tz + 0.012])
  k.add('black', box(0.09, 0.024, 0.002), [0, 0.225, tz + 0.0095])
  k.add('lamp', box(0.03, 0.006, 0.006), [0, 0.248, tz + 0.012])
  k.add('chrome', new SphereGeometry(0.012, 12, 8), [0, 0.18, tz - 0.045])
  k.add('black', box(0.03, 0.012, 0.05), [0, 0.165, tz - 0.02])

  // A pin stripe along the bed sides.
  for (const sd of SIDES) k.add('stripe', box(0.004, 0.012, bl - 0.06), [sd * 0.3125, by + 0.115, bc])

  h.brakes(k, (z) => (z > 0 ? wellX(S, z, R) - 0.025 : 0.255), wz, r, 0.14)
}
