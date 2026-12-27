import { CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, plane, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, beam, brakes, oval, rbox, sheet, tube, wells, type V3 } from './kit'

// The Tomorrow: Velora 1955's prize (Roblox only, Kegan's approved plan 2026-12-27, look shown to
// him before it goes in). Dottie Quill's dream car for the 1955 Velora Motor Show, eleven years in
// the making: long and low, a jet intake for a nose with a chrome cone in it, headlamps hooded in
// the front wings, two clear bubbles for the driver and a friend with a spine between them, a cream
// cove down each flank under a chrome spear, and tall fins with a rocket's tail lamp in each. Our
// own drawing; the name is invented.

export const TOMORROW = { len: 1.74, wid: 0.88, wheel: 0.155 }
const PODX = 0.325 // the lamps and the rockets, out in the wings

export function tomorrowGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = TOMORROW.wheel
  const wz = TOMORROW.len * 0.33
  const fz = 0.86
  const tz = -0.9

  // One low hull, drawn in a touch at the doors and square across the tail.
  const hull = new Loft([
    bodyRing(fz, 0.31, 0.13, 0.225, 0.262, 0.22, 0.258, true),
    bodyRing(0.81, 0.375, 0.1, 0.25, 0.288, 0.27, 0.282, true),
    bodyRing(0.7, 0.41, 0.085, 0.265, 0.31, 0.27, 0.297, true),
    bodyRing(0.5, 0.422, 0.08, 0.272, 0.322, 0.26, 0.308, true),
    bodyRing(0.28, 0.418, 0.08, 0.272, 0.318, 0.27, 0.314, true),
    bodyRing(0.05, 0.41, 0.08, 0.27, 0.314, 0.28, 0.316, true),
    bodyRing(-0.2, 0.412, 0.08, 0.274, 0.318, 0.28, 0.316, true),
    bodyRing(-0.45, 0.422, 0.08, 0.28, 0.324, 0.27, 0.312, true),
    bodyRing(-0.68, 0.42, 0.09, 0.278, 0.32, 0.26, 0.3, true),
    bodyRing(-0.82, 0.404, 0.11, 0.265, 0.305, 0.25, 0.284, true),
    bodyRing(tz, 0.375, 0.135, 0.245, 0.28, 0.22, 0.266, true),
  ], 6)
  k.add('paint', hull.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, hull, 5, 3)
  const wx = wells(k, S, wz, r)
  brakes(k, h, wx, wz, r)

  // The jet's mouth: a wide oval ring of chrome, black inside, fins of chrome across it and a
  // cone standing out of its middle.
  {
    const cy = 0.192, w = 0.24, hh = 0.062
    const ring = (m: number, z: number): V3[] => Array.from({ length: 33 }, (_, i) => {
      const a = (i / 32) * Math.PI * 2
      return [Math.cos(a) * w * m, cy + Math.sin(a) * hh * m, z]
    })
    k.add('chrome', sheet([ring(1.08, fz - 0.03), ring(1.1, fz + 0.012), ring(1.04, fz + 0.03), ring(0.95, fz + 0.022), ring(0.9, fz + 0.004)], [0, 0, 1]))
    k.add('black', disc(1, 32), [0, cy, fz + 0.004], [0, 0, 0], [w * 0.96, hh * 0.96, 1])
    for (const sd of SIDES) for (let i = 0; i < 4; i++) {
      const x = 0.09 + i * 0.036
      const y = hh * 0.88 * Math.sqrt(1 - (x / w) ** 2)
      k.add('chrome', rbox(0.007, y * 2, 0.014, 0.003), [sd * x, cy, fz + 0.01])
    }
    const cone = new LatheGeometry([[0.056, 0], [0.057, 0.014], [0.05, 0.034], [0.036, 0.06], [0.019, 0.084], [0.007, 0.098], [0.0005, 0.103]].map(([a, b]) => new Vector2(a, b)), 24)
    cone.rotateX(Math.PI / 2)
    k.add('chrome', cone, [0, cy, fz + 0.004])
    k.add('paint', new TorusGeometry(0.057, 0.006, 6, 24), [0, cy, fz + 0.014])
  }
  // A split bumper: a blade under each lamp, turned up at its end.
  if (!fit.kit) for (const sd of SIDES) {
    tube(k, 'chrome', [[sd * 0.09, 0.105, fz + 0.012], [sd * 0.2, 0.1, fz + 0.02], [sd * 0.31, 0.105, fz + 0.0], [sd * 0.385, 0.118, fz - 0.06], [sd * 0.418, 0.132, fz - 0.14]], 0.014, 24, 8)
    k.add('chrome', new SphereGeometry(0.022, 14, 10).scale(1, 1.25, 1), [sd * 0.2, 0.106, fz + 0.026])
  }

  // The front wings: a long pod over each wheel, its nose a hood over the lamp.
  for (const sd of SIDES) {
    const x = sd * PODX
    const pod = new Loft([
      oval(0.885, 0.05, 0.262, 0.05), oval(0.86, 0.062, 0.265, 0.06), oval(0.76, 0.074, 0.27, 0.07),
      oval(0.58, 0.076, 0.274, 0.076), oval(0.38, 0.066, 0.276, 0.07), oval(0.2, 0.046, 0.28, 0.052), oval(0.04, 0.02, 0.286, 0.03),
    ], 5)
    k.add('paint', pod.geometry({ capFront: true, capBack: true }), [x, 0, 0])
    k.add('black', disc(0.047, 20), [x, 0.262, 0.8862])
    k.add('chrome', new TorusGeometry(0.048, 0.0065, 7, 24), [x, 0.262, 0.888])
    k.add('lamp', new SphereGeometry(0.04, 18, 7, 0, Math.PI * 2, 0, Math.PI / 2).rotateX(Math.PI / 2).scale(1, 1, 0.45), [x, 0.262, 0.887])
    k.add('chrome', new TorusGeometry(0.02, 0.0025, 4, 18), [x, 0.262, 0.903])
    // (The hood's chrome brow, and a gunsight on top.)
    tube(k, 'chrome', Array.from({ length: 11 }, (_, i): V3 => {
      const a = Math.PI * (0.08 + 0.84 * (i / 10))
      return [x + Math.cos(a) * 0.055, 0.264 + Math.sin(a) * 0.055, 0.892]
    }), 0.006, 20, 6)
    tube(k, 'chrome', [[x, 0.348, 0.66], [x, 0.36, 0.6], [x, 0.357, 0.5], [x, 0.352, 0.42]], 0.0055, 14, 6)
    k.add('chrome', new SphereGeometry(0.009, 10, 8).scale(1, 1, 2), [x, 0.352, 0.668])
    k.add('amber', new SphereGeometry(0.013, 12, 8), [x, 0.168, fz - 0.004])
    k.add('chrome', new TorusGeometry(0.014, 0.003, 5, 16), [x, 0.168, fz + 0.002])
  }

  // The fins: rising out of the doors to a tall swept tip, a rocket under each.
  for (const sd of SIDES) {
    const x = sd * 0.372
    const N = 14
    const side = (o: number): V3[][] => Array.from({ length: N + 1 }, (_, i) => {
      const t = i / N
      const z = 0.0 - t * 0.96
      const foot = S.y(x, Math.max(z, tz + 0.02)) - 0.02
      const top = 0.322 + 0.2 * t ** 1.8
      const half = 0.011 + 0.018 * Math.sin(Math.PI * Math.min(1, t * 0.9))
      // (Leaning out a little as they rise.)
      return [0, 0.35, 0.7, 0.93, 1].map((v): V3 => {
        const y = foot + (top - foot) * v
        const lean = sd * 0.05 * t * v
        const th = half * (1 - v * 0.62) * (v === 1 ? 0 : 1)
        return [x + lean + o * th, y, z - 0.05 * t * v]
      })
    })
    const inn = side(-1), out = side(1)
    k.add('paint', sheet(inn, [-1, 0.2, 0]))
    k.add('paint', sheet(out, [1, 0.2, 0]))
    const a = inn[N], b = out[N]
    k.add('paint', sheet(a.map((p, j) => [p, b[j]]), [0, 0, -1]))
    const edge = out.map((row) => row[4])
    tube(k, 'chrome', [...edge, [edge[N][0], edge[N][1] - 0.004, edge[N][2] - 0.004] as V3], 0.0048, 40, 6)
    tube(k, 'chrome', a.map((p, j): V3 => [(p[0] + b[j][0]) / 2, p[1], p[2] - 0.003]), 0.0048, 14, 6)
    // The rocket: a chrome-banded pod with a red cone glowing out of it.
    const rx = sd * PODX, ry = 0.262
    const rocket = new Loft([
      oval(-0.42, 0.012, 0.286, 0.02), oval(-0.52, 0.044, 0.276, 0.046), oval(-0.66, 0.062, 0.268, 0.06),
      oval(-0.8, 0.066, ry, 0.064), oval(-0.92, 0.06, ry, 0.06), oval(-0.955, 0.052, ry, 0.052),
    ], 5)
    k.add('paint', rocket.geometry({ capFront: true, capBack: true }), [rx, 0, 0])
    for (const [z, q] of [[-0.93, 0.06], [-0.956, 0.052]]) k.add('chrome', new TorusGeometry(q, 0.006, 7, 26), [rx, ry, z])
    const flame = new LatheGeometry([[0.046, 0], [0.045, 0.016], [0.036, 0.042], [0.02, 0.068], [0.0005, 0.084]].map(([p, q]) => new Vector2(p, q)), 22)
    flame.rotateX(-Math.PI / 2)
    k.add('tail', flame, [rx, ry, -0.957])
    for (let i = 0; i < 6; i++) {
      const an = (i / 6) * Math.PI * 2 + 0.5
      tube(k, 'chrome', [[rx + Math.cos(an) * 0.047, ry + Math.sin(an) * 0.047, -0.96], [rx + Math.cos(an) * 0.038, ry + Math.sin(an) * 0.038, -1.0], [rx + Math.cos(an) * 0.018, ry + Math.sin(an) * 0.018, -1.03]], 0.0028, 8, 4)
    }
  }

  // The flanks: a cream cove between the wheels, a chrome spear round it that kicks up over the
  // back wheel, three gills behind the front one.
  for (const sd of SIDES) {
    const hi = (z: number) => 0.236 + 0.016 * Math.min(1, Math.max(0, (0.05 - z) / 0.4))
    const lo = (z: number) => hi(z) - 0.086 * Math.min(1, Math.max(0.03, (0.37 - z) / 0.44))
    const at = (z: number, y: number, o: number): V3 => [sd * (S.side(z) + o), y, z]
    const cove: V3[][] = []
    const zs = Array.from({ length: 15 }, (_, i) => 0.36 - i * 0.0515)
    for (const z of zs) cove.push([0, 0.5, 1].map((v) => at(z, hi(z) + (lo(z) - hi(z)) * v, 0.003)))
    k.add('cream', sheet(cove, [sd, 0, 0]))
    tube(k, 'chrome', zs.map((z) => at(z, hi(z), 0.004)), 0.006, 50, 6)
    tube(k, 'chrome', [0.765, 0.79, 0.815].map((z) => at(z, 0.232, 0.003)), 0.006, 8, 6)
    tube(k, 'chrome', [-0.77, -0.81, -0.85].map((z) => at(z, 0.238, 0.003)), 0.006, 8, 6)
    tube(k, 'chrome', [...zs.map((z) => at(z, lo(z), 0.004)), at(zs[14] - 0.012, (hi(zs[14]) + lo(zs[14])) / 2, 0.004), at(zs[14], hi(zs[14]), 0.004)], 0.0045, 50, 6)
    for (let i = 0; i < 3; i++) S.wall('chrome', rbox(0.007, 0.05, 0.006, 0.003), sd, 0.2 - i * 0.03, 0.202, 0.005, -0.3)
    // The door's shut lines and its push button.
    S.wall('dark', plane(0.004, 0.17), sd, 0.09, 0.175, 0.0042)
    S.wall('dark', plane(0.004, 0.17), sd, -0.3, 0.175, 0.0042)
    k.add('chrome', new CylinderGeometry(0.011, 0.011, 0.01, 14).rotateZ(Math.PI / 2), [sd * (S.side(-0.25) + 0.006), 0.21, -0.25])
    // The sill's bright strip.
    tube(k, 'chrome', Array.from({ length: 9 }, (_, i) => at(0.33 - i * 0.083, 0.108, 0.002)), 0.006, 20, 6)
  }

  // Two clear bubbles in chrome rims, on a cream deck, with a spine running back between them.
  const bz = -0.12
  const BX = 0.135, BR = 0.108
  // The deck's half on one side: from the middle, round its two soft corners and back.
  const half = (sd: number): [number, number][] => {
    const X = 0.262, z0 = 0.2, z1 = -0.47, c = 0.035
    const out: [number, number][] = []
    const line = (a: [number, number], b: [number, number], n: number) => { for (let i = 0; i < n; i++) out.push([a[0] + ((b[0] - a[0]) * i) / n, a[1] + ((b[1] - a[1]) * i) / n]) }
    line([0, z0], [X - c, z0], 6)
    for (let i = 0; i < 4; i++) out.push([X - c + Math.sin((i / 4) * Math.PI / 2) * c, z0 - c + Math.cos((i / 4) * Math.PI / 2) * c])
    line([X, z0 - c], [X, z1 + c], 12)
    for (let i = 0; i < 4; i++) out.push([X - c + Math.cos((i / 4) * Math.PI / 2) * c, z1 + c - Math.sin((i / 4) * Math.PI / 2) * c])
    line([X - c, z1], [0, z1], 6)
    out.push([0, z1])
    return out.map(([x, z]) => [sd * x, z])
  }
  // The rim of the bubble on side sd, at angle a (0 to the front).
  const rimAt = (sd: number, a: number, m = 1): [number, number] => {
    const c = Math.cos(a)
    return [sd * BX + Math.sin(a) * BR * m, bz + c * (c > 0 ? 0.172 : 0.236) * m]
  }
  for (const sd of SIDES) {
    // (Open under each bubble, where the seats are.)
    const edge = [...half(sd), ...Array.from({ length: 13 }, (_, i): [number, number] => [0, -0.47 + ((i + 1) / 13) * 0.67])]
    const grid = edge.map(([x, z]) => {
      const [ix, iz] = rimAt(sd, Math.atan2((x - sd * BX) / BR, (z - bz) / (z > bz ? 0.172 : 0.236)), 0.985)
      return [0, 0.33, 0.67, 1].map((t): V3 => {
        const px = ix + (x - ix) * t, pz = iz + (z - iz) * t
        return [px, S.y(px, pz) + 0.003, pz]
      })
    })
    k.add('cream', sheet(grid, [0, 1, 0]))
    const mat = Array.from({ length: 25 }, (_, i) => [0, 0.5, 0.99].map((m): V3 => {
      const [px, pz] = rimAt(sd, (i / 24) * Math.PI * 2, m)
      return [px, S.y(px, pz) + 0.002, pz]
    }))
    k.add('black', sheet(mat, [0, 1, 0]))
    tube(k, 'chrome', half(sd).map(([x, z]): V3 => [x, S.y(x, z) + 0.004, z]), 0.004, 70, 5)
  }
  for (const sd of SIDES) {
    const x = sd * 0.135
    const y = S.y(x, bz) + 0.003
    const rx = 0.108, rz = 0.2
    // (A windscreen's rake in front, a long tail behind: a teardrop, not half a ball.)
    const bubble: V3[][] = []
    for (let i = 0; i <= 12; i++) {
      const v = (i / 12) * (Math.PI / 2)
      bubble.push(Array.from({ length: 29 }, (_, j): V3 => {
        const a = (j / 28) * Math.PI * 2
        const c = Math.cos(a)
        return [x + Math.sin(a) * rx * Math.cos(v), y + Math.sin(v) * 0.148, bz + 0.03 * Math.sin(v) + c * (c > 0 ? rz * 0.86 : rz * 1.18) * Math.cos(v)]
      }))
    }
    k.add('glass', glassShell(bubble, [x, y, bz]))
    const rim = bubble[0].map((p): V3 => [p[0], p[1] + 0.004, p[2]])
    tube(k, 'chrome', rim, 0.0075, 48, 7)
    // Down the middle of each, the hoop it opens on.
    tube(k, 'chrome', Array.from({ length: 15 }, (_, i): V3 => {
      const v = (i / 14) * Math.PI
      return [x + Math.cos(v) * rx * 1.005, y + Math.sin(v) * 0.15, bz - 0.055]
    }), 0.0042, 28, 6)
  }
  // Under each bubble a seat and a little cowl; the driver's has the wheel and the dials.
  for (const sd of SIDES) {
    h.seat(k, sd * 0.135, 0.25, -0.19, 0.13, 0.13)
    k.add('dash', rbox(0.13, 0.03, 0.05, 0.012), [sd * 0.135, 0.335, 0.0])
    k.add('display', disc(0.012, 14), [sd * 0.135 - 0.022, 0.348, -0.0255], [0, Math.PI, 0])
    k.add('display', disc(0.012, 14), [sd * 0.135 + 0.022, 0.348, -0.0255], [0, Math.PI, 0])
  }
  h.steering(k, 0.135, 0.352, -0.05)
  {
    // (Cream as far as the deck runs, the body's colour on down the boot.)
    const N = 24, Z0 = 0.17, Z1 = -0.88
    const spine: V3[] = Array.from({ length: N + 1 }, (_, i) => {
      const t = i / N
      const z = Z0 + (Z1 - Z0) * t
      const up = Math.sin((Math.PI / 2) * Math.min(1, t / 0.12)) * Math.cos((Math.PI / 2) * Math.max(0, (t - 0.4) / 0.6)) ** 1.5
      return [0, S.y(0, z) + 0.004 + 0.06 * up, z]
    })
    const half = (i: number) => Math.min(0.025, 0.004 + 0.021 * Math.min(1, i / 3)) * (i > N * 0.6 ? 1 - 0.8 * (i / N - 0.6) / 0.4 : 1)
    const rows = (s: number) => spine.map((p, i): V3[] => {
      const y0 = S.y(0, p[2]) - 0.003
      return [[s * half(i), y0, p[2]], [s * half(i) * 0.92, y0 + (p[1] - y0) * 0.7, p[2]], [s * half(i) * 0.5, y0 + (p[1] - y0) * 0.95, p[2]], [0, p[1], p[2]]]
    })
    const cut = spine.findIndex((p) => p[2] <= -0.468)
    for (const s of SIDES) {
      k.add('cream', sheet(rows(s).slice(0, cut + 1), [s, 0.4, 0]))
      k.add('paint', sheet(rows(s).slice(cut), [s, 0.4, 0]))
    }
    tube(k, 'chrome', spine, 0.0045, 30, 6)
  }

  // The bonnet: a chrome spear down its middle, a scoop of three slats each side.
  if (!fit.hood) {
    tube(k, 'chrome', Array.from({ length: 9 }, (_, i): V3 => [0, S.y(0, 0.82 - i * 0.075) + 0.004, 0.82 - i * 0.075]), 0.006, 24, 6)
    k.add('chrome', new SphereGeometry(0.014, 12, 8).scale(0.8, 0.8, 2.4), [0, S.y(0, 0.8) + 0.012, 0.8])
    for (const sd of SIDES) for (let i = 0; i < 3; i++) S.top('chrome', rbox(0.075, 0.008, 0.006, 0.003), sd * 0.115, 0.5 - i * 0.04, 0.003)
  }

  // The boot lid's shut line, and a pull in chrome.
  tube(k, 'dark', ([[-0.2, -0.56], [-0.2, -0.85], [0.2, -0.85], [0.2, -0.56], [-0.2, -0.56]] as const).flatMap(([x, z], i, all) => {
    const [x2, z2] = all[(i + 1) % all.length]
    return i === all.length - 1 ? [[x, S.y(x, z), z] as V3] : [0, 0.25, 0.5, 0.75].map((t): V3 => [x + (x2 - x) * t, S.y(x + (x2 - x) * t, z + (z2 - z) * t), z + (z2 - z) * t])
  }), 0.0025, 80, 4)
  // The tail: a jet's round outlet in the middle, slats either side, the plate over a long blade.
  {
    const y = 0.195
    k.add('chrome', new TorusGeometry(0.052, 0.009, 8, 28), [0, y, tz - 0.006])
    k.add('black', disc(0.05, 26), [0, y, tz - 0.004], [0, Math.PI, 0])
    k.add('chrome', new TorusGeometry(0.03, 0.004, 6, 22), [0, y, tz - 0.006])
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2
      beam(k, 'chrome', [Math.cos(a) * 0.03, y + Math.sin(a) * 0.03, tz - 0.006], [Math.cos(a) * 0.05, y + Math.sin(a) * 0.05, tz - 0.006], 0.004)
    }
    k.add('tail', disc(0.024, 20), [0, y, tz - 0.007], [0, Math.PI, 0])
    for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('chrome', rbox(0.15, 0.008, 0.012, 0.003), [sd * 0.155, y - 0.022 + i * 0.022, tz - 0.004])
    for (const sd of SIDES) k.add('black', box(0.15, 0.062, 0.004), [sd * 0.155, y, tz - 0.002])
    if (!fit.kit) {
      tube(k, 'chrome', [[-0.412, 0.132, tz + 0.12], [-0.38, 0.122, tz + 0.02], [-0.25, 0.115, tz - 0.022], [0, 0.112, tz - 0.03], [0.25, 0.115, tz - 0.022], [0.38, 0.122, tz + 0.02], [0.412, 0.132, tz + 0.12]], 0.014, 40, 8)
      for (const sd of SIDES) k.add('chrome', new SphereGeometry(0.021, 14, 10).scale(1, 1.25, 1), [sd * 0.14, 0.116, tz - 0.034])
    }
  }
}

// A bubble of glass from its rim up, facing out all round.
function glassShell(rows: V3[][], c: V3) {
  const g = sheet(rows, [0, 1, 0])
  const p = g.getAttribute('position'), idx = g.index!
  for (let i = 0; i < idx.count; i += 3) {
    const [a, b, d] = [idx.getX(i), idx.getX(i + 1), idx.getX(i + 2)]
    const at = (n: number): V3 => [p.getX(n), p.getY(n), p.getZ(n)]
    const A = at(a), B = at(b), D = at(d)
    const u = B.map((v, j) => v - A[j]), w = D.map((v, j) => v - A[j])
    const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
    if (n[0] * (A[0] - c[0]) + n[1] * (A[1] - c[1] + 0.02) + n[2] * (A[2] - c[2]) < 0) {
      idx.setX(i + 1, d)
      idx.setX(i + 2, b)
    }
  }
  g.computeVertexNormals()
  return g
}
