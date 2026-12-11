import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { SIDES, body, box, brakes, bumper, cabin, disc, dress, faceX, house, pipe, plate, rbox, ring, sideStrip, slot, stripes, tip, wells } from './kit'

// Liberty Brawler: a big late-sixties hardtop with a coke-bottle waist: the front fenders and the
// hips swell out round the wheels and the doors pinch in between. A blunt upright nose that is
// all black grille (the lamps hide behind it), a tunnel roof with buttress sails reaching back
// to the tail, and one red lamp band right across the back. Our own drawing.
export const SHAPE = { body: 0.27, cabinZ: -0.16, cabinLen: 0.48, cabinH: 0.17, taper: 0.46, fastback: 0.35, hood: 0.01, drop: 0.012, nose: 0.01, scoop: false }

export function geo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = 0.16
  const wz = 1.32 * 0.33
  const fz = 0.66
  const tz = -0.66
  const S = body(k, [
    ring(fz, 0.335, 0.125, 0.335, 0.348, { rt: 0.01, rb: 0.02 }),
    ring(0.62, 0.352, 0.105, 0.352, 0.362, { rt: 0.015 }),
    ring(0.43, 0.358, 0.1, 0.356, 0.366, { rt: 0.02 }),
    ring(0.15, 0.345, 0.1, 0.352, 0.366, { rt: 0.025, pin: 0.012 }),
    ring(-0.08, 0.34, 0.1, 0.35, 0.368, { rt: 0.025, pin: 0.014 }),
    ring(-0.3, 0.362, 0.1, 0.356, 0.372, { rt: 0.025 }),
    ring(-0.5, 0.364, 0.1, 0.358, 0.374, { rt: 0.022 }),
    ring(-0.62, 0.352, 0.11, 0.356, 0.372, { rt: 0.015 }),
    ring(tz, 0.342, 0.125, 0.352, 0.368, { rt: 0.01, rb: 0.02 }),
  ])
  const well = wells(k, S, wz, r)
  if (!fit.hood) stripes(k, S, 0.64, 0.12)
  if (!fit.hood) stripes(k, S, -0.48, -0.65, 0.05, 0.045, 3)

  // Tunnel roof: a raked windshield, a long roof, an upright back window between two sails.
  const glass = house(k, h, { zf: 0.1, rf: -0.06, rr: -0.3, zb: -0.4, base: 0.366, tb: 0.37, wb: 0.305, wr: 0.27, top: 0.545, sag: 0.005 })
  cabin(k, h, { seatY: 0.17, seatZ: -0.2, dashZ: 0.04, dashY: 0.34 })
  for (const sd of SIDES) {
    // Sails: from the roof's back corners down along the deck nearly to the tail.
    const p = glass.near(-0.3).pts
    h.bar(k, 'paint', [sd * (p[3][0] - 0.004), p[3][1] - 0.004, -0.3], [sd * 0.3, 0.378, -0.6], 0.03)
    h.bar(k, 'paint', [sd * (p[2][0] - 0.002), p[2][1] - 0.03, -0.31], [sd * 0.31, 0.374, -0.56], 0.03)
    // A chrome belt line along the waist.
  }
  sideStrip(k, S, 'chrome', 0.3, 0.008, 0.5, -0.5, wz, r)
  if (!fit.hood) {
    // Two long creases down the hood and a power bulge between them.
    for (const sd of SIDES) S.top('dark', box(0.006, 0.4, 0.003), sd * 0.13, 0.4, 0.005)
    S.top('paint', rbox(0.16, 0.34, 0.016, 0.007), 0, 0.38, 0.004)
  }

  // Nose: one black grille over the whole face with a chrome frame and a split in the middle.
  k.add('black', box(0.62, 0.15, 0.006), [0, 0.255, fz + 0.002])
  for (const y of [0.183, 0.327]) k.add('chrome', box(0.63, 0.01, 0.008), [0, y, fz + 0.005])
  for (const x of [-0.31, 0, 0.31]) k.add('chrome', box(0.01, 0.16, 0.008), [x, 0.255, fz + 0.0065])
  for (let i = 1; i < 6; i++) k.add('dark', box(0.46, 0.004, 0.004), [0, 0.185 + i * 0.024, fz + 0.0055])
  if (!fit.kit) bumper(k, 'chrome', 0.66, 0.15, fz + 0.012, 0.03, 0.03)
  if (!fit.kit) plate(k, 0.12, fz + 0.03, 1)
  else plate(k, 0.255, fz + 0.011, 1)

  // Tail: a lamp band right across, the plate below in the bumper, two pipes.
  k.add('chrome', box(0.64, 0.074, 0.004), [0, 0.29, tz - 0.001])
  slot(k, 'tail', 0, 0.29, tz - 0.002, 0.6, 0.05, -1)
  k.add('chrome', box(0.05, 0.03, 0.006), [0, 0.29, tz - 0.01])
  if (!fit.kit) bumper(k, 'chrome', 0.66, 0.16, tz - 0.012, 0.03, 0.03)
  plate(k, 0.21, tz - 0.004, -1)
  if (!fit.exhaust) for (const sd of SIDES) pipe(k, sd * 0.24, 0.12, tip(fit, tz - 0.02), 0.02)
  k.add('dark', disc(0.022, 12), [faceX(S, -0.472, -0.428, 0.278, 0.322) + 0.003, 0.3, -0.45], [0, Math.PI / 2, 0])
  for (const sd of SIDES) S.top('chrome', box(0.016, 0.016, 0.01), sd * 0.2, 0.6, 0.003)
  dress(k, h, S, { cowl: [0.1, 0.368, 0.5], doors: [0.06, -0.22, 0.12, 0.34], rep: [0.24, 0.28], badge: [0.36, 0.6, 0.345, -0.66], antenna: [0.33, 0.37, 0.25] })
  brakes(k, h, well, wz, r)
}
