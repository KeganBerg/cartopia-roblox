import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, interior, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, lampPod, tube, wellX } from './kit'

// Ironjaw: the Scrapyard Bowl's DERBY LEGEND prize, 100 derby wins (Roblox only, shared/DerbyRules
// MILESTONES, Kegan's "Build it as shown" 2026-12-25; the model waits on his OK). The bowl's
// champion: a long, heavy old full-size sedan built for the derby. A steel jaw across the nose
// (an upper and a lower plate of welded teeth, bolted on), a big-block motor bursting through the
// hood with a blower and two chrome stacks, the side windows out with black safety nets, a steel
// guard over the windscreen, a full roll cage you can see inside, the doors chained shut over
// welded seams, a gold stripe down each flank, a champion's crown on the roof board, and a steel
// plate over the tail. Our own drawing; the name is invented.

export const IRONJAW = { len: 1.56, wid: 0.84, wheel: 0.17 }

const STEEL: Part = 'dark'
const BOLT: Part = 'chrome'
const GOLD: Part = 'waffle'

export function ironjawGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = IRONJAW.wheel
  const wz = IRONJAW.len * 0.33
  const fz = 0.77
  const tz = -0.78

  // A long slab-sided body, square shoulders, a flat hood and trunk (an old full-size sedan).
  const body = new Loft([
    bodyRing(fz, 0.33, 0.15, 0.27, 0.29, 0.25, 0.3),
    bodyRing(0.74, 0.37, 0.135, 0.285, 0.31, 0.27, 0.318),
    bodyRing(0.6, 0.39, 0.13, 0.29, 0.318, 0.28, 0.324),
    bodyRing(0.4, 0.395, 0.13, 0.29, 0.32, 0.28, 0.326),
    bodyRing(0.2, 0.395, 0.13, 0.292, 0.32, 0.28, 0.326),
    bodyRing(0.0, 0.395, 0.13, 0.292, 0.32, 0.28, 0.326),
    bodyRing(-0.2, 0.395, 0.13, 0.292, 0.32, 0.28, 0.326),
    bodyRing(-0.4, 0.395, 0.13, 0.29, 0.32, 0.28, 0.326),
    bodyRing(-0.6, 0.39, 0.132, 0.29, 0.318, 0.28, 0.324),
    bodyRing(-0.74, 0.375, 0.14, 0.286, 0.312, 0.27, 0.318),
    bodyRing(tz, 0.35, 0.15, 0.28, 0.304, 0.26, 0.31),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The cab: a long, square glasshouse with thick pillars.
  const glass = new Loft([
    glassRing(0.26, 0.34, 0.326, 0.3, 0.33, true),
    glassRing(0.18, 0.342, 0.326, 0.298, 0.46, true),
    glassRing(0.1, 0.342, 0.326, 0.296, 0.5, true),
    glassRing(-0.12, 0.342, 0.326, 0.296, 0.505, true),
    glassRing(-0.24, 0.34, 0.326, 0.296, 0.49, true),
    glassRing(-0.33, 0.336, 0.326, 0.29, 0.34, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.12, -0.25], pillar: [0.26, 0.12], belt: [0.26, -0.33] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.04, 0.18)

  // The roll cage inside, seen through the open windows: a hoop at each pillar, rails along the
  // roof, an X across the back and door bars out to each side.
  {
    const cy0 = 0.17
    for (const z of [0.16, -0.22]) {
      const top = roofY(z) - 0.03
      tube(k, 'black', [[-0.27, cy0, z], [-0.26, top - 0.02, z], [-0.2, top, z], [0.2, top, z], [0.26, top - 0.02, z], [0.27, cy0, z]], 0.012, 20, 8)
    }
    for (const sd of SIDES) {
      beam(k, 'black', [sd * 0.2, roofY(0.16) - 0.03, 0.16], [sd * 0.2, roofY(-0.22) - 0.03, -0.22], 0.012)
      // Door bars: two rails along the door, a cross between.
      for (const y of [0.24, 0.3]) beam(k, 'black', [sd * 0.3, y, 0.16], [sd * 0.3, y, -0.22], 0.012)
      beam(k, 'black', [sd * 0.3, 0.24, 0.12], [sd * 0.3, 0.3, -0.18], 0.01)
    }
    beam(k, 'black', [-0.26, cy0 + 0.02, -0.22], [0.26, roofY(-0.22) - 0.05, -0.22], 0.01)
    beam(k, 'black', [0.26, cy0 + 0.02, -0.22], [-0.26, roofY(-0.22) - 0.05, -0.22], 0.01)
  }

  // Side windows out: a black safety net in each front window (a frame of webbing, a grid of
  // straps), the back windows open on the cage.
  for (const sd of SIDES) {
    const x = sd * 0.336
    const z0 = 0.2, z1 = 0.0, y0 = 0.345, y1 = 0.46
    beam(k, 'black', [x, y0, z0], [x, y0, z1], 0.008)
    beam(k, 'black', [x, y1, z0 - 0.04], [x, y1, z1], 0.008)
    beam(k, 'black', [x, y0, z0], [x, y1, z0 - 0.04], 0.008)
    beam(k, 'black', [x, y0, z1], [x, y1, z1], 0.008)
    for (let i = 1; i < 4; i++) beam(k, 'black', [x, y0, z0 - (i * (z0 - z1)) / 4], [x, y1, z0 - 0.04 + (i * (0.04 - (z0 - z1))) / 4 + 0.0], 0.004)
    for (let i = 1; i < 3; i++) {
      const y = y0 + (i * (y1 - y0)) / 3
      beam(k, 'black', [x, y, z0 - (i * 0.04) / 3], [x, y, z1], 0.004)
    }
  }

  // A steel mesh guard over the windscreen: a frame with a diamond grid.
  {
    const zb = 0.25, yb = 0.345, zt = 0.135, yt = 0.49
    for (const sd of SIDES) beam(k, 'black', [sd * 0.28, yb, zb], [sd * 0.27, yt, zt], 0.01)
    beam(k, 'black', [-0.28, yb, zb], [0.28, yb, zb], 0.01)
    beam(k, 'black', [-0.27, yt, zt], [0.27, yt, zt], 0.01)
    for (let i = 0; i < 7; i++) {
      const x = -0.24 + i * 0.08
      beam(k, STEEL, [x, yb + 0.004, zb + 0.006], [x + 0.06, yt - 0.004, zt + 0.006], 0.004)
      beam(k, STEEL, [x + 0.06, yb + 0.004, zb + 0.006], [x, yt - 0.004, zt + 0.006], 0.004)
    }
  }

  // Wheel wells with heavy steel lips.
  const R = 0.2
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), STEEL, 0.014)

  // Welded seams: rough beads down the door shuts and along the sills, and the doors chained
  // shut across each seam with a padlock.
  for (const sd of SIDES) {
    for (const z of [0.24, 0.0, -0.3]) {
      for (let i = 0; i < 7; i++) S.wall(STEEL, new SphereGeometry(0.008, 6, 5), sd, z + (i % 2) * 0.004, 0.16 + i * 0.019, 0.004)
    }
    for (let i = 0; i < 26; i++) S.wall(STEEL, new SphereGeometry(0.007, 6, 5), sd, 0.46 - i * 0.036, 0.155, 0.004)
    // The chain: links across the front door seam, alternate links turned.
    for (const z of [0.0, -0.3]) {
      for (let i = 0; i < 6; i++) {
        const lz = z + 0.05 - i * 0.02
        S.wall(BOLT, new TorusGeometry(0.011, 0.003, 4, 10), sd, lz, 0.255, 0.012, i % 2 === 0 ? Math.PI / 2 : 0)
      }
      S.wall('black', rbox(0.022, 0.026, 0.012, 0.004), sd, z - 0.07, 0.25, 0.016)
      S.wall(BOLT, new TorusGeometry(0.008, 0.0025, 4, 10, Math.PI), sd, z - 0.07, 0.268, 0.016)
    }
  }

  // A gold stripe down each flank, a thin black pinline over it.
  for (const sd of SIDES) {
    S.wall(GOLD, box(1.22, 0.03, 0.004), sd, -0.02, 0.215, 0.004)
    S.wall('black', box(1.22, 0.005, 0.004), sd, -0.02, 0.236, 0.005)
  }

  // The hood: the big-block motor burst through it, a blower with a scoop and butterflies, two
  // chrome stacks rising off the headers, a dark well round it, bolts round the cut.
  if (!fit.hood) {
    const ez = 0.5
    const y0 = S.y(0, ez)
    k.add('black', rbox(0.34, 0.02, 0.28, 0.008), [0, y0 + 0.002, ez])
    k.add(STEEL, rbox(0.22, 0.05, 0.2, 0.01), [0, y0 + 0.03, ez])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.05, 0.03, 0.18, 0.008), [sd * 0.08, y0 + 0.06, ez])
      for (let i = 0; i < 5; i++) k.add('black', box(0.052, 0.003, 0.006), [sd * 0.08, y0 + 0.076, ez - 0.07 + i * 0.035])
    }
    k.add('chrome', rbox(0.16, 0.06, 0.12, 0.01), [0, y0 + 0.1, ez - 0.01])
    for (let i = 0; i < 6; i++) k.add('black', box(0.004, 0.05, 0.11), [-0.06 + i * 0.024, y0 + 0.1, ez - 0.01])
    k.add('black', rbox(0.14, 0.05, 0.1, 0.01), [0, y0 + 0.155, ez - 0.01])
    k.add('chrome', box(0.12, 0.004, 0.08), [0, y0 + 0.182, ez - 0.01])
    for (const dx of [-0.035, 0.035]) k.add('black', new CylinderGeometry(0.018, 0.018, 0.005, 12), [dx, y0 + 0.185, ez - 0.01])
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * Math.PI * 2
      k.add(BOLT, new SphereGeometry(0.005, 6, 5), [Math.cos(a) * 0.16, y0 + 0.012, ez + Math.sin(a) * 0.13])
    }
    for (const sd of SIDES) {
      const px = sd * 0.2
      tube(k, 'chrome', [[sd * 0.12, y0 + 0.03, ez + 0.06], [px, y0 + 0.04, ez + 0.06], [px, y0 + 0.12, ez + 0.05], [px, y0 + 0.24, ez + 0.03]], 0.016, 16, 10)
      k.add('black', new CylinderGeometry(0.017, 0.017, 0.006, 12), [px, y0 + 0.243, ez + 0.03])
    }
  }

  // Nose: a black grille of fine bars between twin round lamps each side, amber markers below.
  const gy = 0.215
  k.add('black', rbox(0.66, 0.1, 0.014, 0.008), [0, gy, fz + 0.002])
  for (let i = 0; i < 9; i++) k.add('chrome', box(0.004, 0.08, 0.01), [-0.16 + i * 0.04, gy, fz + 0.01])
  for (const sd of SIDES) {
    for (const lx of [sd * 0.22, sd * 0.29]) {
      k.add('chrome', new CylinderGeometry(0.032, 0.032, 0.012, 16), [lx, gy + 0.005, fz + 0.008], [Math.PI / 2, 0, 0])
      lampPod(k, lx, gy + 0.005, fz + 0.014, 0.026, 1)
    }
    k.add('amber', disc(0.012, 10), [sd * 0.26, 0.15, fz + 0.002])
  }

  // The jaw: a steel plate across the nose, raked forward, with a row of welded teeth along its
  // top and another along the bottom (an upper and a lower jaw), heavy bolts, a hinge knuckle at
  // each end and two struts back under the body.
  if (!fit.kit) {
    const jz = fz + 0.07
    for (const [jy, dir] of [[0.19, 1], [0.105, -1]] as const) {
      k.add('black', rbox(0.7, 0.05, 0.026, 0.006), [0, jy, jz], [dir * 0.2, 0, 0])
      // Teeth: wedge plates, sharp edge out, along the plate's edge.
      for (let i = 0; i < 9; i++) {
        const x = -0.3 + i * 0.075
        const t = new CylinderGeometry(0.0, 0.022, 0.05, 4)
        k.add('chrome', t, [x, jy + dir * 0.045, jz + 0.006], [0, Math.PI / 4, dir > 0 ? 0 : Math.PI])
        k.add(BOLT, new SphereGeometry(0.006, 6, 5), [x, jy, jz + 0.016])
      }
      k.add('chrome', box(0.68, 0.004, 0.004), [0, jy - dir * 0.02, jz + 0.014], [dir * 0.2, 0, 0])
    }
    for (const sd of SIDES) {
      k.add('black', new CylinderGeometry(0.026, 0.026, 0.14, 14), [sd * 0.37, 0.15, jz - 0.01])
      k.add(BOLT, new CylinderGeometry(0.012, 0.012, 0.15, 10), [sd * 0.37, 0.15, jz - 0.01])
      beam(k, 'black', [sd * 0.18, 0.13, jz - 0.02], [sd * 0.2, 0.15, fz - 0.08], 0.024)
    }
    // Sill bars: steel tubes down each side, bolted to the body.
    for (const sd of SIDES) {
      const x = sd * (S.side(0) + 0.024)
      tube(k, STEEL, [[x, 0.14, 0.42], [x, 0.13, 0.3], [x, 0.13, -0.3], [x, 0.14, -0.42]], 0.016, 16, 10)
      for (const z of [0.3, 0.0, -0.3]) beam(k, 'black', [x - sd * 0.026, 0.135, z], [x, 0.135, z], 0.014)
    }
  }

  // Roof: the number board on two posts with a gold crown on top (the champion's), and a roof
  // light behind it.
  {
    const bz = -0.06
    const by = roofY(bz)
    for (const sd of SIDES) beam(k, 'black', [sd * 0.08, by, bz], [sd * 0.08, by + 0.06, bz], 0.01)
    k.add('cream', rbox(0.012, 0.12, 0.26, 0.006), [0, by + 0.12, bz])
    k.add('black', box(0.016, 0.124, 0.006), [0, by + 0.12, bz + 0.13])
    k.add('black', box(0.016, 0.124, 0.006), [0, by + 0.12, bz - 0.13])
    k.add('black', box(0.016, 0.006, 0.264), [0, by + 0.182, bz])
    const cy = by + 0.19
    k.add(GOLD, new CylinderGeometry(0.06, 0.055, 0.03, 18), [0, cy + 0.015, bz])
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2
      k.add(GOLD, new CylinderGeometry(0.0, 0.016, 0.05, 4), [Math.cos(a) * 0.05, cy + 0.055, bz + Math.sin(a) * 0.05])
      k.add('tail', new SphereGeometry(0.008, 8, 6), [Math.cos(a) * 0.05, cy + 0.083, bz + Math.sin(a) * 0.05])
    }
    k.add(GOLD, new TorusGeometry(0.058, 0.006, 6, 20), [0, cy + 0.003, bz], [Math.PI / 2, 0, 0])
    k.add('amber', new SphereGeometry(0.018, 10, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, roofY(-0.2) + 0.004, -0.2])
    k.add('black', new CylinderGeometry(0.02, 0.022, 0.008, 12), [0, roofY(-0.2), -0.2])
  }

  // The trunk: a flat steel plate bolted over the deck, a fuel cell's filler cap through it.
  {
    const ez = -0.57
    const y0 = S.y(0, ez)
    k.add(STEEL, rbox(0.56, 0.012, 0.3, 0.006), [0, y0 + 0.004, ez])
    for (let i = 0; i < 8; i++) for (const sd of SIDES) k.add(BOLT, new SphereGeometry(0.005, 6, 5), [sd * 0.265, y0 + 0.012, ez - 0.13 + i * 0.037])
    k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.016, 16), [0.12, y0 + 0.016, ez - 0.05])
    k.add('black', new CylinderGeometry(0.02, 0.02, 0.018, 12), [0.12, y0 + 0.018, ez - 0.05])
  }

  // Tail: a steel plate over the back panel with rivets, twin red lamps each side through cut
  // holes, a heavy steel bumper, two tow rings.
  k.add(STEEL, rbox(0.62, 0.1, 0.012, 0.006), [0, 0.22, tz - 0.004])
  for (let i = 0; i < 10; i++) for (const y of [0.26, 0.18]) k.add(BOLT, new SphereGeometry(0.005, 6, 5), [-0.27 + i * 0.06, y, tz - 0.012])
  for (const sd of SIDES) {
    for (const tx of [sd * 0.22, sd * 0.29]) {
      k.add('black', new CylinderGeometry(0.026, 0.026, 0.01, 14), [tx, 0.225, tz - 0.01], [Math.PI / 2, 0, 0])
      k.add('tail', disc(0.02, 14), [tx, 0.225, tz - 0.0165], [0, Math.PI, 0])
    }
  }
  if (!fit.kit) {
    k.add(STEEL, rbox(0.74, 0.06, 0.05, 0.01), [0, 0.13, tz - 0.03])
    for (const x of [-0.3, -0.15, 0, 0.15, 0.3]) k.add(BOLT, new SphereGeometry(0.006, 6, 5), [x, 0.13, tz - 0.056])
    for (const sd of SIDES) k.add('tail', new TorusGeometry(0.018, 0.006, 6, 12, 4.4), [sd * 0.2, 0.095, tz - 0.06], [0, 0, Math.PI])
    // A short stack out of each rear quarter (the exhaust run out the side, derby style).
    for (const sd of SIDES) {
      const x = sd * (S.side(-0.66) + 0.01)
      tube(k, 'chrome', [[x - sd * 0.02, 0.13, -0.66], [x + sd * 0.01, 0.14, -0.66], [x + sd * 0.012, 0.2, -0.664]], 0.012, 12, 8)
    }
  }

  // Mirrors: small steel blocks on short stalks.
  for (const sd of SIDES) {
    h.bar(k, 'black', [sd * 0.34, 0.35, 0.22], [sd * 0.42, 0.38, 0.21], 0.01)
    k.add(STEEL, rbox(0.05, 0.04, 0.016, 0.006), [sd * 0.425, 0.39, 0.21])
    k.add('chrome', box(0.042, 0.032, 0.002), [sd * 0.425, 0.39, 0.2015])
  }
  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.13)
}
