import { CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { body, rr, roundLamp } from '../rollCars/kit'
import { SIDES, band, box, bumper, grille, lamp, plate, rbox, seam, shell, tube, wipers, type V3 } from './svckit'

// Port Sol's open-top bus and its tuk-tuks (shared/IslandTraffic, client/IslandLife). Our own
// drawings; seats, floors and canopies stand where IslandTraffic.SEATS puts the driver.

// A striped canopy with a scalloped edge: half width w, z0..z1, its edge at y, a low crown.
function canopy(k: Kit, w: number, z0: number, z1: number, y: number, crown: number, n: number) {
  const long = z1 - z0
  for (let i = 0; i < n; i++) {
    const a = -w + (2 * w * i) / n, b = a + (2 * w) / n, h = (x: number) => y + crown * (1 - (x / w) ** 2)
    const run = b - a, rise = h(b) - h(a)
    k.add(i % 2 ? 'paint' : 'cream', box(Math.hypot(run, rise) + 0.002, 0.014, long), [(a + b) / 2, (h(a) + h(b)) / 2, (z0 + z1) / 2], [0, 0, Math.atan2(rise, run)])
  }
  const c = Math.max(4, Math.round(long / 0.09)), cw = long / c, m = Math.round((2 * w) / 0.08), mw = (2 * w) / m
  for (const sd of SIDES) for (let i = 0; i < c; i++) k.add(i % 2 ? 'paint' : 'cream', new CylinderGeometry(cw / 2, cw / 2, 0.008, 12, 1, false, 0, Math.PI), [sd * w, y - 0.004, z0 + cw * (i + 0.5)], [0, 0, -Math.PI / 2])
  for (const z of [z0, z1]) for (let i = 0; i < m; i++) k.add(i % 2 ? 'paint' : 'cream', new CylinderGeometry(mw / 2, mw / 2, 0.008, 12, 1, false, -Math.PI / 2, Math.PI), [-w + mw * (i + 0.5), y + crown * (1 - ((-w + mw * (i + 0.5)) / w) ** 2) - 0.006, z], [Math.PI / 2, 0, 0])
}

// A steering wheel on its column, tipped back.
function helm(k: Kit, x: number, y: number, z: number, r: number, tilt: number) {
  k.add('black', new TorusGeometry(r, r * 0.12, 8, 26), [x, y, z], [-tilt, 0, 0])
  for (const a of [0, 2.1, 4.2]) k.add('chrome', box(r * 0.12, r, 0.008), [x - Math.sin(a) * r * 0.5, y + Math.cos(a) * r * 0.5 * Math.cos(tilt), z - Math.cos(a) * r * 0.5 * Math.sin(tilt)], [-tilt, 0, a])
  tube(k, 'black', [[x, y, z], [x, y - 0.1 * Math.sin(tilt) - 0.04, z + 0.12 * Math.cos(tilt)]], 0.012, 2, 8)
}

// The bus: 23 long. A rounded nose, open sides over a planked floor, five slatted benches.
export const ISLANDBUS = { len: 1.97, wid: 0.71, wheel: 0.145 }
export function islandbusGeo(k: Kit, _fit: ExoticFit, _h: ExoticHelpers) {
  const r = ISLANDBUS.wheel, wz = ISLANDBUS.len * 0.33, W = 0.36, tz = -0.99, nz = 0.96, fz = 1.17
  shell(k, 'paint', { z0: tz, z1: nz + 0.02, w: W, yb: 0.15, yt: 0.405, r: 0.025, wheels: [-wz, wz], rw: r })
  body(k, [rr(nz - 0.03, W, 0.15, 0.49, 0.03, 0.05), rr(1.06, W - 0.012, 0.15, 0.475, 0.03, 0.07), rr(1.13, W - 0.045, 0.16, 0.44, 0.04, 0.08), rr(fz, W - 0.1, 0.18, 0.39, 0.04, 0.08)])
  k.add('wood', box(W * 2 - 0.05, 0.02, nz - tz - 0.06), [0, 0.403, (tz + nz) / 2 - 0.02])
  for (let i = -4; i <= 4; i++) k.add('black', box(0.003, 0.003, nz - tz - 0.08), [i * 0.07, 0.4135, (tz + nz) / 2 - 0.02])
  for (const sd of SIDES) {
    band(k, 'cream', sd, W, tz + 0.02, nz, 0.33, 0.375); band(k, 'cream', sd, W, tz + 0.02, nz, 0.305, 0.312)
    k.add('chrome', rbox(0.014, 0.016, nz - tz - 0.02, 0.005), [sd * (W + 0.002), 0.4, (tz + nz) / 2])
    k.add('black', rbox(0.05, 0.014, 0.9, 0.005), [sd * (W + 0.012), 0.165, 0])
    // Posts, the waist rail (open by the door), knee boards.
    for (const z of [0.7, 0.24, -0.26, -0.62, -0.95]) k.add('cream', new CylinderGeometry(0.0115, 0.0115, 0.52, 12), [sd * (W - 0.018), 0.66, z])
    k.add('chrome', new CylinderGeometry(0.008, 0.008, 1.19, 8), [sd * (W - 0.018), 0.575, -0.355], [Math.PI / 2, 0, 0])
    k.add('paint', rbox(0.014, 0.09, 1.19, 0.005), [sd * (W - 0.012), 0.455, -0.355])
    roundLamp(k, sd * 0.215, 0.31, fz - 0.002, 0.045, 1)
    lamp(k, 'amber', 1, sd * 0.215, 0.235, fz - 0.002, 0.06, 0.018)
    lamp(k, 'tail', -1, sd * 0.3, 0.33, tz, 0.07, 0.05); lamp(k, 'amber', -1, sd * 0.3, 0.265, tz, 0.07, 0.02)
    tube(k, 'chrome', [[sd * 0.34, 0.6, 0.955], [sd * 0.42, 0.63, 0.98], [sd * 0.43, 0.66, 0.98]], 0.006, 8, 6); k.add('black', rbox(0.05, 0.08, 0.018, 0.008), [sd * 0.44, 0.68, 0.98])
    // The windscreen's posts, up to the canopy.
    tube(k, 'black', [[sd * 0.325, 0.47, 0.985], [sd * 0.315, 0.92, 0.84]], 0.013, 2, 8)
  }
  const rake = Math.atan2(0.145, 0.45)
  k.add('glass', box(0.6, 0.3, 0.006), [0, 0.635, 0.932], [-rake, 0, 0])
  for (const [y, z] of [[0.785, 0.884], [0.485, 0.98]]) k.add('black', rbox(0.64, 0.018, 0.018, 0.005), [0, y, z], [-rake, 0, 0])
  wipers(k, 0.93, 0.635, 0.6, 0.3, rake)
  grille(k, 0.3, fz - 0.002, 0.28, 0.12, 5); bumper(k, 1, fz - 0.03, 0.18, W * 2 - 0.03, 'chrome', 0.05, 0.06); plate(k, 1, 0.18, fz + 0.025)
  bumper(k, -1, tz, 0.18, W * 2 - 0.02, 'chrome', 0.05, 0.05); plate(k, -1, 0.27, tz - 0.004)
  seam(k, 1, W, 0.72, 0.17, 0.72, 0.39); seam(k, 1, W, 0.45, 0.17, 0.45, 0.39)
  // The driver's place: the dash, wheel and seat.
  k.add('dark', rbox(W * 2 - 0.07, 0.08, 0.08, 0.02), [0, 0.475, 0.9]); k.add('display', box(0.07, 0.03, 0.004), [-0.16, 0.5, 0.858], [-0.4, 0, 0])
  helm(k, -0.16, 0.545, 0.84, 0.066, 0.95)
  k.add('seat', rbox(0.17, 0.05, 0.16, 0.02), [-0.16, 0.445, 0.76]); k.add('seat', rbox(0.17, 0.17, 0.04, 0.018), [-0.16, 0.535, 0.675], [-0.1, 0, 0])
  for (let q = 0; q < 5; q++) {
    const z = 0.5 - q * 0.305
    for (let i = 0; i < 3; i++) k.add('wood', rbox(W * 2 - 0.14, 0.016, 0.038, 0.005), [0, 0.468, z - 0.043 + i * 0.043])
    for (let i = 0; i < 3; i++) k.add('wood', rbox(W * 2 - 0.14, 0.036, 0.014, 0.005), [0, 0.51 + i * 0.045, z - 0.076 - i * 0.004])
    for (const x of [-0.24, 0, 0.24]) { k.add('chrome', rbox(0.012, 0.06, 0.1, 0.004), [x, 0.434, z]); k.add('chrome', rbox(0.012, 0.16, 0.01, 0.003), [x, 0.545, z - 0.086]) }
  }
  k.add('paint', rbox(W * 2 - 0.02, 0.17, 0.02, 0.008), [0, 0.485, tz + 0.012])
  k.add('chrome', new CylinderGeometry(0.008, 0.008, W * 2 - 0.05, 8), [0, 0.6, -0.95], [0, 0, Math.PI / 2])
  for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.008, 0.008, 1.76, 8), [sd * (W - 0.018), 0.915, -0.1], [Math.PI / 2, 0, 0])
  canopy(k, 0.385, -0.97, 0.86, 0.925, 0.035, 9)
  for (const z of [-0.3, 0.25]) k.add('cream', new SphereGeometry(0.028, 14, 8), [0, 0.885, z])
}

// The tuk-tuk: 9 long, three wheels of its own (moon discs), a handlebar, a bench behind.
export const TUKTUK = { len: 0.82, wid: 0.44, wheel: 0.095 }
export function tuktukGeo(k: Kit, _fit: ExoticFit, _h: ExoticHelpers) {
  const r = 0.095, W = 0.212
  const wheel = (x: number, z: number) => {
    const h = 0.032, turn: V3 = [0, 0, Math.PI / 2]
    k.add('black', new LatheGeometry([[0.6, 0.8], [0.8, 1], [0.93, 0.95], [1, 0.6], [1, -0.6], [0.93, -0.95], [0.8, -1], [0.6, -0.8]].map(([a, b]) => new Vector2(r * a, -h * b)), 26).rotateZ(Math.PI / 2), [x, r, z])
    k.add('chrome', new CylinderGeometry(r * 0.64, r * 0.64, h * 1.7, 24), [x, r, z], turn)
    for (const sd of SIDES) { k.add('chrome', new SphereGeometry(r * 0.5, 20, 6, 0, Math.PI * 2, 0, Math.PI / 2), [x + sd * h * 0.8, r, z], [0, 0, (-sd * Math.PI) / 2], [1, 0.35, 1]); k.add('cream', new TorusGeometry(r * 0.75, 0.005, 5, 24), [x + sd * h * 0.97, r, z], [0, Math.PI / 2, 0]) }
  }
  const arch = (x: number, z: number, wide: number, part: 'paint' | 'dark') => { const t = 0.012, g = new TorusGeometry(r * 1.24, t, 8, 20, Math.PI * 0.9); g.rotateZ(Math.PI * 0.05); g.rotateY(-Math.PI / 2); k.add(part, g, [x, r, z], [0, 0, 0], [wide / (2 * t), 1, 1]) }
  wheel(0, 0.33); arch(0, 0.33, 0.1, 'paint'); for (const sd of SIDES) { wheel(sd * 0.185, -0.27); arch(sd * 0.185, -0.27, 0.075, 'paint') }
  // Floor, the tub round the bench, the engine lid behind.
  k.add('black', rbox(0.4, 0.024, 0.58, 0.008), [0, 0.142, -0.1])
  k.add('black', new CylinderGeometry(0.012, 0.012, 0.34, 10), [0, r, -0.27], [0, 0, Math.PI / 2])
  body(k, [rr(-0.415, 0.19, 0.2, 0.36, 0.03, 0.03), rr(-0.39, W, 0.18, 0.375, 0.03, 0.03), rr(-0.345, W, 0.17, 0.375, 0.02, 0.02)])
  for (const sd of SIDES) {
    k.add('paint', rbox(0.018, 0.13, 0.62, 0.008), [sd * W, 0.21, -0.08]); k.add('paint', rbox(0.018, 0.14, 0.2, 0.008), [sd * W, 0.33, -0.28])
    k.add('cream', box(0.004, 0.024, 0.6), [sd * (W + 0.01), 0.235, -0.08]); k.add('chrome', rbox(0.022, 0.012, 0.62, 0.005), [sd * W, 0.277, -0.08])
    tube(k, 'chrome', [[sd * W, 0.28, 0.2], [sd * W, 0.36, 0.15], [sd * W, 0.375, 0], [sd * W, 0.405, -0.19], [sd * W, 0.4, -0.36]], 0.008, 26, 7)
    for (const z of [0.03, -0.385]) k.add('black', new CylinderGeometry(0.009, 0.009, 0.425, 10), [sd * (W - 0.012), 0.48, z])
    tube(k, 'black', [[sd * 0.125, 0.385, 0.225], [sd * 0.142, 0.54, 0.193], [sd * 0.16, 0.695, 0.15]], 0.009, 8, 8)
    lamp(k, 'tail', -1, sd * 0.145, 0.3, -0.415, 0.05, 0.03); lamp(k, 'amber', -1, sd * 0.145, 0.262, -0.415, 0.05, 0.014)
    tube(k, 'chrome', [[sd * 0.14, 0.52, 0.2], [sd * 0.2, 0.545, 0.225]], 0.005, 2, 6); k.add('black', rbox(0.045, 0.034, 0.012, 0.006), [sd * 0.21, 0.55, 0.226])
    // The handlebar's grip and its fork leg.
    k.add('black', new CylinderGeometry(0.0125, 0.0125, 0.05, 12), [sd * 0.1, 0.4, 0.155], [0, 0, Math.PI / 2])
    tube(k, 'chrome', [[sd * 0.045, r, 0.33], [sd * 0.045, 0.2, 0.3], [sd * 0.03, 0.29, 0.255]], 0.009, 8, 8)
  }
  k.add('chrome', new CylinderGeometry(0.007, 0.007, 0.2, 10), [0, 0.4, 0.155], [0, 0, Math.PI / 2]); tube(k, 'black', [[0, 0.4, 0.155], [0, 0.3, 0.22]], 0.011, 2, 8)
  // The nose: a rounded cowl with its lamp and badge, the windscreen over it.
  body(k, [rr(0.17, 0.135, 0.15, 0.36, 0.02, 0.04), rr(0.22, 0.135, 0.17, 0.385, 0.02, 0.05), rr(0.27, 0.118, 0.215, 0.365, 0.03, 0.06), rr(0.3, 0.085, 0.25, 0.33, 0.03, 0.035)])
  roundLamp(k, 0, 0.297, 0.302, 0.036, 1); for (const sd of SIDES) lamp(k, 'amber', 1, sd * 0.1, 0.3, 0.278, 0.022, 0.022)
  const rake = 0.24
  k.add('glass', box(0.275, 0.28, 0.005), [0, 0.54, 0.188], [-rake, 0, 0]); for (const [y, z] of [[0.68, 0.154], [0.4, 0.222]]) k.add('black', rbox(0.29, 0.014, 0.014, 0.004), [0, y, z], [-rake, 0, 0])
  // The driver's saddle, the bench and its back.
  k.add('dark', rbox(0.13, 0.12, 0.13, 0.012), [0, 0.205, 0.02]); k.add('seat', rbox(0.15, 0.034, 0.15, 0.015), [0, 0.275, 0.02])
  k.add('dark', rbox(0.38, 0.08, 0.13, 0.01), [0, 0.19, -0.27]); k.add('seat', rbox(0.385, 0.045, 0.165, 0.018), [0, 0.25, -0.265])
  for (let i = 0; i < 5; i++) k.add('seat', rbox(0.074, 0.13, 0.034, 0.014), [-0.154 + i * 0.077, 0.335, -0.352], [-0.12, 0, 0])
  bumper(k, -1, -0.415, 0.17, 0.4, 'chrome', 0.024, 0.03); plate(k, -1, 0.225, -0.417)
  for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.008, 0.008, 0.58, 8), [sd * (W + 0.0), 0.692, -0.11], [Math.PI / 2, 0, 0])
  canopy(k, 0.232, -0.445, 0.215, 0.695, 0.03, 7)
}
