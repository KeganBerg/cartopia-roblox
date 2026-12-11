import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, plane, rbox, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, canopy, lampPod, tube, wellX } from './kit'

// Ferro Fireline: a compact ladder rescue truck. A tall cab-over cab with a deep windscreen,
// a red-and-white light bar and siren on its roof, big chrome mirrors, a chrome grille over a
// winch bumper; behind it a body of roll-up chrome locker shutters with a pump panel of
// gauges and valves, a cream stripe along the bottom, the wheel arches cut into it, a ladder
// lying along the roof on a turntable at the back, a hose reel, and at the tail a climbing
// ladder, stacked lamps and a step bumper. Our own drawing; the name is invented.

export const FIRELINE = { len: 1.44, wid: 0.76, wheel: 0.18 }

export function firelineGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = FIRELINE.wheel
  const wz = FIRELINE.len * 0.33
  const fz = 0.72
  const tz = -0.72

  // Cab, below the glass.
  const body = new Loft([
    bodyRing(fz, 0.32, 0.16, 0.36, 0.39, 0.22, 0.4, true),
    bodyRing(0.71, 0.36, 0.14, 0.378, 0.405, 0.26, 0.414, true),
    bodyRing(0.69, 0.375, 0.13, 0.385, 0.412, 0.28, 0.42, true),
    bodyRing(0.5, 0.38, 0.13, 0.386, 0.414, 0.28, 0.42, true),
    bodyRing(0.3, 0.38, 0.13, 0.386, 0.414, 0.28, 0.42, true),
    bodyRing(0.255, 0.376, 0.134, 0.384, 0.412, 0.28, 0.418, true),
    bodyRing(0.24, 0.362, 0.14, 0.378, 0.406, 0.26, 0.41, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)
  const glass = new Loft([
    glassRing(0.69, 0.362, 0.422, 0.352, 0.44, true),
    glassRing(0.672, 0.366, 0.422, 0.346, 0.56, true),
    glassRing(0.645, 0.368, 0.422, 0.342, 0.66, true),
    glassRing(0.615, 0.368, 0.422, 0.34, 0.7, true),
    glassRing(0.3, 0.368, 0.422, 0.34, 0.706, true),
    glassRing(0.272, 0.366, 0.422, 0.342, 0.69, true),
    glassRing(0.258, 0.362, 0.422, 0.346, 0.44, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.62, 0.27], pillar: [0.69, 0.615], belt: [0.68, 0.26] })
  const roofY = glass.near(0.45).pts[4][1] + 0.009
  for (const sd of SIDES) h.bar(k, 'black', [sd * 0.368, 0.43, 0.45], [sd * 0.34, 0.69, 0.45], 0.016)
  for (const sd of SIDES) h.seat(k, sd * 0.15, 0.33, 0.42, 0.15, 0.15)
  k.add('dash', rbox(0.62, 0.06, 0.1, 0.02), [0, 0.44, 0.62])
  h.steering(k, 0.15, 0.46, 0.55)

  // Roof: a light bar (red, white, red) on a black base, a chrome siren ahead of it, and amber
  // markers along the roof's front edge.
  k.add('black', rbox(0.56, 0.02, 0.07, 0.006), [0, roofY + 0.01, 0.5])
  for (let i = 0; i < 7; i++) k.add(i === 3 ? 'lamp' : 'tail', rbox(0.072, 0.03, 0.06, 0.008), [-0.24 + i * 0.08, roofY + 0.034, 0.5])
  k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.04, 16), [0.18, roofY + 0.025, 0.6], [Math.PI / 2, 0, 0])
  k.add('black', disc(0.017, 16), [0.18, roofY + 0.025, 0.6205])
  for (let i = 0; i < 5; i++) k.add('amber', rbox(0.02, 0.012, 0.012, 0.004), [-0.2 + i * 0.1, roofY + 0.006, 0.6])

  // Front wheel arches in the cab.
  const R = 0.205
  flatWell(k, S, wz, r - 0.004, R, r, wellX(S, wz, R))

  // Cab sides: doors with handles, a step, a stripe, and a tall chrome mirror on two arms.
  for (const sd of SIDES) {
    S.wall('dark', plane(0.004, 0.26), sd, 0.265, 0.27, 0.003)
    S.wall('black', rbox(0.05, 0.012, 0.008, 0.004), sd, 0.3, 0.38, 0.003)
    S.wall('stripe', plane(0.26, 0.03), sd, 0.4, 0.4, 0.003)
    S.wall('cream', plane(0.18, 0.024), sd, 0.33, 0.165, 0.003)
    k.add('chrome', rbox(0.04, 0.012, 0.1, 0.004), [sd * 0.385, 0.12, 0.3])
    h.bar(k, 'chrome', [sd * 0.37, 0.48, 0.66], [sd * 0.41, 0.5, 0.66], 0.006)
    h.bar(k, 'chrome', [sd * 0.37, 0.62, 0.66], [sd * 0.41, 0.6, 0.66], 0.006)
    k.add('chrome', rbox(0.02, 0.14, 0.05, 0.008), [sd * 0.415, 0.55, 0.66])
    k.add('glass', plane(0.04, 0.12), [sd * 0.415, 0.55, 0.6865])
  }

  // Face: a chrome grille of bars, round lamps in chrome buckets, amber indicators, the badge,
  // and a deep bumper with a winch and two tow hooks.
  k.add('chrome', rbox(0.3, 0.14, 0.01, 0.012), [0, 0.28, fz + 0.002])
  k.add('black', box(0.27, 0.115, 0.004), [0, 0.28, fz + 0.006])
  for (let i = 0; i < 6; i++) k.add('chrome', box(0.26, 0.008, 0.006), [0, 0.236 + i * 0.018, fz + 0.008])
  for (const sd of SIDES) {
    lampPod(k, sd * 0.25, 0.3, fz, 0.042, 1)
    k.add('amber', rbox(0.05, 0.022, 0.008, 0.006), [sd * 0.25, 0.235, fz + 0.002])
  }
  k.add('chrome', new SphereGeometry(0.014, 12, 8), [0, 0.365, fz + 0.004], [0, 0, 0], [1.6, 1, 0.5])
  if (!fit.kit) {
    k.add('chrome', rbox(0.74, 0.08, 0.06, 0.016), [0, 0.15, fz + 0.025])
    k.add('dark', new CylinderGeometry(0.03, 0.03, 0.14, 14), [0, 0.15, fz + 0.065], [0, 0, Math.PI / 2])
    k.add('black', box(0.16, 0.03, 0.03), [0, 0.15, fz + 0.05])
  }

  // The body behind the cab.
  const bz0 = 0.23, bz1 = tz
  const bl = bz0 - bz1, bc = (bz0 + bz1) / 2
  const bw = 0.37, by0 = 0.15, by1 = 0.62
  k.add('paint', rbox(bw * 2, by1 - by0, bl, 0.02), [0, (by0 + by1) / 2, bc])
  // Rear wheel arches cut into the body, each with a dark lip.
  for (const sd of SIDES) {
    k.add('black', new CircleGeometry(R, 20, 0, Math.PI), [sd * (bw + 0.002), r - 0.004, -wz], [0, (sd * Math.PI) / 2, 0])
    k.add('dark', new TorusGeometry(R, 0.009, 4, 20, Math.PI), [sd * (bw + 0.003), r - 0.004, -wz], [0, (sd * Math.PI) / 2, 0])
  }
  // Locker shutters: a black frame, chrome slats and a bar handle. Two tall ones ahead of the
  // rear wheel, two short ones over it.
  const locker = (sd: number, z: number, y: number, w: number, hgt: number) => {
    const x = sd * (bw + 0.002)
    k.add('black', box(0.004, hgt, w), [x, y, z])
    const n = Math.floor(hgt / 0.016)
    for (let i = 0; i < n; i++) k.add('chrome', rbox(0.006, 0.012, w - 0.016, 0.003), [sd * (bw + 0.005), y - hgt / 2 + 0.01 + i * 0.016, z])
    k.add('dark', rbox(0.012, 0.01, w * 0.5, 0.004), [sd * (bw + 0.011), y - hgt / 2 + 0.018, z])
  }
  for (const sd of SIDES) {
    locker(sd, 0.11, 0.39, 0.2, 0.38)
    locker(sd, -0.13, 0.39, 0.2, 0.38)
    locker(sd, -0.42, 0.51, 0.2, 0.16)
    locker(sd, -0.64, 0.51, 0.13, 0.16)
    // Cream stripe along the bottom, the side marker lamps and a grab handle.
    for (const [z0, z1] of [[0.22, -0.25], [-0.7, -0.72]]) k.add('cream', box(0.004, 0.024, z0 - z1), [sd * (bw + 0.002), 0.175, (z0 + z1) / 2])
    for (const z of [0.2, -0.27, -0.69]) k.add('amber', rbox(0.006, 0.014, 0.024, 0.003), [sd * (bw + 0.003), 0.6, z])
    h.bar(k, 'chrome', [sd * (bw + 0.012), 0.25, 0.225], [sd * (bw + 0.012), 0.5, 0.225], 0.006)
  }
  // Pump panel on the left side above the stripe: gauges and valve wheels on chrome.
  for (const [x, z] of [[-1, -0.25]]) {
    for (const dz of [-0.01, 0.03]) {
      k.add('chrome', new TorusGeometry(0.014, 0.004, 4, 14), [x * (bw + 0.014), 0.27, z + 0.12 + dz], [0, Math.PI / 2, 0])
    }
  }

  // Roof of the body: a hose reel behind the cab, then the ladder lying flat along the top on
  // a turntable at the back, its rails and rungs chrome.
  k.add('dark', new CylinderGeometry(0.06, 0.06, 0.28, 18), [0, by1 + 0.065, 0.15], [0, 0, Math.PI / 2])
  for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.075, 0.075, 0.01, 18), [sd * 0.145, by1 + 0.065, 0.15], [0, 0, Math.PI / 2])
  k.add('tail', new TorusGeometry(0.055, 0.012, 6, 18), [0, by1 + 0.065, 0.15], [0, Math.PI / 2, 0])
  k.add('dark', new CylinderGeometry(0.12, 0.13, 0.04, 20), [0, by1 + 0.02, -0.52])
  k.add('chrome', rbox(0.18, 0.05, 0.16, 0.01), [0, by1 + 0.065, -0.52])
  const ly = by1 + 0.1
  // Two sections: the base ladder, and the fly ladder nested on top of it, a little shorter.
  const ladder = (x: number, y0: number, z0: number, z1: number) => {
    const at = (z: number) => y0 + (z - z1) * 0.03
    for (const sd of SIDES) h.bar(k, 'chrome', [sd * x, at(z1), z1], [sd * x, at(z0), z0], 0.011)
    for (let z = z1 + 0.03; z < z0; z += 0.06) k.add('chrome', new CylinderGeometry(0.004, 0.004, x * 2, 6), [0, at(z), z], [0, 0, Math.PI / 2])
  }
  ladder(0.13, ly, 0.62, -0.6)
  ladder(0.1, ly + 0.03, 0.56, -0.5)

  // Tail: a climbing ladder up the back, stacked lamps on each corner, a step bumper with ribs
  // and the plate.
  for (const sd of SIDES) {
    h.bar(k, 'chrome', [sd * 0.08, 0.2, tz - 0.012], [sd * 0.08, by1 + 0.02, tz - 0.012], 0.006)
    k.add('black', rbox(0.06, 0.16, 0.012, 0.006), [sd * 0.3, 0.3, tz - 0.004])
    k.add('tail', rbox(0.048, 0.044, 0.008, 0.006), [sd * 0.3, 0.35, tz - 0.01])
    k.add('amber', rbox(0.048, 0.044, 0.008, 0.006), [sd * 0.3, 0.3, tz - 0.01])
    k.add('lamp', rbox(0.048, 0.044, 0.008, 0.006), [sd * 0.3, 0.25, tz - 0.01])
    k.add('tail', rbox(0.012, 0.3, 0.006, 0.003), [sd * 0.36, 0.42, tz - 0.004])
  }
  for (let i = 0; i < 6; i++) h.bar(k, 'chrome', [-0.08, 0.24 + i * 0.07, tz - 0.012], [0.08, 0.24 + i * 0.07, tz - 0.012], 0.004)
  if (!fit.kit) {
    k.add('dark', rbox(0.7, 0.04, 0.08, 0.01), [0, 0.13, tz - 0.03])
    for (let i = -4; i <= 4; i++) k.add('black', box(0.05, 0.004, 0.07), [i * 0.07, 0.151, tz - 0.03])
  }
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.2, tz - 0.002])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.2, tz - 0.0045])
  if (!fit.exhaust) tube(k, 'chrome', [[0.25, 0.12, -0.3], [0.3, 0.1, -0.6], [0.32, 0.1, tz - 0.02]], 0.014, 10, 8)

  h.brakes(k, (z) => (z > 0 ? wellX(S, z, R) - 0.025 : bw - 0.02), wz, r, 0.14)
}
