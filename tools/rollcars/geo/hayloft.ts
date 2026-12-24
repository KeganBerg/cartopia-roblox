import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, lampPod, sheet, tube, type V3 } from './kit'

// Hayloft Special: barn finds' 30-car prize (Roblox only, shared/BarnFinds MILESTONES, Kegan's
// "Build it as planned" 2026-12-24). A 1930s roadster pulled out of a hayloft and put back
// together with love: a long, narrow louvred hood behind a tall chrome grille shell, big chrome
// bowl headlamps on a cross bar, swooping separate fenders joined by barn-plank running boards,
// an open cockpit behind a split, chrome-framed windscreen, tan leather seats, a wooden dash with
// round gauges, the top folded down behind, a cream pinstripe down the beltline, a golden wheat
// sheaf on the radiator cap, a spare wheel with a cream whitewall on the tail, a luggage rack
// with a strapped little hay bale, and chrome blade bumpers. Our own drawing; the name is
// invented.

export const HAYLOFT = { len: 1.46, wid: 0.78, wheel: 0.17 }

const GOLD: Part = 'amber'

export function hayloftGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = HAYLOFT.wheel
  const wz = HAYLOFT.len * 0.33
  const fz = 0.66 // the grille shell's face
  const tz = -0.66 // the tail

  // A narrow body: the long hood, a cowl that swells to the cockpit, a rounded turtle deck.
  const body = new Loft([
    bodyRing(fz, 0.15, 0.2, 0.36, 0.42, 0.1, 0.44, true),
    bodyRing(0.6, 0.165, 0.2, 0.36, 0.425, 0.11, 0.446, true),
    bodyRing(0.4, 0.175, 0.2, 0.365, 0.43, 0.115, 0.452, true),
    bodyRing(0.22, 0.2, 0.19, 0.37, 0.435, 0.13, 0.458, true),
    bodyRing(0.12, 0.235, 0.185, 0.37, 0.43, 0.15, 0.45, true),
    bodyRing(0.0, 0.255, 0.18, 0.36, 0.41, 0.17, 0.425, true),
    bodyRing(-0.2, 0.26, 0.18, 0.36, 0.405, 0.17, 0.42, true),
    bodyRing(-0.36, 0.258, 0.18, 0.36, 0.41, 0.17, 0.43, true),
    bodyRing(-0.5, 0.25, 0.18, 0.35, 0.4, 0.16, 0.42, true),
    bodyRing(-0.6, 0.235, 0.19, 0.33, 0.37, 0.14, 0.385, true),
    bodyRing(tz, 0.215, 0.2, 0.3, 0.33, 0.12, 0.34, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The chassis under it: two black frame rails, a transverse leaf spring at each axle.
  for (const sd of SIDES) k.add('black', box(0.04, 0.05, 1.36), [sd * 0.17, 0.17, 0])
  for (const zz of [wz, -wz]) {
    k.add('black', rbox(0.62, 0.03, 0.05, 0.012), [0, 0.165, zz])
    k.add('dark', box(0.5, 0.012, 0.04), [0, 0.19, zz])
  }

  // The fenders: separate, swooping sheets over each wheel, crowned across, flowing down into the
  // running boards, dark underneath, each edged with a chrome bead.
  const R = 0.2
  const x0 = 0.25, xc = 0.35, x1 = 0.45
  const across = (z: number, y: number, sd: number): V3[] => [
    [sd * x0, y - 0.004, z], [sd * xc, y + 0.022, z], [sd * (x1 - 0.02), y + 0.01, z], [sd * x1, y - 0.02, z],
  ]
  const fender = (path: [number, number][], sd: number) => {
    const top = path.map(([z, y]) => across(z, y, sd))
    const under = path.map(([z, y]) => [[sd * x0, y - 0.01, z], [sd * x1, y - 0.026, z]] as V3[])
    k.add('paint', sheet(top, [0, 1, 0]))
    k.add('black', sheet(under, [0, -1, 0]))
    tube(k, 'chrome', path.map(([z, y]) => [sd * (x1 + 0.002), y - 0.02, z] as V3), 0.006, 30, 5)
  }
  const arc = (zz: number, a0: number, a1: number, n: number): [number, number][] =>
    Array.from({ length: n + 1 }, (_, i) => {
      const a = a0 + ((a1 - a0) * i) / n
      return [zz + Math.cos(a) * R, r + Math.sin(a) * R]
    })
  const front: [number, number][] = [...arc(wz, 0.18, Math.PI - 0.5, 14), [wz - 0.21, 0.24], [0.25, 0.195], [0.22, 0.185]]
  const rear: [number, number][] = [[-0.22, 0.185], [-0.25, 0.195], [-wz + 0.21, 0.24], ...arc(-wz, 0.5, Math.PI - 0.22, 14)]
  for (const sd of SIDES) {
    fender(front, sd)
    fender(rear, sd)
  }

  // Running boards of old barn planks, chrome-edged, black rubber treads across.
  for (const sd of SIDES) {
    k.add('wood', box(0.2, 0.014, 0.46), [sd * 0.35, 0.18, 0])
    for (let i = 0; i < 3; i++) k.add('dark', box(0.003, 0.003, 0.46), [sd * (0.29 + i * 0.06), 0.188, 0])
    k.add('chrome', box(0.006, 0.018, 0.46), [sd * 0.452, 0.18, 0])
    for (let i = 0; i < 5; i++) k.add('black', box(0.16, 0.004, 0.018), [sd * 0.35, 0.189, -0.16 + i * 0.08])
    // The splash apron from the board up to the body.
    k.add('black', box(0.004, 0.05, 0.46), [sd * 0.252, 0.205, 0])
  }

  // The grille shell: tall, chrome, rounded over the top and drawn to a point below, a dark core
  // of upright chrome bars, the radiator cap and its golden wheat sheaf.
  const shell: [number, number][] = []
  for (let i = 0; i <= 12; i++) {
    const a = (i / 12) * Math.PI
    shell.push([Math.cos(a) * 0.13, 0.42 + Math.sin(a) * 0.05])
  }
  shell.push([-0.13, 0.3], [-0.06, 0.2], [0.06, 0.2], [0.13, 0.3])
  k.add('chrome', slab(shell, 0.03), [0, 0, fz + 0.01])
  const core = shell.map(([x, y]) => [x * 0.82, 0.34 + (y - 0.34) * 0.86] as [number, number])
  k.add('black', slab(core, 0.03), [0, 0, fz + 0.016])
  for (let i = -5; i <= 5; i++) {
    const x = i * 0.02
    const top = 0.34 + (0.42 + Math.sqrt(Math.max(0, 0.13 ** 2 - (x / 0.82) ** 2)) * (0.05 / 0.13) - 0.34) * 0.86
    const bottom = 0.34 + (0.2 + (Math.abs(x) / 0.82 / 0.13) * 0.1 - 0.34) * 0.86 + 0.012
    k.add('chrome', box(0.005, top - bottom - 0.02, 0.006), [x, (top + bottom) / 2, fz + 0.033])
  }
  k.add('chrome', new CylinderGeometry(0.018, 0.022, 0.024, 14), [0, 0.48, fz - 0.01])
  // The wheat sheaf: a bundle of golden stalks tied at the waist, ears fanned out on top.
  {
    const y = 0.495, z = fz - 0.01
    for (let i = 0; i < 7; i++) {
      const a = (i - 3) * 0.16
      beam(k, GOLD, [Math.sin(a) * 0.004, y, z], [Math.sin(a) * 0.04, y + 0.065, z + Math.cos(a) * 0.004], 0.004)
      k.add(GOLD, new SphereGeometry(0.008, 6, 5), [Math.sin(a) * 0.044, y + 0.072, z], [0, 0, a], [0.6, 1.5, 0.6])
    }
    k.add(GOLD, new TorusGeometry(0.008, 0.0025, 5, 10), [0, y + 0.024, z], [Math.PI / 2, 0, 0])
  }

  // The headlamps: big chrome bowls on a chrome cross bar between the front fenders, small
  // parking lamps on the fender crowns, a horn beside the left lamp.
  const ly = 0.43, lz = fz - 0.05
  tube(k, 'chrome', [[-0.3, 0.34, lz], [-0.2, 0.36, lz + 0.01], [0.2, 0.36, lz + 0.01], [0.3, 0.34, lz]], 0.008, 16, 6)
  for (const sd of SIDES) {
    beam(k, 'chrome', [sd * 0.28, 0.33, lz], [sd * 0.28, ly - 0.03, lz], 0.012)
    k.add('chrome', new SphereGeometry(0.068, 18, 12, 0, Math.PI * 2, Math.PI / 2, Math.PI / 2), [sd * 0.28, ly, lz], [-Math.PI / 2, 0, 0])
    k.add('chrome', new TorusGeometry(0.066, 0.008, 6, 22), [sd * 0.28, ly, lz + 0.002])
    lampPod(k, sd * 0.28, ly, lz + 0.004, 0.06, 1)
    k.add('chrome', new SphereGeometry(0.02, 10, 8), [sd * xc, r + R + 0.05, wz + 0.02])
    k.add('amber', disc(0.012, 10), [sd * xc, r + R + 0.05, wz + 0.041])
  }
  k.add('chrome', new CylinderGeometry(0.026, 0.012, 0.07, 14), [-0.17, 0.34, lz + 0.02], [Math.PI / 2, 0, 0])
  k.add('black', disc(0.02, 12), [-0.17, 0.34, lz + 0.056])

  // The front bumper: two chrome blades on brackets off the frame, a guard at each end.
  const bumper = (z: number, dir: 1 | -1) => {
    for (const y of [0.19, 0.23]) k.add('chrome', rbox(0.66, 0.026, 0.016, 0.008), [0, y, z])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.03, 0.08, 0.022, 0.012), [sd * 0.25, 0.21, z + dir * 0.004])
      beam(k, 'black', [sd * 0.17, 0.18, z - dir * 0.08], [sd * 0.17, 0.2, z - dir * 0.006], 0.014)
    }
  }
  if (!fit.kit) {
    bumper(0.74, 1)
    bumper(-0.78, -1)
  }

  // The hood: a chrome hinge down the middle, three rows of louvres down each side.
  if (!fit.hood) {
    for (let i = 0; i <= 10; i++) {
      const z = 0.64 - i * 0.045
      k.add('chrome', box(0.008, 0.004, 0.045), [0, S.y(0, z) + 0.003, z])
    }
  }
  for (const sd of SIDES) {
    for (let row = 0; row < 3; row++) {
      for (let i = 0; i < 9; i++) {
        const z = 0.6 - i * 0.038
        S.wall('dark', box(0.026, 0.006, 0.004), sd, z, 0.39 - row * 0.03, 0.003)
      }
    }
    // The hood's side seam.
    S.wall('dark', box(0.4, 0.004, 0.002), sd, 0.42, 0.43, 0.003)
  }

  // Side pipes: chrome exhausts out of the hood's flanks running back along the boards.
  if (!fit.exhaust) {
    for (const sd of SIDES) {
      const x = sd * (S.side(0.3) + 0.02)
      tube(k, 'chrome', [[x - sd * 0.02, 0.34, 0.42], [x, 0.3, 0.38], [x + sd * 0.02, 0.24, 0.3], [x + sd * 0.025, 0.215, 0.2], [x + sd * 0.025, 0.215, -0.2]], 0.014, 20, 8)
      k.add('black', disc(0.01, 10), [x + sd * 0.025, 0.215, -0.201], [0, Math.PI, 0])
    }
  }

  // A cream pinstripe along the beltline from the cowl to the tail, door seams and chrome handles.
  for (const sd of SIDES) {
    S.wall('cream', box(1.2, 0.006, 0.003), sd, -0.04, 0.35, 0.003)
    S.wall('cream', box(1.1, 0.003, 0.003), sd, -0.06, 0.338, 0.003)
    for (const z of [0.12, -0.2]) S.wall('dark', box(0.003, 0.16, 0.003), sd, z, 0.28, 0.003)
    S.wall('chrome', rbox(0.04, 0.01, 0.01, 0.004), sd, -0.15, 0.34, 0.006)
  }

  // The windscreen: two flat raked panes in a chrome frame with a centre post, on chrome stanchions.
  const wsz = 0.15, wsy = S.y(0, wsz)
  const rake = -0.22
  for (const sd of SIDES) {
    k.add('glass', box(0.2, 0.16, 0.004), [sd * 0.11, wsy + 0.09, wsz - 0.02], [rake, 0, 0])
    beam(k, 'chrome', [sd * 0.22, wsy - 0.01, wsz], [sd * 0.222, wsy + 0.18, wsz - 0.04], 0.01)
  }
  beam(k, 'chrome', [0, wsy, wsz], [0, wsy + 0.17, wsz - 0.038], 0.008)
  beam(k, 'chrome', [-0.222, wsy + 0.175, wsz - 0.04], [0.222, wsy + 0.175, wsz - 0.04], 0.009)
  beam(k, 'chrome', [-0.222, wsy + 0.008, wsz - 0.002], [0.222, wsy + 0.008, wsz - 0.002], 0.009)

  // The cockpit: a dark well, a tan leather bench with tufted backs, a wooden dash with round
  // gauges, a thin big steering wheel, a gear lever, a chrome rail round the opening.
  const cz0 = 0.13, cz1 = -0.3, cw = 0.225
  const cy = 0.4
  k.add('cabin', box(cw * 2, 0.004, cz0 - cz1), [0, cy + 0.006, (cz0 + cz1) / 2])
  k.add('cabin', box(cw * 2, 0.16, cz0 - cz1 - 0.02), [0, cy - 0.074, (cz0 + cz1) / 2])
  const rail: V3[] = [[-cw, cy + 0.012, cz0], [-cw, cy + 0.016, cz1 + 0.04], [-cw + 0.04, cy + 0.016, cz1], [cw - 0.04, cy + 0.016, cz1], [cw, cy + 0.016, cz1 + 0.04], [cw, cy + 0.012, cz0]]
  tube(k, 'chrome', rail, 0.006, 30, 5)
  k.add('seat', rbox(0.42, 0.05, 0.14, 0.02), [0, 0.3, -0.2])
  for (const sd of SIDES) {
    k.add('seat', rbox(0.19, 0.16, 0.04, 0.03), [sd * 0.1, 0.39, -0.27], [-0.18, 0, 0])
    for (const y of [0.36, 0.41]) k.add('dark', disc(0.006, 8), [sd * 0.1, y, -0.25], [-0.18, 0, 0])
  }
  k.add('wood', rbox(0.44, 0.07, 0.03, 0.012), [0, 0.4, 0.11])
  for (const x of [-0.12, -0.04, 0.04]) {
    k.add('chrome', new TorusGeometry(0.016, 0.003, 4, 14), [x, 0.405, 0.094])
    k.add('display', disc(0.014, 14), [x, 0.405, 0.095], [0, Math.PI, 0])
  }
  h.steering(k, 0.1, 0.41, 0.04)
  beam(k, 'black', [0.0, 0.26, -0.02], [0.0, 0.34, -0.06], 0.008)
  k.add('black', new SphereGeometry(0.014, 8, 6), [0, 0.345, -0.062])

  // The top, folded down behind the seats: a canvas bundle on chrome landau irons, a boot strap.
  const fzb = -0.34
  k.add('black', new CylinderGeometry(0.04, 0.04, 0.5, 16), [0, 0.45, fzb], [0, 0, Math.PI / 2], [1, 1, 0.8])
  for (const x of [-0.12, 0.12]) k.add('dark', new TorusGeometry(0.042, 0.004, 4, 16), [x, 0.45, fzb], [0, Math.PI / 2, 0])
  for (const sd of SIDES) {
    tube(k, 'chrome', [[sd * 0.25, 0.38, fzb + 0.05], [sd * 0.255, 0.42, fzb], [sd * 0.25, 0.45, fzb - 0.02]], 0.007, 10, 5)
    k.add('chrome', new SphereGeometry(0.01, 8, 6), [sd * 0.255, 0.42, fzb])
  }

  // The turtle deck: a rumble seat lid's seam and chrome handle, a cream pinstripe round it.
  {
    const z0 = -0.4, z1 = -0.6
    for (const x of [-0.17, 0.17]) for (let i = 0; i <= 6; i++) {
      const z = z0 - ((z0 - z1) * i) / 6
      k.add('dark', box(0.004, 0.003, (z0 - z1) / 6), [x, S.y(x, z) + 0.002, z])
    }
    for (const z of [z0, z1]) k.add('dark', box(0.34, 0.003, 0.004), [0, S.y(0, z) + 0.002, z])
    k.add('chrome', rbox(0.06, 0.012, 0.016, 0.005), [0, S.y(0, z1 + 0.03) + 0.008, z1 + 0.03])
  }

  // The tail: round red lamps on chrome stalks off the rear fenders, a licence plate in a chrome
  // frame, the spare wheel with a cream whitewall and a chrome cap.
  for (const sd of SIDES) {
    const y = r + R * Math.sin(Math.PI - 0.6) + 0.02, z = -wz - R * 0.82
    beam(k, 'chrome', [sd * xc, y - 0.02, z + 0.03], [sd * xc, y + 0.02, z - 0.01], 0.008)
    k.add('chrome', new CylinderGeometry(0.026, 0.026, 0.026, 14), [sd * xc, y + 0.03, z - 0.012], [Math.PI / 2, 0, 0])
    k.add('tail', disc(0.022, 14), [sd * xc, y + 0.03, z - 0.026], [0, Math.PI, 0])
  }
  k.add('chrome', rbox(0.16, 0.08, 0.008, 0.006), [0, 0.26, tz - 0.012])
  k.add('cream', box(0.15, 0.07, 0.003), [0, 0.26, tz - 0.017])
  {
    const sy = 0.38, sz = tz - 0.06
    k.add('black', new TorusGeometry(0.13, 0.04, 10, 28), [0, sy, sz])
    k.add('cream', new TorusGeometry(0.115, 0.012, 6, 28), [0, sy, sz - 0.035])
    k.add('paint', new CylinderGeometry(0.095, 0.095, 0.05, 24), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('chrome', new SphereGeometry(0.05, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, sy, sz - 0.025], [-Math.PI / 2, 0, 0], [1, 0.5, 1])
    k.add(GOLD, disc(0.015, 12), [0, sy, sz - 0.052], [0, Math.PI, 0])
    beam(k, 'black', [0, sy, tz], [0, sy, sz + 0.02], 0.03)
  }

  // A luggage rack on the turtle deck with a little hay bale strapped to it.
  {
    const y = S.y(0, -0.5) + 0.03
    for (const x of [-0.14, 0.14]) {
      beam(k, 'chrome', [x, y, -0.42], [x, y, -0.6], 0.008)
      for (const z of [-0.43, -0.59]) beam(k, 'chrome', [x, S.y(x, z), z], [x, y, z], 0.006)
    }
    for (const z of [-0.45, -0.51, -0.57]) beam(k, 'chrome', [-0.14, y, z], [0.14, y, z], 0.005)
    const by = y + 0.045
    k.add('waffle', rbox(0.2, 0.08, 0.12, 0.012), [0, by, -0.51])
    for (let i = 0; i < 6; i++) k.add('wood', box(0.2, 0.004, 0.003), [0, by - 0.03 + i * 0.012, -0.449])
    for (const x of [-0.06, 0.06]) k.add('dark', box(0.008, 0.084, 0.124), [x, by, -0.51])
    for (let i = 0; i < 5; i++) {
      const a = i * 1.3
      beam(k, 'waffle', [-0.08 + i * 0.04, by + 0.04, -0.5], [-0.08 + i * 0.04 + Math.cos(a) * 0.02, by + 0.06, -0.5 + Math.sin(a) * 0.02], 0.003)
    }
  }

  h.brakes(k, 0.31, wz, r, 0.12)
}
