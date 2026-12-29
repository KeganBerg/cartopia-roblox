import type { Kit } from '../CarModel'
import type { ExoticHelpers } from '../exoticCars'
import { body, cabin, rr } from '../rollCars/kit'
import { SIDES, band, box, bumper, grille, handle, lamp, plate, rbox, seam, shell, sideWindow, truckMirror, wipers } from './svckit'

// The bonneted cab the work trucks share (food, tow, water, prison): its nose at z = fz, its back at
// bz, C half as wide. Front wheels at wz.
export function truckCab(k: Kit, h: ExoticHelpers, o: { bz: number; fz: number; wz: number; r: number; C: number; visor?: boolean; stripe?: boolean }) {
  const { bz, fz, wz, r, C } = o
  shell(k, 'paint', { z0: bz - 0.02, z1: fz, w: C, yb: 0.19, yt: 0.49, r: 0.045, wheels: [wz], rw: r })
  body(k, [rr(bz - 0.02, C, 0.48, 0.92, 0.01, 0.04), rr(fz - 0.38, C, 0.48, 0.92, 0.01, 0.04), rr(fz - 0.22, C, 0.48, 0.56, 0.01, 0.04)])
  const rake = Math.atan2(0.16, 0.36), my = 0.735, mz = fz - 0.287
  k.add('black', rbox(C * 2 - 0.06, 0.33, 0.012, 0.012), [0, my, mz], [-rake, 0, 0])
  k.add('glass', box(C * 2 - 0.09, 0.3, 0.006), [0, my, mz + 0.006], [-rake, 0, 0])
  wipers(k, mz - 0.002, my, C * 2 - 0.09, 0.3, rake)
  if (o.visor !== false) k.add('stripe', rbox(C * 2 + 0.01, 0.026, 0.09, 0.011), [0, 0.925, fz - 0.345])
  for (const sd of SIDES) {
    sideWindow(k, sd, C, fz - 0.47, 0.72, 0.18, 0.19)
    seam(k, sd, C, fz - 0.35, 0.22, fz - 0.35, 0.58)
    seam(k, sd, C, fz - 0.58, 0.22, fz - 0.58, 0.86)
    handle(k, sd, C, fz - 0.54, 0.55)
    truckMirror(k, sd, C, 0.7, fz - 0.3)
    k.add('black', rbox(0.06, 0.018, 0.14, 0.005), [sd * (C + 0.01), 0.175, fz - 0.47])
    if (o.stripe !== false) band(k, 'stripe', sd, C, bz + 0.02, fz - 0.05, 0.4, 0.45)
    for (const y of [0.335, 0.36]) k.add('black', box(0.004, 0.012, 0.1), [sd * (C + 0.003), y, fz - 0.11])
  }
  cabin(k, h, { seatY: 0.48, seatZ: fz - 0.5, dashZ: fz - 0.32, dashY: 0.58, x: 0.15 })
  grille(k, 0.35, fz, 0.32, 0.12, 5)
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.255, 0.365, fz, 0.085, 0.075)
    lamp(k, 'amber', 1, sd * 0.255, 0.285, fz, 0.08, 0.025)
  }
  bumper(k, 1, fz, 0.205, C * 2 + 0.05, 'chrome', 0.07)
  plate(k, 1, 0.205, fz + 0.055)
}
