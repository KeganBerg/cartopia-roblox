import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, headlamp, house, pipe, plate, rbox, ring, sideStrip, stripes, taillamp, tip, wells } from './kit'

// Kazumi Commuter: a plain, honest three-box family saloon. A short sloping hood with wide
// rectangular lamps and a thin grille, an upright six-window glass house, a proper boot behind
// it, plastic bumpers and wide tail lamps. Our own drawing.
export const SHAPE = { body: 0.24, cabinZ: -0.07, cabinLen: 0.66, cabinH: 0.22, taper: 0.62, fastback: 0.45, hood: 0, drop: 0.04, nose: 0.05 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.22 * 0.33
  const fz = 0.61
  const tz = -0.61
  const S = body(k, [
    ring(fz, 0.3, 0.12, 0.25, 0.27, { rt: 0.025, rb: 0.03 }),
    ring(0.56, 0.325, 0.1, 0.285, 0.305, { rt: 0.025 }),
    ring(0.32, 0.33, 0.1, 0.305, 0.322, { rt: 0.025, pin: 0.01 }),
    ring(0.0, 0.33, 0.1, 0.315, 0.335, { rt: 0.025, pin: 0.012 }),
    ring(-0.35, 0.33, 0.1, 0.322, 0.345, { rt: 0.025, pin: 0.01 }),
    ring(-0.56, 0.322, 0.105, 0.325, 0.348, { rt: 0.02 }),
    ring(tz, 0.31, 0.12, 0.322, 0.345, { rt: 0.015, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.58, 0.25)
  const glass = house(k, h, { zf: 0.25, rf: 0.07, rr: -0.25, zb: -0.4, base: 0.335, tb: 0.345, wb: 0.3, wr: 0.26, top: 0.56, sag: 0.008 })
  for (const sd of SIDES) {
    const p = glass.near(-0.02).pts
    h.bar(k, 'black', [sd * (p[1][0] + 0.004), p[1][1], -0.02], [sd * (p[2][0] + 0.004), p[2][1], -0.02], 0.02)
  }
  if (!fit.kit) sideStrip(k, S, 'chrome', 0.2, 0.012, 0.45, -0.49, wz, r)
  cabin(k, h, { seatY: 0.16, seatZ: -0.06, dashZ: 0.17, dashY: 0.32 })
  for (const sd of SIDES) headlamp(k, sd * 0.2, 0.232, fz + 0.002, 0.15, 0.055, { amber: !fit.kit })
  grille(k, 0, 0.232, fz, 0.19, 0.045, 3, false, 'dark')
  dress(k, h, S, { cowl: [0.25, 0.335, 0.5], doors: [0.2, -0.03, 0.11, 0.315], rep: [0.225, 0.27], badge: [0.232, fz + 0.004, 0.33, tz], antenna: [0.3, 0.345, -0.5], brake: [0.535, -0.27], gas: [-0.42, 0.27] })
  // Sunroof, a chrome strip down each side, two creases down the hood.
  k.add('black', rbox(0.26, 0.004, 0.2, 0.01), [0, 0.5765, -0.09])
  for (const sd of SIDES) S.top('dark', box(0.005, 0.3, 0.003), sd * 0.11, 0.42, 0.005)
  if (!fit.kit) plate(k, 0.155, fz + 0.02, 1)
  for (const sd of SIDES) taillamp(k, sd * 0.215, 0.29, tz, 0.15, 0.06)
  plate(k, 0.29, tz - 0.002, -1)
  if (!fit.kit) for (const z of [fz + 0.012, tz - 0.012]) k.add('dark', rbox(0.62, 0.06, 0.04, 0.018), [0, 0.15, z])
  if (!fit.exhaust) pipe(k, -0.2, 0.11, tip(fit, tz - 0.03), 0.016)
  brakes(k, h, well, wz, r)
}
