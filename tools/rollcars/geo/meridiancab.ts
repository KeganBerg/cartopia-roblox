import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { glassRing, plane, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { body, brakes, cabin, canopy, rr, wells } from './kit'
import { SIDES, box, bumper, grille, lamp, plate, rbox } from '../serviceCars/svckit'

// Meridian Cab: the taxi shifts' rank 10 prize (Roblox only), the city's flagship cab. A long,
// stately four-door saloon in taxi yellow: an upright chrome grille between round twin lamps, a
// chrome belt line, a black-and-white checker band down each side, a lit TAXI sign on the roof
// with a checker strip and amber ends, a roof fare light, black skirts, a chrome boot trim and
// tail lamps right across. Our own drawing; the name is invented.

export const MERIDIANCAB = { len: 1.34, wid: 0.76, wheel: 0.15 }

export function meridiancabGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MERIDIANCAB.wheel
  const wz = MERIDIANCAB.len * 0.33
  const fz = 0.67
  const tz = -0.67

  // Body below the glass: an upright face, a long level bonnet, tall flat sides, a squared boot.
  const S = body(k, [
    rr(tz, 0.34, 0.17, 0.38, 0.05, 0.05),
    rr(tz + 0.04, 0.37, 0.14, 0.41, 0.05, 0.04),
    rr(-0.46, 0.385, 0.13, 0.42, 0.04, 0.04),
    rr(-0.2, 0.38, 0.13, 0.42, 0.04, 0.04),
    rr(0.2, 0.38, 0.13, 0.415, 0.04, 0.04),
    rr(0.46, 0.375, 0.13, 0.4, 0.04, 0.04),
    rr(fz - 0.04, 0.36, 0.14, 0.39, 0.05, 0.04),
    rr(fz, 0.33, 0.16, 0.36, 0.05, 0.04),
  ])
  const at = wells(k, S, wz, r)
  brakes(k, h, at, wz, r)

  // A tall, airy glass house: a gently raked screen, upright sides, a near-flat roof, an upright
  // back window (room for riders).
  const glass = new Loft([
    glassRing(-0.44, 0.34, 0.415, 0.32, 0.45, true),
    glassRing(-0.39, 0.345, 0.415, 0.315, 0.56, true),
    glassRing(-0.32, 0.348, 0.415, 0.31, 0.635, true),
    glassRing(-0.22, 0.348, 0.415, 0.305, 0.66, true),
    glassRing(0.06, 0.348, 0.415, 0.305, 0.66, true),
    glassRing(0.14, 0.348, 0.415, 0.308, 0.64, true),
    glassRing(0.22, 0.345, 0.415, 0.314, 0.57, true),
    glassRing(0.29, 0.34, 0.415, 0.32, 0.47, true),
    glassRing(0.32, 0.336, 0.415, 0.322, 0.44, true),
  ].reverse(), 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.12, -0.3], pillar: [0.32, 0.16], belt: [0.31, -0.42] })
  const roofY = glass.near(-0.08).pts[4][1] + 0.009
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.34, 0.43, -0.07], [sd * 0.31, 0.64, -0.07], 0.012)
  cabin(k, h, { seatY: 0.41, seatZ: -0.08, dashZ: 0.2, dashY: 0.43, x: 0.14, back: 0.12 })

  // The TAXI sign: a lit box on two black feet, a checker strip along its foot, amber ends.
  const sy = roofY + 0.05
  for (const dx of [-0.1, 0.1]) k.add('black', rbox(0.03, 0.03, 0.07, 0.008), [dx, roofY + 0.012, -0.08])
  k.add('lamp', rbox(0.3, 0.075, 0.1, 0.02), [0, sy, -0.08])
  for (const dz of [-1, 1]) for (let i = 0; i < 12; i++) {
    k.add(i % 2 === 0 ? 'black' : 'cream', box(0.025, 0.016, 0.004), [-0.1375 + i * 0.025, sy - 0.026, -0.08 + dz * 0.051])
  }
  for (const dz of [-1, 1]) {
    // "TAXI" in black bars on the sign's faces.
    const lz = -0.08 + dz * 0.052
    const y0 = sy + 0.009
    // (Read from outside on both faces: the back face's letters run the other way.)
    const bar = (x: number, y: number, w: number, hh: number, rz = 0) => k.add('black', box(w, hh, 0.004), [(x + 0.01) * dz, y, lz], [0, 0, rz * dz])
    bar(-0.09, y0 + 0.017, 0.04, 0.011); bar(-0.09, y0 - 0.002, 0.011, 0.038)
    bar(-0.044, y0, 0.011, 0.042, -0.32); bar(-0.026, y0, 0.011, 0.042, 0.32); bar(-0.035, y0 - 0.004, 0.022, 0.007)
    bar(0.03, y0, 0.011, 0.044, 0.6); bar(0.03, y0, 0.011, 0.044, -0.6)
    bar(0.085, y0 - 0.001, 0.011, 0.04)
  }
  for (const sd of SIDES) k.add('amber', rbox(0.018, 0.06, 0.09, 0.008), [sd * 0.155, sy, -0.08])

  // Sides: a chrome belt line, the checker band (two rows), door seams, chrome handles, black skirts.
  for (const sd of SIDES) {
    // (The belt line laid on the wall itself in short pieces, so it never floats past the bonnet.)
    for (let z = -0.56; z <= 0.5; z += 0.04) S.wall('chrome', plane(0.042, 0.009), sd, z, 0.352, 0.004)
    for (let i = 0; i < 34; i++) {
      const z = -0.56 + i * 0.033
      if (Math.abs(Math.abs(z) - wz) < r * 1.15) continue
      S.wall(i % 2 === 0 ? 'black' : 'cream', plane(0.033, 0.024), sd, z, 0.32, 0.003)
      S.wall(i % 2 === 0 ? 'cream' : 'black', plane(0.033, 0.024), sd, z, 0.296, 0.003)
    }
    for (const z of [0.26, -0.13, -0.42]) S.wall('dark', plane(0.004, 0.24), sd, z, 0.3, 0.004)
    for (const z of [-0.08, -0.37]) S.wall('chrome', rbox(0.05, 0.012, 0.006, 0.003), sd, z, 0.375, 0.004)
    // Door mirror: a chrome stalk off the door's top corner and a chrome-backed glass.
    h.bar(k, 'chrome', [sd * 0.36, 0.43, 0.27], [sd * 0.42, 0.47, 0.25], 0.008)
    k.add('chrome', rbox(0.035, 0.045, 0.022, 0.012), [sd * 0.435, 0.475, 0.25])
    k.add('glass', plane(0.03, 0.038), [sd * 0.435, 0.475, 0.238], [0, Math.PI, 0])
    // The city cab roundel on each front door: a black ring, cream face, a yellow checker star.
    S.wall('black', new CylinderGeometry(0.052, 0.052, 0.002, 24).rotateX(Math.PI / 2), sd, 0.1, 0.24, 0.003)
    S.wall('cream', new CylinderGeometry(0.044, 0.044, 0.002, 24).rotateX(Math.PI / 2), sd, 0.1, 0.24, 0.0045)
    for (let i = 0; i < 4; i++) S.wall('paint', plane(0.05, 0.012), sd, 0.1, 0.24, 0.006, (i * Math.PI) / 4)
    S.wall('black', new CylinderGeometry(0.01, 0.01, 0.002, 12).rotateX(Math.PI / 2), sd, 0.1, 0.24, 0.007)
    if (!fit.kit) k.add('black', rbox(0.02, 0.03, wz * 2 - r * 2.6, 0.006), [sd * 0.388, 0.14, 0])
  }
  // Fare light on the dash, under the screen.
  k.add('tail', rbox(0.06, 0.02, 0.02, 0.005), [0.12, 0.42, 0.27])

  // Face: an upright chrome grille with bars, round twin lamps, amber corners, a chrome bumper.
  grille(k, 0.24, fz, 0.27, 0.08, 6, 'chrome')
  k.add('chrome', rbox(0.27, 0.012, 0.01, 0.004), [0, 0.325, fz + 0.006])
  for (const sd of SIDES) {
    for (const dx of [0.17, 0.245]) {
      k.add('chrome', new CylinderGeometry(0.032, 0.032, 0.012, 18), [sd * dx, 0.29, fz + 0.002], [Math.PI / 2, 0, 0])
      k.add('lamp', new CylinderGeometry(0.026, 0.026, 0.004, 18), [sd * dx, 0.29, fz + 0.009], [Math.PI / 2, 0, 0])
    }
    lamp(k, 'amber', 1, sd * 0.25, 0.22, fz, 0.07, 0.018)
  }
  if (!fit.kit) {
    bumper(k, 1, fz, 0.19, 0.72, 'chrome', 0.05, 0.05)
    // Chrome overriders on the bumper and round fog lamps under it.
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.035, 0.09, 0.03, 0.012), [sd * 0.13, 0.2, fz + 0.04])
      k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.014, 16), [sd * 0.27, 0.14, fz + 0.01], [Math.PI / 2, 0, 0])
      k.add('lamp', new CylinderGeometry(0.019, 0.019, 0.004, 16), [sd * 0.27, 0.14, fz + 0.018], [Math.PI / 2, 0, 0])
    }
  }
  plate(k, 1, 0.2, fz + 0.02)
  // Wipers resting at the screen's foot.
  for (const x of [-0.12, 0.1]) h.bar(k, 'black', [x, 0.425, 0.31], [x + 0.13, 0.428, 0.3], 0.006)
  // A whip aerial on the back wing.
  h.bar(k, 'chrome', [-0.3, 0.385, -0.55], [-0.31, 0.62, -0.57], 0.004)

  // Back: tail lamps right across with a chrome trim between, reversing lamps, bumper, plate, pipe.
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.22, 0.34, tz, 0.15, 0.045)
    lamp(k, 'lamp', -1, sd * 0.22, 0.29, tz, 0.06, 0.02)
  }
  k.add('chrome', box(0.14, 0.02, 0.006), [0, 0.34, tz - 0.004])
  // Boot lid seam and a chrome boot handle.
  k.add('dark', box(0.5, 0.004, 0.004), [0, 0.375, tz - 0.002])
  k.add('chrome', rbox(0.06, 0.012, 0.008, 0.004), [0, 0.31, tz - 0.004])
  if (!fit.kit) bumper(k, -1, tz, 0.19, 0.72, 'chrome', 0.05, 0.05)
  plate(k, -1, 0.27, tz + 0.004)
  if (!fit.exhaust) {
    k.add('chrome', new CylinderGeometry(0.017, 0.017, 0.05, 14), [0.24, 0.13, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', new CylinderGeometry(0.012, 0.012, 0.002, 14), [0.24, 0.13, tz - 0.038], [Math.PI / 2, 0, 0])
  }
}
