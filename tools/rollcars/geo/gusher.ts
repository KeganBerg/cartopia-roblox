import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, beam, cabin, rbox, roundLamp, rr, tube, wellX, type V3 } from './kit'

// The Gusher: Gus's old Meridian Water Works service truck, the prize at the end of the Keeper's
// Pipes (Roblox only, shared/GusPipes, Kegan's pick 2026-12-21). A round-shouldered fifties
// utility truck he kept running in its bay under the city for thirty years and souped up: a
// rounded cab with a split windscreen and a roof beacon, a long bonnet with a tall chrome grille
// and a blower poking through it, chrome stacks behind the cab, and on the back a utility body
// with tool lockers down each side carrying a riveted water tank with a big red valve wheel on
// top, a hose reel and a ladder on the rack. Our own drawing; the name is invented.

export const GUSHER = { len: 1.62, wid: 0.84, wheel: 0.17 }

const RED: Part = 'tail'

export function gusherGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = GUSHER.wheel
  const wz = GUSHER.len * 0.33
  const fz = 0.8
  const tz = -0.81
  const cz0 = 0.13 // the cab's front (the bonnet's back)
  const cz1 = -0.24 // the cab's back
  const W = 0.42

  // ---- The bonnet and front wings: one round-shouldered loft, low at the nose.
  const nose = new Loft([
    bodyRing(fz, 0.34, 0.15, 0.27, 0.32, 0.17, 0.36, true),
    bodyRing(0.76, 0.39, 0.13, 0.32, 0.39, 0.2, 0.42, true),
    bodyRing(0.68, 0.415, 0.12, 0.35, 0.43, 0.21, 0.46, true),
    bodyRing(0.52, W, 0.12, 0.36, 0.445, 0.215, 0.485, true),
    bodyRing(0.34, W, 0.12, 0.36, 0.45, 0.22, 0.5, true),
    bodyRing(cz0 + 0.02, W, 0.12, 0.36, 0.455, 0.23, 0.515, true),
  ], 5)
  k.add('paint', nose.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, nose, 5, 3)
  const R = r * 1.2
  flatWell(k, S, wz, r - 0.004, R, r, wellX(S, wz, R))

  // The grille: a tall chrome surround with upright bars, a badge over it.
  const gy = 0.31
  k.add('chrome', rbox(0.3, 0.2, 0.03, 0.03), [0, gy, fz + 0.002])
  k.add('black', box(0.25, 0.15, 0.012), [0, gy, fz + 0.012])
  for (let i = 0; i < 9; i++) k.add('chrome', box(0.012, 0.15, 0.016), [-0.12 + i * 0.03, gy, fz + 0.016])
  k.add('chrome', rbox(0.27, 0.014, 0.02, 0.006), [0, gy + 0.03, fz + 0.022])
  k.add('dark', new SphereGeometry(0.03, 14, 10), [0, gy + 0.125, fz - 0.01], [0, 0, 0], [1.4, 0.6, 0.6])
  k.add('chrome', new TorusGeometry(0.026, 0.006, 6, 16), [0, gy + 0.125, fz + 0.006], [0, 0, 0], [1.4, 1, 1])
  // Round lamps in the wings' noses, amber parking lamps under them, a chrome bar bumper.
  for (const sd of SIDES) {
    // (On the nose's flat front face, a chrome bucket standing out from it.)
    k.add('chrome', new CylinderGeometry(0.056, 0.05, 0.03, 18), [sd * 0.255, 0.3, fz + 0.012], [Math.PI / 2, 0, 0])
    roundLamp(k, sd * 0.255, 0.3, fz + 0.03, 0.046, 1)
    roundLamp(k, sd * 0.255, 0.215, fz + 0.004, 0.018, 1, 'amber')
  }
  k.add('chrome', rbox(0.84, 0.06, 0.05, 0.02), [0, 0.17, fz + 0.035])
  for (const sd of SIDES) k.add('chrome', rbox(0.035, 0.1, 0.05, 0.012), [sd * 0.17, 0.2, fz + 0.055])
  k.add('black', box(0.13, 0.045, 0.004), [0, 0.17, fz + 0.062])
  k.add('chrome', box(0.12, 0.036, 0.004), [0, 0.17, fz + 0.064])
  // A crease of chrome down each wing.
  for (const sd of SIDES) beam(k, 'chrome', [sd * (W + 0.001), 0.34, 0.7], [sd * (W + 0.001), 0.34, cz0 + 0.04], 0.008, 0.006)

  // The blower through the bonnet: a polished case, belt drive at its front, twin scoops.
  if (!fit.hood) {
    const by = S.y(0, 0.4)
    k.add('chrome', rbox(0.17, 0.08, 0.24, 0.02), [0, by + 0.04, 0.4])
    for (let i = 0; i < 6; i++) k.add('dark', box(0.172, 0.006, 0.01), [0, by + 0.04, 0.3 + i * 0.04])
    k.add('black', rbox(0.12, 0.06, 0.012, 0.01), [0, by + 0.03, 0.525])
    k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.014, 14), [0, by + 0.05, 0.534], [Math.PI / 2, 0, 0])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.06, 0.05, 0.1, 0.012), [sd * 0.04, by + 0.105, 0.42])
      k.add('black', box(0.046, 0.034, 0.004), [sd * 0.04, by + 0.108, 0.472])
      for (const dy of [-0.008, 0.008]) k.add('chrome', box(0.044, 0.004, 0.006), [sd * 0.04, by + 0.108 + dy, 0.474])
    }
  }

  // ---- The cab: round-cornered, a split windscreen, a rear window, a roof beacon.
  const cab = new Loft([
    rr(cz0, 0.4, 0.12, 0.82, 0.02, 0.12, 0.06),
    rr(cz0 - 0.05, 0.405, 0.12, 0.845, 0.02, 0.13, 0.06),
    rr(cz1 + 0.05, 0.405, 0.12, 0.845, 0.02, 0.13, 0.06),
    rr(cz1, 0.4, 0.12, 0.82, 0.02, 0.12, 0.06),
  ], 3)
  k.add('paint', cab.geometry({ capFront: true, capBack: true }))
  const top = 0.845
  // Windscreen: two panes, a pillar between, on the cab's front face above the bonnet.
  for (const sd of SIDES) {
    k.add('black', rbox(0.3, 0.22, 0.012, 0.02), [sd * 0.165, 0.66, cz0 + 0.004])
    k.add('glass', rbox(0.28, 0.2, 0.008, 0.018), [sd * 0.165, 0.66, cz0 + 0.008])
    k.add('black', box(0.04, 0.016, 0.006), [sd * 0.18, 0.77, cz0 + 0.012], [0, 0, sd * 0.15])
  }
  k.add('paint', box(0.03, 0.22, 0.014), [0, 0.66, cz0 + 0.004])
  // Visor over it.
  k.add('dark', rbox(0.66, 0.016, 0.07, 0.008), [0, 0.79, cz0 + 0.03], [0.12, 0, 0])
  // Side windows (door glass, a quarter vent), doors, handles, step, mirrors.
  for (const sd of SIDES) {
    const x = 0.355
    k.add('black', rbox(0.012, 0.2, 0.28, 0.02), [sd * (x + 0.002), 0.66, -0.05])
    k.add('glass', box(0.008, 0.18, 0.26), [sd * (x + 0.007), 0.66, -0.05])
    k.add('black', box(0.012, 0.18, 0.01), [sd * (x + 0.009), 0.66, 0.03])
    // The door's seams, its handle, a running board.
    k.add('dark', box(0.004, 0.44, 0.006), [sd * (0.405 + 0.002), 0.4, cz0 - 0.025])
    k.add('dark', box(0.004, 0.44, 0.006), [sd * (0.405 + 0.002), 0.4, cz1 + 0.03])
    k.add('dark', box(0.004, 0.006, 0.31), [sd * (0.405 + 0.002), 0.18, (cz0 + cz1) / 2])
    k.add('chrome', rbox(0.016, 0.014, 0.06, 0.005), [sd * 0.413, 0.54, cz1 + 0.09])
    k.add('black', rbox(0.06, 0.016, 0.34, 0.006), [sd * 0.43, 0.13, (cz0 + cz1) / 2])
    for (const z of [cz0 - 0.03, cz1 + 0.03]) k.add('black', box(0.03, 0.03, 0.02), [sd * 0.41, 0.14, z])
    // A round mirror on a long arm off the windscreen pillar.
    beam(k, 'chrome', [sd * 0.38, 0.66, cz0 - 0.03], [sd * 0.49, 0.72, cz0 - 0.02], 0.008)
    k.add('chrome', new CylinderGeometry(0.035, 0.035, 0.012, 16), [sd * 0.5, 0.74, cz0 - 0.02], [Math.PI / 2, 0, 0])
    k.add('glass', disc(0.03, 16), [sd * 0.5, 0.74, cz0 - 0.027], [0, Math.PI, 0])
    // Water Works door crest: a cream disc with a blue drop.
    k.add('cream', disc(0.06, 20), [sd * 0.408, 0.42, -0.05], [0, (sd * Math.PI) / 2, 0])
    k.add('dark', disc(0.03, 14), [sd * 0.41, 0.41, -0.05], [0, (sd * Math.PI) / 2, 0])
    k.add('dark', new SphereGeometry(0.02, 10, 8), [sd * 0.402, 0.44, -0.05], [0, 0, 0], [0.3, 1.4, 1])
  }
  // Rear window.
  k.add('black', rbox(0.42, 0.13, 0.012, 0.03), [0, 0.67, cz1 - 0.002])
  k.add('glass', rbox(0.4, 0.11, 0.008, 0.028), [0, 0.67, cz1 - 0.006])
  // The roof: a rain gutter, an amber beacon in a chrome cage, a spotlight on the driver's side.
  for (const sd of SIDES) k.add('dark', rbox(0.014, 0.012, 0.3, 0.005), [sd * 0.3, top - 0.025, (cz0 + cz1) / 2])
  k.add('chrome', new CylinderGeometry(0.05, 0.055, 0.025, 16), [0, top + 0.012, -0.05])
  k.add('amber', new CylinderGeometry(0.04, 0.045, 0.07, 16), [0, top + 0.06, -0.05])
  k.add('amber', new SphereGeometry(0.04, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, top + 0.095, -0.05])
  for (let i = 0; i < 4; i++) {
    const a = (i * Math.PI) / 2 + Math.PI / 4
    k.add('chrome', box(0.006, 0.08, 0.006), [Math.cos(a) * 0.048, top + 0.065, -0.05 + Math.sin(a) * 0.048])
  }
  k.add('chrome', new CylinderGeometry(0.03, 0.022, 0.05, 14), [-0.43, 0.74, cz0 + 0.01], [Math.PI / 2, 0, 0])
  k.add('lamp', disc(0.025, 14), [-0.43, 0.74, cz0 + 0.036])
  beam(k, 'chrome', [-0.43, 0.72, cz0 + 0.005], [-0.395, 0.62, cz0 - 0.03], 0.01)
  cabin(k, h, { seatY: 0.44, seatZ: -0.12, dashZ: 0.06, dashY: 0.56, x: 0.15 })

  // Chrome stacks up behind the cab, each in a slotted heat shield, flapper caps.
  if (!fit.exhaust) {
    for (const sd of SIDES) {
      const x = sd * 0.37
      const z = cz1 - 0.035
      k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.62, 16), [x, 0.6, z])
      k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.22, 16), [x, 0.62, z])
      for (let i = 0; i < 4; i++) k.add('black', box(0.008, 0.024, 0.062), [x + sd * 0.028, 0.54 + i * 0.05, z])
      k.add('chrome', new TorusGeometry(0.022, 0.004, 6, 14), [x, 0.91, z], [Math.PI / 2, 0, 0])
      k.add('dark', new CylinderGeometry(0.024, 0.024, 0.006, 14), [x, 0.918, z + 0.008], [0.35, 0, 0])
      beam(k, 'chrome', [x, 0.75, z], [sd * 0.33, 0.75, cz1 + 0.002], 0.008)
    }
  }

  // ---- The utility body: tool lockers down each side over the back wheels, a deck between.
  const bz0 = cz1 - 0.05
  const yb = 0.13
  const lockTop = 0.52
  const archTop = 2 * r + 0.06
  const half = r + 0.05
  const spans: [number, number][] = [[tz, -wz - half], [-wz + half, bz0]]
  const LW = 0.1 // a locker's depth (x)
  for (const sd of SIDES) {
    const x = sd * (W - LW / 2)
    // Over the arch, then the lockers fore and aft of it.
    k.add('paint', rbox(LW, lockTop - archTop, bz0 - tz, 0.012), [x, (lockTop + archTop) / 2, (bz0 + tz) / 2])
    for (const [a, b] of spans) k.add('paint', rbox(LW - 0.004, archTop - yb + 0.02, b - a, 0.01), [x, (archTop + yb) / 2 + 0.01, (a + b) / 2])
    // The arch: a black flare round it, dark inside.
    k.add('black', rbox(0.03, 0.035, half * 2 + 0.05, 0.008), [sd * (W + 0.006), archTop, -wz])
    for (const z of [-wz - half, -wz + half]) k.add('black', rbox(0.03, archTop - yb, 0.03, 0.008), [sd * (W + 0.006), (archTop + yb) / 2, z])
    k.add('dark', box(LW - 0.02, 0.01, half * 2), [x, archTop - 0.005, -wz])
    // Locker doors: a seam round each, a chrome T-handle, and a full-length one above the arch.
    for (const [a, b] of spans) {
      const zm = (a + b) / 2
      const l = b - a - 0.04
      const dh = archTop - yb - 0.05
      const ox = sd * (W + 0.002)
      for (const y of [yb + 0.025, archTop - 0.025]) k.add('dark', box(0.004, 0.006, l), [ox, y, zm])
      for (const z of [a + 0.02, b - 0.02]) k.add('dark', box(0.004, dh, 0.006), [ox, (yb + archTop) / 2, z])
      k.add('chrome', rbox(0.016, 0.014, 0.05, 0.005), [sd * (W + 0.008), archTop - 0.06, zm])
      k.add('chrome', box(0.016, 0.03, 0.01), [sd * (W + 0.008), archTop - 0.075, zm])
    }
    const l2 = bz0 - tz - 0.04
    for (const y of [archTop + 0.02, lockTop - 0.02]) k.add('dark', box(0.004, 0.006, l2), [sd * (W + 0.002), y, (bz0 + tz) / 2])
    for (const z of [-0.3, -0.52]) k.add('chrome', rbox(0.016, 0.014, 0.05, 0.005), [sd * (W + 0.008), lockTop - 0.06, z])
    // Rub strip and the cream band with WATER WORKS' blue drops along it.
    k.add('cream', box(0.006, 0.035, bz0 - tz - 0.02), [sd * (W + 0.003), lockTop - 0.1, (bz0 + tz) / 2])
    for (let i = 0; i < 5; i++) k.add('dark', new SphereGeometry(0.012, 10, 8), [sd * (W + 0.006), lockTop - 0.1, tz + 0.08 + i * 0.12], [0, 0, 0], [0.4, 1.2, 1])
    // Amber markers at the corners, red at the back.
    k.add('amber', rbox(0.01, 0.02, 0.035, 0.004), [sd * (W + 0.005), lockTop - 0.035, bz0 - 0.03])
    k.add(RED, rbox(0.01, 0.02, 0.035, 0.004), [sd * (W + 0.005), lockTop - 0.035, tz + 0.03])
  }
  // The deck between the lockers (wood planks), the tailboard, the bulkhead behind the cab.
  k.add('dark', box(2 * (W - LW), 0.03, bz0 - tz), [0, 0.38, (bz0 + tz) / 2])
  for (let i = 0; i < 6; i++) k.add('wood', box(2 * (W - LW) - 0.01, 0.012, (bz0 - tz) / 6 - 0.008), [0, 0.4, tz + (i + 0.5) * ((bz0 - tz) / 6)])
  k.add('paint', rbox(2 * W, 0.12, 0.03, 0.01), [0, 0.46, tz + 0.015])
  k.add('dark', box(2 * (W - LW), 0.25, 0.02), [0, 0.255, tz + 0.02])
  k.add('dark', rbox(2 * (W - LW), 0.24, 0.02, 0.008), [0, 0.5, bz0 - 0.01])

  // The water tank on the deck: riveted bands, a manway on top with a red valve wheel, a brass-
  // look chrome outlet at the back, a gauge.
  const tankY = 0.54
  const tR = 0.15
  const tz0 = bz0 - 0.04
  const tz1 = tz + 0.14
  const tl = tz0 - tz1
  const tm = (tz0 + tz1) / 2
  k.add('paint', new CylinderGeometry(tR, tR, tl, 24), [0, tankY, tm], [Math.PI / 2, 0, 0])
  for (const z of [tz0, tz1]) k.add('paint', new SphereGeometry(tR, 24, 10, 0, Math.PI * 2, 0, Math.PI / 2), [0, tankY, z], [z > tm ? Math.PI / 2 : -Math.PI / 2, 0, 0], [1, 0.32, 1])
  for (let i = 0; i <= 3; i++) {
    const z = tz1 + 0.03 + (i * (tl - 0.06)) / 3
    k.add('chrome', new TorusGeometry(tR + 0.002, 0.007, 6, 28), [0, tankY, z])
  }
  k.add('cream', new CylinderGeometry(tR + 0.003, tR + 0.003, 0.07, 24, 1, true), [0, tankY, tm], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) beam(k, 'black', [sd * 0.13, 0.4, tz0 - 0.08], [sd * 0.13, 0.4, tz1 + 0.08], 0.03, 0.03)
  for (const z of [tz0 - 0.08, tz1 + 0.08]) k.add('black', rbox(0.34, 0.012, 0.03, 0.006), [0, tankY - tR + 0.005, z])
  const mz = tm + 0.08
  k.add('chrome', new CylinderGeometry(0.05, 0.055, 0.04, 18), [0, tankY + tR + 0.01, mz])
  k.add('dark', new CylinderGeometry(0.012, 0.012, 0.05, 10), [0, tankY + tR + 0.05, mz])
  k.add(RED, new TorusGeometry(0.045, 0.008, 6, 20), [0, tankY + tR + 0.075, mz], [Math.PI / 2, 0, 0])
  for (let i = 0; i < 3; i++) k.add(RED, box(0.09, 0.006, 0.008), [0, tankY + tR + 0.075, mz], [0, (i * Math.PI) / 3, 0])
  k.add('cream', disc(0.022, 16), [0.155, tankY + 0.05, tm - 0.12], [0, Math.PI / 2, 0])
  k.add('chrome', new TorusGeometry(0.022, 0.004, 6, 16), [0.156, tankY + 0.05, tm - 0.12], [0, Math.PI / 2, 0])
  k.add(RED, box(0.004, 0.016, 0.003), [0.158, tankY + 0.054, tm - 0.118], [0.6, 0, 0])
  k.add('chrome', new CylinderGeometry(0.03, 0.03, 0.08, 14), [0, tankY - 0.07, tz1 - 0.06], [Math.PI / 2, 0, 0])
  k.add(RED, new TorusGeometry(0.028, 0.006, 6, 16), [0, tankY - 0.07, tz1 - 0.1])

  // The hose reel at the back, wound with red hose, and the ladder on a rack over the tank.
  if (!fit.spoiler) {
    const ry = 0.73
    const rz = tz + 0.05
    for (const sd of SIDES) {
      k.add('chrome', new CylinderGeometry(0.075, 0.075, 0.01, 22), [sd * 0.16, ry, rz], [0, 0, Math.PI / 2])
      beam(k, 'black', [sd * 0.17, 0.46, rz], [sd * 0.17, ry, rz], 0.02)
    }
    k.add(RED, new CylinderGeometry(0.055, 0.055, 0.3, 20), [0, ry, rz], [0, 0, Math.PI / 2])
    for (let i = 0; i < 6; i++) k.add('dark', new TorusGeometry(0.056, 0.006, 6, 20), [-0.125 + i * 0.05, ry, rz], [0, Math.PI / 2, 0])
    k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.36, 10), [0, ry, rz], [0, 0, Math.PI / 2])
    const nozzle: V3 = [0.12, ry - 0.05, rz - 0.03]
    tube(k, RED, [[0.1, ry - 0.055, rz], [0.12, ry - 0.12, rz - 0.02], [0.18, 0.5, rz - 0.035], nozzle], 0.01, 12, 6)
    // The ladder: two rails and rungs, on two posts.
    const ly = 0.86
    for (const sd of SIDES) {
      beam(k, 'chrome', [sd * 0.12, ly, bz0 - 0.02], [sd * 0.12, ly, tz + 0.12], 0.016)
      for (const z of [bz0 - 0.1, tz + 0.2]) beam(k, 'black', [sd * 0.12, tankY + tR - 0.02, z], [sd * 0.12, ly - 0.008, z], 0.014)
    }
    for (let i = 0; i < 8; i++) k.add('chrome', new CylinderGeometry(0.006, 0.006, 0.24, 8), [0, ly, tz + 0.14 + i * ((bz0 - tz - 0.18) / 7)], [0, 0, Math.PI / 2])
  }

  // ---- The back: round tail lamps on the lockers' ends, the plate, a step bumper, the hitch.
  for (const sd of SIDES) {
    roundLamp(k, sd * 0.37, 0.4, tz, 0.032, -1, 'tail')
    roundLamp(k, sd * 0.37, 0.31, tz, 0.022, -1, 'amber')
  }
  k.add('black', box(0.13, 0.05, 0.004), [0, 0.3, tz - 0.012])
  k.add('chrome', box(0.12, 0.04, 0.004), [0, 0.3, tz - 0.014])
  k.add('chrome', rbox(0.84, 0.05, 0.07, 0.016), [0, 0.17, tz - 0.03])
  k.add('dark', box(0.5, 0.01, 0.07), [0, 0.197, tz - 0.03])
  k.add('black', box(0.05, 0.04, 0.1), [0, 0.15, tz - 0.08])
  k.add('chrome', new SphereGeometry(0.022, 12, 8), [0, 0.19, tz - 0.12])
  // Fat side pipes out under the lockers, just ahead of the back wheels.
  if (!fit.exhaust) {
    for (const sd of SIDES) {
      const x = sd * (W + 0.03)
      k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.3, 14), [x, 0.12, -0.08], [Math.PI / 2, 0, 0])
      k.add('chrome', new CylinderGeometry(0.028, 0.024, 0.05, 14), [x, 0.12, -0.255], [Math.PI / 2, 0, 0])
      k.add('black', disc(0.02, 14), [x, 0.12, -0.282], [0, Math.PI, 0])
    }
  }
  // The chassis rails under it all, and the front axle's spring hangers.
  for (const sd of SIDES) k.add('black', box(0.05, 0.05, fz - tz - 0.1), [sd * 0.22, 0.14, (fz + tz) / 2])
  h.brakes(k, (z) => (z > 0 ? wellX(S, z, R) : W) - 0.025, wz, r, 0.14)
}

