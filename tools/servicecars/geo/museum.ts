import { CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { disc, plane, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { beam, body, rr } from '../rollCars/kit'
import { SIDES, box, rbox, tube, type V3 } from './svckit'

// Old Number One, the Velora Motor Museum's 1934 fire engine (shared/MotorNight, the Ring Gallery's
// chase): an open cab behind a long bonnet, a brass bell and searchlight, a boiler of polished brass
// amidships, ladders down both sides, a hose reel on the tail and round red wings over white-walled
// wheels. Our own drawing.

export const FIRE34 = { len: 1.72, wid: 0.78, wheel: 0.165 }

const BRASS: Part = 'waffle'

export function fire34Geo(k: Kit, _fit: ExoticFit, h: ExoticHelpers) {
  const r = FIRE34.wheel
  const wz = FIRE34.len * 0.33
  const fz = 0.86
  const tz = -0.9
  const wx = FIRE34.wid / 2 - 0.02

  // The frame, then the bonnet: narrow, crowned and long.
  for (const sd of SIDES) k.add('black', rbox(0.05, 0.06, fz - tz - 0.1, 0.01), [sd * 0.17, 0.19, (fz + tz) / 2])
  const B = body(k, [
    rr(0.26, 0.262, 0.2, 0.5, 0.02, 0.1),
    rr(0.4, 0.244, 0.2, 0.498, 0.02, 0.1),
    rr(0.62, 0.208, 0.2, 0.49, 0.02, 0.098),
    rr(0.8, 0.18, 0.2, 0.482, 0.02, 0.092),
    rr(fz - 0.02, 0.172, 0.2, 0.478, 0.02, 0.09),
  ])
  k.add(BRASS, rbox(0.01, 0.007, 0.54, 0.003), [0, B.y(0, 0.55) + 0.003, 0.55], [0.034, 0, 0])
  for (const sd of SIDES) {
    for (let i = 0; i < 9; i++) B.wall('black', rbox(0.011, 0.13, 0.006, 0.003), sd, 0.72 - i * 0.042, 0.33, 0.002, -0.12)
    B.wall(BRASS, rbox(0.42, 0.007, 0.006, 0.002), sd, 0.55, 0.415, 0.002)
  }
  // The radiator: a tall brass shell round black slats, its cap on top.
  k.add(BRASS, rbox(0.37, 0.33, 0.05, 0.075), [0, 0.335, fz])
  k.add('black', rbox(0.3, 0.26, 0.012, 0.055), [0, 0.328, fz + 0.022])
  for (let i = -5; i <= 5; i++) k.add('chrome', new CylinderGeometry(0.0042, 0.0042, 0.246 - Math.abs(i) * 0.005, 7), [i * 0.025, 0.328, fz + 0.03])
  k.add(BRASS, new CylinderGeometry(0.021, 0.026, 0.03, 16), [0, 0.51, fz])
  k.add(BRASS, new SphereGeometry(0.02, 14, 10), [0, 0.532, fz])

  // Wings: round, red, with a brass bead, and running boards between them.
  const wing = (z: number, w: number, from: number, to: number) => {
    const R = r * 1.17, t = r * 0.28
    for (const sd of SIDES) {
      const g = new TorusGeometry(R, t, 10, 26, to - from)
      g.rotateZ(from)
      g.rotateY(-Math.PI / 2)
      k.add('paint', g, [sd * wx, r, z], [0, 0, 0], [w / (2 * t), 1, 1])
      const lip = new TorusGeometry(R + t * 0.2, 0.0055, 5, 30, to - from)
      lip.rotateZ(from)
      lip.rotateY(-Math.PI / 2)
      k.add(BRASS, lip, [sd * (wx + w * 0.49), r, z])
      k.add('black', new CylinderGeometry(R * 0.98, R * 0.98, 0.02, 26), [sd * (wx - w / 2 + 0.02), r, z], [0, 0, Math.PI / 2])
      for (const a of [from, to]) k.add('paint', new SphereGeometry(t, 12, 8), [sd * wx, r + Math.sin(a) * R, z + Math.cos(a) * R], [0, 0, 0], [w / (2 * t), 1, 1])
    }
  }
  wing(wz, 0.17, -0.1, Math.PI - 0.12)
  wing(-wz, 0.17, 0.08, Math.PI + 0.06)
  for (const sd of SIDES) {
    k.add('black', rbox(0.15, 0.022, 0.72, 0.008), [sd * 0.355, 0.15, 0.0])
    k.add(BRASS, rbox(0.008, 0.026, 0.72, 0.003), [sd * 0.432, 0.15, 0.0])
    for (let i = 0; i < 4; i++) k.add('chrome', box(0.008, 0.004, 0.68), [sd * (0.31 + i * 0.03), 0.163, 0.0])
    // On the board: a brass extinguisher in its bracket.
    k.add(BRASS, new CylinderGeometry(0.031, 0.031, 0.15, 18), [sd * 0.36, 0.24, 0.27])
    k.add(BRASS, new SphereGeometry(0.031, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.36, 0.315, 0.27])
    k.add('black', new CylinderGeometry(0.007, 0.007, 0.04, 8), [sd * 0.36, 0.352, 0.27])
    k.add('black', new TorusGeometry(0.032, 0.004, 5, 18), [sd * 0.36, 0.25, 0.27], [Math.PI / 2, 0, 0])
  }

  // The open cab: a cowl, a low windscreen in a brass frame, cut-down doors and one leather bench.
  const C = body(k, [
    rr(0.3, 0.262, 0.17, 0.505, 0.02, 0.09),
    rr(0.22, 0.292, 0.17, 0.52, 0.02, 0.08),
    rr(0.19, 0.296, 0.17, 0.52, 0.02, 0.07),
  ])
  void C
  k.add('black', box(0.52, 0.02, 0.36), [0, 0.215, 0.03])
  for (const sd of SIDES) {
    k.add('paint', rbox(0.03, 0.2, 0.36, 0.012), [sd * 0.286, 0.27, 0.03])
    k.add('black', rbox(0.036, 0.022, 0.34, 0.009), [sd * 0.286, 0.375, 0.03])
    k.add(BRASS, rbox(0.012, 0.012, 0.05, 0.004), [sd * 0.306, 0.33, -0.04])
    k.add(BRASS, new CylinderGeometry(0.0065, 0.0065, 0.2, 8), [sd * 0.262, 0.6, 0.185], [-0.16, 0, 0])
  }
  k.add(BRASS, rbox(0.54, 0.012, 0.012, 0.004), [0, 0.698, 0.169], [-0.16, 0, 0])
  k.add(BRASS, rbox(0.54, 0.01, 0.012, 0.004), [0, 0.512, 0.199], [-0.16, 0, 0])
  k.add('glass', box(0.514, 0.178, 0.004), [0, 0.605, 0.184], [-0.16, 0, 0])
  k.add('dash', rbox(0.5, 0.06, 0.05, 0.016), [0, 0.475, 0.155])
  for (const x of [-0.07, 0, 0.07]) {
    k.add(BRASS, new TorusGeometry(0.02, 0.0035, 5, 16), [x, 0.478, 0.127], [-0.1, 0, 0])
    k.add('cream', disc(0.018, 14), [x, 0.478, 0.1275], [-0.1, Math.PI, 0])
  }
  h.steering(k, 0.13, 0.5, 0.075)
  k.add('seat', rbox(0.5, 0.07, 0.17, 0.024), [0, 0.32, -0.06])
  k.add('seat', rbox(0.5, 0.19, 0.045, 0.02), [0, 0.43, -0.145], [-0.1, 0, 0])
  for (let i = -3; i <= 3; i++) k.add('dark', box(0.0035, 0.16, 0.004), [i * 0.066, 0.432, -0.1205], [-0.1, 0, 0])

  // The body behind: high sides with a brass rail, lockers, and a deck.
  const w = 0.29
  const T = body(k, [
    rr(-0.17, w, 0.17, 0.5, 0.02, 0.03),
    rr(-0.2, w + 0.006, 0.17, 0.51, 0.02, 0.035),
    rr(-0.55, w + 0.006, 0.17, 0.51, 0.02, 0.035),
    rr(tz + 0.03, w + 0.004, 0.18, 0.5, 0.03, 0.05),
    rr(tz, w - 0.02, 0.2, 0.47, 0.04, 0.06),
  ])
  k.add('black', rbox(0.5, 0.012, 0.62, 0.005), [0, 0.512, -0.53])
  for (const sd of SIDES) {
    T.wall('dark', plane(0.24, 0.004), sd, -0.3, 0.42, 0.003)
    T.wall('dark', plane(0.004, 0.17), sd, -0.3, 0.335, 0.003)
    for (const z of [-0.265, -0.335]) T.wall(BRASS, rbox(0.02, 0.012, 0.012, 0.004), sd, z, 0.36, 0.004)
    T.wall(BRASS, rbox(0.62, 0.009, 0.006, 0.003), sd, -0.52, 0.455, 0.003)
    // A gold "1" in a roundel by the lockers.
    T.wall(BRASS, disc(0.05, 28), sd, -0.8, 0.39, 0.004)
    T.wall('cream', disc(0.044, 28), sd, -0.8, 0.39, 0.0055)
    k.add('black', box(0.012, 0.05, 0.002), [sd * (T.side(-0.8) + 0.0075), 0.39, -0.8], [0, (sd * Math.PI) / 2, 0])
    // The ladder on its two brackets, long enough to reach past the cab.
    const x = sd * 0.335
    for (const y of [0.545, 0.645]) k.add('wood', rbox(0.02, 0.026, 0.86, 0.007), [x, y, -0.42])
    for (let i = 0; i < 11; i++) k.add('wood', new CylinderGeometry(0.0085, 0.0085, 0.1, 8), [x, 0.595, -0.02 - i * 0.08])
    for (const z of [-0.2, -0.68]) {
      k.add(BRASS, rbox(0.012, 0.16, 0.022, 0.004), [sd * 0.319, 0.575, z])
      k.add(BRASS, rbox(0.05, 0.012, 0.022, 0.004), [sd * 0.325, 0.5, z])
      k.add(BRASS, new SphereGeometry(0.011, 10, 8), [sd * 0.319, 0.662, z])
    }
    // Grab poles at the back step.
    tube(k, BRASS, [[sd * 0.25, 0.47, tz + 0.02], [sd * 0.27, 0.52, tz - 0.03], [sd * 0.27, 0.36, tz - 0.05], [sd * 0.27, 0.22, tz - 0.03], [sd * 0.25, 0.2, tz + 0.01]], 0.0065, 22, 7)
  }

  // Amidships: the boiler, polished brass, with its dome, gauge and riveted bands.
  const boiler = [[0.001, 0], [0.135, 0], [0.14, 0.015], [0.132, 0.03], [0.128, 0.13], [0.122, 0.2], [0.132, 0.205], [0.132, 0.22], [0.118, 0.228], [0.09, 0.262], [0.05, 0.28], [0.001, 0.284]].map(([a, b]) => new Vector2(a, b))
  k.add(BRASS, new LatheGeometry(boiler, 28), [0, 0.515, -0.38])
  k.add('black', new CylinderGeometry(0.034, 0.03, 0.06, 16), [0, 0.82, -0.38])
  k.add(BRASS, new TorusGeometry(0.035, 0.006, 6, 18), [0, 0.85, -0.38], [Math.PI / 2, 0, 0])
  for (const y of [0.545, 0.712]) k.add('chrome', new TorusGeometry(0.131, 0.0045, 5, 30), [0, y, -0.38], [Math.PI / 2, 0, 0])
  k.add(BRASS, new TorusGeometry(0.036, 0.006, 6, 20), [0, 0.63, -0.512])
  k.add('cream', disc(0.034, 20), [0, 0.63, -0.514], [0, Math.PI, 0])
  k.add('black', box(0.005, 0.028, 0.002), [0.006, 0.636, -0.5155], [0, 0, -0.5])

  // The hose reel on the deck behind it: flat canvas hose wound between two red wheels.
  const rz = -0.7, ry = 0.625
  k.add('cream', new CylinderGeometry(0.088, 0.088, 0.27, 26), [0, ry, rz], [0, 0, Math.PI / 2])
  for (let i = -4; i <= 4; i++) k.add('cream', new TorusGeometry(0.087, 0.0125, 7, 24), [i * 0.029, ry, rz], [0, Math.PI / 2, 0])
  for (const sd of SIDES) {
    k.add('paint', new TorusGeometry(0.112, 0.01, 7, 28), [sd * 0.148, ry, rz], [0, Math.PI / 2, 0])
    for (let i = 0; i < 3; i++) k.add('paint', rbox(0.01, 0.216, 0.014, 0.004), [sd * 0.148, ry, rz], [(i * Math.PI) / 3, 0, 0])
    k.add(BRASS, new CylinderGeometry(0.018, 0.018, 0.03, 14), [sd * 0.155, ry, rz], [0, 0, Math.PI / 2])
    for (const d of [-0.07, 0.07]) beam(k, 'black', [sd * 0.176, 0.515, rz + d], [sd * 0.172, ry, rz], 0.012)
  }
  // The nozzle, hung off the reel over the tail.
  tube(k, 'cream', [[0.1, ry - 0.07, rz - 0.06], [0.1, 0.545, rz - 0.13], [0.1, 0.5, tz - 0.012], [0.1, 0.42, tz - 0.022]], 0.0125, 18, 8)
  k.add(BRASS, new CylinderGeometry(0.018, 0.009, 0.11, 14), [0.1, 0.37, tz - 0.024])

  // The tail: a spare hose coiled on its hook, lamps, a brass-edged step.
  k.add('cream', new TorusGeometry(0.072, 0.02, 9, 28), [-0.04, 0.345, tz - 0.016])
  k.add('cream', new TorusGeometry(0.046, 0.014, 8, 24), [-0.04, 0.345, tz - 0.018])
  k.add(BRASS, rbox(0.02, 0.05, 0.03, 0.006), [-0.04, 0.42, tz - 0.02])
  for (const sd of SIDES) {
    k.add(BRASS, new CylinderGeometry(0.036, 0.03, 0.03, 20), [sd * 0.2, 0.27, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.03, 16, 8), [sd * 0.2, 0.27, tz - 0.024], [0, 0, 0], [1, 1, 0.55])
  }
  k.add('black', rbox(0.62, 0.022, 0.13, 0.008), [0, 0.15, tz - 0.05])
  k.add(BRASS, rbox(0.62, 0.028, 0.01, 0.004), [0, 0.15, tz - 0.116])

  // Up front: big brass headlamps, the bell on its yoke, a siren and a searchlight on the cowl.
  const lampOn = (x: number, y: number, z: number, R: number) => {
    const shell = [[0.001, -R * 1.05], [R * 0.45, -R], [R * 0.82, -R * 0.72], [R, -R * 0.2], [R, 0]].map(([a, b]) => new Vector2(a, b))
    const g = new LatheGeometry(shell, 22)
    g.rotateX(Math.PI / 2)
    k.add(BRASS, g, [x, y, z])
    k.add(BRASS, new TorusGeometry(R, R * 0.12, 7, 26), [x, y, z])
    k.add('lamp', disc(R * 0.95, 24), [x, y, z + 0.003])
  }
  for (const sd of SIDES) {
    lampOn(sd * 0.262, 0.42, fz + 0.03, 0.058)
    k.add(BRASS, new CylinderGeometry(0.009, 0.009, 0.1, 10), [sd * 0.262, 0.33, fz])
    beam(k, BRASS, [sd * 0.262, 0.3, fz], [sd * 0.17, 0.3, fz], 0.014)
  }
  k.add(BRASS, rbox(0.1, 0.012, 0.03, 0.005), [-0.1, 0.528, 0.24])
  for (const a of [-1, 1]) k.add(BRASS, new CylinderGeometry(0.005, 0.006, 0.14, 8), [-0.1 + a * 0.058, 0.6, 0.24])
  k.add(BRASS, new CylinderGeometry(0.005, 0.005, 0.12, 8), [-0.1, 0.67, 0.24], [0, 0, Math.PI / 2])
  const bell = [[0.001, 0.075], [0.022, 0.072], [0.031, 0.055], [0.034, 0.025], [0.044, 0.006], [0.05, 0]].map(([a, b]) => new Vector2(a, b))
  k.add(BRASS, new LatheGeometry(bell, 22), [-0.1, 0.594, 0.24])
  k.add('black', disc(0.047, 20), [-0.1, 0.5955, 0.24], [Math.PI / 2, 0, 0])
  k.add('black', new SphereGeometry(0.011, 10, 8), [-0.1, 0.588, 0.24])
  k.add(BRASS, new CylinderGeometry(0.008, 0.01, 0.06, 10), [0.17, 0.545, 0.26])
  lampOn(0.17, 0.6, 0.285, 0.042)
  const horn: V3[] = [[0.3, 0.45, 0.16], [0.325, 0.5, 0.18], [0.33, 0.51, 0.24]]
  tube(k, BRASS, horn, 0.0075, 14, 7)
  k.add(BRASS, new CylinderGeometry(0.038, 0.009, 0.08, 18), [0.33, 0.512, 0.28], [Math.PI / 2, 0, 0])
  k.add('black', disc(0.033, 18), [0.33, 0.512, 0.3195])

  // Front bumper: one brass bar on two irons.
  tube(k, BRASS, [[-0.36, 0.17, fz + 0.02], [-0.3, 0.17, fz + 0.075], [0, 0.17, fz + 0.09], [0.3, 0.17, fz + 0.075], [0.36, 0.17, fz + 0.02]], 0.0145, 28, 9)
  for (const sd of SIDES) k.add('black', box(0.026, 0.03, 0.1), [sd * 0.17, 0.175, fz + 0.035])
}
