import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, flatWell, glassRing, greenhouse, interior, poly, slab, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Highrise: the Skyframe's prize (Roblox only), a supercar built like the tower crane it was
// found under. Crane-yellow over a black chassis, a wedge nose striped in black-and-yellow hazard
// chevrons with a towing eye in its mouth, rows of rivet heads along the sills and the haunches,
// a roof rail with an amber beacon bar, louvres like a jib's lattice in the engine cover, and a
// wing made as a little lattice jib on two steel mast struts, a red tip lamp at each end. At the
// tail: a hook-block badge, chevrons again, four square pipes in a steel diffuser. Our own
// drawing; the name is invented.

export const HIGHRISE = { len: 1.48, wid: 0.86, wheel: 0.15 }

export function highriseGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = HIGHRISE.wheel
  const wz = HIGHRISE.len * 0.33
  const fz = 0.73
  const tz = -0.73

  // Body: a crisp wedge, flat-sided like plate steel, broad square haunches.
  const body = new Loft([
    bodyRing(fz, 0.27, 0.084, 0.118, 0.13, 0.1, 0.134, true),
    bodyRing(0.68, 0.35, 0.078, 0.158, 0.176, 0.13, 0.152, true),
    bodyRing(0.58, 0.408, 0.074, 0.206, 0.236, 0.16, 0.168, true),
    bodyRing(0.48, 0.428, 0.072, 0.236, 0.27, 0.18, 0.184, true),
    bodyRing(0.36, 0.43, 0.072, 0.244, 0.276, 0.19, 0.196, true),
    bodyRing(0.22, 0.414, 0.072, 0.236, 0.264, 0.2, 0.216, true),
    bodyRing(0.06, 0.402, 0.072, 0.23, 0.256, 0.222, 0.236, true),
    bodyRing(-0.1, 0.41, 0.072, 0.24, 0.268, 0.236, 0.248, true),
    bodyRing(-0.26, 0.432, 0.072, 0.264, 0.294, 0.246, 0.258, true),
    bodyRing(-0.42, 0.442, 0.074, 0.274, 0.304, 0.246, 0.262, true),
    bodyRing(-0.56, 0.438, 0.078, 0.272, 0.302, 0.24, 0.26, true),
    bodyRing(-0.66, 0.42, 0.09, 0.262, 0.288, 0.232, 0.256, true),
    bodyRing(tz, 0.396, 0.1, 0.252, 0.276, 0.216, 0.25, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The canopy: a cab-forward glasshouse, black roof.
  const glass = new Loft([
    glassRing(0.26, 0.28, 0.226, 0.24, 0.244, true),
    glassRing(0.16, 0.292, 0.238, 0.222, 0.326, true),
    glassRing(0.04, 0.294, 0.246, 0.204, 0.372, true),
    glassRing(-0.08, 0.292, 0.252, 0.194, 0.384, true),
    glassRing(-0.2, 0.284, 0.258, 0.184, 0.37, true),
    glassRing(-0.3, 0.27, 0.262, 0.166, 0.338, true),
    glassRing(-0.38, 0.234, 0.266, 0.126, 0.304, true),
    glassRing(-0.44, 0.174, 0.268, 0.084, 0.284, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.04, -0.3], pillar: [0.26, 0.04], belt: [0.26, -0.43], mirror: [0.2, 0.28, 0.25], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.13)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Hazard chevrons: black bars laid diagonally across a band (on the hood's nose and the tail).
  const chevrons = (z0: number, z1: number, onTail: boolean) => {
    const n = 9
    for (let i = 0; i < n; i++) {
      const x = -0.24 + (i + 0.5) * (0.48 / n)
      if (onTail) {
        k.add('black', box(0.022, 0.05, 0.004), [x, 0.2, tz - 0.004], [0, 0, 0.6])
      } else {
        const z = (z0 + z1) / 2
        k.add('black', box(0.026, 0.004, Math.abs(z1 - z0)), [x, S.y(Math.abs(x), z) + 0.002, z], [0, 0.6, 0])
      }
    }
  }
  chevrons(0.64, 0.7, false)

  // Rivet heads: rows along each sill and round the rear haunches, and a stiffener rib down
  // each flank (a plate seam).
  for (const sd of SIDES) {
    for (let i = 0; i < 12; i++) {
      const z = 0.46 - i * 0.08
      if (Math.abs(Math.abs(z) - wz) < R + 0.01) continue
      k.add('chrome', new SphereGeometry(0.0055, 8, 6), [sd * (S.side(z) + 0.002), 0.11, z])
    }
    for (let i = 0; i < 6; i++) {
      const z = -0.26 - i * 0.07
      const y = 0.215
      k.add('chrome', new SphereGeometry(0.005, 8, 6), [sd * (S.side(z) + 0.002), y, z])
    }
    const rib: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const z = 0.4 - i * 0.1
      rib.push([sd * (S.side(z) + 0.003), 0.17, z])
    }
    for (let i = 0; i + 1 < rib.length; i++) beam(k, 'black', rib[i], rib[i + 1], 0.006, 0.006)
    // Intakes behind the doors: three square slots, amber-lit inside.
    for (let g = 0; g < 3; g++) {
      S.wall('black', rbox(0.014, 0.07, 0.03, 0.004), sd, -0.2 - g * 0.045, 0.2, 0.004, 0)
      S.wall('amber', box(0.004, 0.05, 0.022), sd, -0.2 - g * 0.045, 0.2, 0.0075, 0)
    }
    if (!fit.kit) k.add('black', rbox(0.03, 0.026, 0.58, 0.008), [sd * (S.side(0) + 0.002), 0.088, 0])
  }

  // The roof rail and the beacon bar: two steel rails along the roof, an amber bar across the
  // front of them with two strobes.
  for (const sd of SIDES) {
    const pts: V3[] = []
    for (let i = 0; i <= 5; i++) {
      const z = 0.02 - i * 0.06
      pts.push([sd * 0.1, roofY(z) + 0.012, z])
    }
    tube(k, 'chrome', pts, 0.006, 12, 6)
    for (const z of [0.02, -0.28]) k.add('chrome', box(0.008, 0.012, 0.008), [sd * 0.1, roofY(z) + 0.004, z])
  }
  k.add('black', rbox(0.26, 0.02, 0.04, 0.008), [0, roofY(-0.01) + 0.026, -0.01])
  k.add('amber', rbox(0.22, 0.016, 0.03, 0.006), [0, roofY(-0.01) + 0.04, -0.01])
  for (const sd of SIDES) k.add('tail', new SphereGeometry(0.012, 10, 8), [sd * 0.12, roofY(-0.01) + 0.04, -0.01])

  // The engine cover: louvres like a jib's lattice (diagonal bars over a black grille).
  if (!fit.hood) for (const sd of SIDES) vent(S, sd * 0.19, 0.46, 0.08, 0.1, 4, sd * 0.06)
  const deckZ = -0.52
  k.add('black', box(0.3, 0.004, 0.2), [0, S.y(0, deckZ) + 0.002, deckZ])
  for (let i = 0; i < 6; i++) {
    const z0 = deckZ + 0.1 - i * (0.2 / 6)
    const z1 = z0 - 0.2 / 6
    const y0 = S.y(0, z0) + 0.006, y1 = S.y(0, z1) + 0.006
    beam(k, 'paint', [i % 2 ? -0.14 : 0.14, y0, z0], [i % 2 ? 0.14 : -0.14, y1, z1], 0.006, 0.006)
  }
  for (const sd of SIDES) beam(k, 'chrome', [sd * 0.15, S.y(0.15, deckZ + 0.1) + 0.007, deckZ + 0.1], [sd * 0.15, S.y(0.15, deckZ - 0.1) + 0.007, deckZ - 0.1], 0.006, 0.006)

  // The wing: a little lattice jib (top chord, two bottom chords, zig-zag lacing) on two steel
  // mast struts, a red tip lamp at each end.
  if (!fit.spoiler) {
    const wzc = -0.63, wy = 0.43
    for (const sd of SIDES) {
      const x = sd * 0.15
      const b0 = S.y(Math.abs(x), wzc)
      k.add('black', box(0.03, wy - b0, 0.03), [x, (wy + b0) / 2, wzc])
      for (const dy of [0.25, 0.5, 0.75]) k.add('paint', box(0.034, 0.006, 0.034), [x, b0 + (wy - b0) * dy, wzc])
    }
    const half = 0.4
    const top: V3 = [0, wy + 0.05, wzc]
    beam(k, 'paint', [-half, top[1], wzc], [half, top[1], wzc], 0.01, 0.01)
    for (const dz of [-0.03, 0.03]) beam(k, 'paint', [-half, wy, wzc + dz], [half, wy, wzc + dz], 0.01, 0.01)
    for (let i = 0; i < 10; i++) {
      const x0 = -half + i * (2 * half / 10), x1 = x0 + 2 * half / 10
      for (const dz of [-0.03, 0.03]) beam(k, 'paint', [x0, wy, wzc + dz], [x1, top[1], wzc], 0.004, 0.004)
    }
    k.add('black', box(2 * half, 0.004, 0.06), [0, wy - 0.006, wzc])
    for (const sd of SIDES) {
      k.add('black', box(0.012, 0.06, 0.07), [sd * (half + 0.006), wy + 0.022, wzc])
      k.add('tail', new SphereGeometry(0.01, 10, 8), [sd * (half + 0.006), wy + 0.06, wzc])
    }
  }

  // Nose: a black mouth with the towing eye in it, slim lamps like site floodlights, a black
  // splitter, chevrons on the nose (above).
  k.add('black', poly([[-0.17, 0.09], [0.17, 0.09], [0.16, 0.135], [-0.16, 0.135]]), [0, 0, fz + 0.002])
  for (let i = 0; i < 5; i++) k.add('chrome', box(0.3, 0.004, 0.004), [0, 0.098 + i * 0.008, fz + 0.004])
  k.add('chrome', new TorusGeometry(0.018, 0.005, 8, 18), [0, 0.112, fz + 0.012])
  k.add('chrome', new CylinderGeometry(0.008, 0.008, 0.02, 10), [0, 0.112, fz + 0.004], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) {
    const lamp: V3[] = []
    for (let i = 0; i <= 5; i++) {
      const t = i / 5
      const z = 0.65 - t * 0.06
      const x = sd * (0.13 + t * 0.14)
      lamp.push([x, S.y(Math.abs(x), z) - 0.01 + t * 0.006, z + 0.006])
    }
    // (A black brow over each lamp, laid along the same line.)
    for (let i = 0; i + 1 < lamp.length; i++) {
      const up = (q: V3): V3 => [q[0], q[1] + 0.009, q[2] - 0.002]
      beam(k, 'black', up(lamp[i]), up(lamp[i + 1]), 0.006, 0.006)
    }
    tube(k, 'lamp', lamp, 0.0065, 12, 6)
    k.add('amber', box(0.03, 0.006, 0.004), [sd * 0.28, 0.1, fz - 0.02])
  }
  if (!fit.kit) k.add('black', box(0.62, 0.012, 0.07), [0, 0.075, fz - 0.02])

  // Tail: a black panel with chevrons, a light bar, the hook-block badge, the plate, four square
  // pipes in a steel diffuser.
  const ty = 0.2
  k.add('black', box(0.68, 0.075, 0.006), [0, ty, tz + 0.001])
  chevrons(0, 0, true)
  for (const sd of SIDES) k.add('tail', box(0.2, 0.012, 0.006), [sd * 0.25, ty + 0.026, tz - 0.003])
  k.add('tail', box(0.5, 0.004, 0.006), [0, ty + 0.03, tz - 0.003])
  // The badge: a little hook block (sheave, side plates) with its hook.
  k.add('paint', rbox(0.05, 0.036, 0.008, 0.006), [0, ty + 0.002, tz - 0.006])
  k.add('chrome', new TorusGeometry(0.01, 0.003, 6, 14), [0, ty + 0.004, tz - 0.011])
  k.add('chrome', new TorusGeometry(0.01, 0.003, 6, 14, Math.PI * 1.3), [0, ty - 0.026, tz - 0.011], [0, 0, Math.PI * 0.85])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.18, -0.12, 0.12, 0.18]) {
    k.add('chrome', rbox(0.034, 0.026, 0.04, 0.004), [x, 0.11, tz - 0.004])
    k.add('black', box(0.026, 0.018, 0.004), [x, 0.11, tz - 0.0245])
  }
  if (!fit.kit) {
    k.add('chrome', box(0.72, 0.03, 0.08), [0, 0.085, tz + 0.03])
    for (const x of [-0.27, -0.2, 0.2, 0.27]) k.add('black', slab([[0, 0], [0.08, 0], [0.08, 0.05]], 0.008), [x, 0.07, tz + 0.06], [0, Math.PI / 2, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
