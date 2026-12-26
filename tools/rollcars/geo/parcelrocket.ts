import { CylinderGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { body, brakes, cabin, canopy, rr, tube, wells } from './kit'
import { SIDES, box, bumper, grille, lamp, plate, rbox } from '../serviceCars/svckit'

// Parcel Rocket: the courier shifts' rank 10 prize (Roblox only), a parcel van built to fly. A
// short-nosed panel van dropped low on wide black arches: a raked screen, a tall cargo box with
// twin back doors, a white swoosh down each side ending in red and amber rocket flames, a cardboard
// parcel badge with its tape, a roof spoiler, a front splitter with a slim lamp bar, side pipes
// and tall tail lamps. Our own drawing; the name is invented.

export const PARCELROCKET = { len: 1.34, wid: 0.8, wheel: 0.155 }

export function parcelrocketGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PARCELROCKET.wheel
  const wz = PARCELROCKET.len * 0.33
  const fz = 0.67
  const tz = -0.67
  const top = 0.66

  // Body: the tall cargo box at the back, stepping down to the cab's belt, a short sloped nose.
  const S = body(k, [
    rr(tz, 0.37, 0.15, top - 0.01, 0.05, 0.06),
    rr(tz + 0.03, 0.395, 0.13, top, 0.05, 0.06),
    rr(-0.4, 0.4, 0.12, top, 0.04, 0.06),
    rr(0.0, 0.4, 0.12, top, 0.04, 0.06),
    rr(0.13, 0.4, 0.12, top, 0.04, 0.06),
    rr(0.16, 0.4, 0.12, 0.42, 0.04, 0.03),
    rr(0.4, 0.395, 0.12, 0.41, 0.04, 0.04),
    rr(fz - 0.06, 0.38, 0.13, 0.37, 0.05, 0.06),
    rr(fz, 0.34, 0.15, 0.31, 0.05, 0.05),
  ])
  const at = wells(k, S, wz, r)
  brakes(k, h, at, wz, r)

  // The cab's glass: from the cargo box's front edge, a flat roof run, then a raked screen down
  // to the short bonnet.
  const glass = new Loft([
    glassRing(0.15, 0.38, 0.415, 0.36, top - 0.005, true),
    glassRing(0.22, 0.382, 0.415, 0.36, top - 0.008, true),
    glassRing(0.3, 0.382, 0.415, 0.355, 0.63, true),
    glassRing(0.38, 0.38, 0.41, 0.35, 0.56, true),
    glassRing(0.45, 0.375, 0.405, 0.35, 0.48, true),
    glassRing(0.5, 0.37, 0.4, 0.352, 0.43, true),
  ].reverse(), 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.3, 0.15], pillar: [0.5, 0.3], belt: [0.49, 0.16] })
  cabin(k, h, { seatY: 0.41, seatZ: 0.24, dashZ: 0.43, dashY: 0.43, x: 0.15, back: 0.13 })

  // Roof: a spoiler over the back doors, a slim amber light bar over the screen.
  if (!fit.spoiler) {
    k.add('black', rbox(0.72, 0.022, 0.09, 0.008), [0, top + 0.014, tz + 0.05], [-0.18, 0, 0])
  }
  // A gloss black roof panel over the cargo box (the racing look).
  k.add('black', rbox(0.7, 0.008, 0.72, 0.004), [0, top + 0.002, -0.27])
  k.add('black', rbox(0.34, 0.02, 0.05, 0.006), [0, top + 0.01, 0.2])
  for (let i = 0; i < 4; i++) k.add('amber', rbox(0.07, 0.014, 0.04, 0.004), [-0.12 + i * 0.08, top + 0.024, 0.2])

  // Sides: the white swoosh ending in rocket flames, the parcel badge, door seams, handles, pipes.
  for (const sd of SIDES) {
    const swoosh: [number, number][] = [[-0.56, 0.05], [0.05, 0.08], [0.1, 0.06], [0.12, 0.02], [0.05, 0.0], [-0.56, -0.02]]
    S.wall('cream', poly(swoosh.map(([z, y]) => [-z, y])), sd, 0, 0.42, 0.003)
    const flame = (part: 'tail' | 'amber', len: number, hh: number, y: number, out: number) => {
      const pts: [number, number][] = [[0, hh], [len * 0.5, hh * 0.6], [len, 0], [len * 0.5, -hh * 0.6], [0, -hh]]
      S.wall(part, poly(pts.map(([z, yy]) => [z, yy])), sd, -0.56, y, out)
    }
    flame('tail', 0.16, 0.05, 0.45, 0.004)
    flame('amber', 0.1, 0.03, 0.45, 0.005)
    // The parcel badge: a cardboard box with a tape cross, over the swoosh's front.
    S.wall('cream', rbox(0.17, 0.13, 0.002, 0.02), sd, -0.08, 0.56, 0.004)
    S.wall('waffle', plane(0.12, 0.09), sd, -0.08, 0.555, 0.006)
    S.wall('dark', plane(0.12, 0.012), sd, -0.08, 0.555, 0.007)
    S.wall('dark', plane(0.014, 0.09), sd, -0.08, 0.555, 0.007)
    // A black sill all along the bottom, between the arches.
    S.wall('black', plane(wz * 2 - r * 2.7, 0.06), sd, 0, 0.17, 0.004)
    for (const z of [0.14, 0.48]) S.wall('dark', plane(0.004, 0.26), sd, z, 0.29, 0.004)
    S.wall('black', rbox(0.045, 0.012, 0.006, 0.003), sd, 0.2, 0.39, 0.004)
    k.add('black', rbox(0.05, 0.04, 0.03, 0.01), [sd * 0.42, 0.47, 0.47])
    if (!fit.kit) k.add('black', rbox(0.024, 0.04, wz * 2 - r * 2.6, 0.006), [sd * 0.405, 0.14, 0])
    if (!fit.exhaust) {
      k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [sd * 0.41, 0.12, -0.16], [0, 0, Math.PI / 2])
      k.add('black', new CylinderGeometry(0.011, 0.011, 0.002, 14), [sd * 0.436, 0.12, -0.16], [0, 0, Math.PI / 2])
    }
  }
  // Wide black arches over each wheel.
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    tube(k, 'black', Array.from({ length: 9 }, (_, i) => {
      const a = Math.PI * (i / 8)
      return [sd * 0.405, 0.15 + Math.sin(a) * r * 1.22, zz + Math.cos(a) * r * 1.22] as [number, number, number]
    }), 0.018, 16, 6)
  }

  // Face: a slim black grille, wrap-round lamps, a lamp bar in the splitter, plate.
  grille(k, 0.25, fz, 0.32, 0.05, 4, 'black')
  for (const sd of SIDES) {
    lamp(k, 'lamp', 1, sd * 0.235, 0.285, fz + 0.004, 0.15, 0.045)
    lamp(k, 'amber', 1, sd * 0.285, 0.248, fz + 0.004, 0.04, 0.014)
  }
  if (!fit.kit) {
    bumper(k, 1, fz, 0.18, 0.72, 'black', 0.07, 0.06)
    k.add('black', rbox(0.74, 0.012, 0.08, 0.004), [0, 0.13, fz + 0.01])
    k.add('lamp', box(0.4, 0.01, 0.004), [0, 0.175, fz + 0.05])
  }
  plate(k, 1, 0.2, fz + 0.05)

  // Back: twin doors with a seam and handles, tall tail lamps, a step bumper, plate.
  k.add('dark', box(0.004, 0.44, 0.004), [0, 0.39, tz - 0.003])
  for (const sd of SIDES) {
    k.add('black', rbox(0.05, 0.012, 0.006, 0.003), [sd * 0.05, 0.38, tz - 0.004])
    lamp(k, 'tail', -1, sd * 0.33, 0.42, tz, 0.05, 0.2)
    lamp(k, 'lamp', -1, sd * 0.33, 0.28, tz, 0.05, 0.04)
  }
  if (!fit.kit) bumper(k, -1, tz, 0.18, 0.72, 'black', 0.07, 0.07)
  plate(k, -1, 0.25, tz + 0.004)
}
