import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, chevron, dress, house, nose, pipe, plate, rbox, ring, roundLamp, slot, stripes, tip, wells } from './kit'

// Night Bandit: a late-seventies T-top muscle coupe. A drooping beak nose with no grille, the
// quad round lamps sunk in two black pockets, a shaker scoop standing up through the hood, a
// fastback with two dark glass roof panels and a bar between, flares over every wheel, and a
// ducktail spoiler wrapping round the raised tail. Our own drawing.
// A skid plate narrow enough to pass between the fog lamps; a kit lip a touch further out.
export const FRAME = { nose: 0.27, front: 0.668 }
export const SHAPE = { body: 0.265, cabinZ: -0.19, cabinLen: 0.62, cabinH: 0.17, taper: 0.29, fastback: 0.6, hood: 0.07, drop: 0.045, nose: 0.085 }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.32 * 0.33
  const fz = 0.66
  const tz = -0.66
  const S = body(k, [
    ring(fz, 0.29, 0.14, 0.235, 0.255, { rt: 0.03, rb: 0.03, crown: 0.01 }),
    ring(0.62, 0.33, 0.12, 0.29, 0.31, { rt: 0.03, crown: 0.008 }),
    ring(0.5, 0.35, 0.1, 0.32, 0.335, { rt: 0.025 }),
    ring(0.3, 0.355, 0.1, 0.335, 0.348, { rt: 0.025, pin: 0.008 }),
    ring(0.05, 0.348, 0.1, 0.34, 0.352, { rt: 0.025, pin: 0.01 }),
    ring(-0.25, 0.358, 0.1, 0.345, 0.356, { rt: 0.025 }),
    ring(-0.5, 0.358, 0.104, 0.35, 0.362, { rt: 0.022 }),
    ring(-0.62, 0.346, 0.115, 0.36, 0.378, { rt: 0.012 }),
    ring(tz, 0.336, 0.13, 0.362, 0.382, { rt: 0.008, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r, r * 1.16, [wz, -wz], 0.022)
  if (!fit.hood) stripes(k, S, 0.6, 0.13)

  const glass = house(k, h, { zf: 0.12, rf: -0.04, rr: -0.2, zb: -0.52, base: 0.352, tb: 0.362, wb: 0.3, wr: 0.255, top: 0.525, sag: 0.006, roofTo: -0.32 })
  void glass
  cabin(k, h, { seatY: 0.16, seatZ: -0.18, dashZ: 0.06, dashY: 0.33 })
  // T-tops: two dark glass panels in the roof either side of a painted bar.
  for (const sd of SIDES) k.add('black', rbox(0.11, 0.006, 0.16, 0.003), [sd * 0.075, 0.535, -0.12])

  // Shaker scoop through the hood.
  if (!fit.hood) {
    k.add('black', rbox(0.15, 0.05, 0.13, 0.015), [0, 0.36, 0.3])
    k.add('dark', box(0.13, 0.03, 0.004), [0, 0.365, 0.367])
  }
  if (!fit.hood) chevron(S, 0.52)
  // Flares round every wheel and black sills between them.
  for (const sd of SIDES) for (const z of [wz, -wz]) k.add('paint', rbox(0.03, 0.05, 0.42, 0.02), [sd * 0.352, 0.29, z])
  if (!fit.kit) for (const sd of SIDES) k.add('black', box(0.012, 0.04, 0.42), [sd * 0.352, 0.13, 0])

  // Beak: no grille, two black pockets with two round lamps each, slots in the air dam below.
  for (const sd of SIDES) {
    k.add('black', box(0.16, 0.07, 0.01), [sd * 0.17, 0.195, fz + 0.002])
    for (const x of [0.12, 0.215]) roundLamp(k, sd * x, 0.195, fz + 0.009, 0.027, 1)
  }
  k.add('black', box(0.38, 0.03, 0.006), [0, 0.15, fz + 0.002])
  plate(k, 0.25, nose(S, 0, 0.25, 0.12, 0.045), 1)

  // Ducktail wrapping round the tail, a black lamp panel across with red at each end.
  if (!fit.spoiler) {
    k.add('paint', rbox(0.66, 0.03, 0.07, 0.012), [0, 0.392, -0.625], [-0.18, 0, 0])
    for (const sd of SIDES) k.add('paint', rbox(0.03, 0.03, 0.2, 0.012), [sd * 0.33, 0.39, -0.54], [-0.1, 0, 0])
  }
  k.add('black', box(0.6, 0.08, 0.004), [0, 0.3, tz - 0.001])
  for (const sd of SIDES) slot(k, 'tail', sd * 0.2, 0.3, tz - 0.002, 0.18, 0.06, -1, false)
  plate(k, 0.3, tz - 0.004, -1)
  if (!fit.kit) k.add('black', rbox(0.64, 0.04, 0.03, 0.012), [0, 0.16, tz - 0.004])
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.25, 0.12, tip(fit, tz - 0.02), 0.018)
  for (let i = 0; i < 5; i++) k.add('black', box(0.38, 0.006, 0.014), [0, 0.47 - i * 0.02, -0.28 - i * 0.045], [-0.4, 0, 0])
  dress(k, h, S, { cowl: [0.12, 0.352, 0.5], doors: [0.08, -0.18, 0.15, 0.33], rep: [0.22, 0.28], badge: [0.25, 0.64, 0.355, -0.66] })
  brakes(k, h, well, wz, r)
}
