import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { cabin } from '../rollCars/kit'
import { SIDES, band, beacon, box, bumper, endBand, endWindow, grab, grille, handle, lamp, plate, rbox, seam, shell, sideWindow, truckMirror } from './svckit'

// Meridian Sanitation garbage truck: a cab-over refuse truck. A flat-faced cab with a big
// windscreen, two amber beacons and tall mirrors; behind it the ribbed green body with a yellow
// band, a ladder up its side, and at the back the loader: a sloped tailgate with a black hopper
// mouth, yellow-and-black chevrons, the bin lifter's chrome arms, tail lamps, and a step and grab
// rail each side for the crew. Our own drawing; the name is invented.

export const GARBAGE = { len: 1.7, wid: 0.82, wheel: 0.18 }

export function garbageGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = GARBAGE.wheel
  const wz = GARBAGE.len * 0.33
  const W = 0.41
  const fz = 0.85
  const tz = -0.85

  // Cab.
  shell(k, 'paint', { z0: 0.47, z1: fz, w: 0.4, yb: 0.22, yt: 0.96, r: 0.04, wheels: [wz], rw: r })
  k.add('cream', rbox(0.8, 0.03, 0.36, 0.012), [0, 0.965, 0.66])
  endWindow(k, 1, fz, 0.74, 0.68, 0.3)
  for (const sd of SIDES) {
    sideWindow(k, sd, 0.4, 0.7, 0.74, 0.2, 0.22)
    seam(k, sd, 0.4, 0.58, 0.38, 0.58, 0.88)
    seam(k, sd, 0.4, 0.82, 0.38, 0.82, 0.88)
    handle(k, sd, 0.4, 0.62, 0.58)
    truckMirror(k, sd, 0.4, 0.74, 0.8, 0.07, 0.16)
    k.add('black', rbox(0.06, 0.02, 0.16, 0.005), [sd * 0.41, 0.24, 0.7])
    k.add('black', rbox(0.06, 0.02, 0.16, 0.005), [sd * 0.41, 0.34, 0.7])
    beacon(k, sd * 0.3, 0.98, 0.6, 'amber', 0.026)
  }
  cabin(k, h, { seatY: 0.55, seatZ: 0.62, dashZ: 0.8, dashY: 0.62, x: 0.16 })
  grille(k, 0.44, fz, 0.4, 0.12, 4)
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.3, 0.44, fz, 0.1, 0.06)
    lamp(k, 'amber', 1, sd * 0.3, 0.37, fz, 0.1, 0.025)
  }
  bumper(k, 1, fz, 0.25, 0.86, 'chrome', 0.08, 0.06)
  plate(k, 1, 0.33, fz + 0.002)

  // Frame between cab and body, the fuel tank and the exhaust stack behind the cab.
  for (const sd of SIDES) k.add('black', box(0.06, 0.07, 1.6), [sd * 0.24, 0.27, 0])
  k.add('dark', new CylinderGeometry(0.06, 0.06, 0.22, 14), [-0.33, 0.3, 0.3], [Math.PI / 2, 0, 0])
  k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.7, 10), [0.36, 0.66, 0.44])
  k.add('black', new CylinderGeometry(0.022, 0.022, 0.03, 10), [0.36, 1.02, 0.44])

  // Body: ribbed sides, a rounded top, a yellow band, a ladder on the left.
  const b0 = -0.66
  const b1 = 0.43
  shell(k, 'paint', { z0: b0, z1: b1, w: W, yb: 0.3, yt: 1.08, r: 0.08, wheels: [-wz], rw: r })
  for (const sd of SIDES) {
    for (let z = b0 + 0.1; z < b1 - 0.05; z += 0.14) k.add('paint', rbox(0.02, 0.6, 0.025, 0.006), [sd * (W + 0.008), 0.72, z])
    band(k, 'stripe', sd, W, b0 + 0.01, b1 - 0.01, 0.45, 0.5, 0.012)
    for (let z = b0 + 0.06; z < b1; z += 0.3) lamp(k, 'amber', 1, sd * (W + 0.012), 0.42, z, 0.02, 0.016)
  }
  for (const y of [0.5, 0.62, 0.74, 0.86, 0.98]) k.add('chrome', box(0.02, 0.012, 0.1), [-W - 0.04, y, b1 - 0.1])
  for (const z of [b1 - 0.05, b1 - 0.15]) k.add('chrome', box(0.012, 0.62, 0.012), [-W - 0.04, 0.76, z])

  // Loader at the back: the tailgate, sloping in at the top, the hopper mouth and chevrons.
  k.add('paint', rbox(W * 2 + 0.02, 0.8, b0 - tz + 0.04, 0.07), [0, 0.7, (tz + b0) / 2 + 0.01])
  // The seam where the tailgate hinges off the body, and its hinge pins.
  for (const sd of SIDES) {
    seam(k, sd, W + 0.01, b0 - 0.01, 0.32, b0 - 0.01, 1.08)
    k.add('chrome', rbox(0.03, 0.05, 0.05, 0.01), [sd * (W + 0.02), 1.04, b0 - 0.01])
  }
  endBand(k, 'black', -1, tz - 0.01, -0.33, 0.33, 0.36, 0.6, 0.006)
  k.add('dark', box(0.64, 0.02, 0.1), [0, 0.37, tz + 0.03])
  for (let i = 0; i < 6; i++) {
    const x = -0.33 + i * 0.13
    k.add(i % 2 === 0 ? 'stripe' : 'black', box(0.07, 0.24, 0.004), [x + 0.03, 0.74, tz - 0.012], [0, 0, 0.6])
  }
  k.add('paint', box(0.74, 0.04, 0.006), [0, 0.88, tz - 0.012])
  k.add('paint', box(0.74, 0.04, 0.006), [0, 0.63, tz - 0.012])
  for (const sd of SIDES) {
    // The bin lifter's arms, the crew's step and grab rail, tail lamps.
    k.add('chrome', rbox(0.03, 0.26, 0.03, 0.008), [sd * 0.2, 0.42, tz - 0.04])
    k.add('chrome', rbox(0.1, 0.03, 0.04, 0.008), [sd * 0.2, 0.3, tz - 0.06])
    k.add('black', rbox(0.18, 0.025, 0.12, 0.006), [sd * 0.33, 0.22, tz - 0.06])
    grab(k, [sd * 0.43, 0.6, tz + 0.02], 0.32)
    lamp(k, 'tail', -1, sd * 0.37, 0.76, tz - 0.01, 0.05, 0.12)
    lamp(k, 'amber', -1, sd * 0.37, 0.66, tz - 0.01, 0.05, 0.04)
    beacon(k, sd * 0.34, 1.08, b0 + 0.04, 'amber', 0.022)
  }
  plate(k, -1, 0.3, tz - 0.012)
}
