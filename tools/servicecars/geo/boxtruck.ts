import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { body, cabin, rr } from '../rollCars/kit'
import { SIDES, band, box, bumper, endBand, grab, grille, handle, lamp, plate, rbox, seam, shell, sideWindow, truckMirror, wipers } from './svckit'

// Velora Freight box truck: the delivery truck that runs goods from the freight yard to the
// city's shops. A bonneted cab with a raked windscreen, then a tall white box with an orange band
// and an arrow mark down each side, rub rails, amber side markers, and at the back a roll-up door
// with its slats, handle and a pull strap, tail lamps and a step bumper.
// Our own drawing; the name is invented.

export const BOXTRUCK = { len: 1.7, wid: 0.8, wheel: 0.17 }

export function boxtruckGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = BOXTRUCK.wheel
  const wz = BOXTRUCK.len * 0.33
  const W = 0.4
  const C = 0.36
  const fz = 0.85
  const tz = -0.85
  const bz = 0.26

  // Cab and bonnet, then the cab's glass half.
  shell(k, 'paint', { z0: bz + 0.02, z1: fz, w: C, yb: 0.2, yt: 0.5, r: 0.03, wheels: [wz], rw: r })
  body(k, [rr(bz + 0.02, C, 0.49, 0.95, 0.01, 0.03), rr(0.5, C, 0.49, 0.95, 0.01, 0.03), rr(0.66, C, 0.49, 0.6, 0.01, 0.03)])
  const rake = Math.atan2(0.66 - 0.5, 0.95 - 0.6)
  k.add('black', rbox(C * 2 - 0.05, 0.33, 0.012, 0.01), [0, 0.775, 0.582], [-rake, 0, 0])
  k.add('glass', box(C * 2 - 0.08, 0.3, 0.006), [0, 0.775, 0.588], [-rake, 0, 0])
  wipers(k, 0.58, 0.775, C * 2 - 0.08, 0.3, rake)
  k.add('stripe', rbox(C * 2 - 0.02, 0.03, 0.06, 0.01), [0, 0.97, 0.42])
  for (const sd of SIDES) {
    sideWindow(k, sd, C, 0.39, 0.74, 0.2, 0.2)
    seam(k, sd, C, 0.52, 0.22, 0.52, 0.62)
    seam(k, sd, C, 0.28, 0.22, 0.28, 0.9)
    handle(k, sd, C, 0.32, 0.58)
    truckMirror(k, sd, C, 0.72, 0.56)
    k.add('black', rbox(0.06, 0.018, 0.14, 0.005), [sd * (C + 0.01), 0.18, 0.4])
  }
  cabin(k, h, { seatY: 0.5, seatZ: 0.36, dashZ: 0.56, dashY: 0.6, x: 0.15 })
  grille(k, 0.36, fz, 0.32, 0.12, 5)
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.27, 0.38, fz, 0.08, 0.07)
    lamp(k, 'amber', 1, sd * 0.27, 0.3, fz, 0.08, 0.025)
  }
  bumper(k, 1, fz, 0.22, C * 2 + 0.06, 'chrome', 0.07)
  plate(k, 1, 0.22, fz + 0.055)

  // The box, standing on the frame over the back wheels.
  shell(k, 'paint', { z0: tz, z1: bz, w: W, yb: 0.28, yt: 1.14, r: 0.02, wheels: [-wz], rw: r })
  k.add('chrome', rbox(W * 2 + 0.01, 0.02, bz - tz + 0.01, 0.006), [0, 1.14, (tz + bz) / 2])
  for (const sd of SIDES) {
    band(k, 'stripe', sd, W, tz + 0.01, bz - 0.01, 0.52, 0.62)
    // The arrow pointing forward, laid on the side above the band.
    k.add('stripe', box(0.004, 0.08, 0.24), [sd * (W + 0.004), 0.86, -0.36])
    for (const t of [-1, 1]) k.add('stripe', box(0.004, 0.05, 0.16), [sd * (W + 0.005), 0.86 + t * 0.045, -0.22], [t * 0.75, 0, 0])
    // Rub rails and markers.
    for (const y of [0.36, 0.44]) k.add('dark', rbox(0.014, 0.014, bz - tz - 0.04, 0.004), [sd * (W + 0.006), y, (tz + bz) / 2])
    for (const z of [tz + 0.04, -0.2, bz - 0.04]) lamp(k, 'amber', 1, sd * (W + 0.006), 1.1, z, 0.02, 0.016)
  }
  // Roll-up door: slats, a handle, a strap.
  k.add('dark', rbox(0.7, 0.74, 0.012, 0.006), [0, 0.7, tz - 0.003])
  k.add('cream', box(0.66, 0.7, 0.006), [0, 0.7, tz - 0.009])
  for (let i = 1; i < 10; i++) k.add('dark', box(0.66, 0.006, 0.004), [0, 0.35 + i * 0.07, tz - 0.013])
  k.add('chrome', rbox(0.12, 0.025, 0.02, 0.006), [0, 0.4, tz - 0.02])
  k.add('black', box(0.03, 0.14, 0.004), [0.12, 0.34, tz - 0.014])
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.37, 0.4, tz, 0.04, 0.1)
    lamp(k, 'amber', -1, sd * 0.37, 0.3, tz, 0.04, 0.04)
    lamp(k, 'amber', -1, sd * 0.37, 1.1, tz, 0.03, 0.02)
    grab(k, [sd * 0.39, 0.65, tz - 0.015], 0.3)
  }
  endBand(k, 'stripe', -1, tz, -0.4, 0.4, 0.2, 0.25)
  bumper(k, -1, tz, 0.22, W * 2, 'black', 0.05, 0.1)
  k.add('dark', rbox(0.6, 0.012, 0.12, 0.004), [0, 0.252, tz - 0.05])
  plate(k, -1, 0.3, tz - 0.004)
  for (const sd of SIDES) k.add('black', box(0.05, 0.05, 1.5), [sd * 0.2, 0.24, 0])
  k.add('dark', new CylinderGeometry(0.055, 0.055, 0.2, 14), [0.28, 0.24, 0.0], [Math.PI / 2, 0, 0])
}
