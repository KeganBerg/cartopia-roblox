import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, slab } from '../exoticCars'
import { SIDES, body, brakes, cabin, dome, rr, slot, wells, stripes } from './kit'

// Solenne Sunskate: a solar racer. One very flat, very wide wing of a body, its whole top a
// grid of solar cells, a small glass bubble for the driver in the middle, a thin light across
// the nose and a little fin at the tail.
export const SUNSKATE = { len: 1.4, wid: 0.86, wheel: 0.13 }

export function sunskateGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SUNSKATE.wheel
  const wz = SUNSKATE.len * 0.33
  const fz = 0.7
  const tz = -0.7
  const S = body(k, [
    rr(fz, 0.3, 0.12, 0.15, 0.012, 0.012),
    rr(0.64, 0.4, 0.1, 0.18, 0.02, 0.025),
    rr(0.4, 0.43, 0.095, 0.195, 0.02, 0.03),
    rr(-0.4, 0.43, 0.095, 0.195, 0.02, 0.03),
    rr(-0.64, 0.41, 0.1, 0.185, 0.02, 0.025),
    rr(tz, 0.36, 0.11, 0.17, 0.015, 0.015),
  ], 'paint', 4, 4, 4)
  const well = wells(k, S, wz, r, r * 1.12)
  stripes(k, S, 0.68, 0.56, 0.1, 0.05, 2)
  // Solar cells: a black sheet over the top and a grid of blue cells on it.
  const cols = 7
  const rows = 11
  const cw = 0.7 / cols
  const cl = 1.06 / rows
  for (let i = 0; i < cols; i++) for (let j = 0; j < rows; j++) {
    const x = -0.35 + cw * (i + 0.5)
    const z = -0.53 + cl * (j + 0.5)
    // Leave room for the canopy in the middle.
    if (Math.abs(x) < 0.17 && z > -0.28 && z < 0.34) continue
    S.top('black', box(cw, cl, 0.003), x, z, 0.002)
    S.top('screen', box(cw - 0.012, cl - 0.012, 0.004), x, z, 0.005)
  }
  // The driver's bubble.
  k.add('black', box(0.3, 0.02, 0.6), [0, 0.185, 0.03])
  dome(k, [0, 0.2, 0.03], [0.15, 0.14, 0.3])
  cabin(k, h, { seatY: 0.11, seatZ: -0.05, dashZ: 0.18, dashY: 0.21, seats: 1, back: 0.11 })
  // A thin light across the nose, side markers, a tail lamp band and a small fin.
  slot(k, 'lamp', 0, 0.135, fz, 0.42, 0.014, 1)
  slot(k, 'tail', 0, 0.14, tz, 0.5, 0.014, -1)
  for (const sd of SIDES) slot(k, 'amber', sd * 0.25, 0.135, fz - 0.002, 0.06, 0.014, 1)
  if (!fit.spoiler) {
    k.add('paint', slab([[-0.4, 0.18], [tz + 0.02, 0.16], [tz + 0.01, 0.33], [tz + 0.08, 0.33]], 0.014), [0, 0, 0], [0, -Math.PI / 2, 0])
    k.add('tail', box(0.022, 0.02, 0.06), [0, 0.32, tz + 0.05])
  }
  // Under-tray: a dark skid under the middle.
  k.add('dark', box(0.4, 0.02, 1.1), [0, 0.09, 0])
  brakes(k, h, well, wz, r)
}
