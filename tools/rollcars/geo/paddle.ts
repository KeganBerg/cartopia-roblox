import { CircleGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, lampPod, tube, wellX, type V3 } from './kit'

// Harbor Paddle: a car that is also a boat. A varnished-wood deck over a V hull that rises to a
// sharp bow, lamps set into the bow's flanks with red and green running lights behind them, a
// chrome rub rail and portholes down each side, rubber fenders hanging off the topsides, an
// open cockpit with a chrome coaming behind a curved, chrome-framed windscreen, a life ring and
// a coil of rope on the after deck, a flag at the stern and an outboard motor on the flat
// transom. Our own drawing; the name is invented.

export const PADDLE = { len: 1.4, wid: 0.74, wheel: 0.15 }

// A hull half ring: a V bottom from the keel to a hard chine, upright topsides, a rounded
// gunwale and a crowned deck. Points 3 (topside) and 5 (deck edge) line up with bodyRing's.
const hull = (z: number, w: number, yb: number, ysh: number, yc: number): Section => {
  const pts: Pt[] = [
    [0, yb], [w * 0.55, yb + 0.025, true], [w, yb + 0.075, true], [w, ysh, true],
    [w * 0.97, ysh + 0.01], [w * 0.86, yc - 0.004], [w * 0.4, yc + 0.003], [0, yc + 0.006],
  ]
  return { z, pts }
}

export function paddleGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PADDLE.wheel
  const wz = PADDLE.len * 0.33
  const tz = -0.68

  const body = new Loft([
    hull(0.7, 0.03, 0.29, 0.31, 0.314),
    hull(0.675, 0.12, 0.205, 0.3, 0.312),
    hull(0.62, 0.24, 0.145, 0.29, 0.306),
    hull(0.52, 0.32, 0.105, 0.28, 0.3),
    hull(0.4, 0.352, 0.092, 0.275, 0.296),
    hull(0.2, 0.362, 0.086, 0.272, 0.294),
    hull(-0.1, 0.364, 0.086, 0.272, 0.294),
    hull(-0.4, 0.362, 0.088, 0.272, 0.294),
    hull(-0.6, 0.355, 0.095, 0.274, 0.296),
    hull(tz, 0.344, 0.1, 0.276, 0.298),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // Wheel arches.
  const R = 0.172
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Fore deck: varnished planks from the bow back to the windscreen, with dark seams and a
  // pale king plank down the middle; the after deck the same behind the cockpit.
  const planks = (z0: number, z1: number) => {
    for (let i = -3; i <= 3; i++) {
      const x = i * 0.07
      const zf = Math.min(z0, 0.7 - Math.abs(x) * 0.9)
      if (zf - z1 < 0.04) continue
      band(k, S, i === 0 ? 'cream' : 'wood', x, i === 0 ? 0.03 : 0.064, zf, z1, 6, 0.003)
    }
  }
  if (!fit.hood) planks(0.68, 0.18)
  planks(-0.47, -0.67)

  // Cockpit: a dark well framed by a chrome coaming, two bucket seats and a bench behind,
  // a wooden dash with a wheel and gauges.
  const cz0 = 0.14, cz1 = -0.45, cw = 0.27
  S.top('cabin', poly([[-cw, cz1 - (cz0 + cz1) / 2], [cw, cz1 - (cz0 + cz1) / 2], [cw, cz0 - (cz0 + cz1) / 2], [-cw, cz0 - (cz0 + cz1) / 2]].map(([x, z]) => [x, z])), 0, (cz0 + cz1) / 2, 0.003)
  const coam: V3[] = []
  for (let i = 0; i <= 24; i++) {
    const a = (i / 24) * Math.PI * 2
    const x = Math.cos(a) * cw, z = (cz0 + cz1) / 2 + Math.sin(a) * (cz0 - cz1) / 2
    const sx = Math.sign(x) * Math.min(Math.abs(x) * 1.25, cw), sz = (cz0 + cz1) / 2 + Math.sign(z - (cz0 + cz1) / 2) * Math.min(Math.abs(z - (cz0 + cz1) / 2) * 1.2, (cz0 - cz1) / 2)
    coam.push([sx, S.y(sx, sz) + 0.008, sz])
  }
  tube(k, 'chrome', coam, 0.007, 48, 6)
  for (const sd of SIDES) h.seat(k, sd * 0.13, 0.22, -0.08, 0.16, 0.14)
  k.add('seat', rbox(0.46, 0.05, 0.12, 0.02), [0, 0.25, -0.36])
  k.add('seat', rbox(0.46, 0.1, 0.03, 0.012), [0, 0.32, -0.41], [-0.2, 0, 0])
  k.add('wood', rbox(0.5, 0.05, 0.06, 0.015), [0, 0.31, 0.12])
  for (const x of [-0.04, 0.0, 0.04]) k.add('chrome', new TorusGeometry(0.012, 0.003, 4, 12), [x, 0.315, 0.088])
  h.steering(k, 0.13, 0.33, 0.06)

  // Windscreen: a curved glass shield on chrome posts with a chrome top rail.
  const wsY = S.y(0, 0.17)
  const ws: [number, number][] = []
  for (let i = 0; i <= 8; i++) ws.push([-0.26 + (i / 8) * 0.52, 0])
  for (let i = 0; i <= 8; i++) {
    const x = 0.26 - (i / 8) * 0.52
    ws.push([x, 0.11 - 0.035 * (x / 0.26) ** 2])
  }
  k.add('glass', slab(ws, 0.006), [0, wsY, 0.17], [-0.35, 0, 0])
  const rail: V3[] = []
  for (let i = 0; i <= 10; i++) {
    const x = -0.26 + (i / 10) * 0.52
    const y = 0.11 - 0.035 * (x / 0.26) ** 2
    rail.push([x, wsY + y * Math.cos(0.35), 0.17 - y * Math.sin(0.35)])
  }
  tube(k, 'chrome', rail, 0.006, 20, 6)
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.262, wsY - 0.005, 0.172], [sd * 0.262, wsY + 0.075 * Math.cos(0.35), 0.17 - 0.075 * Math.sin(0.35)], 0.008)

  // Sides: a chrome rub rail along the gunwale, three portholes, a cream boot-top line along
  // the waterline, two rubber fenders hung on ropes, and the running lights near the bow.
  for (const sd of SIDES) {
    const rub: V3[] = []
    for (let i = 0; i <= 20; i++) {
      const z = 0.69 - (1.37 * i) / 20
      const p = body.near(z).pts[3]
      rub.push([sd * (p[0] + 0.004), p[1] - 0.006, z])
    }
    tube(k, 'chrome', rub, 0.006, 40, 6)
    for (const z of [0.12, -0.02, -0.16]) {
      S.wall('chrome', new TorusGeometry(0.02, 0.005, 6, 16), sd, z, 0.215, 0.003)
      S.wall('glass', new CircleGeometry(0.018, 16), sd, z, 0.215, 0.002)
    }
    for (const [z0, z1] of [[0.27, 0.0], [0.0, -0.27]]) {
      const n = 4
      for (let i = 0; i < n; i++) {
        const za = z0 + ((z1 - z0) * i) / n, zb = z0 + ((z1 - z0) * (i + 1)) / n
        S.wall('stripe', plane(Math.abs(zb - za) + 0.002, 0.016), sd, (za + zb) / 2, 0.175, 0.0035)
      }
    }
    for (const z of [-0.25, -0.5]) {
      k.add('black', new CylinderGeometry(0.018, 0.018, 0.07, 12), [sd * (S.side(z) + 0.02), 0.2, z])
      h.bar(k, 'cream', [sd * (S.side(z) + 0.02), 0.235, z], [sd * (S.side(z) - 0.005), 0.29, z], 0.003)
    }
    S.wall(sd < 0 ? 'tail' : 'mint', rbox(0.03, 0.016, 0.008, 0.005), sd, 0.5, 0.262, 0.002)
    // Bow lamps set into the flanks.
    let lz = 0.6
    while (lz < 0.74 && S.side(lz) > 0.185) lz += 0.005
    lampPod(k, sd * 0.17, 0.235, lz + 0.006, 0.03, 1)
  }

  // Bow: a chrome cleat and a fairlead on the stem, the anchor light on a short post.
  k.add('chrome', rbox(0.05, 0.012, 0.014, 0.005), [0, S.y(0, 0.6) + 0.01, 0.6])
  h.bar(k, 'chrome', [0, S.y(0, 0.66), 0.66], [0, S.y(0, 0.66) + 0.06, 0.66], 0.005)
  k.add('lamp', new SphereGeometry(0.01, 10, 8), [0, S.y(0, 0.66) + 0.065, 0.66])

  // After deck: a life ring (red with cream bands) and a coil of rope.
  const ly = S.y(0.17, -0.58) + 0.012
  k.add('tail', new TorusGeometry(0.045, 0.012, 8, 24), [0.17, ly, -0.58], [Math.PI / 2, 0, 0])
  for (let i = 0; i < 4; i++) {
    const a = (i / 4) * Math.PI * 2 + Math.PI / 4
    k.add('cream', new CylinderGeometry(0.0135, 0.0135, 0.016, 8), [0.17 + Math.cos(a) * 0.045, ly, -0.58 + Math.sin(a) * 0.045], [Math.PI / 2, 0, -a + Math.PI / 2])
  }
  for (let i = 0; i < 3; i++) k.add('cream', new TorusGeometry(0.03 - i * 0.006, 0.005, 5, 18), [-0.16, S.y(0.16, -0.6) + 0.006 + i * 0.006, -0.6], [Math.PI / 2, 0, 0])

  // Stern: a flag on a staff, tail lamps on the transom's corners, a plate, the bumper
  // strake, and the outboard motor hung on the transom.
  h.bar(k, 'chrome', [0.25, S.y(0.25, -0.66), -0.66], [0.25, 0.52, -0.66], 0.004)
  k.add('tail', poly([[0, 0], [-0.07, -0.02], [0, -0.04]]), [0.25, 0.52, -0.66], [0, Math.PI / 2, 0])
  for (const sd of SIDES) {
    k.add('black', rbox(0.06, 0.04, 0.008, 0.008), [sd * 0.27, 0.24, tz - 0.002])
    k.add('tail', rbox(0.05, 0.03, 0.006, 0.006), [sd * 0.27, 0.24, tz - 0.006])
  }
  k.add('chrome', rbox(0.1, 0.03, 0.004, 0.004), [0, 0.25, tz - 0.003])
  k.add('black', box(0.09, 0.02, 0.002), [0, 0.25, tz - 0.008])
  if (!fit.kit) k.add('black', rbox(0.6, 0.022, 0.016, 0.008), [0, 0.175, tz - 0.004])
  if (!fit.exhaust) {
    const mz = tz - 0.04
    k.add('cream', rbox(0.11, 0.1, 0.075, 0.03), [0, 0.3, mz])
    k.add('dark', rbox(0.115, 0.02, 0.08, 0.008), [0, 0.26, mz])
    k.add('black', rbox(0.04, 0.12, 0.03, 0.01), [0, 0.19, mz + 0.005])
    k.add('black', rbox(0.06, 0.016, 0.03, 0.006), [0, 0.13, mz])
    // Propeller: three blades round a hub, facing back.
    k.add('chrome', new CylinderGeometry(0.012, 0.008, 0.03, 10), [0, 0.12, mz - 0.025], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 3; i++) k.add('chrome', rbox(0.012, 0.05, 0.004, 0.004), [Math.sin((i * 2 * Math.PI) / 3) * 0.026, 0.12 + Math.cos((i * 2 * Math.PI) / 3) * 0.026, mz - 0.032], [0, 0.3, (-i * 2 * Math.PI) / 3])
    tube(k, 'black', [[0.03, 0.32, mz + 0.03], [0.08, 0.33, mz + 0.06], [0.1, S.y(0.1, -0.62) + 0.01, -0.62]], 0.004, 8, 4)
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
