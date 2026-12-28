import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { body, brakes, cabin, canopy, rr, tube, wells } from '../rollCars/kit'
import { SIDES, box, bumper, grille, lamp, lightBar, plate, rbox } from './svckit'

// Velora Police cruiser: a black-and-white patrol sedan. A long bonnet with a black push bar over
// the grille, a glass house with a light bar across its roof (red on the left, blue on the right,
// white in the middle), white front doors with a gold star and a blue line down the sides, a
// spotlight on the driver's pillar, a whip aerial on the boot, and tail lamps across its back.
// Our own drawing; the name is invented.

export const POLICE = { len: 1.24, wid: 0.7, wheel: 0.15 }

export function policeGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = POLICE.wheel
  const wz = POLICE.len * 0.33
  const fz = 0.62
  const tz = -0.62

  // Body below the glass: a low nose, a flat bonnet, straight sides and a squared boot.
  const S = body(k, [
    rr(tz, 0.31, 0.18, 0.39, 0.05, 0.05),
    rr(tz + 0.04, 0.34, 0.15, 0.42, 0.05, 0.04),
    rr(-0.45, 0.35, 0.14, 0.43, 0.04, 0.04),
    rr(-0.2, 0.35, 0.14, 0.43, 0.04, 0.04),
    rr(0.2, 0.35, 0.14, 0.42, 0.04, 0.04),
    rr(0.45, 0.35, 0.14, 0.4, 0.04, 0.04),
    rr(fz - 0.04, 0.34, 0.15, 0.37, 0.05, 0.04),
    rr(fz, 0.31, 0.17, 0.34, 0.05, 0.04),
  ])
  const at = wells(k, S, wz, r)
  brakes(k, h, at, wz, r)

  // Glass house: raked screen, upright sides leaning in, a raked back window.
  const glass = new Loft([
    glassRing(-0.4, 0.31, 0.425, 0.3, 0.44, true),
    glassRing(-0.35, 0.315, 0.425, 0.295, 0.53, true),
    glassRing(-0.27, 0.318, 0.425, 0.285, 0.64, true),
    glassRing(-0.2, 0.318, 0.425, 0.28, 0.675, true),
    glassRing(0.06, 0.318, 0.425, 0.28, 0.675, true),
    glassRing(0.12, 0.318, 0.425, 0.285, 0.655, true),
    glassRing(0.19, 0.318, 0.425, 0.292, 0.58, true),
    glassRing(0.25, 0.315, 0.425, 0.3, 0.49, true),
    glassRing(0.28, 0.31, 0.425, 0.302, 0.44, true),
  ].reverse(), 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.1, -0.24], pillar: [0.28, 0.12], belt: [0.27, -0.38] })
  const roofY = glass.near(-0.06).pts[4][1] + 0.009
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.3, 0.44, -0.07], [sd * 0.27, 0.66, -0.07], 0.012)
  cabin(k, h, { seatY: 0.28, seatZ: -0.06, dashZ: 0.2, dashY: 0.39, x: 0.13 })

  // Light bar: red, red, white, blue, blue, on two feet.
  lightBar(k, roofY, -0.06, 0.52, ['tail', 'tail', 'lamp', 'stripe', 'stripe'], 0.09)

  // Sides: white front doors with a gold star, a blue line, door seams and handles.
  for (const sd of SIDES) {
    S.wall('cream', plane(0.36, 0.2), sd, 0.06, 0.31, 0.003)
    const star: [number, number][] = []
    for (let i = 0; i < 10; i++) {
      const a = Math.PI / 2 + (i * Math.PI) / 5
      const rad = i % 2 === 0 ? 0.04 : 0.017
      star.push([Math.cos(a) * rad, Math.sin(a) * rad])
    }
    S.wall('amber', poly(star), sd, 0.06, 0.3, 0.005)
    for (const z of [0.24, -0.12, -0.38]) S.wall('dark', plane(0.004, 0.24), sd, z, 0.3, 0.004)
    for (const z of [-0.07, -0.33]) S.wall('black', rbox(0.045, 0.012, 0.006, 0.003), sd, z, 0.38, 0.004)
    // Mirror on the door's front corner.
    k.add('black', rbox(0.05, 0.04, 0.03, 0.01), [sd * 0.38, 0.46, 0.23])
    // Black bumper ends wrapping round the corners.
    k.add('black', rbox(0.02, 0.05, 0.12, 0.006), [sd * 0.345, 0.2, fz - 0.05])
  }
  for (const sd of SIDES) k.add('stripe', box(0.006, 0.018, 0.88), [sd * 0.353, 0.395, -0.04])
  // Spotlight on the driver's (left) pillar.
  k.add('chrome', new CylinderGeometry(0.022, 0.018, 0.05, 14), [-0.34, 0.5, 0.22], [Math.PI / 2, 0, 0])
  k.add('lamp', new CylinderGeometry(0.019, 0.019, 0.004, 14), [-0.34, 0.5, 0.247], [Math.PI / 2, 0, 0])

  // Face: grille, lamps, a black push bar with two uprights, plate.
  grille(k, 0.27, fz, 0.24, 0.07, 3, 'black')
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.2, 0.3, fz, 0.09, 0.04)
    lamp(k, 'amber', 1, sd * 0.22, 0.235, fz, 0.06, 0.02)
    // Small flashers in the grille: red left, blue right.
    k.add(sd < 0 ? 'tail' : 'stripe', rbox(0.03, 0.016, 0.006, 0.004), [sd * 0.08, 0.27, fz + 0.012])
  }
  bumper(k, 1, fz, 0.2, 0.66, 'black', 0.06, 0.05)
  const pz = fz + 0.07
  for (const sd of SIDES) tube(k, 'black', [[sd * 0.14, 0.17, fz + 0.03], [sd * 0.14, 0.18, pz], [sd * 0.14, 0.36, pz], [sd * 0.12, 0.38, pz - 0.02]], 0.011, 10, 6)
  k.add('black', rbox(0.34, 0.03, 0.025, 0.008), [0, 0.3, pz])
  k.add('black', rbox(0.34, 0.03, 0.025, 0.008), [0, 0.22, pz])
  plate(k, 1, 0.21, fz + 0.04)

  // Back: tail lamps right across, reversing lamps, bumper, plate, aerial.
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.2, 0.34, tz, 0.13, 0.045)
    lamp(k, 'lamp', -1, sd * 0.2, 0.29, tz, 0.06, 0.025)
  }
  k.add('stripe', box(0.1, 0.03, 0.006), [0, 0.34, tz - 0.004])
  bumper(k, -1, tz, 0.2, 0.66, 'black', 0.06, 0.05)
  plate(k, -1, 0.28, tz + 0.004)
  k.add('black', new CylinderGeometry(0.003, 0.004, 0.32, 6), [0.22, 0.6, -0.5], [-0.15, 0, 0])
}
