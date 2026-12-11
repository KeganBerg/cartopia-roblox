import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, cabin, dress, flare, grille, house, plate, posts, rbox, ring, roundLamp, slot, spare, wells } from './kit'

// Kodiak Ridgeback 4x4: a square-shouldered expedition off-roader. Flat slab sides, a flat hood
// between square fender tops, an upright windshield and a tall flat-roofed glass box, black
// flares, round lamps in square bezels, a tube bull bar, a snorkel up the right pillar, a rack on
// the roof and a spare on the tailgate. Our own drawing.
export const SHAPE = { body: 0.27, cabinZ: -0.13, cabinLen: 0.87, cabinH: 0.255, taper: 0.88, fastback: 0.3, hood: 0, drop: 0.0, nose: 0.01, spare: true }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.19
  const wz = 1.18 * 0.33
  const fz = 0.59
  const tz = -0.59
  const S = body(k, [
    ring(fz, 0.345, 0.2, 0.405, 0.42, { rt: 0.012, rb: 0.015, pin: 0.004 }),
    ring(0.56, 0.36, 0.19, 0.42, 0.432, { rt: 0.012, pin: 0.004 }),
    ring(0.3, 0.364, 0.19, 0.426, 0.436, { rt: 0.012, pin: 0.004 }),
    ring(-0.1, 0.364, 0.19, 0.426, 0.436, { rt: 0.012, pin: 0.004 }),
    ring(-0.56, 0.362, 0.19, 0.426, 0.436, { rt: 0.012, pin: 0.004 }),
    ring(tz, 0.352, 0.2, 0.42, 0.432, { rt: 0.01, rb: 0.015, pin: 0.004 }),
  ], 'paint', 3)
  const well = wells(k, S, wz, r, r * 1.12)
  flare(k, h, 'black', 0.368, r - 0.004, wz, r * 1.2, 0.04)
  flare(k, h, 'black', 0.368, r - 0.004, -wz, r * 1.2, 0.04)

  // An upright glass box with a flat roof, a post between the doors and one behind them.
  const glass = house(k, h, { zf: 0.3, rf: 0.24, rr: -0.53, zb: -0.565, base: 0.436, wb: 0.335, wr: 0.322, top: 0.7, sag: 0.003 })
  // A high painted waist: the glass starts well above the hood line.
  for (const sd of SIDES) k.add('paint', box(0.012, 0.05, 0.84), [sd * 0.342, 0.458, -0.13])
  posts(k, h, glass, [0.0, -0.27, -0.5], 'black', 0.03)
  cabin(k, h, { seatY: 0.25, seatZ: -0.05, dashZ: 0.2, dashY: 0.42 })
  // Roof rack: two rails and three bars.
  if (!fit.spoiler) {
    for (const sd of SIDES) k.add('black', box(0.018, 0.018, 0.76), [sd * 0.29, 0.73, -0.14])
    for (const z of [0.18, -0.14, -0.46]) k.add('black', box(0.6, 0.012, 0.018), [0, 0.74, z])
  }
  // Snorkel up the right windshield pillar.
  h.bar(k, 'black', [-0.379, 0.36, 0.4], [-0.379, 0.43, 0.33], 0.035)
  h.bar(k, 'black', [-0.379, 0.43, 0.33], [-0.345, 0.68, 0.26], 0.035)
  k.add('black', rbox(0.05, 0.05, 0.06, 0.015), [-0.345, 0.69, 0.27])
  // Clamshell hood line and a flat bonnet vent.
  for (const sd of SIDES) k.add('dark', box(0.004, 0.004, 0.3), [sd * 0.3, 0.437, 0.44])
  if (!fit.hood) k.add('black', box(0.16, 0.004, 0.08), [0, 0.438, 0.45])

  // Front: round lamps in square bezels, a slatted grille between, a tube bull bar.
  for (const sd of SIDES) {
    k.add('dark', box(0.11, 0.1, 0.01), [sd * 0.255, 0.35, fz + 0.002])
    roundLamp(k, sd * 0.255, 0.35, fz + 0.0085, 0.038, 1)
    slot(k, 'amber', sd * 0.255, 0.283, fz + 0.004, 0.06, 0.018, 1)
  }
  grille(k, 0, 0.35, fz, 0.26, 0.09, 6, true, 'dark')
  plate(k, 0.25, fz + 0.002, 1)
  if (!fit.kit) {
    k.add('black', rbox(0.7, 0.05, 0.05, 0.015), [0, 0.22, fz + 0.02])
    for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.2, 0.22, fz + 0.06], [sd * 0.18, 0.38, fz + 0.05], 0.022)
    h.bar(k, 'chrome', [-0.18, 0.38, fz + 0.05], [0.18, 0.38, fz + 0.05], 0.022)
    h.bar(k, 'chrome', [-0.2, 0.25, fz + 0.06], [0.2, 0.25, fz + 0.06], 0.022)
  }
  // Back: lamps up the corners, the spare on the tailgate, a tow hitch.
  for (const sd of SIDES) slot(k, 'tail', sd * 0.3, 0.36, tz, 0.05, 0.1, -1)
  spare(k, 0.47, tz - 0.002, 0.13)
  plate(k, 0.28, tz - 0.002, -1)
  if (!fit.kit) k.add('black', rbox(0.7, 0.05, 0.05, 0.015), [0, 0.22, tz - 0.02])
  if (!fit.kit) {
    k.add('black', box(0.04, 0.03, 0.08), [0, 0.2, tz - 0.06])
    for (const sd of SIDES) k.add('black', rbox(0.06, 0.02, 0.4, 0.008), [sd * 0.39, 0.2, 0.0])
  }
  h.bar(k, 'black', [0, 0.48, -0.575], [0.12, 0.55, -0.575], 0.008)
  dress(k, h, S, { cowl: fit.hood ? undefined : [0.3, 0.436, 0.6], doors: [0.165, -0.16, 0.2, 0.42], rep: [0.14, 0.4], badge: [0.41, 0.59, 0.42, -0.59] })
  brakes(k, h, well, wz, r)
}
