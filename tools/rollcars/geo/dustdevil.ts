import { CircleGeometry, CylinderGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, plane, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, cabin, canopy, lampPod, tube, wellX } from './kit'

// Dust Devil: the Sundown Badlands rally prize (Roblox only). A short, square-shouldered
// eighties rally hatchback standing tall on long-travel springs: boxy blistered arches over all
// four wheels, a big roof scoop feeding the engine behind the seats, a bar of four driving lamps
// across the nose, rubber bonnet straps, red tow hooks, an aluminium skid plate, a roll cage
// showing through the glass, a tall hatch wing on swan-neck struts, door number roundels and a
// sponsor band, mud flaps behind every wheel and a side-exit exhaust. Our own drawing; the name
// and badges are invented.

export const DUSTDEVIL = { len: 1.12, wid: 0.8, wheel: 0.16 }

export function dustdevilGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = DUSTDEVIL.wheel
  const wz = DUSTDEVIL.len * 0.33
  const fz = 0.56
  const tz = -0.54

  // Body below the glass: z, half width, bottom, shoulder, wall top, crease x, middle height.
  // Square shoulders with the arches standing out as boxy blisters front and back.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.16, 0.31, 0.33, 0.22, 0.33),
    bodyRing(0.548, 0.37, 0.148, 0.33, 0.35, 0.26, 0.352),
    bodyRing(0.52, 0.402, 0.142, 0.34, 0.36, 0.28, 0.362),
    bodyRing(0.4, 0.408, 0.14, 0.346, 0.366, 0.29, 0.37),
    bodyRing(0.25, 0.406, 0.14, 0.348, 0.368, 0.29, 0.374),
    bodyRing(0.2, 0.378, 0.14, 0.35, 0.37, 0.29, 0.376),
    bodyRing(0.0, 0.374, 0.14, 0.35, 0.372, 0.29, 0.378),
    bodyRing(-0.16, 0.378, 0.14, 0.35, 0.372, 0.29, 0.378),
    bodyRing(-0.22, 0.41, 0.14, 0.35, 0.372, 0.29, 0.378),
    bodyRing(-0.48, 0.414, 0.142, 0.352, 0.374, 0.29, 0.38),
    bodyRing(-0.525, 0.39, 0.15, 0.35, 0.372, 0.28, 0.378),
    bodyRing(tz, 0.36, 0.16, 0.346, 0.368, 0.26, 0.374),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Glass: an upright windscreen, flat side windows, a flat roof and a steep hatch.
  const glass = new Loft([
    glassRing(0.24, 0.34, 0.37, 0.31, 0.39, true),
    glassRing(0.21, 0.34, 0.37, 0.304, 0.48, true),
    glassRing(0.15, 0.34, 0.37, 0.296, 0.58, true),
    glassRing(0.1, 0.34, 0.37, 0.292, 0.61, true),
    glassRing(-0.05, 0.34, 0.37, 0.29, 0.62, true),
    glassRing(-0.25, 0.34, 0.37, 0.29, 0.618, true),
    glassRing(-0.36, 0.336, 0.37, 0.29, 0.6, true),
    glassRing(-0.46, 0.33, 0.37, 0.29, 0.5, true),
    glassRing(-0.52, 0.326, 0.37, 0.29, 0.39, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.12, -0.38], pillar: [0.24, 0.12], belt: [0.23, -0.5] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  for (const sd of SIDES) {
    // B and C pillars.
    h.bar(k, 'black', [sd * 0.34, 0.376, -0.05], [sd * 0.292, 0.612, -0.05], 0.016)
    h.bar(k, 'black', [sd * 0.338, 0.376, -0.33], [sd * 0.292, 0.606, -0.36], 0.02)
    // Square door mirror on a short arm.
    k.add('black', rbox(0.03, 0.012, 0.02, 0.004), [sd * 0.36, 0.39, 0.2])
    k.add('paint', rbox(0.03, 0.045, 0.05, 0.008), [sd * 0.385, 0.405, 0.2])
    k.add('glass', plane(0.022, 0.036), [sd * 0.385, 0.405, 0.174], [0, Math.PI, 0])
  }

  // Roll cage through the glass: a hoop behind the seats, A-pillar bars, a roof cross and
  // diagonals.
  const cy = 0.58
  for (const sd of SIDES) {
    tube(k, 'cream', [[sd * 0.25, 0.3, -0.12], [sd * 0.26, cy - 0.03, -0.12], [sd * 0.22, cy, -0.12]], 0.01, 10, 6)
    tube(k, 'cream', [[sd * 0.25, 0.3, 0.18], [sd * 0.24, 0.5, 0.12], [sd * 0.22, cy, 0.04]], 0.009, 10, 6)
    h.bar(k, 'cream', [sd * 0.22, cy, -0.12], [sd * 0.22, cy, 0.04], 0.009)
    h.bar(k, 'cream', [sd * 0.25, 0.3, -0.12], [sd * 0.2, 0.3, -0.42], 0.008)
  }
  h.bar(k, 'cream', [-0.22, cy, -0.12], [0.22, cy, -0.12], 0.01)
  h.bar(k, 'cream', [-0.25, 0.32, -0.12], [0.22, cy - 0.01, -0.12], 0.008)
  cabin(k, h, { seatY: 0.29, seatZ: -0.02, dashZ: 0.2, dashY: 0.4, x: 0.13, back: 0.2 })

  // Roof: a big scoop in body colour with a black mouth and splitter, a roof vent, and a whip
  // antenna at the back corner.
  const sz = 0.0
  k.add('paint', rbox(0.2, 0.06, 0.26, 0.02), [0, roofY(sz) + 0.026, sz - 0.04])
  k.add('black', rbox(0.17, 0.042, 0.01, 0.008), [0, roofY(sz) + 0.03, sz + 0.092])
  for (let i = 0; i < 5; i++) k.add('dark', box(0.004, 0.038, 0.012), [-0.064 + i * 0.032, roofY(sz) + 0.03, sz + 0.094])
  k.add('black', rbox(0.06, 0.012, 0.05, 0.004), [0.18, roofY(-0.26) + 0.006, -0.26])
  tube(k, 'black', [[-0.22, roofY(-0.34), -0.34], [-0.22, roofY(-0.34) + 0.16, -0.36], [-0.22, roofY(-0.34) + 0.3, -0.39]], 0.0025, 8, 4)

  // Arches: black wells inside the blisters, a dark lip round each.
  const R = 0.19
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Sides: door seams, a flush handle, the number roundel, a sponsor band, the fuel filler,
  // black sill and a side-exit exhaust ahead of the rear arch.
  for (const sd of SIDES) {
    S.wall('dark', plane(0.004, 0.2), sd, 0.17, 0.26, 0.003)
    S.wall('dark', plane(0.004, 0.2), sd, -0.15, 0.26, 0.003)
    S.wall('black', rbox(0.05, 0.012, 0.008, 0.004), sd, -0.11, 0.33, 0.003)
    S.wall('cream', new CircleGeometry(0.06, 24), sd, 0.01, 0.255, 0.004)
    S.wall('stripe', new TorusGeometry(0.058, 0.006, 4, 24), sd, 0.01, 0.255, 0.006)
    // Number: three bold black bars like a "1" with a foot, inside the roundel.
    S.wall('black', box(0.016, 0.07, 0.004), sd, 0.01, 0.255, 0.007)
    S.wall('black', box(0.04, 0.012, 0.004), sd, 0.01, 0.222, 0.007)
    S.wall('black', box(0.012, 0.03, 0.004), sd, 0.01 + sd * 0.012, 0.28, 0.007, sd * 0.9)
    S.wall('stripe', plane(0.98, 0.03), sd, 0.0, 0.18, 0.003)
    S.wall('chrome', new CircleGeometry(0.018, 14), sd, -0.42, 0.33, 0.004)
    S.wall('black', new CircleGeometry(0.012, 12), sd, -0.42, 0.33, 0.006)
    k.add('black', rbox(0.03, 0.04, 0.38, 0.008), [sd * 0.385, 0.155, -0.0])
  }
  // Side-exit exhaust on the right: a chrome tip under the sill ahead of the rear wheel.
  if (!fit.exhaust) {
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.06, 14), [0.39, 0.15, -0.2], [0, 0, Math.PI / 2])
    k.add('black', disc(0.013, 12), [0.421, 0.15, -0.2], [0, Math.PI / 2, 0])
  }

  // Bonnet: a raised bulge with two vents, two rubber straps with steel pins across its nose,
  // and wipers at the foot of the windscreen.
  S.top('paint', rbox(0.26, 0.22, 0.02, 0.008), 0, 0.4, 0.004)
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.2, 0.36, 0.08, 0.1, 4)
  for (const sd of SIDES) {
    S.top('black', box(0.022, 0.08, 0.004), sd * 0.16, 0.52, 0.006)
    S.top('chrome', box(0.014, 0.014, 0.006), sd * 0.16, 0.484, 0.008)
  }
  for (const x of [-0.14, 0.12]) h.bar(k, 'black', [x - 0.1, 0.376, 0.238], [x + 0.08, 0.376, 0.238], 0.004)

  // Nose: square headlamps in a black grille, the badge, a light bar of four driving lamps on
  // the bumper, red tow hooks, a skid plate under the front.
  k.add('black', rbox(0.62, 0.09, 0.008, 0.01), [0, 0.28, fz + 0.002])
  for (let i = 0; i < 5; i++) k.add('dark', box(0.2, 0.005, 0.004), [0, 0.252 + i * 0.014, fz + 0.007])
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.11, 0.07, 0.006, 0.008), [sd * 0.22, 0.28, fz + 0.006])
    k.add('lamp', rbox(0.096, 0.056, 0.006, 0.006), [sd * 0.22, 0.28, fz + 0.009])
    k.add('amber', rbox(0.05, 0.022, 0.006, 0.004), [sd * 0.3, 0.215, fz + 0.004])
  }
  // Badge: a small chrome whirlwind (three stacked rings).
  for (let i = 0; i < 3; i++) k.add('chrome', new TorusGeometry(0.018 - i * 0.005, 0.0025, 4, 14), [0, 0.3 - i * 0.008, fz + 0.01])
  if (!fit.kit) {
    k.add('black', rbox(0.7, 0.06, 0.06, 0.016), [0, 0.18, fz + 0.016])
    k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.18, fz + 0.047])
    k.add('black', box(0.11, 0.024, 0.002), [0, 0.18, fz + 0.05])
    // Skid plate: brushed aluminium under the nose, bolted, with a lip.
    k.add('chrome', rbox(0.5, 0.012, 0.22, 0.004), [0, 0.13, fz - 0.06], [-0.18, 0, 0])
    for (const x of [-0.18, -0.06, 0.06, 0.18]) k.add('dark', new CylinderGeometry(0.006, 0.006, 0.004, 8), [x, 0.137, fz + 0.03])
    for (const sd of SIDES) {
      k.add('tail', new TorusGeometry(0.014, 0.0045, 6, 12), [sd * 0.27, 0.155, fz + 0.05], [0, Math.PI / 2, 0])
    }
  }
  // The four-lamp bar: a black tube across the nose on two posts, four round lamps in chrome
  // buckets with black covers' straps.
  const ly = 0.255, lz = fz + 0.07
  h.bar(k, 'black', [-0.29, ly - 0.03, lz - 0.01], [0.29, ly - 0.03, lz - 0.01], 0.012)
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.2, 0.2, fz + 0.04], [sd * 0.2, ly - 0.03, lz - 0.01], 0.01)
  for (const x of [-0.24, -0.08, 0.08, 0.24]) {
    lampPod(k, x, ly, lz, 0.042, 1)
    k.add('black', box(0.004, 0.084, 0.004), [x, ly, lz + 0.006])
  }

  // Hatch wing: a tall plank on swan-neck struts off the hatch, with end plates.
  if (!fit.spoiler) {
    const wy = 0.68, wzc = -0.46
    for (const sd of SIDES) tube(k, 'black', [[sd * 0.2, 0.52, -0.48], [sd * 0.2, 0.6, -0.5], [sd * 0.2, wy - 0.01, wzc - 0.04]], 0.01, 10, 6)
    k.add('paint', rbox(0.72, 0.016, 0.14, 0.006), [0, wy, wzc - 0.05], [0.12, 0, 0])
    k.add('black', box(0.68, 0.012, 0.02), [0, wy - 0.004, wzc - 0.12], [0.5, 0, 0])
    for (const sd of SIDES) k.add('black', rbox(0.008, 0.07, 0.16, 0.003), [sd * 0.364, wy + 0.01, wzc - 0.05])
  }

  // Tail: square lamps in a black band, a rear fog lamp, the plate, a bumper, twin pipes.
  k.add('black', box(0.7, 0.07, 0.006), [0, 0.3, tz - 0.001])
  for (const sd of SIDES) {
    k.add('tail', rbox(0.12, 0.054, 0.006, 0.006), [sd * 0.25, 0.3, tz - 0.005])
    k.add('amber', rbox(0.04, 0.054, 0.006, 0.004), [sd * 0.155, 0.3, tz - 0.005])
    k.add('lamp', rbox(0.024, 0.054, 0.006, 0.004), [sd * 0.115, 0.3, tz - 0.005])
  }
  k.add('tail', rbox(0.04, 0.02, 0.006, 0.004), [-0.2, 0.2, tz - 0.004])
  k.add('chrome', rbox(0.12, 0.04, 0.004, 0.004), [0, 0.25, tz - 0.003])
  k.add('black', box(0.11, 0.03, 0.002), [0, 0.25, tz - 0.0055])
  if (!fit.kit) k.add('black', rbox(0.7, 0.06, 0.05, 0.016), [0, 0.18, tz - 0.012])
  if (!fit.exhaust) for (const x of [0.17, 0.22]) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [x, 0.15, tz - 0.02], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 12), [x, 0.15, tz - 0.0455], [0, Math.PI, 0])
  }

  // Mud flaps behind every wheel: black rubber with a stripe-coloured badge, hung on a bracket.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const z = zz - R - 0.02
    k.add('black', rbox(0.11, 0.12, 0.006, 0.003), [sd * 0.36, 0.1, z])
    k.add('stripe', rbox(0.07, 0.02, 0.004, 0.002), [sd * 0.36, 0.11, z - 0.004])
    k.add('dark', box(0.11, 0.008, 0.02), [sd * 0.36, 0.165, z + 0.006])
  }

  // Under the body: long-travel struts showing in each well and an exposed sump guard.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    h.bar(k, 'chrome', [sd * 0.27, r, zz], [sd * 0.25, 0.32, zz + 0.02], 0.012)
    for (let i = 0; i < 4; i++) k.add('amber', new TorusGeometry(0.02, 0.003, 4, 10), [sd * (0.267 - i * 0.004), r + 0.05 + i * 0.022, zz + 0.004 + i * 0.002], [Math.PI / 2, 0, 0])
  }
  beam(k, 'dark', [0, 0.14, 0.3], [0, 0.14, -0.3], 0.3, 0.02)

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
