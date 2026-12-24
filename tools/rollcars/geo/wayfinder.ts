import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft, type Section } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, wellX, type V3 } from './kit'

// Wayfinder: the Explorer's Book's prize (Roblox only), for the one who filled every page. A long
// expedition grand tourer, a shooting brake: a long hood with a brass compass rose set in it, an
// upright glasshouse running back to a near-square tail, a teak roof rack on brass rails carrying
// a spare wheel and a rolled map in its case, four round spot lamps along the rack's front, brass
// pinstripes along the shoulders and sills, round lamps front and back and a brass W on the tail.
// Our own drawing; the name is invented.

export const WAYFINDER = { len: 1.5, wid: 0.84, wheel: 0.155 }

export function wayfinderGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = WAYFINDER.wheel
  const wz = WAYFINDER.len * 0.33
  const fz = 0.74
  const tz = -0.72

  // Body: a long, rounded hood, slab sides, the shoulder held level to a squared-off tail.
  const body = new Loft([
    bodyRing(fz, 0.34, 0.09, 0.17, 0.2, 0.2, 0.208, true),
    bodyRing(0.7, 0.39, 0.086, 0.2, 0.232, 0.22, 0.234, true),
    bodyRing(0.6, 0.408, 0.082, 0.216, 0.246, 0.232, 0.25),
    bodyRing(0.44, 0.414, 0.08, 0.222, 0.252, 0.238, 0.256),
    bodyRing(0.26, 0.414, 0.08, 0.226, 0.256, 0.24, 0.26),
    bodyRing(0.08, 0.412, 0.08, 0.228, 0.258, 0.24, 0.262),
    bodyRing(-0.12, 0.414, 0.08, 0.23, 0.26, 0.24, 0.264),
    bodyRing(-0.32, 0.418, 0.08, 0.232, 0.262, 0.24, 0.266),
    bodyRing(-0.5, 0.418, 0.082, 0.232, 0.262, 0.238, 0.266),
    bodyRing(-0.64, 0.412, 0.086, 0.23, 0.26, 0.234, 0.266),
    bodyRing(tz, 0.4, 0.094, 0.226, 0.256, 0.226, 0.262, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A tall shooting-brake glasshouse: a raked screen, a long level roof, glass right back to the
  // tail where it drops nearly straight.
  const glass = new Loft([
    glassRing(0.17, 0.3, 0.258, 0.27, 0.272),
    glassRing(0.09, 0.31, 0.26, 0.262, 0.342),
    glassRing(-0.02, 0.316, 0.262, 0.258, 0.376),
    glassRing(-0.16, 0.318, 0.264, 0.258, 0.384),
    glassRing(-0.32, 0.318, 0.266, 0.258, 0.384),
    glassRing(-0.46, 0.314, 0.266, 0.254, 0.38),
    glassRing(-0.56, 0.306, 0.266, 0.246, 0.366),
    glassRing(-0.63, 0.29, 0.266, 0.23, 0.33),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.02, -0.56], pillar: [0.17, -0.02], belt: [0.17, -0.63], mirror: [0.12, 0.3, 0.27], roofPart: 'stripe' })
  // A solid cream roof panel over the glass from the screen's top to the tail (a two-tone
  // expedition roof the rack's feet stand on), its edges rounded down onto the glass.
  const ROOF = 0.022
  {
    const keys: Section[] = []
    const z0 = -0.01, z1 = -0.6, n = 8
    for (let i = 0; i <= n; i++) {
      const z = z0 + ((z1 - z0) * i) / n
      const g = glass.near(z).pts
      const yt = g[4][1]
      const wr = g[3][0]
      keys.push({ z, pts: [[0, yt - 0.004], [wr - 0.006, yt - 0.004, true], [wr - 0.004, yt + 0.008, true], [wr - 0.024, yt + ROOF, true], [0, yt + ROOF + 0.002]] })
    }
    k.add('cream', new Loft(keys, 4).geometry({ capFront: true, capBack: true }))
  }
  const roofY = (z: number) => glass.near(z).pts[4][1] + ROOF
  interior(k, h, -0.18, 0.08)
  // The back seats' headrests and a wooden load floor behind them, seen through the glass.
  for (const sd of SIDES) k.add('dark', rbox(0.1, 0.06, 0.03, 0.01), [sd * 0.13, 0.33, -0.36])
  k.add('wood', box(0.5, 0.01, 0.2), [0, 0.27, -0.52])

  const R = 0.182
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Nose: a chrome-ringed oval grille with brass bars, round headlamps in chrome bezels and small
  // round fog lamps under them, a chrome bumper bar.
  const gy = 0.14
  k.add('chrome', rbox(0.3, 0.08, 0.012, 0.03), [0, gy, fz + 0.001])
  k.add('black', rbox(0.27, 0.064, 0.01, 0.026), [0, gy, fz + 0.005])
  for (let i = 0; i < 7; i++) k.add('amber', box(0.004, 0.056, 0.006), [-0.105 + i * 0.035, gy, fz + 0.01])
  for (const sd of SIDES) {
    const x = sd * 0.27
    k.add('chrome', new TorusGeometry(0.038, 0.007, 8, 22), [x, 0.17, fz - 0.006])
    k.add('lamp', disc(0.034, 22), [x, 0.17, fz - 0.002])
    k.add('lamp', disc(0.016, 14), [sd * 0.2, 0.1, fz + 0.002])
    k.add('chrome', new TorusGeometry(0.018, 0.004, 6, 16), [sd * 0.2, 0.1, fz])
  }
  if (!fit.kit) {
    k.add('chrome', rbox(0.62, 0.022, 0.03, 0.01), [0, 0.075, fz + 0.004])
    k.add('black', box(0.58, 0.012, 0.06), [0, 0.06, fz - 0.03])
  }

  // The hood: the brass compass rose set in its middle (a ring, eight points, a needle) and two
  // brass pinstripes down its creases.
  if (!fit.hood) {
    const cz = 0.44
    const cy = S.y(0, cz) + 0.004
    k.add('amber', new TorusGeometry(0.06, 0.006, 8, 28), [0, cy, cz], [Math.PI / 2, 0, 0])
    k.add('dark', new CylinderGeometry(0.056, 0.056, 0.004, 28), [0, cy - 0.001, cz])
    for (let i = 0; i < 8; i++) {
      const a = (i * Math.PI) / 4
      const len = i % 2 === 0 ? 0.075 : 0.045
      const pt: [number, number][] = [[-0.01, 0], [0, len], [0.01, 0]]
      k.add('amber', poly(pt), [0, cy + 0.003, cz], [-Math.PI / 2, 0, a])
    }
    k.add('tail', poly([[-0.008, 0], [0, 0.05], [0.008, 0]]), [0, cy + 0.005, cz], [-Math.PI / 2, 0, 0])
    k.add('chrome', new SphereGeometry(0.008, 10, 8), [0, cy + 0.006, cz])
    for (const sd of SIDES) {
      const x = sd * 0.15
      for (let i = 0; i < 8; i++) {
        const z0 = 0.7 - i * 0.06, z1 = z0 - 0.06
        if (z1 < 0.18) break
        if (Math.abs(z0 - cz) < 0.09 && Math.abs(x) < 0.08) continue
        beam(k, 'amber', [x, S.y(Math.abs(x), z0) + 0.002, z0], [x, S.y(Math.abs(x), z1) + 0.002, z1], 0.005, 0.002)
      }
    }
  }

  // Flanks: a brass pinstripe along each shoulder nose to tail, a brass-edged black sill, a vent
  // with brass slats behind each front wheel.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = fz - 0.03 - i * ((fz - 0.03 - (tz + 0.03)) / 14)
      pts.push([sd * (S.side(z) + 0.003), S.wallTop(z) - 0.014, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'amber', pts[i], pts[i + 1], 0.003, 0.006)
    if (!fit.kit) {
      k.add('black', rbox(0.024, 0.032, wz * 2 - R * 2 - 0.06, 0.006), [sd * (S.side(0) - 0.002), 0.08, 0])
      k.add('amber', box(0.004, 0.004, wz * 2 - R * 2 - 0.08), [sd * (S.side(0) + 0.011), 0.097, 0])
    }
    const vz = wz - R - 0.05
    k.add('chrome', rbox(0.006, 0.06, 0.07, 0.006), [sd * (S.side(vz) + 0.002), 0.18, vz])
    for (let i = 0; i < 3; i++) k.add('amber', box(0.004, 0.006, 0.06), [sd * (S.side(vz) + 0.005), 0.162 + i * 0.018, vz])
    // Chrome door handles.
    k.add('chrome', rbox(0.008, 0.01, 0.05, 0.004), [sd * (S.side(0.02) + 0.004), 0.225, 0.02])
    k.add('chrome', rbox(0.008, 0.01, 0.05, 0.004), [sd * (S.side(-0.3) + 0.004), 0.225, -0.3])
  }

  // The roof rack: brass rails on brass feet, teak slats across, four round spot lamps on a bar
  // along its front, a spare wheel lying on it and a rolled map in its leather case.
  {
    const z0 = -0.04, z1 = -0.54
    const rx = 0.2
    for (const sd of SIDES) {
      const x = sd * rx
      for (const z of [z0, (z0 + z1) / 2, z1]) {
        const y = roofY(z)
        k.add('amber', box(0.012, 0.03, 0.012), [x, y + 0.017, z])
      }
      beam(k, 'amber', [x, roofY(z0) + 0.035, z0], [x, roofY(z1) + 0.035, z1], 0.012, 0.012)
    }
    for (let i = 0; i < 6; i++) {
      const z = z0 - 0.04 - i * 0.08
      k.add('wood', box(rx * 2 + 0.01, 0.008, 0.04), [0, roofY(z) + 0.043, z])
    }
    // The lamp bar and its four lamps, facing forward.
    const ly = roofY(z0) + 0.06
    k.add('black', box(rx * 2 + 0.02, 0.012, 0.012), [0, ly, z0 + 0.02])
    for (let i = 0; i < 4; i++) {
      const x = -0.15 + i * 0.1
      k.add('chrome', new CylinderGeometry(0.024, 0.02, 0.03, 16), [x, ly + 0.02, z0 + 0.03], [Math.PI / 2, 0, 0])
      k.add('lamp', disc(0.02, 16), [x, ly + 0.02, z0 + 0.046])
    }
    // The spare wheel, lying flat at the back of the rack.
    const sz = -0.42
    const sy = roofY(sz) + 0.07
    k.add('black', new TorusGeometry(0.06, 0.024, 10, 24), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.042, 0.042, 0.02, 20), [0, sy, sz])
    k.add('amber', new CylinderGeometry(0.012, 0.012, 0.026, 10), [0, sy, sz])
    // The map case: a leather tube with brass caps, strapped along the rack.
    const mz = -0.2
    const my = roofY(mz) + 0.068
    k.add('dark', new CylinderGeometry(0.024, 0.024, 0.3, 14), [0.1, my, mz], [0, 0, Math.PI / 2])
    for (const sd of SIDES) k.add('amber', new CylinderGeometry(0.027, 0.027, 0.02, 14), [0.1 + sd * 0.15, my, mz], [0, 0, Math.PI / 2])
    k.add('cream', new CylinderGeometry(0.02, 0.02, 0.012, 14), [0.1 + 0.166, my, mz], [0, 0, Math.PI / 2])
    for (const dx of [-0.08, 0.08]) k.add('black', box(0.012, 0.054, 0.056), [0.1 + dx, my - 0.004, mz])
  }

  // Tail: a near-upright hatch with a chrome handle, round tail lamps in chrome rings either
  // side, a brass W crest, the plate, a chrome bumper, twin pipes and a tow hitch.
  const ty = 0.2
  k.add('chrome', rbox(0.12, 0.012, 0.006, 0.004), [0, 0.25, tz - 0.003])
  for (const sd of SIDES) {
    for (const dx of [0, 0.075]) {
      const x = sd * (0.3 - dx)
      k.add('chrome', new TorusGeometry(0.03, 0.006, 8, 20), [x, ty, tz - 0.002])
      k.add('tail', disc(0.027, 20), [x, ty, tz - 0.004], [0, Math.PI, 0])
    }
  }
  k.add('amber', poly([[-0.04, 0.02], [-0.03, 0.02], [-0.018, -0.008], [0, 0.012], [0.018, -0.008], [0.03, 0.02], [0.04, 0.02], [0.024, -0.022], [0.012, -0.022], [0, -0.004], [-0.012, -0.022], [-0.024, -0.022]]), [0, ty + 0.006, tz - 0.004], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.003])
  if (!fit.kit) {
    k.add('chrome', rbox(0.62, 0.022, 0.03, 0.01), [0, 0.085, tz - 0.004])
    k.add('black', box(0.14, 0.02, 0.05), [0, 0.06, tz - 0.01])
    k.add('chrome', new SphereGeometry(0.014, 10, 8), [0, 0.06, tz - 0.045])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    const x = sd * 0.2
    k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [x, 0.07, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.012, 14), [x, 0.07, tz - 0.038], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
