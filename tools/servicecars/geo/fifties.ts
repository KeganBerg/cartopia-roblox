import { BufferGeometry, CylinderGeometry, Float32BufferAttribute, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, disc, flatWell, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { band as surfaceBand, beam, canopy, lampPod, wellX } from '../rollCars/kit'
import { SIDES, beacon, box, rbox, tube, type V3 } from './svckit'

// The cars of 1955 Velora (shared/PastLife: the traffic of the city's past, the cars parked along
// its kerbs and the ones a traveller may borrow). Chrome, whitewalls and two-tone paint:
//   hardtop   a long two-door with tail fins, bullet lamps, a wrapped windscreen and a jet on its nose
//   sedan     the tall, round four-door everyone's family has
//   cab       the same sedan as a taxi: a chequered line and a lit sign on the roof
//   patrol    the same sedan in black and white: a gold star, one red beacon, a chrome siren
//   wagon     the same front with a long roof and wooden sides
// Our own drawings; no real maker's car is copied.

export const HARDTOP55 = { len: 1.46, wid: 0.73, wheel: 0.135 }
export const SEDAN55 = { len: 1.32, wid: 0.71, wheel: 0.135 }

const R_OF = (r: number) => r * 1.09

// A chrome bumper that wraps round both corners, with bullet guards and a plate under or between.
function chromeBumper(k: Kit, dir: 1 | -1, z: number, y: number, half: number, guards: number) {
  const pts: V3[] = [
    [-half - 0.012, y, z - dir * 0.13], [-half - 0.008, y, z - dir * 0.03], [-half + 0.05, y, z + dir * 0.022],
    [-half * 0.45, y - 0.004, z + dir * 0.036], [0, y - 0.006, z + dir * 0.04], [half * 0.45, y - 0.004, z + dir * 0.036],
    [half - 0.05, y, z + dir * 0.022], [half + 0.008, y, z - dir * 0.03], [half + 0.012, y, z - dir * 0.13],
  ]
  tube(k, 'chrome', pts, 0.024, 32, 8)
  tube(k, 'chrome', pts.map(([x, yy, zz]): V3 => [x * 0.985, yy - 0.036, zz - dir * 0.012]), 0.013, 28, 6)
  for (const sd of SIDES) {
    // The guard: an upright with a bullet standing forward of it.
    k.add('chrome', rbox(0.034, 0.085, 0.03, 0.012), [sd * guards, y + 0.004, z + dir * 0.048])
    k.add('chrome', new SphereGeometry(0.026, 16, 12), [sd * guards, y + 0.012, z + dir * 0.066], [0, 0, 0], [1, 1, 1.7])
  }
  k.add('chrome', rbox(0.13, 0.05, 0.006, 0.006), [0, y + 0.006, z + dir * 0.07])
  k.add('amber', box(0.116, 0.038, 0.004), [0, y + 0.006, z + dir * 0.074])
  for (let i = -2; i <= 2; i++) k.add('black', box(0.011, 0.02, 0.002), [i * 0.02, y + 0.006, z + dir * 0.0765])
}

// A headlamp under a painted hood: the bucket, its lens and the brow standing over it.
function hoodedLamp(k: Kit, x: number, y: number, z: number, r: number) {
  k.add('paint', new CylinderGeometry(r * 1.34, r * 1.42, 0.09, 22), [x, y, z - 0.034], [Math.PI / 2, 0, 0])
  k.add('chrome', new TorusGeometry(r * 1.18, r * 0.2, 8, 26), [x, y, z + 0.012])
  lampPod(k, x, y, z + 0.012, r * 1.02, 1)
  // The brow: a half ring over the lens.
  k.add('paint', new TorusGeometry(r * 1.32, r * 0.17, 8, 20, Math.PI), [x, y, z + 0.022], [0, 0, 0], [1, 1, 2.4])
}

// A tooth-and-bar grille across the nose: a chrome surround, a black mouth, long bars and teeth.
function mouth(k: Kit, y: number, z: number, w: number, h: number, teeth: number) {
  k.add('chrome', rbox(w + 0.036, h + 0.036, 0.024, 0.03), [0, y, z])
  k.add('black', rbox(w, h, 0.012, 0.02), [0, y, z + 0.0085])
  for (const t of [-0.25, 0.25]) k.add('chrome', rbox(w - 0.016, 0.009, 0.012, 0.004), [0, y + h * t, z + 0.015])
  for (let i = 0; i < teeth; i++) {
    const x = -w / 2 + (w * (i + 0.5)) / teeth
    k.add('chrome', rbox(0.011, h - 0.012, 0.014, 0.005), [x, y, z + 0.017])
  }
}

// The little chrome jet on the nose.
function jet(k: Kit, y: number, z: number, s = 1) {
  k.add('chrome', new SphereGeometry(0.012 * s, 12, 8), [0, y + 0.018 * s, z], [0, 0, 0], [1, 0.9, 5])
  k.add('chrome', slab([[-0.036 * s, 0], [0.036 * s, 0], [0.008 * s, 0.05 * s], [-0.008 * s, 0.05 * s]], 0.005 * s), [0, y + 0.018 * s, z + 0.004], [-Math.PI / 2, 0, 0])
  k.add('chrome', slab([[-0.02 * s, 0], [0.02 * s, 0], [-0.03 * s, 0.034 * s], [-0.042 * s, 0.034 * s]], 0.005 * s), [0, y + 0.018 * s, z - 0.03 * s], [0, Math.PI / 2, 0])
  k.add('chrome', rbox(0.01 * s, 0.018 * s, 0.05 * s, 0.004), [0, y + 0.006 * s, z - 0.004])
}

// Two bench seats, a painted dash with a chrome strip and dials, and a big thin steering wheel.
function benches(k: Kit, h: ExoticHelpers, y: number, front: number, back: number | null, dashZ: number, w: number) {
  for (const z of back === null ? [front] : [front, back]) {
    k.add('seat', rbox(w, 0.05, 0.16, 0.02), [0, y, z])
    k.add('seat', rbox(w, 0.13, 0.045, 0.02), [0, y + 0.075, z - 0.08], [-0.16, 0, 0])
    k.add('cream', rbox(w * 0.96, 0.03, 0.05, 0.012), [0, y + 0.13, z - 0.09], [-0.16, 0, 0])
    for (const x of [-0.25, 0, 0.25]) k.add('cream', box(0.004, 0.09, 0.004), [x * w, y + 0.066, z - 0.054], [-0.16, 0, 0])
  }
  k.add('dash', rbox(w + 0.02, 0.055, 0.07, 0.02), [0, y + 0.1, dashZ])
  k.add('chrome', box(w - 0.02, 0.007, 0.004), [0, y + 0.1, dashZ - 0.036])
  h.steering(k, 0.14, y + 0.13, dashZ - 0.07)
}

// The parts every one of them wears along a side: door cuts, chrome handles, a rocker strip.
function doors(k: Kit, S: Surface, cuts: number[], handles: number[], y0: number, y1: number, hy: number, wz: number, r: number) {
  for (const sd of SIDES) {
    for (const z of cuts) S.wall('dark', plane(0.0045, y1 - y0), sd, z, (y0 + y1) / 2, 0.0035)
    for (const z of handles) {
      S.wall('chrome', rbox(0.052, 0.011, 0.012, 0.004), sd, z, hy, 0.008)
      S.wall('chrome', disc(0.008, 10), sd, z + 0.034, hy, 0.004)
    }
    k.add('chrome', rbox(0.012, 0.018, wz * 2 - R_OF(r) * 2.25, 0.005), [sd * (S.side(0) + 0.002), S.loft.near(0).pts[2][1] + 0.012, 0])
  }
}

// A painted quarter over the side glass, from the belt up to the roof's edge: z0 to z1 along the
// roof and b0 to b1 along the belt, lying on the glass however it leans and curves.
export function quarter(k: Kit, glass: Loft, part: Part, sd: number, z0: number, z1: number, b0 = z0, b1 = z1) {
  const n = 5
  const at = (z: number, t: number): V3 => {
    const p = glass.near(z).pts
    return [sd * (p[1][0] + (p[2][0] - p[1][0]) * t + 0.004), p[1][1] + (p[2][1] - p[1][1] + 0.004) * t, z]
  }
  for (let i = 0; i < n; i++) {
    const u0 = i / n, u1 = (i + 1) / n
    const row = (u: number) => [0, 0.5, 1].map((t) => at((b0 + (b1 - b0) * u) * (1 - t) + (z0 + (z1 - z0) * u) * t, t))
    const a = row(u0), b = row(u1)
    for (let j = 0; j < 2; j++) {
      const q = [a[j], b[j], b[j + 1], a[j], b[j + 1], a[j + 1]]
      const g = new BufferGeometry()
      g.setAttribute('position', new Float32BufferAttribute((sd > 0 ? q : [...q].reverse()).flat(), 3))
      g.setAttribute('uv', new Float32BufferAttribute(new Array(12).fill(0), 2))
      g.computeVertexNormals()
      k.add(part, g)
    }
  }
}

// Round chrome mirror on a stalk from the front fender or door.
function mirror(k: Kit, x: number, y: number, z: number) {
  for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.004, 0.006, 0.04, 8), [sd * x, y + 0.018, z], [0, 0, -sd * 0.3])
    k.add('chrome', new SphereGeometry(0.023, 14, 10), [sd * (x + 0.008), y + 0.044, z], [0, 0, 0], [1, 1, 0.6])
    k.add('glass', disc(0.018, 14), [sd * (x + 0.008), y + 0.044, z - 0.0145], [0, Math.PI, 0])
  }
}

export function hardtop55Geo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = HARDTOP55.wheel
  const wz = HARDTOP55.len * 0.33
  const fz = 0.75
  const tz = -0.79
  // Long, level and slab-sided; the rear fenders climb into fins.
  const loft = new Loft([
    bodyRing(fz, 0.33, 0.13, 0.252, 0.274, 0.25, 0.262, true),
    bodyRing(0.735, 0.356, 0.115, 0.272, 0.298, 0.25, 0.286, true),
    bodyRing(0.68, 0.376, 0.105, 0.29, 0.316, 0.25, 0.304, true),
    bodyRing(0.52, 0.384, 0.1, 0.3, 0.326, 0.25, 0.318, true),
    bodyRing(0.24, 0.386, 0.1, 0.302, 0.328, 0.26, 0.326, true),
    bodyRing(-0.05, 0.386, 0.1, 0.302, 0.326, 0.29, 0.32, true),
    bodyRing(-0.3, 0.386, 0.1, 0.304, 0.332, 0.3, 0.318, true),
    bodyRing(-0.5, 0.386, 0.102, 0.31, 0.352, 0.3, 0.312, true),
    bodyRing(-0.68, 0.382, 0.108, 0.318, 0.38, 0.3, 0.302, true),
    bodyRing(-0.765, 0.37, 0.118, 0.32, 0.394, 0.295, 0.29, true),
    bodyRing(tz, 0.352, 0.13, 0.312, 0.388, 0.285, 0.276, true),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const R = R_OF(r)
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), 'chrome', 0.006)
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)

  // Pillarless glass under a cream roof: the screen wraps, the back window sweeps.
  const glass = new Loft([
    glassRing(0.27, 0.33, 0.325, 0.31, 0.336, true),
    glassRing(0.215, 0.346, 0.325, 0.306, 0.42, true),
    glassRing(0.15, 0.35, 0.324, 0.302, 0.476, true),
    glassRing(0.02, 0.35, 0.322, 0.3, 0.496, true),
    glassRing(-0.18, 0.35, 0.32, 0.3, 0.494, true),
    glassRing(-0.3, 0.348, 0.318, 0.302, 0.47, true),
    glassRing(-0.39, 0.336, 0.316, 0.302, 0.4, true),
    glassRing(-0.45, 0.316, 0.314, 0.296, 0.326, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.15, -0.3], pillar: [0.27, 0.15], belt: [0.26, -0.4], roofPart: 'cream' })
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const z = 0.15 - (0.45 * i) / 12
      const p = glass.near(z).pts
      rail.push([sd * (p[2][0] - 0.008), p[4][1] + 0.001, z])
    }
    tube(k, 'chrome', rail, 0.0055, 20, 6)
    // The sail: a cream panel from the roof's back corner down to the deck.
    quarter(k, glass, 'cream', sd, -0.25, -0.315, -0.3, -0.385)
  }
  benches(k, h, 0.27, 0.0, -0.22, 0.21, 0.56)
  mirror(k, 0.356, 0.326, 0.23)

  // Hood: a raised spear down the middle to the jet on the nose, and a V under it.
  for (const sd of SIDES) surfaceBand(k, S, 'chrome', sd * 0.007, 0.012, 0.62, 0.3, 8)
  jet(k, S.y(0, 0.66), 0.66, 1.15)
  S.top('chrome', box(0.62, 0.01, 0.005), 0, 0.285, 0.004)
  // The nose: hooded lamps, a wide toothy mouth and the bumper with its bullets.
  for (const sd of SIDES) {
    hoodedLamp(k, sd * 0.292, 0.25, fz + 0.004, 0.042)
    k.add('chrome', new TorusGeometry(0.02, 0.005, 6, 16), [sd * 0.292, 0.172, fz + 0.006])
    k.add('amber', new SphereGeometry(0.018, 12, 8), [sd * 0.292, 0.172, fz + 0.004], [0, 0, 0], [1, 1, 0.5])
  }
  mouth(k, 0.2, fz + 0.002, 0.42, 0.062, 13)
  k.add('chrome', poly([[-0.05, 0.02], [0, -0.016], [0.05, 0.02], [0.036, 0.02], [0, -0.004], [-0.036, 0.02]]), [0, 0.25, fz + 0.006])
  chromeBumper(k, 1, fz + 0.012, 0.125, 0.372, 0.135)

  // Sides: a chrome spear from lamp to tail lamp, and behind the door a cream flash that comes to
  // a point, edged in chrome.
  for (const sd of SIDES) {
    const spear: V3[] = []
    for (let i = 0; i <= 20; i++) {
      const z = 0.69 - (1.44 * i) / 20
      spear.push([sd * (S.side(z) + 0.004), 0.296 - 0.004 * Math.sin((i / 20) * Math.PI), z])
    }
    tube(k, 'chrome', spear, 0.0065, 40, 6)
    S.wall('cream', poly([[-0.29, 0.066], [0.285, 0.066], [0.285, -0.086]]), sd, 0, 0.216, 0.0025)
    beam(k, 'chrome', [sd * (S.side(0.29) + 0.005), 0.284, 0.29], [sd * (S.side(-0.285) + 0.005), 0.13, -0.285], 0.007, 0.007)
    // Rear quarter: the flash carries on behind the wheel.
    S.wall('cream', poly([[-0.032, 0.07], [0.05, 0.07], [0.05, -0.075], [-0.032, -0.075]]), sd, -0.692, 0.212, 0.0025)
    // Three chrome gills on the front fender.
    for (let i = 0; i < 3; i++) S.wall('chrome', rbox(0.01, 0.04, 0.006, 0.003), sd, 0.275 - i * 0.024 + 0.01, 0.262, 0.003)
  }
  doors(k, S, [0.2, -0.2], [-0.15], 0.13, 0.298, 0.314 - 0.045, wz, r)

  // Fins: a chrome cap along each, running out past the tail, a bullet lamp in its end.
  for (const sd of SIDES) {
    k.add('paint', slab([[0.0, 0], [0.33, 0.0], [0.33, 0.012], [0.4, 0.052], [0.36, 0.056], [0.18, 0.036]], 0.032), [sd * 0.33, 0.344, -0.44], [0, Math.PI / 2, 0])
    tube(k, 'chrome', [[sd * 0.33, 0.35, -0.44], [sd * 0.33, 0.384, -0.62], [sd * 0.33, 0.402, -0.8], [sd * 0.33, 0.398, -0.842]], 0.0065, 16, 6)
    k.add('chrome', new TorusGeometry(0.032, 0.008, 8, 22), [sd * 0.322, 0.335, tz - 0.012])
    k.add('chrome', new CylinderGeometry(0.036, 0.036, 0.03, 20), [sd * 0.322, 0.335, tz - 0.002], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.029, 18, 12), [sd * 0.322, 0.335, tz - 0.016], [0, 0, 0], [1, 1, 1.9])
    k.add('chrome', new TorusGeometry(0.023, 0.006, 6, 18), [sd * 0.322, 0.236, tz - 0.006])
    k.add('lamp', new SphereGeometry(0.02, 14, 8), [sd * 0.322, 0.236, tz - 0.002], [0, 0, 0], [1, 1, 0.6])
  }
  // Tail: a ribbed chrome panel between the lamps, the deck's chrome handle and V.
  k.add('chrome', rbox(0.48, 0.05, 0.012, 0.012), [0, 0.226, tz - 0.003])
  for (let i = 0; i < 4; i++) k.add('black', box(0.45, 0.004, 0.004), [0, 0.21 + i * 0.0107, tz - 0.009])
  k.add('chrome', poly([[-0.06, 0.02], [0, -0.018], [0.06, 0.02], [0.044, 0.02], [0, -0.006], [-0.044, 0.02]]), [0, 0.264, tz - 0.004], [0, Math.PI, 0])
  S.top('chrome', box(0.5, 0.008, 0.005), 0, -0.755, 0.004)
  chromeBumper(k, -1, tz - 0.012, 0.135, 0.366, 0.17)
  for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.017, 0.017, 0.07, 16), [sd * 0.24, 0.088, tz - 0.02], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.0135, 14), [sd * 0.24, 0.088, tz - 0.0555], [0, Math.PI, 0])
  }
  // A whip aerial on the front fender.
  k.add('chrome', new CylinderGeometry(0.002, 0.0035, 0.26, 6), [-0.33, 0.45, 0.42], [-0.12, 0, 0])
}

type Kind = 'family' | 'cab' | 'patrol' | 'wagon'

function sedan(k: Kit, h: ExoticHelpers, kind: Kind) {
  const r = SEDAN55.wheel
  const wz = SEDAN55.len * 0.33
  const fz = 0.67
  const tz = kind === 'wagon' ? -0.74 : -0.7
  const wagon = kind === 'wagon'
  // Tall and round: a high crowned hood, full fenders, a deck that falls away to the bumper.
  const loft = new Loft([
    bodyRing(fz, 0.3, 0.14, 0.24, 0.262, 0.2, 0.282, true),
    bodyRing(0.655, 0.336, 0.122, 0.268, 0.292, 0.2, 0.312, true),
    bodyRing(0.6, 0.362, 0.112, 0.29, 0.314, 0.2, 0.336, true),
    bodyRing(0.46, 0.374, 0.106, 0.302, 0.328, 0.21, 0.35, true),
    bodyRing(0.24, 0.376, 0.106, 0.306, 0.334, 0.24, 0.352, true),
    bodyRing(0, 0.376, 0.106, 0.308, 0.336, 0.28, 0.344, true),
    bodyRing(-0.3, 0.376, 0.106, 0.308, 0.336, 0.28, 0.344, true),
    ...(wagon
      ? [
          bodyRing(-0.55, 0.376, 0.108, 0.308, 0.336, 0.28, 0.342, true),
          bodyRing(-0.69, 0.37, 0.114, 0.306, 0.334, 0.28, 0.34, true),
          bodyRing(-0.73, 0.358, 0.122, 0.3, 0.328, 0.27, 0.336, true),
          bodyRing(tz, 0.344, 0.13, 0.294, 0.32, 0.26, 0.33, true),
        ]
      : [
          bodyRing(-0.46, 0.375, 0.108, 0.304, 0.33, 0.27, 0.342, true),
          bodyRing(-0.6, 0.366, 0.112, 0.288, 0.314, 0.24, 0.318, true),
          bodyRing(-0.68, 0.344, 0.126, 0.262, 0.286, 0.21, 0.276, true),
          bodyRing(tz, 0.316, 0.14, 0.236, 0.258, 0.2, 0.244, true),
        ]),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const R = R_OF(r)
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)

  const roof: Part = kind === 'family' || kind === 'patrol' ? 'cream' : 'paint'
  const back = wagon ? -0.71 : -0.44
  const glass = new Loft(
    wagon
      ? [
          glassRing(0.27, 0.318, 0.345, 0.298, 0.358, true),
          glassRing(0.21, 0.336, 0.344, 0.292, 0.46, true),
          glassRing(0.14, 0.34, 0.343, 0.288, 0.525, true),
          glassRing(-0.05, 0.34, 0.342, 0.288, 0.545, true),
          glassRing(-0.4, 0.34, 0.341, 0.288, 0.545, true),
          glassRing(-0.62, 0.338, 0.34, 0.288, 0.535, true),
          glassRing(-0.68, 0.332, 0.338, 0.286, 0.49, true),
          glassRing(back, 0.322, 0.336, 0.282, 0.36, true),
        ]
      : [
          glassRing(0.27, 0.318, 0.345, 0.298, 0.358, true),
          glassRing(0.21, 0.336, 0.344, 0.29, 0.46, true),
          glassRing(0.14, 0.34, 0.343, 0.284, 0.525, true),
          glassRing(0, 0.34, 0.342, 0.28, 0.55, true),
          glassRing(-0.18, 0.34, 0.341, 0.28, 0.546, true),
          glassRing(-0.3, 0.336, 0.34, 0.282, 0.505, true),
          glassRing(-0.38, 0.324, 0.338, 0.28, 0.43, true),
          glassRing(back, 0.3, 0.336, 0.27, 0.35, true),
        ],
    5,
  )
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const roofEnd = wagon ? -0.64 : -0.3
  canopy(k, h, glass, { roof: [0.14, roofEnd], pillar: [0.27, 0.14], belt: [0.26, back + (wagon ? 0.02 : 0.07)], roofPart: roof })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // Painted window posts, and a chrome drip rail along the roof's edge.
  const posts = wagon ? [[-0.09, 0.022], [-0.35, 0.022], [-0.635, 0.05]] : [[-0.07, 0.022], [-0.27, 0.075]]
  for (const sd of SIDES) {
    for (const [z, t] of posts) {
      const p = glass.near(z).pts
      if (t < 0.03) beam(k, roof, [sd * (p[1][0] + 0.001), p[1][1], z], [sd * (p[2][0] + 0.004), p[2][1] + 0.008, z], 0.012, t)
      else quarter(k, glass, roof, sd, z + t / 2, z - t / 2)
    }
    const rail: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const z = 0.14 + ((roofEnd - 0.14) * i) / 12
      const p = glass.near(z).pts
      rail.push([sd * (p[2][0] - 0.006), p[4][1] - 0.001, z])
    }
    tube(k, 'chrome', rail, 0.005, 20, 6)
  }
  // The windscreen's middle bar.
  h.bar(k, 'chrome', [0, 0.362, 0.272], [0, 0.522, 0.146], 0.007)
  benches(k, h, 0.285, -0.01, -0.24, 0.21, 0.54)
  mirror(k, 0.352, 0.334, 0.22)

  // Hood and nose: a chrome strip and a small ornament, round lamps in the fenders, a mouth of
  // heavy bars and the bumper.
  for (const sd of SIDES) surfaceBand(k, S, 'chrome', sd * 0.005, 0.009, 0.56, 0.29, 8)
  jet(k, S.y(0, 0.585), 0.585, 0.85)
  for (const sd of SIDES) {
    hoodedLamp(k, sd * 0.262, 0.258, fz + 0.002, 0.04)
    k.add('chrome', new TorusGeometry(0.018, 0.0045, 6, 16), [sd * 0.268, 0.184, fz + 0.005])
    k.add('amber', new SphereGeometry(0.016, 12, 8), [sd * 0.268, 0.184, fz + 0.003], [0, 0, 0], [1, 1, 0.5])
  }
  mouth(k, 0.21, fz + 0.002, 0.36, 0.07, 7)
  chromeBumper(k, 1, fz + 0.012, 0.135, 0.35, 0.12)

  // Sides.
  const y0 = 0.135, y1 = 0.302
  doors(k, S, wagon ? [0.2, -0.08, -0.32] : [0.2, -0.07, -0.3], [-0.03, -0.27 + (wagon ? -0.01 : 0.02)], y0, y1, 0.28, wz, r)
  if (!wagon) for (const sd of SIDES) {
    const line: V3[] = []
    for (let i = 0; i <= 16; i++) {
      const z = 0.6 - (1.2 * i) / 16
      line.push([sd * (S.side(z) + 0.004), 0.297 - (z < -0.4 ? (z + 0.4) * -0.05 : 0), z])
    }
    if (kind !== 'patrol') tube(k, 'chrome', line, 0.0055, 32, 6)
  }
  if (kind === 'cab') {
    // The chequered line: two rows of squares along the doors.
    for (const sd of SIDES) {
      for (let i = 0; i < 22; i++) for (let j = 0; j < 2; j++) {
        const z = 0.275 - (i + 0.5) * 0.0255
        S.wall((i + j) % 2 ? 'cream' : 'black', plane(0.0255, 0.022), sd, z, 0.244 - j * 0.022, 0.003)
      }
    }
    // The lit sign on the roof.
    const y = roofY(-0.02)
    k.add('chrome', rbox(0.25, 0.012, 0.09, 0.005), [0, y + 0.004, -0.02])
    k.add('lamp', rbox(0.22, 0.056, 0.06, 0.018), [0, y + 0.036, -0.02])
    for (const d of [1, -1]) for (let i = 0; i < 9; i++) k.add('black', box(0.012, 0.01, 0.002), [-0.08 + i * 0.02, y + (i % 2 ? 0.031 : 0.041), -0.02 + d * 0.0305])
    for (const sd of SIDES) k.add('amber', new SphereGeometry(0.014, 10, 8), [sd * 0.125, y + 0.022, -0.02])
  }
  if (kind === 'patrol') {
    for (const sd of SIDES) {
      S.wall('cream', plane(0.262, y1 - y0 - 0.006), sd, 0.065, (y0 + y1) / 2, 0.0025)
      S.wall('cream', plane(0.222, y1 - y0 - 0.006), sd, -0.185, (y0 + y1) / 2, 0.0025)
      const star: [number, number][] = []
      for (let i = 0; i < 14; i++) {
        const a = Math.PI / 2 + (i * Math.PI) / 7
        const rad = i % 2 === 0 ? 0.048 : 0.024
        star.push([Math.cos(a) * rad, Math.sin(a) * rad])
      }
      S.wall('amber', poly(star), sd, 0.075, 0.204, 0.0045)
      S.wall('black', disc(0.017, 16), sd, 0.075, 0.204, 0.0055)
      S.wall('amber', disc(0.012, 16), sd, 0.075, 0.204, 0.0065)
    }
    // One red beacon in the middle of the roof and a chrome siren on the fender.
    beacon(k, 0, roofY(-0.04), -0.04, 'tail', 0.04)
    k.add('chrome', new TorusGeometry(0.044, 0.006, 6, 22), [0, roofY(-0.04) + 0.013, -0.04], [Math.PI / 2, 0, 0])
    const sy = S.y(-0.25, 0.5)
    k.add('chrome', new SphereGeometry(0.03, 16, 12), [-0.25, sy + 0.03, 0.5], [0, 0, 0], [1, 1, 1.5])
    k.add('chrome', new TorusGeometry(0.028, 0.006, 6, 18), [-0.25, sy + 0.03, 0.536])
    k.add('black', disc(0.023, 16), [-0.25, sy + 0.03, 0.539])
    k.add('chrome', rbox(0.02, 0.02, 0.04, 0.005), [-0.25, sy + 0.004, 0.5])
    // Spotlight by the driver's post.
    k.add('chrome', new SphereGeometry(0.028, 14, 10), [0.36, 0.42, 0.22], [0, 0, 0], [1, 1, 0.9])
    k.add('lamp', disc(0.023, 14), [0.36, 0.42, 0.2465])
    k.add('chrome', new CylinderGeometry(0.004, 0.004, 0.06, 6), [0.345, 0.385, 0.215], [0, 0, 0.4])
    k.add('black', new CylinderGeometry(0.002, 0.0035, 0.34, 6), [-0.24, 0.5, -0.5], [-0.12, 0, 0])
  }
  if (wagon) {
    // Wooden sides: dark panels in a pale frame, front door to tail, and round the tailgate.
    const top = 0.296, foot = 0.128
    const span = (sd: number, a: number, b: number) => {
      S.wall('wood', plane(a - b, top - foot), sd, (a + b) / 2, (top + foot) / 2, 0.0025)
      for (const y of [top - 0.008, foot + 0.008]) S.wall('waffle', rbox(a - b, 0.018, 0.01, 0.004), sd, (a + b) / 2, y, 0.005)
      for (const z of [a - 0.008, b + 0.008]) S.wall('waffle', rbox(0.018, top - foot, 0.01, 0.004), sd, z, (top + foot) / 2, 0.005)
    }
    for (const sd of SIDES) {
      span(sd, 0.196, -0.076)
      span(sd, -0.084, -0.268)
      span(sd, -0.606, -0.686)
    }
    k.add('wood', plane(0.5, 0.13), [0, 0.236, tz - 0.003], [0, Math.PI, 0])
    for (const y of [0.3, 0.172]) k.add('waffle', rbox(0.52, 0.018, 0.012, 0.004), [0, y, tz - 0.005])
    for (const x of [-0.252, 0, 0.252]) k.add('waffle', rbox(0.018, 0.13, 0.012, 0.004), [x, 0.236, tz - 0.005])
    k.add('chrome', rbox(0.07, 0.014, 0.014, 0.004), [0, 0.276, tz - 0.016])
    // A chrome rack on the roof with two bags and a rolled blanket strapped to it.
    const ry = roofY(-0.35)
    for (const sd of SIDES) {
      tube(k, 'chrome', [[sd * 0.2, ry + 0.034, -0.08], [sd * 0.2, ry + 0.04, -0.35], [sd * 0.2, ry + 0.034, -0.58]], 0.005, 14, 6)
      for (const z of [-0.1, -0.34, -0.56]) k.add('chrome', new CylinderGeometry(0.004, 0.006, 0.042, 8), [sd * 0.2, ry + 0.016, z])
    }
    for (let i = 0; i < 7; i++) k.add('chrome', rbox(0.4, 0.005, 0.007, 0.002), [0, ry + 0.022, -0.1 - i * 0.077])
    k.add('seat', rbox(0.2, 0.07, 0.15, 0.014), [-0.07, ry + 0.062, -0.2])
    k.add('waffle', rbox(0.17, 0.055, 0.13, 0.012), [0.05, ry + 0.054, -0.38])
    for (const x of [-0.14, 0.0]) k.add('amber', box(0.01, 0.072, 0.152), [x, ry + 0.062, -0.2])
    for (const x of [0.0, 0.1]) k.add('black', box(0.01, 0.057, 0.132), [x, ry + 0.054, -0.38])
    k.add('mint', new CylinderGeometry(0.036, 0.036, 0.28, 18), [0, ry + 0.06, -0.5], [0, 0, Math.PI / 2])
    for (const x of [-0.08, 0.08]) k.add('seat', new TorusGeometry(0.037, 0.004, 5, 18), [x, ry + 0.06, -0.5], [0, Math.PI / 2, 0])
  }

  // Tail: round lamps in chrome cups, the deck's handle, bumper, one pipe.
  const ly = wagon ? 0.236 : 0.232
  for (const sd of SIDES) {
    const x = wagon ? 0.31 : 0.268
    k.add('chrome', new CylinderGeometry(0.036, 0.038, 0.04, 20), [sd * x, ly, tz + 0.006], [Math.PI / 2, 0, 0])
    k.add('chrome', new TorusGeometry(0.031, 0.007, 8, 22), [sd * x, ly, tz - 0.014])
    k.add('tail', new SphereGeometry(0.028, 16, 10), [sd * x, ly, tz - 0.013], [0, 0, 0], [1, 1, 0.7])
    k.add('chrome', disc(0.009, 12), [sd * x, ly, tz - 0.034], [0, Math.PI, 0])
  }
  if (!wagon) {
    S.top('chrome', rbox(0.09, 0.016, 0.014, 0.005), 0, -0.655, 0.006)
    surfaceBand(k, S, 'chrome', 0, 0.01, -0.47, -0.63, 6)
  }
  chromeBumper(k, -1, tz - 0.004, 0.145, wagon ? 0.35 : 0.336, 0.15)
  k.add('chrome', new CylinderGeometry(0.015, 0.015, 0.07, 14), [0.22, 0.1, tz - 0.01], [Math.PI / 2, 0, 0])
  k.add('black', disc(0.012, 12), [0.22, 0.1, tz - 0.0455], [0, Math.PI, 0])
}

export const sedan55Geo = (k: Kit, _f: ExoticFit, h: ExoticHelpers) => sedan(k, h, 'family')
export const cab55Geo = (k: Kit, _f: ExoticFit, h: ExoticHelpers) => sedan(k, h, 'cab')
export const patrol55Geo = (k: Kit, _f: ExoticFit, h: ExoticHelpers) => sedan(k, h, 'patrol')
export const wagon55Geo = (k: Kit, _f: ExoticFit, h: ExoticHelpers) => sedan(k, h, 'wagon')
