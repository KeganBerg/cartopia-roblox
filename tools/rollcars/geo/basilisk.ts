import { BufferGeometry, ConeGeometry, CylinderGeometry, ExtrudeGeometry, Float32BufferAttribute, LatheGeometry, Matrix4, Shape, SphereGeometry, TorusGeometry, Vector2, Vector3 } from 'three'
import { mergeGeometries, mergeVertices } from 'three/examples/jsm/utils/BufferGeometryUtils.js'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, decal, sheet, tube, wellX, type V3 } from './kit'

// Basilisk: the Temple of the Stone Serpent's prize in the Lost Valley (Roblox only, Kegan's
// approved plan 2026-12-27). A very low jade supercar made like the serpent it's carved after: a
// flat viper's snout with nostril ducts, amber eyes with slit pupils for headlamps under heavy
// brows, two bronze fangs in the chin, diamond scales laid over the hood and haunches with a cold
// light showing between them, a ridge of bronze spines from the roof down the tail, a crest of
// plumes fanning out behind the cabin where a wing would be, pale belly plates along the sills, a
// forked tongue, and a coiled tail lamp. Our own drawing; the name is an old word for a serpent.

export const BASILISK = { len: 1.52, wid: 0.86, wheel: 0.15 }

// Bronze is the kit's 'waffle' colour; the light between the scales is 'display'.
const BRONZE = 'waffle' as const
const GLOW = 'display' as const
// Its belly, paler than the rest.
const BELLY = 'cream' as const

// One diamond scale: a low four-sided point, its long way along the car.
const scale = (w: number, l: number, h: number) => new ConeGeometry(0.5, 1, 4, 1, true).rotateX(Math.PI / 2).translate(0, 0, 0.5).scale(w, l, h)

// A swelling arch over a wheel: a part ring round the axle from x0 (buried in the body) out to x1,
// its inside at radius R, its outside rising out of the body by t0 and easing over to a lip t1 thick.
export function arch(k: Kit, part: Part, sd: number, zz: number, cy: number, R: number, x0: number, x1: number, t0: number, t1: number) {
  const prof: Vector2[] = []
  for (let i = 0; i <= 7; i++) {
    const t = i / 7
    prof.push(new Vector2(R - 0.04 + (t1 + 0.04) * Math.pow(t, 0.45) + t0 * Math.sin(Math.PI * t), x0 + (x1 - x0) * t))
  }
  prof.push(new Vector2(R, x1), new Vector2(R - 0.042, x0))
  const g = new LatheGeometry(prof, 28, sd > 0 ? Math.PI * 0.98 : -Math.PI * 0.02, Math.PI * 1.04).rotateZ((-sd * Math.PI) / 2)
  k.add(part, g, [0, cy, zz])
}

// The body flowing out over a wheel: a swell round the axle that starts wide on the body, drawn out
// `fore` ahead of the wheel and `aft` behind it, and closes to an edge just outside the tyre. Each point
// by its angle (0 straight ahead, PI/2 over the top) and how far out it is (0 to 1).
export interface Swell { sd: number; zz: number; cy: number; R: number; x0: number; x1: number; fore: number; aft: number }
export function swellAt(w: Swell, a: number, t: number): V3 {
  const c = Math.cos(a)
  const pull = (c > 0 ? w.fore : w.aft) * Math.pow(Math.abs(c), 1.8) * Math.pow(1 - t, 1.5)
  const rad = w.R - 0.03 + 0.044 * Math.pow(t, 0.55) + 0.014 * Math.sin(Math.PI * t) + pull
  return [w.sd * (w.x0 + (w.x1 - w.x0) * t), w.cy + Math.sin(a) * rad, w.zz + c * rad]
}
// (lined: its own paint on the inside too, for cars coach takes the dark underside of away.)
export function swell(k: Kit, w: Swell, lined = false) {
  const A = 26, T = 8
  const P: V3[][] = []
  for (let i = 0; i <= A; i++) P.push(Array.from({ length: T + 1 }, (_, j) => swellAt(w, -0.06 + (i / A) * (Math.PI + 0.12), j / T)))
  const skin = (grid: V3[][], out: number) => {
    const pos: number[] = []
    const tri = (a: V3, b: V3, c: V3) => {
      const n = new Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2]).cross(new Vector3(c[0] - a[0], c[1] - a[1], c[2] - a[2]))
      const from = new Vector3(w.sd * 0.02, a[1] - w.cy, a[2] - w.zz)
      pos.push(...a, ...(n.dot(from) * out < 0 ? [...c, ...b] : [...b, ...c]))
    }
    for (let i = 0; i + 1 < grid.length; i++) for (let j = 0; j + 1 < grid[i].length; j++) {
      tri(grid[i][j], grid[i][j + 1], grid[i + 1][j + 1])
      tri(grid[i][j], grid[i + 1][j + 1], grid[i + 1][j])
    }
    const g = new BufferGeometry()
    g.setAttribute('position', new Float32BufferAttribute(pos, 3))
    g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
    const m = mergeVertices(g)
    m.computeVertexNormals()
    return m
  }
  k.add('paint', lined ? mergeGeometries([skin(P, 1), skin(P, -1)]) : skin(P, 1))
  // Its dark underside, from the edge in to the well.
  k.add('black', skin(P.map((row, i) => {
    const a = -0.06 + (i / A) * (Math.PI + 0.12)
    return [row[T], [w.sd * 0.4, w.cy + Math.sin(a) * w.R, w.zz + Math.cos(a) * w.R] as V3]
  }), -1))
}
// A scale laid on a swell at (a, t), its long way round the wheel.
function swellScale(k: Kit, w: Swell, a: number, t: number, wide: number, l: number, h: number) {
  const p = new Vector3(...swellAt(w, a, t))
  const along = new Vector3(...swellAt(w, a + 0.03, t)).sub(new Vector3(...swellAt(w, a - 0.03, t))).normalize()
  const over = new Vector3(...swellAt(w, a, Math.min(1, t + 0.04))).sub(new Vector3(...swellAt(w, a, t - 0.04))).normalize()
  const n = new Vector3().crossVectors(along, over).normalize()
  if (n.y < 0) n.negate()
  const x = new Vector3().crossVectors(along, n).normalize()
  const m = new Matrix4().makeBasis(x, along, n).setPosition(p.addScaledVector(n, 0.0015))
  k.add('paint', scale(wide, l, h).applyMatrix4(m))
}

// A flat plate of the given outline (x, z), `t` thick, its top at y = 0.
const slab = (pts: [number, number][], t: number) => new ExtrudeGeometry(new Shape(pts.map(([x, z]) => new Vector2(x, z))), { depth: t, bevelEnabled: false }).rotateX(Math.PI / 2)
// A blade standing along the car's middle, outline (z, y), `t` thick.
const fin = (pts: [number, number][], t: number) => new ExtrudeGeometry(new Shape(pts.map(([z, y]) => new Vector2(z, y))), { depth: t, bevelEnabled: false }).translate(0, 0, -t / 2).rotateY(-Math.PI / 2)

export function basiliskGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = BASILISK.wheel
  const wz = BASILISK.len * 0.33
  const fz = 0.77
  const tz = -0.75

  // Body: a flat snout, cheeks swelling over the front wheels, a pinched waist, big haunches and a
  // tail drawn in under the plumes.
  const body = new Loft([
    bodyRing(fz, 0.17, 0.095, 0.135, 0.152, 0.09, 0.16, true),
    bodyRing(0.72, 0.27, 0.08, 0.158, 0.178, 0.13, 0.182, true),
    bodyRing(0.65, 0.375, 0.072, 0.212, 0.24, 0.17, 0.202, true),
    bodyRing(0.57, 0.425, 0.07, 0.28, 0.313, 0.2, 0.213, true),
    bodyRing(0.48, 0.438, 0.07, 0.3, 0.333, 0.21, 0.222, true),
    bodyRing(0.37, 0.424, 0.07, 0.28, 0.312, 0.21, 0.234, true),
    bodyRing(0.2, 0.378, 0.07, 0.226, 0.25, 0.22, 0.246, true),
    bodyRing(0.04, 0.362, 0.07, 0.224, 0.248, 0.24, 0.254, true),
    bodyRing(-0.12, 0.376, 0.07, 0.24, 0.266, 0.25, 0.262, true),
    bodyRing(-0.28, 0.42, 0.07, 0.272, 0.304, 0.26, 0.272, true),
    bodyRing(-0.44, 0.446, 0.072, 0.3, 0.334, 0.26, 0.278, true),
    bodyRing(-0.56, 0.438, 0.078, 0.294, 0.326, 0.24, 0.276, true),
    bodyRing(-0.67, 0.385, 0.092, 0.266, 0.294, 0.21, 0.27, true),
    bodyRing(tz, 0.31, 0.115, 0.236, 0.262, 0.17, 0.254, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A long low canopy, a black roof and a bronze rail over each side window.
  const glass = new Loft([
    glassRing(0.32, 0.25, 0.236, 0.21, 0.246, true),
    glassRing(0.2, 0.28, 0.246, 0.215, 0.32, true),
    glassRing(0.07, 0.29, 0.252, 0.205, 0.376, true),
    glassRing(-0.05, 0.292, 0.258, 0.195, 0.394, true),
    glassRing(-0.18, 0.285, 0.266, 0.18, 0.386, true),
    glassRing(-0.3, 0.262, 0.272, 0.15, 0.356, true),
    glassRing(-0.4, 0.215, 0.276, 0.105, 0.32, true),
    glassRing(-0.47, 0.15, 0.278, 0.07, 0.296, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.06, -0.32], pillar: [0.32, 0.06], belt: [0.31, -0.3], mirror: [0.22, 0.28, 0.25], roofPart: 'paint' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let i = 0; i <= 12; i++) {
      const z = 0.3 - (i / 12) * 0.72
      const p = glass.near(z).pts
      rail.push([sd * (p[2][0] + 0.004), p[2][1] + 0.008, z])
    }
    tube(k, BRONZE, rail, 0.006, 24, 6)
  }
  interior(k, h, -0.12, 0.16)

  const R = 0.177
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), BRONZE, 0.01)
  // The body swells out over every tyre, scales over the crown of each, a bronze edge round it.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const w: Swell = { sd, zz, cy: r, R, x0: 0.335, x1: 0.457, fore: zz > 0 ? 0.07 : 0.075, aft: zz > 0 ? 0.13 : 0.05 }
    swell(k, w)
    for (let i = 0; i < 17; i++) for (let j = 0; j < 3; j++) {
      const t = 0.42 + (j + (i % 2 ? 0.5 : 0)) * 0.19
      if (t < 0.85) swellScale(k, w, 0.3 + i * 0.158, t, 0.0285, 0.062, 0.0075)
    }
    k.add('black', disc(r * 0.97, 32), [sd * (wellX(S, zz, R) + 0.004), r, zz], [0, (sd * Math.PI) / 2, 0])
    arch(k, BRONZE, sd, zz, r, 0.1665, 0.453, 0.462, 0, 0.0238)
  }

  // The hood's scales: one lattice of them from the snout back to the glass, the light under them, a
  // dark vent under the glass and the hood's shut lines either side.
  const lay = (x: number, z: number, w: number, l: number) => S.top('paint', scale(w, l, 0.0095), x, z, 0.0035)
  if (!fit.hood) {
    const half = (z: number) => 0.055 + ((0.71 - z) / 0.35) * 0.125
    k.add(GLOW, decal(S, [[-0.04, 0.685], [0.04, 0.685], [0.155, 0.375], [-0.155, 0.375]], 0.0025, 8))
    for (let row = 0; row < 12; row++) {
      const z = 0.7 - row * 0.0295
      for (let i = -5; i <= 5; i++) {
        const x = (i + (row % 2 ? 0.5 : 0)) * 0.045
        if (Math.abs(x) <= half(z) + 0.002) lay(x, z, 0.0435, 0.0575)
      }
    }
    for (const sd of SIDES) tube(k, 'black', [0.66, 0.6, 0.54, 0.48, 0.42, 0.36].map((z) => [sd * (half(z) + 0.034), S.y(half(z) + 0.034, z) + 0.0005, z] as V3), 0.0018, 14, 4)
  }
  k.add('black', decal(S, [[-0.19, 0.352], [0.19, 0.352], [0.215, 0.322], [-0.215, 0.322]], 0.002, 4))
  for (let i = -4; i <= 4; i++) S.top(BRONZE, box(0.004, 0.022, 0.004), i * 0.04, 0.338, 0.003)
  for (const sd of SIDES) {
    // Scales over the haunch, narrowing toward the tail, lit between.
    k.add(GLOW, decal(S, [[sd * 0.255, -0.27], [sd * 0.375, -0.3], [sd * 0.335, -0.65], [sd * 0.235, -0.67]], 0.0025, 8))
    for (let row = 0; row < 14; row++) for (let i = 0; i < 5; i++) {
      const z = -0.27 - row * 0.0305
      const x = 0.243 + (i + (row % 2 ? 0.5 : 0)) * 0.042
      if (x <= 0.39 - row * 0.0032) lay(sd * x, z, 0.0405, 0.0595)
    }
    // Two coils of light winding along the flank, crossing at the door, and a bronze sill.
    for (const m of [1, -1]) {
      const pts: V3[] = []
      for (let i = 0; i <= 28; i++) {
        const t = i / 28
        const z = 0.29 - t * 0.55
        pts.push([sd * (S.side(z) + 0.004), 0.168 + m * 0.026 * Math.sin(t * Math.PI * 3), z])
      }
      tube(k, m > 0 ? GLOW : BRONZE, pts, 0.004, 56, 5)
    }
    if (!fit.kit) {
      // Belly plates along the sill, each lapped over the one behind, under a bronze edge.
      k.add('black', rbox(0.03, 0.026, 0.56, 0.008), [sd * (S.side(0) + 0.002), 0.078, 0])
      const plate: [number, number][] = [[-0.024, -0.017], [0.008, -0.021], [0.0245, 0.017], [-0.0115, 0.017]]
      for (let i = 0; i < 15; i++) {
        const z = 0.262 - i * 0.0375
        S.wall(BELLY, new ExtrudeGeometry(new Shape(plate.map(([x, y]) => new Vector2(x, y))), { depth: 0.007, bevelEnabled: true, bevelThickness: 0.003, bevelSize: 0.002, bevelSegments: 1, steps: 1 }), sd, z, 0.107, 0.002)
      }
      tube(k, BRONZE, [0.275, 0.16, 0.05, -0.06, -0.17, -0.275].map((z) => [sd * (S.side(z) + 0.008), 0.127, z] as V3), 0.0045, 18, 6)
    }
    // An intake behind the door, three bronze blades across it; the door's shut lines and its handle.
    S.wall('black', poly([[-0.052, -0.008], [0.042, -0.026], [0.042, 0.026], [-0.03, 0.024]]), sd, -0.205, 0.226, 0.003)
    for (let g = 0; g < 3; g++) S.wall(BRONZE, rbox(0.006, 0.044 - (2 - g) * 0.006, 0.008, 0.002), sd, -0.192 - g * 0.022, 0.2265, 0.005, 0.3)
    S.wall('black', plane(0.004, 0.13), sd, 0.12, 0.17, 0.0035, 0.1)
    S.wall('black', plane(0.004, 0.1), sd, -0.135, 0.16, 0.0035, -0.12)
    S.wall(BRONZE, rbox(0.04, 0.008, 0.01, 0.003), sd, -0.08, 0.214, 0.004)

    // The eye: a big almond swept back along the cheek, a black socket, an amber lens, a slit across
    // it and a glint, under a heavy brow that hoods it.
    const ex = sd * 0.272, ez = 0.65, turn = sd * -0.62
    const almond = (w: number, l: number, lean = 0) => {
      const pts: [number, number][] = []
      for (let i = 0; i < 24; i++) {
        const a = (i / 24) * Math.PI * 2
        const y = Math.cos(a)
        pts.push([Math.sin(a) * w * Math.pow(1 - y * y * 0.55, 0.8) + lean * (1 - y * y) * w, y * l])
      }
      return poly(pts.reverse())
    }
    S.top('black', almond(0.044, 0.1), ex, ez, 0.005, turn)
    S.top('amber', almond(0.034, 0.083), ex, ez, 0.0072, turn)
    S.top('black', almond(0.034, 0.0105), ex, ez, 0.0104, turn)
    S.top('lamp', disc(0.0065, 12), ex + sd * 0.016, ez + 0.028, 0.0114, turn)
    const line: [number, number][] = [[0.15, 0.722], [0.178, 0.69], [0.208, 0.65], [0.246, 0.61], [0.292, 0.572], [0.336, 0.54]]
    const crest: V3[] = []
    const brow = line.map(([x, z], i) => {
      const t = i / (line.length - 1)
      const b = Math.sin(Math.PI * Math.min(1, 0.12 + t * 0.86))
      const wide = 0.008 + 0.014 * b, up = 0.004 + 0.017 * b
      // (Across it, toward the eye and out.)
      const at = (q: number, y: number): V3 => {
        const px = x + q * 0.75, pz = z + q * 0.66
        return [sd * px, S.y(px, pz) + y, pz]
      }
      const top = at(wide * 0.55, up)
      crest.push([top[0], top[1] + 0.001, top[2]])
      return [at(-wide * 1.5, -0.002), at(-wide * 0.3, up * 0.75), top, at(wide * 0.75, up * 0.45), at(wide * 0.5, -0.002)]
    })
    k.add('paint', sheet(brow, [0, 1, 0]))
    tube(k, BRONZE, crest, 0.0042, 20, 6)
    // Lip scales round the snout's edge.
    const lip: [number, number][] = [[0.0188, 0.752], [0.0565, 0.7515], [0.094, 0.749], [0.131, 0.743], [0.167, 0.733]]
    lip.forEach(([x, z], i) => {
      const n = lip[Math.min(i + 1, lip.length - 1)], p = lip[Math.max(i - 1, 0)]
      S.top('paint', rbox(0.0345, 0.024, 0.012, 0.005), sd * x, z, 0.002, -sd * Math.atan2(n[1] - p[1], n[0] - p[0]))
    })
    // A nostril in a bronze ring, and a curved fang below in a bronze socket.
    S.top(BRONZE, disc(0.0195, 18).scale(1, 1.6, 1), sd * 0.066, 0.713, 0.0135, sd * 0.45)
    S.top('black', disc(0.0145, 16).scale(1, 1.65, 1), sd * 0.066, 0.713, 0.0155, sd * 0.45)
    k.add('chrome', new ConeGeometry(0.0125, 0.046, 12), [sd * 0.118, 0.103, 0.782], [Math.PI - 0.22, 0, sd * 0.08])
    k.add(BRONZE, new CylinderGeometry(0.0165, 0.014, 0.016, 12), [sd * 0.118, 0.126, 0.777], [-0.22, 0, 0])
  }

  // The mouth: a wide black grin with a glow at the back of the throat, a bronze lip and a splitter.
  k.add('black', poly([[-0.165, 0.1], [0.165, 0.1], [0.15, 0.134], [-0.15, 0.134]]), [0, 0, fz + 0.002])
  k.add('tail', box(0.2, 0.006, 0.004), [0, 0.108, fz + 0.004])
  tube(k, BRONZE, [[-0.3, 0.128, 0.705], [-0.17, 0.136, fz + 0.004], [0, 0.139, fz + 0.012], [0.17, 0.136, fz + 0.004], [0.3, 0.128, 0.705]], 0.006, 32, 6)
  if (!fit.kit) {
    // The lower jaw: a splitter that follows the snout, edged in bronze.
    const edge: [number, number][] = [[0, 0.812], [0.1, 0.808], [0.19, 0.79], [0.27, 0.756], [0.335, 0.705], [0.365, 0.655]]
    const whole = [...edge.slice(1).reverse().map(([x, z]) => [-x, z] as [number, number]), ...edge]
    k.add('black', slab([...whole, [0.34, 0.63], [-0.34, 0.63]], 0.012), [0, 0.08, 0])
    tube(k, BRONZE, whole.map(([x, z]) => [x, 0.076, z] as V3), 0.0048, 40, 6)
    // A forked tongue, flicked out.
    tube(k, 'tail', [[0, 0.112, fz], [0, 0.108, fz + 0.03], [0, 0.1, fz + 0.052]], 0.0042, 8, 6)
    for (const sd of SIDES) tube(k, 'tail', [[0, 0.1, fz + 0.05], [sd * 0.006, 0.099, fz + 0.064], [sd * 0.017, 0.103, fz + 0.08]], 0.003, 8, 5)
  }

  // The spine: a bronze backbone from the roof down to the tail, swept blades standing on it.
  const ridge = (z: number) => Math.max(z > -0.32 ? roofY(z) : 0, z > -0.46 ? glass.near(z).pts[4][1] : 0, S.y(0, Math.max(z, tz + 0.02)))
  tube(k, BRONZE, Array.from({ length: 16 }, (_, i) => { const z = 0.03 - i * 0.05; return [0, ridge(z) + 0.002, z] as V3 }), 0.0065, 44, 6)
  for (let i = 0; i < 9; i++) {
    const z = -0.04 - i * 0.076
    const hh = 0.026 + 0.03 * Math.sin((Math.PI * (i + 1.2)) / 9.6)
    k.add(BRONZE, fin([[0.034, -0.006], [0.012, hh * 0.42], [-0.012, hh * 0.8], [-0.044, hh], [-0.034, hh * 0.45], [-0.03, -0.006]], 0.0075), [0, ridge(z), z])
  }

  // The engine's cover: a dark opening behind the glass with slats across it.
  k.add('black', decal(S, [[-0.115, -0.5], [0.115, -0.5], [0.15, -0.725], [-0.15, -0.725]], 0.0022, 6))
  for (let i = 0; i < 6; i++) for (const sd of SIDES) {
    const z = -0.522 - i * 0.037, w = 0.103 + i * 0.0055
    S.top('paint', rbox(w, 0.024, 0.006, 0.002).rotateX(-0.22), sd * (0.012 + w / 2), z, 0.0055)
  }
  for (const sd of SIDES) tube(k, BRONZE, [-0.495, -0.55, -0.61, -0.67, -0.728].map((z) => { const x = sd * (0.12 + ((-0.5 - z) / 0.225) * 0.035); return [x, S.y(x, z) + 0.003, z] as V3 }), 0.0036, 14, 5)

  // The crest: five plumes a side fanned out behind the cabin like a cobra's hood, each a curved jade
  // blade on a bronze rib, lit at its tip.
  if (!fit.spoiler) for (const sd of SIDES) {
    const spread: V3[][] = []
    const base: V3 = [sd * 0.215, S.y(0.215, -0.55) - 0.004, -0.54]
    k.add(BRONZE, new SphereGeometry(0.03, 16, 10), base, [0, 0, 0], [1, 0.8, 1.3])
    for (let i = 0; i < 5; i++) {
      const a = 0.16 + i * 0.27 // up from flat
      const len = [0.225, 0.262, 0.272, 0.25, 0.205][i]
      const dir: V3 = [Math.cos(a) * sd, Math.sin(a), 0]
      const across: V3 = [-Math.sin(a) * sd, Math.cos(a), 0]
      const at = (t: number): V3 => [base[0] + dir[0] * len * t, base[1] + dir[1] * len * t, base[2] - 0.13 * t * t - 0.004 * i]
      const wide = (t: number) => 0.038 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.12 + t * 0.88)), 0.8) * (1 - 0.25 * t)
      for (const f of [1, -1]) {
        const grid: V3[][] = []
        for (let j = 0; j <= 8; j++) {
          const t = 0.04 + (j / 8) * 0.96
          const c = at(t), w = wide(t)
          grid.push([-1, 0, 1].map((q) => [c[0] + across[0] * q * w, c[1] + across[1] * q * w, c[2] + f * 0.0025 - Math.abs(q) * 0.008] as V3))
        }
        k.add('paint', sheet(grid, [0, 0, f]))
      }
      tube(k, BRONZE, [at(0), at(0.35), at(0.7), at(0.98)], 0.0055, 12, 6)
      k.add(GLOW, new SphereGeometry(0.0085, 10, 8), at(1))
      spread.push([0.06, 0.2, 0.34, 0.48, 0.6].map((t) => at(t)))
    }
    // The hood's skin stretched between the ribs, sagging a little at its edge.
    for (const f of [1, -1]) k.add('dark', sheet(spread.map((row) => row.map((p) => [p[0], p[1], p[2] - 0.004 + f * 0.0012] as V3)), [0, 0, f]))
  }

  // Tail: a coiled lamp in a black panel, a slash of light either side, the plate, a bronze-edged
  // diffuser and two stacked pipes in the middle.
  const ty = 0.2
  k.add('black', poly([[0.27, 0.16], [-0.27, 0.16], [-0.25, 0.238], [0.25, 0.238]].map(([x, y]) => [x, y] as [number, number])), [0, 0, tz - 0.002], [0, Math.PI, 0])
  const coil: V3[] = []
  for (let i = 0; i <= 44; i++) {
    const a = (i / 44) * Math.PI * 4.5
    const rad = 0.006 + 0.025 * (i / 44)
    coil.push([Math.cos(a) * rad, ty + Math.sin(a) * rad, tz - 0.006])
  }
  tube(k, 'tail', coil, 0.0042, 64, 5)
  k.add(BRONZE, new TorusGeometry(0.0385, 0.0035, 6, 28), [0, ty, tz - 0.004])
  tube(k, BRONZE, [[-0.27, 0.164, tz - 0.003], [-0.26, 0.2, tz - 0.003], [-0.25, 0.238, tz - 0.003], [-0.12, 0.241, tz - 0.004], [0.12, 0.241, tz - 0.004], [0.25, 0.238, tz - 0.003], [0.26, 0.2, tz - 0.003], [0.27, 0.164, tz - 0.003]], 0.0036, 40, 5)
  for (const sd of SIDES) {
    tube(k, 'tail', [[sd * 0.045, ty - 0.012, tz - 0.005], [sd * 0.13, ty + 0.002, tz - 0.005], [sd * 0.235, ty + 0.022, tz - 0.005]], 0.0055, 14, 6)
    tube(k, 'tail', [[sd * 0.07, ty - 0.026, tz - 0.005], [sd * 0.15, ty - 0.017, tz - 0.005], [sd * 0.235, ty - 0.002, tz - 0.005]], 0.0032, 12, 5)
    tube(k, BRONZE, [[sd * 0.0, 0.158, tz - 0.004], [sd * 0.15, 0.158, tz - 0.004], [sd * 0.27, 0.162, tz - 0.002]], 0.004, 12, 5)
  }
  k.add('cream', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.142, tz - 0.004])
  if (!fit.exhaust) for (const y of [0.118, 0.088]) {
    k.add(BRONZE, new CylinderGeometry(0.018, 0.018, 0.05, 16), [0, y, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.014, 16), [0, y, tz - 0.0295], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    // The diffuser: a dark floor sweeping up under the tail, tall blades edged in bronze.
    k.add('black', box(0.6, 0.012, 0.2), [0, 0.094, tz + 0.08], [0.2, 0, 0])
    k.add('black', box(0.6, 0.03, 0.02), [0, 0.118, tz + 0.012])
    for (const x of [-0.29, -0.21, -0.13, 0.13, 0.21, 0.29]) {
      k.add('black', fin([[0.13, 0], [-0.02, 0.05], [-0.03, 0.045], [-0.03, 0.004], [0.1, -0.012]], 0.008), [x, 0.066, tz])
      beam(k, BRONZE, [x, 0.112, tz - 0.0305], [x, 0.068, tz - 0.0305], 0.0085, 0.004)
    }
  }

  // Stripes (only when painted on) either side of the spine over the roof.
  for (const sd of SIDES) for (let z = 0.04; z > -0.3; z -= 0.045) k.add('stripe', box(0.036, 0.004, 0.046), [sd * 0.06, roofY(z) + 0.002, z])
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
