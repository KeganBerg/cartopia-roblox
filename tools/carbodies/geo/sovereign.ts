import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, house, nose, pipe, plate, rbox, ring, roundLamp, slot, stripes, tip, wells } from './kit'

// Moreau Sovereign 16: a heavy, tall grand hypercar. A horseshoe grille in chrome in the middle
// of the nose, two pairs of small round lamps either side, a big chrome C sweeping round each
// side window down to the sills, a roof scoop, a short high roof, a light bar across the back and
// a fat centre exhaust in a deep diffuser. Our own drawing.
export const SHAPE = { body: 0.21, lift: 0.075, cabinZ: -0.02, cabinLen: 0.46, cabinH: 0.17, taper: 0.52, fastback: 0.4, hood: 0, drop: 0.045, nose: 0.06, quad: true, lightbar: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.28 * 0.33
  const fz = 0.64
  const tz = -0.64
  const S = body(k, [
    ring(fz, 0.3, 0.09, 0.17, 0.19, { rt: 0.03, rb: 0.03, soft: true }),
    ring(0.58, 0.36, 0.08, 0.24, 0.26, { rt: 0.04, soft: true, crown: -0.02 }),
    ring(0.42, 0.38, 0.075, 0.31, 0.325, { rt: 0.04, soft: true, crown: -0.06 }),
    ring(0.15, 0.37, 0.075, 0.3, 0.315, { rt: 0.04, soft: true, crown: -0.03 }),
    ring(-0.2, 0.375, 0.075, 0.3, 0.315, { rt: 0.04, soft: true }),
    ring(-0.45, 0.385, 0.075, 0.31, 0.325, { rt: 0.035, soft: true }),
    ring(-0.6, 0.37, 0.085, 0.31, 0.325, { rt: 0.02 }),
    ring(tz, 0.355, 0.1, 0.305, 0.322, { rt: 0.01, rb: 0.03 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.6, 0.2)
  house(k, h, { zf: 0.18, rf: 0.02, rr: -0.17, zb: -0.4, base: 0.3, tb: 0.315, wb: 0.29, wr: 0.245, top: 0.51, sag: 0.012, roofTo: -0.25 })
  cabin(k, h, { seatY: 0.11, seatZ: -0.04, dashZ: 0.14, dashY: 0.27 })
  // The chrome C round each side window, a roof scoop.
  for (const sd of SIDES) {
    const pts: [number, number][] = [[0.12, 0.3], [0.0, 0.44], [-0.14, 0.45], [-0.24, 0.36], [-0.26, 0.2], [-0.2, 0.1], [0.05, 0.09]]
    for (let i = 0; i + 1 < pts.length; i++) {
      const [z0, y0] = pts[i], [z1, y1] = pts[i + 1]
      const x0 = y0 > 0.3 ? 0.25 : S.side(z0) + 0.004, x1 = y1 > 0.3 ? 0.25 : S.side(z1) + 0.004
      h.bar(k, 'chrome', [sd * x0, y0, z0], [sd * x1, y1, z1], 0.014)
    }
  }
  if (!fit.spoiler) k.add('black', rbox(0.12, 0.035, 0.12, 0.012), [0, 0.525, -0.08])
  // Horseshoe grille, two pairs of small round lamps a side.
  const hs: [number, number][] = [[-0.07, 0.09], [-0.085, 0.15], [-0.06, 0.2], [0, 0.215], [0.06, 0.2], [0.085, 0.15], [0.07, 0.09]]
  k.add('black', rbox(0.16, 0.12, 0.008, 0.03), [0, 0.155, fz + 0.002])
  for (let i = 0; i + 1 < hs.length; i++) h.bar(k, 'chrome', [hs[i][0], hs[i][1], fz + 0.008], [hs[i + 1][0], hs[i + 1][1], fz + 0.008], 0.014)
  for (const sd of SIDES) {
    k.add('black', rbox(0.12, 0.05, 0.01, 0.02), [sd * 0.21, 0.17, nose(S, sd * 0.21, 0.17, 0.12, 0.05) - 0.001])
    for (const x of [0.18, 0.24]) roundLamp(k, sd * x, 0.17, fz + 0.002, 0.018, 1, 'lamp', 'black')
  }
  if (!fit.kit) k.add('black', box(0.64, 0.01, 0.06), [0, 0.085, fz - 0.01])
  if (!fit.kit) plate(k, 0.11, Math.max(nose(S, 0, 0.11, 0.12, 0.045), fz + 0.0065), 1)
  slot(k, 'tail', 0, 0.27, tz, 0.62, 0.025, -1)
  if (!fit.kit && !fit.exhaust) k.add('black', rbox(0.6, 0.09, 0.04, 0.012), [0, 0.15, tz + 0.01])
  plate(k, 0.21, tz - 0.004, -1)
  if (!fit.exhaust) pipe(k, 0, 0.15, tip(fit, tz - 0.02), 0.035)
  dress(k, h, S, { cowl: [0.2, 0.3, 0.44], doors: [0.16, -0.18, 0.1, 0.29], badge: [0.22, fz, 0.31, tz] })
  brakes(k, h, well, wz, r)
}
