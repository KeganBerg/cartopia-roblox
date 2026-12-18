import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Nightglass: the Midnight Museum's prize (Roblox only), the car on the vault's turning stand. A
// low, cut-jewel supercar the colour of a night sky, as if carved from one piece of dark glass:
// crisp facet lines down its flanks picked out in thin moonlight strips, a smoked bubble canopy,
// a silver crescent moon set in the hood, a thief's-mask band of black across the nose with two
// narrow slit eyes of light, and a wing like a gallery's gilt picture rail on two slim struts. At
// the tail: two more slit lamps, a moon badge, a diamond-cut diffuser and twin pipes. Our own
// drawing; the name is invented.

export const NIGHTGLASS = { len: 1.48, wid: 0.84, wheel: 0.15 }

export function nightglassGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = NIGHTGLASS.wheel
  const wz = NIGHTGLASS.len * 0.33
  const fz = 0.73
  const tz = -0.73

  // Body: a long, low wedge with sharp shoulders (the cut of a gem), pinched at the doors.
  const body = new Loft([
    bodyRing(fz, 0.25, 0.082, 0.112, 0.124, 0.096, 0.13, true),
    bodyRing(0.68, 0.34, 0.076, 0.152, 0.17, 0.126, 0.148, true),
    bodyRing(0.58, 0.398, 0.072, 0.2, 0.23, 0.156, 0.164, true),
    bodyRing(0.47, 0.418, 0.07, 0.228, 0.262, 0.174, 0.178, true),
    bodyRing(0.34, 0.414, 0.07, 0.232, 0.264, 0.184, 0.19, true),
    bodyRing(0.2, 0.396, 0.07, 0.226, 0.252, 0.194, 0.206, true),
    bodyRing(0.04, 0.388, 0.07, 0.228, 0.25, 0.204, 0.218, true),
    bodyRing(-0.14, 0.4, 0.07, 0.24, 0.264, 0.214, 0.23, true),
    bodyRing(-0.32, 0.418, 0.072, 0.25, 0.278, 0.216, 0.236, true),
    bodyRing(-0.5, 0.412, 0.076, 0.244, 0.27, 0.208, 0.228, true),
    bodyRing(-0.64, 0.386, 0.084, 0.232, 0.254, 0.196, 0.218, true),
    bodyRing(tz, 0.344, 0.094, 0.22, 0.24, 0.178, 0.206, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A smoked bubble canopy, low and set back, framed in silver (chrome).
  const glass = new Loft([
    glassRing(0.26, 0.25, 0.21, 0.22, 0.25, true),
    glassRing(0.14, 0.276, 0.218, 0.236, 0.318, true),
    glassRing(0.0, 0.284, 0.224, 0.244, 0.352, true),
    glassRing(-0.14, 0.28, 0.23, 0.24, 0.356, true),
    glassRing(-0.28, 0.264, 0.236, 0.22, 0.33, true),
    glassRing(-0.4, 0.22, 0.24, 0.16, 0.29, true),
    glassRing(-0.5, 0.14, 0.242, 0.08, 0.262, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.02, -0.22], pillar: [0.26, -0.02], belt: [0.26, -0.48], mirror: [0.2, 0.26, 0.24], roofPart: 'chrome' })
  const top = (z: number) => glass.near(z).pts[4][1]
  // A thin silver spine down the canopy's crown.
  {
    const pts: V3[] = []
    for (let i = 0; i <= 6; i++) {
      const z = 0.22 - i * 0.11
      pts.push([0, top(z) + 0.004, z])
    }
    tube(k, 'chrome', pts, 0.004, 12, 5)
  }
  interior(k, h, -0.12, 0.12)

  const R = 0.174
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The facet lines: thin moonlight strips running down each flank from the nose to the tail, a
  // second, shorter one over each haunch.
  for (const sd of SIDES) {
    const run: V3[] = []
    for (const z of [0.6, 0.44, 0.28, 0.1, -0.08, -0.26, -0.44, -0.6]) run.push([sd * 0.3, S.y(0.3, z) + 0.003, z])
    tube(k, 'lamp', run, 0.0035, 10, 4)
    const haunch: V3[] = []
    for (const z of [-0.12, -0.28, -0.44, -0.56]) haunch.push([sd * 0.36, S.y(0.36, z) + 0.003, z])
    tube(k, 'lamp', haunch, 0.003, 8, 4)
  }

  // The crescent moon in the hood: a silver crescent, a few star points round it.
  {
    const moon: [number, number][] = []
    for (let i = 0; i <= 12; i++) { const a = -Math.PI / 2 + (i / 12) * Math.PI; moon.push([Math.cos(a) * 0.05, Math.sin(a) * 0.05]) }
    for (let i = 12; i >= 0; i--) { const a = -Math.PI / 2 + (i / 12) * Math.PI; moon.push([Math.cos(a) * 0.026 + 0.014, Math.sin(a) * 0.042]) }
    S.top('chrome', poly(moon), 0, 0.5, 0.004)
    for (const [x, z] of [[0.07, 0.56], [-0.06, 0.44], [0.09, 0.42], [-0.08, 0.58]]) k.add('lamp', new SphereGeometry(0.006, 8, 6), [x, S.y(Math.abs(x), z) + 0.004, z])
  }

  // The mask: a black band across the nose, two narrow slit eyes of white light in it.
  k.add('black', rbox(0.5, 0.034, 0.012, 0.006), [0, 0.138, fz - 0.004])
  for (const sd of SIDES) {
    const slit = poly([[-0.07, -0.006], [0.07, -0.002], [0.06, 0.008], [-0.06, 0.006]])
    S.top('lamp', slit, sd * 0.2, 0.64, 0.004, sd * 0.25)
  }
  for (let i = 0; i < 4; i++) k.add('lamp', new SphereGeometry(0.004, 6, 5), [-0.06 + i * 0.04, 0.138, fz + 0.004])
  if (!fit.kit) k.add('black', box(0.54, 0.012, 0.06), [0, 0.076, fz - 0.02])

  // The wing: a gilt picture rail on two slim struts, a little crescent at its middle.
  if (!fit.spoiler) {
    const wzc = -0.62, wy = 0.32
    for (const sd of SIDES) beam(k, 'chrome', [sd * 0.16, S.y(0.16, wzc), wzc], [sd * 0.16, wy, wzc - 0.01], 0.008, 0.02)
    k.add('dark', rbox(0.56, 0.016, 0.1, 0.006), [0, wy + 0.008, wzc - 0.02])
    k.add('chrome', rbox(0.58, 0.008, 0.012, 0.003), [0, wy + 0.02, wzc - 0.066])
    k.add('chrome', rbox(0.58, 0.008, 0.012, 0.003), [0, wy + 0.02, wzc + 0.026])
    k.add('chrome', new TorusGeometry(0.022, 0.006, 6, 20, Math.PI * 1.3), [0, wy + 0.04, wzc - 0.02], [0, 0, 0.6])
  }

  // Back: slit tail lamps in a black band, a moon badge, a diamond-cut diffuser, twin pipes.
  const ty = 0.19
  k.add('black', box(0.6, 0.05, 0.006), [0, ty, tz + 0.001])
  for (const sd of SIDES) {
    const slit = poly([[-0.09, -0.008], [0.09, -0.003], [0.08, 0.01], [-0.08, 0.008]].map(([x, y]) => [sd * x, y] as [number, number]))
    k.add('tail', slit, [sd * 0.18, ty, tz - 0.004], [0, Math.PI, 0])
  }
  k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.006, 20), [0, 0.15, tz - 0.003], [Math.PI / 2, 0, 0])
  k.add('dark', new CylinderGeometry(0.016, 0.016, 0.007, 20), [0.008, 0.152, tz - 0.004], [Math.PI / 2, 0, 0])
  if (!fit.kit) {
    k.add('black', box(0.58, 0.026, 0.06), [0, 0.088, tz + 0.025])
    for (let i = -2; i <= 2; i++) k.add('chrome', box(0.004, 0.022, 0.05), [i * 0.08, 0.09, tz + 0.02], [0, 0, 0.5])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    k.add('chrome', new CylinderGeometry(0.017, 0.017, 0.04, 14), [sd * 0.24, 0.1, tz - 0.01], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.013, 14), [sd * 0.24, 0.1, tz - 0.031], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
