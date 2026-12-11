import { TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { box, rbox } from '../exoticCars'
import { SIDES, body, brakes, cabin, pipe, roundLamp, rr, slot, wells, stripes } from './kit'

// Kipper Kei Box: a tiny cab-over work truck. A tall flat-fronted cab with a raked windscreen
// right over the front wheels, round lamps low on its face, and a flat bed behind with low drop
// sides, a headboard rack and mudguards over the rear wheels.
export const KEIBOX = { len: 1.0, wid: 0.64, wheel: 0.13 }

export function keiboxGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = KEIBOX.wheel
  const wz = KEIBOX.len * 0.33
  const fz = 0.5
  const S = body(k, [
    rr(fz, 0.3, 0.1, 0.36, 0.03, 0.03),
    rr(0.485, 0.31, 0.1, 0.42, 0.035, 0.04),
    rr(0.4, 0.315, 0.1, 0.62, 0.04, 0.06),
    rr(0.2, 0.315, 0.1, 0.63, 0.04, 0.06),
    rr(0.09, 0.31, 0.1, 0.62, 0.04, 0.06),
  ], 'paint', 4, 4, 4)
  const well = wells(k, S, wz, r)
  stripes(k, S, 0.38, 0.1, 0.06, 0.05, 4)
  // Windscreen raked back from the face to the roof, a black frame round it, side windows.
  k.add('black', box(0.56, 0.21, 0.004), [0, 0.52, 0.452], [-0.46, 0, 0])
  k.add('glass', box(0.52, 0.18, 0.004), [0, 0.522, 0.456], [-0.46, 0, 0])
  for (const sd of SIDES) {
    k.add('glass', box(0.004, 0.15, 0.22), [sd * 0.317, 0.5, 0.25])
    k.add('black', box(0.004, 0.012, 0.24), [sd * 0.323, 0.42, 0.25])
    // Door cut and handle.
    k.add('dark', box(0.004, 0.3, 0.004), [sd * 0.317, 0.3, 0.12])
    k.add('black', rbox(0.006, 0.012, 0.04, 0.003), [sd * 0.318, 0.36, 0.15])
    // Mirror on a stalk off the front corner.
    h.bar(k, 'black', [sd * 0.3, 0.44, 0.45], [sd * 0.38, 0.46, 0.44], 0.01)
    k.add('black', rbox(0.03, 0.07, 0.03, 0.008), [sd * 0.39, 0.46, 0.44])
  }
  cabin(k, h, { seatY: 0.2, seatZ: 0.22, dashZ: 0.42, dashY: 0.38, x: 0.12 })
  // Face: round lamps low down, a slatted grille between them, amber corners, a black bumper.
  for (const sd of SIDES) {
    roundLamp(k, sd * 0.2, 0.25, fz + 0.002, 0.045, 1)
    slot(k, 'amber', sd * 0.27, 0.18, fz, 0.04, 0.025, 1)
  }
  for (const y of [0.22, 0.25, 0.28]) k.add('black', box(0.2, 0.012, 0.006), [0, y, fz + 0.002])
  k.add('chrome', box(0.05, 0.03, 0.006), [0, 0.33, fz + 0.003])
  if (!fit.kit) k.add('black', rbox(0.64, 0.05, 0.05, 0.015), [0, 0.13, fz + 0.012])
  // Chassis rails under the bed.
  for (const sd of SIDES) k.add('dark', box(0.05, 0.06, 0.62), [sd * 0.16, 0.2, -0.2])
  // Flat bed: floor, low drop sides, tailgate, a headboard rack of bars behind the cab.
  const bz = -0.21
  const bl = 0.58
  k.add('paint', box(0.62, 0.04, bl), [0, 0.29, bz])
  k.add('dark', box(0.58, 0.004, bl - 0.03), [0, 0.312, bz])
  for (const sd of SIDES) {
    k.add('paint', box(0.016, 0.09, bl), [sd * 0.302, 0.355, bz])
    for (const z of [bz + 0.12, bz - 0.12]) k.add('black', box(0.024, 0.08, 0.006), [sd * 0.302, 0.355, z])
    // Mudguard over the rear wheel.
    k.add('dark', new TorusGeometry(r * 1.2, 0.014, 5, 12, Math.PI), [sd * 0.3, r, -wz], [0, Math.PI / 2, 0], [1, 1, 3])
  }
  k.add('paint', box(0.62, 0.09, 0.016), [0, 0.355, bz - bl / 2])
  for (const x of [-0.27, 0.27]) h.bar(k, 'chrome', [x, 0.31, 0.075], [x, 0.58, 0.075], 0.012)
  for (const y of [0.4, 0.5, 0.58]) h.bar(k, 'chrome', [-0.27, y, 0.075], [0.27, y, 0.075], 0.01)
  // Tail: lamps on the tailgate's corners.
  for (const sd of SIDES) {
    slot(k, 'tail', sd * 0.25, 0.37, bz - bl / 2 - 0.008, 0.06, 0.03, -1)
    slot(k, 'amber', sd * 0.25, 0.335, bz - bl / 2 - 0.008, 0.06, 0.015, -1)
  }
  if (!fit.kit) k.add('black', rbox(0.6, 0.04, 0.04, 0.012), [0, 0.2, bz - bl / 2 - 0.01])
  if (!fit.exhaust) pipe(k, 0.18, 0.16, bz - bl / 2 - 0.01, 0.015)
  brakes(k, h, well, wz, r)
}
