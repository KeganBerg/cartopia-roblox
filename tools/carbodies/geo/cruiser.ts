import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, house, pipe, plate, rbox, ring, roundLamp, sideStrip, spare, stripes, tip, wells } from './kit'

// Sunset Cruiser '57: a fifties two-tone hardtop. Long and low, hooded round lamps at the top
// corners of a wide chrome grille with bullet bumper guards, a chrome spear sweeping down the
// side, a wraparound windshield under a white roof, big tail fins with rocket lamps, and a
// spare wheel standing on the back bumper. Our own drawing.
export const SHAPE = { body: 0.24, cabinZ: -0.1, cabinLen: 0.54, cabinH: 0.2, taper: 0.7, fastback: 0.4, hood: 0, drop: 0.02, nose: 0.04, fins: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.48 * 0.33
  const fz = 0.74
  const tz = -0.74
  const S = body(k, [
    ring(fz, 0.34, 0.13, 0.31, 0.33, { rt: 0.03, rb: 0.03 }),
    ring(0.7, 0.355, 0.11, 0.33, 0.345, { rt: 0.025 }),
    ring(0.3, 0.36, 0.105, 0.33, 0.345, { rt: 0.025, pin: 0.008 }),
    ring(-0.2, 0.36, 0.105, 0.335, 0.35, { rt: 0.025, pin: 0.008 }),
    ring(-0.55, 0.36, 0.105, 0.36, 0.37, { rt: 0.015, crown: -0.02 }),
    ring(-0.7, 0.355, 0.11, 0.4, 0.41, { rt: 0.012, crown: -0.06 }),
    ring(tz, 0.345, 0.12, 0.41, 0.42, { rt: 0.01, rb: 0.03, crown: -0.07 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.72, 0.24)
  house(k, h, { zf: 0.2, rf: 0.07, rr: -0.25, zb: -0.4, base: 0.345, tb: 0.35, wb: 0.32, wr: 0.29, top: 0.55, sag: 0.004, roofPart: 'cream' })
  cabin(k, h, { seatY: 0.16, seatZ: -0.08, dashZ: 0.12, dashY: 0.33 })
  // A chrome spear sweeping down each side, filled in cream behind it.
  for (const sd of SIDES) {
    h.bar(k, 'chrome', [sd * 0.362, 0.3, 0.55], [sd * 0.362, 0.25, -0.1], 0.012)
    h.bar(k, 'chrome', [sd * 0.362, 0.25, -0.1], [sd * 0.362, 0.25, -0.66], 0.012)
  }
  // The cream spear on the rear flank, up over the wheel arch.
  sideStrip(k, S, 'cream', 0.355, 0.04, -0.17, -0.67, wz, r, 0.004)
  if (!fit.hood) for (const sd of SIDES) S.top('dark', box(0.004, 0.4, 0.003), sd * 0.1, 0.48, 0.005)
  // Nose: hooded round lamps at the corners, a wide chrome grille, bullet guards on the bumper.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.1, 0.03, 0.05, 0.015), [sd * 0.27, 0.33, fz + 0.01])
    roundLamp(k, sd * 0.27, 0.285, fz + 0.004, 0.038, 1)
  }
  k.add('chrome', rbox(0.42, 0.1, 0.012, 0.02), [0, 0.23, fz + 0.002])
  grille(k, 0, 0.23, fz + 0.008, 0.38, 0.08, 4, true, 'chrome')
  if (!fit.kit) for (const z of [fz + 0.02, tz - 0.02]) {
    k.add('chrome', rbox(0.74, 0.04, 0.045, 0.018), [0, 0.145, z])
    for (const sd of SIDES) k.add('chrome', rbox(0.04, 0.04, 0.06, 0.02), [sd * 0.16, 0.17, z + Math.sign(z) * 0.03])
  }
  if (!fit.kit) plate(k, 0.18, fz + 0.045, 1)
  // Fins with rocket lamps, the spare on the back.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.035, 0.07, 0.3, 0.015), [sd * 0.33, 0.43, -0.6])
    k.add('tail', rbox(0.03, 0.06, 0.02, 0.012), [sd * 0.33, 0.42, tz - 0.004])
    k.add('chrome', box(0.04, 0.008, 0.006), [sd * 0.33, 0.385, tz - 0.004])
  }
  spare(k, 0.27, tz - 0.01, 0.1)
  plate(k, 0.17, fit.kit ? tz - 0.012 : tz - 0.04, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.26, 0.12, tip(fit, tz - 0.03), 0.015)
  dress(k, h, S, { cowl: [0.2, 0.345, 0.56], doors: [0.16, -0.24, 0.12, 0.33], badge: [0.33, fz - 0.01, 0.4, tz + 0.01], antenna: [0.34, 0.35, 0.4] })
  brakes(k, h, well, wz, r)
}
