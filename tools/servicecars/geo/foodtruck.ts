import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { truckCab } from './hauler'
import { SIDES, band, box, bumper, grab, lamp, plate, rbox, shell, sideWindow, tube } from './svckit'

// The food truck that stands at the raceway, the drag strip, the derby and the Car Meet: a bonneted
// cab and a tall kitchen with its hatch open on the +x side (a real opening, the kitchen's shelves
// and range hood behind it), a striped awning over a steel counter, vents on the roof, gas bottles
// and a door at the back. Its name and menu are the place's own signs (shared/FoodTruck).
// Our own drawing.

export const FOODTRUCK = { len: 2, wid: 0.76, wheel: 0.165 }

export function foodtruckGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = FOODTRUCK.wheel, wz = FOODTRUCK.len * 0.33
  const W = 0.38, C = 0.35, fz = 1, tz = -1, bz = 0.38, yb = 0.27, yt = 1.06

  truckCab(k, h, { bz, fz, wz, r, C })

  // The kitchen: closed on the far side, open down the +x side between z a and b, y c to d.
  const a = -0.82, b = 0.14, c = 0.58, d = 0.9, inn = W - 0.24
  shell(k, 'paint', { z0: tz, z1: bz, w: W, yb, yt: c, r: 0.02, wheels: [-wz], rw: r })
  const wall = (x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, part: 'paint' | 'chrome' | 'black' = 'paint') => k.add(part, box(x1 - x0, y1 - y0, z1 - z0), [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2])
  const e = 0.02
  wall(-W, inn, c - e, yt, tz, bz)
  k.add('paint', rbox(W - inn + 0.04, yt - c + 0.04, a - tz, 0.018), [(W + inn - 0.04) / 2, (yt + c - 0.04) / 2, (tz + a) / 2])
  k.add('paint', rbox(W - inn + 0.04, yt - c + 0.04, bz - b, 0.018), [(W + inn - 0.04) / 2, (yt + c - 0.04) / 2, (b + bz) / 2])
  wall(inn - 0.02, W, d, yt, a - 0.01, b + 0.01)
  // Its frame, and what's inside: a lit back wall, shelves of jars and boxes, the hood over a hot plate.
  for (const y of [c, d]) k.add('chrome', rbox(0.016, 0.018, b - a + 0.03, 0.005), [W + 0.002, y, (a + b) / 2])
  for (const z of [a, b]) k.add('chrome', rbox(0.016, d - c + 0.03, 0.018, 0.005), [W + 0.002, (c + d) / 2, z])
  k.add('cream', box(0.006, d - c, b - a), [inn + 0.004, (c + d) / 2, (a + b) / 2])
  k.add('lamp', rbox(0.03, 0.012, b - a - 0.2, 0.004), [W - 0.1, d - 0.007, (a + b) / 2])
  wall(inn, W - 0.02, c, c + 0.012, a, b, 'chrome')
  for (const y of [0.72, 0.8]) k.add('wood', box(0.07, 0.008, 0.48), [inn + 0.036, y, -0.54])
  const goods = ['stripe', 'amber', 'tail', 'paint', 'cream', 'dark'] as const
  for (let i = 0; i < 9; i++) for (const [j, y] of [0.724, 0.804].entries()) {
    const part = goods[(i * 5 + j * 3) % goods.length], z = -0.75 + i * 0.052
    if ((i + j) % 3 === 0) k.add(part, rbox(0.04, 0.042, 0.042, 0.004), [inn + 0.036, y + 0.021, z])
    else k.add(part, new CylinderGeometry(0.015, 0.017, 0.046, 10), [inn + 0.036, y + 0.023, z])
  }
  k.add('chrome', rbox(0.13, 0.07, 0.3, 0.012), [inn + 0.07, d - 0.04, -0.08])
  k.add('black', rbox(0.13, 0.05, 0.28, 0.008), [inn + 0.07, c + 0.03, -0.08])
  for (const z of [-0.15, -0.02]) k.add('chrome', new CylinderGeometry(0.036, 0.032, 0.03, 14), [inn + 0.07, c + 0.068, z])
  // The counter and what stands on it.
  k.add('chrome', rbox(0.13, 0.018, b - a + 0.06, 0.007), [W + 0.055, c - 0.004, (a + b) / 2])
  for (const z of [a + 0.1, (a + b) / 2, b - 0.1]) tube(k, 'chrome', [[W, c - 0.1, z], [W + 0.09, c - 0.014, z]], 0.006, 2, 6)
  for (const [part, z] of [['tail', -0.68], ['amber', -0.64]] as const) {
    k.add(part, new CylinderGeometry(0.014, 0.016, 0.05, 10), [W + 0.07, c + 0.03, z])
    k.add(part, new CylinderGeometry(0.002, 0.01, 0.018, 8), [W + 0.07, c + 0.064, z])
  }
  k.add('cream', rbox(0.045, 0.045, 0.06, 0.006), [W + 0.07, c + 0.028, -0.54])
  k.add('stripe', rbox(0.047, 0.012, 0.062, 0.004), [W + 0.07, c + 0.022, -0.54])
  // The awning: stripes of cloth on two arms, a scalloped edge.
  const n = 8, len = b - a + 0.08, tip = -0.32
  for (let i = 0; i < n; i++) {
    const z = a - 0.04 + (len * (i + 0.5)) / n, part = i % 2 ? 'cream' : 'stripe', w = len / n
    k.add(part, box(0.3, 0.008, w), [W + 0.142, 0.93, z], [0, 0, tip])
    k.add(part, new CylinderGeometry(w / 2, w / 2, 0.006, 16, 1, false, 0, Math.PI), [W + 0.285, 0.884, z], [0, 0, -Math.PI / 2])
  }
  for (const z of [a - 0.03, b + 0.03]) tube(k, 'chrome', [[W, 0.74, z], [W + 0.25, 0.894, z]], 0.006, 2, 6)

  // The sides and the back.
  for (const sd of SIDES) {
    band(k, 'stripe', sd, W, tz + 0.01, bz - 0.01, 0.4, 0.45)
    band(k, 'stripe', sd, W, tz + 0.01, bz - 0.01, 0.375, 0.385)
    k.add('dark', rbox(0.014, 0.014, bz - tz - 0.04, 0.004), [sd * (W + 0.005), 0.31, (tz + bz) / 2])
    for (const z of [tz + 0.05, bz - 0.05]) lamp(k, 'amber', 1, sd * (W + 0.006), 1.02, z, 0.02, 0.016)
    grab(k, [sd * 0.33, 0.62, tz - 0.015], 0.2)
    lamp(k, 'tail', -1, sd * 0.335, 0.41, tz, 0.045, 0.1)
    lamp(k, 'amber', -1, sd * 0.335, 0.325, tz, 0.045, 0.03)
  }
  sideWindow(k, -1, W, -0.1, 0.76, 0.34, 0.2)
  k.add('black', box(0.006, 0.2, 0.012), [-W - 0.009, 0.76, -0.1])
  for (let i = 0; i < 6; i++) k.add('black', box(0.004, 0.008, 0.2), [-W - 0.002, 0.68 + i * 0.03, -0.68])
  k.add('dark', rbox(0.34, 0.68, 0.01, 0.01), [0.08, 0.66, tz - 0.001])
  k.add('paint', rbox(0.326, 0.666, 0.012, 0.008), [0.08, 0.66, tz - 0.004])
  k.add('black', rbox(0.2, 0.2, 0.012, 0.01), [0.08, 0.84, tz - 0.007])
  k.add('glass', box(0.18, 0.18, 0.006), [0.08, 0.84, tz - 0.012])
  k.add('chrome', rbox(0.014, 0.1, 0.02, 0.005), [-0.05, 0.62, tz - 0.018])
  bumper(k, -1, tz, 0.215, W * 2, 'black', 0.05, 0.09)
  k.add('dark', rbox(0.4, 0.012, 0.12, 0.004), [0.08, 0.246, tz - 0.05])
  plate(k, -1, 0.31, tz - 0.004)
  for (const x of [-0.24, -0.15]) {
    k.add('chrome', new CylinderGeometry(0.04, 0.04, 0.17, 16), [x, 0.345, tz - 0.05])
    k.add('chrome', new SphereGeometry(0.04, 16, 6, 0, Math.PI * 2, 0, Math.PI / 2), [x, 0.43, tz - 0.05], [0, 0, 0], [1, 0.5, 1])
    k.add('black', new CylinderGeometry(0.012, 0.014, 0.025, 10), [x, 0.458, tz - 0.05])
  }
  k.add('black', rbox(0.2, 0.014, 0.012, 0.004), [-0.195, 0.38, tz - 0.092])

  // The roof: a pale lid with ribs, two vents, a stack.
  k.add('cream', rbox(W * 2 + 0.03, 0.035, bz - tz + 0.03, 0.014), [0, yt + 0.008, (tz + bz) / 2])
  for (let i = 0; i < 6; i++) k.add('cream', rbox(W * 2 - 0.06, 0.012, 0.016, 0.005), [0, yt + 0.028, tz + 0.14 + i * 0.22])
  k.add('chrome', new CylinderGeometry(0.05, 0.06, 0.05, 20), [-0.2, yt + 0.045, -0.1])
  k.add('chrome', new SphereGeometry(0.066, 18, 8, 0, Math.PI * 2, 0, Math.PI / 2), [-0.2, yt + 0.065, -0.1], [0, 0, 0], [1, 0.7, 1])
  k.add('chrome', rbox(0.18, 0.06, 0.2, 0.015), [-0.2, yt + 0.05, -0.62])
  k.add('black', box(0.13, 0.002, 0.15), [-0.2, yt + 0.0815, -0.62])
  for (let i = 0; i < 5; i++) k.add('chrome', box(0.13, 0.006, 0.006), [-0.2, yt + 0.083, -0.68 + i * 0.03])
  for (const sd of SIDES) k.add('black', box(0.05, 0.05, 1.8), [sd * 0.2, 0.235, 0])
}
