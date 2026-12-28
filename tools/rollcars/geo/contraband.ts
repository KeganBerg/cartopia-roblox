import { CylinderGeometry, ExtrudeGeometry, Shape, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, decal, tube, wellX, type V3 } from './kit'

// Contraband: Blackgull Prison's prize (Roblox only, Kegan's approved plan 2026-12-27). The car Ferris
// Vane built in secret under the coal store out of what a prison has to spare: a long-nosed fastback
// striped like an inmate's shirt, with two watchtower searchlights for headlamps, a grille of cell
// bars with a padlock on it, doors and tail skinned in riveted number plates from the Plate Shop, the
// foghorn's brass for pipes and trumpets, and a ball and chain hung under the tail. Our own drawing.

export const CONTRABAND = { len: 1.56, wid: 0.86, wheel: 0.155 }

// Brass is the kit's 'waffle' colour; the plates are 'cream'.
const BRASS = 'waffle' as const
const PLATE = 'cream' as const

// A blade standing along the car's middle, outline (z, y), `t` thick.
const fin = (pts: [number, number][], t: number) => new ExtrudeGeometry(new Shape(pts.map(([z, y]) => new Vector2(z, y))), { depth: t, bevelEnabled: false }).translate(0, 0, -t / 2).rotateY(-Math.PI / 2)

// Pressed letters: each a few straight strokes on a grid 2 wide and 4 high.
const STROKES: Record<string, [number, number, number, number][]> = {
  '0': [[0, 0, 0, 4], [2, 0, 2, 4], [0, 0, 2, 0], [0, 4, 2, 4]],
  '1': [[1, 0, 1, 4]],
  '2': [[0, 4, 2, 4], [2, 4, 2, 2], [0, 2, 2, 2], [0, 2, 0, 0], [0, 0, 2, 0]],
  '3': [[0, 4, 2, 4], [0, 2, 2, 2], [0, 0, 2, 0], [2, 0, 2, 4]],
  '4': [[0, 4, 0, 2], [0, 2, 2, 2], [2, 0, 2, 4]],
  '7': [[0, 4, 2, 4], [2, 4, 2, 0]],
  '8': [[0, 0, 0, 4], [2, 0, 2, 4], [0, 0, 2, 0], [0, 2, 2, 2], [0, 4, 2, 4]],
  B: [[0, 0, 0, 4], [2, 0, 2, 4], [0, 0, 2, 0], [0, 2, 2, 2], [0, 4, 2, 4]],
  F: [[0, 0, 0, 4], [0, 4, 2, 4], [0, 2, 1.6, 2]],
  G: [[0, 0, 0, 4], [0, 4, 2, 4], [0, 0, 2, 0], [2, 0, 2, 2], [1.2, 2, 2, 2]],
  V: [[0, 4, 0, 1], [2, 4, 2, 1], [0, 1, 1, 0], [2, 1, 1, 0]],
}
// One number plate, w by h, facing +z: a black edge, a pale face, its letters standing proud and a
// rivet at each corner. `put` lays each piece on the body.
function plateOn(put: (part: Part, geo: ReturnType<typeof box>, dx: number, dy: number, out: number, roll: number) => void, text: string, w: number, h: number, dark = false) {
  put(dark ? PLATE : 'black', rbox(w, h, 0.008, 0.003), 0, 0, 0.002, 0)
  put(dark ? 'black' : PLATE, rbox(w - 0.008, h - 0.008, 0.008, 0.003), 0, 0, 0.004, 0)
  const u = (h * 0.54) / 4
  const sx = Math.min(1, (w * 0.84) / (text.length * u * 3.4))
  const wide = u * 3.4 * sx
  const x0 = -((text.length - 1) * wide) / 2
  ;[...text].forEach((c, i) => {
    for (const [x1, y1, x2, y2] of STROKES[c] ?? []) {
      const dx = (x2 - x1) * sx
      const len = Math.hypot(dx, y2 - y1) * u + u * 0.7
      put(dark ? PLATE : 'black', box(u * 0.7, len, 0.005), x0 + i * wide + ((x1 + x2) / 2 - 1) * u * sx, ((y1 + y2) / 2 - 2) * u, 0.009, Math.atan2(-dx, y2 - y1))
    }
  })
  for (const a of [-1, 1]) for (const b of [-1, 1]) put('chrome', new SphereGeometry(0.0035, 6, 4), a * (w / 2 - 0.009), b * (h / 2 - 0.008), 0.009, 0)
}

export function contrabandGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = CONTRABAND.wheel
  const wz = CONTRABAND.len * 0.33
  const fz = 0.785
  const tz = -0.79

  // Body: an upright nose, square shoulders over the front wheels, a waist at the doors, broad
  // haunches and a tail cut off short.
  const body = new Loft([
    bodyRing(fz, 0.335, 0.105, 0.232, 0.262, 0.2, 0.27, true),
    bodyRing(0.76, 0.375, 0.092, 0.262, 0.292, 0.22, 0.3, true),
    bodyRing(0.67, 0.4, 0.082, 0.288, 0.32, 0.23, 0.322, true),
    bodyRing(wz, 0.418, 0.078, 0.306, 0.338, 0.23, 0.336, true),
    bodyRing(0.36, 0.402, 0.074, 0.294, 0.326, 0.24, 0.346, true),
    bodyRing(0.2, 0.386, 0.074, 0.278, 0.31, 0.25, 0.352, true),
    bodyRing(0.02, 0.38, 0.074, 0.272, 0.304, 0.26, 0.35, true),
    bodyRing(-0.16, 0.386, 0.074, 0.28, 0.312, 0.27, 0.348, true),
    bodyRing(-0.32, 0.414, 0.076, 0.31, 0.344, 0.27, 0.352, true),
    bodyRing(-wz, 0.43, 0.08, 0.33, 0.364, 0.27, 0.362, true),
    bodyRing(-0.64, 0.42, 0.094, 0.322, 0.354, 0.26, 0.352, true),
    bodyRing(-0.74, 0.388, 0.116, 0.3, 0.332, 0.24, 0.338, true),
    bodyRing(tz, 0.36, 0.136, 0.28, 0.312, 0.23, 0.32, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A chopped cabin well back, its roof running down in one line to the tail.
  const glass = new Loft([
    glassRing(0.2, 0.262, 0.338, 0.23, 0.35, true),
    glassRing(0.12, 0.29, 0.338, 0.236, 0.418, true),
    glassRing(0.03, 0.304, 0.334, 0.232, 0.474, true),
    glassRing(-0.08, 0.31, 0.332, 0.226, 0.494, true),
    glassRing(-0.2, 0.306, 0.334, 0.218, 0.488, true),
    glassRing(-0.33, 0.29, 0.34, 0.204, 0.462, true),
    glassRing(-0.46, 0.262, 0.346, 0.184, 0.422, true),
    glassRing(-0.57, 0.226, 0.346, 0.16, 0.378, true),
    glassRing(-0.63, 0.2, 0.342, 0.14, 0.354, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.04, -0.4], pillar: [0.2, 0.04], belt: [0.19, -0.44], mirror: [0.13, 0.31, 0.345] })
  const roof = (z: number) => glass.near(z).pts
  interior(k, h, -0.12, 0.1)

  // Wheel wells, and a riveted black flare round each.
  const R = 0.182
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), 'black', 0.012)
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const x = wellX(S, zz, R)
    const lip = new TorusGeometry(R + 0.004, 0.0135, 6, 30, Math.PI * 1.02)
    k.add('black', lip, [sd * (x + 0.002), r - 0.006, zz], [0, Math.PI / 2, 0], [1, 1, 1.5])
    for (let i = 0; i <= 8; i++) {
      const a = 0.2 + (i / 8) * (Math.PI - 0.4)
      k.add('chrome', new SphereGeometry(0.0048, 6, 4), [sd * (x + 0.0215), r - 0.006 + Math.sin(a) * (R + 0.004), zz + Math.cos(a) * (R + 0.004)])
    }
  }

  // An inmate's stripes: broad black bands across the bonnet, the roof and the tail.
  const across = (z0: number, z1: number, half: number, cut = 0) => {
    if (cut) for (const sd of SIDES) k.add('black', decal(S, [[sd * cut, z0], [sd * half, z0], [sd * half, z1], [sd * cut, z1]], 0.0026, 6))
    else k.add('black', decal(S, [[-half, z0], [half, z0], [half, z1], [-half, z1]], 0.0026, 12))
  }
  if (!fit.hood) for (let i = 0; i < 5; i++) {
    const z = 0.725 - i * 0.104
    across(z, z - 0.05, S.side(z - 0.025) - 0.021, i > 0 && i < 4 ? 0.1 : 0)
  }
  if (!fit.hood) for (const sd of SIDES) plateOn((part, geo, dx, dy, out, roll) => { geo.rotateZ(roll); geo.translate(dx, dy, out); geo.rotateX(-Math.PI / 2 + 0.1); k.add(part, geo, [sd * 0.13, S.y(0.13, 0.2) + 0.004, 0.225]) }, sd < 0 ? 'VF 1' : '313', 0.13, 0.058, sd > 0)
  across(-0.672, -0.715, S.side(-0.69) - 0.024)
  for (let i = 0; i < 4; i++) {
    const z = 0.0 - i * 0.104
    for (let j = 0; j < 2; j++) {
      const a = z - j * 0.024
      const p = roof(a - 0.012)
      k.add('black', rbox((p[2][0] - 0.026) * 2, 0.004, 0.026, 0.0015), [0, p[4][1] + 0.0095, a - 0.012], [Math.atan2(roof(a - 0.024)[4][1] - roof(a)[4][1], 0.024), 0, 0])
    }
  }

  // The engine up through the bonnet: a black well, a brass-capped blower and six foghorn trumpets.
  if (!fit.hood) {
    k.add('black', rbox(0.19, 0.03, 0.29, 0.012), [0, S.y(0, 0.47) + 0.004, 0.47])
    k.add('chrome', rbox(0.13, 0.05, 0.2, 0.014), [0, S.y(0, 0.47) + 0.036, 0.46])
    for (let i = 0; i < 6; i++) k.add('black', box(0.134, 0.006, 0.008), [0, S.y(0, 0.47) + 0.026 + (i % 2) * 0.016, 0.385 + Math.floor(i / 2) * 0.075])
    for (const sd of SIDES) for (let i = 0; i < 3; i++) {
      const at: V3 = [sd * 0.036, S.y(0, 0.47) + 0.084, 0.395 + i * 0.062]
      k.add(BRASS, new CylinderGeometry(0.028, 0.013, 0.05, 14, 1, true), at)
      k.add('black', disc(0.022, 12), [at[0], at[1] + 0.012, at[2]], [-Math.PI / 2, 0, 0])
      k.add(BRASS, new TorusGeometry(0.028, 0.0032, 5, 16), [at[0], at[1] + 0.025, at[2]], [Math.PI / 2, 0, 0])
    }
    // The belt drive at its front.
    for (const y of [0.012, 0.05]) k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.018, 14), [0, S.y(0, 0.47) + y, 0.572], [Math.PI / 2, 0, 0])
    k.add('black', rbox(0.034, 0.066, 0.01, 0.01), [0, S.y(0, 0.47) + 0.031, 0.572])
  }

  // Headlamps: two watchtower searchlights standing on the wings in their yokes.
  for (const sd of SIDES) {
    const x = sd * 0.292, y = 0.352, z = 0.7, R0 = 0.062
    const base = S.y(0.292, z)
    k.add('black', new CylinderGeometry(0.034, 0.042, 0.02, 14), [x, base + 0.004, z - 0.01])
    for (const a of [-1, 1]) {
      beam(k, 'black', [x + a * 0.03, base + 0.006, z - 0.01], [x + a * 0.07, y - 0.01, z - 0.01], 0.012, 0.02)
      k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.014, 10), [x + a * 0.071, y + 0.004, z - 0.01], [0, 0, Math.PI / 2])
    }
    k.add('black', new CylinderGeometry(R0, R0 * 0.86, 0.09, 22), [x, y + 0.004, z], [Math.PI / 2, 0, 0])
    k.add('black', new SphereGeometry(R0 * 0.86, 18, 9, 0, Math.PI * 2, 0, Math.PI / 2), [x, y + 0.004, z - 0.044], [-Math.PI / 2, 0, 0], [1, 0.6, 1])
    for (const q of [-0.03, -0.012]) k.add('chrome', new TorusGeometry(R0 * 0.96, 0.003, 5, 22), [x, y + 0.004, z + q])
    k.add(BRASS, new TorusGeometry(R0, 0.0075, 7, 26), [x, y + 0.004, z + 0.046])
    k.add('lamp', disc(R0 * 0.94, 24), [x, y + 0.004, z + 0.046])
    // (A cage of three bars over the glass, and a small vent on top.)
    for (const a of [-1, 0, 1]) k.add('black', new CylinderGeometry(0.0034, 0.0034, 2 * Math.sqrt(R0 * R0 - (a * 0.029) ** 2), 6), [x + a * 0.029, y + 0.004, z + 0.053])
    k.add('black', rbox(0.03, 0.014, 0.044, 0.005), [x, y + R0 + 0.007, z - 0.004])
    // Below them, a small brass-ringed driving lamp in the nose.
    k.add(BRASS, new TorusGeometry(0.0235, 0.0045, 6, 18), [sd * 0.292, 0.168, fz + 0.002])
    k.add('amber', disc(0.022, 16), [sd * 0.292, 0.168, fz + 0.003])
  }

  // The grille: a dark mouth behind nine cell bars, two cross rails, and a padlock on the middle one.
  k.add('black', poly([[-0.25, 0.122], [0.25, 0.122], [0.25, 0.25], [-0.25, 0.25]]), [0, 0, fz + 0.0015])
  for (let i = 0; i < 11; i++) k.add('chrome', new CylinderGeometry(0.0078, 0.0078, 0.14, 9), [-0.225 + i * 0.045, 0.186, fz + 0.016])
  for (const y of [0.116, 0.256]) {
    k.add('black', rbox(0.5, 0.017, 0.036, 0.005), [0, y, fz + 0.012])
    for (let i = 0; i < 6; i++) k.add('chrome', new SphereGeometry(0.0045, 6, 4), [-0.235 + i * 0.094, y, fz + 0.031])
  }
  k.add('black', rbox(0.47, 0.012, 0.01, 0.003), [0, 0.19, fz + 0.022])
  k.add(BRASS, rbox(0.04, 0.034, 0.018, 0.006), [0, 0.172, fz + 0.036])
  k.add('chrome', new TorusGeometry(0.013, 0.0038, 6, 14, Math.PI), [0, 0.189, fz + 0.036])
  k.add('black', disc(0.0048, 10), [0, 0.175, fz + 0.0455])
  k.add('black', box(0.004, 0.011, 0.001), [0, 0.168, fz + 0.0455])
  if (!fit.kit) {
    // A chin of boiler plate, riveted.
    k.add('black', rbox(0.7, 0.014, 0.09, 0.004), [0, 0.082, fz - 0.012])
    for (const sd of SIDES) k.add('black', rbox(0.014, 0.044, 0.09, 0.004), [sd * 0.345, 0.1, fz - 0.012])
    for (let i = 0; i < 9; i++) k.add('chrome', new SphereGeometry(0.004, 6, 4), [-0.3 + i * 0.075, 0.084, fz + 0.034])
  }

  // The doors: number plates off the press, lapped and riveted, no two alike.
  for (const sd of SIDES) {
    const words = sd < 0 ? ['BG 10', '313', 'VF 7', '8 41', 'G 208', '313'] : ['313', 'FB 4', 'BG 72', 'G 13', '313', 'V 108']
    let n = 0
    for (const [y, z0, list] of [[0.236, 0.172, 3], [0.172, 0.176, 3]] as [number, number, number][]) for (let i = 0; i < list; i++) {
      const w = 0.13, hh = 0.06
      const z = z0 - i * 0.134
      const lean = ((n * 37) % 7 - 3) * 0.007
      plateOn((part, geo, dx, dy, out, roll) => S.wall(part, geo, sd, z - sd * dx, y + dy + Math.sin(lean) * dx, out + (n % 2) * 0.0022, roll + lean), words[n], w, hh, n % 5 === 1)
      n++
    }
    // Shut lines, a handle made from a cell door's bolt, and a seam of rivets along the belt.
    S.wall('black', plane(0.004, 0.17), sd, 0.245, 0.2, 0.003)
    S.wall('black', plane(0.004, 0.17), sd, -0.165, 0.2, 0.003)
    S.wall('chrome', rbox(0.05, 0.009, 0.012, 0.004), sd, -0.105, 0.279, 0.004)
    S.wall('chrome', new CylinderGeometry(0.006, 0.006, 0.016, 8), sd, -0.082, 0.273, 0.01)
    for (let i = 0; i < 9; i++) S.wall('chrome', new SphereGeometry(0.0038, 6, 4), sd, -0.21 - i * 0.012, 0.13 + i * 0.019, 0.002)
    plateOn((part, geo, dx, dy, out, roll) => S.wall(part, geo, sd, -0.268 - sd * dx, 0.142 + dy, out, roll), sd < 0 ? 'B 14' : '27', 0.085, 0.044, true)
    // A vent behind the front wheel: three cell bars.
    S.wall('black', rbox(0.05, 0.075, 0.006, 0.004), sd, 0.292, 0.232, 0.001)
    for (let i = 0; i < 3; i++) S.wall('chrome', new CylinderGeometry(0.0038, 0.0038, 0.077, 7), sd, 0.277 + i * 0.015, 0.232, 0.006)

    // Side pipes: four brass headers out of the wing into one long silencer along the sill.
    if (!fit.exhaust) {
      const px = S.side(0.05) + 0.03
      for (let i = 0; i < 4; i++) {
        const z = 0.325 - i * 0.03
        tube(k, BRASS, [[sd * (S.side(z) - 0.012), 0.178 - i * 0.004, z], [sd * (px - 0.004), 0.158 - i * 0.004, z - 0.012], [sd * px, 0.112, z - 0.06], [sd * px, 0.106, 0.14]], 0.0098, 12, 7)
      }
      k.add('chrome', new CylinderGeometry(0.026, 0.026, 0.33, 16), [sd * px, 0.104, -0.03], [Math.PI / 2, 0, 0])
      for (const z of [0.125, 0.02, -0.085, -0.19]) k.add(BRASS, new TorusGeometry(0.027, 0.0036, 5, 18), [sd * px, 0.104, z])
      k.add('black', rbox(0.004, 0.03, 0.26, 0.002), [sd * (px + 0.0265), 0.106, -0.03])
      for (let i = 0; i < 9; i++) k.add('chrome', box(0.0035, 0.018, 0.012), [sd * (px + 0.0282), 0.106, 0.078 - i * 0.027])
      k.add('chrome', new CylinderGeometry(0.02, 0.017, 0.07, 14), [sd * (px + 0.008), 0.1, -0.222], [Math.PI / 2, 0, sd * 0.24])
      k.add('black', disc(0.0165, 12), [sd * (px + 0.016), 0.1, -0.2565], [0, Math.PI + sd * 0.24, 0])
    }
    if (!fit.kit) k.add('black', rbox(0.022, 0.03, 0.62, 0.007), [sd * (S.side(0) - 0.004), 0.085, 0])
  }

  // A small searchlight on the driver's pillar.
  {
    const p = roof(0.1)
    const at: V3 = [p[2][0] + 0.05, p[2][1] + 0.026, 0.115]
    beam(k, 'chrome', [p[2][0] + 0.004, p[2][1], 0.09], at, 0.008)
    k.add('chrome', new SphereGeometry(0.026, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), at, [-Math.PI / 2, 0, 0])
    k.add('lamp', disc(0.023, 16), [at[0], at[1], at[2] + 0.002])
    k.add('chrome', new TorusGeometry(0.025, 0.0034, 5, 18), [at[0], at[1], at[2] + 0.001])
  }

  // The tail: a bent-plate ducktail on two struts.
  if (!fit.spoiler) {
    const lip: [number, number][] = [[0.05, 0], [-0.075, 0.034], [-0.079, 0.026], [0.046, -0.008]]
    for (let i = -3; i <= 3; i++) {
      const w = 0.103
      const x = i * w
      k.add(i % 2 ? 'black' : 'paint', fin(lip, w - 0.002), [x, S.y(Math.min(Math.abs(x), 0.29), -0.74) + 0.026 - Math.abs(i) * 0.004, -0.745], [0, 0, 0])
    }
    for (const sd of SIDES) k.add('black', fin([[0.04, 0], [-0.03, 0.036], [-0.045, 0.036], [-0.02, 0]], 0.01), [sd * 0.2, S.y(0.2, -0.74) - 0.004, -0.74])
  }
  // Six round lamps in a black panel, and the plate that says whose it is.
  k.add('black', poly([[0.315, 0.186], [-0.315, 0.186], [-0.3, 0.282], [0.3, 0.282]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  for (const sd of SIDES) for (let i = 0; i < 3; i++) {
    const x = sd * (0.118 + i * 0.076)
    k.add('black', new CylinderGeometry(0.032, 0.032, 0.016, 18), [x, 0.234, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('tail', disc(0.0265, 18), [x, 0.234, tz - 0.0128], [0, Math.PI, 0])
    k.add('chrome', new TorusGeometry(0.0285, 0.0036, 5, 20), [x, 0.234, tz - 0.012])
    for (const a of [-1, 1]) k.add('black', box(0.003, 0.05, 0.003), [x + a * 0.009, 0.234, tz - 0.0145])
  }
  plateOn((part, geo, dx, dy, out, roll) => k.add(part, geo, [-dx, 0.234 + dy, tz - 0.002 - out], [0, Math.PI, roll]), '313', 0.13, 0.066)
  if (!fit.kit) {
    // A bumper of old pipe on two brackets, a boiler-plate apron, and the ball and chain.
    tube(k, 'chrome', [[-0.36, 0.158, tz + 0.06], [-0.345, 0.158, tz - 0.022], [-0.2, 0.158, tz - 0.034], [0.2, 0.158, tz - 0.034], [0.345, 0.158, tz - 0.022], [0.36, 0.158, tz + 0.06]], 0.0125, 34, 8)
    for (const sd of SIDES) k.add('black', box(0.022, 0.016, 0.05), [sd * 0.2, 0.158, tz - 0.012])
    k.add('black', box(0.62, 0.05, 0.012), [0, 0.118, tz + 0.024], [0.3, 0, 0])
    for (let i = 0; i < 4; i++) k.add('chrome', new TorusGeometry(0.0095, 0.003, 5, 12), [0.1, 0.142 - i * 0.0135, tz - 0.036], [0, (i % 2) * (Math.PI / 2), 0], [0.75, 1, 1])
    k.add('black', new SphereGeometry(0.026, 16, 11), [0.1, 0.07, tz - 0.036])
    k.add('chrome', new CylinderGeometry(0.007, 0.007, 0.008, 8), [0.1, 0.096, tz - 0.036])
  }

  // Stripes (only when painted on) along the roof.
  for (const sd of SIDES) for (let z = 0.02; z > -0.38; z -= 0.045) k.add('stripe', box(0.036, 0.004, 0.046), [sd * 0.06, roof(z)[4][1] + 0.0135, z])
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
