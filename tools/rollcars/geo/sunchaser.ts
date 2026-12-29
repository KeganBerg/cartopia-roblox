import { CircleGeometry, CylinderGeometry, Shape, ShapeGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, decal, flankX, lampPod, quarter, sheet, tube, wellX, type V3 } from './kit'

// The Sunchaser: the Coast to Coast race's first Gold (Roblox only, shared/CoastRace; Kegan's
// approved plan 2026-12-29). A long-legged grand tourer made to cross a whole map before breakfast: a
// low nose with a brass sun coming up in its mouth, its rays running back over a long bonnet, twin
// lamps under each brow, a cabin well back whose roof falls in one line to a ducktail, brass gills and
// a brass blade along the sill, and a second sun, lit, going down between the tail lamps. Our own
// drawing; the name is invented.

export const SUNCHASER = { len: 1.62, wid: 0.88, wheel: 0.16 }

const BRASS = 'brass' as const

// The body's half ring at z: half width W, sill yb, shoulder ysh, the wing's crest yd and the middle yc.
const ring = (z: number, W: number, yb: number, ysh: number, yd: number, yc: number): Section => {
  const pts: Pt[] = [
    [0, yb], [W - 0.034, yb], [W - 0.008, yb + 0.012], [W, yb + (ysh - yb) * 0.42], [W - 0.004, ysh], [W - 0.02, ysh + (yd - ysh) * 0.62],
    [W - 0.056, yd], [W - 0.11, yd - (yd - yc) * 0.12], [W * 0.5, yc + (yd - yc) * 0.22], [0, yc],
  ]
  return { z, pts }
}

// One ray of a sun at (x, y) on a face looking forward (dir 1) or back: from r0 out to r1 at angle a,
// w wide at its foot and `tip` of that at its end.
const ray = (a: number, r0: number, r1: number, w: number, tip: number) => {
  const c = Math.cos(a), s = Math.sin(a)
  const at = (r: number, o: number): [number, number] => [c * r - s * o, s * r + c * o]
  return poly([at(r0, -w / 2), at(r1, (-w * tip) / 2), at(r1, (w * tip) / 2), at(r0, w / 2)])
}

export function sunchaserGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SUNCHASER.wheel
  const wz = SUNCHASER.len * 0.33
  const fz = 0.845
  const tz = -0.81

  const body = new Loft([
    ring(fz, 0.262, 0.118, 0.182, 0.208, 0.214),
    ring(0.828, 0.322, 0.102, 0.2, 0.228, 0.232),
    ring(0.78, 0.372, 0.09, 0.226, 0.258, 0.25),
    ring(0.68, 0.41, 0.08, 0.268, 0.304, 0.276),
    ring(wz, 0.428, 0.075, 0.302, 0.342, 0.304),
    ring(0.38, 0.418, 0.072, 0.294, 0.334, 0.32),
    ring(0.22, 0.4, 0.07, 0.278, 0.316, 0.33),
    ring(0.04, 0.394, 0.07, 0.274, 0.312, 0.334),
    ring(-0.16, 0.402, 0.071, 0.284, 0.324, 0.336),
    ring(-0.34, 0.424, 0.074, 0.31, 0.352, 0.342),
    ring(-wz, 0.436, 0.08, 0.326, 0.37, 0.346),
    ring(-0.66, 0.426, 0.092, 0.322, 0.362, 0.34),
    ring(-0.76, 0.398, 0.112, 0.31, 0.344, 0.332),
    ring(tz, 0.372, 0.132, 0.296, 0.328, 0.324),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 4)
  const on = (x: number, z: number, out = 0.003): V3 => [x, S.y(Math.abs(x), z) + out, z]

  // The cabin: a raked screen, a level roof, and one line down to the tail.
  const glass = new Loft([
    glassRing(0.235, 0.284, 0.322, 0.25, 0.336, true),
    glassRing(0.14, 0.31, 0.322, 0.256, 0.414, true),
    glassRing(0.04, 0.324, 0.32, 0.256, 0.474, true),
    glassRing(-0.06, 0.328, 0.318, 0.254, 0.496, true),
    glassRing(-0.18, 0.326, 0.314, 0.248, 0.496, true),
    glassRing(-0.32, 0.316, 0.308, 0.234, 0.474, true),
    glassRing(-0.46, 0.294, 0.312, 0.214, 0.434, true),
    glassRing(-0.58, 0.264, 0.318, 0.19, 0.39, true),
    glassRing(-0.7, 0.224, 0.314, 0.164, 0.342, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.05, -0.27], pillar: [0.235, 0.05], belt: [0.225, -0.3], mirror: [0.15, 0.32, 0.34] })
  interior(k, h, -0.1, 0.13)
  // Solid back pillars from the door to the tail, and the frame the rear glass lies in.
  quarter(k, glass, -0.285, -0.69)
  const roof = (z: number) => glass.near(z).pts
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let i = 0; i <= 10; i++) { const z = -0.26 - i * 0.0425, p = roof(z)[2]; rail.push([sd * (p[0] - 0.004), p[1] + 0.012 - (i === 10 ? 0.007 : 0), z]) }
    tube(k, 'paint', rail, 0.013, 24, 7)
    // A brass drip rail over the side glass, running out along the pillar.
    const drip: V3[] = []
    for (let i = 0; i <= 14; i++) { const z = 0.045 - i * 0.044, p = roof(z)[2]; drip.push([sd * (p[0] + 0.007), p[1] + 0.002, z]) }
    tube(k, BRASS, drip, 0.0036, 28, 6)
  }
  // The frame's foot runs right down into the deck.
  k.add('paint', sheet([-0.622, -0.65, -0.68, -0.699, -0.728].map((z): V3[] => { const x = roof(Math.max(z, -0.7))[2][0]; return [-1, -0.5, 0, 0.5, 1].map((u): V3 => [u * x, z < -0.7 ? S.y(Math.abs(u * x), z) - 0.005 : roof(z)[4][1] + 0.009, z]) }), [0, 1, -0.4]))
  // Louvres down the rear glass.
  for (let i = 0; i < 7; i++) {
    const z = -0.325 - i * 0.044
    const slope = Math.atan2(roof(z + 0.02)[4][1] - roof(z - 0.02)[4][1], 0.04)
    k.add('black', rbox((roof(z)[3][0] - 0.004) * 2, 0.0075, 0.038, 0.003), [0, roof(z)[4][1] + 0.009, z], [-slope - 0.13, 0, 0])
  }

  const R = 0.186
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), 'black')

  // The mouth: a wide dark oval with a brass rim, and the sun coming up in it.
  const mouthY = 0.162, mz = fz + 0.002
  const oval = new Shape()
  oval.absellipse(0, 0, 0.198, 0.04, 0, Math.PI * 2, false)
  k.add('black', new ShapeGeometry(oval, 40), [0, mouthY, mz])
  k.add(BRASS, new TorusGeometry(0.2, 0.0065, 7, 52), [0, mouthY, mz], [0, 0, 0], [1, 0.205, 1])
  for (let i = 1; i < 12; i++) {
    const a = (i / 12) * Math.PI
    if (Math.abs(a - Math.PI / 2) > 1.42) continue
    // Each ray stops on the oval's edge.
    const c = Math.cos(a), s = Math.sin(a), y0 = -0.026
    let len = 0.03
    while (len < 0.2 && ((c * len) / 0.192) ** 2 + ((y0 + s * len) / 0.036) ** 2 < 1) len += 0.002
    k.add(BRASS, ray(a, 0.028, len, 0.0052, 1.5), [0, mouthY + y0, mz + 0.003])
  }
  const half = new Shape()
  half.absarc(0, 0, 0.027, 0, Math.PI, false)
  k.add('amber', new ShapeGeometry(half, 24), [0, mouthY - 0.026, mz + 0.005])
  k.add(BRASS, new TorusGeometry(0.027, 0.003, 6, 24, Math.PI), [0, mouthY - 0.026, mz + 0.005])

  // Two lamps each side under a swept brow, in a dark socket let into the wing.
  if (!fit.hood) for (const sd of SIDES) {
    const patch: [number, number][] = [[sd * 0.196, 0.806], [sd * 0.312, 0.782], [sd * 0.342, 0.674], [sd * 0.242, 0.716]]
    k.add('black', decal(S, patch, 0.004, 8))
    for (const [x, z, q] of [[0.243, 0.772, 0.031], [0.297, 0.742, 0.036]]) {
      const y = S.y(x, z) + 0.004
      k.add('chrome', new SphereGeometry(q, 20, 10, 0, Math.PI * 2, 0, Math.PI / 2), [sd * x, y - 0.004, z], [0.75, 0, 0], [1, 0.42, 1.12])
      k.add('lamp', new SphereGeometry(q * 0.8, 20, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * x, y + 0.0005, z + 0.003], [0.75, 0, 0], [1, 0.42, 1.12])
    }
    tube(k, BRASS, [on(sd * 0.188, 0.812, 0.004), on(sd * 0.236, 0.717, 0.004), on(sd * 0.29, 0.692, 0.005), on(sd * 0.352, 0.655, 0.004)], 0.004, 22, 6)
  }

  // The rays: five, from the badge back over the bonnet to the screen, wider as they go.
  if (!fit.hood) {
    for (let i = -2; i <= 2; i++) {
      const a = i * 0.155, z0 = 0.77, z1 = 0.29 + Math.abs(i) * 0.012
      const x = (z: number) => Math.tan(a) * (0.86 - z)
      const w = (z: number) => 0.004 + (0.86 - z) * 0.026
      k.add('dark', decal(S, [[x(z0) - w(z0), z0], [x(z0) + w(z0), z0], [x(z1) + w(z1), z1], [x(z1) - w(z1), z1]], 0.0022, 9))
    }
    k.add(BRASS, new CylinderGeometry(0.0155, 0.0155, 0.006, 24), on(0, 0.79, 0.001), [0.32, 0, 0])
    k.add('amber', new CircleGeometry(0.0105, 20).rotateX(-Math.PI / 2), on(0, 0.79, 0.0048), [0.32, 0, 0])
  }

  // Chin: a black lip and a pair of long-range lamps on it.
  if (!fit.kit) k.add('black', sheet([[-0.36, 0.735], [-0.32, 0.8], [-0.2, 0.858], [0, 0.878], [0.2, 0.858], [0.32, 0.8], [0.36, 0.735]].map(([x, z]): V3[] => [[x * 0.9, 0.098, z - 0.06], [x, 0.096, z], [x, 0.084, z + 0.004], [x * 0.9, 0.08, z - 0.06]]), [0, 0.4, 1]))
  for (const sd of SIDES) lampPod(k, sd * 0.255, 0.126, 0.846, 0.023, 1, 'amber')

  for (const sd of SIDES) {
    // Three brass gills behind the front wheel, each in a dark slot.
    for (let i = 0; i < 3; i++) {
      const z = 0.292 - i * 0.034
      S.wall('black', rbox(0.02, 0.082 - i * 0.008, 0.006, 0.003), sd, z, 0.222, 0.004, 0.3)
      S.wall(BRASS, rbox(0.006, 0.086 - i * 0.008, 0.012, 0.0025), sd, z + 0.01, 0.222, 0.007, 0.3)
    }
    // The sill: a black skirt and a brass blade along it, coming to a point both ends.
    if (!fit.kit) S.wall('black', rbox(0.66, 0.034, 0.02, 0.008), sd, 0, 0.09, 0)
    const blade: V3[][] = []
    for (let i = 0; i <= 20; i++) {
      const t = i / 20, z = 0.335 - t * 0.67, hh = 0.002 + 0.0115 * Math.sin(Math.PI * t) ** 0.6, y = 0.154 + 0.008 * t, x = flankX(body, z, y)
      blade.push([[sd * (x - 0.002), y - hh, z], [sd * (x + 0.007), y, z], [sd * (x - 0.002), y + hh, z]])
    }
    k.add(BRASS, sheet(blade, [sd, 0, 0]))
    // The door, its brass pull, and the roundel with the sun on it.
    const skin = (y: number, z: number): V3 => [sd * (flankX(body, z, y) + 0.0006), y, z]
    const cut: V3[] = []
    for (let i = 0; i <= 8; i++) cut.push(skin(0.284 - i * 0.0188, 0.185))
    for (let i = 1; i < 10; i++) cut.push(skin(0.126, 0.185 - i * 0.041))
    for (let i = 8; i >= 0; i--) cut.push(skin(0.292 - i * 0.0198, -0.225))
    tube(k, 'black', cut, 0.0021, 72, 5)
    S.wall(BRASS, rbox(0.05, 0.009, 0.011, 0.004), sd, -0.17, 0.268, 0.003)
    const at = -0.02, up = 0.222
    const wall = (part: Part, g: Parameters<Surface['wall']>[1], out: number) => S.wall(part, g, sd, at, up, out)
    wall(BRASS, new CylinderGeometry(0.058, 0.058, 0.01, 36).rotateX(Math.PI / 2), 0.004)
    wall('salt', disc(0.0525, 36), 0.0096)
    const sun = new Shape()
    sun.absarc(0, -0.018, 0.021, 0, Math.PI, false)
    wall('orange', new ShapeGeometry(sun, 24), 0.0112)
    wall('orange', plane(0.088, 0.005).translate(0, -0.0245, 0), 0.0112)
    for (let i = 0; i < 6; i++) wall('orange', ray(((i + 0.5) / 6) * Math.PI, 0.027, 0.046, 0.005, 1.7).translate(0, -0.018, 0), 0.0112)
  }

  // The tail: a dark panel across it with the sun going down in the middle, lit, its rays the lamps.
  const tail = new Shape()
  const [pw, ph, q] = [0.318, 0.05, 0.048]
  tail.moveTo(-pw + q, -ph); tail.lineTo(pw - q, -ph); tail.quadraticCurveTo(pw, -ph, pw, 0); tail.quadraticCurveTo(pw, ph, pw - q, ph); tail.lineTo(-pw + q, ph); tail.quadraticCurveTo(-pw, ph, -pw, 0); tail.quadraticCurveTo(-pw, -ph, -pw + q, -ph)
  const ty = 0.246, bz = tz - 0.002
  k.add('black', new ShapeGeometry(tail, 10), [0, ty, bz], [0, Math.PI, 0])
  const rim: V3[] = tail.getPoints(10).map((p) => [p.x, ty + p.y, bz - 0.001])
  tube(k, BRASS, [...rim, rim[0]], 0.0045, 90, 6)
  const sy = ty - 0.034
  const sun = new Shape()
  sun.absarc(0, 0, 0.044, 0, Math.PI, false)
  k.add('amber', new ShapeGeometry(sun, 28), [0, sy, bz - 0.005], [0, Math.PI, 0])
  k.add(BRASS, new TorusGeometry(0.0455, 0.003, 6, 28, Math.PI), [0, sy, bz - 0.004])
  for (let i = 0; i < 13; i++) {
    const a = 0.035 + (i / 12) * (Math.PI - 0.07), c = Math.cos(a), s = Math.sin(a)
    let len = 0.06
    while (len < 0.3 && Math.abs(c * len) < pw - 0.03 && s * len - 0.034 < ph - 0.011) len += 0.002
    if (len > 0.066) k.add('tail', ray(a, 0.056, len, 0.0085, 1 + len * 5), [0, sy, bz - 0.005], [0, Math.PI, 0])
  }

  // A ducktail the whole width of the deck.
  if (!fit.spoiler) {
    const top: V3[][] = [], back: V3[][] = []
    for (let i = 0; i <= 24; i++) {
      const u = -1 + i / 12, x = u * 0.345, e = (1 - Math.abs(u) ** 5) * 0.034
      const y0 = S.y(Math.abs(x), -0.72), y1 = S.y(Math.abs(x), -0.8) + 0.001
      const z = -0.822 - 0.008 * (1 - u * u)
      top.push([[x, y0 + 0.0015, -0.715], [x, (y0 + y1) / 2 + e * 0.4, -0.765], [x, y1 + e, z]])
      back.push([[x, y1 + e, z], [x, y1 + e - 0.007, z - 0.0005], [x, y1 - 0.016, -0.808]])
    }
    k.add('paint', sheet(top, [0, 1, 0]))
    k.add('paint', sheet(back, [0, 0, -1]))
  }

  // Under it: the plate, a black valance with fins, and four brass-tipped pipes.
  k.add('black', rbox(0.128, 0.04, 0.008, 0.004), [0, 0.163, tz - 0.005])
  k.add('salt', box(0.117, 0.03, 0.003), [0, 0.163, tz - 0.0105])
  for (let i = 0; i < 6; i++) k.add('orange', box(0.009, 0.017, 0.002), [-0.04 + i * 0.016, 0.163, tz - 0.0125])
  if (!fit.kit) {
    k.add('black', rbox(0.62, 0.05, 0.05, 0.012), [0, 0.112, tz + 0.012])
    for (const x of [-0.21, -0.07, 0.07, 0.21]) k.add('black', box(0.006, 0.026, 0.05), [x, 0.086, tz + 0.012])
  }
  if (!fit.exhaust) for (const x of [-0.165, -0.115, 0.115, 0.165]) {
    k.add(BRASS, new CylinderGeometry(0.02, 0.018, 0.06, 18).rotateX(Math.PI / 2), [x, 0.106, tz - 0.026])
    k.add('black', disc(0.0155, 16), [x, 0.106, tz - 0.0565], [0, Math.PI, 0])
  }
  // Stripes (only when painted on).
  for (const sd of SIDES) k.add('stripe', decal(S, [[sd * 0.03, 0.76], [sd * 0.08, 0.76], [sd * 0.08, 0.28], [sd * 0.03, 0.28]], 0.0045, 10))
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
