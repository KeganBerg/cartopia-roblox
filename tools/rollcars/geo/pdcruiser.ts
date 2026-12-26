import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { body, brakes, cabin, canopy, rr, tube, wells } from './kit'
import { SIDES, box, bumper, grille, lamp, lightBar, plate, rbox } from '../serviceCars/svckit'

// Meridian PD Cruiser: the police chases' prize for player cops (Roblox only), kept after 25
// busts. The city's black-and-white patrol car turned pursuit special: lower and wider than the
// patrol sedan, a long bonnet with a black push bar and a bulge, a slim light bar (red, white,
// blue), white front doors with the gold star and a blue line, a spotlight on the driver's pillar,
// skirts, a boot wing, two pipes and a whip aerial. Our own drawing; the name is invented.

export const PDCRUISER = { len: 1.3, wid: 0.76, wheel: 0.15 }

export function pdcruiserGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PDCRUISER.wheel
  const wz = PDCRUISER.len * 0.33
  const fz = 0.65
  const tz = -0.65

  // Body below the glass: a low nose, a long flat bonnet, broad sides and a squared boot.
  const S = body(k, [
    rr(tz, 0.33, 0.17, 0.37, 0.05, 0.05),
    rr(tz + 0.04, 0.365, 0.14, 0.4, 0.05, 0.04),
    rr(-0.46, 0.38, 0.13, 0.41, 0.04, 0.04),
    rr(-0.2, 0.375, 0.13, 0.41, 0.04, 0.04),
    rr(0.2, 0.375, 0.13, 0.4, 0.04, 0.04),
    rr(0.46, 0.37, 0.13, 0.38, 0.04, 0.04),
    rr(fz - 0.04, 0.355, 0.14, 0.35, 0.05, 0.04),
    rr(fz, 0.32, 0.16, 0.32, 0.05, 0.04),
  ])
  const at = wells(k, S, wz, r)
  brakes(k, h, at, wz, r)

  // A low glass house: raked screen, sides leaning in, a long raked back window.
  const glass = new Loft([
    glassRing(-0.42, 0.33, 0.37, 0.31, 0.42, true),
    glassRing(-0.36, 0.335, 0.37, 0.305, 0.5, true),
    glassRing(-0.27, 0.338, 0.37, 0.295, 0.585, true),
    glassRing(-0.18, 0.338, 0.37, 0.29, 0.615, true),
    glassRing(0.04, 0.338, 0.37, 0.29, 0.615, true),
    glassRing(0.11, 0.338, 0.37, 0.295, 0.59, true),
    glassRing(0.19, 0.335, 0.37, 0.302, 0.52, true),
    glassRing(0.26, 0.33, 0.37, 0.31, 0.44, true),
    glassRing(0.3, 0.325, 0.37, 0.312, 0.415, true),
  ].reverse(), 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.08, -0.22], pillar: [0.3, 0.1], belt: [0.29, -0.4] })
  const roofY = glass.near(-0.07).pts[4][1] + 0.009
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.32, 0.42, -0.08], [sd * 0.29, 0.6, -0.08], 0.012)
  cabin(k, h, { seatY: 0.4, seatZ: -0.1, dashZ: 0.18, dashY: 0.42, x: 0.14, back: 0.11 })

  // A slim light bar: red, red, white, blue, blue.
  lightBar(k, roofY, -0.07, 0.5, ['tail', 'tail', 'lamp', 'display', 'display'], 0.07)

  // Bonnet: a low bulge down the middle, black.
  if (!fit.hood) {
    k.add('black', rbox(0.18, 0.02, 0.3, 0.01), [0, S.y(0, 0.45) + 0.008, 0.45])
    for (const sd of SIDES) k.add('dark', box(0.004, 0.012, 0.26), [sd * 0.09, S.y(0, 0.45) + 0.012, 0.45])
  }

  // Sides: white front doors with a gold star, a blue line, door seams, handles, black skirts.
  for (const sd of SIDES) {
    S.wall('cream', plane(0.38, 0.19), sd, 0.04, 0.3, 0.003)
    const star: [number, number][] = []
    for (let i = 0; i < 10; i++) {
      const a = Math.PI / 2 + (i * Math.PI) / 5
      const rad = i % 2 === 0 ? 0.042 : 0.018
      star.push([Math.cos(a) * rad, Math.sin(a) * rad])
    }
    S.wall('amber', poly(star), sd, 0.04, 0.29, 0.005)
    for (const z of [0.23, -0.15, -0.4]) S.wall('dark', plane(0.004, 0.22), sd, z, 0.29, 0.004)
    for (const z of [-0.1, -0.36]) S.wall('black', rbox(0.045, 0.012, 0.006, 0.003), sd, z, 0.36, 0.004)
    k.add('black', rbox(0.05, 0.04, 0.03, 0.01), [sd * 0.4, 0.44, 0.24])
    k.add('black', rbox(0.02, 0.05, 0.12, 0.006), [sd * 0.365, 0.19, fz - 0.05])
    if (!fit.kit) k.add('black', rbox(0.02, 0.03, wz * 2 - r * 2.6, 0.006), [sd * 0.383, 0.14, 0])
  }
  // (Laid on the side in short pieces, so it follows the body in at both ends.)
  for (const sd of SIDES) for (let z = -0.5; z <= 0.41; z += 0.04) S.wall('display', plane(0.042, 0.016), sd, z, 0.345, 0.005)
  // Spotlight on the driver's (left) pillar.
  k.add('chrome', new CylinderGeometry(0.022, 0.018, 0.05, 14), [-0.355, 0.48, 0.24], [Math.PI / 2, 0, 0])
  k.add('lamp', new CylinderGeometry(0.019, 0.019, 0.004, 14), [-0.355, 0.48, 0.267], [Math.PI / 2, 0, 0])

  // Face: grille with red and blue flashers, slim lamps, a black push bar, plate.
  grille(k, 0.26, fz, 0.26, 0.06, 3, 'black')
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.21, 0.29, fz, 0.1, 0.032)
    lamp(k, 'amber', 1, sd * 0.24, 0.225, fz, 0.06, 0.018)
    k.add(sd < 0 ? 'tail' : 'display', rbox(0.03, 0.016, 0.006, 0.004), [sd * 0.08, 0.26, fz + 0.012])
  }
  if (!fit.kit) bumper(k, 1, fz, 0.19, 0.7, 'black', 0.06, 0.05)
  const pz = fz + 0.07
  for (const sd of SIDES) tube(k, 'black', [[sd * 0.14, 0.16, fz + 0.03], [sd * 0.14, 0.17, pz], [sd * 0.14, 0.34, pz], [sd * 0.12, 0.36, pz - 0.02]], 0.011, 10, 6)
  k.add('black', rbox(0.34, 0.03, 0.025, 0.008), [0, 0.29, pz])
  k.add('black', rbox(0.34, 0.03, 0.025, 0.008), [0, 0.21, pz])
  plate(k, 1, 0.2, fz + 0.04)

  // Back: tail lamps right across, reversing lamps, a boot wing, bumper, plate, pipes, aerial.
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.21, 0.33, tz, 0.14, 0.04)
    lamp(k, 'lamp', -1, sd * 0.21, 0.285, tz, 0.06, 0.022)
  }
  k.add('display', box(0.1, 0.026, 0.006), [0, 0.33, tz - 0.004])
  if (!fit.spoiler) {
    const wy = S.y(0, tz + 0.08) + 0.05
    k.add('black', rbox(0.6, 0.014, 0.08, 0.005), [0, wy, tz + 0.06])
    for (const sd of SIDES) k.add('black', rbox(0.012, 0.05, 0.05, 0.004), [sd * 0.22, wy - 0.025, tz + 0.07])
  }
  if (!fit.kit) bumper(k, -1, tz, 0.19, 0.7, 'black', 0.06, 0.05)
  plate(k, -1, 0.27, tz + 0.004)
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.017, 0.017, 0.05, 14), [sd * 0.24, 0.13, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', new CylinderGeometry(0.012, 0.012, 0.002, 14), [sd * 0.24, 0.13, tz - 0.038], [Math.PI / 2, 0, 0])
  }
  k.add('black', new CylinderGeometry(0.003, 0.004, 0.32, 6), [0.24, S.y(0.24, -0.52) + 0.16, -0.52], [-0.15, 0, 0])
}
