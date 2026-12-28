import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { body, cabin, rr } from '../rollCars/kit'
import { truckCab } from './hauler'
import { SIDES, band, beacon, box, bumper, endBand, grab, grille, handle, lamp, lightBar, plate, rbox, seam, shell, sideWindow, truckMirror, tube, wipers } from './svckit'

// The derby crew's tow truck and water truck (shared/Derby), the Storm Center's chase vans
// (shared/StormCenter) and Blackgull's prison van (shared/PrisonPlaces). Our own drawings.

const RAIL = (k: Kit, len: number, z = 0) => { for (const sd of SIDES) k.add('black', box(0.05, 0.06, len), [sd * 0.2, 0.235, z]) }

// A tow truck: a tool-locker bed of tread plate, a boom with its cable and hook, a wheel lift
// folded up behind, a light bar.
export const TOWTRUCK = { len: 2, wid: 0.76, wheel: 0.17 }
export function towtruckGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = TOWTRUCK.wheel, wz = TOWTRUCK.len * 0.33, W = 0.38, tz = -1, bz = 0.38
  truckCab(k, h, { bz, fz: 1, wz, r, C: 0.35 })
  lightBar(k, 0.918, 0.5, 0.52, ['amber', 'amber', 'lamp', 'amber', 'amber'])
  shell(k, 'paint', { z0: tz, z1: bz - 0.03, w: W, yb: 0.25, yt: 0.52, r: 0.02, wheels: [-wz], rw: r })
  k.add('chrome', rbox(W * 2 - 0.02, 0.016, bz - tz - 0.05, 0.005), [0, 0.523, (tz + bz) / 2 - 0.015])
  for (let i = 0; i < 9; i++) k.add('black', box(W * 2 - 0.1, 0.003, 0.012), [0, 0.532, tz + 0.12 + i * 0.13])
  // The headboard: two posts, a mesh between, work lamps on top.
  for (const sd of SIDES) {
    k.add('stripe', rbox(0.05, 0.42, 0.05, 0.01), [sd * 0.33, 0.73, 0.31])
    k.add('black', rbox(0.07, 0.06, 0.05, 0.012), [sd * 0.24, 0.975, 0.305]); lamp(k, 'lamp', -1, sd * 0.24, 0.975, 0.282, 0.05, 0.04)
    band(k, 'stripe', sd, W, tz + 0.01, bz - 0.04, 0.45, 0.5)
    // Lockers with their catches, lamps, a rail along the bed.
    for (const [a, b] of [[-0.28, -0.06], [-0.04, 0.32]]) {
      for (const z of [a, b]) seam(k, sd, W, z, 0.28, z, 0.44)
      seam(k, sd, W, a, 0.28, b, 0.28); seam(k, sd, W, a, 0.44, b, 0.44)
      k.add('chrome', rbox(0.01, 0.022, 0.05, 0.004), [sd * (W + 0.003), 0.4, (a + b) / 2])
    }
    tube(k, 'chrome', [[sd * 0.36, 0.53, 0.27], [sd * 0.36, 0.6, 0.24], [sd * 0.36, 0.6, -0.2], [sd * 0.36, 0.6, -0.86], [sd * 0.36, 0.53, -0.9]], 0.008, 24, 7)
    for (const z of [-0.2, -0.55]) k.add('chrome', new CylinderGeometry(0.007, 0.007, 0.07, 8), [sd * 0.36, 0.565, z])
    lamp(k, 'tail', -1, sd * 0.315, 0.42, tz, 0.08, 0.05); lamp(k, 'amber', -1, sd * 0.315, 0.345, tz, 0.08, 0.025)
    k.add('black', rbox(0.15, 0.2, 0.012, 0.004), [sd * 0.29, 0.16, tz + 0.09])
    // The boom's two legs, spread at the bed and meeting at its head, and the ram under each.
    tube(k, 'stripe', [[sd * 0.2, 0.55, -0.1], [sd * 0.115, 0.83, -0.56], [sd * 0.03, 1.11, -1.02]], 0.032, 4, 10)
    tube(k, 'chrome', [[sd * 0.18, 0.56, -0.56], [sd * 0.135, 0.77, -0.5]], 0.018, 2, 12)
    k.add('black', rbox(0.09, 0.05, 0.1, 0.01), [sd * 0.2, 0.55, -0.1]); k.add('black', rbox(0.07, 0.04, 0.08, 0.01), [sd * 0.18, 0.55, -0.56])
  }
  k.add('stripe', rbox(0.7, 0.05, 0.05, 0.012), [0, 0.93, 0.31])
  for (let i = -5; i <= 5; i++) k.add('black', box(0.008, 0.34, 0.008), [i * 0.052, 0.72, 0.31])
  for (const y of [0.62, 0.72, 0.82]) k.add('black', box(0.6, 0.008, 0.008), [0, y, 0.31])
  k.add('stripe', rbox(0.2, 0.035, 0.05, 0.01), [0, 0.8, -0.52])
  // Winch, cable over the head's sheave, the hook on its chain.
  k.add('black', rbox(0.2, 0.1, 0.14, 0.012), [0, 0.58, -0.16]); k.add('chrome', new CylinderGeometry(0.045, 0.045, 0.16, 20), [0, 0.64, -0.2], [0, 0, Math.PI / 2])
  for (const x of [-0.085, 0.085]) k.add('dark', new CylinderGeometry(0.066, 0.066, 0.012, 22), [x, 0.64, -0.2], [0, 0, Math.PI / 2])
  k.add('dark', new CylinderGeometry(0.05, 0.05, 0.045, 22), [0, 1.12, -1.035], [0, 0, Math.PI / 2])
  tube(k, 'black', [[0, 0.68, -0.2], [0, 1.172, -1.035]], 0.006, 2, 6); tube(k, 'black', [[0, 1.12, -1.087], [0, 0.76, -1.087]], 0.006, 2, 6)
  k.add('tail', rbox(0.035, 0.07, 0.045, 0.01), [0, 0.74, -1.087])
  const hook = new TorusGeometry(0.036, 0.011, 8, 20, Math.PI * 1.45); hook.rotateZ(Math.PI * 0.8)
  k.add('chrome', hook, [0, 0.665, -1.087], [0, Math.PI / 2, 0])
  // The wheel lift, folded up; the back's band, bumper and beacons.
  k.add('black', rbox(0.1, 0.07, 0.22, 0.012), [0, 0.27, tz - 0.06]); k.add('stripe', rbox(0.52, 0.05, 0.05, 0.01), [0, 0.28, tz - 0.17])
  for (const sd of SIDES) k.add('stripe', rbox(0.04, 0.17, 0.04, 0.008), [sd * 0.24, 0.35, tz - 0.17])
  bumper(k, -1, tz, 0.235, W * 2, 'black', 0.05, 0.06); plate(k, -1, 0.42, tz - 0.004)
  for (let i = 0; i < 6; i++) k.add(i % 2 ? 'black' : 'stripe', box(0.09, 0.05, 0.004), [-0.225 + i * 0.09, 0.49, tz - 0.003])
  RAIL(k, 1.9)
}

// A water truck: a long polished-banded tank in cradles, a manway and catwalk on top, a hose reel, a
// ladder and the spray bar behind.
export const WATERTRUCK = { len: 2.3, wid: 0.78, wheel: 0.17 }
export function watertruckGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = WATERTRUCK.wheel, wz = WATERTRUCK.len * 0.33, fz = 1.12, tz = -1.12, bz = 0.5
  truckCab(k, h, { bz, fz, wz, r, C: 0.36 })
  lightBar(k, 0.918, 0.6, 0.3, ['amber', 'amber', 'amber'])
  const y = 0.72, R = 0.33, a = tz + 0.1, b = bz - 0.08, mid = (a + b) / 2, L = b - a, turn: [number, number, number] = [Math.PI / 2, 0, 0]
  k.add('stripe', new CylinderGeometry(R, R, L, 44), [0, y, mid], turn)
  for (const [z, d] of [[b, 1], [a, -1]]) k.add('stripe', new SphereGeometry(R, 40, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, y, z], [(d * Math.PI) / 2, 0, 0], [1, 0.2, 1])
  for (let i = 0; i < 5; i++) k.add('chrome', new TorusGeometry(R + 0.003, 0.009, 7, 44), [0, y, a + 0.02 + (i * (L - 0.04)) / 4])
  for (const z of [a + 0.15, mid, b - 0.15]) k.add('black', rbox(0.56, 0.16, 0.07, 0.012), [0, 0.38, z])
  k.add('chrome', rbox(0.22, 0.014, L - 0.12, 0.005), [0, y + R + 0.012, mid])
  for (const z of [mid - 0.35, mid + 0.3]) { k.add('chrome', new CylinderGeometry(0.085, 0.09, 0.05, 24), [0, y + R + 0.035, z]); k.add('dark', new CylinderGeometry(0.095, 0.095, 0.014, 24), [0, y + R + 0.066, z]); k.add('chrome', rbox(0.09, 0.014, 0.016, 0.004), [0, y + R + 0.08, z]) }
  // The wings and lockers under the tank, pipes, lamps.
  shell(k, 'paint', { z0: tz, z1: bz - 0.04, w: 0.37, yb: 0.24, yt: 0.4, r: 0.02, wheels: [-wz], rw: r })
  for (const sd of SIDES) {
    band(k, 'stripe', sd, 0.37, tz + 0.02, bz - 0.06, 0.365, 0.385)
    for (const z of [-0.1, 0.16, 0.42]) seam(k, sd, 0.37, z, 0.26, z, 0.36)
    for (const z of [0.03, 0.29]) k.add('chrome', rbox(0.01, 0.018, 0.05, 0.004), [sd * 0.373, 0.33, z])
    lamp(k, 'tail', -1, sd * 0.3, 0.34, tz, 0.08, 0.045); lamp(k, 'amber', -1, sd * 0.3, 0.28, tz, 0.08, 0.02)
    tube(k, 'chrome', [[sd * 0.12, 0.86 + 0.19, a + 0.12], [sd * 0.12, 0.86 + 0.25, a + 0.16], [sd * 0.12, 0.86 + 0.25, b - 0.16], [sd * 0.12, 0.86 + 0.19, b - 0.12]], 0.007, 24, 6)
    k.add('black', rbox(0.15, 0.18, 0.012, 0.004), [sd * 0.29, 0.15, tz + 0.12])
    for (const x of [0.02, 0.08]) k.add('chrome', new CylinderGeometry(0.007, 0.007, 0.72, 8), [0.22 + sd * 0.055 + x * 0, 0.72, tz + 0.012])
  }
  for (let i = 0; i < 7; i++) k.add('chrome', new CylinderGeometry(0.006, 0.006, 0.11, 8), [0.22, 0.44 + i * 0.095, tz + 0.012], [0, 0, Math.PI / 2])
  // The reel of hose, a gauge, the spray bar and its nozzles.
  k.add('black', new CylinderGeometry(0.075, 0.075, 0.12, 24), [-0.16, 0.5, tz + 0.0], [0, 0, Math.PI / 2])
  for (const x of [-0.23, -0.09]) k.add('tail', new TorusGeometry(0.092, 0.009, 6, 28), [x, 0.5, tz], [0, Math.PI / 2, 0])
  k.add('chrome', new CylinderGeometry(0.035, 0.035, 0.012, 20), [0, 0.72, tz + 0.03], turn); k.add('cream', new CylinderGeometry(0.029, 0.029, 0.004, 20), [0, 0.72, tz + 0.023], turn)
  k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.8, 14), [0, 0.215, tz - 0.05], [0, 0, Math.PI / 2])
  for (let i = -4; i <= 4; i++) k.add('black', new CylinderGeometry(0.011, 0.02, 0.05, 10), [i * 0.088, 0.185, tz - 0.06], [0.4, 0, 0])
  for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.16, 0.36, tz + 0.05], [sd * 0.16, 0.3, tz - 0.04], [sd * 0.16, 0.215, tz - 0.05]], 0.014, 10, 8)
  plate(k, -1, 0.31, tz - 0.004)
  RAIL(k, 2.1)
}

// A storm chase van: a high-roofed panel van with a raked nose, a bull bar with spot lamps, a roof
// rack, a ladder and an amber light bar.
export const STORMVAN = { len: 1.7, wid: 0.74, wheel: 0.15 }
export function stormvanGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = STORMVAN.wheel, wz = STORMVAN.len * 0.33, W = 0.37, fz = 0.84, tz = -0.85, yt = 0.8
  shell(k, 'paint', { z0: tz, z1: 0.74, w: W, yb: 0.14, yt: 0.46, r: 0.035, wheels: [-wz, wz], rw: r })
  body(k, [rr(tz, W - 0.012, 0.43, yt, 0.01, 0.06, 0.012), rr(0.3, W - 0.012, 0.43, yt, 0.01, 0.06, 0.012), rr(0.36, W - 0.013, 0.43, yt - 0.015, 0.01, 0.06, 0.014), rr(0.6, W - 0.018, 0.43, 0.5, 0.01, 0.035, 0.014), rr(0.74, W - 0.03, 0.4, 0.465, 0.01, 0.035, 0.012), rr(0.8, W - 0.045, 0.36, 0.42, 0.01, 0.02, 0.01)])
  body(k, [rr(0.6, W - 0.004, 0.17, 0.45, 0.03, 0.02), rr(0.76, W - 0.012, 0.17, 0.44, 0.03, 0.04), rr(fz, W - 0.06, 0.19, 0.4, 0.03, 0.05)])
  const rake = Math.atan2(0.24, 0.285), my = 0.645, mz = 0.484
  k.add('black', rbox(W * 2 - 0.09, 0.355, 0.012, 0.014), [0, my, mz], [-rake, 0, 0]); k.add('glass', box(W * 2 - 0.125, 0.32, 0.006), [0, my, mz + 0.007], [-rake, 0, 0])
  wipers(k, mz, my, W * 2 - 0.13, 0.32, rake)
  cabin(k, h, { seatY: 0.36, seatZ: 0.2, dashZ: 0.47, dashY: 0.49, x: 0.15 })
  for (const sd of SIDES) {
    sideWindow(k, sd, W - 0.012, 0.23, 0.605, 0.24, 0.17);
    seam(k, sd, W, 0.37, 0.18, 0.37, 0.46); seam(k, sd, W, 0.07, 0.18, 0.07, 0.72); seam(k, sd, W, -0.34, 0.18, -0.34, 0.47)
    k.add('dark', rbox(0.008, 0.012, 0.42, 0.003), [sd * (W + 0.002), 0.475, -0.56])
    handle(k, sd, W, 0.11, 0.43); handle(k, sd, W, 0.02, 0.43)
    truckMirror(k, sd, W - 0.01, 0.57, 0.42, 0.05, 0.1)
    band(k, 'stripe', sd, W, tz + 0.03, 0.72, 0.31, 0.385); band(k, 'black', sd, W, tz + 0.03, 0.72, 0.29, 0.3)
    k.add('black', rbox(0.02, 0.045, 0.7, 0.008), [sd * (W + 0.002), 0.16, 0])
    lamp(k, 'lamp', 1, sd * 0.235, 0.335, fz - 0.004, 0.12, 0.06); lamp(k, 'amber', 1, sd * 0.235, 0.28, fz - 0.004, 0.12, 0.02)
    lamp(k, 'tail', -1, sd * 0.32, 0.38, tz, 0.05, 0.14); lamp(k, 'amber', -1, sd * 0.32, 0.275, tz, 0.05, 0.03)
    // The rack on its feet.
    k.add('black', rbox(0.022, 0.022, 1.0, 0.007), [sd * 0.29, yt + 0.045, -0.3])
    for (const z of [-0.76, -0.3, 0.15]) k.add('black', rbox(0.03, 0.045, 0.045, 0.008), [sd * 0.29, yt + 0.018, z])
  }
  for (const z of [-0.76, -0.53, -0.3, -0.07, 0.15]) k.add('black', rbox(0.58, 0.014, 0.03, 0.005), [0, yt + 0.048, z])
  lightBar(k, yt - 0.002, 0.26, 0.56, ['amber', 'amber', 'lamp', 'amber', 'amber'])
  grille(k, 0.325, fz - 0.002, 0.27, 0.075, 3); bumper(k, 1, fz - 0.03, 0.205, W * 2 - 0.02, 'black', 0.075, 0.08); plate(k, 1, 0.205, fz + 0.045)
  // Bull bar and spots.
  tube(k, 'chrome', [[-0.19, 0.17, fz + 0.075], [-0.19, 0.38, fz + 0.085], [-0.15, 0.42, fz + 0.085], [0.15, 0.42, fz + 0.085], [0.19, 0.38, fz + 0.085], [0.19, 0.17, fz + 0.075]], 0.012, 40, 8)
  k.add('chrome', new CylinderGeometry(0.01, 0.01, 0.38, 10), [0, 0.27, fz + 0.082], [0, 0, Math.PI / 2])
  for (const sd of SIDES) { k.add('black', new CylinderGeometry(0.042, 0.034, 0.04, 22), [sd * 0.09, 0.465, fz + 0.075], [Math.PI / 2, 0, 0]); k.add('lamp', new SphereGeometry(0.036, 20, 6, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.09, 0.465, fz + 0.093], [Math.PI / 2, 0, 0], [1, 0.35, 1]) }
  // The back: two doors with windows, the ladder, a step.
  for (const sd of SIDES) { k.add('black', rbox(0.24, 0.17, 0.012, 0.012), [sd * 0.15, 0.605, tz - 0.001]); k.add('glass', box(0.215, 0.145, 0.006), [sd * 0.15, 0.605, tz - 0.007]) }
  k.add('dark', box(0.005, 0.58, 0.004), [0, 0.47, tz - 0.002]); k.add('black', rbox(0.05, 0.014, 0.014, 0.004), [-0.04, 0.45, tz - 0.008])
  for (const x of [0.12, 0.24]) tube(k, 'black', [[x, 0.24, tz - 0.035], [x, yt - 0.03, tz - 0.035], [x, yt + 0.05, tz + 0.02], [x, yt + 0.05, tz + 0.1]], 0.007, 22, 6)
  for (let i = 0; i < 6; i++) k.add('black', new CylinderGeometry(0.006, 0.006, 0.12, 8), [0.18, 0.28 + i * 0.095, tz - 0.035], [0, 0, Math.PI / 2])
  endBand(k, 'stripe', -1, tz, -0.285, 0.285, 0.31, 0.385)
  bumper(k, -1, tz, 0.17, W * 2 - 0.02, 'black', 0.06, 0.07); plate(k, -1, 0.255, tz - 0.004)
}

// The prison van: the shared cab, a tall steel box with barred vents and two barred back doors.
export const PRISONVAN = { len: 2, wid: 0.76, wheel: 0.17 }
export function prisonvanGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = PRISONVAN.wheel, wz = PRISONVAN.len * 0.33, W = 0.38, tz = -1, bz = 0.38, yt = 0.98
  truckCab(k, h, { bz, fz: 1, wz, r, C: 0.35 })
  beacon(k, 0, 0.918, 0.5, 'display', 0.035)
  shell(k, 'paint', { z0: tz, z1: bz, w: W, yb: 0.25, yt, r: 0.03, wheels: [-wz], rw: r })
  for (const sd of SIDES) {
    band(k, 'stripe', sd, W, tz + 0.02, bz - 0.02, 0.5, 0.55)
    for (const z of [-0.72, -0.31, 0.1]) {
      k.add('dark', rbox(0.018, 0.16, 0.3, 0.01), [sd * (W + 0.002), 0.78, z]); k.add('black', box(0.006, 0.125, 0.262), [sd * (W + 0.01), 0.78, z])
      for (let i = -3; i <= 3; i++) k.add('chrome', new CylinderGeometry(0.006, 0.006, 0.13, 8), [sd * (W + 0.018), 0.78, z + i * 0.037])
    }
    for (const z of [-0.93, -0.515, -0.105, 0.305]) for (let i = 0; i < 7; i++) k.add('dark', new SphereGeometry(0.007, 8, 4, 0, Math.PI * 2, 0, Math.PI / 2), [sd * W, 0.33 + i * 0.1, z], [0, 0, (-sd * Math.PI) / 2])
    k.add('dark', rbox(0.014, 0.02, bz - tz - 0.04, 0.004), [sd * (W + 0.004), 0.3, (tz + bz) / 2])
    k.add('black', rbox(0.18, 0.18, 0.012, 0.012), [sd * 0.175, 0.78, tz - 0.001])
    for (let i = -2; i <= 2; i++) k.add('chrome', new CylinderGeometry(0.006, 0.006, 0.17, 8), [sd * 0.175 + i * 0.035, 0.78, tz - 0.012])
    for (const y of [0.42, 0.88]) k.add('dark', rbox(0.05, 0.03, 0.016, 0.005), [sd * 0.345, y, tz - 0.004])
    lamp(k, 'tail', -1, sd * 0.33, 0.33, tz, 0.06, 0.07)
  }
  k.add('dark', box(0.006, 0.66, 0.004), [0, 0.62, tz - 0.002]); k.add('chrome', rbox(0.022, 0.17, 0.024, 0.006), [0.04, 0.58, tz - 0.014])
  k.add('dark', rbox(W * 2 - 0.08, 0.02, bz - tz - 0.08, 0.008), [0, yt + 0.004, (tz + bz) / 2])
  for (let i = 0; i < 6; i++) k.add('paint', rbox(W * 2 - 0.12, 0.014, 0.02, 0.005), [0, yt + 0.018, tz + 0.14 + i * 0.22])
  k.add('chrome', rbox(0.2, 0.05, 0.2, 0.012), [0, yt + 0.035, -0.2])
  bumper(k, -1, tz, 0.215, W * 2, 'black', 0.06, 0.1); plate(k, -1, 0.33, tz - 0.004)
  grab(k, [0.36, 0.6, tz - 0.014], 0.2)
  grille(k, 0.35, 1.012, 0.3, 0.1, 5); handle(k, 1, W, -0.9, 0.6)
  RAIL(k, 1.8)
}
