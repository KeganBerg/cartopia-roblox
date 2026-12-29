import { BufferGeometry, CylinderGeometry, Float32BufferAttribute } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { cabin } from '../rollCars/kit'
import { SIDES, beacon, box, bumper, endWindow, grab, grille, handle, lamp, lightBar, plate, rbox, seam, shell, sideWindow, truckMirror } from './svckit'

// Velora Roads snowplow: an orange dump truck with a curved plough blade out front on two
// push arms, its edge rubber-lipped and its ends marked with tall guide poles; a square cab with an
// amber light bar and beacons, a dump body heaped with grit, and a spinner spreading it at the
// back. Our own drawing; the name is invented.

export const SNOWPLOW = { len: 1.6, wid: 0.82, wheel: 0.19 }

// The road salt: one lumpy heap filling the bed, highest in the middle and run down to its walls.
function heap(k: Kit, y0: number, w: number, z0: number, z1: number) {
  const nx = 14, nz = 14, at: number[] = []
  const p = (i: number, j: number) => {
    const u = (i / nx) * 2 - 1, v = (j / nz) * 2 - 1
    const rise = (1 - u * u) ** 0.8 * (1 - v * v) ** 0.8
    return [u * w, y0 + 0.022 + rise * (0.15 + 0.018 * Math.sin(i * 1.9 + j * 0.8) * Math.cos(j * 1.7 - i * 0.6)), z0 + ((v + 1) / 2) * (z1 - z0)]
  }
  for (let i = 0; i < nx; i++) for (let j = 0; j < nz; j++) {
    const a = p(i, j), b = p(i + 1, j), c = p(i + 1, j + 1), d = p(i, j + 1)
    at.push(...a, ...c, ...b, ...a, ...d, ...c)
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(at, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((at.length / 3) * 2).fill(0), 2))
  g.computeVertexNormals()
  k.add('salt', g)
}

export function snowplowGeo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = SNOWPLOW.wheel
  const wz = SNOWPLOW.len * 0.33
  const W = 0.41
  const fz = 0.8
  const tz = -0.8

  // Bonnet and cab.
  shell(k, 'paint', { z0: 0.5, z1: fz, w: 0.36, yb: 0.24, yt: 0.58, r: 0.04, wheels: [wz], rw: r })
  shell(k, 'paint', { z0: 0.12, z1: 0.52, w: 0.4, yb: 0.24, yt: 1.02, r: 0.035, wheels: [wz], rw: r })
  endWindow(k, 1, 0.52, 0.84, 0.66, 0.24)
  endWindow(k, -1, 0.12, 0.86, 0.5, 0.18)
  for (const sd of SIDES) {
    sideWindow(k, sd, 0.4, 0.32, 0.82, 0.3, 0.26)
    seam(k, sd, 0.4, 0.15, 0.4, 0.15, 0.98)
    seam(k, sd, 0.4, 0.49, 0.4, 0.49, 0.98)
    handle(k, sd, 0.4, 0.2, 0.62)
    truckMirror(k, sd, 0.4, 0.82, 0.5, 0.08, 0.16)
    k.add('black', rbox(0.06, 0.02, 0.16, 0.005), [sd * 0.42, 0.3, 0.32])
  }
  cabin(k, h, { seatY: 0.6, seatZ: 0.3, dashZ: 0.48, dashY: 0.68, x: 0.16 })
  lightBar(k, 1.02, 0.32, 0.7, ['amber', 'amber', 'lamp', 'amber', 'amber'])
  grille(k, 0.44, fz, 0.38, 0.14, 5)
  for (const sd of SIDES) lamp(k, 'lamp', 1, sd * 0.29, 0.5, fz, 0.07, 0.05)
  plate(k, 1, 0.32, fz)

  // The plough: push arms, then the blade curving forward at its top, a rubber lip, guide poles.
  for (const sd of SIDES) k.add('black', box(0.06, 0.06, 0.24), [sd * 0.2, 0.26, fz + 0.1])
  const bw = 1.04
  const bz = fz + 0.24
  const curve: [number, number, number][] = [[0.1, 0.0, 0.0], [0.2, 0.012, 0.25], [0.3, 0.035, 0.55], [0.4, 0.07, 0.85]]
  for (const [y, dz, tilt] of curve) k.add('stripe', rbox(bw, 0.11, 0.04, 0.012), [0, y + 0.02, bz + dz], [tilt, 0, 0])
  k.add('black', rbox(bw, 0.04, 0.05, 0.01), [0, 0.06, bz])
  k.add('dark', rbox(bw - 0.06, 0.3, 0.02, 0.01), [0, 0.26, bz - 0.04])
  for (const sd of SIDES) {
    k.add('black', box(0.03, 0.34, 0.1), [sd * (bw / 2), 0.26, bz + 0.02])
    k.add('stripe', new CylinderGeometry(0.008, 0.008, 0.4, 8), [sd * (bw / 2 - 0.02), 0.62, bz])
    for (const y of [0.5, 0.6, 0.7, 0.8]) k.add('tail', new CylinderGeometry(0.009, 0.009, 0.04, 8), [sd * (bw / 2 - 0.02), y, bz])
  }
  for (let i = 0; i < 5; i++) k.add('amber', box(0.08, 0.04, 0.004), [-0.4 + i * 0.2, 0.18, bz + 0.03], [0, 0, 0.6])

  // Dump body, heaped with grit, with ribs and a cab guard.
  const d0 = tz + 0.06
  const d1 = 0.08
  shell(k, 'paint', { z0: d0, z1: d1, w: W, yb: 0.42, yt: 0.84, r: 0.02 })
  k.add('dark', box(W * 2 - 0.06, 0.04, d1 - d0 - 0.06), [0, 0.83, (d0 + d1) / 2])
  heap(k, 0.82, W - 0.03, d0 + 0.03, d1 - 0.03)
  k.add('paint', rbox(W * 2, 0.16, 0.04, 0.01), [0, 0.92, d1 + 0.01])
  for (const sd of SIDES) for (let z = d0 + 0.1; z < d1; z += 0.18) k.add('paint', rbox(0.02, 0.42, 0.03, 0.006), [sd * (W + 0.008), 0.63, z])
  // Frame under it and the tank.
  for (const sd of SIDES) k.add('black', box(0.07, 0.08, 1.5), [sd * 0.23, 0.32, -0.05])
  k.add('dark', new CylinderGeometry(0.06, 0.06, 0.2, 14), [-0.34, 0.33, -0.05], [Math.PI / 2, 0, 0])

  // Back: the spreader (a chute and a spinner), tail lamps, beacons, a step.
  k.add('black', box(0.16, 0.18, 0.08), [0, 0.38, tz + 0.02])
  k.add('dark', new CylinderGeometry(0.1, 0.02, 0.08, 12), [0, 0.22, tz - 0.02])
  k.add('black', new CylinderGeometry(0.12, 0.12, 0.01, 12), [0, 0.17, tz - 0.02])
  for (const sd of SIDES) {
    lamp(k, 'tail', -1, sd * 0.33, 0.5, d0, 0.05, 0.08)
    lamp(k, 'amber', -1, sd * 0.33, 0.6, d0, 0.05, 0.04)
    beacon(k, sd * 0.33, 0.84, d0 + 0.04, 'amber')
    grab(k, [sd * 0.42, 0.62, d0 + 0.05], 0.3)
  }
  bumper(k, -1, d0, 0.3, W * 2, 'black', 0.05, 0.08)
  plate(k, -1, 0.4, d0 - 0.002)
}
