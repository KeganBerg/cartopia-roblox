import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, roundLamp, tube, type V3 } from './kit'

// Dune Runner: Mango Key's island racing prize (Roblox only, shared/IslandRaces: Gold on all three
// island races, Kegan's approved plan 2026-12-23). A long-travel desert racing buggy: a slim
// painted tub with side pods and a skid plate under its nose, a chrome tube roll cage over two
// bucket seats with window nets down its sides, a light bar of five lamps across the roof, big
// coil-over shocks standing over each wheel on long wishbones, the engine out in the open behind
// the seats with its chrome air filters and two exhausts curling up out of the back, a spare tyre
// strapped to the rear hoop, mud flaps, a push bar with two round lamps on the nose and a whip
// aerial with a flag on the back corner. Our own drawing; the name is invented.

export const DUNERUNNER = { len: 1.36, wid: 0.9, wheel: 0.2, track: 0.43 }

export function dunerunnerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = DUNERUNNER.wheel
  const wz = DUNERUNNER.len * 0.33
  const wx = DUNERUNNER.track
  const fz = 0.62 // the nose
  const tz = -0.6 // the tail

  // The tub: a slim pointed nose, the cockpit's sides, the engine deck behind. Seats sit on top.
  const body = new Loft([
    bodyRing(fz, 0.1, 0.25, 0.29, 0.31, 0.05, 0.315, true),
    bodyRing(0.54, 0.15, 0.23, 0.3, 0.33, 0.08, 0.34, true),
    bodyRing(0.4, 0.19, 0.21, 0.31, 0.35, 0.11, 0.36, true),
    bodyRing(0.22, 0.215, 0.2, 0.3, 0.34, 0.13, 0.35, true),
    bodyRing(0.0, 0.225, 0.2, 0.29, 0.32, 0.14, 0.33, true),
    bodyRing(-0.25, 0.22, 0.2, 0.29, 0.32, 0.14, 0.33, true),
    bodyRing(-0.45, 0.2, 0.21, 0.3, 0.33, 0.12, 0.34, true),
    bodyRing(tz, 0.17, 0.22, 0.3, 0.32, 0.1, 0.33, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Side pods along the cockpit, a contrast stripe down each and a black sill under it.
  for (const sd of SIDES) {
    k.add('paint', rbox(0.07, 0.09, 0.5, 0.03), [sd * 0.255, 0.27, -0.05])
    k.add('stripe', rbox(0.072, 0.022, 0.48, 0.008), [sd * 0.257, 0.3, -0.05])
    k.add('black', rbox(0.08, 0.02, 0.52, 0.008), [sd * 0.258, 0.215, -0.05])
    // A racing roundel on each pod.
    k.add('cream', new CylinderGeometry(0.035, 0.035, 0.004, 20).rotateZ(Math.PI / 2), [sd * 0.292, 0.265, 0.06])
    k.add('black', new TorusGeometry(0.035, 0.004, 6, 20).rotateY(Math.PI / 2), [sd * 0.293, 0.265, 0.06])
  }

  // The skid plate under the nose and the push bar in front of it, two round lamps on its top.
  k.add('chrome', box(0.2, 0.012, 0.16), [0, 0.235, 0.6], [0.35, 0, 0])
  if (!fit.kit) {
    tube(k, 'black', [[-0.17, 0.2, 0.62], [-0.17, 0.3, 0.68], [0.17, 0.3, 0.68], [0.17, 0.2, 0.62]], 0.012, 24, 6)
    tube(k, 'black', [[-0.17, 0.25, 0.65], [0.17, 0.25, 0.65]], 0.009, 8, 6)
    for (const sd of SIDES) lampPod(k, sd * 0.1, 0.33, 0.68, 0.032, 1)
  }

  // Long wishbones out to each wheel, a big coil-over shock standing over it from the cage.
  const tubX = (z: number) => S.side(z) - 0.01
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const inX = sd * tubX(zz)
    for (const [y0, y1] of [[0.21, r - 0.03], [0.29, r + 0.05]]) {
      beam(k, 'black', [inX, y0, zz + 0.07], [sd * (wx - 0.08), y1, zz], 0.014)
      beam(k, 'black', [inX, y0, zz - 0.07], [sd * (wx - 0.08), y1, zz], 0.014)
    }
    const top: V3 = [sd * (tubX(zz) + 0.02), 0.5, zz + (zz > 0 ? -0.05 : 0.05)]
    const foot: V3 = [sd * (wx - 0.09), r + 0.02, zz]
    h.bar(k, 'chrome', top, foot, 0.012)
    // The coil round its upper half.
    for (let i = 0; i < 7; i++) {
      const t = 0.15 + i * 0.07
      const p: V3 = [top[0] + (foot[0] - top[0]) * t, top[1] + (foot[1] - top[1]) * t, top[2] + (foot[2] - top[2]) * t]
      const lean = Math.atan2(foot[0] - top[0], top[1] - foot[1])
      k.add('caliper', new TorusGeometry(0.026, 0.006, 5, 14).rotateX(Math.PI / 2), p, [0, 0, -lean])
    }
  }

  // The roll cage: A-pillars up from the tub, the roof hoop and the rear hoop, side bars, braces
  // to the nose and the tail, an X behind the seats.
  const C = 'chrome'
  const R = 0.014
  const fb: V3[] = [], ft: V3[] = [], rt: V3[] = [], rb: V3[] = []
  for (const sd of SIDES) {
    fb.push([sd * 0.2, 0.34, 0.28])
    ft.push([sd * 0.18, 0.68, 0.06])
    rt.push([sd * 0.2, 0.7, -0.2])
    rb.push([sd * 0.215, 0.33, -0.3])
  }
  for (let i = 0; i < 2; i++) {
    tube(k, C, [fb[i], [(fb[i][0] + ft[i][0]) / 2, 0.55, 0.19], ft[i]], R, 12, 8)
    tube(k, C, [ft[i], rt[i]], R, 8, 8)
    tube(k, C, [rt[i], rb[i]], R, 8, 8)
    // (A side bar at the elbow, a brace forward to the nose and back to the tail.)
    tube(k, C, [[fb[i][0], 0.44, 0.24], [rb[i][0], 0.44, -0.27]], R * 0.8, 8, 8)
    tube(k, C, [[fb[i][0] * 0.95, 0.5, 0.22], [fb[i][0] * 0.4, 0.34, 0.5]], R * 0.8, 8, 8)
    tube(k, C, [[rt[i][0] * 0.9, 0.66, -0.22], [rt[i][0] * 0.65, 0.35, -0.56]], R * 0.8, 8, 8)
  }
  tube(k, C, [ft[0], ft[1]], R, 8, 8)
  tube(k, C, [rt[0], rt[1]], R, 8, 8)
  tube(k, C, [[rt[0][0], 0.69, -0.21], [rt[1][0], 0.38, -0.29]], R * 0.8, 8, 8)
  tube(k, C, [[rt[1][0], 0.69, -0.21], [rt[0][0], 0.38, -0.29]], R * 0.8, 8, 8)
  // Roof slats between the hoops.
  for (const x of [-0.06, 0.06]) tube(k, C, [[x, 0.685, 0.06], [x, 0.705, -0.2]], R * 0.7, 6, 6)

  // Window nets down both sides of the cockpit.
  for (const sd of SIDES) {
    const x = sd * 0.205
    for (let i = 0; i < 4; i++) beam(k, 'black', [x, 0.36, 0.2 - i * 0.12], [x, 0.6, 0.12 - i * 0.12], 0.004)
    for (let j = 0; j < 3; j++) beam(k, 'black', [x, 0.4 + j * 0.07, 0.22 - j * 0.03], [x, 0.4 + j * 0.07, -0.26], 0.004)
  }

  // The light bar across the roof's front: a black housing, five lamps.
  k.add('black', rbox(0.34, 0.045, 0.045, 0.01), [0, 0.715, 0.07])
  for (let i = 0; i < 5; i++) roundLamp(k, -0.13 + i * 0.065, 0.715, 0.093, 0.018, 1)

  // Two bucket seats, the wheel, a little wind deflector and the dash.
  h.seat(k, -0.1, 0.33, -0.08, 0.15, 0.2)
  h.seat(k, 0.1, 0.33, -0.08, 0.15, 0.2)
  h.steering(k, -0.1, 0.45, 0.12)
  k.add('dash', rbox(0.36, 0.05, 0.06, 0.015), [0, 0.37, 0.2])
  k.add('glass', box(0.3, 0.07, 0.006), [0, 0.42, 0.25], [-0.5, 0, 0])

  // The engine out in the open behind the seats: block, rocker covers, two chrome air filters,
  // the radiator leaning behind them, two exhausts curling up out of the back.
  k.add('dark', rbox(0.2, 0.1, 0.18, 0.02), [0, 0.39, -0.42])
  for (const sd of SIDES) {
    k.add('chrome', rbox(0.05, 0.03, 0.15, 0.01), [sd * 0.065, 0.455, -0.42])
    k.add('chrome', new CylinderGeometry(0.04, 0.04, 0.05, 16), [sd * 0.09, 0.5, -0.36])
    k.add('black', new CylinderGeometry(0.03, 0.03, 0.052, 16), [sd * 0.09, 0.5, -0.36])
    tube(k, 'chrome', [[sd * 0.07, 0.38, -0.5], [sd * 0.1, 0.38, -0.58], [sd * 0.11, 0.44, -0.63], [sd * 0.1, 0.52, -0.64]], 0.016, 16, 8)
    k.add('black', new CylinderGeometry(0.017, 0.017, 0.01, 12), [sd * 0.1, 0.525, -0.64])
  }
  k.add('black', box(0.24, 0.16, 0.02), [0, 0.47, -0.3], [0.35, 0, 0])
  for (let i = 0; i < 6; i++) k.add('dark', box(0.22, 0.004, 0.022), [0, 0.41 + i * 0.024, -0.3 + i * 0.008], [0.35, 0, 0])

  // The spare strapped upright to the rear hoop, its rim and two straps.
  k.add('black', new CylinderGeometry(0.12, 0.12, 0.07, 22).rotateX(Math.PI / 2), [0, 0.56, -0.25], [-0.25, 0, 0])
  k.add('chrome', new CylinderGeometry(0.06, 0.06, 0.072, 16).rotateX(Math.PI / 2), [0, 0.56, -0.25], [-0.25, 0, 0])
  for (const x of [-0.05, 0.05]) k.add('dark', box(0.014, 0.25, 0.08), [x, 0.56, -0.25], [-0.25, 0, 0])

  // Tail: two lamps on the rear frame, a number plate, mud flaps behind the rear wheels.
  for (const sd of SIDES) {
    k.add('tail', rbox(0.05, 0.03, 0.012, 0.008), [sd * 0.13, 0.33, tz - 0.005])
    k.add('black', box(0.1, 0.12, 0.008), [sd * wx, 0.13, -wz - r - 0.03])
  }
  k.add('black', box(0.12, 0.05, 0.006), [0, 0.28, tz - 0.006])
  k.add('cream', box(0.1, 0.035, 0.007), [0, 0.28, tz - 0.008])

  // The whip aerial on the back right corner, an orange pennant at its top.
  h.bar(k, 'black', [0.19, 0.7, -0.21], [0.2, 1.12, -0.23], 0.004)
  k.add('amber', box(0.004, 0.06, 0.1), [0.2, 1.09, -0.28])
  k.add('amber', new SphereGeometry(0.008, 8, 6), [0.2, 1.125, -0.23])

  h.brakes(k, wx - 0.07, wz, r, 0.12)
}
