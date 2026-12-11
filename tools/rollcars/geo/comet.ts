import { CircleGeometry, ConeGeometry, CylinderGeometry, ExtrudeGeometry, LatheGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { box, disc, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, lampPod, tube, type V3 } from './kit'

// Orbita Comet: a rocket car. A smooth rocket body with a chrome nose cone, chrome bands
// and a row of portholes; a glass dome over the pilot on a chrome collar with an antenna
// behind; each wheel out on a chrome arm under its own rounded mudguard; three swept fins at
// the tail edged in chrome; a big bell nozzle glowing white, amber and red; two small booster
// rockets under the side fins. Our own drawing; the name is invented.

export const COMET = { len: 1.56, wid: 0.78, wheel: 0.14 }

const round = (z: number, w: number, h: number, yc: number): Section => {
  const pts: Pt[] = []
  for (let i = 0; i <= 10; i++) {
    const a = -Math.PI / 2 + (i / 10) * Math.PI
    pts.push([i === 0 || i === 10 ? 0 : Math.cos(a) * w, yc + Math.sin(a) * h])
  }
  return { z, pts }
}

// A shape turned round z (profile pairs of [radius, z] from back to front).
function turned(p: [number, number][], seg = 24) {
  const g = new LatheGeometry(p.map(([x, y]) => new Vector2(Math.max(0.001, x), y)), seg)
  g.rotateX(Math.PI / 2)
  return g
}

// A fin from an outline in its own plane, with rounded edges.
function fin(pts: [number, number][], t = 0.006) {
  const g = new ExtrudeGeometry(new Shape(pts.map(([a, b]) => new Vector2(a, b))), { depth: t, bevelEnabled: true, bevelThickness: 0.004, bevelSize: 0.004, bevelSegments: 3 })
  g.translate(0, 0, -t / 2)
  return g
}

export function cometGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = COMET.wheel
  const wz = COMET.len * 0.33
  const yc = 0.3

  // Rocket body: nose cone, the barrel, and a gentle taper to the nozzle.
  const body = new Loft([
    round(0.78, 0.006, 0.006, yc),
    round(0.74, 0.06, 0.055, yc),
    round(0.64, 0.12, 0.11, yc),
    round(0.5, 0.17, 0.15, yc),
    round(0.3, 0.195, 0.17, yc),
    round(0.0, 0.2, 0.175, yc),
    round(-0.3, 0.195, 0.17, yc),
    round(-0.55, 0.17, 0.15, yc),
    round(-0.7, 0.135, 0.12, yc),
  ], 6)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const rad = (z: number) => body.near(z).pts[5][0]

  // Nose cone: a chrome tip, a chrome band at its root and two lamps in its flanks.
  k.add('chrome', turned([[0, 0.795], [0.012, 0.785], [0.035, 0.76], [0.058, 0.738], [0.06, 0.735]].reverse().map(([a, b]) => [a + 0.002, b]) as [number, number][]), [0, yc, 0])
  for (const z of [0.6, -0.2, -0.62]) k.add('chrome', new TorusGeometry(1, 0.012, 6, 32), [0, yc, z], [0, 0, 0], [rad(z) + 0.002, (body.near(z).pts[10][1] - yc) + 0.002, 1])
  for (const sd of SIDES) lampPod(k, sd * 0.08, yc - 0.03, 0.66, 0.026, 1)

  // Portholes along each side.
  for (const sd of SIDES) for (const z of [0.38, -0.36, -0.48]) {
    const x = rad(z)
    k.add('chrome', new TorusGeometry(0.022, 0.006, 6, 16), [sd * (x + 0.002), yc + 0.04, z], [0, Math.PI / 2, 0])
    k.add('glass', new CircleGeometry(0.02, 16), [sd * (x + 0.001), yc + 0.04, z], [0, sd * Math.PI / 2, 0])
  }

  // Dome: glass over the pilot on a chrome collar, the pilot in a helmet, an antenna behind.
  const dz = 0.1
  const dy = body.near(dz).pts[10][1] - 0.02
  k.add('glass', new SphereGeometry(1, 28, 14, 0, Math.PI * 2, 0, Math.PI / 2), [0, dy, dz], [0, 0, 0], [0.13, 0.12, 0.17])
  k.add('chrome', new TorusGeometry(1, 0.012, 6, 32), [0, dy, dz], [Math.PI / 2, 0, 0], [0.13, 0.17, 1])
  h.seat(k, 0, dy - 0.06, dz - 0.03, 0.15, 0.1)
  k.add('cream', new SphereGeometry(0.04, 18, 12), [0, dy + 0.05, dz - 0.02])
  k.add('glass', new SphereGeometry(0.041, 18, 8, -Math.PI / 2.4, Math.PI / 1.2, Math.PI / 2.6, Math.PI / 4), [0, dy + 0.05, dz - 0.02])
  h.bar(k, 'chrome', [0, body.near(-0.2).pts[10][1], -0.2], [0, body.near(-0.2).pts[10][1] + 0.12, -0.22], 0.003)
  k.add('lamp', new SphereGeometry(0.009, 10, 8), [0, body.near(-0.2).pts[10][1] + 0.125, -0.222])

  // Wheels out on chrome arms, each under its own rounded mudguard with a red tail-light at
  // the back of the rear ones.
  const gx = 0.33
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    k.add('paint', new SphereGeometry(1, 28, 10, 0, Math.PI * 2, 0, Math.PI / 2), [sd * gx, r + 0.03, zz], [0, 0, 0], [0.075, 0.13, 0.2])
    k.add('chrome', new TorusGeometry(1, 0.008, 4, 28, Math.PI), [sd * gx, r + 0.03, zz], [0, Math.PI / 2, 0], [0.2, 0.13, 1])
    k.add('black', new CylinderGeometry(1, 1, 0.004, 24), [sd * gx, r + 0.03, zz], [0, 0, 0], [0.074, 1, 0.198])
    tube(k, 'chrome', [[sd * (rad(zz) - 0.01), yc - 0.06, zz], [sd * (gx - 0.1), r + 0.08, zz], [sd * (gx - 0.06), r + 0.06, zz]], 0.012, 8, 8)
    if (zz < 0) k.add('tail', new SphereGeometry(0.01, 10, 6), [sd * gx, r + 0.06, zz - 0.19])
    else k.add('amber', new SphereGeometry(0.01, 10, 6), [sd * gx, r + 0.06, zz + 0.19])
  }

  // Fins: two swept down and out at the sides and one standing up, each edged in chrome.
  if (!fit.spoiler) {
    const outline: [number, number][] = [[-0.36, 0], [-0.7, 0], [-0.8, 0.2], [-0.72, 0.2]]
    for (const a of [0, (2 * Math.PI) / 3, (-2 * Math.PI) / 3]) {
      const g = fin(outline)
      g.rotateY(-Math.PI / 2)
      g.translate(0, 0.1, 0)
      g.rotateZ(a)
      k.add('paint', g, [0, yc, 0])
    }
  }

  // Tail: the bell nozzle, glowing in rings from white to red, and two small boosters.
  if (!fit.exhaust) {
    k.add('chrome', turned([[0.13, -0.7], [0.11, -0.72], [0.1, -0.74], [0.115, -0.77], [0.14, -0.8]].reverse() as [number, number][], 28), [0, yc, 0])
    k.add('dark', turned([[0.12, -0.7], [0.1, -0.72], [0.09, -0.74], [0.105, -0.77], [0.13, -0.795]] as [number, number][], 28), [0, yc, 0])
    k.add('tail', disc(0.1, 24), [0, yc, -0.735], [0, Math.PI, 0])
    k.add('amber', disc(0.065, 24), [0, yc, -0.737], [0, Math.PI, 0])
    k.add('lamp', disc(0.032, 24), [0, yc, -0.739], [0, Math.PI, 0])
    for (const sd of SIDES) {
      const bx = sd * 0.17, by = yc - 0.14
      k.add('paint', turned([[0.001, -0.3], [0.02, -0.33], [0.035, -0.4], [0.038, -0.6], [0.035, -0.68]].reverse() as [number, number][]), [bx, by - yc + yc, 0].map((v, i) => (i === 1 ? by : v)) as V3)
      k.add('chrome', new CylinderGeometry(0.03, 0.036, 0.03, 18, 1, true), [bx, by, -0.695], [Math.PI / 2, 0, 0])
      k.add('amber', disc(0.028, 18), [bx, by, -0.684], [0, Math.PI, 0])
      k.add('lamp', disc(0.012, 12), [bx, by, -0.6845], [0, Math.PI, 0])
    }
  }

  // Racing stripe: a band right round the barrel behind the nose, and one down the top.
  for (let i = 0; i < 10; i++) {
    const z0 = 0.55 - i * 0.12, z1 = z0 - 0.12
    const y0 = body.near(z0).pts[10][1], y1 = body.near(z1).pts[10][1]
    if (z0 < 0.25 && z0 > -0.1) continue
    k.add('stripe', box(0.06, 0.003, Math.hypot(z1 - z0, y1 - y0) + 0.002), [0, (y0 + y1) / 2 + 0.002, (z0 + z1) / 2], [Math.atan2(y1 - y0, z0 - z1), 0, 0])
  }
  k.add('stripe', new CylinderGeometry(1, 1, 0.05, 32, 1, true), [0, yc, 0.52], [Math.PI / 2, 0, 0], [rad(0.52) + 0.003, 1, body.near(0.52).pts[10][1] - yc + 0.003])
  void ConeGeometry

  h.brakes(k, gx - 0.02, wz, r, 0.1)
}
