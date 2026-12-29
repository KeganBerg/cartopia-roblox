import { CylinderGeometry, ExtrudeGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, decal, tube, wellX, type V3 } from './kit'

// The Breakaway: the car nobody can catch (Roblox only). A long-tailed racer that snapped its tow chain
// one night and has driven itself round the map ever since. A low drooped nose with narrowed
// lamps, high round fenders, a small cabin, and a tail that runs far out behind the rear
// wheels between two tall fins with a wing across them. A snapped tow chain hangs off each end, and
// on its doors, a tally scratched down to bare metal: one mark for every driver it has outrun.
// Our own drawing; the name is invented.

export const BREAKAWAY = { len: 1.72, wid: 0.88, wheel: 0.155 }

const BARE: Part = 'chrome'

// A blade standing along the car, outline (z, y), t thick.
const fin = (pts: [number, number][], t: number) => new ExtrudeGeometry(new Shape(pts.map(([z, y]) => new Vector2(z, y))), { depth: t, bevelEnabled: false }).translate(0, 0, -t / 2).rotateY(-Math.PI / 2)

// A chain through points, each link turned a quarter from the last.
function chain(k: Kit, pts: V3[], r = 0.0135) {
  pts.forEach(([x, y, z], i) => {
    const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)]
    const pitch = Math.atan2(b[1] - a[1], Math.hypot(b[0] - a[0], b[2] - a[2]))
    const yaw = Math.atan2(b[0] - a[0], b[2] - a[2])
    const g = new TorusGeometry(r, r * 0.3, 6, 14)
    g.scale(1.45, 1, 1).rotateX(i % 2 ? Math.PI / 2 : 0).rotateY(-Math.PI / 2).rotateX(-pitch).rotateY(yaw)
    k.add(BARE, g, [x, y, z])
  })
}

export function breakawayGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = BREAKAWAY.wheel
  const wz = BREAKAWAY.len * 0.33 - 0.03
  const fz = 0.86, tz = -0.9

  const body = new Loft([
    bodyRing(fz, 0.29, 0.07, 0.1, 0.116, 0.1, 0.12, true),
    bodyRing(0.82, 0.37, 0.062, 0.145, 0.17, 0.13, 0.15, true),
    bodyRing(0.72, 0.42, 0.058, 0.238, 0.292, 0.16, 0.186, true),
    bodyRing(0.61, 0.436, 0.056, 0.29, 0.348, 0.18, 0.212, true),
    bodyRing(0.5, 0.436, 0.056, 0.296, 0.354, 0.195, 0.232, true),
    bodyRing(0.37, 0.424, 0.056, 0.254, 0.31, 0.21, 0.246, true),
    bodyRing(0.2, 0.404, 0.056, 0.2, 0.244, 0.22, 0.25, true),
    bodyRing(0.02, 0.4, 0.056, 0.196, 0.238, 0.23, 0.25, true),
    bodyRing(-0.16, 0.41, 0.056, 0.216, 0.264, 0.23, 0.256, true),
    bodyRing(-0.32, 0.436, 0.058, 0.274, 0.334, 0.23, 0.272, true),
    bodyRing(-0.46, 0.446, 0.06, 0.304, 0.366, 0.23, 0.284, true),
    bodyRing(-0.58, 0.444, 0.064, 0.304, 0.364, 0.23, 0.284, true),
    bodyRing(-0.7, 0.428, 0.072, 0.276, 0.328, 0.23, 0.272, true),
    bodyRing(-0.82, 0.402, 0.086, 0.236, 0.276, 0.22, 0.252, true),
    bodyRing(tz, 0.384, 0.1, 0.222, 0.254, 0.21, 0.24, true),
  ], 6)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The cabin: small, round and well forward, its roof running down into the long tail.
  const glass = new Loft([
    glassRing(0.35, 0.21, 0.228, 0.17, 0.236, true),
    glassRing(0.26, 0.262, 0.232, 0.2, 0.31, true),
    glassRing(0.16, 0.286, 0.232, 0.212, 0.374, true),
    glassRing(0.04, 0.294, 0.232, 0.212, 0.404, true),
    glassRing(-0.08, 0.288, 0.234, 0.204, 0.4, true),
    glassRing(-0.22, 0.262, 0.24, 0.184, 0.372, true),
    glassRing(-0.36, 0.224, 0.25, 0.156, 0.334, true),
    glassRing(-0.5, 0.18, 0.258, 0.122, 0.3, true),
    glassRing(-0.6, 0.14, 0.258, 0.09, 0.276, true),
  ], 6)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.12, -0.52], pillar: [0.35, 0.12], belt: [0.33, -0.28], mirror: [0.27, 0.27, 0.262] })
  const top = (z: number) => glass.near(z).pts[4][1]
  interior(k, h, -0.02, 0.2)

  const R = 0.18
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Black slats down the back of the roof, over the engine.
  for (let i = 0; i < 9; i++) {
    const z = -0.17 - i * 0.041
    const w = (glass.near(z).pts[2][0] - 0.036) * 2
    k.add('black', rbox(w, 0.007, 0.028, 0.003), [0, top(z) + 0.015, z], [0.34, 0, 0])
  }
  // A roof scoop feeding it.
  k.add('paint', rbox(0.13, 0.036, 0.15, 0.014), [0, top(-0.04) + 0.022, -0.05])
  k.add('black', box(0.1, 0.022, 0.004), [0, top(0.02) + 0.024, 0.026])

  // A black bay at each corner of the nose.
  for (const sd of SIDES) {
    k.add('black', decal(S, [[sd * 0.215, 0.795], [sd * 0.345, 0.765], [sd * 0.365, 0.655], [sd * 0.25, 0.685]], 0.003, 6))
    // Three slim blades of light raked across it, not round lamps: narrowed eyes.
    for (const [u, w] of [[0.1, 0.24], [0.45, 0.16], [0.7, 0.1]] as [number, number][]) {
      const at = (e: number, v: number): [number, number] => [sd * (0.228 + e * 0.122 + v * 0.02), 0.782 - e * 0.028 - v * 0.105]
      k.add('lamp', decal(S, [at(0.06, u), at(0.94, u), at(0.94, u + w), at(0.06, u + w)], 0.0075, 6))
    }
    k.add('amber', rbox(0.06, 0.014, 0.008, 0.003), [sd * 0.2, 0.093, fz + 0.002])
  }
  // The mouth, and the tow ring the front chain still hangs from.
  k.add('black', rbox(0.3, 0.03, 0.014, 0.008), [0, 0.092, fz - 0.001])
  if (!fit.kit) k.add('black', rbox(0.72, 0.012, 0.12, 0.004), [0, 0.058, fz - 0.045])
  k.add('paint', new TorusGeometry(0.02, 0.0055, 7, 18), [0.16, 0.128, fz + 0.008])
  chain(k, [[0.16, 0.11, fz + 0.018], [0.161, 0.089, fz + 0.021], [0.163, 0.068, fz + 0.022], [0.165, 0.047, fz + 0.024]], 0.0125)

  for (const sd of SIDES) {
    // The door: its shut lines, a leather pull, and the tally of everyone it has outrun.
    S.wall('black', plane(0.004, 0.13), sd, 0.235, 0.134, 0.003)
    S.wall('black', plane(0.004, 0.13), sd, -0.14, 0.134, 0.003)
    for (let g = 0; g < 5; g++) {
      const z0 = 0.2 - g * 0.066
      const put = (z: number, y: number, l: number, rz: number) => S.wall(BARE, box(0.0055, l, 0.003), sd, z, y, 0.003, rz)
      const n = g === 4 ? 2 : 4
      for (let i = 0; i < n; i++) put(z0 - i * 0.0115, 0.146 + ((g * 3 + i * 5) % 3) * 0.002, 0.05, ((g + i * 2) % 3 - 1) * 0.06)
      if (n === 4) put(z0 - 0.017, 0.147, 0.066, 0.95)
    }
    // Scrapes down to the metal along the flank behind the door, from the night it got loose.
    for (const [z, y, l] of [[-0.2, 0.17, 0.09], [-0.215, 0.158, 0.06], [-0.19, 0.147, 0.11]] as V3[]) S.wall(BARE, box(l, 0.0035, 0.002), sd, z, y, 0.003, 0.06)
    // The gill behind the front wheel.
    for (let i = 0; i < 4; i++) S.wall('black', rbox(0.01, 0.075, 0.006, 0.002), sd, 0.335 - i * 0.019, 0.15, 0.002, -0.24)
    if (!fit.kit) k.add('black', rbox(0.02, 0.022, 0.62, 0.006), [sd * (S.side(0.02) - 0.002), 0.064, 0.02])
    // Two pipes out of the side ahead of the rear wheel.
    if (!fit.exhaust) for (let i = 0; i < 2; i++) {
      const y = 0.092, z = -0.17 - i * 0.05
      const x = S.side(z)
      tube(k, BARE, [[sd * (x - 0.03), y + 0.006, z + 0.05], [sd * (x + 0.006), y, z + 0.016], [sd * (x + 0.022), y, z - 0.012]], 0.0145, 8, 10)
      k.add('black', disc(0.0115, 12), [sd * (x + 0.0228), y, z - 0.0145], [0, Math.PI - sd * 0.5, 0])
    }
  }

  // The tail: a tall fin each side with the wing across them.
  if (!fit.spoiler) {
    for (const sd of SIDES) {
      const x = 0.345
      const y0 = S.y(x, -0.56) - 0.02
      k.add('paint', fin([[-0.5, y0], [-0.68, y0 + 0.13], [-0.8, y0 + 0.19], [-0.965, y0 + 0.19], [-0.94, 0.2], [-0.7, 0.23]], 0.016), [sd * x, 0, 0])
      k.add('black', fin([[-0.74, y0 + 0.165], [-0.8, y0 + 0.196], [-0.97, y0 + 0.196], [-0.965, y0 + 0.165]], 0.0185), [sd * x, 0, 0])
    }
    const y = S.y(0.345, -0.56) + 0.128
    k.add('black', rbox(0.676, 0.014, 0.13, 0.006), [0, y, -0.885], [0.13, 0, 0])
    k.add('paint', rbox(0.676, 0.012, 0.034, 0.005), [0, y + 0.018, -0.954], [0.5, 0, 0])
    k.add('tail', box(0.2, 0.006, 0.004), [0, y + 0.013, -0.973])
  }

  // The back: four round tail lamps in a black panel, a deep diffuser, and the tow ring with the
  // chain it snapped.
  k.add('black', rbox(0.68, 0.098, 0.012, 0.012), [0, 0.182, tz - 0.001])
  for (const sd of SIDES) for (const x of [0.176, 0.258]) {
    k.add('dark', new CylinderGeometry(0.036, 0.036, 0.014, 20), [sd * x, 0.186, tz - 0.008], [Math.PI / 2, 0, 0])
    k.add('tail', disc(0.03, 20), [sd * x, 0.186, tz - 0.0155], [0, Math.PI, 0])
    k.add(BARE, new TorusGeometry(0.033, 0.0036, 6, 22), [sd * x, 0.186, tz - 0.015])
    k.add('black', disc(0.009, 12), [sd * x, 0.186, tz - 0.0162], [0, Math.PI, 0])
  }
  for (let i = -4; i <= 4; i++) k.add('dark', box(0.004, 0.062, 0.006), [i * 0.031, 0.185, tz - 0.009])
  if (!fit.kit) {
    k.add('black', box(0.66, 0.014, 0.16), [0, 0.09, tz + 0.05], [0.22, 0, 0])
    for (let i = -3; i <= 3; i++) k.add('black', box(0.006, 0.05, 0.14), [i * 0.09, 0.09, tz + 0.03], [0.1, 0, 0])
  }
  k.add('black', rbox(0.05, 0.034, 0.03, 0.006), [0, 0.118, tz - 0.01])
  k.add('paint', new TorusGeometry(0.023, 0.0065, 8, 20), [0, 0.104, tz - 0.028], [0, 0, 0])
  chain(k, [
    [0, 0.082, tz - 0.034], [0.002, 0.059, tz - 0.043], [0.004, 0.037, tz - 0.058], [0.008, 0.021, tz - 0.079],
    [0.013, 0.013, tz - 0.104], [0.012, 0.012, tz - 0.131], [0.004, 0.012, tz - 0.157], [-0.008, 0.012, tz - 0.182], [-0.022, 0.012, tz - 0.205],
  ], 0.0165)

  // Stripes (only when painted on) along the roof.
  for (const sd of SIDES) for (let z = 0.1; z > -0.12; z -= 0.045) k.add('stripe', box(0.034, 0.004, 0.046), [sd * 0.095, top(z) + 0.0125, z])
  void beam
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
