import { CylinderGeometry, ExtrudeGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, flatWell, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, tube, wellX, type V3 } from './kit'

// Solenne Sunskate: a solar racer. One wide, thin, smooth wing of a body, its top covered in
// four great panels of solar cells laid out on a fine silver grid, a clear bubble canopy in
// the middle with the driver in a white helmet and a chrome rim round it, teardrop fairings
// swelling over each wheel, a light blade across the nose, a slim tail fin with a light along
// its edge and a radio whip. Our own drawing; the name is invented.

export const SUNSKATE = { len: 1.4, wid: 0.86, wheel: 0.13 }

export function sunskateGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SUNSKATE.wheel
  const wz = SUNSKATE.len * 0.33
  const fz = 0.7
  const tz = -0.7

  const body = new Loft([
    bodyRing(fz, 0.3, 0.12, 0.13, 0.136, 0.2, 0.14, true),
    bodyRing(0.67, 0.38, 0.106, 0.138, 0.152, 0.26, 0.16, true),
    bodyRing(0.57, 0.42, 0.1, 0.146, 0.166, 0.3, 0.182, true),
    bodyRing(0.35, 0.43, 0.1, 0.15, 0.172, 0.3, 0.195, true),
    bodyRing(0.1, 0.43, 0.1, 0.15, 0.172, 0.3, 0.2, true),
    bodyRing(-0.2, 0.43, 0.1, 0.148, 0.168, 0.3, 0.195, true),
    bodyRing(-0.45, 0.43, 0.1, 0.144, 0.162, 0.3, 0.185, true),
    bodyRing(-0.62, 0.42, 0.104, 0.138, 0.154, 0.28, 0.172, true),
    bodyRing(tz, 0.38, 0.112, 0.13, 0.144, 0.26, 0.158, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Bubble canopy: clear all round, a chrome rim along its foot.
  const glass = new Loft([
    glassRing(0.28, 0.1, 0.19, 0.08, 0.2, true),
    glassRing(0.22, 0.12, 0.192, 0.105, 0.26, true),
    glassRing(0.12, 0.128, 0.196, 0.115, 0.31, true),
    glassRing(0.0, 0.13, 0.198, 0.115, 0.325, true),
    glassRing(-0.12, 0.128, 0.198, 0.11, 0.315, true),
    glassRing(-0.22, 0.12, 0.196, 0.1, 0.28, true),
    glassRing(-0.3, 0.1, 0.193, 0.08, 0.21, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const rim: V3[] = []
  for (let i = 0; i <= 28; i++) {
    const a = (i / 28) * Math.PI * 2
    const z = -0.01 + Math.cos(a) * 0.29
    const x = Math.sin(a) * 0.128 * Math.sqrt(Math.max(0, 1 - ((z + 0.01) / 0.31) ** 2)) * 1.05
    rim.push([x, S.y(x, z) + 0.006, z])
  }
  tube(k, 'chrome', rim, 0.006, 56, 6)
  h.seat(k, 0, 0.14, -0.06, 0.15, 0.09)
  k.add('cream', new SphereGeometry(0.045, 18, 12), [0, 0.27, -0.06])
  k.add('glass', new SphereGeometry(0.046, 18, 12, -Math.PI / 2.5, Math.PI / 1.25, Math.PI / 3, Math.PI / 3), [0, 0.27, -0.06])
  h.steering(k, 0, 0.21, 0.08)

  // Teardrop fairings over each wheel, a black opening cut under each.
  const R = 0.152
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    k.add('paint', new SphereGeometry(1, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.39, S.y(0.39, zz) - 0.03, zz], [0, 0, 0], [0.068, 0.135, 0.21])
    k.add('stripe', new SphereGeometry(1, 16, 6, 0, Math.PI * 2, 0, Math.PI / 6), [sd * 0.39, S.y(0.39, zz) - 0.03 + 0.0015, zz], [0, 0, 0], [0.069, 0.136, 0.211])
  }

  // Solar cells: four great panels on the top, either side of the canopy and ahead of and
  // behind it, each crossed by a fine silver grid.
  const cells = (x0: number, x1: number, z0: number, z1: number, nx: number, nz: number) => {
    const w = Math.abs(x1 - x0) / nx, l = Math.abs(z1 - z0) / nz
    for (let i = 0; i < nx; i++) for (let j = 0; j < nz; j++) {
      const x = Math.min(x0, x1) + w * (i + 0.5), z = Math.min(z0, z1) + l * (j + 0.5)
      S.top('black', box(w - 0.006, l - 0.006, 0.003), x, z, 0.0025)
      for (const t of [-0.25, 0.25]) S.top('chrome', box(0.0016, l - 0.006, 0.0015), x + t * w, z, 0.005) // (its silver wires)
    }
  }
  if (!fit.hood) cells(-0.3, 0.3, 0.62, 0.36, 8, 4)
  for (const sd of SIDES) cells(sd * 0.165, sd * 0.33, 0.3, -0.35, 3, 10)
  cells(-0.3, 0.3, -0.38, -0.62, 8, 4)

  // Nose: a light blade right across, two small intakes and a black lip.
  const blade: V3[] = []
  for (let i = 0; i <= 14; i++) {
    const x = -0.26 + (i / 14) * 0.52
    blade.push([x, 0.133, fz + 0.003 - (x / 0.26) ** 2 * 0.015])
  }
  tube(k, 'lamp', blade, 0.005, 28, 6)
  for (const sd of SIDES) k.add('black', rbox(0.08, 0.008, 0.006, 0.003), [sd * 0.12, 0.118, fz + 0.002])
  if (!fit.kit) k.add('black', box(0.58, 0.006, 0.04), [0, 0.112, fz - 0.015])

  // Sides: a black sill, a racing number roundel and a stripe along the top edges.
  for (const sd of SIDES) {
    if (!fit.kit) k.add('black', rbox(0.02, 0.016, 0.5, 0.006), [sd * (S.side(0) + 0.001), 0.105, 0])
    S.wall('cream', new CylinderGeometry(0.026, 0.026, 0.002, 18).rotateX(Math.PI / 2), sd, 0.0, 0.125, 0.003)
    band(k, S, 'stripe', sd * 0.395, 0.025, 0.6, -0.6, 10)
  }

  // Tail: a slim fin with a red light down its trailing edge, a radio whip, a light bar
  // across the tail and the plate.
  if (!fit.spoiler) {
    const fy = S.y(0, -0.45)
    const fin = new ExtrudeGeometry(new Shape([[-0.38, fy - 0.01], [-0.66, S.y(0, -0.66) - 0.01], [-0.7, 0.31], [-0.655, 0.31]].map(([a, b]) => new Vector2(a, b))), { depth: 0.004, bevelEnabled: true, bevelThickness: 0.004, bevelSize: 0.004, bevelSegments: 3 })
    fin.translate(0, 0, -0.002)
    k.add('paint', fin, [0, 0, 0], [0, -Math.PI / 2, 0])
    h.bar(k, 'tail', [0, 0.31, -0.7], [0, S.y(0, -0.68) + 0.004, -0.68], 0.006)
  }
  h.bar(k, 'black', [0.2, S.y(0.2, -0.55), -0.55], [0.205, 0.5, -0.57], 0.002)
  k.add('black', plane(0.6, 0.02), [0, 0.13, tz - 0.002], [0, Math.PI, 0])
  k.add('tail', box(0.56, 0.01, 0.004), [0, 0.13, tz - 0.005])
  k.add('chrome', rbox(0.1, 0.024, 0.004, 0.004), [0, 0.11, tz - 0.002])
  // Solar charging light: a small green-white lamp each side of the canopy's back.
  for (const sd of SIDES) k.add('mint', new TorusGeometry(0.008, 0.003, 4, 10), [sd * 0.08, S.y(0.08, -0.33) + 0.005, -0.33], [Math.PI / 2, 0, 0])
  void poly

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
