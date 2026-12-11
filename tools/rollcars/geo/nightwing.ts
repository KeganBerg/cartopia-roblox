import { CircleGeometry, CylinderGeometry, ExtrudeGeometry, Shape, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, arch, bodyRing, box, disc, flatWell, frame, glassRing, greenhouse, honey, interior, plane, poly, rbox, slab, spine, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, tube, wellX, type V3 } from './kit'

// Vesper Nightwing: a dark gothic grand tourer. A long, low hood sunk between two tall front
// fenders, a black spine down its middle and two louvred vents either side; slit lamps under
// angry brows over a pointed gothic-arch grille; a small glossy-black bubble cabin set far
// back; three gills slashed behind each front wheel; broad haunches; and two tall bat-wing
// fins that grow out of the rear fenders, sweep back past the tail and end in scalloped
// trailing edges, a red light running up each leading edge. At the back a black tail panel
// with red blades drawn as a bat's spread wings, a slatted deck between the fins, a finned
// diffuser and four pipes in two black housings. Our own drawing; the name is invented.

export const NIGHTWING = { len: 1.4, wid: 0.78, wheel: 0.15 }

// A point on a quadratic curve a -> c with control b.
const q = (a: [number, number], b: [number, number], c: [number, number], t: number): [number, number] => [
  (1 - t) * (1 - t) * a[0] + 2 * (1 - t) * t * b[0] + t * t * c[0],
  (1 - t) * (1 - t) * a[1] + 2 * (1 - t) * t * b[1] + t * t * c[1],
]

export function nightwingGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = NIGHTWING.wheel
  const wz = NIGHTWING.len * 0.33
  const fz = 0.7
  const tz = -0.7

  // Body: z, half width, bottom, shoulder, fender top, crease x, middle height. Fenders stand
  // well above the hood's middle up front; the waist pinches in at the doors; the haunches
  // swell out over the rear wheels.
  const body = new Loft([
    bodyRing(fz, 0.24, 0.09, 0.122, 0.142, 0.1, 0.148, true),
    bodyRing(0.665, 0.3, 0.08, 0.148, 0.172, 0.12, 0.162, true),
    bodyRing(0.6, 0.345, 0.075, 0.19, 0.226, 0.15, 0.178, true),
    bodyRing(0.5, 0.368, 0.072, 0.236, 0.272, 0.17, 0.198, true),
    bodyRing(0.4, 0.372, 0.072, 0.246, 0.278, 0.18, 0.21, true),
    bodyRing(0.28, 0.366, 0.072, 0.232, 0.262, 0.2, 0.224, true),
    bodyRing(0.14, 0.358, 0.072, 0.226, 0.254, 0.22, 0.242, true),
    bodyRing(0.0, 0.354, 0.072, 0.23, 0.256, 0.24, 0.252, true),
    bodyRing(-0.15, 0.364, 0.072, 0.244, 0.27, 0.25, 0.26, true),
    bodyRing(-0.32, 0.384, 0.074, 0.268, 0.298, 0.26, 0.268, true),
    bodyRing(-0.47, 0.39, 0.076, 0.278, 0.308, 0.26, 0.272, true),
    bodyRing(-0.6, 0.378, 0.085, 0.272, 0.3, 0.25, 0.27, true),
    bodyRing(-0.67, 0.352, 0.1, 0.262, 0.288, 0.24, 0.264, true),
    bodyRing(tz, 0.32, 0.112, 0.25, 0.272, 0.22, 0.256, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A small bubble cabin set far back, its roof gloss black.
  const glass = new Loft([
    glassRing(0.2, 0.3, 0.244, 0.27, 0.258, true),
    glassRing(0.12, 0.305, 0.252, 0.26, 0.33, true),
    glassRing(0.03, 0.305, 0.258, 0.24, 0.374, true),
    glassRing(-0.08, 0.305, 0.262, 0.226, 0.392, true),
    glassRing(-0.2, 0.3, 0.266, 0.216, 0.388, true),
    glassRing(-0.32, 0.29, 0.27, 0.2, 0.36, true),
    glassRing(-0.42, 0.264, 0.274, 0.17, 0.322, true),
    glassRing(-0.49, 0.22, 0.277, 0.13, 0.29, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.03, -0.33], pillar: [0.2, 0.03], belt: [0.19, -0.47], mirror: [0.13, 0.28, 0.27], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.16, 0.1)

  // Wheel arches.
  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Hood: a black spine down the middle from the nose to the windscreen, and a louvred vent
  // either side of it angled out like gills.
  spine(k, 'black', fz - 0.02, 0.2, (z) => S.y(0, z), (z) => 0.006 + 0.008 * Math.min(1, (fz - z) / 0.2), 0.014)
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.11, 0.42, 0.06, 0.14, 5, sd * 0.08)
  // Creases running back along the inside of each front fender.
  for (const sd of SIDES) for (let z = 0.6; z > 0.24; z -= 0.04) S.top('dark', box(0.004, 0.041, 0.003), sd * 0.215, z, 0.0015)
  // Cowl and wipers.
  S.top('black', box(0.5, 0.02, 0.004), 0, 0.212, 0.004)
  h.bar(k, 'black', [-0.2, 0.258, 0.205], [0.04, 0.262, 0.19], 0.006)

  // Nose: slit headlamps under black brows, raked back over the fender tips; a pointed gothic
  // arch grille with a chrome surround and mesh; a wide lower intake; a black splitter.
  for (const sd of SIDES) {
    const m = (pts: [number, number][]) => pts.map(([x, z]): [number, number] => [x * sd, z])
    k.add('black', poly(m([[0.08, 0.128], [0.25, 0.142], [0.29, 0.168], [0.27, 0.172], [0.09, 0.146]])), [0, 0, fz + 0.002])
    k.add('lamp', poly(m([[0.11, 0.137], [0.245, 0.148], [0.272, 0.164], [0.115, 0.146]])), [0, 0, fz + 0.0045])
    // The brow: a dark blade over each lamp, angled down toward the middle.
    k.add('dark', slab(m([[0.08, 0.147], [0.27, 0.172], [0.28, 0.18], [0.075, 0.153]]), 0.03), [0, 0, fz - 0.008])
    // Amber marker in each lower corner.
    k.add('amber', poly(m([[0.2, 0.1], [0.24, 0.104], [0.238, 0.114], [0.2, 0.111]])), [0, 0, fz + 0.003])
  }
  const outer = arch(0.05, 0.1, 12).map(([x, y]): [number, number] => [x * (1 - y * 2.2), y])
  const inner = arch(0.038, 0.088, 12).map(([x, y]): [number, number] => [x * (1 - y * 2.4), y + 0.006])
  k.add('chrome', frame(outer, inner, 0.01), [0, 0.08, fz + 0.004])
  k.add('black', poly(inner), [0, 0.08, fz + 0.002])
  for (let i = 0; i < 4; i++) k.add('dash', box(0.06 - i * 0.012, 0.004, 0.004), [0, 0.098 + i * 0.016, fz + 0.004])
  honey(k, 0, 0.098, fz + 0.0005, 0.34, 0.024, 0.006, 1)
  if (!fit.kit) {
    k.add('black', box(0.6, 0.01, 0.06), [0, 0.078, fz - 0.018])
    for (const sd of SIDES) k.add('black', box(0.008, 0.03, 0.05), [sd * 0.29, 0.09, fz - 0.03])
  }

  // Sides: three gills slashed back behind each front wheel, a door cut, a flush handle, a
  // black sill blade between the wheels, and a red marker at the back.
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) S.wall('black', rbox(0.07, 0.009, 0.004, 0.003), sd, 0.24 - i * 0.03, 0.205 - i * 0.022, 0.003, -0.35)
    S.wall('dark', plane(0.004, 0.15), sd, 0.17, 0.165, 0.003, 0.08)
    S.wall('dark', plane(0.004, 0.15), sd, -0.13, 0.18, 0.003, -0.04)
    S.wall('black', rbox(0.05, 0.009, 0.008, 0.003), sd, -0.09, 0.225, 0.003)
    S.wall('tail', plane(0.04, 0.01), sd, -0.64, 0.24, 0.003)
    if (!fit.kit) {
      k.add('black', rbox(0.03, 0.026, 0.5, 0.008), [sd * (S.side(0) + 0.002), 0.088, 0.0])
      k.add('dark', box(0.004, 0.006, 0.46), [sd * (S.side(0) + 0.018), 0.098, 0.0])
    }
  }
  // Fuel flap on the right haunch.
  S.wall('dark', new CircleGeometry(0.016, 12), 1, -0.32, 0.24, 0.003)

  // Bat-wing fins: up off each rear fender, sweeping back past the tail, the trailing edge cut
  // in three scallops; a red light up the leading edge and a dark rib along the root. Each
  // leans out by 0.16 rad.
  if (!fit.spoiler) for (const sd of SIDES) {
    const x = sd * 0.305
    const lean = 0.16
    const out = (z: number, y: number): V3 => [x + sd * y * Math.sin(lean), y * Math.cos(lean), z]
    const base = (z: number) => S.y(0.305 + 0.27 * Math.sin(lean), z) - 0.01
    const z0 = -0.1
    const lead = Array.from({ length: 12 }, (_, i) => q([z0, base(z0)], [-0.5, base(-0.42) + 0.03], [-0.73, 0.5], i / 11))
    const tips: [number, number][] = [[-0.73, 0.5], [-0.655, 0.41], [-0.685, 0.4], [-0.615, 0.335], [-0.64, 0.325], [-0.58, 0.285]]
    const trail: [number, number][] = []
    for (let i = 0; i + 1 < tips.length; i++) {
      const a = tips[i], b = tips[i + 1]
      // Scallops: each long edge bows in toward the car's front.
      const mid: [number, number] = [(a[0] + b[0]) / 2 + (i % 2 ? 0 : 0.03), (a[1] + b[1]) / 2 + 0.01]
      for (let j = 0; j < 4; j++) trail.push(q(a, mid, b, j / 4))
    }
    trail.push(tips[tips.length - 1])
    const rootBack: [number, number][] = []
    for (let z = -0.58; z <= z0 + 0.001; z += 0.06) rootBack.push([z, base(z)])
    const outline = [...lead, ...trail, ...rootBack]
    // Extruded with rounded edges, so it reads as a sculpted blade and not a cut-out sheet.
    const fin = new ExtrudeGeometry(new Shape(outline.map(([a, b]) => new Vector2(a, b))), { depth: 0.006, bevelEnabled: true, bevelThickness: 0.006, bevelSize: 0.005, bevelSegments: 3, curveSegments: 4 })
    fin.translate(0, 0, -0.003)
    k.add('paint', fin.rotateX(-sd * lean), [x, 0, 0], [0, -Math.PI / 2, 0])
    tube(k, 'tail', lead.slice(3).map(([z, y]) => { const p = out(z, y); p[1] += 0.006; return p }), 0.006, 20, 6)
    tube(k, 'black', rootBack.map(([z, y]) => { const p = out(z, y); p[1] += 0.008; return p }).reverse(), 0.009, 12, 6)
  }

  // Deck between the fins behind the glass: black slats over the engine.
  for (let i = 0; i < 6; i++) S.top('black', box(0.32, 0.012, 0.004), 0, -0.52 - i * 0.025, 0.004)
  // Third brake light on the roof's trailing edge.
  k.add('tail', box(0.1, 0.008, 0.012), [0, roofY(-0.33) + 0.002, -0.335])

  // Tail: a black panel with red blades drawn as spread bat wings, a lit badge in the middle,
  // reversing lamps, a plate recess, the finned diffuser and four pipes in two housings.
  const bz = tz - 0.002
  const back = (part: Parameters<Kit['add']>[0], pts: [number, number][], z: number) => k.add(part, poly(pts.map(([x, y]) => [-x, y])), [0, 0, z], [0, Math.PI, 0])
  back('black', [[-0.31, 0.2], [0.31, 0.2], [0.3, 0.25], [-0.3, 0.25]], bz)
  for (const sd of SIDES) {
    const m = (pts: [number, number][]) => pts.map(([x, y]): [number, number] => [x * sd, y])
    back('tail', m([[0.04, 0.236], [0.29, 0.244], [0.29, 0.236], [0.05, 0.228]]), tz - 0.0045)
    back('tail', m([[0.07, 0.222], [0.22, 0.208], [0.215, 0.204], [0.07, 0.216]]), tz - 0.0045)
    back('tail', m([[0.22, 0.208], [0.29, 0.232], [0.284, 0.234], [0.215, 0.212]]), tz - 0.0045)
    back('lamp', m([[0.1, 0.205], [0.15, 0.205], [0.15, 0.212], [0.1, 0.212]]), tz - 0.0045)
  }
  k.add('chrome', poly([[0, 0.212], [0.018, 0.226], [0.008, 0.226], [0, 0.236], [-0.008, 0.226], [-0.018, 0.226]]), [0, 0, tz - 0.0045], [0, Math.PI, 0])
  back('black', [[-0.065, 0.155], [0.065, 0.155], [0.065, 0.192], [-0.065, 0.192]], bz)
  back('chrome', [[-0.058, 0.159], [0.058, 0.159], [0.058, 0.188], [-0.058, 0.188]], tz - 0.004)
  if (!fit.kit) {
    k.add('black', box(0.58, 0.04, 0.08), [0, 0.105, tz + 0.03])
    for (const x of [-0.09, -0.03, 0.03, 0.09]) k.add('black', box(0.008, 0.045, 0.08), [x, 0.09, tz + 0.025])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('black', rbox(0.12, 0.05, 0.03, 0.015), [sd * 0.2, 0.125, tz + 0.004])
    for (const dx of [-0.028, 0.028]) {
      k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.04, 6), [sd * 0.2 + dx, 0.125, tz - 0.008], [Math.PI / 2, 0, 0])
      k.add('black', disc(0.014, 6), [sd * 0.2 + dx, 0.125, tz - 0.0285], [0, Math.PI, 0])
    }
  }

  // Twin stripes down the hood, over the roof and the deck.
  for (const x of [-0.045, 0.045]) {
    if (!fit.hood) band(k, S, 'stripe', x, 0.05, 0.69, 0.22, 7)
    for (let z = 0.02; z > -0.32; z -= 0.045) k.add('stripe', box(0.05, 0.004, 0.046), [x, roofY(z) + 0.002, z])
    band(k, S, 'stripe', x, 0.05, -0.5, -0.69, 3)
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
