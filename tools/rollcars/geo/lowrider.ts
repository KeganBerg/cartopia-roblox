import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, glassRing, greenhouse, rbox } from '../exoticCars'
import { Loft, SIDES, body, brakes, cabin, pipe, roundLamp, rr, slot, wells, stripes } from './kit'

// Lakeside Lowrider: a long, low hardtop cruiser slammed to the ground. A long flat hood and
// deck, a short glass house set back, chrome bumpers and a chrome spear the whole length,
// a tall chrome grille between quad lamps, and skirts over the rear wheels.
export const LOWRIDER = { len: 1.5, wid: 0.72, wheel: 0.12 }

export function lowriderGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = LOWRIDER.wheel
  const wz = LOWRIDER.len * 0.33
  const fz = 0.75
  const tz = -0.75
  const S = body(k, [
    rr(fz, 0.33, 0.06, 0.19, 0.02, 0.03),
    rr(0.72, 0.35, 0.05, 0.215, 0.02, 0.03),
    rr(0.4, 0.36, 0.05, 0.225, 0.02, 0.035),
    rr(0.0, 0.36, 0.05, 0.23, 0.02, 0.035),
    rr(-0.45, 0.36, 0.05, 0.23, 0.02, 0.035),
    rr(-0.72, 0.35, 0.05, 0.225, 0.02, 0.03),
    rr(tz, 0.33, 0.06, 0.205, 0.02, 0.03),
  ])
  // Front wells only: the back wheels hide behind fender skirts.
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.72, 0.17)
  stripes(k, S, -0.45, -0.72, 0.05, 0.045, 4)
  for (const sd of SIDES) {
    k.add('paint', rbox(0.012, 0.11, 0.3, 0.004), [sd * 0.37, 0.11, -wz])
    k.add('chrome', box(0.014, 0.008, 0.3), [sd * 0.378, 0.06, -wz])
  }
  // Hardtop: a raked windscreen, a long flat roof and a wide back window.
  const glass = new Loft([
    glassRing(0.16, 0.31, 0.225, 0.3, 0.235, true),
    glassRing(0.06, 0.31, 0.225, 0.275, 0.37, true),
    glassRing(-0.3, 0.31, 0.225, 0.275, 0.375, true),
    glassRing(-0.44, 0.31, 0.225, 0.29, 0.24, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.06, -0.31], pillar: [0.16, 0.06], belt: [0.16, -0.44], mirror: [0.13, 0.26, 0.25] })
  cabin(k, h, { seatY: 0.08, seatZ: -0.12, dashZ: 0.1, dashY: 0.22 })
  for (const sd of SIDES) {
    // The chrome spear down each side and a chrome sill.
    k.add('chrome', rbox(0.012, 0.014, 1.34, 0.005), [sd * 0.367, 0.17, -0.02])
    if (!fit.kit) k.add('chrome', box(0.01, 0.01, 0.8), [sd * 0.364, 0.065, 0.02])
    k.add('dark', box(0.004, 0.14, 0.004), [sd * 0.362, 0.14, -0.06])
    k.add('chrome', rbox(0.006, 0.012, 0.04, 0.003), [sd * 0.364, 0.2, -0.1])
  }
  // Nose: a tall chrome grille of upright bars, quad round lamps, a heavy chrome bumper.
  k.add('black', box(0.3, 0.1, 0.006), [0, 0.135, fz + 0.002])
  for (let i = -6; i <= 6; i++) k.add('chrome', box(0.008, 0.1, 0.008), [i * 0.022, 0.135, fz + 0.008])
  k.add('chrome', rbox(0.32, 0.012, 0.012, 0.005), [0, 0.193, fz + 0.008])
  for (const sd of SIDES) for (const x of [0.2, 0.28]) roundLamp(k, sd * x, 0.15, fz + 0.003, 0.03, 1)
  if (!fit.kit) k.add('chrome', rbox(0.74, 0.045, 0.05, 0.02), [0, 0.07, fz + 0.015])
  k.add('chrome', rbox(0.025, 0.03, 0.06, 0.008), [0, 0.236, 0.68])
  // Tail: long red lamps, a chrome bumper, a plate and twin pipes.
  for (const sd of SIDES) slot(k, 'tail', sd * 0.2, 0.17, tz, 0.2, 0.035, -1)
  k.add('chrome', box(0.6, 0.008, 0.008), [0, 0.195, tz - 0.004])
  if (!fit.kit) k.add('chrome', rbox(0.74, 0.045, 0.05, 0.02), [0, 0.07, tz - 0.015])
  k.add('black', box(0.12, 0.05, 0.006), [0, 0.13, tz - 0.003])
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.25, 0.05, tz - 0.02, 0.016)
  brakes(k, h, well, wz, r)
}
