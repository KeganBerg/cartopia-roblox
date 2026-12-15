import { CircleGeometry, ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, beam, canopy, lampPod, tube, wellX, type V3 } from './kit'

// Bonecrusher: a long, black funeral coach (the Catacombs' level-2 prize, Roblox only). A tall
// coachwork back with curtained side windows and blind landau quarters carrying chrome S-bars, a
// casket on brass rollers inside behind the glass, a roof crest of iron spikes and four urns at
// its corners; an upright grille with a skull at its heart, round lamps, a reaper's scythe for a
// hood ornament, and bumpers made of bones. Our own drawing; the name is invented.

export const HEARSE = { len: 1.7, wid: 0.74, wheel: 0.15 }

export function hearseGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = HEARSE.wheel
  const wz = HEARSE.len * 0.33
  const fz = 0.85
  const tz = -0.85

  // A long level body, square-shouldered, its sides falling straight.
  const body = new Loft([
    bodyRing(fz, 0.3, 0.1, 0.2, 0.222, 0.24, 0.232, true),
    bodyRing(0.84, 0.335, 0.09, 0.214, 0.236, 0.26, 0.244, true),
    bodyRing(0.79, 0.355, 0.085, 0.222, 0.246, 0.27, 0.254, true),
    bodyRing(0.6, 0.362, 0.085, 0.228, 0.252, 0.28, 0.264, true),
    bodyRing(0.3, 0.364, 0.085, 0.232, 0.256, 0.29, 0.27, true),
    bodyRing(-0.3, 0.364, 0.085, 0.232, 0.256, 0.29, 0.27, true),
    bodyRing(-0.7, 0.362, 0.087, 0.236, 0.262, 0.29, 0.27, true),
    bodyRing(-0.8, 0.354, 0.095, 0.236, 0.262, 0.28, 0.268, true),
    bodyRing(-0.84, 0.34, 0.102, 0.232, 0.256, 0.27, 0.264, true),
    bodyRing(tz, 0.32, 0.11, 0.228, 0.25, 0.25, 0.26, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The glass house: a raked windscreen over the cab, then the coach back standing tall and
  // level all the way to the tail, its back window upright.
  const glass = new Loft([
    glassRing(0.36, 0.33, 0.262, 0.3, 0.272, true),
    glassRing(0.28, 0.335, 0.266, 0.296, 0.38, true),
    glassRing(0.2, 0.338, 0.27, 0.3, 0.436, true),
    glassRing(0.06, 0.34, 0.27, 0.31, 0.456, true),
    glassRing(-0.3, 0.34, 0.27, 0.31, 0.46, true),
    glassRing(-0.7, 0.34, 0.27, 0.31, 0.46, true),
    glassRing(-0.82, 0.336, 0.27, 0.308, 0.456, true),
    glassRing(-0.835, 0.33, 0.27, 0.3, 0.44, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.2, -0.835], pillar: [0.36, 0.2], belt: [0.36, -0.83] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  const sideX = (z: number) => glass.near(z).pts[2][0]

  // The coach's sides: a black pillar behind the cab door, the curtained windows (deep
  // drapes gathered in folds behind the glass, a gold tie-back on each), and the blind landau
  // quarter at the back in paint, with its chrome S-bar.
  for (const sd of SIDES) {
    h.bar(k, 'black', [sd * 0.342, 0.275, 0.04], [sd * 0.31, roofY(0.04) - 0.01, 0.04], 0.03)
    for (let i = 0; i < 9; i++) {
      const z = -0.01 - i * 0.05
      k.add('seat', box(0.01, 0.15, 0.03), [sd * (sideX(z) - 0.012 + (i % 2) * 0.004), 0.36, z])
    }
    k.add('seat', box(0.01, 0.026, 0.46), [sd * (sideX(-0.22) - 0.008), 0.444, -0.22])
    for (const z of [-0.05, -0.39]) k.add('amber', new TorusGeometry(0.012, 0.004, 5, 10), [sd * (sideX(z) - 0.002), 0.33, z], [0, Math.PI / 2, 0])
    h.bar(k, 'black', [sd * 0.342, 0.275, -0.47], [sd * 0.31, roofY(-0.47) - 0.01, -0.47], 0.03)
    // The landau quarter, from the last window back.
    const quarter: [number, number][] = []
    for (let i = 0; i <= 8; i++) {
      const z = -0.48 - (0.35 * i) / 8
      quarter.push([z, 0.268])
    }
    for (let i = 8; i >= 0; i--) {
      const z = -0.48 - (0.35 * i) / 8
      quarter.push([z, roofY(z) - 0.01])
    }
    k.add('paint', slab(quarter.map(([z, y]) => [-sd * z, y]), 0.012), [sd * (sideX(-0.66) + 0.008), 0, 0], [0, (sd * Math.PI) / 2, 0])
    // The chrome S-bar on it, and its hinge buttons.
    const x = sd * (sideX(-0.66) + 0.016)
    tube(k, 'chrome', [[x, 0.42, -0.52], [x, 0.4, -0.6], [x, 0.36, -0.66], [x, 0.33, -0.72], [x, 0.31, -0.8]], 0.006, 24, 6)
    for (const [y, z] of [[0.42, -0.52], [0.31, -0.8]] as [number, number][]) k.add('chrome', new SphereGeometry(0.012, 10, 8), [x, y, z])
    // Carriage lamp on the quarter: a little lantern on a bracket.
    k.add('black', rbox(0.026, 0.05, 0.026, 0.004), [sd * (sideX(-0.53) + 0.03), 0.4, -0.53])
    k.add('amber', box(0.016, 0.032, 0.016), [sd * (sideX(-0.53) + 0.03), 0.4, -0.53])
    k.add('black', new ConeGeometry(0.02, 0.022, 4), [sd * (sideX(-0.53) + 0.03), 0.435, -0.53], [0, Math.PI / 4, 0])
    // Mirror on the cab door.
    h.bar(k, 'chrome', [sd * 0.33, 0.28, 0.27], [sd * 0.37, 0.3, 0.26], 0.006)
    k.add('chrome', rbox(0.03, 0.035, 0.05, 0.01), [sd * 0.38, 0.305, 0.26])
    // A chrome belt line, and the rocker.
    h.bar(k, 'chrome', [sd * 0.343, 0.272, 0.34], [sd * 0.343, 0.272, -0.83], 0.005)
  }

  // Inside: the driver's seats, a partition, then the casket on brass rollers, a wreath of
  // white lilies laid on its lid.
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.17, 0.12, 0.15, 0.14)
  k.add('dash', rbox(0.6, 0.05, 0.08, 0.02), [0, 0.27, 0.3])
  h.steering(k, 0.13, 0.29, 0.23)
  k.add('black', box(0.64, 0.2, 0.016), [0, 0.34, 0.0])
  k.add('dash', box(0.5, 0.012, 0.78), [0, 0.165, -0.42])
  for (const sd of SIDES) for (let i = 0; i < 6; i++) k.add('amber', new CylinderGeometry(0.008, 0.008, 0.05, 8), [sd * 0.1, 0.178, -0.1 - i * 0.13], [0, 0, Math.PI / 2])
  const casket: [number, number][] = [[-0.08, 0], [0.08, 0], [0.11, 0.5], [0.06, 0.7], [-0.06, 0.7], [-0.11, 0.5]]
  // (The casket's outline runs back from its head at z -0.06: turned to lie flat, pointing back.)
  k.add('wood', slab(casket, 0.08), [0, 0.215, -0.06], [-Math.PI / 2, 0, 0])
  k.add('wood', slab(casket.map(([a, b]) => [a * 0.94, b * 0.98 + 0.005] as [number, number]), 0.03), [0, 0.265, -0.06], [-Math.PI / 2, 0, 0])
  const halfW = (t: number) => (t <= 0.5 ? 0.08 + 0.06 * t : 0.11 - 0.25 * (t - 0.5))
  for (const sd of SIDES) for (const t of [0.14, 0.34, 0.52]) k.add('amber', box(0.008, 0.01, 0.04), [sd * (halfW(t) + 0.004), 0.215, -0.06 - t])
  k.add('amber', new TorusGeometry(0.03, 0.004, 5, 14), [0, 0.282, -0.3], [Math.PI / 2, 0, 0])
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2
    k.add('cream', new SphereGeometry(0.011, 8, 6), [Math.cos(a) * 0.045, 0.288, -0.46 + Math.sin(a) * 0.045])
  }
  k.add('mint', new TorusGeometry(0.045, 0.008, 5, 16), [0, 0.284, -0.46], [Math.PI / 2, 0, 0])

  // Roof: an iron crest round its edge, spiked, and an urn at each corner.
  for (const sd of SIDES) {
    const x = sd * (sideX(-0.3) - 0.03)
    h.bar(k, 'black', [x, roofY(0.12) + 0.03, 0.12], [x, roofY(-0.8) + 0.03, -0.8], 0.006)
    for (let z = 0.1; z > -0.81; z -= 0.06) {
      k.add('black', new CylinderGeometry(0.003, 0.003, 0.03, 6), [x, roofY(z) + 0.015, z])
      k.add('black', new ConeGeometry(0.007, 0.02, 4), [x, roofY(z) + 0.04, z])
    }
  }
  for (const z of [0.12, -0.8]) h.bar(k, 'black', [-(sideX(z) - 0.03), roofY(z) + 0.03, z], [sideX(z) - 0.03, roofY(z) + 0.03, z], 0.006)
  for (const sd of SIDES) for (const z of [0.12, -0.8]) {
    const x = sd * (sideX(z) - 0.03)
    const y = roofY(z)
    k.add('chrome', new CylinderGeometry(0.014, 0.02, 0.012, 12), [x, y + 0.006, z])
    k.add('chrome', new SphereGeometry(0.024, 12, 8), [x, y + 0.034, z], [0, 0, 0], [1, 1.2, 1])
    k.add('chrome', new ConeGeometry(0.008, 0.03, 8), [x, y + 0.072, z])
  }

  // Wheel arches with fenders hooding the tyres (as the Grandview Stretch's).
  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  const half = (ri: number, ro: number, drop = 0, seg = 22): [number, number][] => {
    const out: [number, number][] = []
    const at = (i: number) => -drop + (i / seg) * (Math.PI + 2 * drop)
    for (let i = 0; i <= seg; i++) out.push([Math.cos(at(i)) * ro, Math.sin(at(i)) * ro])
    for (let i = seg; i >= 0; i--) out.push([Math.cos(at(i)) * ri, Math.sin(at(i)) * ri])
    return out
  }
  const rIn = r + 0.02
  const rOut = r + 0.04
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    const x0 = 0.258
    const x1 = 0.432
    const mid = (x0 + x1) / 2
    k.add('paint', slab(half(rIn, rOut, -0.21), x1 - x0), [sd * mid, r, zz], [0, Math.PI / 2, 0])
    k.add('black', slab(half(rIn - 0.006, rIn + 0.001, -0.18), x1 - x0 - 0.012), [sd * (mid + 0.002), r, zz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(half(rIn - 0.004, rIn + 0.012, -0.15), 0.006), [sd * (x1 + 0.002), r, zz], [0, Math.PI / 2, 0])
  }

  // Hood: a chrome strip to the ornament, a reaper's scythe standing on a skull; the cowl vent.
  if (!fit.hood) band(k, S, 'chrome', 0, 0.012, 0.82, 0.4, 6, 0.003)
  const oy = S.y(0, 0.8)
  k.add('cream', new SphereGeometry(0.018, 12, 8), [0, oy + 0.014, 0.8], [0, 0, 0], [1, 0.9, 1.1])
  for (const sd of SIDES) k.add('black', new SphereGeometry(0.006, 6, 4), [sd * 0.007, oy + 0.017, 0.817])
  h.bar(k, 'chrome', [0, oy + 0.03, 0.8], [0, oy + 0.1, 0.79], 0.003)
  k.add('chrome', slab([[0, 0], [0.05, 0.012], [0.07, -0.01], [0.04, 0.0], [0, -0.008]], 0.003), [0, oy + 0.1, 0.79], [0, Math.PI / 2, 0])
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.38, 0.004)

  // Face: an upright chrome grille of fine bars with a skull at its middle, round lamps in
  // chrome pods either side, and a bumper of bones: a long bone across, its knuckled ends.
  const gout: [number, number][] = [[-0.12, 0], [0.12, 0], [0.12, 0.11], [0.06, 0.125], [0, 0.135], [-0.06, 0.125], [-0.12, 0.11]]
  const gin: [number, number][] = [[-0.104, 0.012], [0.104, 0.012], [0.104, 0.1], [-0.104, 0.1]]
  k.add('chrome', frame(gout, gin, 0.014), [0, 0.12, fz + 0.004])
  k.add('black', poly(gin), [0, 0.12, fz + 0.003])
  for (let i = 0; i < 13; i++) k.add('chrome', box(0.005, 0.088, 0.006), [-0.096 + i * 0.016, 0.176, fz + 0.004])
  k.add('cream', new SphereGeometry(0.034, 14, 10), [0, 0.185, fz + 0.012], [0, 0, 0], [1, 1.05, 0.55])
  k.add('cream', box(0.038, 0.022, 0.016), [0, 0.152, fz + 0.012])
  for (const sd of SIDES) k.add('black', new SphereGeometry(0.01, 8, 6), [sd * 0.013, 0.19, fz + 0.028], [0, 0, 0], [1, 1.2, 0.5])
  k.add('black', new ConeGeometry(0.006, 0.01, 3), [0, 0.172, fz + 0.03], [Math.PI, 0, 0])
  for (const sd of SIDES) {
    lampPod(k, sd * 0.22, 0.19, fz + 0.002, 0.034, 1)
    k.add('amber', rbox(0.03, 0.02, 0.006, 0.006), [sd * 0.31, 0.15, fz - 0.006])
  }
  const boneBar = (y: number, z: number, dir: 1 | -1) => {
    k.add('cream', new CylinderGeometry(0.016, 0.016, 0.58, 12), [0, y, z], [0, 0, Math.PI / 2])
    for (const sd of SIDES) for (const dy of [-0.014, 0.014]) k.add('cream', new SphereGeometry(0.022, 10, 8), [sd * 0.3, y + dy, z])
    k.add('cream', new SphereGeometry(0.02, 10, 8), [0, y, z + dir * 0.004], [0, 0, 0], [1.6, 1, 1])
  }
  if (!fit.kit) boneBar(0.105, fz + 0.03, 1)
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.072, fz + 0.03])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.072, fz + 0.034])

  // Back: the tall back door with its window (the casket behind it), a chrome cross-bar, slim
  // tail lamps, and the bone bumper.
  k.add('chrome', box(0.5, 0.008, 0.006), [0, 0.3, tz - 0.004])
  for (const sd of SIDES) {
    k.add('black', rbox(0.05, 0.13, 0.008, 0.008), [sd * 0.27, 0.2, tz - 0.001])
    k.add('tail', rbox(0.04, 0.12, 0.006, 0.006), [sd * 0.27, 0.2, tz - 0.004])
  }
  S.top('chrome', box(0.56, 0.01, 0.004), 0, -0.83, 0.004)
  if (!fit.kit) boneBar(0.115, tz - 0.03, -1)
  k.add('chrome', rbox(0.12, 0.034, 0.004, 0.004), [0, 0.165, tz - 0.002])
  k.add('black', box(0.11, 0.024, 0.002), [0, 0.165, tz - 0.007])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.05, 14), [sd * 0.2, 0.075, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.011, 14), [sd * 0.2, 0.075, tz - 0.0355], [0, Math.PI, 0])
  }

  // Sides: door cuts with chrome handles, a crest of crossed bones on each quarter, a pinstripe.
  for (const sd of SIDES) {
    for (const z of [0.36, 0.04]) S.wall('dark', plane(0.004, 0.16), sd, z, 0.165, 0.003)
    S.wall('chrome', rbox(0.05, 0.01, 0.008, 0.004), sd, 0.08, 0.235, 0.003)
    if (!fit.kit) k.add('chrome', rbox(0.012, 0.022, wz * 2 - R * 2.3, 0.006), [sd * (S.side(0) + 0.002), 0.1, 0])
    for (const tilt of [0.6, -0.6]) S.wall('cream', box(0.07, 0.008, 0.004), sd, -0.3, 0.2, 0.003, tilt)
    S.wall('cream', new CircleGeometry(0.016, 10), sd, -0.3, 0.2, 0.005)
    S.wall('stripe', plane(1.2, 0.008), sd, -0.15, 0.248, 0.002)
    S.wall('amber', plane(0.035, 0.012), sd, 0.8, 0.16, 0.003)
  }

  // Roof stripe.
  for (let z = 0.16; z > -0.8; z -= 0.05) k.add('stripe', box(0.06, 0.004, 0.051), [0, roofY(z) + 0.002, z])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
  void beam
}
