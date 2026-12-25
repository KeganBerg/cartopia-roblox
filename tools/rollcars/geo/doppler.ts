import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, interior, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, canopy, lampPod, sheet, tube, wellX, type V3 } from './kit'

// Doppler: storm chasing's TORNADO LEGEND prize, 100 probe hits (Roblox only, shared/Storms
// MILESTONES, Kegan's "Build it as planned" 2026-12-25; the model waits on his OK). A storm
// interceptor: an olive armoured pickup on big tyres, angled riveted plates down its flanks, a
// steel ram plate across the nose, bars over the windscreen and side windows, square caged lamps,
// angular steel fender flares, an amber light bar and a white Doppler radar dome on the roof,
// whip antennas, a wind mast with spinning cups at the back of the bed and two probe pods strapped
// down in it, the spare on the tailgate. Our own drawing; the name is invented.

export const DOPPLER = { len: 1.5, wid: 0.82, wheel: 0.19 }

const STEEL: Part = 'dark'
const BOLT: Part = 'chrome'

export function dopplerGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = DOPPLER.wheel
  const wz = DOPPLER.len * 0.33
  const fz = 0.72
  const tz = -0.75

  // A slab-sided, high-riding body with crisp chamfered shoulders (no soft curves: it's armour).
  const body = new Loft([
    bodyRing(fz, 0.3, 0.17, 0.3, 0.318, 0.23, 0.326),
    bodyRing(0.69, 0.35, 0.155, 0.31, 0.336, 0.25, 0.342),
    bodyRing(0.58, 0.376, 0.148, 0.318, 0.346, 0.26, 0.352),
    bodyRing(0.4, 0.38, 0.148, 0.32, 0.348, 0.26, 0.356),
    bodyRing(0.24, 0.374, 0.148, 0.322, 0.348, 0.27, 0.358),
    bodyRing(0.0, 0.37, 0.148, 0.324, 0.348, 0.28, 0.356),
    bodyRing(-0.18, 0.372, 0.148, 0.326, 0.348, 0.28, 0.354),
    bodyRing(-0.38, 0.38, 0.148, 0.328, 0.35, 0.28, 0.352),
    bodyRing(-0.58, 0.38, 0.152, 0.328, 0.35, 0.28, 0.352),
    bodyRing(-0.71, 0.366, 0.162, 0.326, 0.346, 0.28, 0.35),
    bodyRing(tz, 0.354, 0.172, 0.322, 0.342, 0.27, 0.346),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // The cab: an upright glasshouse with a near-vertical windscreen.
  const glass = new Loft([
    glassRing(0.27, 0.326, 0.35, 0.29, 0.36, true),
    glassRing(0.22, 0.328, 0.352, 0.286, 0.47, true),
    glassRing(0.15, 0.328, 0.352, 0.284, 0.53, true),
    glassRing(0.02, 0.328, 0.352, 0.284, 0.54, true),
    glassRing(-0.1, 0.326, 0.352, 0.284, 0.536, true),
    glassRing(-0.15, 0.32, 0.352, 0.278, 0.516, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  canopy(k, h, glass, { roof: [0.16, -0.15], pillar: [0.27, 0.15], belt: [0.27, -0.145] })
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  interior(k, h, -0.02, 0.2)

  // Bars over the windscreen: six uprights in a steel frame, a riveted visor over the top.
  for (let i = 0; i < 6; i++) {
    const x = -0.2 + i * 0.08
    beam(k, 'black', [x, 0.37, 0.282], [x, 0.525, 0.162], 0.009)
  }
  beam(k, 'black', [-0.27, 0.37, 0.282], [0.27, 0.37, 0.282], 0.014)
  beam(k, 'black', [-0.25, 0.44, 0.232], [0.25, 0.44, 0.232], 0.008)
  k.add('paint', rbox(0.6, 0.012, 0.07, 0.004), [0, roofY(0.17) + 0.006, 0.18], [0.18, 0, 0])
  for (const x of [-0.24, -0.12, 0, 0.12, 0.24]) k.add(BOLT, new SphereGeometry(0.006, 6, 5), [x, roofY(0.17) + 0.014, 0.198])
  for (const sd of SIDES) {
    // Side windows: three bars in a frame, a steel mirror on a stalk.
    for (const z of [0.14, 0.05, -0.04]) beam(k, 'black', [sd * 0.336, 0.37, z], [sd * 0.294, 0.525, z], 0.009)
    beam(k, 'black', [sd * 0.322, 0.45, 0.2], [sd * 0.322, 0.45, -0.12], 0.008)
    beam(k, 'paint', [sd * 0.33, 0.355, -0.12], [sd * 0.288, roofY(-0.12) - 0.012, -0.12], 0.05)
    h.bar(k, 'black', [sd * 0.33, 0.37, 0.22], [sd * 0.42, 0.42, 0.21], 0.01)
    k.add('black', rbox(0.06, 0.05, 0.016, 0.006), [sd * 0.425, 0.43, 0.21])
    k.add('chrome', box(0.05, 0.04, 0.002), [sd * 0.425, 0.43, 0.2015])
  }

  // Wheel wells and angular steel fender flares, bolted on.
  const R = 0.214
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const out = wellX(S, zz, R) + 0.026
    const N = 6
    const at = (i: number, x: number, up: number): V3 => {
      const a = 0.12 + (i / N) * (Math.PI - 0.24)
      return [sd * x, r + Math.sin(a) * (R + up), zz + Math.cos(a) * (R + up)]
    }
    const top: V3[][] = []
    const under: V3[][] = []
    for (let i = 0; i <= N; i++) {
      top.push([at(i, 0.29, 0.002), at(i, 0.34, 0.018), at(i, out, 0.018), at(i, out, 0.004)])
      under.push([at(i, 0.27, 0.0), at(i, out, 0.002)])
    }
    k.add(STEEL, sheet(top, [0, 1, 0]))
    k.add('black', sheet(under, [0, -1, 0]))
    for (let i = 0; i <= N; i++) k.add(BOLT, new SphereGeometry(0.006, 6, 5), at(i, out + 0.004, 0.011))
  }

  // Armour down each flank: angled steel plates (tops leaning in), each with a row of rivets
  // round its edge, over the front fender, the doors and the bed.
  const plates: [number, number, number, number][] = [[0.5, 0.16, 0.25, 0.1], [0.04, 0.34, 0.26, 0.13], [-0.48, 0.4, 0.26, 0.13]]
  const tilt = -0.16
  for (const sd of SIDES) for (const [z, w, y, ph] of plates) {
    S.wall(STEEL, rbox(w, ph, 0.014, 0.004).rotateX(tilt), sd, z, y, 0.008)
    S.wall('black', box(w - 0.02, 0.004, 0.004).rotateX(tilt), sd, z, y - ph / 2 + 0.012, 0.017)
    const cols = Math.max(3, Math.round(w / 0.06))
    for (let i = 0; i < cols; i++) {
      const dz = -w / 2 + 0.014 + (i * (w - 0.028)) / (cols - 1)
      for (const dy of [ph / 2 - 0.014, -ph / 2 + 0.014]) {
        S.wall(BOLT, new SphereGeometry(0.0055, 6, 5), sd, z + dz, y + dy, 0.016 + dy * Math.sin(-tilt) * -1)
      }
    }
  }
  // Door seams and grab handles cut through the door plate.
  for (const sd of SIDES) {
    for (const z of [0.21, -0.13]) S.wall('black', box(0.004, 0.16, 0.004), sd, z, 0.24, 0.006)
    S.wall('black', rbox(0.06, 0.014, 0.012, 0.005), sd, -0.06, 0.32, 0.01)
  }

  // The hood: a raised armour plate with bolts round its rim and a steel air scoop.
  if (!fit.hood) {
    const ez = 0.46
    const y0 = S.y(0, ez)
    k.add('paint', rbox(0.5, 0.022, 0.42, 0.006), [0, y0 + 0.004, ez])
    for (let i = 0; i < 7; i++) {
      const z = ez - 0.19 + i * 0.063
      for (const sd of SIDES) k.add(BOLT, new SphereGeometry(0.0055, 6, 5), [sd * 0.235, y0 + 0.017, z])
    }
    k.add(STEEL, rbox(0.18, 0.04, 0.16, 0.01), [0, y0 + 0.034, ez - 0.02])
    k.add('black', box(0.15, 0.026, 0.004), [0, y0 + 0.036, ez + 0.061])
    for (let i = 0; i < 4; i++) k.add(STEEL, box(0.15, 0.003, 0.006), [0, y0 + 0.027 + i * 0.006, ez + 0.063])
  }

  // Nose: a black grille of level slats between square lamps in steel cages, amber markers.
  const gy = 0.25
  k.add('black', rbox(0.3, 0.12, 0.014, 0.008), [0, gy, fz + 0.002])
  for (let i = 0; i < 5; i++) k.add(STEEL, rbox(0.28, 0.012, 0.012, 0.004), [0, gy - 0.044 + i * 0.022, fz + 0.01])
  for (const sd of SIDES) {
    const lx = sd * 0.235
    k.add('black', rbox(0.11, 0.1, 0.02, 0.008), [lx, gy + 0.005, fz - 0.002])
    lampPod(k, lx, gy + 0.005, fz + 0.01, 0.036, 1)
    for (const dx of [-0.028, 0, 0.028]) beam(k, 'black', [lx + dx, gy - 0.04, fz + 0.026], [lx + dx, gy + 0.05, fz + 0.026], 0.006)
    beam(k, 'black', [lx - 0.05, gy + 0.005, fz + 0.026], [lx + 0.05, gy + 0.005, fz + 0.026], 0.006)
    k.add('amber', disc(0.012, 10), [sd * 0.31, 0.2, fz - 0.004])
  }

  // The ram: a steel plate across the nose, raked back, with upright ribs, bolts, angled wings
  // at each end and two struts back under the body.
  if (!fit.kit) {
    const rz = fz + 0.06, ry = 0.135
    k.add(STEEL, rbox(0.5, 0.1, 0.022, 0.006), [0, ry, rz], [-0.3, 0, 0])
    for (const x of [-0.2, -0.1, 0, 0.1, 0.2]) k.add('black', rbox(0.016, 0.1, 0.03, 0.004), [x, ry, rz + 0.008], [-0.3, 0, 0])
    for (const sd of SIDES) {
      k.add(STEEL, rbox(0.13, 0.1, 0.022, 0.006), [sd * 0.3, ry, rz - 0.034], [-0.3, sd * 0.55, 0])
      for (const dy of [-0.03, 0.03]) k.add(BOLT, new SphereGeometry(0.006, 6, 5), [sd * 0.295, ry + dy, rz - 0.018 - dy * 0.3])
      beam(k, 'black', [sd * 0.14, 0.135, rz - 0.02], [sd * 0.16, 0.16, fz - 0.06], 0.022)
    }
    for (const x of [-0.15, -0.05, 0.05, 0.15]) for (const dy of [-0.032, 0.032]) k.add(BOLT, new SphereGeometry(0.006, 6, 5), [x, ry + dy, rz + 0.012 - dy * 0.31])
    // Two red tow shackles.
    for (const sd of SIDES) k.add('tail', new TorusGeometry(0.018, 0.006, 6, 12, 4.4), [sd * 0.12, 0.085, rz + 0.025], [0, 0, Math.PI])
    // Sill steps of steel tread on brackets.
    for (const sd of SIDES) {
      const x = sd * (S.side(0) + 0.022)
      k.add(STEEL, box(0.05, 0.012, 0.36), [x, 0.148, 0.02])
      for (let i = 0; i < 6; i++) k.add('black', box(0.046, 0.003, 0.012), [x, 0.1555, -0.13 + i * 0.06])
      for (const z of [0.14, -0.1]) beam(k, 'black', [x - sd * 0.03, 0.156, z], [x, 0.142, z], 0.014)
    }
  }

  // Roof: an amber light bar up front, the white Doppler radome on a steel plinth behind it,
  // and two whip antennas at the back corners.
  {
    const lz = 0.1
    const ly = roofY(lz) + 0.022
    k.add('black', rbox(0.5, 0.03, 0.045, 0.008), [0, ly, lz])
    for (let i = 0; i < 6; i++) k.add('amber', rbox(0.06, 0.018, 0.012, 0.004), [-0.19 + i * 0.076, ly, lz + 0.02])
    for (const x of [-0.22, 0.22]) k.add('black', box(0.016, 0.026, 0.016), [x, ly - 0.022, lz])
    const dz = -0.05
    const dy = roofY(dz)
    k.add(STEEL, rbox(0.2, 0.02, 0.18, 0.006), [0, dy + 0.01, dz])
    k.add('black', new CylinderGeometry(0.06, 0.07, 0.03, 18), [0, dy + 0.034, dz])
    k.add('cream', new CylinderGeometry(0.1, 0.1, 0.02, 24), [0, dy + 0.058, dz])
    k.add('cream', new SphereGeometry(0.1, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2), [0, dy + 0.068, dz], [0, 0, 0], [1, 0.92, 1])
    k.add('black', new TorusGeometry(0.1, 0.004, 4, 24), [0, dy + 0.068, dz], [Math.PI / 2, 0, 0])
    k.add('tail', new SphereGeometry(0.009, 8, 6), [0, dy + 0.164, dz])
    for (const sd of SIDES) {
      const base: V3 = [sd * 0.25, roofY(-0.12) + 0.004, -0.12]
      k.add('black', new CylinderGeometry(0.012, 0.014, 0.014, 10), base)
      beam(k, 'black', base, [base[0], base[1] + 0.3, base[2] - 0.03], 0.004)
      k.add('black', new SphereGeometry(0.007, 6, 5), [base[0], base[1] + 0.3, base[2] - 0.03])
    }
  }

  // A black roll hoop behind the cab with two spot lamps on it.
  const by = 0.352
  const hz = -0.22
  for (const sd of SIDES) beam(k, 'black', [sd * 0.31, by, hz], [sd * 0.28, by + 0.18, hz], 0.024)
  tube(k, 'black', [[-0.28, by + 0.18, hz], [-0.22, by + 0.21, hz], [0.22, by + 0.21, hz], [0.28, by + 0.18, hz]], 0.013, 16, 10)
  for (const sd of SIDES) {
    k.add('black', rbox(0.05, 0.04, 0.03, 0.008), [sd * 0.15, by + 0.235, hz + 0.004])
    lampPod(k, sd * 0.15, by + 0.235, hz + 0.02, 0.016, 1)
  }

  // The bed: a steel tread floor inside armoured sides capped with a rail.
  const bz0 = -0.2, bz1 = -0.71
  k.add(STEEL, box(0.64, 0.012, bz0 - bz1), [0, by, (bz0 + bz1) / 2])
  for (let i = 0; i < 9; i++) for (let j = 0; j < 3; j++) {
    k.add('black', box(0.03, 0.003, 0.008), [-0.24 + j * 0.24 + (i % 2) * 0.04, by + 0.0075, bz0 - 0.03 - i * 0.055], [0, 0.5, 0])
  }
  for (const sd of SIDES) {
    const x = sd * 0.332
    k.add('paint', box(0.03, 0.06, bz0 - bz1), [x, by + 0.03, (bz0 + bz1) / 2])
    k.add('black', box(0.036, 0.012, bz0 - bz1), [x, by + 0.064, (bz0 + bz1) / 2])
  }

  // Two probe pods strapped down side by side: white drums with black bands on three folded
  // legs, a cup cap on top and a red lamp, a ratchet strap over each.
  for (const sd of SIDES) {
    const px = sd * 0.15, pz = -0.44
    const pr = 0.075, ph = 0.14
    const y0 = by + 0.03
    k.add('cream', new CylinderGeometry(pr, pr, ph, 20), [px, y0 + ph / 2, pz])
    for (const t of [0.22, 0.78]) k.add('black', new CylinderGeometry(pr + 0.003, pr + 0.003, 0.02, 20), [px, y0 + ph * t, pz])
    k.add('black', new CylinderGeometry(pr * 0.72, pr, 0.025, 20), [px, y0 + ph + 0.012, pz])
    for (let i = 0; i < 3; i++) {
      const a = (i / 3) * Math.PI * 2 + 0.5
      const c = Math.cos(a), s = Math.sin(a)
      beam(k, 'black', [px + c * (pr + 0.006), y0 + ph * 0.9, pz + s * (pr + 0.006)], [px + c * (pr + 0.012), y0 + 0.0, pz + s * (pr + 0.012)], 0.008)
      k.add('black', box(0.024, 0.006, 0.024), [px + c * (pr + 0.012), y0 - 0.002, pz + s * (pr + 0.012)])
    }
    beam(k, 'black', [px, y0 + ph + 0.024, pz], [px, y0 + ph + 0.07, pz], 0.006)
    for (let i = 0; i < 3; i++) {
      const a = (i / 3) * Math.PI * 2
      const cx = px + Math.cos(a) * 0.03, cz = pz + Math.sin(a) * 0.03
      beam(k, 'black', [px, y0 + ph + 0.07, pz], [cx, y0 + ph + 0.07, cz], 0.004)
      k.add('cream', new SphereGeometry(0.011, 8, 6, 0, Math.PI * 2, 0, Math.PI / 2), [cx, y0 + ph + 0.07, cz], [Math.PI / 2, 0, a])
    }
    k.add('tail', new SphereGeometry(0.008, 8, 6), [px + pr * 0.6, y0 + ph + 0.03, pz])
    // The strap: over the drum and down to hooks on the bed floor.
    k.add('amber', box(0.008, 0.003, 2 * pr + 0.02), [px, y0 + ph + 0.002, pz])
    for (const s2 of [-1, 1]) beam(k, 'amber', [px, y0 + ph, pz + s2 * (pr + 0.008)], [px, y0, pz + s2 * (pr + 0.03)], 0.003, 0.008)
  }

  // A wind mast at the back of the bed: a lattice pole with a vane and three spinning cups.
  {
    const mx = -0.22, mz = -0.66
    const top = by + 0.42
    for (const [dx, dz] of [[-0.012, -0.012], [0.012, -0.012], [0, 0.014]] as const) beam(k, 'black', [mx + dx, by + 0.006, mz + dz], [mx + dx * 0.4, top, mz + dz * 0.4], 0.006)
    for (let i = 1; i < 6; i++) k.add('black', new TorusGeometry(0.012 - i * 0.0012, 0.002, 3, 8), [mx, by + i * 0.07, mz], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.008, 0.008, 0.02, 10), [mx, top + 0.01, mz])
    for (let i = 0; i < 3; i++) {
      const a = (i / 3) * Math.PI * 2
      const cx = mx + Math.cos(a) * 0.045, cz = mz + Math.sin(a) * 0.045
      beam(k, 'chrome', [mx, top + 0.02, mz], [cx, top + 0.02, cz], 0.004)
      k.add('cream', new SphereGeometry(0.014, 8, 6, 0, Math.PI * 2, 0, Math.PI / 2), [cx, top + 0.02, cz], [Math.PI / 2, 0, a])
    }
    beam(k, 'black', [mx, top - 0.04, mz + 0.05], [mx, top - 0.04, mz - 0.07], 0.004)
    k.add('cream', box(0.004, 0.035, 0.05), [mx, top - 0.04, mz - 0.075])
    k.add('black', new SphereGeometry(0.006, 6, 5), [mx, top - 0.04, mz + 0.052])
  }

  // Tail: an armoured tailgate with rivets, caged red lamps, the spare on a carrier, a steel
  // bumper and two tow rings.
  k.add(STEEL, rbox(0.6, 0.16, 0.014, 0.006), [0, 0.3, tz - 0.006])
  for (let i = 0; i < 9; i++) for (const y of [0.36, 0.24]) k.add(BOLT, new SphereGeometry(0.0055, 6, 5), [-0.26 + i * 0.065, y, tz - 0.015])
  for (const sd of SIDES) {
    const tx = sd * 0.29
    k.add('black', rbox(0.06, 0.1, 0.02, 0.006), [tx, 0.27, tz - 0.004])
    for (const y of [0.295, 0.25]) k.add('tail', disc(0.017, 14), [tx, y, tz - 0.0155], [0, Math.PI, 0])
    for (const dx of [-0.018, 0.018]) beam(k, 'black', [tx + dx, 0.225, tz - 0.024], [tx + dx, 0.32, tz - 0.024], 0.005)
  }
  {
    const sy = 0.33, sz = tz - 0.072
    k.add('black', new CylinderGeometry(0.115, 0.115, 0.07, 24), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('black', new TorusGeometry(0.115, 0.026, 8, 24), [0, sy, sz])
    k.add(STEEL, new CylinderGeometry(0.068, 0.068, 0.074, 20), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.078, 12), [0, sy, sz], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2
      k.add('chrome', new SphereGeometry(0.006, 6, 5), [Math.cos(a) * 0.042, sy + Math.sin(a) * 0.042, sz - 0.038])
    }
    for (let i = 0; i < 16; i++) {
      const a = (i / 16) * Math.PI * 2
      k.add('black', box(0.024, 0.012, 0.076), [Math.cos(a) * 0.138, sy + Math.sin(a) * 0.138, sz], [0, 0, a])
    }
    beam(k, 'black', [0, sy, tz - 0.012], [0, sy, sz + 0.036], 0.03)
  }
  if (!fit.kit) {
    k.add(STEEL, rbox(0.72, 0.05, 0.05, 0.008), [0, 0.15, tz - 0.03])
    for (const x of [-0.3, -0.15, 0.15, 0.3]) k.add(BOLT, new SphereGeometry(0.006, 6, 5), [x, 0.15, tz - 0.056])
    for (const sd of SIDES) k.add('tail', new TorusGeometry(0.018, 0.006, 6, 12, 4.4), [sd * 0.22, 0.12, tz - 0.06], [0, 0, Math.PI])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
