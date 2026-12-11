import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, grille, house, nose, pipe, plate, rbox, ring, roundLamp, roundel, sideStrip, slot, stripes, tip, wells } from './kit'

// Kazumi Hot Shot RS: a cheeky modern pocket hot hatch. Short and tall on its wheels, a round
// nose with big swept-back lamps either side of a mesh mouth, a black floating roof over a
// wraparound glass house, a roof spoiler over a steep hatch, tall lamps up the back corners and
// two fat pipes in the middle. Our own drawing.
export const SHAPE = { body: 0.265, cabinZ: -0.12, cabinLen: 0.69, cabinH: 0.21, taper: 0.58, fastback: 0.2, hood: 0, drop: 0.03, nose: 0.06, roofwing: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.15
  const wz = 1.06 * 0.33
  const fz = 0.53
  const tz = -0.53
  const S = body(k, [
    ring(fz, 0.29, 0.13, 0.24, 0.27, { rt: 0.04, rb: 0.03, soft: true }),
    ring(0.49, 0.328, 0.108, 0.29, 0.315, { rt: 0.04 }),
    ring(0.34, 0.342, 0.095, 0.315, 0.338, { rt: 0.035 }),
    ring(0.12, 0.34, 0.095, 0.325, 0.352, { rt: 0.03, pin: 0.008 }),
    ring(-0.14, 0.346, 0.095, 0.332, 0.358, { rt: 0.03 }),
    ring(-0.38, 0.344, 0.1, 0.334, 0.36, { rt: 0.03 }),
    ring(-0.5, 0.326, 0.12, 0.33, 0.356, { rt: 0.025 }),
    ring(tz, 0.31, 0.14, 0.325, 0.35, { rt: 0.02, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.5, 0.18, 0.04, 0.035, 5)

  roundel(k, S, 0.22, -0.02)
  // A tall wraparound glass house under a black roof, the hatch glass nearly upright.
  house(k, h, { zf: 0.2, rf: -0.01, rr: -0.38, zb: -0.49, base: 0.352, tb: 0.36, wb: 0.305, wr: 0.275, top: 0.565, sag: 0.008, roofPart: 'black' })
  cabin(k, h, { seatY: 0.16, seatZ: -0.08, dashZ: 0.13, dashY: 0.33, x: 0.12, w: 0.14 })
  if (!fit.spoiler) {
    k.add('paint', rbox(0.56, 0.018, 0.09, 0.008), [0, 0.57, -0.41], [0.12, 0, 0])
    for (const sd of SIDES) k.add('paint', rbox(0.014, 0.04, 0.08, 0.006), [sd * 0.27, 0.555, -0.4])
  }
  // Swept-back lamps on the nose corners, a mesh mouth, fog lamps in the bumper corners.
  for (const sd of SIDES) {
    // Big lamps on the nose corners, slanting up toward the wings.
    k.add('black', box(0.11, 0.05, 0.006), [sd * 0.19, 0.245, fz + 0.001], [0, 0, sd * 0.2])
    k.add('lamp', box(0.095, 0.034, 0.006), [sd * 0.19, 0.245, fz + 0.005], [0, 0, sd * 0.2])
    roundLamp(k, sd * 0.215, 0.17, fz + 0.003, 0.018, 1, 'lamp', 'black')
  }
  grille(k, 0, 0.19, fz, 0.2, 0.07, 4, false, 'dark')
  k.add('chrome', box(0.06, 0.02, 0.006), [0, 0.255, nose(S, 0, 0.255, 0.06, 0.02) + 0.002])
  if (!fit.kit) plate(k, 0.135, fz + 0.004, 1)
  // A black diffuser, tall lamps up the back corners, two fat pipes in the middle.
  for (const sd of SIDES) slot(k, 'tail', sd * 0.25, 0.3, tz, 0.06, 0.08, -1)
  plate(k, 0.25, tz - 0.002, -1)
  if (!fit.kit) k.add('black', rbox(0.5, 0.05, 0.03, 0.01), [0, 0.15, tz - 0.004])
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.045, 0.14, tip(fit, tz - 0.025), 0.026)
  // Hood vents, a stripe down each side, a tow strap and a rear wiper.
  if (!fit.hood) for (const sd of SIDES) for (let i = 0; i < 3; i++) S.top('black', box(0.07, 0.012, 0.004), sd * 0.1, 0.38 - i * 0.025, 0.0045)
  sideStrip(k, S, 'black', 0.3, 0.02, 0.29, -0.41, wz, r, 0.003)
  if (!fit.kit) k.add('amber', box(0.025, 0.05, 0.01), [-0.2, 0.13, 0.535])
  h.bar(k, 'black', [0, 0.38, -0.5], [0.12, 0.44, -0.47], 0.008)
  dress(k, h, S, { cowl: [0.2, 0.352, 0.46], doors: [0.14, -0.16, 0.11, 0.33], rep: [0.18, 0.26], badge: [0.255, 0.53, 0.37, -0.53], brake: [0.555, -0.4] })
  brakes(k, h, well, wz, r)
}
