import { ConeGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, frame, glassRing, plane, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, canopy, lampPod, tube, wellX, type V3 } from './kit'

// Phantasm: Grimsworth Manor's prize (Roblox only), Lord Cornelius Grimsworth's last motor car,
// hidden under the hill in 1891. A tall brass-era grand tourer in pearl white: a long louvred
// bonnet behind an upright silver radiator with a little sheet-ghost mascot on its cap, big drum
// headlamps on forks, sweeping wings flowing down into running boards, an open driver's bench
// with a raked wheel and a bulb horn, and behind it a coachbuilt glass cabin with oval opera
// windows and a coach lantern at each front corner. A silver ghost line glows along her flanks
// and under her running boards; a strapped trunk and a spare wheel ride on the back. Our own
// drawing; the name is invented.

export const PHANTASM = { len: 1.6, wid: 0.78, wheel: 0.17 }

export function phantasmGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = PHANTASM.wheel
  const wz = PHANTASM.len * 0.33
  const fz = 0.8
  const tz = -0.8

  // The body: a narrow bonnet, the scuttle widening to the driver's bench, then the coach body
  // full width to a rounded tail. Tall, upright sides.
  const body = new Loft([
    bodyRing(fz, 0.16, 0.13, 0.27, 0.31, 0.1, 0.325, true),
    bodyRing(0.76, 0.17, 0.125, 0.275, 0.318, 0.11, 0.332, true),
    bodyRing(0.5, 0.175, 0.125, 0.28, 0.322, 0.11, 0.336, true),
    bodyRing(0.34, 0.2, 0.12, 0.29, 0.335, 0.12, 0.35, true),
    bodyRing(0.26, 0.25, 0.115, 0.3, 0.34, 0.13, 0.35, true),
    bodyRing(0.12, 0.262, 0.11, 0.3, 0.33, 0.14, 0.33, true),
    bodyRing(-0.04, 0.268, 0.11, 0.33, 0.35, 0.16, 0.355, true),
    bodyRing(-0.4, 0.27, 0.11, 0.335, 0.355, 0.16, 0.36, true),
    bodyRing(-0.62, 0.265, 0.115, 0.33, 0.35, 0.16, 0.355, true),
    bodyRing(-0.74, 0.25, 0.125, 0.32, 0.34, 0.15, 0.345, true),
    bodyRing(tz, 0.22, 0.14, 0.3, 0.325, 0.13, 0.33, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The coach cabin: upright glass all round, a domed roof lying on it, slim black pillars.
  const glass = new Loft([
    glassRing(-0.02, 0.262, 0.352, 0.252, 0.6, true),
    glassRing(-0.06, 0.266, 0.356, 0.256, 0.63, true),
    glassRing(-0.3, 0.268, 0.358, 0.258, 0.645, true),
    glassRing(-0.56, 0.264, 0.354, 0.254, 0.63, true),
    glassRing(-0.6, 0.258, 0.35, 0.248, 0.6, true),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [-0.03, -0.59], pillar: [-0.02, -0.06], belt: [-0.02, -0.6], inset: 0.006 })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.01
  const sideX = (z: number) => glass.near(z).pts[2][0]
  // A roof rail with little silver finials, and the luggage strap across it.
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * (sideX(-0.3) - 0.03), roofY(-0.08) + 0.018, -0.08], [sd * (sideX(-0.3) - 0.03), roofY(-0.54) + 0.018, -0.54], 0.004)
  for (const sd of SIDES) for (const z of [-0.08, -0.31, -0.54]) {
    const x = sd * (sideX(-0.3) - 0.03)
    k.add('chrome', new CylinderGeometry(0.003, 0.003, 0.018, 6), [x, roofY(z) + 0.009, z])
    k.add('chrome', new SphereGeometry(0.007, 8, 6), [x, roofY(z) + 0.02, z])
  }
  // The cabin's sides: oval opera windows in black frames on the rear quarter (painted over the
  // glass), the door with its silver handle, and a black pillar each side of it.
  for (const sd of SIDES) {
    const x = sd * (sideX(-0.48) + 0.004)
    const q: [number, number][] = []
    for (let i = 0; i <= 10; i++) q.push([-0.43 - (0.17 * i) / 10, 0.36])
    for (let i = 10; i >= 0; i--) q.push([-0.43 - (0.17 * i) / 10, roofY(-0.43 - (0.17 * i) / 10) - 0.012])
    k.add('paint', slab(q.map(([z, y]) => [-sd * z, y]), 0.01), [x, 0, 0], [0, (sd * Math.PI) / 2, 0])
    const oval: [number, number][] = []
    const ovalIn: [number, number][] = []
    for (let i = 0; i < 20; i++) {
      const a = (i / 20) * Math.PI * 2
      oval.push([Math.cos(a) * 0.05, Math.sin(a) * 0.07])
      ovalIn.push([Math.cos(a) * 0.04, Math.sin(a) * 0.06])
    }
    k.add('black', frame(oval, ovalIn, 0.006), [sd * (sideX(-0.51) + 0.012), 0.5, -0.51], [0, (sd * Math.PI) / 2, 0])
    k.add('glass', poly(ovalIn), [sd * (sideX(-0.51) + 0.011), 0.5, -0.51], [0, (sd * Math.PI) / 2, 0])
    h.bar(k, 'black', [sd * (sideX(-0.42) + 0.004), 0.36, -0.42], [sd * (sideX(-0.42) + 0.004), roofY(-0.42) - 0.01, -0.42], 0.016)
    h.bar(k, 'black', [sd * (sideX(-0.2) + 0.004), 0.36, -0.2], [sd * (sideX(-0.2) + 0.004), roofY(-0.2) - 0.01, -0.2], 0.012)
    S.wall('chrome', rbox(0.045, 0.01, 0.008, 0.004), sd, -0.37, 0.31, 0.004)
    S.wall('dark', plane(0.004, 0.2), sd, -0.06, 0.23, 0.003)
    S.wall('dark', plane(0.004, 0.2), sd, -0.41, 0.23, 0.003)
    // A coach lantern on each front corner of the cabin: bracket, a square glass lamp, a silver
    // roof with a ball finial.
    const lx = sd * (sideX(-0.03) + 0.034)
    h.bar(k, 'chrome', [sd * (sideX(-0.03) + 0.004), 0.46, -0.03], [lx, 0.46, -0.03], 0.006)
    k.add('chrome', rbox(0.036, 0.008, 0.036, 0.002), [lx, 0.432, -0.03])
    k.add('lamp', box(0.026, 0.05, 0.026), [lx, 0.462, -0.03])
    for (const [dx, dz] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) k.add('black', box(0.004, 0.054, 0.004), [lx + dx * 0.014, 0.462, -0.03 + dz * 0.014])
    k.add('chrome', new ConeGeometry(0.026, 0.024, 4), [lx, 0.5, -0.03], [0, Math.PI / 4, 0])
    k.add('chrome', new SphereGeometry(0.008, 8, 6), [lx, 0.518, -0.03])
  }

  // The cabin's back: a painted panel with a small oval window, as a coach's.
  {
    const bz = -0.604
    const top = roofY(-0.6) - 0.012
    const w = sideX(-0.6) * 2 - 0.006
    k.add('paint', rbox(w, top - 0.355, 0.008, 0.004), [0, (top + 0.355) / 2, bz])
    const o: [number, number][] = []
    const oi: [number, number][] = []
    for (let i = 0; i < 20; i++) {
      const a = (i / 20) * Math.PI * 2
      o.push([Math.cos(a) * 0.07, Math.sin(a) * 0.045])
      oi.push([Math.cos(a) * 0.06, Math.sin(a) * 0.036])
    }
    k.add('black', frame(o, oi, 0.006), [0, 0.53, bz - 0.006], [0, Math.PI, 0])
    k.add('glass', poly(oi), [0, 0.53, bz - 0.005], [0, Math.PI, 0])
  }

  // Inside the cabin: a buttoned bench facing forward, curtains tied back at the corners.
  k.add('seat', rbox(0.44, 0.06, 0.16, 0.02), [0, 0.2, -0.46])
  k.add('seat', rbox(0.44, 0.2, 0.05, 0.02), [0, 0.32, -0.55])
  for (let i = 0; i < 5; i++) k.add('dark', new SphereGeometry(0.006, 6, 4), [-0.16 + i * 0.08, 0.34, -0.524])
  // Lace curtains half drawn in every window, gathered at each side of the glass under a pelmet
  // (laid on the glass, so they show however the glass is drawn; they break up the glass, as a
  // coach's windows should).
  for (const sd of SIDES) {
    for (const [z0, z1] of [[-0.07, -0.19], [-0.215, -0.41]] as [number, number][]) {
      for (let i = 0; i < 3; i++) {
        const fold = (i % 2) * 0.002
        k.add('cream', rbox(0.006, 0.2, 0.022, 0.003), [sd * (sideX(z0) + 0.003 + fold), 0.47, z0 - 0.012 - i * 0.017])
        k.add('cream', rbox(0.006, 0.2, 0.022, 0.003), [sd * (sideX(z1) + 0.003 + fold), 0.47, z1 + 0.012 + i * 0.017])
      }
      k.add('cream', rbox(0.006, 0.035, Math.abs(z1 - z0) - 0.01, 0.003), [sd * (sideX((z0 + z1) / 2) + 0.004), roofY((z0 + z1) / 2) - 0.04, (z0 + z1) / 2])
      for (const z of [z0 - 0.04, z1 + 0.04]) k.add('chrome', new SphereGeometry(0.005, 6, 4), [sd * (sideX(z) + 0.008), 0.44, z])
    }
  }
  for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('cream', rbox(0.02, 0.2, 0.006, 0.003), [sd * (0.21 - i * 0.017), 0.47, -0.017 + (i % 2) * 0.002])
  k.add('cream', rbox(0.46, 0.035, 0.006, 0.003), [0, roofY(-0.02) - 0.04, -0.016])

  // The driver's bench, open to the sky: a buttoned leather seat and back, a raked steering
  // column with a big wheel, a brass-bound dash board, the upright windscreen on its frame, and a
  // bulb horn by the driver's hand.
  k.add('seat', rbox(0.46, 0.06, 0.15, 0.02), [0, 0.22, 0.06])
  k.add('seat', rbox(0.46, 0.16, 0.04, 0.02), [0, 0.32, -0.01], [-0.15, 0, 0])
  for (let i = 0; i < 5; i++) k.add('dark', new SphereGeometry(0.005, 6, 4), [-0.16 + i * 0.08, 0.34, 0.012])
  k.add('wood', rbox(0.42, 0.07, 0.03, 0.01), [0, 0.33, 0.27])
  for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.006, 12), [sd * 0.08, 0.34, 0.287], [Math.PI / 2, 0, 0])
  h.bar(k, 'black', [0.12, 0.2, 0.3], [0.12, 0.38, 0.16], 0.012)
  k.add('wood', new TorusGeometry(0.07, 0.008, 6, 24), [0.12, 0.385, 0.155], [Math.PI / 2 - 0.6, 0, 0])
  for (let i = 0; i < 3; i++) {
    const a = (i / 3) * Math.PI * 2
    const v: V3 = [0.12 + Math.cos(a) * 0.065, 0.385 + Math.sin(a) * 0.065 * Math.cos(0.6), 0.155 + Math.sin(a) * 0.065 * Math.sin(0.6)]
    h.bar(k, 'chrome', [0.12, 0.385, 0.155], v, 0.004)
  }
  const ws: [number, number][] = [[-0.21, 0], [0.21, 0], [0.21, 0.13], [-0.21, 0.13]]
  const wsIn: [number, number][] = [[-0.195, 0.012], [0.195, 0.012], [0.195, 0.118], [-0.195, 0.118]]
  k.add('chrome', frame(ws, wsIn, 0.01), [0, 0.35, 0.3])
  k.add('glass', poly(wsIn), [0, 0.35, 0.299])
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.212, 0.335, 0.3], [sd * 0.212, 0.49, 0.3], 0.006)
  k.add('chrome', box(0.42, 0.006, 0.008), [0, 0.415, 0.3])
  {
    const hx = 0.27
    tube(k, 'chrome', [[hx, 0.34, 0.2], [hx + 0.02, 0.36, 0.26], [hx + 0.024, 0.37, 0.36], [hx + 0.02, 0.35, 0.44]], 0.006, 16, 6)
    k.add('chrome', new ConeGeometry(0.03, 0.06, 14, 1, true), [hx + 0.02, 0.35, 0.47], [-Math.PI / 2, 0, 0])
    k.add('black', new SphereGeometry(0.022, 10, 8), [hx - 0.004, 0.335, 0.19])
  }

  // The bonnet: a centre hinge, rows of louvres down each side, and the scuttle's silver lip.
  if (!fit.hood) {
    k.add('chrome', box(0.008, 0.006, 0.46), [0, S.y(0, 0.56) + 0.003, 0.56])
  }
  for (const sd of SIDES) {
    for (let i = 0; i < 10; i++) S.wall('dark', plane(0.012, 0.06), sd, 0.42 + i * 0.035, 0.24, 0.003)
    S.wall('chrome', plane(0.44, 0.006), sd, 0.56, 0.29, 0.003)
  }
  k.add('chrome', box(0.4, 0.008, 0.012), [0, 0.348, 0.3])

  // The face: an upright silver radiator shell with a fine black honeycomb, a filler cap with the
  // ghost mascot on it (a little sheet ghost, arms out), and two big drum headlamps on forks.
  const rad: [number, number][] = [[-0.13, 0], [0.13, 0], [0.13, 0.2], [0.09, 0.225], [0, 0.232], [-0.09, 0.225], [-0.13, 0.2]]
  const radIn: [number, number][] = [[-0.112, 0.014], [0.112, 0.014], [0.112, 0.19], [0, 0.212], [-0.112, 0.19]]
  k.add('chrome', frame(rad, radIn, 0.03), [0, 0.12, fz + 0.012])
  k.add('black', poly(radIn), [0, 0.12, fz + 0.002])
  for (let i = 0; i < 9; i++) k.add('dark', box(0.22, 0.003, 0.004), [0, 0.15 + i * 0.019, fz + 0.004])
  for (let i = 0; i < 12; i++) k.add('dark', box(0.003, 0.18, 0.004), [-0.1 + i * 0.018, 0.225, fz + 0.004])
  const capY = 0.12 + 0.232
  k.add('chrome', new CylinderGeometry(0.018, 0.022, 0.016, 14), [0, capY + 0.008, fz + 0.01])
  k.add('cream', new SphereGeometry(0.016, 12, 10), [0, capY + 0.046, fz + 0.01])
  k.add('cream', new ConeGeometry(0.024, 0.04, 14, 1, true), [0, capY + 0.03, fz + 0.01])
  for (const sd of SIDES) k.add('cream', new SphereGeometry(0.007, 8, 6), [sd * 0.022, capY + 0.032, fz + 0.01], [0, 0, 0], [1.4, 0.8, 0.8])
  for (const sd of SIDES) k.add('black', new SphereGeometry(0.003, 6, 4), [sd * 0.006, capY + 0.05, fz + 0.025])
  for (const sd of SIDES) {
    const lx = sd * 0.215
    const ly = 0.33
    const lz = fz - 0.02
    h.bar(k, 'chrome', [sd * 0.15, 0.24, fz - 0.05], [lx, ly - 0.05, lz], 0.008)
    k.add('chrome', new TorusGeometry(0.052, 0.006, 6, 18), [lx, ly, lz - 0.02], [0, 0, 0])
    k.add('chrome', new CylinderGeometry(0.052, 0.046, 0.07, 18, 1, true), [lx, ly, lz - 0.05], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.046, 18), [lx, ly, lz - 0.085], [0, Math.PI, 0])
    lampPod(k, lx, ly, lz - 0.014, 0.048, 1)
    k.add('chrome', new SphereGeometry(0.012, 8, 6), [lx, ly + 0.058, lz - 0.05])
  }
  // A silver starting handle under the radiator, and a slim bumper bar.
  h.bar(k, 'chrome', [0.04, 0.12, fz + 0.03], [0.04, 0.12, fz + 0.07], 0.008)
  h.bar(k, 'chrome', [0.04, 0.12, fz + 0.07], [0.04, 0.06, fz + 0.08], 0.008)
  if (!fit.kit) {
    k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.62, 12), [0, 0.11, fz + 0.1], [0, 0, Math.PI / 2])
    for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.18, 0.11, fz + 0.1], [sd * 0.14, 0.13, fz - 0.01], 0.008)
  }

  // Wings: thin sweeping mudguards over all four tyres, running down into the running boards that
  // join them, with a ribbed tread on top. The silver ghost line glows under each board.
  const R = r + 0.03
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  const arc = (ri: number, ro: number, from: number, to: number, seg = 22): [number, number][] => {
    const out: [number, number][] = []
    for (let i = 0; i <= seg; i++) {
      const a = from + ((to - from) * i) / seg
      out.push([Math.cos(a) * ro, Math.sin(a) * ro])
    }
    for (let i = seg; i >= 0; i--) {
      const a = from + ((to - from) * i) / seg
      out.push([Math.cos(a) * ri, Math.sin(a) * ri])
    }
    return out
  }
  const x0 = 0.28
  const x1 = 0.42
  const mid = (x0 + x1) / 2
  const wingIn = r + 0.022
  const wingOut = r + 0.034
  for (const sd of SIDES) {
    // (Each arc is turned a quarter onto the car's side: its angle 0 points back, pi forward.)
    // Front wing: from just ahead of the tyre, over it, and sweeping back down to the board.
    k.add('paint', slab(arc(wingIn, wingOut, -0.55, Math.PI + 0.2), x1 - x0), [sd * mid, r, wz], [0, Math.PI / 2, 0])
    k.add('black', slab(arc(wingIn - 0.006, wingIn, -0.5, Math.PI + 0.15), x1 - x0 - 0.01), [sd * (mid + 0.002), r, wz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(arc(wingOut - 0.002, wingOut + 0.006, -0.5, Math.PI + 0.15), 0.005), [sd * (x1 + 0.001), r, wz], [0, Math.PI / 2, 0])
    // Rear wing: down from the board, over the tyre, ending just behind it.
    k.add('paint', slab(arc(wingIn, wingOut, -0.2, Math.PI + 0.55), x1 - x0), [sd * mid, r, -wz], [0, Math.PI / 2, 0])
    k.add('black', slab(arc(wingIn - 0.006, wingIn, -0.15, Math.PI + 0.5), x1 - x0 - 0.01), [sd * (mid + 0.002), r, -wz], [0, Math.PI / 2, 0])
    k.add('chrome', slab(arc(wingOut - 0.002, wingOut + 0.006, -0.15, Math.PI + 0.5), 0.005), [sd * (x1 + 0.001), r, -wz], [0, Math.PI / 2, 0])
    // The running board between them (the wings' ends land on it), its treads, the glow beneath.
    const by = r + Math.sin(-0.55) * wingOut + 0.006
    const bz0 = wz - Math.cos(0.55) * wingOut
    const bz1 = -wz + Math.cos(0.55) * wingOut
    const blen = bz0 - bz1
    k.add('paint', rbox(x1 - x0, 0.014, blen + 0.02, 0.005), [sd * mid, by, (bz0 + bz1) / 2])
    for (let i = 0; i < 3; i++) k.add('black', box(0.008, 0.004, blen - 0.04), [sd * (x0 + 0.03 + i * 0.035), by + 0.009, (bz0 + bz1) / 2])
    k.add('display', box(0.006, 0.004, blen - 0.02), [sd * (x1 - 0.006), by - 0.009, (bz0 + bz1) / 2])
    for (const z of [bz0 - 0.04, bz1 + 0.04]) h.bar(k, 'black', [sd * (x0 + 0.01), by - 0.006, z], [sd * 0.22, 0.13, z], 0.01)
  }

  // Flanks: the glowing ghost line from the scuttle to the tail, a silver belt over it, door
  // lines and a handle on the driver's door, and a Grimsworth raven crest on the cabin door.
  for (const sd of SIDES) {
    S.wall('display', plane(1.0, 0.007), sd, -0.26, 0.255, 0.003)
    S.wall('chrome', plane(1.0, 0.004), sd, -0.26, 0.27, 0.003)
    S.wall('dark', plane(0.004, 0.16), sd, 0.2, 0.2, 0.003)
    S.wall('chrome', rbox(0.04, 0.01, 0.008, 0.004), sd, 0.16, 0.29, 0.004)
    S.wall('chrome', new CylinderGeometry(0.03, 0.03, 0.004, 18), sd, -0.24, 0.2, 0.004, 0)
    S.wall('black', disc(0.024, 18), sd, -0.24, 0.2, 0.007)
    const bird: [number, number][] = [[-0.018, -0.004], [-0.006, 0.006], [0.004, 0.004], [0.016, 0.014], [0.012, 0.002], [0.02, -0.006], [0.006, -0.004], [-0.004, -0.012]]
    S.wall('chrome', poly(bird), sd, -0.24, 0.2, 0.009)
  }

  // The back: a leather-strapped trunk on a rack, the spare wheel standing on it, small round
  // tail lamps either side, and a slim bumper.
  k.add('dark', rbox(0.38, 0.13, 0.12, 0.012), [0, 0.32, tz - 0.05])
  k.add('dark', rbox(0.39, 0.02, 0.13, 0.008), [0, 0.39, tz - 0.05])
  for (const sd of SIDES) {
    k.add('seat', box(0.03, 0.135, 0.122), [sd * 0.11, 0.32, tz - 0.05])
    k.add('chrome', box(0.024, 0.018, 0.004), [sd * 0.11, 0.3, tz - 0.112])
  }
  for (const sd of SIDES) h.bar(k, 'chrome', [sd * 0.17, 0.24, tz + 0.01], [sd * 0.17, 0.24, tz - 0.12], 0.008)
  k.add('black', new TorusGeometry(0.085, 0.03, 10, 24), [0, 0.5, tz - 0.06], [0, 0, 0])
  k.add('chrome', new CylinderGeometry(0.06, 0.06, 0.03, 20), [0, 0.5, tz - 0.06], [Math.PI / 2, 0, 0])
  k.add('chrome', new SphereGeometry(0.02, 10, 8), [0, 0.5, tz - 0.08])
  for (const sd of SIDES) {
    h.bar(k, 'chrome', [sd * 0.2, 0.3, tz + 0.01], [sd * 0.25, 0.3, tz - 0.02], 0.006)
    k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.02, 14), [sd * 0.25, 0.3, tz - 0.03], [Math.PI / 2, 0, 0])
    k.add('tail', disc(0.019, 14), [sd * 0.25, 0.3, tz - 0.041], [0, Math.PI, 0])
  }
  if (!fit.kit) k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.6, 12), [0, 0.12, tz - 0.08], [0, 0, Math.PI / 2])
  if (!fit.exhaust) {
    tube(k, 'chrome', [[0.14, 0.1, -0.2], [0.15, 0.09, -0.5], [0.16, 0.09, tz - 0.02]], 0.012, 12, 8)
    k.add('black', disc(0.01, 12), [0.16, 0.09, tz - 0.021], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
