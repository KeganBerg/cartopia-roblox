import { ConeGeometry, CylinderGeometry, LatheGeometry, SphereGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, decal, sheet, tube, wellX, type V3 } from './kit'

// Basilisk: the Temple of the Stone Serpent's prize in the Lost Valley (Roblox only, Kegan's
// approved plan 2026-12-27). A very low jade supercar made like the serpent it's carved after: a
// flat viper's snout with nostril ducts, amber eyes with slit pupils for headlamps under heavy
// brows, two bronze fangs in the chin, diamond scales laid over the hood and haunches with a cold
// light showing between them, a ridge of bronze spines from the roof down the tail, a crest of
// plumes fanning out behind the cabin where a wing would be, and a coiled tail lamp. Our own
// drawing; the name is an old word for a serpent.

export const BASILISK = { len: 1.52, wid: 0.86, wheel: 0.15 }

// Bronze is the kit's 'waffle' colour; the light between the scales is 'display'.
const BRONZE = 'waffle' as const
const GLOW = 'display' as const

// One diamond scale: a low four-sided point, its long way along the car.
const scale = (w: number, l: number, h: number) => new ConeGeometry(0.5, 1, 4, 1, true).rotateX(Math.PI / 2).translate(0, 0, 0.5).scale(w, l, h)

// A swelling arch over a wheel: a part ring round the axle from x0 (buried in the body) out to x1,
// its inside at radius R, its outside rising out of the body by t0 and easing over to a lip t1 thick.
function arch(k: Kit, part: Part, sd: number, zz: number, cy: number, R: number, x0: number, x1: number, t0: number, t1: number) {
  const prof: Vector2[] = []
  for (let i = 0; i <= 7; i++) {
    const t = i / 7
    prof.push(new Vector2(R - 0.04 + (t1 + 0.04) * Math.pow(t, 0.45) + t0 * Math.sin(Math.PI * t), x0 + (x1 - x0) * t))
  }
  prof.push(new Vector2(R, x1), new Vector2(R - 0.042, x0))
  const g = new LatheGeometry(prof, 28, sd > 0 ? Math.PI * 0.98 : -Math.PI * 0.02, Math.PI * 1.04).rotateZ((-sd * Math.PI) / 2)
  k.add(part, g, [0, cy, zz])
}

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
  greenhouse(k, h, glass, { roof: [0.06, -0.32], pillar: [0.32, 0.06], belt: [0.31, -0.45], mirror: [0.22, 0.28, 0.25], roofPart: 'paint' })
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
  // The body swells out over every tyre, with a bronze edge.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    arch(k, 'paint', sd, zz, r, 0.166, 0.352, 0.456, 0.012, 0.012)
    k.add('black', disc(r * 0.97, 32), [sd * (wellX(S, zz, R) + 0.004), r, zz], [0, (sd * Math.PI) / 2, 0])
    arch(k, BRONZE, sd, zz, r, 0.165, 0.452, 0.461, 0, 0.014)
  }

  // The hood's scales: a long diamond of them running back from the snout, the light under them.
  if (!fit.hood) {
    k.add(GLOW, decal(S, [[-0.05, 0.7], [0.05, 0.7], [0.17, 0.36], [-0.17, 0.36]], 0.0025, 8))
    for (let row = 0; row < 11; row++) {
      const z = 0.69 - row * 0.031
      const half = 0.05 + ((0.7 - z) / 0.34) * 0.115
      const n = Math.max(1, Math.round((half * 2) / 0.052))
      const step = (half * 2) / n
      for (let i = 0; i < n + (row % 2); i++) {
        const x = -half + step * (i + (row % 2 ? 0 : 0.5))
        S.top('paint', scale(step * 1.05, 0.0635, 0.0095), x, z, 0.0035)
      }
    }
  }
  for (const sd of SIDES) {
    // Scales over the haunch, five rows drawing together toward the tail, lit between.
    k.add(GLOW, decal(S, [[sd * 0.27, -0.26], [sd * 0.4, -0.3], [sd * 0.36, -0.67], [sd * 0.24, -0.68]], 0.0025, 8))
    for (let row = 0; row < 13; row++) {
      const t = row / 12
      const z = -0.275 - t * 0.39
      const a = 0.27 - 0.03 * t, b = 0.405 - 0.045 * t
      for (let i = 0; i < 3 + (row % 2); i++) {
        const x = a + ((b - a) * (i + (row % 2 ? 0 : 0.5))) / 3
        S.top('paint', scale(0.0455, 0.0635, 0.0095), sd * x, z, 0.0035)
      }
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
      k.add('black', rbox(0.03, 0.026, 0.56, 0.008), [sd * (S.side(0) + 0.002), 0.085, 0])
      beam(k, BRONZE, [sd * (S.side(0.25) + 0.012), 0.102, 0.27], [sd * (S.side(-0.25) + 0.004), 0.102, -0.27], 0.008)
    }
    // Gills: three slashes behind the door.
    for (let g = 0; g < 3; g++) S.wall('black', rbox(0.012, 0.07 - g * 0.014, 0.012, 0.004), sd, -0.245 - g * 0.03, 0.225 + g * 0.004, 0.003, 0.35)
    S.wall('dark', plane(0.004, 0.13), sd, 0.09, 0.17, 0.006, 0.1)

    // The eye: an almond swept back along the cheek, a black socket, an amber lens, a slit down it and
    // a glint, a heavy bronze brow over it.
    const ex = sd * 0.268, ez = 0.655, turn = sd * -0.62
    const almond = (w: number, l: number, lean = 0) => {
      const pts: [number, number][] = []
      for (let i = 0; i < 24; i++) {
        const a = (i / 24) * Math.PI * 2
        const y = Math.cos(a)
        pts.push([Math.sin(a) * w * Math.pow(1 - y * y * 0.55, 0.8) + lean * (1 - y * y) * w, y * l])
      }
      return poly(pts.reverse())
    }
    S.top('black', almond(0.034, 0.088), ex, ez, 0.005, turn)
    S.top('amber', almond(0.024, 0.071), ex, ez, 0.0075, turn)
    S.top('black', almond(0.024, 0.0095), ex, ez, 0.0095, turn)
    S.top('lamp', disc(0.0055, 10), ex + sd * 0.012, ez + 0.022, 0.0105, turn)
    const brow: V3[] = [[0.18, 0.7], [0.206, 0.664], [0.252, 0.618], [0.308, 0.573], [0.35, 0.542]].map(([x, z]) => [sd * x, S.y(x, z) + 0.006, z] as V3)
    tube(k, BRONZE, brow, 0.0075, 20, 7)
    // A nostril duct at the snout's end, and a fang below it.
    S.top('black', disc(0.017, 14).scale(1, 1.7, 1), sd * 0.062, 0.735, 0.003, sd * 0.4)
    k.add('chrome', new ConeGeometry(0.0125, 0.062, 8), [sd * 0.105, 0.088, 0.772], [Math.PI - 0.32, 0, sd * 0.1])
    k.add(BRONZE, new CylinderGeometry(0.016, 0.014, 0.018, 10), [sd * 0.105, 0.118, 0.764], [-0.3, 0, 0])
  }

  // The mouth: a wide black grin with a glow at the back of the throat, a bronze lip and a splitter.
  k.add('black', poly([[-0.165, 0.1], [0.165, 0.1], [0.15, 0.134], [-0.15, 0.134]]), [0, 0, fz + 0.002])
  k.add('tail', box(0.2, 0.006, 0.004), [0, 0.108, fz + 0.004])
  tube(k, BRONZE, [[-0.3, 0.128, 0.705], [-0.17, 0.136, fz + 0.004], [0, 0.139, fz + 0.012], [0.17, 0.136, fz + 0.004], [0.3, 0.128, 0.705]], 0.006, 32, 6)
  for (const sd of SIDES) k.add('black', poly([[-0.05, 0.095], [0.05, 0.095], [0.05, 0.145], [-0.04, 0.128]].map(([x, y]) => [x * sd, y] as [number, number]).sort((a, b) => 0 * (a[0] - b[0]))), [sd * 0.232, 0, 0.737], [0, sd * 0.55, 0])
  if (!fit.kit) {
    k.add('black', box(0.5, 0.012, 0.09), [0, 0.078, fz - 0.03])
  }

  // The spine: bronze blades from the back of the roof down to the tail, smaller as they go.
  for (let i = 0; i < 8; i++) {
    const z = -0.14 - i * 0.07
    const hh = 0.05 - i * 0.004
    const y = Math.max(z > -0.32 ? roofY(z) : 0, z > -0.46 ? glass.near(z).pts[4][1] : 0, S.y(0, Math.max(z, tz + 0.02)))
    const fin: [number, number][] = [[-0.03, -0.012], [0.03, -0.012], [-0.03 - hh * 0.5, hh]]
    // (Drawn from both sides: a blade seen from the left and the right.)
    k.add(BRONZE, poly(fin).rotateY(-Math.PI / 2), [-0.003, y, z])
    k.add(BRONZE, poly(fin.map(([a, b]) => [-a, b] as [number, number]).reverse()).rotateY(Math.PI / 2), [0.003, y, z])
    k.add(BRONZE, box(0.007, 0.012, 0.062), [0, y + 0.002, z])
  }

  // The crest: five plumes a side fanned out behind the cabin like a cobra's hood, each a curved jade
  // blade on a bronze rib, lit at its tip.
  if (!fit.spoiler) for (const sd of SIDES) {
    const base: V3 = [sd * 0.215, S.y(0.215, -0.55) - 0.004, -0.54]
    k.add(BRONZE, new SphereGeometry(0.03, 16, 10), base, [0, 0, 0], [1, 0.8, 1.3])
    for (let i = 0; i < 5; i++) {
      const a = 0.16 + i * 0.27 // up from flat
      const len = [0.225, 0.262, 0.272, 0.25, 0.205][i]
      const dir: V3 = [Math.cos(a) * sd, Math.sin(a), 0]
      const across: V3 = [-Math.sin(a) * sd, Math.cos(a), 0]
      const at = (t: number): V3 => [base[0] + dir[0] * len * t, base[1] + dir[1] * len * t, base[2] - 0.13 * t * t - 0.004 * i]
      const wide = (t: number) => 0.034 * Math.pow(Math.sin(Math.PI * Math.min(1, 0.12 + t * 0.88)), 0.8) * (1 - 0.25 * t)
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
    }
  }

  // Tail: a coiled lamp in a black panel, a slash of light either side, the plate, a bronze-edged
  // diffuser and two stacked pipes in the middle.
  const ty = 0.2
  k.add('black', poly([[0.27, 0.165], [-0.27, 0.165], [-0.25, 0.232], [0.25, 0.232]].map(([x, y]) => [x, y] as [number, number])), [0, 0, tz - 0.002], [0, Math.PI, 0])
  const coil: V3[] = []
  for (let i = 0; i <= 44; i++) {
    const a = (i / 44) * Math.PI * 4.5
    const rad = 0.006 + 0.026 * (i / 44)
    coil.push([Math.cos(a) * rad, ty + Math.sin(a) * rad, tz - 0.006])
  }
  tube(k, 'tail', coil, 0.0042, 64, 5)
  for (const sd of SIDES) {
    tube(k, 'tail', [[sd * 0.045, ty - 0.012, tz - 0.005], [sd * 0.13, ty + 0.002, tz - 0.005], [sd * 0.235, ty + 0.022, tz - 0.005]], 0.0055, 14, 6)
    tube(k, BRONZE, [[sd * 0.0, 0.158, tz - 0.004], [sd * 0.15, 0.158, tz - 0.004], [sd * 0.27, 0.162, tz - 0.002]], 0.004, 12, 5)
  }
  k.add('cream', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.142, tz - 0.004])
  if (!fit.exhaust) for (const y of [0.118, 0.088]) {
    k.add(BRONZE, new CylinderGeometry(0.018, 0.018, 0.05, 16), [0, y, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.014, 16), [0, y, tz - 0.0295], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    k.add('black', box(0.62, 0.028, 0.1), [0, 0.09, tz + 0.05])
    for (const x of [-0.25, -0.17, -0.09, 0.09, 0.17, 0.25]) k.add(BRONZE, box(0.007, 0.03, 0.08), [x, 0.088, tz + 0.03])
  }

  // Stripes (only when painted on) either side of the spine over the roof.
  for (const sd of SIDES) for (let z = 0.04; z > -0.3; z -= 0.045) k.add('stripe', box(0.036, 0.004, 0.046), [sd * 0.06, roofY(z) + 0.002, z])
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
