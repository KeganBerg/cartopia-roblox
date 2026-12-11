import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, bumper, cabin, dress, grille, house, pipe, plate, rbox, ring, roundLamp, sideStrip, slot, stripes, tip, wells } from './kit'

// Liberty Bore Horse '68: a late-sixties pony fastback. A long flat hood between squared front
// fenders, a deep-set grille with the round headlamps tucked into its ends, a roof that runs in
// one long slope down to a short deck with a kicked-up lip, scoops ahead of the rear wheels and
// three tail lamps a side. Our own drawing.
export const SHAPE = { body: 0.26, cabinZ: -0.21, cabinLen: 0.7, cabinH: 0.175, taper: 0.29, fastback: 0.72, hood: 0.005, drop: 0.005, nose: 0.03, scoop: false }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.32 * 0.33
  const fz = 0.66
  const tz = -0.66
  const S = body(k, [
    ring(fz, 0.33, 0.13, 0.315, 0.33, { rt: 0.015 }),
    ring(0.635, 0.345, 0.11, 0.335, 0.35, { rt: 0.02 }),
    ring(0.45, 0.35, 0.1, 0.342, 0.354, { rt: 0.025, pin: 0.006 }),
    ring(0.2, 0.35, 0.1, 0.344, 0.357, { rt: 0.025, pin: 0.008 }),
    ring(-0.02, 0.347, 0.1, 0.342, 0.358, { rt: 0.03 }),
    ring(-0.26, 0.357, 0.1, 0.346, 0.362, { rt: 0.03 }),
    ring(-0.5, 0.357, 0.105, 0.346, 0.364, { rt: 0.03 }),
    ring(-0.615, 0.346, 0.115, 0.343, 0.372, { rt: 0.02 }),
    ring(tz, 0.335, 0.13, 0.338, 0.374, { rt: 0.012 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.64, 0.17)

  // Fastback: a raked windshield, a short roof and one long slope to the deck.
  const glass = house(k, h, { zf: 0.15, rf: -0.01, rr: -0.19, zb: -0.57, base: 0.355, tb: 0.36, wb: 0.3, wr: 0.262, top: 0.55, sag: 0.006, roofTo: -0.4 })
  cabin(k, h, { seatY: 0.16, seatZ: -0.17, dashZ: 0.08, dashY: 0.33 })
  void glass

  // Hood: a low flat bulge down the middle and two hood pins.
  if (!fit.hood) {
    S.top('paint', rbox(0.2, 0.3, 0.02, 0.008), 0, 0.38, 0.004)
    for (const sd of SIDES) S.top('chrome', box(0.016, 0.016, 0.01), sd * 0.2, 0.6, 0.003)
  }

  // Side scoops ahead of the rear wheels and a thin chrome sill.
  for (const sd of SIDES) {
    k.add('black', box(0.012, 0.05, 0.1), [sd * 0.351, 0.26, -0.23])
    k.add('paint', rbox(0.02, 0.014, 0.11, 0.005), [sd * 0.355, 0.29, -0.23])
    if (!fit.kit) k.add('chrome', box(0.008, 0.01, 0.5), [sd * 0.35, 0.115, 0.0])
  }

  // Nose: a deep-set grille right across, the round lamps in its ends, a chrome blade bumper.
  grille(k, 0, 0.235, fz, 0.58, 0.115, 5, false, 'dark')
  k.add('chrome', box(0.6, 0.008, 0.008), [0, 0.295, fz + 0.004])
  for (const sd of SIDES) roundLamp(k, sd * 0.235, 0.238, fz + 0.009, 0.042, 1)
  k.add('chrome', box(0.05, 0.03, 0.006), [0, 0.238, fz + 0.01])
  if (!fit.kit) bumper(k, 'chrome', 0.64, 0.155, fz + 0.01, 0.026, 0.03)
  if (!fit.kit) plate(k, 0.135, fz + 0.03, 1)

  // Tail: three slots a side on a black panel, the plate between, a chrome bumper and two pipes.
  k.add('black', box(0.62, 0.075, 0.004), [0, 0.29, tz - 0.001])
  for (const sd of SIDES) for (let i = 0; i < 3; i++) slot(k, 'tail', sd * (0.11 + i * 0.075), 0.29, tz, 0.062, 0.05, -1, false)
  if (!fit.kit) bumper(k, 'chrome', 0.64, 0.16, tz - 0.01, 0.026, 0.03)
  plate(k, 0.215, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.22, 0.12, tip(fit, tz - 0.02), 0.018)
  // A stripe down each side and louvres over the back glass.
  sideStrip(k, S, 'lamp', 0.25, 0.018, 0.52, -0.48, wz, r, 0.004)
  for (let i = 0; i < 6; i++) k.add('black', box(0.4, 0.006, 0.014), [0, 0.46 - i * 0.017, -0.3 - i * 0.045], [-0.35, 0, 0])
  dress(k, h, S, { cowl: [0.15, 0.357, 0.5], doors: [0.12, -0.16, 0.12, 0.33], rep: [0.2, 0.28], badge: [0.238, 0.66, 0.335, -0.66], gas: [-0.45, 0.3] })
  brakes(k, h, well, wz, r)
}
