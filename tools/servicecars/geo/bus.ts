import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { cabin } from '../rollCars/kit'
import { SIDES, band, bumper, endBand, endWindow, grille, lamp, plate, rbox, box, seam, shell, sideWindow, truckMirror } from './svckit'

// Meridian Transit city bus: a long low-floor bus. Blue below, white above, a yellow line between;
// a deep windscreen under a lit destination sign, mirrors on long arms, glass doors at the front
// and in the middle on the kerb side, a row of tinted windows with black posts, an air pod on the
// roof, and at the back an engine grille, a small window and tall tail lamps.
// Our own drawing; the name is invented.

export const BUS = { len: 2.2, wid: 0.84, wheel: 0.17 }

export function busGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = BUS.wheel
  const wz = BUS.len * 0.33
  const W = 0.42
  const fz = 1.1
  const tz = -1.1

  shell(k, 'paint', { z0: tz, z1: fz, w: W, yb: 0.14, yt: 0.6, r: 0.05, wheels: [wz, -wz], rw: r })
  // The white upper half and roof.
  k.add('cream', rbox(W * 2, 0.42, fz - tz, 0.07), [0, 0.8, 0])
  band(k, 'stripe', 1, W, tz + 0.02, fz - 0.02, 0.56, 0.6, 0.002)
  band(k, 'stripe', -1, W, tz + 0.02, fz - 0.02, 0.56, 0.6, 0.002)
  k.add('dark', rbox(0.5, 0.08, 0.6, 0.03), [0, 1.04, -0.5])
  for (let i = 0; i < 5; i++) k.add('black', box(0.4, 0.006, 0.02), [0, 1.083, -0.72 + i * 0.11])

  // Windows down both sides between black posts; doors on the kerb (right) side.
  const doorFront: [number, number] = [0.8, 1.04]
  const doorMid: [number, number] = [-0.08, -0.34]
  for (const sd of SIDES) {
    let z = fz - 0.1
    if (sd > 0) z = doorFront[0] - 0.04
    while (z > tz + 0.2) {
      const l = 0.24
      const mid = z - l / 2
      const inDoor = sd > 0 && mid < doorMid[0] + 0.02 && mid > doorMid[1] - 0.02
      if (!inDoor) sideWindow(k, sd, W, mid, 0.79, l - 0.03, 0.26)
      z -= l
    }
  }
  for (const [a, b] of [doorFront, doorMid]) {
    const hi = Math.max(a, b)
    const lo = Math.min(a, b)
    k.add('black', rbox(0.012, 0.8, hi - lo, 0.006), [W + 0.002, 0.56, (a + b) / 2])
    for (const z of [(hi + lo) / 2 + (hi - lo) / 4, (hi + lo) / 2 - (hi - lo) / 4]) k.add('glass', box(0.006, 0.74, (hi - lo) / 2 - 0.02), [W + 0.008, 0.57, z])
    seam(k, 1, W + 0.006, (hi + lo) / 2, 0.18, (hi + lo) / 2, 0.94)
  }
  for (const sd of SIDES) for (let z = tz + 0.15; z < fz - 0.1; z += 0.45) lamp(k, 'amber', 1, sd * (W + 0.004), 0.22, z, 0.03, 0.014)

  // Face: the deep windscreen, the sign over it, lamps, bumper, mirrors on long arms.
  endWindow(k, 1, fz, 0.7, 0.76, 0.46, 0.04)
  k.add('black', rbox(0.62, 0.08, 0.012, 0.01), [0, 0.98, fz + 0.002])
  k.add('amber', box(0.5, 0.04, 0.006), [0, 0.98, fz + 0.008])
  grille(k, 0.3, fz, 0.3, 0.06, 3, 'black')
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.3, 0.32, fz, 0.12, 0.05)
    lamp(k, 'amber', 1, sd * 0.3, 0.26, fz, 0.12, 0.02)
    truckMirror(k, sd, W, 0.86, fz - 0.02, 0.1, 0.12)
  }
  bumper(k, 1, fz, 0.18, W * 2, 'black', 0.07, 0.05)
  plate(k, 1, 0.2, fz + 0.04)
  cabin(k, h, { seatY: 0.4, seatZ: 0.8, dashZ: 1.0, dashY: 0.52, x: -0.2, seats: 1 })

  // Back: a small window, the engine grille, tall tail lamps, bumper and plate.
  endWindow(k, -1, tz, 0.82, 0.5, 0.18)
  endBand(k, 'black', -1, tz, -0.28, 0.28, 0.3, 0.46, 0.004)
  for (let i = 0; i < 5; i++) k.add('dark', box(0.52, 0.008, 0.006), [0, 0.32 + i * 0.03, tz - 0.008])
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.36, 0.48, tz, 0.05, 0.16)
    lamp(k, 'amber', -1, sd * 0.36, 0.36, tz, 0.05, 0.04)
  }
  endBand(k, 'stripe', -1, tz, -0.3, 0.3, 0.56, 0.6)
  bumper(k, -1, tz, 0.18, W * 2, 'black', 0.07, 0.05)
  plate(k, -1, 0.24, tz - 0.002)
}
