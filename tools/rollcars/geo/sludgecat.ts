import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Sludgecat: Under Meridian's prize (Roblox only), a sewer-born street racer. A low, wide cat
// of a car crouched to pounce: almond cat's-eye lamps, a whiskered nose over a storm-drain
// grille, two pointed ears on the roof, a tail curling up off the back for a wing, drain-pipe
// side exhausts along the sills and slime dripping off every lip, with a leaking barrel of
// glowing ooze strapped to the deck. Our own drawing; the name is invented.

export const SLUDGECAT = { len: 1.44, wid: 0.84, wheel: 0.15 }

export function sludgecatGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = SLUDGECAT.wheel
  const wz = SLUDGECAT.len * 0.33
  const fz = 0.7
  const tz = -0.7

  // Body: a blunt, rounded cat's head of a nose, big haunches and a short tail.
  const body = new Loft([
    bodyRing(fz, 0.3, 0.09, 0.13, 0.15, 0.12, 0.158, true),
    bodyRing(0.65, 0.37, 0.084, 0.16, 0.19, 0.16, 0.178, true),
    bodyRing(0.56, 0.44, 0.078, 0.28, 0.31, 0.18, 0.19, true),
    bodyRing(0.44, 0.45, 0.076, 0.31, 0.335, 0.2, 0.2, true),
    bodyRing(0.3, 0.42, 0.078, 0.236, 0.268, 0.21, 0.21, true),
    bodyRing(0.12, 0.392, 0.078, 0.232, 0.258, 0.22, 0.226, true),
    bodyRing(-0.06, 0.394, 0.078, 0.236, 0.262, 0.23, 0.238, true),
    bodyRing(-0.24, 0.424, 0.078, 0.256, 0.288, 0.24, 0.25, true),
    bodyRing(-0.42, 0.456, 0.078, 0.315, 0.34, 0.24, 0.254, true),
    bodyRing(-0.56, 0.45, 0.08, 0.305, 0.33, 0.235, 0.252, true),
    bodyRing(-0.65, 0.39, 0.092, 0.252, 0.28, 0.22, 0.244, true),
    bodyRing(tz, 0.35, 0.1, 0.24, 0.262, 0.2, 0.232, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A rounded bubble of a canopy, its roof black.
  const glass = new Loft([
    glassRing(0.26, 0.28, 0.224, 0.25, 0.25, true),
    glassRing(0.16, 0.296, 0.232, 0.23, 0.33, true),
    glassRing(0.04, 0.3, 0.238, 0.22, 0.376, true),
    glassRing(-0.08, 0.3, 0.244, 0.21, 0.386, true),
    glassRing(-0.2, 0.292, 0.25, 0.2, 0.37, true),
    glassRing(-0.3, 0.27, 0.254, 0.17, 0.336, true),
    glassRing(-0.38, 0.22, 0.258, 0.12, 0.296, true),
    glassRing(-0.43, 0.16, 0.26, 0.08, 0.274, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.04, -0.3], pillar: [0.26, 0.04], belt: [0.26, -0.42], mirror: [0.2, 0.28, 0.24], roofPart: 'black' })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.12, 0.14)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Ears: two pointed, slightly turned-out ears on the roof's front corners, dark inside.
  for (const sd of SIDES) {
    const z = -0.02
    const y = roofY(z)
    k.add('black', new ConeGeometry(0.05, 0.1, 4), [sd * 0.13, y + 0.04, z], [-0.15, Math.PI / 4, sd * -0.25])
    k.add('mint', new ConeGeometry(0.028, 0.06, 4), [sd * 0.127, y + 0.035, z + 0.016], [-0.15, Math.PI / 4, sd * -0.25])
  }

  // Cat's eyes: almond lamps with a slit pupil, under a dark brow.
  for (const sd of SIDES) {
    const x = sd * 0.22, z = 0.63
    const eye = poly([[-0.07, 0], [-0.035, 0.022], [0.035, 0.022], [0.07, 0], [0.035, -0.022], [-0.035, -0.022]])
    S.top('lamp', eye, x, z, 0.007, sd * 0.25)
    S.top('black', box(0.008, 0.04, 0.004), x, z, 0.01, sd * 0.25)
    S.top('black', box(0.13, 0.012, 0.006), x, z + 0.03, 0.005, sd * 0.32)
  }
  // Nose: a little black cat's nose, whiskers swept back off it, and a storm-drain grille.
  k.add('black', new SphereGeometry(0.022, 12, 8), [0, S.y(0, 0.68) + 0.004, 0.68], [0, 0, 0], [1.3, 0.6, 1])
  for (const sd of SIDES) for (const dy of [-0.012, 0.004, 0.02]) {
    beam(k, 'chrome', [sd * 0.06, 0.13 + dy, fz + 0.004], [sd * 0.24, 0.135 + dy * 1.8, fz - 0.05], 0.0035)
  }
  k.add('black', rbox(0.34, 0.06, 0.01, 0.01), [0, 0.11, fz + 0.002])
  for (let i = 0; i < 9; i++) k.add('chrome', box(0.006, 0.05, 0.006), [-0.14 + i * 0.035, 0.11, fz + 0.006])
  if (!fit.kit) {
    k.add('black', box(0.6, 0.014, 0.06), [0, 0.078, fz - 0.02])
    // Slime dripping off the splitter.
    for (const x of [-0.22, -0.08, 0.05, 0.19]) drip(k, [x, 0.07, fz], 0.03 + (Math.abs(x) * 0.07))
  }

  // Sills: a drain pipe each side, bolted on with flanges, ending in a pipe mouth behind the
  // front wheel and dribbling ooze.
  for (const sd of SIDES) {
    const x = sd * (S.side(0) + 0.022)
    if (!fit.exhaust) {
      k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.6, 14), [x, 0.1, -0.02], [Math.PI / 2, 0, 0])
      for (const z of [0.2, -0.02, -0.24]) k.add('dark', new TorusGeometry(0.025, 0.006, 6, 14), [x, 0.1, z])
      k.add('black', disc(0.018, 14), [x, 0.1, 0.281], [0, 0, 0])
      drip(k, [x, 0.08, 0.27], 0.04)
    }
    // Slime running down the fenders.
    for (const z of [0.16, -0.12]) drip(k, [sd * (S.side(z) + 0.004), S.wallTop(z) - 0.02, z], 0.05)
  }

  // The engine deck: black louvres over the motor, an ooze vent glowing through the middle one
  // (rebuilt 2026-12-21 for Kegan: the strapped-on barrel looked tacked on).
  if (!fit.hood) {
    // (Behind the rear glass, which reaches back to z -0.43.)
    for (let i = 0; i < 4; i++) {
      const z = -0.47 - i * 0.045
      const y = S.y(0, z)
      k.add('black', rbox(0.26 - i * 0.02, 0.012, 0.026, 0.004), [0, y + 0.007, z], [0.25, 0, 0])
    }
    for (const z of [-0.4925, -0.5375]) k.add('mint', box(0.2, 0.004, 0.016), [0, S.y(0, z) + 0.004, z])
    // A black hood scoop and two nostril vents up front.
    const hz = 0.36
    k.add('black', rbox(0.12, 0.03, 0.14, 0.012), [0, S.y(0, hz) + 0.01, hz])
    k.add('dark', box(0.1, 0.018, 0.004), [0, S.y(0, hz) + 0.012, hz + 0.071])
    for (const sd of SIDES) k.add('black', rbox(0.07, 0.006, 0.09, 0.003), [sd * 0.18, S.y(sd * 0.18, 0.5) + 0.002, 0.5], [0.12, 0, 0])
  }

  // The wing: a broad blade on two swan-neck struts, with the cat's tail curling up off the deck
  // to meet it from below (lower and sleeker than the old tall tail-wing).
  if (!fit.spoiler) {
    const wy = S.y(0, tz + 0.08) + 0.14
    const wzz = tz + 0.06
    k.add('black', rbox(0.74, 0.016, 0.11, 0.006), [0, wy, wzz], [0.12, 0, 0])
    for (const sd of SIDES) {
      k.add('black', rbox(0.012, 0.05, 0.12, 0.004), [sd * 0.37, wy - 0.024, wzz])
      const y0 = S.y(sd * 0.2, tz + 0.14)
      tube(k, 'black', [[sd * 0.2, y0, tz + 0.14], [sd * 0.2, y0 + 0.07, tz + 0.12], [sd * 0.2, wy - 0.01, wzz + 0.01]], 0.01, 10, 8)
    }
    const ty0 = S.y(0, tz + 0.06)
    const pts: V3[] = [[0, ty0, tz + 0.06], [0, ty0 + 0.04, tz + 0.0], [0, ty0 + 0.1, tz - 0.01], [0, wy - 0.02, wzz + 0.02]]
    tube(k, 'paint', pts, 0.018, 16, 10)
    // (A black mount under the blade that the tail runs into.)
    k.add('black', rbox(0.08, 0.032, 0.1, 0.01), [0, wy - 0.02, wzz + 0.015], [0.12, 0, 0])
  }

  // Back: paw-print tail lamps, the plate, a grate diffuser.
  const ty = 0.2
  k.add('black', box(0.66, 0.07, 0.006), [0, ty, tz + 0.001])
  for (const sd of SIDES) {
    const x = sd * 0.22
    k.add('tail', disc(0.024, 14), [x, ty - 0.006, tz - 0.003], [0, Math.PI, 0])
    for (const [dx, dy] of [[-0.03, 0.022], [-0.01, 0.034], [0.01, 0.034], [0.03, 0.022]]) k.add('tail', disc(0.009, 10), [x + dx, ty - 0.006 + dy, tz - 0.003], [0, Math.PI, 0])
  }
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.14, tz - 0.002])
  if (!fit.kit) {
    k.add('black', box(0.64, 0.03, 0.06), [0, 0.09, tz + 0.02])
    for (let i = 0; i < 7; i++) k.add('chrome', box(0.006, 0.026, 0.006), [-0.15 + i * 0.05, 0.09, tz - 0.012])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.04, 14), [sd * 0.26, 0.1, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.015, 14), [sd * 0.26, 0.1, tz - 0.031], [0, Math.PI, 0])
  }

  // Fender flares: a broad black flare arched round every wheel, reaching out over the tyre so the
  // wheel sits under it (Studio check 2026-12-21: wheels pushed out past the dark wells so they
  // show; the flares keep them from reading as sticking out). Over the top it runs along the
  // shoulder. A black disc fills the well behind the spokes.
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const fx = wellX(S, zz, R) + 0.022
    let prev: V3 | null = null
    for (let i = 0; i <= 16; i++) {
      const a2 = (i / 16) * Math.PI
      const z = zz + Math.cos(a2) * (R + 0.012)
      const y = Math.min(r + Math.sin(a2) * (R + 0.012), S.wallTop(z) - 0.008)
      const p: V3 = [sd * fx, y, z]
      if (prev) beam(k, 'black', prev, p, 0.05, 0.014)
      prev = p
    }
    k.add('black', disc(r * 0.92, 24), [sd * (wellX(S, zz, R) + 0.001), r, zz], [0, (sd * Math.PI) / 2, 0])
  }
  // Twin black racing stripes nose to tail (round the hood scoop, under the louvres), and a black
  // lower body band along each flank between the arches: a two-tone street racer.
  for (const sd of SIDES) {
    const x = sd * 0.075
    for (let i = 0; i < 12; i++) {
      const z0 = 0.66 - i * 0.05, z1 = z0 - 0.05
      if (z0 < 0.02 && z1 > -0.26) continue
      const y0 = S.y(x, z0) + 0.003, y1 = S.y(x, z1) + 0.003
      beam(k, 'black', [x, y0, z0], [x, y1, z1], 0.022, 0.003)
    }
    for (let i = 0; i < 6; i++) {
      const z0 = -0.27 - i * 0.07, z1 = z0 - 0.07
      // (Not over the louvres.)
      if (z1 < -0.44 && z0 > -0.62) continue
      beam(k, 'black', [x, S.y(x, z0) + 0.003, z0], [x, S.y(x, z1) + 0.003, z1], 0.022, 0.003)
    }
    for (let i = 0; i < 8; i++) {
      const z0 = wz - R - 0.03 - i * 0.07, z1 = z0 - 0.07
      beam(k, 'black', [sd * (S.side(z0) + 0.003), 0.14, z0], [sd * (S.side(z1) + 0.003), 0.14, z1], 0.006, 0.05)
    }
  }
  // Black side skirts under the drain pipes.
  for (const sd of SIDES) {
    if (!fit.kit) {
      k.add('black', rbox(0.02, 0.03, 0.56, 0.006), [sd * (S.side(0) - 0.004), 0.075, -0.02])
    }
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.04, wz, r, 0.14)
}

// A drip of slime hanging from (x, y, z): a blob and a teardrop under it.
function drip(k: Kit, p: V3, len: number) {
  k.add('mint', new SphereGeometry(0.012, 10, 8), p)
  k.add('mint', new CylinderGeometry(0.007, 0.011, len, 8), [p[0], p[1] - len / 2, p[2]])
  k.add('mint', new SphereGeometry(0.011, 10, 8), [p[0], p[1] - len, p[2]])
}
