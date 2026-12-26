import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, bodyRing, box, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, roundLamp, sheet, tube, type V3 } from './kit'

// Silver Comet: the Comet Vault's prize under Hollowmere Lodge (Roblox only, Snowcrest Peaks'
// secret, Kegan's approved plan 2026-12-26). Augustin Vale's 1931 streamliner, sealed in the
// glacier: a long teardrop in polished silver, a rounded nose with a tall waterfall grille of
// chrome bars and a comet mascot on top, headlamps faired into the front wings, spats over the
// rear wheels, three chrome speed lines down each flank, a small cabin with a split V screen and
// oval side windows, and a dorsal fin running down the boat tail to a single round tail lamp.
// A pale glowing comet trail sweeps back along each side. Our own drawing; the name is invented.

export const SILVERCOMET = { len: 1.62, wid: 0.8, wheel: 0.16 }
// How far out the wheels stand (cars.mjs shape.track), the middle of each wing.
const WX = 0.335

// A wing's half ring at z: half width w, flat foot at yb, upright to ym, rounded over to yt.
function wing(z: number, w: number, yb: number, ym: number, yt: number): Section {
  const pts: Pt[] = [[0, yb], [w, yb, true], [w, ym]]
  for (let i = 1; i <= 5; i++) {
    const a = (i / 5) * (Math.PI / 2)
    pts.push([i === 5 ? 0 : Math.cos(a) * w, ym + Math.sin(a) * (yt - ym)])
  }
  return { z, pts }
}

export function silvercometGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SILVERCOMET.wheel
  const wz = SILVERCOMET.len * 0.33
  const fz = 0.8
  const tz = -0.82

  // Body: a slim bonnet between the front wings, full at the doors, then the long boat tail
  // tapering to a point. The wings carry the width, as they did in 1931.
  const body = new Loft([
    bodyRing(fz, 0.125, 0.12, 0.25, 0.29, 0.055, 0.31, true),
    bodyRing(0.74, 0.165, 0.1, 0.265, 0.305, 0.09, 0.325, true),
    bodyRing(0.6, 0.195, 0.09, 0.27, 0.312, 0.12, 0.334, true),
    bodyRing(0.4, 0.235, 0.085, 0.275, 0.315, 0.16, 0.338, true),
    bodyRing(0.2, 0.285, 0.085, 0.28, 0.32, 0.21, 0.338, true),
    bodyRing(0.0, 0.325, 0.085, 0.285, 0.325, 0.25, 0.338, true),
    bodyRing(-0.2, 0.335, 0.085, 0.29, 0.33, 0.26, 0.34, true),
    bodyRing(-0.36, 0.32, 0.085, 0.29, 0.33, 0.245, 0.338, true),
    bodyRing(-0.5, 0.29, 0.09, 0.28, 0.32, 0.215, 0.33, true),
    bodyRing(-0.64, 0.235, 0.11, 0.265, 0.305, 0.16, 0.315, true),
    bodyRing(-0.76, 0.165, 0.14, 0.245, 0.285, 0.09, 0.292, true),
    bodyRing(tz, 0.095, 0.17, 0.23, 0.262, 0.04, 0.268, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The cabin: small and set back, a split V screen, a rounded roof flowing into the tail.
  const glass = new Loft([
    glassRing(0.14, 0.26, 0.33, 0.2, 0.36, true),
    glassRing(0.06, 0.28, 0.335, 0.24, 0.47, true),
    glassRing(-0.06, 0.285, 0.338, 0.25, 0.51, true),
    glassRing(-0.22, 0.28, 0.34, 0.24, 0.5, true),
    glassRing(-0.36, 0.26, 0.338, 0.2, 0.45, true),
    glassRing(-0.46, 0.22, 0.334, 0.14, 0.39, true),
    glassRing(-0.54, 0.16, 0.33, 0.08, 0.35, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.04, -0.54], pillar: [0.14, 0.05], belt: [0.14, -0.17], roofPart: 'paint', inset: 0.006 })
  const roofY = (z: number) => glass.near(z).pts[4][1]
  // The split screen's middle bar.
  beam(k, 'chrome', [0, 0.34, 0.152], [0, roofY(0.05) + 0.004, 0.062], 0.012)
  // Painted rear quarters over the glass, an oval window set in each in a chrome rim. on() is a
  // point on the side glass: v = 0 at the belt, 1 at the roof.
  for (const sd of SIDES) {
    const on = (z: number, v: number, out: number): V3 => {
      const p = glass.near(z).pts
      return [sd * (p[1][0] + (p[2][0] - p[1][0]) * v + out), p[1][1] + (p[2][1] - p[1][1]) * v, z]
    }
    const panel: V3[][] = []
    for (let i = 0; i <= 10; i++) {
      const z = -0.17 - i * 0.037
      const top = glass.near(z).pts[3]
      panel.push([...[0, 0.25, 0.5, 0.75, 1].map((v) => on(z, v, 0.012)), [sd * top[0], top[1] + 0.007, z]])
    }
    k.add('paint', sheet(panel, [sd, 0.3, 0]))
    const rim = (t: number, m: number, out: number) => on(-0.285 + Math.cos(t) * 0.062 * m, 0.52 + Math.sin(t) * 0.27 * m, out)
    const pane: V3[][] = [0, 0.5, 1].map((m) => Array.from({ length: 25 }, (_, i) => rim((i / 24) * Math.PI * 2, m, 0.015)))
    k.add('glass', sheet(pane, [sd, 0.3, 0]))
    tube(k, 'chrome', Array.from({ length: 25 }, (_, i) => rim((i / 24) * Math.PI * 2, 1, 0.016)), 0.005, 48, 6)
  }

  // The wings: a teardrop over each front wheel with the headlamp faired into its nose, and a
  // closed teardrop over each rear wheel, so only the foot of the tyre shows.
  for (const sd of SIDES) {
    const x = sd * WX
    const front = new Loft([
      wing(0.79, 0.046, 0.19, 0.24, 0.295),
      wing(0.75, 0.064, 0.18, 0.25, 0.322),
      wing(0.68, 0.082, 0.17, 0.26, 0.35),
      wing(wz, 0.09, 0.165, 0.27, 0.368),
      wing(0.4, 0.086, 0.155, 0.25, 0.35),
      wing(0.26, 0.07, 0.13, 0.21, 0.295),
      wing(0.12, 0.05, 0.11, 0.17, 0.225),
      wing(0.0, 0.026, 0.1, 0.14, 0.17),
      wing(-0.08, 0.006, 0.1, 0.115, 0.13),
    ], 5)
    k.add('paint', front.geometry({ capFront: true, capBack: true }), [x, 0, 0])
    roundLamp(k, x, 0.243, 0.794, 0.04, 1)
    const rear = new Loft([
      wing(-0.2, 0.012, 0.09, 0.13, 0.17),
      wing(-0.28, 0.05, 0.08, 0.17, 0.25),
      wing(-0.38, 0.078, 0.072, 0.22, 0.325),
      wing(-wz, 0.09, 0.07, 0.25, 0.362),
      wing(-0.67, 0.08, 0.075, 0.23, 0.338),
      wing(-0.78, 0.055, 0.095, 0.2, 0.28),
      wing(-0.87, 0.022, 0.13, 0.17, 0.215),
      wing(-0.9, 0.006, 0.155, 0.168, 0.18),
    ], 5)
    k.add('paint', rear.geometry({ capFront: true, capBack: true }), [x, 0, 0])
    // A chrome strake along the cover's foot and a round boss where the hub would be.
    const strake: V3[] = []
    for (let j = 0; j <= 10; j++) {
      const z = -0.32 - (j / 10) * 0.46
      strake.push([x + sd * (rear.near(z).pts[1][0] + 0.002), 0.105, z])
    }
    tube(k, 'chrome', strake, 0.005, 24, 6)
    k.add('chrome', new SphereGeometry(0.026, 18, 8).scale(0.35, 1, 1), [x + sd * 0.09, r + 0.01, -wz])
    k.add('chrome', new TorusGeometry(0.042, 0.004, 6, 28).rotateY(Math.PI / 2), [x + sd * 0.09, r + 0.01, -wz])
    // Three chrome speed lines down the flank, from the front wing back to the spat.
    for (let i = 0; i < 3; i++) {
      const y = 0.17 + i * 0.026
      const z0 = 0.16 - i * 0.03
      const pts: V3[] = []
      for (let j = 0; j <= 10; j++) {
        const z = z0 - (j / 10) * 0.4
        pts.push([sd * (S.side(z) + 0.003), y, z])
      }
      tube(k, 'chrome', pts, 0.004, 20, 5)
    }
    // The comet's trail: a pale glow sweeping back and up from behind the front wheel.
    const trail: V3[] = []
    for (let j = 0; j <= 14; j++) {
      const t = j / 14
      const z = 0.56 - t * 0.9
      trail.push([sd * (S.side(z) + 0.005), 0.27 + 0.02 * t, z])
    }
    tube(k, 'lamp', trail, 0.003, 28, 5)
    k.add('lamp', new SphereGeometry(0.012, 10, 8), [sd * (S.side(0.56) + 0.006), 0.27, 0.56])
    S.wall('chrome', rbox(0.04, 0.01, 0.008, 0.004), sd, -0.08, 0.3, 0.004)
    S.wall('dark', plane(0.004, 0.2), sd, 0.12, 0.22, 0.003)
  }

  // The waterfall grille: tall chrome bars over black in a chrome shell on the nose, a slim
  // bumper on two irons under it, and the comet mascot (a star with a swept tail) on top.
  k.add('black', poly([[-0.092, 0.14], [0.092, 0.14], [0.092, 0.25], [0.062, 0.288], [-0.062, 0.288], [-0.092, 0.25]]), [0, 0, fz + 0.002])
  for (let i = -5; i <= 5; i++) {
    const top = Math.abs(i) > 3 ? 0.262 : 0.286
    k.add('chrome', box(0.006, top - 0.142, 0.008), [i * 0.0155, (top + 0.142) / 2, fz + 0.005])
  }
  {
    const shell: [number, number][] = [[-0.094, 0.138], [0.094, 0.138], [0.094, 0.25], [0.064, 0.29], [-0.064, 0.29], [-0.094, 0.25]]
    shell.forEach((a, i) => {
      const c = shell[(i + 1) % shell.length]
      beam(k, 'chrome', [a[0], a[1], fz + 0.005], [c[0], c[1], fz + 0.005], 0.01)
    })
  }
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.4, 0.13, 0.78], [-0.24, 0.125, 0.835], [0, 0.123, 0.85], [0.24, 0.125, 0.835], [0.4, 0.13, 0.78]], 0.012, 32, 8)
    for (const sd of SIDES) beam(k, 'dark', [sd * 0.09, 0.128, 0.76], [sd * 0.11, 0.125, 0.846], 0.014)
  }
  {
    const my = S.y(0, fz - 0.03) + 0.02
    k.add('chrome', new ConeGeometry(0.016, 0.03, 5), [0, my + 0.03, fz - 0.03])
    k.add('chrome', new SphereGeometry(0.014, 10, 8), [0, my + 0.03, fz - 0.03])
    tube(k, 'chrome', [[0, my + 0.03, fz - 0.03], [0, my + 0.024, fz - 0.07], [0, my + 0.012, fz - 0.12]], 0.005, 8, 5)
  }
  // Louvres down each side of the bonnet, a chrome spine down its middle.
  for (const sd of SIDES) for (let i = 0; i < 5; i++) {
    const z = 0.52 - i * 0.05
    S.top('dark', box(0.06, 0.012, 0.004), sd * 0.1, z, 0.003)
  }
  const spine: V3[] = []
  for (let j = 0; j <= 8; j++) {
    const z = fz - 0.05 - (j / 8) * 0.6
    spine.push([0, S.y(0, z) + 0.004, z])
  }
  tube(k, 'chrome', spine, 0.005, 16, 5)

  // The dorsal fin from the roof down the boat tail, a single round tail lamp at its foot, two
  // lamps at the wings' tips, chrome tail pipes.
  if (!fit.spoiler) {
    const fin: [number, number][] = [[-0.5, roofY(-0.5) - 0.01], [-0.62, 0.36], [-0.78, 0.3], [-0.8, 0.27], [-0.5, 0.27]]
    k.add('paint', poly(fin.map(([z, y]) => [-z, y])).rotateY(Math.PI / 2), [0.004, 0, 0])
    k.add('paint', poly(fin.map(([z, y]) => [z, y])).rotateY(-Math.PI / 2), [-0.004, 0, 0])
    tube(k, 'chrome', fin.slice(0, 4).map(([z, y]) => [0, y + 0.004, z] as V3), 0.004, 12, 5)
  }
  k.add('chrome', new TorusGeometry(0.03, 0.006, 6, 18), [0, 0.237, tz - 0.004])
  k.add('tail', new CylinderGeometry(0.026, 0.026, 0.01, 18).rotateX(Math.PI / 2), [0, 0.237, tz - 0.002])
  for (const sd of SIDES) k.add('tail', new SphereGeometry(0.014, 14, 10), [sd * WX, 0.172, -0.898])
  k.add('black', box(0.1, 0.036, 0.006), [0, 0.185, tz - 0.003])
  k.add('cream', box(0.088, 0.026, 0.006), [0, 0.185, tz - 0.005])
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.08, 12).rotateX(Math.PI / 2), [sd * 0.1, 0.1, -0.72])
    k.add('black', new CylinderGeometry(0.011, 0.011, 0.082, 12).rotateX(Math.PI / 2), [sd * 0.1, 0.1, -0.72])
  }

  // Inside: a bench in buttoned leather, a big thin wheel, a wooden dash.
  h.seat(k, -0.1, 0.24, -0.18, 0.15, 0.13)
  h.seat(k, 0.1, 0.24, -0.18, 0.15, 0.13)
  h.steering(k, -0.1, 0.4, 0.06)
  k.add('wood', rbox(0.36, 0.04, 0.04, 0.01), [0, 0.345, 0.1])

  h.brakes(k, () => WX - 0.025, wz, r, 0.12)
}
