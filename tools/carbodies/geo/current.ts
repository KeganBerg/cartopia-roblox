import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, faceX, house, nose, plate, rbox, ring, slot, stripes, wells } from './kit'

// Sparkline Current: a smooth electric saloon. No grille: a short rounded nose with one thin
// light line across it, the whole top one long arc of dark glass from the hood to the tail, flush
// sides with a lit charge port, and a light bar right across the back. Our own drawing.
export const SHAPE = { body: 0.22, cabinZ: -0.08, cabinLen: 0.86, cabinH: 0.2, taper: 0.4, fastback: 0.6, hood: 0, drop: 0.035, nose: 0.08, lightbar: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.26 * 0.33
  const fz = 0.63
  const tz = -0.63
  const S = body(k, [
    ring(fz, 0.28, 0.11, 0.18, 0.21, { rt: 0.04, rb: 0.04, soft: true }),
    ring(0.58, 0.335, 0.09, 0.25, 0.27, { rt: 0.04, soft: true }),
    ring(0.4, 0.355, 0.085, 0.3, 0.31, { rt: 0.035, soft: true }),
    ring(0.0, 0.355, 0.085, 0.31, 0.32, { rt: 0.03, pin: 0.01, soft: true }),
    ring(-0.4, 0.358, 0.085, 0.315, 0.325, { rt: 0.03, soft: true }),
    ring(-0.58, 0.34, 0.095, 0.315, 0.33, { rt: 0.03, soft: true }),
    ring(tz, 0.32, 0.11, 0.31, 0.325, { rt: 0.02, rb: 0.04, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.3)
  // One long arc of glass: no painted roof, only a thin black frame round it.
  house(k, h, { zf: 0.32, rf: 0.08, rr: -0.28, zb: -0.6, base: 0.32, tb: 0.325, wb: 0.31, wr: 0.27, top: 0.53, sag: 0.025, roofPart: 'black' })
  cabin(k, h, { seatY: 0.14, seatZ: -0.06, dashZ: 0.18, dashY: 0.3 })
  // Light line across the nose, a lower intake, a charge port.
  slot(k, 'lamp', 0, 0.2, nose(S, 0, 0.2, 0.512, 0.026), 0.5, 0.014, 1)
  k.add('black', rbox(0.36, 0.04, 0.01, 0.018), [0, 0.13, nose(S, 0, 0.13, 0.36, 0.04) - 0.001])
  if (!fit.kit) plate(k, 0.13, nose(S, 0, 0.13, 0.36, 0.04) + 0.004, 1)
  k.add('display', box(0.006, 0.025, 0.04), [faceX(S, -0.52, -0.48, 0.2575, 0.2825) + 0.0035, 0.27, -0.5])
  slot(k, 'tail', 0, 0.29, tz - 0.002, 0.58, 0.022, -1)
  plate(k, 0.21, tz - 0.004, -1)
  if (!fit.kit) k.add('black', rbox(0.56, 0.04, 0.03, 0.012), [0, 0.12, tz - 0.004])
  for (const sd of SIDES) k.add('black', box(0.004, 0.012, 0.06), [sd * (faceX(S, -0.01, 0.05, 0.244, 0.256) + 0.0025), 0.25, 0.02])
  // Creases down the hood.
  if (!fit.hood) for (const sd of SIDES) S.top('dark', box(0.004, 0.24, 0.003), sd * 0.13, 0.45, 0.005)
  dress(k, h, S, { doors: [0.2, -0.2, 0.11, 0.3], badge: [0.22, 0.63, 0.31, -0.63], antenna: [0, 0.5, -0.4] })
  brakes(k, h, well, wz, r)
}
