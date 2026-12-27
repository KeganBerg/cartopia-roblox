import { CylinderGeometry, SphereGeometry, TorusGeometry, type BufferGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { beam, body, canopy, lampPod, rr } from '../rollCars/kit'
import { quarter } from './fifties'
import { SIDES, box, rbox, tube, type V3 } from './svckit'

// The working vehicles of 1955 Velora (shared/PastLife), all round-shouldered and separate-fendered:
//   pickup    a farm pickup: a wooden bed between bulging fenders, hay and milk cans aboard
//   milkvan   the dairy's round-topped delivery van, bottles in crates behind its open door
//   truck     a heavy truck with a canvas cover over hoops: big enough to hide a car in, which is
//             just what the thief of 1955 does
// Our own drawings.

export const PICKUP55 = { len: 1.36, wid: 0.74, wheel: 0.145 }
export const MILKVAN55 = { len: 1.34, wid: 0.72, wheel: 0.14 }
export const TRUCK55 = { len: 1.8, wid: 0.8, wheel: 0.17 }

// A round fender over a wheel: a fat arch in paint, a black well inside it. x is the wheel's
// middle, z its axle, r its radius; w how wide the fender is.
function fender(k: Kit, part: Part, x: number, z: number, r: number, w: number, from = -0.12, to = Math.PI + 0.12) {
  const R = r * 1.2
  const t = r * 0.3
  for (const sd of SIDES) {
    const g = new TorusGeometry(R, t, 10, 26, to - from)
    g.rotateZ(from)
    g.rotateY(-Math.PI / 2)
    k.add(part, g, [sd * x, r, z], [0, 0, 0], [w / (2 * t), 1, 1])
    // Rounded over on its outer edge, closed against the body inside.
    k.add('black', new CylinderGeometry(R * 0.98, R * 0.98, 0.02, 26), [sd * (x - w / 2 + 0.03), r, z], [0, 0, Math.PI / 2])
  }
}

// The face they share: an upright rounded nose with bars across it, and round lamps standing in
// pods on the front fenders.
function face(k: Kit, z: number, y0: number, y1: number, w: number, lampX: number, lampY: number, lampZ: number, lr: number, bars: number, bar: Part = 'chrome') {
  k.add('black', rbox(w, y1 - y0, 0.02, 0.05), [0, (y0 + y1) / 2, z])
  for (let i = 0; i < bars; i++) {
    const t = (i + 0.5) / bars
    const y = y0 + (y1 - y0) * t
    const half = (w / 2) * (0.8 + 0.2 * Math.sin(t * Math.PI))
    tube(k, bar, [[-half, y, z - 0.006], [-half * 0.5, y, z + 0.016], [0, y, z + 0.022], [half * 0.5, y, z + 0.016], [half, y, z - 0.006]], (y1 - y0) / bars / 3.1, 16, 6)
  }
  for (const sd of SIDES) {
    k.add('paint', new SphereGeometry(lr * 1.35, 18, 14), [sd * lampX, lampY, lampZ - lr * 1.3], [0, 0, 0], [1, 1, 1.4])
    k.add('chrome', new TorusGeometry(lr * 1.12, lr * 0.2, 8, 24), [sd * lampX, lampY, lampZ + lr * 0.62])
    lampPod(k, sd * lampX, lampY, lampZ + lr * 0.64, lr, 1)
    k.add('amber', new SphereGeometry(lr * 0.4, 12, 8), [sd * lampX, lampY + lr * 1.45, lampZ - lr * 0.6], [0, 0, 0], [1, 0.8, 1.5])
  }
}

function plainBumper(k: Kit, dir: 1 | -1, z: number, y: number, half: number, part: Part = 'chrome') {
  tube(k, part, [[-half, y, z - dir * 0.07], [-half * 0.86, y, z + dir * 0.004], [0, y, z + dir * 0.024], [half * 0.86, y, z + dir * 0.004], [half, y, z - dir * 0.07]], 0.024, 24, 8)
  for (const sd of SIDES) k.add(part, rbox(0.03, 0.08, 0.026, 0.01), [sd * half * 0.42, y + 0.008, z + dir * 0.036])
  k.add('chrome', rbox(0.126, 0.05, 0.006, 0.006), [0, y + 0.004, z + dir * 0.05])
  k.add('amber', box(0.112, 0.038, 0.004), [0, y + 0.004, z + dir * 0.054])
  for (let i = -2; i <= 2; i++) k.add('black', box(0.011, 0.02, 0.002), [i * 0.02, y + 0.004, z + dir * 0.0565])
}

// A cab: rounded sides under a glass house with a painted roof, a bench, a wheel and mirrors.
function cab(k: Kit, h: ExoticHelpers, o: { z0: number; z1: number; w: number; y0: number; belt: number; top: number; roof?: Part }) {
  const S = body(k, [
    rr(o.z0, o.w - 0.03, o.y0 + 0.02, o.belt - 0.01, 0.03, 0.04),
    rr(o.z0 + 0.04, o.w, o.y0, o.belt, 0.03, 0.03),
    rr((o.z0 + o.z1) / 2, o.w + 0.004, o.y0, o.belt, 0.03, 0.03),
    rr(o.z1, o.w - 0.012, o.y0, o.belt, 0.03, 0.03),
  ])
  const g = (z: number, wb: number, wr: number, y: number) => glassRing(z, o.w - wb, o.belt - 0.006, o.w - wr, y, true)
  const H = o.top - o.belt
  const glass = new Loft([
    g(o.z1 - 0.01, 0.05, 0.07, o.belt + 0.012),
    g(o.z1 - 0.045, 0.035, 0.07, o.belt + H * 0.55),
    g(o.z1 - 0.09, 0.03, 0.072, o.belt + H * 0.92),
    g((o.z0 + o.z1) / 2, 0.03, 0.074, o.top),
    g(o.z0 + 0.07, 0.03, 0.074, o.belt + H * 0.97),
    g(o.z0 + 0.03, 0.036, 0.078, o.belt + H * 0.8),
    g(o.z0 + 0.012, 0.05, 0.09, o.belt + 0.02),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const roof = o.roof ?? 'paint'
  canopy(k, h, glass, { roof: [o.z1 - 0.09, o.z0 + 0.04], pillar: [o.z1 - 0.012, o.z1 - 0.09], belt: [o.z1 - 0.02, o.z0 + 0.03], roofPart: roof })
  for (const sd of SIDES) {
    quarter(k, glass, roof, sd, o.z0 + 0.1, o.z0 + 0.045, o.z0 + 0.08, o.z0 + 0.025)
    // Door: its two cuts, handle, and the mirror on its arm.
    for (const z of [o.z1 - 0.03, o.z0 + 0.075]) S.wall('dark', plane(0.0045, o.belt - o.y0 - 0.05), sd, z, (o.belt + o.y0) / 2, 0.0035)
    S.wall('chrome', rbox(0.05, 0.011, 0.012, 0.004), sd, o.z0 + 0.115, o.belt - 0.05, 0.008)
    tube(k, 'chrome', [[sd * (o.w - 0.01), o.belt - 0.01, o.z1 - 0.04], [sd * (o.w + 0.05), o.belt + 0.05, o.z1 - 0.03], [sd * (o.w + 0.062), o.belt + 0.075, o.z1 - 0.03]], 0.0045, 10, 6)
    k.add('chrome', new SphereGeometry(0.03, 14, 10), [sd * (o.w + 0.062), o.belt + 0.09, o.z1 - 0.03], [0, 0, 0], [1, 1, 0.45])
    k.add('glass', disc(0.024, 14), [sd * (o.w + 0.062), o.belt + 0.09, o.z1 - 0.0445], [0, Math.PI, 0])
  }
  h.bar(k, 'black', [0, o.belt + 0.012, o.z1 - 0.01], [0, o.belt + H * 0.92, o.z1 - 0.088], 0.008)
  const sy = o.belt - 0.09
  k.add('seat', rbox(o.w * 1.6, 0.05, 0.14, 0.018), [0, sy, o.z0 + 0.13])
  k.add('seat', rbox(o.w * 1.6, 0.16, 0.04, 0.018), [0, sy + 0.09, o.z0 + 0.065], [-0.1, 0, 0])
  k.add('dash', rbox(o.w * 1.7, 0.05, 0.05, 0.016), [0, o.belt - 0.012, o.z1 - 0.06])
  h.steering(k, 0.14, o.belt + 0.03, o.z1 - 0.12)
  return { S, roofY: glass.near((o.z0 + o.z1) / 2).pts[4][1] + 0.009 }
}

// A hood: narrow, crowned, tapering to the nose, with a chrome strip and louvres down its sides.
function hood(k: Kit, o: { z0: number; z1: number; w0: number; w1: number; y0: number; back: number; nose: number }) {
  const m = (t: number) => o.z0 + (o.z1 - o.z0) * t
  const S = body(k, [
    rr(o.z0, o.w0, o.y0, o.back, 0.02, 0.09),
    rr(m(0.4), o.w0 + (o.w1 - o.w0) * 0.35, o.y0, o.back + (o.nose - o.back) * 0.2, 0.02, 0.09),
    rr(m(0.78), o.w0 + (o.w1 - o.w0) * 0.8, o.y0, o.back + (o.nose - o.back) * 0.62, 0.02, 0.085),
    rr(m(0.94), o.w1, o.y0, o.nose, 0.03, 0.08),
    rr(o.z1, o.w1 - 0.035, o.y0 + 0.02, o.nose - 0.045, 0.03, 0.07),
  ])
  for (let i = 0; i < 7; i++) {
    const a = m(0.04 + i * 0.125), b = m(0.04 + (i + 1) * 0.125)
    beam(k, 'chrome', [0, S.y(0, a) + 0.004, a], [0, S.y(0, b) + 0.004, b], 0.011, 0.008)
  }
  for (const sd of SIDES) for (let i = 0; i < 5; i++) S.wall('dark', rbox(0.01, 0.055, 0.006, 0.003), sd, m(0.2 + i * 0.09), (o.y0 + o.back) / 2 + 0.05, 0.002)
  return S
}

// One bale of hay: a straw block with two strings round it.
function bale(k: Kit, x: number, y: number, z: number, turn = 0) {
  k.add('waffle', rbox(0.2, 0.1, 0.13, 0.014), [x, y, z], [0, turn, 0])
  for (const d of [-0.05, 0.05]) k.add('wood', box(0.007, 0.104, 0.134), [x + Math.cos(turn) * d, y, z - Math.sin(turn) * d], [0, turn, 0])
}

// A milk can: a steel body with a shoulder, a neck and a lid with two ears.
function can(k: Kit, x: number, y: number, z: number, s = 1) {
  k.add('chrome', new CylinderGeometry(0.04 * s, 0.042 * s, 0.09 * s, 18), [x, y + 0.045 * s, z])
  k.add('chrome', new CylinderGeometry(0.024 * s, 0.04 * s, 0.026 * s, 18), [x, y + 0.103 * s, z])
  k.add('chrome', new CylinderGeometry(0.031 * s, 0.027 * s, 0.02 * s, 18), [x, y + 0.126 * s, z])
  for (const sd of SIDES) k.add('dark', new TorusGeometry(0.013 * s, 0.0035 * s, 5, 12), [x + sd * 0.043 * s, y + 0.09 * s, z])
}

export function pickup55Geo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = PICKUP55.wheel
  const wz = PICKUP55.len * 0.33
  const fz = 0.68
  const tz = -0.72
  const wx = PICKUP55.wid / 2 - 0.02
  k.add('black', rbox(0.5, 0.06, fz - tz - 0.06, 0.012), [0, 0.15, (fz + tz) / 2])
  hood(k, { z0: 0.24, z1: fz, w0: 0.25, w1: 0.2, y0: 0.15, back: 0.42, nose: 0.39 })
  cab(k, h, { z0: -0.1, z1: 0.27, w: 0.33, y0: 0.15, belt: 0.41, top: 0.62 })
  fender(k, 'paint', wx - 0.01, wz, r, 0.2)
  fender(k, 'paint', wx - 0.01, -wz, r, 0.19)
  face(k, fz - 0.004, 0.2, 0.345, 0.3, 0.3, 0.32, fz - 0.05, 0.044, 5)
  // Bow-shaped chrome badge on the hood's lip.
  k.add('chrome', rbox(0.13, 0.018, 0.012, 0.005), [0, 0.366, fz - 0.012], [-0.35, 0, 0])
  plainBumper(k, 1, fz + 0.03, 0.14, 0.38)
  // Running boards, ribbed.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.1, 0.022, 0.52, 0.008), [sd * 0.375, 0.128, 0])
    for (let i = 0; i < 4; i++) k.add('black', box(0.006, 0.005, 0.46), [sd * (0.348 + i * 0.018), 0.14, 0])
  }
  // The bed: planks on the floor, paint sides with a rolled rail, stake pockets, a chained gate.
  const b0 = tz, b1 = -0.13, bw = 0.265, y0 = 0.2, y1 = 0.37
  k.add('wood', box(bw * 2, 0.02, b1 - b0), [0, y0, (b0 + b1) / 2])
  for (let i = 0; i < 6; i++) k.add('chrome', box(0.007, 0.006, b1 - b0 - 0.01), [-0.2 + i * 0.08, y0 + 0.012, (b0 + b1) / 2])
  for (const sd of SIDES) {
    k.add('paint', box(0.02, y1 - y0 + 0.03, b1 - b0), [sd * (bw + 0.008), (y0 + y1) / 2 - 0.01, (b0 + b1) / 2])
    k.add('paint', new CylinderGeometry(0.017, 0.017, b1 - b0 + 0.01, 12), [sd * (bw + 0.014), y1 + 0.006, (b0 + b1) / 2], [Math.PI / 2, 0, 0])
    for (const z of [b0 + 0.03, (b0 + b1) / 2, b1 - 0.04]) k.add('paint', rbox(0.022, y1 - y0 + 0.02, 0.03, 0.005), [sd * (bw + 0.026), (y0 + y1) / 2, z])
    // Two wooden rails on the stakes above.
    for (const y of [y1 + 0.05, y1 + 0.1]) k.add('wood', rbox(0.014, 0.032, b1 - b0 - 0.02, 0.004), [sd * (bw + 0.012), y, (b0 + b1) / 2])
    for (const z of [b0 + 0.03, (b0 + b1) / 2, b1 - 0.04]) k.add('waffle', rbox(0.018, 0.13, 0.026, 0.004), [sd * (bw + 0.026), y1 + 0.062, z])
  }
  k.add('paint', box(bw * 2 + 0.03, y1 - y0 + 0.03, 0.02), [0, (y0 + y1) / 2 - 0.01, b1])
  k.add('paint', rbox(bw * 2 + 0.03, y1 - y0 + 0.02, 0.022, 0.008), [0, (y0 + y1) / 2 - 0.004, b0])
  k.add('dark', rbox(bw * 1.7, 0.09, 0.006, 0.01), [0, (y0 + y1) / 2, b0 - 0.012])
  k.add('paint', rbox(bw * 1.6, 0.07, 0.008, 0.008), [0, (y0 + y1) / 2, b0 - 0.014])
  for (const sd of SIDES) {
    tube(k, 'chrome', [[sd * (bw + 0.02), y1 + 0.004, b0 + 0.02], [sd * (bw - 0.02), y1 - 0.034, b0 - 0.012], [sd * (bw - 0.05), y1 - 0.02, b0 - 0.012]], 0.004, 10, 5)
    k.add('chrome', new CylinderGeometry(0.026, 0.026, 0.02, 16), [sd * 0.33, 0.28, -0.7], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.022, 14, 8), [sd * 0.33, 0.28, -0.71], [0, 0, 0], [1, 1, 0.6])
    k.add('black', box(0.05, 0.012, 0.012), [sd * 0.3, 0.28, -0.695])
  }
  plainBumper(k, -1, tz - 0.02, 0.14, 0.33)
  // The load: hay, two milk cans, a coil of rope.
  bale(k, -0.12, y0 + 0.06, -0.62, 0.06)
  bale(k, 0.11, y0 + 0.06, -0.6, -0.08)
  bale(k, -0.01, y0 + 0.162, -0.61, 0.2)
  bale(k, -0.13, y0 + 0.06, -0.46, -0.04)
  can(k, 0.08, y0 + 0.01, -0.42)
  can(k, 0.18, y0 + 0.01, -0.39)
  can(k, 0.12, y0 + 0.01, -0.29)
  for (let i = 0; i < 3; i++) k.add('cream', new TorusGeometry(0.05 - i * 0.004, 0.009, 6, 20), [-0.12, y0 + 0.02 + i * 0.015, -0.27], [Math.PI / 2, 0, 0])
}

export function milkvan55Geo(k: Kit, _fit: ExoticFit, _h: ExoticHelpers) {
  const r = MILKVAN55.wheel
  const wz = MILKVAN55.len * 0.33
  const fz = 0.67
  const tz = -0.7
  const wx = MILKVAN55.wid / 2 - 0.02
  const w = 0.35
  // One round-topped loaf of a body: a short sloping nose, tall sides, a rounded back.
  const S = body(k, [
    rr(fz, 0.27, 0.16, 0.36, 0.05, 0.07),
    rr(fz - 0.03, 0.31, 0.14, 0.41, 0.05, 0.08),
    rr(0.52, 0.335, 0.13, 0.45, 0.04, 0.09),
    rr(0.44, 0.345, 0.13, 0.5, 0.04, 0.1),
    rr(0.36, w, 0.13, 0.72, 0.04, 0.12, 0.012),
    rr(0.28, w, 0.13, 0.79, 0.04, 0.13, 0.016),
    rr(0.1, w, 0.13, 0.81, 0.04, 0.13, 0.016),
    rr(-0.4, w, 0.13, 0.81, 0.04, 0.13, 0.016),
    rr(-0.62, w - 0.006, 0.13, 0.79, 0.04, 0.13, 0.016),
    rr(tz + 0.02, w - 0.03, 0.14, 0.75, 0.05, 0.12, 0.016),
    rr(tz, w - 0.055, 0.16, 0.72, 0.05, 0.11, 0.016),
  ], 'paint', 3, 5, 4)
  // The dairy's blue: a band round its waist, and the fenders.
  const blue: Part = 'stripe'
  for (const sd of SIDES) {
    S.wall(blue, plane(0.75, 0.05), sd, -0.26, 0.4, 0.004)
    for (const y of [0.372, 0.428]) S.wall('chrome', rbox(0.75, 0.006, 0.006, 0.002), sd, -0.26, y, 0.004)
  }
  fender(k, blue, wx - 0.01, wz, r, 0.17)
  fender(k, blue, wx - 0.01, -wz, r, 0.17)
  for (const sd of SIDES) k.add(blue, rbox(0.07, 0.022, 0.5, 0.008), [sd * 0.37, 0.126, 0])
  face(k, fz - 0.002, 0.2, 0.32, 0.26, 0.262, 0.34, fz + 0.014, 0.042, 4)
  plainBumper(k, 1, fz + 0.03, 0.14, 0.37)

  // A split windscreen leaning back over the nose, two wipers, and the driver's open doorway
  // each side with its folded door.
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.286, 0.216, 0.012, 0.03), [sd * 0.146, 0.612, 0.424], [-0.36, -0, 0])
    k.add('glass', rbox(0.264, 0.194, 0.014, 0.026), [sd * 0.146, 0.612, 0.427], [-0.36, 0, 0])
    beam(k, 'black', [sd * 0.12, 0.52, 0.476], [sd * 0.17, 0.63, 0.434], 0.005, 0.005)
    S.wall('black', rbox(0.2, 0.52, 0.008, 0.02), sd, 0.225, 0.44, 0.0035)
    S.wall('chrome', rbox(0.008, 0.42, 0.014, 0.003), sd, 0.12, 0.44, 0.006)
    S.wall('seat', rbox(0.09, 0.15, 0.006, 0.01), sd, 0.18, 0.36, 0.009)
    S.wall('paint', rbox(0.045, 0.48, 0.014, 0.006), sd, 0.142, 0.44, 0.012)
    S.wall('glass', rbox(0.03, 0.17, 0.006, 0.006), sd, 0.142, 0.58, 0.021)
    // Round mirrors on long arms.
    tube(k, 'chrome', [[sd * 0.34, 0.5, 0.42], [sd * 0.4, 0.55, 0.46], [sd * 0.415, 0.6, 0.46]], 0.0045, 10, 6)
    k.add('chrome', new SphereGeometry(0.032, 14, 10), [sd * 0.415, 0.615, 0.46], [0, 0, 0], [1, 1, 0.45])
  }
  // The dairy's mark on each side and the back: a white bottle in a blue roundel, rays round it.
  const mark = (add: (part: Part, g: BufferGeometry, out: number) => void) => {
    add(blue, disc(0.108, 30), 0.004)
    add('cream', disc(0.096, 30), 0.0055)
    const b: [number, number][] = [[-0.03, -0.07], [0.03, -0.07], [0.034, -0.05], [0.034, 0.0], [0.016, 0.034], [0.016, 0.058], [0.02, 0.062], [0.02, 0.074], [-0.02, 0.074], [-0.02, 0.062], [-0.016, 0.058], [-0.016, 0.034], [-0.034, 0.0], [-0.034, -0.05]]
    add(blue, poly(b.map(([x, y]) => [x * 1.16, y * 1.1])), 0.007)
    add('cream', poly(b.map(([x, y]): [number, number] => [x * 0.94, y * 0.98]).map(([x, y]): [number, number] => [x, Math.min(y, 0.03)])), 0.0085)
  }
  for (const sd of SIDES) {
    mark((part, g, out) => S.wall(part, g, sd, -0.22, 0.575, out))
    for (let i = 0; i < 2; i++) S.wall(blue, rbox(0.12, 0.012, 0.004, 0.003), sd, -0.41 + i * 0.38, 0.575, 0.004)
  }
  // The back: two doors with round-cornered windows, hinges, a handle, lamps, a step.
  k.add('dark', plane(0.005, 0.46), [0, 0.45, tz - 0.003], [0, Math.PI, 0])
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.15, 0.15, 0.01, 0.03), [sd * 0.115, 0.59, tz - 0.003])
    k.add('glass', rbox(0.134, 0.134, 0.012, 0.026), [sd * 0.115, 0.59, tz - 0.005])
    for (const y of [0.3, 0.46]) k.add('chrome', rbox(0.05, 0.014, 0.01, 0.004), [sd * 0.22, y, tz - 0.004])
    k.add('chrome', new CylinderGeometry(0.028, 0.03, 0.024, 18), [sd * 0.25, 0.24, tz - 0.008], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.023, 14, 8), [sd * 0.25, 0.24, tz - 0.018], [0, 0, 0], [1, 1, 0.6])
  }
  k.add('chrome', rbox(0.012, 0.09, 0.016, 0.004), [0.024, 0.42, tz - 0.01])
  plainBumper(k, -1, tz - 0.02, 0.15, 0.33)
  // On the roof: a rack with crates of full bottles.
  const ry = 0.812
  for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.17, ry + 0.026, 0.12], [sd * 0.17, ry + 0.03, -0.2], [sd * 0.17, ry + 0.026, -0.54]], 0.005, 14, 6)
  for (let i = 0; i < 6; i++) k.add('chrome', rbox(0.35, 0.006, 0.008, 0.002), [0, ry + 0.018, 0.1 - i * 0.125])
  for (const [x, z] of [[-0.08, 0.02], [0.085, 0.02], [-0.08, -0.14], [0.085, -0.32], [-0.08, -0.32]]) {
    k.add('wood', rbox(0.145, 0.05, 0.13, 0.006), [x, ry + 0.048, z])
    for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) {
      const bx = x - 0.045 + i * 0.045, bz = z - 0.04 + j * 0.04
      k.add('cream', new CylinderGeometry(0.009, 0.015, 0.05, 10), [bx, ry + 0.09, bz])
      k.add('chrome', new CylinderGeometry(0.01, 0.01, 0.006, 10), [bx, ry + 0.118, bz])
    }
  }
}

export function truck55Geo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = TRUCK55.wheel
  const wz = TRUCK55.len * 0.33
  const fz = 0.88
  const tz = -0.98
  const wx = TRUCK55.wid / 2 - 0.02
  for (const sd of SIDES) k.add('black', rbox(0.05, 0.07, fz - tz - 0.08, 0.01), [sd * 0.17, 0.2, (fz + tz) / 2])
  hood(k, { z0: 0.5, z1: fz, w0: 0.26, w1: 0.21, y0: 0.2, back: 0.52, nose: 0.49 })
  const { roofY } = cab(k, h, { z0: 0.16, z1: 0.53, w: 0.35, y0: 0.2, belt: 0.51, top: 0.75 })
  fender(k, 'black', wx - 0.01, wz, r, 0.21)
  face(k, fz - 0.004, 0.25, 0.44, 0.33, 0.33, 0.41, fz - 0.07, 0.048, 6, 'waffle')
  k.add('chrome', rbox(0.15, 0.022, 0.012, 0.006), [0, 0.463, fz - 0.014], [-0.35, 0, 0])
  plainBumper(k, 1, fz + 0.04, 0.17, 0.41, 'black')
  // Five little clearance lamps over the cab.
  for (let i = -2; i <= 2; i++) k.add('amber', new SphereGeometry(0.013, 10, 8), [i * 0.09, roofY - 0.006 - Math.abs(i) * 0.002, 0.42], [0, 0, 0], [1, 0.8, 1.5])
  // Steps, a chrome fuel tank, a stack behind the cab.
  for (const sd of SIDES) {
    k.add('black', rbox(0.12, 0.022, 0.32, 0.008), [sd * 0.38, 0.17, 0.27])
    for (let i = 0; i < 4; i++) k.add('chrome', box(0.006, 0.005, 0.28), [sd * (0.35 + i * 0.02), 0.183, 0.27])
    k.add('chrome', new CylinderGeometry(0.06, 0.06, 0.24, 20), [sd * 0.33, 0.2, -0.06], [Math.PI / 2, 0, 0])
    for (const d of [-0.07, 0.07]) k.add('black', new TorusGeometry(0.061, 0.006, 5, 20), [sd * 0.33, 0.2, -0.06 + d])
  }
  k.add('black', new CylinderGeometry(0.02, 0.02, 0.6, 14), [-0.33, 0.52, 0.115])
  k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.3, 14), [-0.33, 0.5, 0.115])
  k.add('black', new CylinderGeometry(0.02, 0.02, 0.06, 14), [-0.33, 0.83, 0.095], [-0.7, 0, 0])
  // The bed: a plank floor, slatted wooden sides with iron straps.
  const b0 = tz, b1 = 0.08, bw = 0.4, y0 = 0.36, y1 = 0.56
  k.add('wood', box(bw * 2, 0.04, b1 - b0), [0, y0, (b0 + b1) / 2])
  for (let i = 0; i < 4; i++) k.add('black', box(bw * 1.9, 0.05, 0.04), [0, y0 - 0.045, b0 + 0.12 + i * 0.27])
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) k.add('wood', rbox(0.02, 0.055, b1 - b0, 0.004), [sd * (bw - 0.004), y0 + 0.055 + i * 0.064, (b0 + b1) / 2])
    for (let i = 0; i < 5; i++) k.add('black', rbox(0.012, y1 - y0 + 0.03, 0.028, 0.003), [sd * (bw + 0.01), (y0 + y1) / 2 + 0.012, b0 + 0.05 + i * ((b1 - b0 - 0.1) / 4)])
    // Mud flaps, rear fenders and lamps.
    k.add('black', box(0.17, 0.14, 0.008), [sd * wx, 0.18, -wz - r - 0.05])
    k.add('black', rbox(0.05, 0.05, 0.03, 0.006), [sd * 0.34, 0.29, tz - 0.004])
    k.add('tail', new SphereGeometry(0.02, 14, 8), [sd * 0.34, 0.29, tz - 0.018], [0, 0, 0], [1, 1, 0.6])
  }
  fender(k, 'black', wx - 0.02, -wz, r * 0.96, 0.18, 0.12, Math.PI - 0.12)
  for (const z of [b1, b0]) {
    for (let i = 0; i < 3; i++) k.add('wood', rbox(bw * 2 - 0.02, 0.055, 0.02, 0.004), [0, y0 + 0.055 + i * 0.064, z])
    for (const x of [-0.26, 0, 0.26]) k.add('black', rbox(0.028, y1 - y0 + 0.02, 0.012, 0.003), [x, (y0 + y1) / 2 + 0.01, z + (z === b0 ? -0.012 : 0.012)])
  }
  // The canvas: drawn tight over five hoops, sagging a little between them, laced along the
  // sides, its back flap down.
  const hoops = 5
  const keys = []
  const n = (hoops - 1) * 2
  for (let i = 0; i <= n; i++) {
    const z = b1 - 0.012 - ((b1 - b0 - 0.024) * i) / n
    const d = i % 2 ? 0.014 : 0
    keys.push(rr(z, bw + 0.012, y1 - 0.03, 0.98 - d, 0.006, 0.16, 0.012))
  }
  const C = body(k, keys, 'waffle', 3, 5, 3)
  for (let i = 0; i < hoops; i++) {
    const z = b1 - 0.012 - ((b1 - b0 - 0.024) * i) / (hoops - 1)
    const p = C.loft.near(z).pts
    const half: V3[] = p.slice(3).map(([x, y]): V3 => [x + 0.002, y + 0.002, z])
    tube(k, 'cream', [...half, ...half.slice(0, -1).reverse().map(([x, y, zz]): V3 => [-x, y, zz])], 0.008, 40, 5)
  }
  for (const sd of SIDES) {
    const foot: V3[] = []
    for (let i = 0; i <= 28; i++) foot.push([sd * (bw + 0.018), y1 - 0.012 + (i % 2 ? 0.018 : -0.012), b1 - 0.04 - ((b1 - b0 - 0.08) * i) / 28])
    tube(k, 'cream', foot, 0.0035, 84, 4)
  }
  // The back flap: two curtains meeting in the middle, tied with three laces.
  k.add('dark', box(0.005, 0.36, 0.004), [0, 0.74, tz + 0.008])
  for (const y of [0.63, 0.74, 0.85]) {
    k.add('cream', new TorusGeometry(0.018, 0.0035, 5, 14), [0, y, tz + 0.006])
    for (const sd of SIDES) k.add('cream', new CylinderGeometry(0.003, 0.003, 0.05, 5), [sd * 0.012, y - 0.034, tz + 0.004], [0, 0, sd * 0.3])
  }
  plainBumper(k, -1, tz - 0.01, 0.2, 0.34, 'black')
}
