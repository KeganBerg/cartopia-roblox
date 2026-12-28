import { CylinderGeometry, ExtrudeGeometry, Matrix4, Shape, SphereGeometry, TorusGeometry, Vector2, Vector3 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, decal, sheet, tube, wellX, type V3 } from './kit'
import { arch, swell, type Swell } from './basilisk'

// Maelstrom: the prize at the bottom of the sea in Fathom, the drowned town between Velora and
// Mango Key (Roblox only, Kegan's approved plan 2026-12-27). A very low deep blue supercar drawn
// like a manta ray, fitted out like a bathysphere: two curled fins either side of a wide mouth,
// one long glass bubble in brass hoops with no roof at all, bolted brass portholes for headlamps
// and in its flanks, a whirlpool of light inlaid in the hood, ripples of light along the doors,
// gills, two brass air tanks lying behind the glass, a whale's flukes for a wing and a brass
// propeller in a shroud between the tail lamps. Our own drawing; the name is an old word for a
// whirlpool.

export const MAELSTROM = { len: 1.54, wid: 0.88, wheel: 0.15 }

// Brass is the kit's 'waffle' colour; the light in the water is 'display'.
const BRASS = 'waffle' as const
const GLOW = 'display' as const

// The bubble's half ring at z: w wide at its foot (y base), its top at yt, round all the way over.
function bubble(z: number, w: number, base: number, yt: number): Section {
  const pts: Pt[] = [[0, base]]
  for (let i = 0; i <= 6; i++) {
    const a = (i / 6) * (Math.PI / 2)
    pts.push([i === 6 ? 0 : Math.pow(Math.cos(a), 0.72) * w, base + Math.pow(Math.sin(a), 0.86) * (yt - base)])
  }
  return { z, pts }
}

// A flat plate of the given outline (x, z), `t` thick, its top at y = 0.
const slab = (pts: [number, number][], t: number) => new ExtrudeGeometry(new Shape(pts.map(([x, z]) => new Vector2(x, z))), { depth: t, bevelEnabled: false }).rotateX(Math.PI / 2)

// A porthole at p looking along n: a heavy brass ring with bolts round it, a dark seat and a lens
// that swells a little. `cross` puts a guard across it, the way a diver's helmet has one.
function porthole(k: Kit, p: V3, n: V3, r: number, lens: Part, bolts = 8, cross = false) {
  const dir = new Vector3(...n).normalize()
  const x = new Vector3(0, 1, 0).cross(dir).normalize()
  const y = new Vector3().crossVectors(dir, x)
  const at = new Matrix4().makeBasis(x, y, dir).setPosition(...p)
  const put = (part: Part, g: Parameters<Kit['add']>[1]) => k.add(part, g.applyMatrix4(at))
  put(BRASS, new CylinderGeometry(r * 1.34, r * 1.46, r * 0.5, 24, 1).rotateX(Math.PI / 2).translate(0, 0, -r * 0.12))
  put(BRASS, new TorusGeometry(r * 1.06, r * 0.17, 8, 28).translate(0, 0, r * 0.16))
  put('black', disc(r, 24).translate(0, 0, r * 0.15))
  put(lens, new SphereGeometry(r * 0.9, 20, 6, 0, Math.PI * 2, 0, Math.PI / 2).rotateX(Math.PI / 2).scale(1, 1, 0.34).translate(0, 0, r * 0.17))
  for (let i = 0; i < bolts; i++) {
    const a = ((i + 0.5) / bolts) * Math.PI * 2
    put('chrome', new CylinderGeometry(r * 0.075, r * 0.09, r * 0.12, 6).rotateX(Math.PI / 2).translate(Math.cos(a) * r * 1.29, Math.sin(a) * r * 1.29, r * 0.17))
  }
  if (cross) for (const turn of [Math.PI / 4, -Math.PI / 4]) {
    put(BRASS, new TorusGeometry(r * 1.02, r * 0.055, 5, 14, Math.PI).rotateX(Math.PI / 2).scale(1, 1, 0.5).rotateZ(turn).translate(0, 0, r * 0.17))
  }
}

export function maelstromGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = MAELSTROM.wheel
  const wz = MAELSTROM.len * 0.33
  const fz = 0.75
  const tz = -0.76

  // Body: a ray's flat wide front, shoulders running back from it in one line, a waist and big
  // haunches.
  const body = new Loft([
    bodyRing(fz, 0.27, 0.1, 0.142, 0.156, 0.18, 0.162, true),
    bodyRing(0.72, 0.345, 0.082, 0.17, 0.19, 0.2, 0.182, true),
    bodyRing(0.65, 0.41, 0.074, 0.224, 0.25, 0.22, 0.2, true),
    bodyRing(0.57, 0.436, 0.07, 0.292, 0.324, 0.23, 0.212, true),
    bodyRing(0.47, 0.442, 0.07, 0.304, 0.338, 0.24, 0.224, true),
    bodyRing(0.36, 0.426, 0.07, 0.284, 0.316, 0.24, 0.236, true),
    bodyRing(0.2, 0.386, 0.07, 0.24, 0.264, 0.26, 0.25, true),
    bodyRing(0.04, 0.37, 0.07, 0.236, 0.26, 0.28, 0.256, true),
    bodyRing(-0.12, 0.38, 0.07, 0.248, 0.274, 0.28, 0.262, true),
    bodyRing(-0.28, 0.42, 0.07, 0.274, 0.306, 0.27, 0.27, true),
    bodyRing(-0.44, 0.45, 0.072, 0.298, 0.332, 0.26, 0.274, true),
    bodyRing(-0.57, 0.442, 0.078, 0.29, 0.322, 0.25, 0.27, true),
    bodyRing(-0.68, 0.398, 0.094, 0.27, 0.298, 0.24, 0.266, true),
    bodyRing(tz, 0.345, 0.116, 0.248, 0.272, 0.22, 0.256, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The bubble: glass from the hood to the tail, held in brass.
  const glass = new Loft([
    bubble(0.365, 0.165, 0.228, 0.243),
    bubble(0.315, 0.228, 0.232, 0.282),
    bubble(0.22, 0.272, 0.238, 0.334),
    bubble(0.1, 0.29, 0.244, 0.384),
    bubble(-0.03, 0.3, 0.25, 0.408),
    bubble(-0.16, 0.292, 0.258, 0.402),
    bubble(-0.28, 0.266, 0.262, 0.374),
    bubble(-0.38, 0.216, 0.264, 0.332),
    bubble(-0.45, 0.14, 0.264, 0.29),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const over = (z: number, out: number): V3[] => {
    const half = glass.near(z).pts.slice(1).map(([x, y]) => [x + (x > 0.001 ? out : 0), y + out * 0.6, z] as V3)
    return [...half.map(([x, y, q]) => [-x, y, q] as V3), ...half.slice(0, -1).reverse()]
  }
  for (const z of [0.165, -0.2]) {
    tube(k, BRASS, over(z, 0.002), 0.0085, 40, 6)
    // Bolts along each hoop.
    over(z, 0.009).forEach((p, i) => { if (i % 2 === 1) k.add('chrome', new SphereGeometry(0.0055, 8, 6), p) })
  }
  // The rail round its foot, right the way round, on a flat bolted flange like a porthole's (which
  // also hides the corners of the hole furnish.ts cuts in the body for the cabin's tub).
  const foot: V3[] = [[0, S.y(0, 0.378) + 0.004, 0.378]]
  for (let i = 0; i <= 18; i++) {
    const z = 0.365 - (i / 18) * 0.815
    const x = glass.near(z).pts[1][0]
    foot.push([x + 0.004, Math.max(glass.near(z).pts[1][1], S.y(x, z)) + 0.004, z])
  }
  foot.push([0, S.y(0, -0.468) + 0.006, -0.468])
  const ring = [...foot, ...foot.slice(1, -1).reverse().map(([x, y, z]) => [-x, y, z] as V3)]
  tube(k, BRASS, [...ring, ring[0]], 0.0085, 84, 6)
  const flange = [...ring, ring[0]].map(([x, , z], i) => {
    const a = ring[(i + ring.length - 1) % ring.length], b = ring[(i + 1) % ring.length]
    const l = Math.hypot(b[0] - a[0], b[2] - a[2]) || 1
    // (Out from the ring, which runs clockwise seen from over it.)
    const nx = (b[2] - a[2]) / l * -1, nz = (b[0] - a[0]) / l
    if (i > 0 && i < ring.length && i % 3 === 0) {
      const bx = x + nx * 0.022, bz = z + nz * 0.022
      k.add('chrome', new SphereGeometry(0.0055, 8, 5), [bx, S.y(bx, bz) + 0.004, bz])
    }
    return [-0.012, 0.014, 0.034, 0.038].map((q, j) => { const px = x + nx * q, pz = z + nz * q; return [px, S.y(px, pz) + (j === 3 ? -0.002 : 0.004), pz] as V3 })
  })
  k.add(BRASS, sheet(flange, [0, 1, 0]))
  for (const sd of SIDES) {
    // The body's inside, dark, for whatever shows past the doors through all that glass.
    const lining: V3[][] = []
    for (let i = 0; i <= 10; i++) {
      const z = 0.29 - (i / 10) * 0.6
      const p = body.near(z).pts
      const x = glass.near(z).pts[1][0]
      lining.push([[0, 0.075, z], [sd * 0.2, 0.075, z], [sd * (p[3][0] - 0.02), 0.075, z], [sd * (p[3][0] - 0.02), p[3][1] - 0.012, z], [sd * (x + 0.01), S.y(x + 0.01, z) - 0.006, z]])
    }
    k.add('black', sheet(lining, [-sd * 0.8, 0.6, 0]))
    // A mirror on a brass stalk.
    tube(k, BRASS, [[sd * 0.27, 0.262, 0.2], [sd * 0.33, 0.293, 0.198], [sd * 0.365, 0.302, 0.19]], 0.0055, 8, 6)
    k.add('paint', new SphereGeometry(1, 14, 10), [sd * 0.392, 0.306, 0.185], [0, 0, 0], [0.04, 0.022, 0.026])
    k.add(BRASS, new TorusGeometry(0.02, 0.003, 5, 18), [sd * 0.392, 0.306, 0.166], [0, 0, 0], [1.75, 0.95, 1])
    k.add('chrome', disc(0.019, 16), [sd * 0.392, 0.306, 0.1645], [0, Math.PI, 0], [1.75, 0.95, 1])
  }
  // A backbone of brass along the middle, from the hoop behind the seats down to the tanks.
  tube(k, BRASS, [-0.2, -0.27, -0.34, -0.4, -0.45].map((z) => [0, glass.near(z).pts[7][1] + 0.002, z] as V3), 0.0075, 18, 6)
  interior(k, h, -0.1, 0.17)

  // Wheels: wells, the body swelling over each tyre, a brass edge.
  const R = 0.177
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), BRASS, 0.01)
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const w: Swell = { sd, zz, cy: r, R, x0: 0.33, x1: 0.46, fore: zz > 0 ? 0.05 : 0.075, aft: zz > 0 ? 0.1 : 0.05 }
    swell(k, w)
    k.add('black', disc(r * 0.97, 32), [sd * (wellX(S, zz, R) + 0.004), r, zz], [0, (sd * Math.PI) / 2, 0])
    arch(k, BRASS, sd, zz, r, 0.1665, 0.456, 0.464, 0, 0.018)
  }

  if (!fit.hood) {
    // The whirlpool in the hood: three arms winding in to a brass eye.
    const cz = 0.553
    const arm = (from: number, part: Part, rad: number) => {
      const pts: V3[] = []
      for (let i = 0; i <= 30; i++) {
        const t = i / 30
        const a = from + t * Math.PI * 2.3
        const q = 0.022 + 0.108 * Math.pow(t, 1.25)
        const x = Math.cos(a) * q, z = cz + Math.sin(a) * q * 0.98
        pts.push([x, S.y(x, z) + 0.0015, z])
      }
      tube(k, part, pts, rad, 60, 5)
    }
    for (let i = 0; i < 3; i++) {
      arm((i / 3) * Math.PI * 2, GLOW, 0.0042)
      arm((i / 3) * Math.PI * 2 + 0.36, BRASS, 0.0026)
    }
    const sl = (S.y(0, cz + 0.02) - S.y(0, cz - 0.02)) / 0.04
    porthole(k, [0, S.y(0, cz) + 0.003, cz], [0, 1, -sl], 0.0165, GLOW, 6)
    // Its shut lines, curving in to the glass.
    for (const sd of SIDES) tube(k, 'black', ([[0.2, 0.7], [0.215, 0.62], [0.222, 0.53], [0.215, 0.44], [0.2, 0.385]] as [number, number][]).map(([x, z]) => [sd * x, S.y(x, z) + 0.0005, z] as V3), 0.0018, 16, 4)
  }

  for (const sd of SIDES) {
    // Ripples of light along the doors, each shorter and flatter than the one above.
    for (let i = 0; i < 3; i++) {
      const pts: V3[] = []
      const z0 = 0.245 - i * 0.02, z1 = -0.13 - i * 0.03
      for (let j = 0; j <= 36; j++) {
        const t = j / 36
        const z = z0 + (z1 - z0) * t
        const swellIn = Math.sin(Math.PI * Math.min(1, 0.08 + t))
        pts.push([sd * (S.side(z) + 0.0035), 0.196 - i * 0.027 + (0.0125 - i * 0.0025) * swellIn * Math.sin(t * Math.PI * 5 + i * 0.9), z])
      }
      tube(k, i === 1 ? BRASS : GLOW, pts, i === 1 ? 0.003 : 0.0042, 64, 5)
    }
    // A porthole in the flank, lit from inside.
    const pz = -0.205, py = 0.198
    porthole(k, [sd * (S.side(pz) + 0.002), py, pz], [sd, 0.05, Math.sin(-S.yaw(pz)) * 1], 0.032, GLOW, 8)
    // The door's shut line and a brass pull.
    S.wall('black', plane(0.004, 0.125), sd, 0.225, 0.178, 0.003, 0.12)
    S.wall('black', plane(0.004, 0.1), sd, -0.142, 0.17, 0.003, -0.1)
    S.wall(BRASS, rbox(0.045, 0.008, 0.011, 0.003), sd, -0.075, 0.226, 0.004)
    // Gills over the haunch, open to the engine.
    for (let g = 0; g < 5; g++) {
      const z = -0.3 - g * 0.03
      const l = 0.058 - Math.abs(g - 1.5) * 0.006
      S.top('black', poly([[-l / 2, -0.005], [l / 2, -0.002], [l / 2, 0.005], [-l / 2, 0.002]]), sd * 0.305, z, 0.0025, sd * 0.42)
      S.top(BRASS, box(l, 0.0035, 0.004), sd * 0.305, z - 0.0085, 0.003, sd * 0.42)
    }
    if (!fit.kit) {
      // The sill: a black running board with a brass rail, like a boat's rubbing strake.
      k.add('black', rbox(0.034, 0.028, 0.56, 0.009), [sd * (S.side(0) + 0.003), 0.08, 0])
      tube(k, BRASS, [0.275, 0.16, 0.05, -0.06, -0.17, -0.275].map((z) => [sd * (S.side(z) + 0.018), 0.097, z] as V3), 0.0055, 18, 6)
    }

    // Headlamps: a diver's helmet's portholes, guard and all.
    const hx = 0.297, hz = 0.668
    porthole(k, [sd * hx, S.y(hx, hz) + 0.012, hz + 0.012], [sd * 0.2, 0.62, 1], 0.041, 'lamp', 10, true)

    // The ray's own two fins, curling forward and in either side of the mouth.
    const spineAt: V3[] = [[0.29, 0.132, 0.69], [0.302, 0.131, 0.745], [0.294, 0.128, 0.79], [0.268, 0.122, 0.824], [0.234, 0.114, 0.842]]
    const wide = [0.052, 0.05, 0.043, 0.032, 0.012]
    for (const up of [1, -1]) {
      const grid = spineAt.map(([x, y, z], i) => {
        const a = spineAt[Math.max(0, i - 1)], b = spineAt[Math.min(4, i + 1)]
        const len = Math.hypot(b[0] - a[0], b[2] - a[2])
        const nx = (b[2] - a[2]) / len, nz = -(b[0] - a[0]) / len
        return [-1, -0.72, -0.3, 0.3, 0.72, 1].map((q) => [sd * (x + nx * wide[i] * q), y + up * 0.021 * (1 - q * q) * (wide[i] / 0.05), z + nz * wide[i] * q] as V3)
      })
      k.add('paint', sheet(grid, [0, up, 0]))
    }
    k.add(BRASS, new SphereGeometry(0.0125, 12, 8), [sd * 0.23, 0.1135, 0.8435], [0, 0, 0], [1.2, 0.7, 1])
    tube(k, GLOW, spineAt.map(([x, y, z], i) => [sd * x, y + 0.0215 * (wide[i] / 0.05), z] as V3), 0.0032, 16, 5)
  }

  // The mouth: a wide dark scoop with brass bars standing in it and a line of light along its lip.
  k.add('black', poly([[-0.225, 0.103], [0.225, 0.103], [0.205, 0.143], [-0.205, 0.143]]), [0, 0, fz + 0.002])
  for (let i = -6; i <= 6; i++) k.add(BRASS, new CylinderGeometry(0.0032, 0.0032, 0.038, 8), [i * 0.031, 0.123, fz + 0.006])
  tube(k, BRASS, [[-0.235, 0.146, fz], [-0.12, 0.1485, fz + 0.006], [0, 0.149, fz + 0.008], [0.12, 0.1485, fz + 0.006], [0.235, 0.146, fz]], 0.0055, 28, 6)
  tube(k, GLOW, [[-0.21, 0.101, fz + 0.003], [0, 0.101, fz + 0.009], [0.21, 0.101, fz + 0.003]], 0.0038, 20, 5)
  if (!fit.kit) {
    const edge: [number, number][] = [[0, 0.8], [0.1, 0.798], [0.18, 0.8], [0.25, 0.806], [0.31, 0.782], [0.36, 0.73], [0.385, 0.67]]
    const whole = [...edge.slice(1).reverse().map(([x, z]) => [-x, z] as [number, number]), ...edge]
    k.add('black', slab([...whole, [0.36, 0.63], [-0.36, 0.63]], 0.012), [0, 0.08, 0])
    tube(k, BRASS, whole.map(([x, z]) => [x, 0.074, z] as V3), 0.0045, 44, 6)
  }

  // Behind the glass: a dark well with two brass air tanks strapped down in it, a hose from each
  // and a gauge between them.
  k.add('black', decal(S, [[-0.15, -0.455], [0.15, -0.455], [0.16, -0.715], [-0.16, -0.715]], 0.0025, 6))
  for (const sd of SIDES) {
    tube(k, BRASS, [-0.455, -0.52, -0.6, -0.66, -0.715].map((z) => { const x = sd * (0.15 + ((-0.455 - z) / 0.26) * 0.01); return [x, S.y(x, z) + 0.003, z] as V3 }), 0.004, 14, 5)
    const ty = 0.292, x = sd * 0.074
    k.add(BRASS, new CylinderGeometry(0.036, 0.036, 0.17, 20).rotateX(Math.PI / 2), [x, ty, -0.585])
    for (const e of [-1, 1]) {
      k.add(BRASS, new SphereGeometry(0.036, 20, 10), [x, ty, -0.585 + e * 0.085], [0, 0, 0], [1, 1, 0.7])
      k.add('black', new CylinderGeometry(0.0395, 0.0395, 0.016, 20).rotateX(Math.PI / 2), [x, ty, -0.585 + e * 0.045])
    }
    k.add('chrome', new CylinderGeometry(0.009, 0.011, 0.024, 10).rotateX(Math.PI / 2), [x, ty, -0.7])
    tube(k, 'rubber', [[x, ty, -0.708], [x + sd * 0.025, ty + 0.002, -0.722], [x + sd * 0.055, ty - 0.008, -0.7], [x + sd * 0.068, ty - 0.022, -0.66]], 0.0065, 14, 6)
  }
  porthole(k, [0, 0.302, -0.5], [0, 1, -0.5], 0.0155, 'cream', 6)
  k.add('tail', box(0.0022, 0.0125, 0.002), [0.002, 0.3105, -0.5035], [-0.46 - Math.PI / 2, 0.7, 0])

  if (!fit.spoiler) {
    // The wing: a whale's flukes on two brass struts.
    const span = 0.415
    const at = (q: number): { x: number; y: number; lead: number; trail: number } => {
      const a = Math.abs(q)
      return {
        x: q * span,
        y: 0.388 + 0.075 * Math.pow(a, 1.8),
        lead: -0.54 - 0.06 * a - 0.17 * Math.pow(a, 2.2),
        // (Notched in the middle, full, then swept to a point.)
        trail: -0.66 - 0.105 * Math.sin(Math.PI * Math.min(1, a * 1.15)) - 0.12 * Math.pow(a, 1.5),
      }
    }
    const n = 28
    for (const up of [1, -1]) {
      const grid: V3[][] = []
      for (let i = 0; i <= n; i++) {
        const c = at((i / n) * 2 - 1)
        grid.push([0, 0.12, 0.35, 0.65, 1].map((t) => [c.x, c.y + up * 0.0105 * Math.sin(Math.PI * Math.pow(t, 0.6)) + t * 0.012, c.lead + (c.trail - c.lead) * t] as V3))
      }
      k.add('paint', sheet(grid, [0, up, 0]))
    }
    const line = (f: 'lead' | 'trail', part: Part, rad: number) => {
      const pts: V3[] = []
      for (let i = 0; i <= n; i++) {
        const c = at((i / n) * 2 - 1)
        pts.push([c.x, c.y + (f === 'trail' ? 0.012 : 0), c[f]])
      }
      tube(k, part, pts, rad, 64, 5)
    }
    line('lead', BRASS, 0.0048)
    line('trail', GLOW, 0.0032)
    for (const sd of SIDES) {
      const x = sd * 0.195
      tube(k, BRASS, [[x, S.y(x, -0.58) - 0.01, -0.58], [x, 0.345, -0.592], [x * 0.98, at(0.45).y + 0.002, -0.625]], 0.0095, 12, 8)
      tube(k, BRASS, [[x, S.y(x, -0.67) - 0.01, -0.665], [x, 0.345, -0.662], [x * 0.98, at(0.45).y + 0.004, -0.65]], 0.0065, 12, 6)
      porthole(k, [sd * 0.195, S.y(0.195, -0.62) - 0.002, -0.622], [0, 1, -0.15], 0.018, 'black', 6)
    }
  }

  // Tail: a black panel framed in brass, a propeller in its shroud with the light behind it, and
  // three waves of red either side.
  const py = 0.19
  k.add('black', poly([[0.31, 0.15], [-0.31, 0.15], [-0.29, 0.246], [0.29, 0.246]]), [0, 0, tz - 0.002], [0, Math.PI, 0])
  tube(k, BRASS, [[-0.31, 0.15, tz - 0.003], [-0.302, 0.2, tz - 0.003], [-0.29, 0.247, tz - 0.003], [-0.12, 0.25, tz - 0.004], [0.12, 0.25, tz - 0.004], [0.29, 0.247, tz - 0.003], [0.302, 0.2, tz - 0.003], [0.31, 0.15, tz - 0.003]], 0.004, 44, 5)
  const pr = 0.068
  k.add(BRASS, new CylinderGeometry(pr, pr * 1.06, 0.05, 32, 1, true).rotateX(Math.PI / 2), [0, py, tz - 0.018])
  k.add('black', new CylinderGeometry(pr * 0.94, pr * 0.94, 0.05, 32, 1, true).rotateX(Math.PI / 2).scale(-1, 1, 1), [0, py, tz - 0.018])
  k.add(BRASS, new TorusGeometry(pr * 0.975, 0.0065, 8, 36), [0, py, tz - 0.044])
  k.add(GLOW, disc(pr * 0.93, 30), [0, py, tz - 0.006], [0, Math.PI, 0])
  for (let i = 0; i < 5; i++) {
    // A blade: broad, cupped, twisted from its root.
    const a = (i / 5) * Math.PI * 2
    for (const f of [1, -1]) {
      const grid: V3[][] = []
      for (let j = 0; j <= 5; j++) {
        const t = j / 5
        const q = 0.012 + (pr * 0.88 - 0.012) * t
        const w = 0.34 + 0.2 * Math.sin(Math.PI * Math.pow(t, 0.7))
        grid.push([-1, -0.4, 0.2, 0.7, 1].map((u) => {
          const an = a + 0.35 * t + u * w * (1 - 0.35 * t)
          return [Math.cos(an) * q, py + Math.sin(an) * q, tz - 0.026 + u * 0.009 - f * 0.0012] as V3
        }))
      }
      k.add(BRASS, sheet(grid, [0, 0, f]))
    }
  }
  k.add('chrome', new SphereGeometry(0.0135, 14, 10), [0, py, tz - 0.032], [0, 0, 0], [1, 1, 1.5])
  for (const sd of SIDES) for (let i = 0; i < 3; i++) {
    const pts: V3[] = []
    for (let j = 0; j <= 20; j++) {
      const t = j / 20
      pts.push([sd * (0.088 + t * (0.198 - i * 0.004)), 0.222 - i * 0.025 + 0.0075 * Math.sin(t * Math.PI * 3 + i * 0.8) * (0.4 + 0.6 * t), tz - 0.006])
    }
    tube(k, 'tail', pts, 0.0052, 30, 6)
  }
  k.add('black', rbox(0.21, 0.036, 0.008, 0.003), [0, 0.09, tz - 0.024])
  k.add('cream', rbox(0.11, 0.026, 0.004, 0.004), [0, 0.09, tz - 0.03])
  if (!fit.exhaust) for (const sd of SIDES) {
    // Pipes like a ship's speaking tubes: flared brass.
    k.add(BRASS, new CylinderGeometry(0.015, 0.024, 0.045, 18, 1, true).rotateX(Math.PI / 2), [sd * 0.17, 0.118, tz - 0.012])
    k.add(BRASS, new TorusGeometry(0.024, 0.0035, 6, 20), [sd * 0.17, 0.118, tz - 0.0345])
    k.add('black', disc(0.0225, 18), [sd * 0.17, 0.118, tz - 0.032], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    // The diffuser: a dark floor sweeping up, tall keels edged in brass.
    k.add('black', box(0.66, 0.012, 0.2), [0, 0.092, tz + 0.08], [0.2, 0, 0])
    k.add('black', box(0.64, 0.034, 0.02), [0, 0.122, tz + 0.012])
    for (const x of [-0.31, -0.24, -0.1, 0.1, 0.24, 0.31]) {
      const keel: [number, number][] = [[0.13, 0], [-0.02, 0.05], [-0.034, 0.045], [-0.03, 0.004], [0.1, -0.012]]
      k.add('black', new ExtrudeGeometry(new Shape(keel.map(([z, y]) => new Vector2(z, y))), { depth: 0.008, bevelEnabled: false }).translate(0, 0, -0.004).rotateY(-Math.PI / 2), [x, 0.066, tz])
      tube(k, BRASS, [[x, 0.112, tz - 0.035], [x, 0.09, tz - 0.034], [x, 0.07, tz - 0.0305]], 0.0035, 6, 5)
    }
  }

  // Stripes (only when painted on): two bands down the hood and the tail's sides.
  for (const sd of SIDES) for (let z = 0.7; z > 0.4; z -= 0.045) S.top('stripe', box(0.034, 0.046, 0.004), sd * 0.17, z, 0.004)
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
