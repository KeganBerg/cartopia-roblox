import { CircleGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, rbox, slab } from '../exoticCars'
import { SIDES, body, brakes, cabin, roundLamp, slot, wells, stripes } from './kit'
import type { Section } from '../loft'

// Harbor Paddle: a car that is also a boat. A V hull that comes to a raised point at the
// bow, an open cockpit behind a chrome-framed windscreen, portholes, a chrome rub rail, twin
// tail fins and an outboard motor hung on the flat transom.
export const PADDLE = { len: 1.4, wid: 0.74, wheel: 0.15 }

// A hull section: a V bottom rising to upright topsides and a crowned deck. 8 points.
const hull = (z: number, w: number, yb: number, yt: number): Section => ({
  z,
  pts: [[0, yb], [w * 0.5, yb + 0.035], [w * 0.9, yb + 0.08, true], [w, yb + 0.12], [w, yt - 0.025], [w - 0.02, yt, true], [w * 0.5, yt + 0.006], [0, yt + 0.01]],
})

export function paddleGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PADDLE.wheel
  const wz = PADDLE.len * 0.33
  const tz = -0.68
  const S = body(k, [
    hull(0.7, 0.015, 0.3, 0.39),
    hull(0.6, 0.17, 0.2, 0.375),
    hull(0.45, 0.31, 0.12, 0.355),
    hull(0.2, 0.36, 0.1, 0.34),
    hull(-0.3, 0.36, 0.1, 0.34),
    hull(-0.6, 0.355, 0.115, 0.34),
    hull(tz, 0.345, 0.13, 0.34),
  ])
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.62, 0.2, 0.08)
  // Boot topping: a white stripe round the hull a little above the wheels.
  for (const sd of SIDES) {
    for (let i = 0; i < 12; i++) {
      const z0 = 0.62 - i * 0.11
      const z1 = z0 - 0.11
      const p0 = S.side(z0) + 0.004
      const p1 = S.side(z1) + 0.004
      h.bar(k, 'chrome', [sd * p0, 0.33, z0], [sd * p1, 0.33, z1], 0.012)
      if (z1 > -0.6) h.bar(k, 'cream', [sd * (p0 - 0.002), 0.26, z0], [sd * (p1 - 0.002), 0.26, z1], 0.02)
    }
    // Portholes up near the bow.
    for (const z of [0.36, 0.24]) {
      S.wall('chrome', new TorusGeometry(0.03, 0.006, 5, 16), sd, z, 0.3, 0.003)
      S.wall('glass', new CircleGeometry(0.028, 16), sd, z, 0.3, 0.004)
    }
  }
  // Foredeck: a dark walkway, a cleat and the bow lamps.
  if (!fit.hood) k.add('dark', box(0.1, 0.004, 0.25), [0, 0.39, 0.5])
  k.add('chrome', rbox(0.06, 0.015, 0.015, 0.005), [0, 0.4, 0.62])
  for (const sd of SIDES) roundLamp(k, sd * 0.22, 0.3, 0.5, 0.035, 1)
  slot(k, 'amber', 0, 0.42, 0.66, 0.03, 0.02, 1)
  // Open cockpit: a dark well, two seats, a wheel, and a windscreen in a chrome frame.
  k.add('black', box(0.6, 0.006, 0.52), [0, 0.355, -0.1])
  k.add('dash', box(0.56, 0.12, 0.5), [0, 0.29, -0.1])
  cabin(k, h, { seatY: 0.24, seatZ: -0.12, dashZ: 0.1, dashY: 0.36 })
  k.add('glass', box(0.6, 0.14, 0.004), [0, 0.42, 0.17], [-0.5, 0, 0])
  k.add('chrome', box(0.62, 0.01, 0.01), [0, 0.48, 0.137])
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.31, 0.35, 0.2], [sd * 0.31, 0.48, 0.137], 0.01)
  // Twin tail fins on the back corners.
  if (!fit.spoiler) for (const sd of SIDES) {
    k.add('paint', slab([[-0.38, 0.33], [tz + 0.01, 0.33], [tz - 0.02, 0.56], [tz + 0.05, 0.56]], 0.018), [sd * 0.3, 0, 0], [0, -Math.PI / 2, 0])
    k.add('tail', box(0.026, 0.06, 0.008), [sd * 0.3, 0.5, tz - 0.012])
  }
  // Transom: tail lamps, and the outboard motor up on its bracket.
  for (const sd of SIDES) slot(k, 'tail', sd * 0.24, 0.29, tz, 0.08, 0.03, -1)
  if (!fit.exhaust) {
    k.add('dark', box(0.08, 0.06, 0.03), [0, 0.33, tz - 0.015])
    k.add('black', rbox(0.11, 0.15, 0.1, 0.035), [0, 0.42, tz - 0.065])
    k.add('chrome', box(0.118, 0.012, 0.108), [0, 0.45, tz - 0.065])
    k.add('dark', box(0.04, 0.12, 0.04), [0, 0.3, tz - 0.07])
  }
  brakes(k, h, well, wz, r)
}
