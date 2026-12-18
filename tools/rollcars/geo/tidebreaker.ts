import { CircleGeometry, ConeGeometry, CylinderGeometry, LatheGeometry, SphereGeometry, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, arch, box, disc, frame, poly, slab, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, band, beam, sheet, stripes, tube, type V3 } from './kit'

// Tidebreaker: the Shipwreck Cove's prize (Roblox only), a pirate ship made into a hot rod. A
// narrow varnished-teak hull planked in strakes with light caulk seams, its keel sweeping up into
// a raked bow carrying a gilded sea serpent for a figurehead, big wheels standing clear under
// cycle fenders, a blower through the foredeck, brass portholes, rails and rivets, cannons run
// out through the gunports, an open cockpit steered by a ship's wheel, a raised poop deck behind
// with a balustrade, and the stern: gallery windows in carved gilt, a rudder, stern lanterns and
// two stern-chaser cannons for pipes. Above it all one mast with a torn canvas sail for a wing,
// shrouds, a forestay strung with pennants and the Jolly Roger. Our own drawing; the name is
// invented.

export const TIDEBREAKER = { len: 1.6, wid: 0.86, wheel: 0.16, track: 0.35, tyre: 0.15 }

// A hull half ring: keel, the bilge curving out, an upright topside to the gunwale, a capping
// rail, then the deck (crowned, or sunk low for the cockpit).
function hull(z: number, W: number, yk: number, ysh: number, deck: 'fore' | 'tub' | 'poop'): Section {
  const t = Math.min(0.024, W * 0.45)
  const top = deck === 'tub' ? 0.185 : ysh + (deck === 'fore' ? 0.034 : 0.012)
  const pts: Pt[] = [
    [0, yk], [W * 0.5, yk + 0.008, true], [W, yk + (ysh - yk) * 0.42], [W, ysh, true],
    [W - 0.003, ysh + 0.016, true], [W - t, ysh + 0.016, true],
    deck === 'tub' ? [W - t - 0.006, top, true] : [W * 0.5, top - (deck === 'fore' ? 0.006 : 0)], [0, top],
  ]
  return { z, pts }
}

// The turn that points a cylinder (along y) from a to b.
function dirEuler(a: V3, b: V3): V3 {
  const dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2]
  const len = Math.hypot(dx, dy, dz) || 1
  return [Math.atan2(dz, dy), 0, -Math.asin(Math.max(-1, Math.min(1, dx / len)))]
}
function rod(k: Kit, part: Part, a: V3, b: V3, r0: number, r1 = r0, seg = 10) {
  const len = Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2])
  k.add(part, new CylinderGeometry(r1, r0, len, seg), [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], dirEuler(a, b))
}

export function tidebreakerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = TIDEBREAKER.wheel
  const wz = TIDEBREAKER.len * 0.33
  const tx = TIDEBREAKER.track
  const fz = 0.8
  const tz = -0.8

  // The hull: a raked bow, the sheer dipping to the cockpit and climbing to a high stern.
  const loft = new Loft([
    hull(fz, 0.016, 0.34, 0.43, 'fore'),
    hull(0.775, 0.07, 0.225, 0.415, 'fore'),
    hull(0.72, 0.13, 0.145, 0.398, 'fore'),
    hull(0.64, 0.178, 0.1, 0.375, 'fore'),
    hull(0.52, 0.206, 0.085, 0.352, 'fore'),
    hull(0.36, 0.222, 0.08, 0.332, 'fore'),
    hull(0.2, 0.228, 0.08, 0.322, 'fore'),
    hull(0.14, 0.23, 0.08, 0.318, 'fore'),
    hull(0.1, 0.231, 0.08, 0.316, 'tub'),
    hull(-0.1, 0.233, 0.08, 0.318, 'tub'),
    hull(-0.25, 0.233, 0.082, 0.33, 'tub'),
    hull(-0.3, 0.233, 0.084, 0.36, 'poop'),
    hull(-0.42, 0.232, 0.086, 0.386, 'poop'),
    hull(-0.6, 0.23, 0.1, 0.41, 'poop'),
    hull(-0.74, 0.226, 0.15, 0.43, 'poop'),
    hull(tz, 0.222, 0.2, 0.44, 'poop'),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  const P = (z: number) => loft.near(z).pts
  // Where the hull's skin stands at height y (x out from the middle), and the gunwale's height.
  const hx = (z: number, y: number) => {
    const p = P(z)
    for (let j = 0; j < 3; j++) if (y <= p[j + 1][1]) return p[j][0] + ((p[j + 1][0] - p[j][0]) * (y - p[j][1])) / Math.max(1e-6, p[j + 1][1] - p[j][1])
    return p[3][0]
  }
  const gun = (z: number) => P(z)[3][1]
  const keel = (z: number) => P(z)[0][1]
  // A line along the hull at a fraction f of the way up from keel to gunwale (a strake seam).
  const strake = (sd: number, f: number, z0: number, z1: number, part: Part, rr: number, out: number, n = 16, rad = 4) => {
    const pts: V3[] = []
    for (let i = 0; i <= n; i++) {
      const z = z0 + ((z1 - z0) * i) / n
      const y = keel(z) + (gun(z) - keel(z)) * f
      pts.push([sd * (hx(z, y) + out), y, z])
    }
    tube(k, part, pts, rr, Math.round(n * 1.5), rad)
  }

  // Planking: light caulk seams between the strakes, a brass wale with rivets, a brass capping rail.
  for (const sd of SIDES) {
    for (const f of [0.16, 0.3, 0.45, 0.6, 0.74]) strake(sd, f, 0.77 - (1 - f) * 0.05, tz + 0.006, 'wood', 0.0022, 0.0018)
    strake(sd, 0.87, 0.792, tz + 0.004, 'waffle', 0.0055, 0.003, 20, 5)
    for (let z = 0.7; z > tz + 0.02; z -= 0.075) {
      const y = keel(z) + (gun(z) - keel(z)) * 0.87
      k.add('waffle', new SphereGeometry(0.0055, 6, 4), [sd * (hx(z, y) + 0.008), y, z])
    }
    const cap: V3[] = []
    for (let i = 0; i <= 24; i++) {
      const z = 0.795 + ((tz + 0.003 - 0.795) * i) / 24
      const p = P(z)
      cap.push([sd * (p[4][0] - 0.002), p[4][1] + 0.002, z])
    }
    tube(k, 'waffle', cap, 0.005, 48, 5)
    // Staggered butt joints across the strakes.
    for (let i = 0; i < 9; i++) {
      const z = 0.3 - i * 0.09
      const f = [0.23, 0.52, 0.38, 0.67][i % 4]
      const y = keel(z) + (gun(z) - keel(z)) * f
      k.add('wood', box(0.004, (gun(z) - keel(z)) * 0.13, 0.003), [sd * (hx(z, y) + 0.0015), y, z])
    }
  }

  // Brass portholes along each flank, glass behind a bolted ring.
  for (const sd of SIDES) for (const z of [0.25, 0.06, -0.13]) {
    const y = keel(z) + (gun(z) - keel(z)) * 0.6
    S.wall('glass', disc(0.019, 14), sd, z, y, 0.003)
    S.wall('waffle', new TorusGeometry(0.022, 0.006, 6, 16), sd, z, y, 0.004)
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2
      k.add('waffle', new SphereGeometry(0.0035, 5, 3), [sd * (S.side(z) + 0.009), y + Math.sin(a) * 0.022, z + Math.cos(a) * 0.022])
    }
  }

  // Gunports with cannons run out, angled aft; their lids propped open above.
  for (const sd of SIDES) for (const z of [0.18, -0.05]) {
    const y = gun(z) - 0.035
    S.wall('black', box(0.05, 0.04, 0.004), sd, z, y, 0.003)
    S.wall('paint', box(0.054, 0.006, 0.04), sd, z, y + 0.024, 0.02)
    const a: V3 = [sd * (S.side(z) - 0.01), y, z]
    const b: V3 = [sd * (S.side(z) + 0.07), y + 0.006, z - 0.03]
    rod(k, 'black', a, b, 0.014, 0.011, 10)
    k.add('black', new TorusGeometry(0.012, 0.004, 5, 10), b, dirEuler(a, b).map((v, i) => (i === 0 ? v + Math.PI / 2 : v)) as V3)
  }

  // The bow: a gilded sea serpent rising off the stem, gilt scrolls down the bow, an anchor
  // hung each side from a brass hawse ring, and a brass ram along the foot of the stem.
  const neck: V3[] = [[0, 0.4, 0.79], [0, 0.45, 0.81], [0, 0.51, 0.815], [0, 0.545, 0.8], [0, 0.56, 0.78]]
  for (let i = 0; i + 1 < neck.length; i++) {
    const r0 = 0.03 - i * 0.004, r1 = 0.03 - (i + 1) * 0.004
    rod(k, 'waffle', neck[i], neck[i + 1], r0, r1, 12)
    k.add('waffle', new SphereGeometry(r1, 10, 8), neck[i + 1])
  }
  // The head looks forward: a long snout, an open jaw, red eyes, swept horns, a crest down the neck.
  k.add('waffle', new SphereGeometry(1, 12, 9), [0, 0.57, 0.79], [0, 0, 0], [0.03, 0.027, 0.04])
  k.add('waffle', new ConeGeometry(0.018, 0.05, 10), [0, 0.575, 0.822], [Math.PI / 2, 0, 0])
  k.add('waffle', new ConeGeometry(0.012, 0.04, 8), [0, 0.553, 0.815], [Math.PI / 2 + 0.35, 0, 0])
  for (const sd of SIDES) {
    k.add('tail', new SphereGeometry(0.0055, 6, 4), [sd * 0.017, 0.582, 0.815])
    k.add('waffle', new ConeGeometry(0.006, 0.045, 6), [sd * 0.016, 0.6, 0.772], [-0.9, 0, -sd * 0.3])
    k.add('waffle', slab([[0, 0], [0.03, 0.012], [0.05, -0.006], [0.028, -0.004]], 0.003), [sd * 0.022, 0.565, 0.79], [0, (-sd * Math.PI) / 2 - sd * 0.25, 0])
  }
  k.add('waffle', slab([[0.0, 0.0], [0.03, 0.028], [0.05, 0.004], [0.08, 0.03], [0.1, 0.0], [0.13, 0.02], [0.14, -0.04], [0.0, -0.04]], 0.004), [0, 0.53, 0.772], [0, -Math.PI / 2, 1.35])
  for (const sd of SIDES) {
    const scroll = (pts: [number, number][], rr: number) => tube(k, 'waffle', pts.map(([z, y]) => [sd * (hx(z, y) + 0.004), y, z] as V3), rr, 24, 5)
    scroll([[0.785, 0.4], [0.75, 0.39], [0.7, 0.37], [0.66, 0.345], [0.64, 0.33], [0.655, 0.315], [0.675, 0.325], [0.668, 0.34]], 0.004)
    scroll([[0.77, 0.34], [0.73, 0.31], [0.7, 0.285], [0.69, 0.27], [0.705, 0.262], [0.715, 0.275]], 0.0035)
    // Hawse ring and the anchor hung under it, flukes up against the hull.
    const az = 0.6
    k.add('waffle', new TorusGeometry(0.014, 0.004, 5, 12), [sd * (S.side(az) + 0.006), gun(az) - 0.02, az], [0, Math.PI / 2 + sd * S.yaw(az), 0])
    const ax = sd * (S.side(az) + 0.013)
    k.add('black', new TorusGeometry(0.01, 0.003, 4, 10), [ax, gun(az) - 0.05, az], [0, Math.PI / 2, 0])
    k.add('black', box(0.006, 0.1, 0.01), [ax, gun(az) - 0.105, az])
    k.add('black', box(0.006, 0.008, 0.06), [ax, gun(az) - 0.07, az])
    k.add('black', new TorusGeometry(0.03, 0.005, 4, 12, Math.PI), [ax, gun(az) - 0.125, az], [0, Math.PI / 2, Math.PI])
    for (const dz of [-0.03, 0.03]) k.add('black', new ConeGeometry(0.01, 0.022, 4), [ax, gun(az) - 0.118, az + dz])
  }
  if (!fit.kit) {
    k.add('waffle', new ConeGeometry(0.02, 0.09, 10), [0, 0.19, 0.775], [Math.PI / 2 + 0.25, 0, 0], [1, 1, 0.7])
    for (const sd of SIDES) {
      rod(k, 'chrome', [sd * 0.18, 0.13, 0.5], [sd * (tx - 0.04), r, wz], 0.008)
      rod(k, 'chrome', [sd * 0.18, 0.13, -0.48], [sd * (tx - 0.04), r, -wz], 0.008)
    }
  }
  // Dropped front axle and rear axle housing, out to the hubs.
  rod(k, 'black', [-(tx - 0.05), r, wz], [tx - 0.05, r, wz], 0.012)
  rod(k, 'black', [-(tx - 0.05), r, -wz], [tx - 0.05, r, -wz], 0.016)
  k.add('black', rbox(0.16, 0.04, 0.06, 0.012), [0, r, -wz])

  // Cycle fenders: teak, edged in brass, on brass stays.
  const arc = (ri: number, ro: number, a0: number, a1: number, seg = 16): [number, number][] => {
    const out: [number, number][] = []
    for (let i = 0; i <= seg; i++) { const a = a0 + ((a1 - a0) * i) / seg; out.push([Math.cos(a) * ro, Math.sin(a) * ro]) }
    for (let i = seg; i >= 0; i--) { const a = a0 + ((a1 - a0) * i) / seg; out.push([Math.cos(a) * ri, Math.sin(a) * ri]) }
    return out
  }
  for (const [zz, a0, a1] of [[wz, 0.25, 2.6], [-wz, 0.3, 2.9]] as [number, number, number][]) for (const sd of SIDES) {
    const w = TIDEBREAKER.tyre + 0.03
    k.add('paint', slab(arc(r + 0.02, r + 0.03, a0, a1), w), [sd * tx, r, zz], [0, -Math.PI / 2, 0])
    k.add('waffle', slab(arc(r + 0.016, r + 0.034, a0, a1), 0.006), [sd * (tx + w / 2 + 0.004), r, zz], [0, -Math.PI / 2, 0])
    for (const a of [a0 + 0.3, a1 - 0.3]) {
      const fy = r + Math.sin(a) * (r + 0.02), fzz = zz - Math.cos(a) * (r + 0.02)
      rod(k, 'waffle', [sd * (S.side(fzz) - 0.004), Math.min(fy - 0.03, gun(fzz) - 0.02), fzz], [sd * (tx - 0.04), fy, fzz], 0.0045, 0.0045, 6)
    }
  }

  // Foredeck: caulked deck seams, a blower and stacks through it, lamps in brass buckets.
  for (const x of [-0.13, -0.1, 0.1, 0.13]) band(k, S, 'wood', x, 0.004, Math.abs(x) > 0.11 ? 0.56 : 0.66, 0.16, 8, 0.003)
  stripes(k, S, 0.7, 0.16)
  if (!fit.hood) {
    const by = S.y(0, 0.38)
    k.add('black', rbox(0.15, 0.03, 0.17, 0.01), [0, by + 0.01, 0.38])
    k.add('waffle', rbox(0.12, 0.06, 0.12, 0.012), [0, by + 0.05, 0.38])
    for (let i = 0; i < 4; i++) k.add('black', box(0.122, 0.004, 0.006), [0, by + 0.035 + i * 0.012, 0.442])
    k.add('chrome', rbox(0.09, 0.02, 0.09, 0.008), [0, by + 0.09, 0.38])
    for (const x of [-0.025, 0.025]) for (const z of [0.355, 0.405]) {
      k.add('chrome', new CylinderGeometry(0.014, 0.011, 0.04, 12, 1, true), [x, by + 0.12, z])
      k.add('black', disc(0.01, 10), [x, by + 0.139, z], [-Math.PI / 2, 0, 0])
    }
  }
  for (const sd of SIDES) {
    const lz = 0.6, lx = sd * 0.1, ly = S.y(0.1, lz)
    rod(k, 'waffle', [lx, ly - 0.004, lz], [lx, ly + 0.05, lz], 0.006)
    const prof = [[0.001, -0.04], [0.016, -0.038], [0.026, -0.028], [0.03, -0.012], [0.03, 0]].map(([a, b]) => new Vector2(a, b))
    const g = new LatheGeometry(prof, 14)
    g.rotateX(Math.PI / 2)
    k.add('waffle', g, [lx, ly + 0.075, lz])
    k.add('lamp', disc(0.026, 14), [lx, ly + 0.075, lz + 0.002])
    k.add('waffle', new TorusGeometry(0.029, 0.004, 4, 16), [lx, ly + 0.075, lz + 0.002])
    k.add('amber', box(0.03, 0.012, 0.004), [sd * (S.side(0.72) + 0.006), gun(0.72) - 0.025, 0.72], [0, sd * (Math.PI / 2 + S.yaw(0.72)), 0])
  }

  // Cockpit: a raked windscreen in a brass frame, a teak dash of brass gauges round a compass
  // binnacle, a ship's wheel to steer by, two buttoned seats.
  const wsY = gun(0.13) + 0.02
  k.add('glass', box(0.36, 0.085, 0.004), [0, wsY + 0.04, 0.125], [-0.35, 0, 0])
  rod(k, 'waffle', [-0.186, wsY + 0.081, 0.11], [0.186, wsY + 0.081, 0.11], 0.005, 0.005, 8)
  for (const sd of SIDES) k.add('waffle', box(0.008, 0.095, 0.008), [sd * 0.184, wsY + 0.04, 0.125], [-0.35, 0, 0])
  k.add('wood', rbox(0.42, 0.06, 0.05, 0.012), [0, 0.28, 0.09])
  for (const x of [-0.13, -0.06, 0.06]) {
    k.add('waffle', new TorusGeometry(0.014, 0.003, 4, 12), [x, 0.29, 0.061])
    k.add('display', disc(0.012, 12), [x, 0.29, 0.0615], [0, Math.PI, 0])
  }
  k.add('waffle', new CylinderGeometry(0.018, 0.022, 0.03, 12), [0.0, 0.325, 0.085])
  k.add('glass', new SphereGeometry(0.017, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), [0, 0.34, 0.085])
  const wx = 0.11, wy = 0.3, wzc = 0.02
  k.add('wood', new TorusGeometry(0.045, 0.005, 5, 18), [wx, wy, wzc], [-0.3, 0, 0])
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2
    k.add('wood', box(0.004, 0.11, 0.005), [wx, wy, wzc], [-0.3, 0, a])
    k.add('waffle', new SphereGeometry(0.006, 6, 4), [wx + Math.cos(a) * 0.058, wy + Math.sin(a) * 0.058 * Math.cos(0.3), wzc + Math.sin(a) * 0.058 * Math.sin(0.3)])
  }
  k.add('waffle', new CylinderGeometry(0.01, 0.01, 0.012, 10), [wx, wy, wzc], [Math.PI / 2 - 0.3, 0, 0])
  rod(k, 'dash', [wx, wy - 0.01, wzc + 0.004], [wx, 0.26, 0.07], 0.006)
  for (const sd of SIDES) h.seat(k, sd * 0.1, 0.185, -0.12, 0.14, 0.13)
  k.add('seat', box(0.4, 0.004, 0.32), [0, 0.19, -0.07])

  // The break of the poop: a carved rail across its front with a little arched door below.
  k.add('waffle', box(0.42, 0.01, 0.01), [0, gun(-0.3) + 0.03, -0.29])
  for (let i = 0; i < 9; i++) k.add('wood', new CylinderGeometry(0.0045, 0.0045, 0.03, 6), [-0.2 + i * 0.05, gun(-0.3) + 0.015, -0.29])

  // Poop deck: deck seams, a balustrade down each side, a coil of rope and a treasure chest.
  for (const x of [-0.16, -0.12, 0.12, 0.16]) band(k, S, 'wood', x, 0.004, -0.34, -0.78, 8, 0.003)
  stripes(k, S, -0.34, -0.78)
  for (const sd of SIDES) {
    const rail: V3[] = []
    for (let z = -0.32; z > -0.795; z -= 0.045) {
      const p = P(z)
      const x = sd * (p[5][0] + 0.008), y = p[5][1]
      k.add('wood', new CylinderGeometry(0.0045, 0.006, 0.045, 6), [x, y + 0.022, z])
      rail.push([x, y + 0.047, z])
    }
    tube(k, 'waffle', rail, 0.0055, 30, 5)
  }
  for (let i = 0; i < 3; i++) k.add('cream', new TorusGeometry(0.03 - i * 0.004, 0.006, 5, 14), [0.11, S.y(0.11, -0.4) + 0.006 + i * 0.01, -0.4], [Math.PI / 2, 0, 0])
  const cy = S.y(0, -0.7)
  k.add('wood', box(0.12, 0.05, 0.07), [-0.08, cy + 0.025, -0.7])
  k.add('wood', rbox(0.12, 0.032, 0.07, 0.012), [-0.08, cy + 0.066, -0.7])
  for (const dx of [-0.04, 0, 0.04]) k.add('waffle', box(0.008, 0.09, 0.076), [-0.08 + dx, cy + 0.042, -0.7])
  k.add('waffle', box(0.016, 0.02, 0.004), [-0.08, cy + 0.04, -0.664])

  // The rig: a mast, a yard with a torn canvas sail bellied out behind it (the wing), shrouds
  // to the rails, a forestay down to the serpent strung with pennants, and the Jolly Roger.
  const mz = -0.5, my0 = S.y(0, mz), top = 0.79
  rod(k, 'wood', [0, my0 - 0.01, mz], [0, top, mz], 0.011, 0.007, 10)
  k.add('waffle', new TorusGeometry(0.014, 0.004, 4, 12), [0, my0 + 0.012, mz], [Math.PI / 2, 0, 0])
  k.add('wood', new CylinderGeometry(0.03, 0.026, 0.026, 12, 1, true), [0, 0.735, mz])
  k.add('wood', new TorusGeometry(0.03, 0.004, 4, 14), [0, 0.748, mz], [Math.PI / 2, 0, 0])
  if (!fit.spoiler) {
    const yy = 0.66, sw = 0.3
    rod(k, 'wood', [-sw - 0.03, yy, mz + 0.012], [sw + 0.03, yy, mz + 0.012], 0.007, 0.007, 8)
    for (const sd of SIDES) k.add('waffle', new SphereGeometry(0.009, 8, 6), [sd * (sw + 0.032), yy, mz + 0.012])
    const hem = [0.48, 0.505, 0.47, 0.52, 0.49, 0.56, 0.51, 0.47, 0.5]
    const grid: V3[][] = []
    for (let i = 0; i <= 5; i++) {
      const u = i / 5
      const row: V3[] = []
      for (let j = 0; j < hem.length; j++) {
        const v = j / (hem.length - 1)
        const y = yy - 0.006 + (hem[j] - yy + 0.006) * u
        const ripple = j === 5 ? 0.02 * u * u : 0
        row.push([(-sw + 2 * sw * v) * (1 - 0.06 * u), y + ripple, mz - 0.004 - 0.07 * Math.sin(Math.PI * v) * Math.sin(Math.PI * (0.15 + 0.7 * u))])
      }
      grid.push(row)
    }
    k.add('cream', sheet(grid, [0, 0, -1]))
    k.add('cream', sheet(grid, [0, 0, 1]))
    // Its sheets: ropes from the clews down to the rails.
    for (const sd of SIDES) tube(k, 'wood', [[sd * sw * 0.94, hem[sd < 0 ? 0 : hem.length - 1], mz - 0.004], [sd * 0.2, gun(-0.62) + 0.06, -0.62]], 0.0025, 4, 4)
  }
  for (const sd of SIDES) for (const z of [-0.42, -0.58]) beam(k, 'black', [0, top - 0.06, mz], [sd * 0.22, gun(z) + 0.05, z], 0.003)
  beam(k, 'black', [0, top - 0.02, mz], [0, gun(tz) + 0.05, tz + 0.01], 0.003)
  const sx = 0.008, stay0: V3 = [sx, top - 0.03, mz], stay1: V3 = [sx, 0.585, 0.79]
  beam(k, 'black', stay0, stay1, 0.003)
  const flags: Part[] = ['tail', 'amber', 'cream', 'mint', 'tail', 'amber', 'cream']
  flags.forEach((part, i) => {
    const t = 0.12 + i * 0.11
    const p: V3 = [sx, stay0[1] + (stay1[1] - stay0[1]) * t, stay0[2] + (stay1[2] - stay0[2]) * t]
    for (const sd of SIDES) k.add(part, poly([[-0.016, 0], [0.016, 0], [0, -0.035]]), [sx + sd * 0.0012, p[1] - 0.002, p[2]], [0, (sd * Math.PI) / 2, 0])
  })
  const flag: [number, number][] = [[0, 0], [0.11, 0.01], [0.1, -0.035], [0.11, -0.07], [0, -0.065]]
  for (const sd of SIDES) {
    k.add('black', poly(flag), [sd * 0.001, top, mz - 0.006], [0, (sd * Math.PI) / 2, 0])
    k.add('cream', new CircleGeometry(0.012, 10), [sd * 0.0035, top - 0.026, mz - 0.055], [0, sd * Math.PI / 2, 0])
    for (const a of [0.7, -0.7]) k.add('cream', box(0.003, 0.004, 0.04), [sd * 0.003, top - 0.048, mz - 0.055], [a, 0, 0])
  }

  // The stern: gilt carving round three arched gallery windows, stern lanterns at its corners
  // (the tail lamps), the plate, the rudder, a hanging lantern, stern-chaser cannons for pipes.
  const bz = tz - 0.003
  const win = arch(0.03, 0.075)
  for (const x of [-0.1, 0, 0.1]) {
    k.add('glass', poly(win), [x, 0.3, bz], [0, Math.PI, 0])
    k.add('waffle', frame(arch(0.04, 0.085).map(([a, b]) => [a, b - 0.005]), win, 0.006), [x, 0.3, bz - 0.001])
    k.add('waffle', box(0.004, 0.07, 0.004), [x, 0.335, bz - 0.003])
  }
  k.add('waffle', rbox(0.4, 0.012, 0.012, 0.004), [0, 0.4, tz - 0.002])
  k.add('waffle', rbox(0.38, 0.01, 0.012, 0.004), [0, 0.285, tz - 0.002])
  for (const sd of SIDES) {
    tube(k, 'waffle', [[sd * 0.06, 0.42, bz - 0.004], [sd * 0.12, 0.43, bz - 0.004], [sd * 0.17, 0.418, bz - 0.004], [sd * 0.16, 0.405, bz - 0.004], [sd * 0.145, 0.414, bz - 0.004]], 0.0035, 16, 4)
    const lx = sd * 0.19, ly = 0.34
    k.add('waffle', rbox(0.036, 0.06, 0.03, 0.004), [lx, ly, tz - 0.005])
    k.add('tail', box(0.026, 0.044, 0.004), [lx, ly, tz - 0.021])
    k.add('waffle', new ConeGeometry(0.026, 0.02, 4), [lx, ly + 0.04, tz - 0.005], [0, Math.PI / 4, 0])
  }
  k.add('chrome', rbox(0.11, 0.032, 0.004, 0.004), [0, 0.255, tz - 0.003])
  k.add('black', box(0.1, 0.022, 0.002), [0, 0.255, tz - 0.0075])
  if (!fit.kit) k.add('paint', slab([[0, 0], [0.022, 0], [0.03, -0.06], [0.026, -0.13], [0, -0.13]], 0.012), [0, 0.215, tz - 0.004], [0, Math.PI / 2, 0])
  if (!fit.kit) for (const y of [0.2, 0.13]) k.add('waffle', new CylinderGeometry(0.008, 0.008, 0.02, 8), [0, y, tz - 0.008])
  rod(k, 'waffle', [0, gun(tz) + 0.016, tz + 0.01], [0, gun(tz) + 0.07, tz - 0.012], 0.004)
  k.add('black', new ConeGeometry(0.018, 0.016, 6), [0, gun(tz) + 0.058, tz - 0.016])
  k.add('amber', new CylinderGeometry(0.011, 0.011, 0.026, 8), [0, gun(tz) + 0.037, tz - 0.016])
  for (const a of [0, Math.PI / 2]) k.add('waffle', box(0.026, 0.03, 0.003), [0, gun(tz) + 0.037, tz - 0.016], [0, a + Math.PI / 4, 0])
  if (!fit.exhaust) for (const sd of SIDES) {
    const a: V3 = [sd * 0.135, 0.245, tz + 0.01], b: V3 = [sd * 0.14, 0.245, tz - 0.035]
    rod(k, 'black', a, b, 0.017, 0.013, 12)
    k.add('black', new TorusGeometry(0.014, 0.004, 5, 12), b)
    k.add('dash', disc(0.009, 10), [b[0], b[1], b[2] - 0.0035], [0, Math.PI, 0])
  }

  h.brakes(k, tx - 0.02, wz, r, 0.12)
}
