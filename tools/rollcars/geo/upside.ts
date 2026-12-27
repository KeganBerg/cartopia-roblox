import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, glassRing, greenhouse, interior, plane, poly, slab, wellGeo, wellOutline, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, beam, decal, plate, rbox, sheet, tube, wellX, type V3 } from './kit'

// The Upside: Halloran's Lab's prize (Roblox only), the sixth test car, left on the ceiling in
// 1986. A folded-paper wedge of its time, white with safety-orange test stripes: one flat line
// from a chisel nose over the windscreen, boxy lamps popped up on the hood, black louvres down
// the back glass and a square-cut tail with a full-width ribbed lamp. What the lab added shows:
// crash-test markers on its doors and roof, copper-wound magnet coils glowing violet in the side
// ducts and on the rear deck, a round field ring at the tail, violet runners under the belly (it
// was seen from below for forty years), an amber test beacon and a whip aerial. Its wheels glow
// violet too (cars.mjs `wheels`). Our own drawing; the name is invented.

export const UPSIDE = { len: 1.52, wid: 0.88, wheel: 0.142 }

export function upsideGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = UPSIDE.wheel
  const wz = UPSIDE.len * 0.33
  const fz = 0.76
  const tz = -0.74

  // Body: one wedge with crisp folds, its top a flat plane and its tail cut square.
  const body = new Loft([
    bodyRing(fz, 0.372, 0.09, 0.14, 0.154, 0.3, 0.154),
    bodyRing(0.7, 0.4, 0.078, 0.162, 0.177, 0.32, 0.176),
    bodyRing(0.5, 0.424, 0.07, 0.212, 0.228, 0.34, 0.222),
    bodyRing(0.28, 0.43, 0.07, 0.238, 0.255, 0.34, 0.248),
    bodyRing(0.04, 0.432, 0.07, 0.254, 0.272, 0.34, 0.266),
    bodyRing(-0.2, 0.436, 0.07, 0.268, 0.287, 0.34, 0.282),
    bodyRing(-0.5, 0.44, 0.074, 0.29, 0.31, 0.34, 0.302),
    bodyRing(-0.68, 0.434, 0.09, 0.294, 0.312, 0.34, 0.306),
    bodyRing(tz, 0.424, 0.112, 0.288, 0.304, 0.34, 0.3),
  ], 4)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Cabin: the windscreen carries the hood's line on up, a flat roof, a long louvred back.
  const glass = new Loft([
    glassRing(0.33, 0.33, 0.236, 0.318, 0.252),
    glassRing(0.03, 0.35, 0.269, 0.278, 0.403),
    glassRing(-0.01, 0.35, 0.273, 0.272, 0.409),
    glassRing(-0.1, 0.35, 0.279, 0.268, 0.411),
    glassRing(-0.24, 0.348, 0.29, 0.266, 0.41),
    glassRing(-0.42, 0.34, 0.304, 0.262, 0.368),
    glassRing(-0.58, 0.33, 0.31, 0.256, 0.324),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.005, -0.25], pillar: [0.32, 0.01], belt: [0.32, -0.5], mirror: [0.2, 0.33, 0.25] })
  interior(k, h, -0.08, 0.16)
  const top = (z: number) => glass.near(z).pts[4][1]
  // A broad door pillar behind the side window, and the frameless glass's black split.
  for (const sd of SIDES) {
    const at = (z: number, f: number): V3 => {
      const p = glass.near(z).pts
      return [sd * (p[1][0] + (p[2][0] - p[1][0]) * f + 0.003), p[1][1] + (p[2][1] - p[1][1]) * f, z]
    }
    k.add('paint', sheet([[at(-0.185, 0), at(-0.19, 1)], [at(-0.225, 0), at(-0.22, 1)], [at(-0.27, 0), at(-0.25, 1)]], [sd, 0.4, 0]))
    beam(k, 'black', at(0.02, 0.04), at(0.02, 0.9), 0.006, 0.01)
  }
  // Louvres down the back glass: six black blades on two rails.
  for (let i = 0; i < 6; i++) {
    const z = -0.292 - i * 0.046
    k.add('black', box(0.5 - i * 0.004, 0.008, 0.04), [0, top(z) + 0.013, z], [0.12, 0, 0])
  }
  for (const sd of SIDES) beam(k, 'black', [sd * 0.246, top(-0.27) + 0.007, -0.27], [sd * 0.24, top(-0.55) + 0.007, -0.55], 0.012, 0.014)

  // Wheel arches: a square-shouldered box flare over each wheel, cut round the tyre, with the
  // black well showing between them.
  const R = 0.162
  for (const [zz, prof] of [
    [wz, [[-0.235, 0.236], [-0.15, 0.314], [0.09, 0.306], [0.212, 0.2], [0.2, 0.094]]],
    [-wz, [[-0.2, 0.118], [-0.2, 0.3], [-0.12, 0.3225], [0.13, 0.3215], [0.235, 0.268], [0.235, 0.08]]],
  ] as [number, [number, number][]][]) {
    const out: [number, number][] = [...prof]
    const arc: [number, number][] = []
    for (let i = 0; i <= 18; i++) { const a = -0.35 + (i / 18) * (Math.PI + 0.7); arc.push([Math.cos(a) * R, r - 0.004 + Math.sin(a) * R]) }
    const front = zz > 0
    const wx = wellX(S, zz, R)
    const x0 = front ? 0.3 : 0.4, x1 = 0.474
    for (const sd of SIDES) {
      // The flare's side view runs (z back to front, y); its foot tucks down either side of the arch.
      const sh: [number, number][] = [[out[0][0], Math.min(out[0][1], front ? 0.08 : 0.118)], ...out, ...arc]
      k.add('paint', slab(sh, x1 - x0), [(sd * (x0 + x1)) / 2, 0, zz], [0, -Math.PI / 2, 0])
      // (Its inside, lined in black rubber that shows as a thin lip.)
      for (let i = 1; i <= 18; i++) {
        const [z0, y0] = arc[i - 1], [z1, y1] = arc[i]
        k.add('black', box(x1 - x0 - 0.004, 0.007, Math.hypot(z1 - z0, y1 - y0) + 0.002), [(sd * (x0 + x1 + 0.012)) / 2, (y0 + y1) / 2, zz + (z0 + z1) / 2], [Math.atan2(y0 - y1, z1 - z0), 0, 0])
      }
      // (The front one stands clear of the hood, so its inner side is closed too.)
      if (front) k.add('paint', slab(arc, 0.006), [sd * (x0 + 0.003), 0, zz], [0, -Math.PI / 2, 0])
      const well = wellOutline(R + 0.002, r, () => true, 18)
      k.add('black', wellGeo(well), [sd * (wx + 0.002), r - 0.004, zz], [0, (sd * Math.PI) / 2, 0])
      // (And black behind the open blades, down to the sill.)
      k.add('black', disc(r * 0.74, 20), [sd * (wx + 0.002), r, zz], [0, (sd * Math.PI) / 2, 0])
    }
  }

  // The black belt all round where top meets bottom: a rubbing strip along each flank.
  for (const sd of SIDES) {
    for (const [a, b] of [[0.28, -0.02], [-0.02, -0.3]]) {
      const y = 0.176
      beam(k, 'black', [sd * (S.side(a) + 0.002), y, a], [sd * (S.side(b) + 0.002), y, b], 0.014, 0.008)
    }
    // Door: shut lines and a flush square handle.
    for (const [z, y1] of [[0.26, 0.222], [-0.12, 0.254]]) S.wall('black', box(0.0035, y1 - 0.086, 0.002), sd, z, (y1 + 0.086) / 2, 0.001)
    S.wall('black', rbox(0.05, 0.018, 0.004, 0.003), sd, -0.06, 0.222, 0.002)
    // The test stripes: two orange bars sweeping up the door from the sill.
    for (const [z, w] of [[0.085, 0.05], [0.02, 0.022]]) {
      S.wall('orange', poly([[-w / 2, -0.04], [w / 2, -0.04], [w / 2 + 0.05, 0.03], [-w / 2 + 0.05, 0.03]]), sd, z, 0.122, 0.0025)
      S.wall('orange', poly([[-w / 2, 0], [w / 2, 0], [w / 2 + 0.034, 0.046], [-w / 2 + 0.034, 0.046]]), sd, z - 0.056, 0.19, 0.0025)
    }
    // Crash-test marker on the door: quartered black and white in a black rim.
    marker((part, geo, out) => S.wall(part, geo, sd, 0.2, 0.128, out), 0.033)
  }

  // Side ducts: a deep black opening behind each door with a magnet coil standing in it, a
  // violet core wound in copper between two chrome cheeks.
  for (const sd of SIDES) {
    const z0 = -0.225
    S.wall('black', poly([[-0.085, -0.055], [0.07, -0.055], [0.1, 0.058], [-0.055, 0.058]]), sd, z0, 0.19, 0.0045)
    const x = sd * (S.side(z0) + 0.004)
    k.add('violet', new CylinderGeometry(0.02, 0.02, 0.13, 12), [x, 0.19, z0], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 6; i++) k.add('waffle', new TorusGeometry(0.023, 0.0055, 5, 14), [x, 0.19, z0 - 0.045 + i * 0.018])
    for (const e of [-1, 1]) k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.01, 14), [x, 0.19, z0 + e * 0.062], [Math.PI / 2, 0, 0])
  }

  // Hood: the off-centre stripes run from the nose to the glass, a shut line, a vent.
  band(k, S, 'orange', 0.035, 0.085, 0.752, 0.345, 6)
  band(k, S, 'orange', -0.027, 0.02, 0.752, 0.345, 6)
  if (!fit.hood) {
    k.add('black', decal(S, [[-0.27, 0.47], [-0.06, 0.47], [-0.06, 0.4], [-0.27, 0.4]], 0.003))
    for (let i = 0; i < 4; i++) S.top('dark', box(0.19, 0.007, 0.008), -0.165, 0.462 - i * 0.018, 0.008)
  }
  // ...and on over the roof.
  const roofStrip = (x: number, w: number, a: number, b: number) => {
    const n = 5
    for (let i = 0; i < n; i++) {
      const za = a + ((b - a) * i) / n, zb = a + ((b - a) * (i + 1)) / n
      const ya = top(za) + 0.0115, yb = top(zb) + 0.0115
      k.add('orange', plane(w, Math.hypot(za - zb, ya - yb) + 0.001), [x, (ya + yb) / 2, (za + zb) / 2], [-Math.PI / 2 + Math.atan2(yb - ya, za - zb), 0, 0])
    }
  }
  roofStrip(0.035, 0.085, 0.0, -0.245)
  roofStrip(-0.027, 0.02, 0.0, -0.245)
  // The roof's own marker, read from above by the lab's cameras.
  marker((part, geo, out) => k.add(part, geo, [0.16, top(-0.08) + 0.0105 + out, -0.08], [-Math.PI / 2, 0, 0]), 0.05)
  // Test beacon and whip aerial.
  k.add('black', new CylinderGeometry(0.026, 0.03, 0.012, 16), [-0.15, top(-0.15) + 0.014, -0.15])
  k.add('amber', new SphereGeometry(0.022, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [-0.15, top(-0.15) + 0.02, -0.15], [0, 0, 0], [1, 1.25, 1])
  tube(k, 'black', [[-0.31, 0.312, -0.62], [-0.312, 0.44, -0.65], [-0.314, 0.56, -0.71]], 0.0028, 8, 5)
  k.add('orange', new SphereGeometry(0.008, 8, 6), [-0.314, 0.563, -0.712])
  k.add('black', new CylinderGeometry(0.01, 0.013, 0.014, 10), [-0.31, 0.312, -0.62])

  // Lamps: two boxy pods popped up, each with a pair of square lamps, sealed-beam style.
  for (const sd of SIDES) {
    const z = 0.56, x = sd * 0.21, y = S.y(0.21, z)
    k.add('paint', slab([[-0.07, -0.012], [0.028, -0.004], [0.034, 0.048], [0.02, 0.056]], 0.15), [x, y, z], [0, -Math.PI / 2, 0])
    k.add('black', box(0.138, 0.044, 0.004), [x, y + 0.023, z + 0.0335], [-0.11, 0, 0])
    for (const e of [-1, 1]) {
      k.add('chrome', rbox(0.062, 0.037, 0.004, 0.004), [x + e * 0.0335, y + 0.023, z + 0.0355], [-0.11, 0, 0])
      k.add('lamp', plane(0.054, 0.029), [x + e * 0.0335, y + 0.0232, z + 0.0382], [-0.11, 0, 0])
    }
  }
  // Nose: a black bumper band with square markers at its ends, a thin violet sensor line and a
  // tow hook; a chin blade below.
  k.add('black', rbox(0.7, 0.026, 0.02, 0.006), [0, 0.122, fz + 0.001])
  k.add('violet', box(0.3, 0.005, 0.004), [0, 0.123, fz + 0.012])
  for (const sd of SIDES) {
    k.add('amber', box(0.055, 0.013, 0.004), [sd * 0.305, 0.123, fz + 0.012])
    k.add('lamp', box(0.055, 0.013, 0.004), [sd * 0.24, 0.123, fz + 0.012])
  }
  k.add('orange', new TorusGeometry(0.016, 0.005, 6, 14), [0.19, 0.092, fz + 0.012])
  if (!fit.kit) {
    k.add('black', rbox(0.74, 0.012, 0.09, 0.004), [0, 0.07, fz - 0.022])
    for (const sd of SIDES) {
      k.add('black', rbox(0.022, 0.026, 0.5, 0.006), [sd * 0.43, 0.075, 0])
      k.add('orange', box(0.004, 0.006, 0.46), [sd * 0.4425, 0.077, 0])
    }
  }

  // Rear deck: a coil lying across it in a black tray.
  {
    const z = -0.655, y = S.y(0, z)
    k.add('black', decal(S, [[-0.27, -0.605], [0.27, -0.605], [0.27, -0.705], [-0.27, -0.705]], 0.003))
    k.add('violet', new CylinderGeometry(0.02, 0.02, 0.44, 12), [0, y + 0.018, z], [0, 0, Math.PI / 2])
    for (const c of [-1, 1]) for (let i = 0; i < 7; i++) k.add('waffle', new TorusGeometry(0.023, 0.006, 5, 14), [c * (0.055 + i * 0.022), y + 0.018, z], [0, Math.PI / 2, 0])
    for (const x of [-0.215, -0.03, 0.03, 0.215]) k.add('chrome', new CylinderGeometry(0.031, 0.031, 0.01, 14), [x, y + 0.018, z], [0, 0, Math.PI / 2])
  }

  // Wing: a flat plank on two upright fins, orange along its tail edge.
  if (!fit.spoiler) {
    const y = 0.418, z = -0.69
    for (const sd of SIDES) k.add('paint', slab([[-0.075, -0.115], [0.055, -0.118], [0.02, 0.012], [-0.075, 0.012]], 0.016), [sd * 0.375, y, z], [0, -Math.PI / 2, 0])
    k.add('paint', rbox(0.766, 0.016, 0.104, 0.005), [0, y + 0.012, z - 0.022], [0.06, 0, 0])
    k.add('orange', box(0.75, 0.0165, 0.014), [0, y + 0.0155, z - 0.0785], [0.06, 0, 0])
  }

  // Tail: a black panel the car's whole width, ribbed lamps end to end round the plate, and the
  // field ring below it, a violet hoop round a dark bell, a square pipe either side.
  k.add('black', box(0.8, 0.088, 0.008), [0, 0.238, tz - 0.002])
  for (const sd of SIDES) {
    k.add('tail', box(0.2, 0.05, 0.006), [sd * 0.275, 0.246, tz - 0.007])
    k.add('amber', box(0.2, 0.012, 0.006), [sd * 0.275, 0.211, tz - 0.007])
    for (let i = 0; i < 5; i++) k.add('black', box(0.004, 0.066, 0.006), [sd * (0.195 + i * 0.04), 0.238, tz - 0.0095])
  }
  k.add('orange', box(0.31, 0.004, 0.004), [0, 0.274, tz - 0.0075])
  plate(k, 0.236, tz - 0.006)
  if (!fit.kit) k.add('black', slab([[-0.05, -0.03], [0.012, -0.03], [0.012, 0.03], [0, 0.03]], 0.76), [0, 0.112, tz - 0.006], [0, -Math.PI / 2, 0])
  if (!fit.exhaust) {
    k.add('chrome', new CylinderGeometry(0.047, 0.05, 0.05, 22, 1, true), [0, 0.136, tz - 0.024], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.046, 22), [0, 0.136, tz - 0.022], [0, Math.PI, 0])
    k.add('violet', new TorusGeometry(0.041, 0.006, 8, 24), [0, 0.136, tz - 0.047])
    k.add('violet', new SphereGeometry(0.014, 10, 8), [0, 0.136, tz - 0.026])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.07, 0.034, 0.05, 0.005), [sd * 0.2, 0.128, tz - 0.018])
      k.add('black', plane(0.058, 0.024), [sd * 0.2, 0.128, tz - 0.0435], [0, Math.PI, 0])
    }
  }

  // Belly: a black tray with two violet runners between the wheels.
  k.add('black', box(0.6, 0.006, 1.16), [0, 0.069, 0])
  for (const sd of SIDES) k.add('violet', box(0.022, 0.006, 0.62), [sd * 0.17, 0.0645, 0])

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}

// A crash-test marker: a black disc with two white quarters, drawn by `put` at how far out.
function marker(put: (part: 'black' | 'cream', geo: ReturnType<typeof disc>, out: number) => void, r: number) {
  put('black', disc(r, 24), 0.0025)
  for (const a of [0, Math.PI]) {
    const pts: [number, number][] = [[0, 0]]
    for (let i = 0; i <= 6; i++) pts.push([Math.cos(a + (i / 6) * (Math.PI / 2)) * r * 0.86, Math.sin(a + (i / 6) * (Math.PI / 2)) * r * 0.86])
    put('cream', poly(pts) as unknown as ReturnType<typeof disc>, 0.0035)
  }
}
