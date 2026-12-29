import { CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit } from '../CarModel'
import type { ExoticFit, ExoticHelpers } from '../exoticCars'
import { body, rr } from '../rollCars/kit'
import { SIDES, band, bumper, box, endBand, grab, handle, lamp, plate, rbox, seam, sideWindow, truckMirror, tube, wipers, type V3 } from './svckit'

// A race team's transporter (client/Raceway.transporter stands them in the paddock, at the hub's
// circuit and in the dragway's pits): a long-nosed three-axle tractor with a sleeper and a roof
// fairing, hauling a tall box trailer on three axles. Paint is the team's colour, stripe its second
// (Raceway repaints both and hangs the team's name on the box). 54 studs long, nose along +z.
// Our own drawing.

export const TRANSPORTER = { len: 6.818, wid: 0.74, wheel: 0.19 }

export function transporterGeo(k: Kit, _fit: ExoticFit, _h: ExoticHelpers) { rig(k, true) }
// The same tractor with a bare trailer for a shipping container (shared/Harbour.boxTruck lays it on).
export function boxrigGeo(k: Kit, _fit: ExoticFit, _h: ExoticHelpers) { rig(k, false) }

function rig(k: Kit, full: boolean) {
  const r = TRANSPORTER.wheel, fw = TRANSPORTER.len * 0.33
  const W = 0.43, C = 0.4
  const front = 2.66, back = -2.7, box0 = 1.38

  // ---- The tractor. Bonnet, tapering to a tall grille; round wings over the front wheels.
  const B = body(k, [
    rr(1.98, 0.37, 0.3, 0.86, 0.02, 0.09), rr(2.2, 0.35, 0.3, 0.845, 0.02, 0.09),
    rr(2.5, 0.3, 0.3, 0.8, 0.02, 0.09), rr(front - 0.06, 0.275, 0.3, 0.77, 0.03, 0.08), rr(front - 0.03, 0.255, 0.32, 0.745, 0.03, 0.07),
  ])
  k.add('chrome', rbox(0.014, 0.01, 0.5, 0.004), [0, 0.835, 2.34], [0.12, 0, 0])
  k.add('chrome', new SphereGeometry(0.018, 14, 8), [0, 0.8, 2.585], [0, 0, 0], [0.7, 1, 1.8])
  for (const sd of SIDES) {
    B.wall('black', rbox(0.004, 0.36, 0.004, 0.0015), sd, 2.06, 0.6, 0.002)
    for (let i = 0; i < 6; i++) B.wall('black', rbox(0.1, 0.012, 0.008, 0.003), sd, 2.36, 0.62 + i * 0.024, 0.002)
    B.wall('chrome', rbox(0.02, 0.05, 0.012, 0.004), sd, 2.08, 0.7, 0.004)
    const R = r * 1.2, t = 0.036, from = 0.06, to = Math.PI - 0.02, wide = 0.2
    const g = new TorusGeometry(R, t, 12, 30, to - from); g.rotateZ(from); g.rotateY(-Math.PI / 2)
    k.add('paint', g, [sd * 0.335, r, fw], [0, 0, 0], [wide / (2 * t), 1, 1])
    k.add('black', new CylinderGeometry(R * 0.98, R * 0.98, 0.02, 28), [sd * 0.235, r, fw], [0, 0, Math.PI / 2])
    // The wing runs on into a lamp pod at the front.
    k.add('paint', rbox(0.2, 0.15, 0.13, 0.03), [sd * 0.335, 0.335, 2.52])
    lamp(k, 'lamp', 1, sd * 0.345, 0.35, 2.583, 0.13, 0.075)
    lamp(k, 'amber', 1, sd * 0.345, 0.285, 2.583, 0.13, 0.02)
  }
  // The grille: a tall chrome shell round black mesh and upright bars.
  k.add('chrome', rbox(0.46, 0.44, 0.03, 0.045), [0, 0.53, front - 0.028])
  k.add('black', rbox(0.41, 0.39, 0.012, 0.03), [0, 0.53, front - 0.014])
  for (let i = -6; i <= 6; i++) k.add('chrome', rbox(0.009, 0.38, 0.008, 0.003), [i * 0.03, 0.53, front - 0.007])
  for (const y of [0.42, 0.64]) k.add('chrome', rbox(0.4, 0.01, 0.01, 0.003), [0, y, front - 0.004])
  k.add('stripe', rbox(0.1, 0.036, 0.012, 0.008), [0, 0.7, front - 0.002])
  bumper(k, 1, front - 0.04, 0.2, 0.86, 'chrome', 0.13, 0.08)
  for (const sd of SIDES) { k.add('black', rbox(0.1, 0.05, 0.012, 0.01), [sd * 0.24, 0.2, front + 0.03]); k.add('lamp', new SphereGeometry(0.019, 16, 6, 0, Math.PI * 2, 0, Math.PI / 2), [sd * 0.24, 0.2, front + 0.034], [Math.PI / 2, 0, 0], [1.6, 0.4, 1]) }
  plate(k, 1, 0.2, front + 0.03)

  // Cab and sleeper, the windscreen, the fairing up to the trailer's height.
  const z0 = 1.46, zw = 2.06, zt = 1.93
  body(k, [rr(z0, C, 0.27, 1.19, 0.02, 0.05), rr(zt - 0.02, C, 0.27, 1.19, 0.02, 0.05), rr(zt + 0.015, C, 0.27, 1.165, 0.02, 0.05), rr(zw, C, 0.27, 0.86, 0.02, 0.05)])
  const rake = Math.atan2(zw - zt - 0.015, 1.165 - 0.86), my = 1.012, mz = (zw + zt + 0.015) / 2
  const on = (o: number): [number, number] => [my + o * Math.sin(rake), mz + o * Math.cos(rake)]
  k.add('black', rbox(C * 2 - 0.045, 0.285, 0.012, 0.012), [0, ...on(0.001)], [-rake, 0, 0])
  k.add('glass', box(C * 2 - 0.075, 0.255, 0.006), [0, ...on(0.007)], [-rake, 0, 0])
  k.add('black', box(0.018, 0.27, 0.008), [0, ...on(0.009)], [-rake, 0, 0])
  wipers(k, mz, my, C * 2 - 0.08, 0.255, rake)
  k.add('stripe', rbox(C * 2 + 0.01, 0.022, 0.12, 0.009), [0, 1.166, 2.005], [0.24, 0, 0])
  for (let i = -2; i <= 2; i++) k.add('amber', rbox(0.04, 0.02, 0.03, 0.007), [i * 0.15, 1.202, 1.94])
  body(k, [rr(z0, C - 0.01, 1.12, 1.48, 0.02, 0.05), rr(1.62, C - 0.012, 1.12, 1.46, 0.02, 0.06), rr(1.78, C - 0.03, 1.12, 1.34, 0.02, 0.07), rr(1.88, C - 0.06, 1.12, 1.215, 0.02, 0.03)])
  for (const sd of SIDES) {
    sideWindow(k, sd, C, 1.84, 0.985, 0.2, 0.2)
    k.add('black', box(0.016, 0.2, 0.006), [sd * (C + 0.005), 0.985, 1.89])
    seam(k, sd, C, 1.975, 0.32, 1.975, 1.13); seam(k, sd, C, 1.715, 0.32, 1.715, 1.13); seam(k, sd, C, 1.715, 1.13, 1.975, 1.13)
    handle(k, sd, C, 1.75, 0.82)
    sideWindow(k, sd, C, 1.58, 1.0, 0.1, 0.13)
    truckMirror(k, sd, C, 0.99, 1.99, 0.07, 0.2)
    grab(k, [sd * (C + 0.018), 0.72, 1.69], 0.36)
    band(k, 'stripe', sd, C, z0 + 0.03, 2.03, 0.6, 0.66)
    // Polished tank and steps, the air cleaner, a tall stack behind the cab.
    k.add('chrome', new CylinderGeometry(0.105, 0.105, 0.44, 28), [sd * 0.315, 0.22, 1.72], [Math.PI / 2, 0, 0])
    for (const z of [1.58, 1.86]) k.add('black', new TorusGeometry(0.107, 0.006, 6, 30), [sd * 0.315, 0.22, z])
    for (const y of [0.17, 0.29]) k.add('black', rbox(0.05, 0.012, 0.2, 0.004), [sd * 0.415, y, 1.83])
    k.add('chrome', new CylinderGeometry(0.042, 0.042, 0.26, 22), [sd * 0.415, 0.72, 2.075])
    for (const y of [0.59, 0.85]) k.add('black', new CylinderGeometry(0.044, 0.044, 0.018, 22), [sd * 0.415, y, 2.075])
    k.add('chrome', new CylinderGeometry(0.036, 0.036, 1.02, 18), [sd * 0.36, 0.86, 1.425])
    k.add('black', new CylinderGeometry(0.041, 0.041, 0.34, 18), [sd * 0.36, 0.86, 1.425])
    k.add('chrome', new CylinderGeometry(0.03, 0.036, 0.12, 18), [sd * 0.36, 1.42, 1.418], [-0.22, 0, 0])
    k.add('chrome', new CylinderGeometry(0.02, 0.009, 0.16, 14), [sd * 0.14, 1.235, 1.96], [Math.PI / 2, 0, 0])
  }

  if (full) boxTrailer(k, W, back, box0); else bareTrailer(k, back, box0)

  // The coupling, air lines looping from cab to trailer, the tractor's frame and its wings.
  for (const sd of SIDES) k.add('black', rbox(0.05, 0.09, 2.0, 0.01), [sd * 0.17, 0.27, 1.6])
  k.add('black', new CylinderGeometry(0.2, 0.22, 0.05, 26), [0, 0.35, 1.08])
  if (!full) k.add('black', rbox(0.3, 0.03, 0.06, 0.006), [0, 0.3, 1.36])
  for (const [i, p] of (['tail', 'chrome', 'black'] as const).entries()) {
    // (To the box's front, or with no box on, down to their couplings on the frame.)
    const x = -0.1 + i * 0.1
    tube(k, p, (full ? [[x, 0.8, 1.46], [x, 0.62, 1.43], [x * 0.8, 0.72, 1.38]] : [[x, 0.8, 1.46], [x, 0.6, 1.41], [x * 0.8, 0.42, 1.37], [x * 0.8, 0.31, 1.36]]) as V3[], 0.008, 12, 6)
    k.add('dark', new CylinderGeometry(0.014, 0.014, 0.03, 10), [x, 0.8, 1.462], [Math.PI / 2, 0, 0])
  }

  // ---- The other axles: twins on the drive axles and the trailer.
  const tyre = (w: number) => { const h = w / 2; return new LatheGeometry([[0.62, 0.8], [0.78, 0.97], [0.9, 0.98], [0.975, 0.88], [1, 0.7], [1, 0.12], [0.955, 0.07], [0.955, -0.07], [1, -0.12], [1, -0.7], [0.975, -0.88], [0.9, -0.98], [0.78, -0.97], [0.62, -0.8]].map(([a, b]) => new Vector2(r * a, -h * b)), 24).rotateZ(Math.PI / 2) }
  for (const z of [1.28, 0.88, -1.37, -1.81]) {
    k.add('black', new CylinderGeometry(0.035, 0.035, 0.6, 12), [0, r, z], [0, 0, Math.PI / 2])
    for (const sd of SIDES) {
      k.add('black', tyre(0.2), [sd * 0.32, r, z])
      const x = sd * 0.402, turn: V3 = [0, 0, Math.PI / 2]
      k.add('chrome', new TorusGeometry(r * 0.64, 0.009, 6, 30), [x, r, z], [0, Math.PI / 2, 0])
      k.add('chrome', new CylinderGeometry(r * 0.63, r * 0.63, 0.05, 28), [x - sd * 0.04, r, z], turn)
      k.add('stripe', new CylinderGeometry(sd > 0 ? 0.028 : 0.036, sd > 0 ? 0.036 : 0.028, 0.05, 18), [x - sd * 0.004, r, z], turn)
      for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; k.add('black', new CylinderGeometry(0.0085, 0.0085, 0.006, 8), [x - sd * 0.013, r + Math.cos(a) * 0.078, z + Math.sin(a) * 0.078], turn) }
    }
  }
  for (const sd of SIDES) k.add('black', tyre(0.13), [sd * 0.2, r, -fw])
}

function boxTrailer(k: Kit, W: number, back: number, box0: number) {
  // ---- The trailer: a tall smooth box with rounded corner posts, rails and a sweep of the second colour.
  const y0 = 0.45, y1 = 1.42, mid = (back + box0) / 2, long = box0 - back
  k.add('paint', rbox(W * 2, y1 - y0, long, 0.03), [0, (y0 + y1) / 2, mid])
  k.add('chrome', rbox(W * 2 + 0.012, 0.022, long + 0.012, 0.008), [0, y1 - 0.004, mid]); k.add('chrome', rbox(W * 2 + 0.012, 0.03, long + 0.012, 0.008), [0, y0 + 0.012, mid])
  for (let i = 0; i < 9; i++) k.add('chrome', rbox(W * 2 - 0.05, 0.008, 0.02, 0.003), [0, y1 + 0.009, box0 - 0.25 - i * 0.44])
  k.add('black', rbox(0.4, 0.12, long - 0.1, 0.01), [0, 0.37, mid])
  k.add('dark', rbox(0.56, 0.4, 0.06, 0.02), [0, 1.0, box0 + 0.02])
  for (const sd of SIDES) {
    band(k, 'stripe', sd, W, back + 0.04, box0 - 0.04, 0.5, 0.6)
    band(k, 'stripe', sd, W, back + 0.04, box0 - 0.04, 0.62, 0.635)
    for (let i = 0; i < 4; i++) k.add('stripe', box(0.004, 0.72, 0.09 - i * 0.018), [sd * (W + 0.003), 0.99, -1.98 - i * 0.13], [0.42, 0, 0])
    for (const z of [back + 0.03, box0 - 0.03]) k.add('chrome', rbox(0.012, y1 - y0 - 0.02, 0.05, 0.005), [sd * W, (y0 + y1) / 2, z])
    for (let i = 0; i < 6; i++) { lamp(k, 'amber', 1, sd * (W + 0.002), 1.385, 1.2 - i * 0.74, 0.02, 0.014); lamp(k, 'amber', 1, sd * (W + 0.002), 0.462, 1.2 - i * 0.74, 0.02, 0.014) }
    // Lockers in the skirt, a side door with its step, the landing legs.
    k.add('paint', rbox(0.03, 0.25, 1.32, 0.012), [sd * (W - 0.022), 0.315, -0.42])
    for (let i = 0; i < 4; i++) { seam(k, sd, W - 0.007, -1.06 + i * 0.44, 0.205, -1.06 + i * 0.44, 0.43); if (i < 3) k.add('chrome', rbox(0.01, 0.022, 0.06, 0.004), [sd * (W - 0.002), 0.39, -0.84 + i * 0.44]) }
    k.add('chrome', rbox(0.036, 0.01, 1.32, 0.004), [sd * (W - 0.022), 0.19, -0.42])
    k.add('chrome', rbox(0.045, 0.36, 0.045, 0.006), [sd * 0.26, 0.24, 0.5]); k.add('black', rbox(0.1, 0.02, 0.1, 0.006), [sd * 0.26, 0.03, 0.5])
    // Back doors: seams, lock bars with their handles, hinges, lamps, mud flaps.
    const e = back
    for (const x of [0.09, 0.3]) {
      k.add('chrome', new CylinderGeometry(0.008, 0.008, 0.86, 8), [sd * x, 0.93, e - 0.014])
      for (const y of [0.56, 0.93, 1.3]) k.add('black', rbox(0.034, 0.03, 0.018, 0.005), [sd * x, y, e - 0.008])
      k.add('chrome', rbox(0.1, 0.018, 0.012, 0.005), [sd * (x + 0.04), 0.8, e - 0.024])
    }
    for (const y of [0.6, 0.82, 1.04, 1.26]) k.add('chrome', rbox(0.06, 0.022, 0.012, 0.004), [sd * 0.395, y, e - 0.004])
    for (const x of [0.24, 0.31, 0.38]) { k.add('black', new CylinderGeometry(0.032, 0.032, 0.014, 20), [sd * x, 0.36, e + 0.03], [Math.PI / 2, 0, 0]); k.add(x > 0.3 && x < 0.35 ? 'amber' : 'tail', new SphereGeometry(0.026, 18, 6, 0, Math.PI * 2, 0, Math.PI / 2), [sd * x, 0.36, e + 0.023], [-Math.PI / 2, 0, 0], [1, 0.35, 1]) }
    k.add('black', rbox(0.22, 0.24, 0.012, 0.004), [sd * 0.3, 0.17, -2.5]); k.add('chrome', rbox(0.22, 0.02, 0.014, 0.004), [sd * 0.3, 0.07, -2.5])
    k.add('black', rbox(0.22, 0.24, 0.012, 0.004), [sd * 0.3, 0.17, 0.66])
    for (const x of [-1, 0, 1]) lamp(k, 'tail', -1, sd * 0.36 + x * 0.03, 1.385, e, 0.018, 0.014)
  }
  k.add('black', box(0.005, 0.86, 0.004), [0, 0.93, back - 0.001])
  endBand(k, 'stripe', -1, back, -0.4, 0.4, 0.5, 0.6)
  k.add('black', rbox(0.84, 0.11, 0.04, 0.01), [0, 0.36, back + 0.055])
  k.add('chrome', rbox(0.8, 0.05, 0.05, 0.012), [0, 0.18, back + 0.04])
  for (const sd of SIDES) k.add('black', rbox(0.04, 0.16, 0.04, 0.006), [sd * 0.24, 0.26, back + 0.05])
  plate(k, -1, 0.36, back + 0.034)
}

// A skeleton trailer: two rails, cross-members, a lock at each corner, lamps and flaps at the back.
function bareTrailer(k: Kit, back: number, box0: number) {
  const mid = (back + box0) / 2, long = box0 - back
  for (const sd of SIDES) {
    k.add('dark', rbox(0.05, 0.1, long, 0.008), [sd * 0.2, 0.41, mid])
    for (const z of [back + 0.05, back + 2.05, box0 - 0.05]) { k.add('chrome', rbox(0.07, 0.03, 0.07, 0.008), [sd * 0.38, 0.465, z]); k.add('amber', rbox(0.008, 0.02, 0.05, 0.003), [sd * 0.418, 0.42, z]) }
    k.add('chrome', rbox(0.045, 0.36, 0.045, 0.006), [sd * 0.26, 0.24, 0.5]); k.add('black', rbox(0.1, 0.02, 0.1, 0.006), [sd * 0.26, 0.03, 0.5])
    k.add('black', rbox(0.22, 0.24, 0.012, 0.004), [sd * 0.3, 0.2, -2.5])
    k.add('black', rbox(0.16, 0.05, 0.02, 0.006), [sd * 0.31, 0.36, back - 0.004])
    for (const x of [0.26, 0.31, 0.36]) k.add(x === 0.31 ? 'amber' : 'tail', new SphereGeometry(0.02, 16, 6, 0, Math.PI * 2, 0, Math.PI / 2), [sd * x, 0.36, back - 0.013], [-Math.PI / 2, 0, 0], [1, 0.4, 1])
    k.add('chrome', rbox(0.01, 0.05, 1.3, 0.004), [sd * 0.4, 0.3, -0.42]); for (const z of [-1, -0.42, 0.16]) k.add('chrome', rbox(0.01, 0.12, 0.02, 0.003), [sd * 0.395, 0.36, z])
  }
  for (let i = 0; i < 9; i++) k.add('dark', rbox(0.82, 0.05, 0.05, 0.008), [0, 0.425, box0 - 0.05 - (i * (long - 0.1)) / 8])
  k.add('black', rbox(0.84, 0.05, 0.04, 0.01), [0, 0.22, back + 0.03])
  for (const sd of SIDES) k.add('black', rbox(0.04, 0.16, 0.04, 0.006), [sd * 0.24, 0.3, back + 0.05])
  plate(k, -1, 0.36, back)
}
