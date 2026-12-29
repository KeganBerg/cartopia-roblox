import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { body, cabin, rr } from '../rollCars/kit'
import { SIDES, band, beacon, box, bumper, endBand, grab, grille, handle, lamp, lightBar, plate, rbox, seam, shell, sideWindow, truckMirror, wipers } from './svckit'

// Velora Rescue ambulance: a van-fronted box ambulance. A short bonnet with a chrome grille and
// square lamps, a cab with a raked windscreen and a red-and-white light bar, then a tall white
// patient box: a red band and a row of red checks down each side, a red cross, a side door with a
// window and grab handle, frosted windows high up, scene lamps and red beacons at its corners, an
// air conditioner on the roof, and at the back two doors with windows, tall tail lamps and a step.
// Our own drawing; the name is invented.

export const AMBULANCE = { len: 1.5, wid: 0.78, wheel: 0.17 }

export function ambulanceGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = AMBULANCE.wheel
  const wz = AMBULANCE.len * 0.33
  const W = 0.39 // the box's half width
  const C = 0.37 // the cab's
  const fz = 0.75
  const tz = -0.75
  const bz = 0.12 // the box's front

  // Patient box.
  const top = shell(k, 'paint', { z0: tz, z1: bz, w: W, yb: 0.2, yt: 1.0, r: 0.035, wheels: [-wz], rw: r })
  // Cab and bonnet below the glass, then the cab's upper half with its raked front.
  shell(k, 'paint', { z0: bz - 0.04, z1: fz, w: C, yb: 0.2, yt: 0.47, r: 0.03, wheels: [wz], rw: r })
  body(k, [rr(bz - 0.04, C, 0.46, 0.94, 0.01, 0.03), rr(0.4, C, 0.46, 0.94, 0.01, 0.03), rr(0.58, C, 0.46, 0.6, 0.01, 0.03)])
  // Windscreen on the rake, side windows, pillars.
  const rake = Math.atan2(0.58 - 0.4, 0.94 - 0.6)
  k.add('black', rbox(C * 2 - 0.05, 0.33, 0.012, 0.01), [0, 0.775, 0.492], [-rake, 0, 0])
  k.add('glass', box(C * 2 - 0.08, 0.3, 0.006), [0, 0.775, 0.498], [-rake, 0, 0])
  wipers(k, 0.49, 0.775, C * 2 - 0.08, 0.3, rake)
  for (const sd of SIDES) {
    sideWindow(k, sd, C, 0.28, 0.72, 0.25, 0.2)
    seam(k, sd, C, 0.42, 0.2, 0.42, 0.6)
    seam(k, sd, C, 0.12, 0.2, 0.12, 0.9)
    handle(k, sd, C, 0.17, 0.56)
    truckMirror(k, sd, C, 0.68, 0.5)
    // A step under the cab door.
    k.add('black', rbox(0.06, 0.018, 0.14, 0.005), [sd * (C + 0.01), 0.18, 0.27])
  }
  cabin(k, h, { seatY: 0.47, seatZ: 0.24, dashZ: 0.47, dashY: 0.56, x: 0.15 })

  // Face: a chrome grille, square lamps with amber indicators under them, the bumper and a plate.
  grille(k, 0.34, fz, 0.34, 0.1, 4)
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.27, 0.36, fz, 0.1, 0.06)
    lamp(k, 'amber', 1, sd * 0.27, 0.29, fz, 0.1, 0.025)
  }
  endBand(k, 'stripe', 1, fz, -0.3, 0.3, 0.43, 0.45)
  bumper(k, 1, fz, 0.22, C * 2 + 0.04, 'black', 0.07)
  plate(k, 1, 0.22, fz + 0.06)
  // Light bar over the windscreen: red, white, red, white, red.
  lightBar(k, 0.94, 0.27, 0.62, ['tail', 'lamp', 'tail', 'lamp', 'tail'])

  // Box sides: the red band and checks, the cross, frosted windows, scene lamps.
  for (const sd of SIDES) {
    band(k, 'stripe', sd, W, tz + 0.01, bz - 0.01, 0.48, 0.54)
    for (let i = 0; ; i++) {
      const z0 = tz + 0.02 + i * 0.1
      const z1 = z0 + 0.1
      if (z1 > bz - 0.01) break
      if (i % 2 === 1) continue
      band(k, 'stripe', sd, W, z0, z1, 0.4, 0.465)
    }
    // The cross: two red bars on a white disc of paint.
    k.add('stripe', box(0.006, 0.05, 0.17), [sd * (W + 0.004), 0.75, -0.42])
    k.add('stripe', box(0.006, 0.17, 0.05), [sd * (W + 0.004), 0.75, -0.42])
    sideWindow(k, sd, W, -0.66, 0.82, 0.12, 0.1, 'cream')
    lamp(k, 'lamp', 1, sd * (W - 0.01), 0.95, bz + 0.004, 0.06, 0.03)
    k.add('lamp', rbox(0.01, 0.03, 0.08, 0.004), [sd * (W + 0.005), 0.95, -0.15])
  }
  // Side door on the kerb side (right): its outline, window, handle and a grab rail.
  const dz0 = -0.02
  const dz1 = -0.3
  seam(k, 1, W, dz0, 0.4, dz0, 0.92)
  seam(k, 1, W, dz1, 0.4, dz1, 0.92)
  seam(k, 1, W, dz1, 0.92, dz0, 0.92)
  sideWindow(k, 1, W, (dz0 + dz1) / 2, 0.78, 0.18, 0.14)
  handle(k, 1, W, dz1 + 0.04, 0.6)
  grab(k, [W + 0.02, 0.62, dz0 + 0.03], 0.2)
  k.add('black', rbox(0.08, 0.02, 0.26, 0.006), [W + 0.02, 0.21, (dz0 + dz1) / 2])

  // Roof: red beacons at the corners, the air conditioner.
  for (const sd of SIDES) {
    for (const z of [bz - 0.05, tz + 0.05]) beacon(k, sd * (W - 0.05), 1.0, z, 'tail')
  }
  k.add('dark', rbox(0.34, 0.07, 0.28, 0.02), [0, 1.03, -0.3])
  for (let i = 0; i < 4; i++) k.add('black', box(0.26, 0.006, 0.02), [0, 1.067, -0.4 + i * 0.065])
  k.add('chrome', box(0.012, 0.03, 0.5), [-0.2, 1.015, -0.3])

  // Back: two doors with windows, the checks across, tall tail lamps, a step and a plate.
  seam(k, 1, 0, tz, 0.24, tz, 0.95)
  k.add('dark', box(0.004, 0.7, 0.004), [0, 0.6, tz - 0.003])
  for (const sd of SIDES) {
    k.add('black', rbox(0.2, 0.18, 0.012, 0.008), [sd * 0.16, 0.76, tz - 0.002])
    k.add('glass', box(0.18, 0.16, 0.006), [sd * 0.16, 0.76, tz - 0.008])
    lamp(k, 'tail', -1, sd * 0.33, 0.5, tz, 0.05, 0.16)
    lamp(k, 'amber', -1, sd * 0.33, 0.37, tz, 0.05, 0.05)
    lamp(k, 'lamp', -1, sd * 0.33, 0.3, tz, 0.05, 0.03)
    handle(k, sd, 0, tz, 0.6)
    grab(k, [sd * 0.36, 0.62, tz - 0.015], 0.22)
  }
  for (let i = 0; i < 6; i++) if (i % 2 === 0) endBand(k, 'stripe', -1, tz, -0.3 + i * 0.1, -0.2 + i * 0.1, 0.4, 0.465)
  endBand(k, 'stripe', -1, tz, -0.3, 0.3, 0.48, 0.54)
  bumper(k, -1, tz, 0.2, W * 2, 'black', 0.05, 0.08)
  k.add('dark', rbox(0.5, 0.012, 0.1, 0.004), [0, 0.232, tz - 0.04])
  plate(k, -1, 0.29, tz - 0.004)

  // Underneath, between the wheels: the frame and a fuel tank.
  for (const sd of SIDES) k.add('black', box(0.05, 0.05, 1.2), [sd * 0.2, 0.2, 0])
  k.add('dark', rbox(0.18, 0.08, 0.2, 0.02), [-0.2, 0.17, 0.0])
  void top
}
