import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, faceX, house, pipe, plate, rbox, ring, slot, stripes, tip, wells } from './kit'

// Veloce Corrida V12: a seventies-dream wedge. Ruler-straight lines: a sharp flat nose rising in
// one straight line to the base of the windshield and on up over a flat roof, pop-up lamps lying
// flush in the nose, NACA ducts in the doors, slatted louvres over the engine, square-cut arches,
// a big wing over a squared tail with six lamps and one centre exhaust. Our own drawing.
// The nose is too low to hold canards on its corners; hood parts sit down on its sloping hood;
// a roof bar stands its feet in from the edges of the narrow roof.
export const FRAME = { noCanards: 1, hoodTop: 0.207, roofW: 0.62 }
export const SHAPE = { body: 0.14, cabinZ: 0.02, cabinLen: 0.56, cabinH: 0.15, taper: 0.42, fastback: 0.5, hood: 0, drop: 0.02, nose: 0.08, spoiler: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.3 * 0.33
  const fz = 0.65
  const tz = -0.65
  const S = body(k, [
    ring(fz, 0.33, 0.07, 0.085, 0.095, { rt: 0.008, rb: 0.015 }),
    ring(0.5, 0.385, 0.065, 0.2, 0.21, { rt: 0.01, pin: 0.02 }),
    ring(0.4, 0.39, 0.065, 0.3, 0.305, { rt: 0.01, pin: 0.03, crown: -0.04 }),
    ring(0.2, 0.385, 0.065, 0.3, 0.31, { rt: 0.01, pin: 0.04 }),
    ring(-0.2, 0.385, 0.065, 0.3, 0.315, { rt: 0.01, pin: 0.04 }),
    ring(-0.45, 0.39, 0.065, 0.31, 0.32, { rt: 0.01, pin: 0.03 }),
    ring(tz, 0.38, 0.08, 0.31, 0.322, { rt: 0.006, rb: 0.015, pin: 0.03 }),
  ], 'paint', 3)
  const well = wells(k, S, wz, r, r * 1.2)
  if (!fit.hood) stripes(k, S, 0.62, 0.3, 0.05, 0.045, 5)
  house(k, h, { zf: 0.3, rf: 0.06, rr: -0.18, zb: -0.3, base: 0.31, tb: 0.315, wb: 0.29, wr: 0.24, top: 0.46, sag: 0.0 })
  cabin(k, h, { seatY: 0.1, seatZ: 0.0, dashZ: 0.2, dashY: 0.27 })
  // NACA ducts in the doors, engine louvres, a big wing.
  for (const sd of SIDES) k.add('black', box(0.012, 0.03, 0.12), [sd * (faceX(S, -0.16, -0.04, 0.255, 0.285) - 0.003), 0.27, -0.1])
  for (let i = 0; i < 7; i++) k.add('black', box(0.44, 0.008, 0.012), [0, 0.325, -0.32 - i * 0.035])
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('paint', box(0.03, 0.09, 0.06), [sd * 0.25, 0.36, -0.58], [-0.3, 0, 0])
    k.add('paint', rbox(0.74, 0.016, 0.13, 0.006), [0, 0.405, -0.6], [0.06, 0, 0])
  }
  // Pop-up lids flush in the nose, slim lamps along the bumper, a splitter.
  for (const sd of SIDES) {
    S.top('dark', box(0.1, 0.07, 0.003), sd * 0.22, 0.52, 0.005)
    if (!fit.kit) slot(k, 'lamp', sd * 0.2, 0.08, fz + 0.002, 0.13, 0.016, 1)
    if (!fit.kit) slot(k, 'amber', sd * 0.3, 0.08, fz + 0.002, 0.04, 0.016, 1)
  }
  if (!fit.kit) k.add('black', box(0.68, 0.01, 0.07), [0, 0.065, fz - 0.02])
  if (!fit.kit) plate(k, 0.12, 0.59, 1)
  // Six lamps across a black panel, the centre exhaust, a slatted diffuser.
  k.add('black', box(0.68, 0.08, 0.004), [0, 0.25, tz - 0.001])
  for (const sd of SIDES) for (const x of [0.12, 0.2, 0.28]) slot(k, 'tail', sd * x, 0.25, tz - 0.002, 0.06, 0.05, -1, false)
  if (!fit.kit) for (let i = -4; i <= 4; i++) k.add('black', box(0.008, 0.06, 0.07), [i * 0.07, 0.11, tz + 0.02])
  plate(k, 0.17, tz - 0.004, -1)
  if (!fit.exhaust) pipe(k, 0, 0.14, tip(fit, tz - 0.02), 0.026)
  dress(k, h, S, { doors: [0.22, -0.2, 0.09, 0.29], badge: [0.16, 0.6, 0.3, tz] })
  brakes(k, h, well, wz, r)
}
