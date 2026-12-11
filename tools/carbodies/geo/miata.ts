import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, dress, hoop, nose, pipe, plate, rbox, ring, screen, slot, stripes, tip, wells } from './kit'

// Kazumi Zephyr: a small, happy two-seat roadster. Soft round lines, a smiling oval mouth,
// pop-up lamps lying flush in the hood, a low raked windscreen, two seats open to the sky with
// hoops behind them, and a short round tail with a slim lamp band. Our own drawing.
// Its kit lip stands a touch further out.
export const FRAME = { front: 0.543 }
export const SHAPE = { body: 0.2, cabinZ: -0.12, cabinLen: 0.4, cabinH: 0.15, taper: 0.7, hood: 0.01, drop: 0.02, nose: 0.07, open: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.14
  const wz = 1.08 * 0.33
  const fz = 0.54
  const tz = -0.54
  const S = body(k, [
    ring(fz, 0.27, 0.1, 0.18, 0.2, { rt: 0.04, rb: 0.03, soft: true }),
    ring(0.5, 0.31, 0.085, 0.235, 0.25, { rt: 0.04, soft: true }),
    ring(0.36, 0.33, 0.08, 0.27, 0.28, { rt: 0.035, soft: true }),
    ring(0.1, 0.33, 0.08, 0.28, 0.288, { rt: 0.03, soft: true }),
    ring(-0.2, 0.33, 0.08, 0.282, 0.29, { rt: 0.03, soft: true }),
    ring(-0.42, 0.326, 0.085, 0.286, 0.295, { rt: 0.03, soft: true }),
    ring(-0.52, 0.31, 0.1, 0.282, 0.292, { rt: 0.03, soft: true }),
    ring(tz, 0.29, 0.115, 0.276, 0.288, { rt: 0.02, rb: 0.03, soft: true }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.5, 0.15, 0.04, 0.035, 5)
  // The open cockpit: a dark tub sunk in the body, two seats, a dash and hoops.
  k.add('cabin', rbox(0.52, 0.02, 0.38, 0.01), [0, 0.282, -0.13])
  for (const sd of SIDES) h.seat(k, sd * 0.12, 0.14, -0.15, 0.15, 0.16)
  k.add('dash', rbox(0.5, 0.05, 0.06, 0.02), [0, 0.29, 0.06])
  h.steering(k, 0.12, 0.31, -0.0)
  screen(k, h, 0.29, 0.1, 0.56, 0.13, 0.75)
  for (const sd of SIDES) hoop(k, h, 'paint', sd * 0.12, 0.1, 0.29, -0.31, 0.1)
  // Pop-up lamp lids flush in the hood, an oval mouth, a slim tail band.
  for (const sd of SIDES) S.top('dark', box(0.1, 0.06, 0.003), sd * 0.19, 0.4, 0.005)
  k.add('black', rbox(0.2, 0.05, 0.01, 0.022), [0, 0.135, fz])
  for (const sd of SIDES) slot(k, 'amber', sd * 0.19, 0.15, nose(S, sd * 0.19, 0.15, 0.062, 0.032), 0.05, 0.02, 1)
  if (!fit.kit) plate(k, 0.12, Math.max(nose(S, 0, 0.12, 0.12, 0.045), fz + 0.0055), 1)
  for (const sd of SIDES) slot(k, 'tail', sd * 0.17, 0.23, tz, 0.13, 0.03, -1)
  plate(k, 0.18, tz - 0.002, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.18, 0.1, tip(fit, tz - 0.02), 0.014)
  // A little chrome rack on the boot.
  for (let i = 0; i < 4; i++) k.add('chrome', box(0.006, 0.006, 0.13), [-0.09 + i * 0.06, 0.3, -0.45])
  for (const z of [-0.39, -0.51]) k.add('chrome', box(0.2, 0.006, 0.006), [0, 0.3, z])
  if (!fit.hood) for (let i = 0; i < 4; i++) S.top('black', box(0.08, 0.008, 0.003), 0, 0.3 - i * 0.02, 0.005)
  dress(k, h, S, { doors: [0.1, -0.17, 0.1, 0.27], rep: [0.18, 0.22], badge: [0.165, 0.54, 0.26, -0.54] })
  brakes(k, h, well, wz, r)
}
