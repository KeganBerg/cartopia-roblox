// The everyday, dealer and prize cars' own pieces (Roblox only; tools/workshop/apply.mjs copies this
// file to the web game's src/scene/workshopEveryday.ts). Each stands on a workshop body with the
// proportions in everyday.mjs, and keeps what always told it apart: the camper's surfboard, the
// school bus's stop sign, the bandit's gold bird. Garage parts take the place of what they replace.
import { BoxGeometry, CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from './CarModel'
import { box, disc, honey, plane, type ExoticFit, type ExoticHelpers } from './exoticCars'
import { SIDES, beam, rbox, sheet as face, tube, type V3 } from './rollCars/kit'
import { draw, roundLamp, type Style } from './workshopGeo'
import { engineOut } from './workshopParts'
import { band, diffuser, flares, splitter, type Body } from './workshopRares'

type Part = Parameters<Kit['add']>[0]
type Fit = ExoticFit & { lights?: string }
const steps = (n: number) => Array.from({ length: n + 1 }, (_, i) => i / n)
const cyl = (r: number, h: number, seg = 16, r1 = r) => new CylinderGeometry(r, r1, h, seg)

// ---- Shared pieces ----
const roofFree = (fit: Fit) => !fit.lights && fit.spoiler !== 'roofrack'
const mid = (b: Body) => (b.roofF + b.roofR) / 2
const roofW = (b: Body) => (b.cab ? b.cab.half(mid(b)) : b.pane!.near(mid(b)).pts[2][0]) - 0.012
const roofAt = (b: Body, x: number, z: number) => (b.cab ? b.top(z) : b.pane!.top(x, z, 1) + 0.009)

// A sheet lying on the roof, from z0 back to z1, `w` half wide.
function onRoof(k: Kit, b: Body, part: Part, x0: number, x1: number, z0: number, z1: number, out: number) {
  k.add(part, face(steps(8).map((v) => steps(8).map((u) => { const x = x0 + (x1 - x0) * u, z = z0 + (z1 - z0) * v; return [x, roofAt(b, x, z) + out, z] as V3 })), [0, 1, 0]))
}
// Bars lying across the back glass (or anything on it).
function onGlass(k: Kit, b: Body, part: Part, w: number, z0: number, z1: number, out: number) {
  k.add(part, face([z0, (z0 + z1) / 2, z1].map((z) => steps(8).map((u) => { const x = w * (1 - 2 * u); return [x, b.pane!.top(x, z, 1) + out, z] as V3 })), [0, 1, -0.5]))
}
function louvres(k: Kit, b: Body, n = 6) {
  const z0 = b.roofR - 0.03, z1 = b.cr + 0.09, d = (z0 - z1) / n
  for (let i = 0; i < n; i++) onGlass(k, b, 'black', b.pane!.near(z0 - d * (i + 0.5)).pts[2][0] - 0.03, z0 - d * i, z0 - d * (i + 0.6), 0.012)
}
function rack(k: Kit, b: Body) {
  const w = roofW(b) - 0.04, a = b.roofF - 0.05, c = b.roofR + 0.04, y = (z: number) => roofAt(b, w, z) + 0.032
  for (const sd of SIDES) {
    tube(k, 'chrome', [[sd * w, y(a) - 0.024, a + 0.018], [sd * w, y(a), a], [sd * w, y(mid(b)), mid(b)], [sd * w, y(c), c], [sd * w, y(c) - 0.024, c - 0.018]], 0.007, 16, 6)
    for (const z of [a - 0.02, mid(b), c + 0.02]) k.add('black', rbox(0.018, 0.036, 0.03, 0.005), [sd * w, y(z) - 0.02, z])
  }
  for (const t of [0.12, 0.5, 0.88]) k.add('black', rbox(w * 2, 0.011, 0.02, 0.004), [0, y(a + (c - a) * t), a + (c - a) * t])
  return y(mid(b)) + 0.006
}
function surfboard(k: Kit, b: Body, y: number, len = 0.5) {
  k.add('wood', new SphereGeometry(1, 20, 10), [0.05, y + 0.016, mid(b)], [0, 0.05, 0], [0.105, 0.013, len])
  k.add('chrome', rbox(0.01, 0.004, len * 1.7, 0.002), [0.05, y + 0.029, mid(b)], [0, 0.05, 0])
  for (const dz of [-0.17, 0.17]) k.add('black', rbox(0.25, 0.006, 0.018, 0.002), [0.05, y + 0.03, mid(b) + dz])
}
// A white racing disc with a black number one, on both doors (on the roof with a body kit on).
function roundel(k: Kit, b: Body, fit: Fit, z = (b.cf + b.cr) / 2 + 0.06) {
  if (fit.kit) {
    if (!b.pane) return
    const zr = mid(b), y = roofAt(b, 0, zr) + 0.003
    { k.add('lamp', disc(0.062, 24), [0, y, zr], [-Math.PI / 2, 0, 0]); k.add('black', plane(0.014, 0.066), [0, y + 0.002, zr], [-Math.PI / 2, 0, 0]) }
    return
  }
  const y = b.low + (b.deck - b.low) * 0.52, r = Math.min(0.064, (b.deck - b.low) * 0.3)
  // (Laid on the side's own curve, ring by ring.)
  for (const sd of SIDES) {
    const at = (dz: number, dy: number, o: number): V3 => [sd * (b.sideAt(z + dz, y + dy) + o), y + dy, z + dz]
    k.add('lamp', face(steps(24).map((u) => steps(3).map((v) => at(Math.cos(u * Math.PI * 2) * r * v, Math.sin(u * Math.PI * 2) * r * v, 0.0035))), [sd, 0, 0]))
    k.add('black', face(steps(5).map((u) => [-0.007, 0.007].map((dz) => at(dz, (u * 2 - 1) * r * 0.6, 0.006))), [sd, 0, 0]))
    k.add('black', face([0, 1].map((u) => [0, 1].map((v) => at(sd * (0.006 + u * 0.016), r * 0.6 - 0.012 * v - u * 0.016, 0.006))), [sd, 0, 0]))
  }
}
function hoodPins(k: Kit, b: Body) {
  for (const sd of SIDES) { const z = b.fz - b.st.round - 0.06, x = 0.19; k.add('chrome', cyl(0.009, 0.006, 14), [sd * x, b.S.y(x, z) + 0.003, z]) }
}
function hoodSlots(b: Body, x: number, n = 4, w = 0.042) {
  const z = (b.cf + b.fz) / 2
  for (const sd of SIDES) for (let i = 0; i < n; i++) b.patch('black', sd * x - w, sd * x + w, z + 0.03 - i * 0.024, z + 0.017 - i * 0.024, 0.0045)
}
function deckSlots(b: Body, n: number, w: number) {
  const z0 = b.cr - 0.05, z1 = b.tz + 0.13, d = (z0 - z1) / n
  if (d > 0.012) for (let i = 0; i < n; i++) b.patch('black', -w, w, z0 - d * i, z0 - d * (i + 0.55), 0.005)
}
function sidePipes(k: Kit, b: Body) {
  const a = b.wz - b.R - 0.03, c = -b.wz + b.R + 0.03
  for (const sd of SIDES) {
    const x = (z: number) => sd * (b.S.side(z) + 0.012), y = b.low + 0.014
    tube(k, 'chrome', [a, a - 0.06, 0, c + 0.05, c].map((z, i) => [x(z) - (i ? 0 : sd * 0.03), y, z] as V3), 0.018, 20, 10)
    for (let i = 0; i < 9; i++) k.add('black', rbox(0.006, 0.014, 0.022, 0.002), [x(a - 0.1) + sd * 0.0165, y, a - 0.1 - i * 0.034])
    k.add('black', disc(0.013, 12), [x(c), y, c - 0.0005], [0, Math.PI, 0])
  }
}
function fenderVents(k: Kit, b: Body, n = 3) {
  const z = b.wz - b.R - 0.055
  for (let i = 0; i < n; i++) band(k, b, 'black', z + 0.02, z - 0.055, () => b.low + (b.deck - b.low) * (0.42 + i * 0.12), () => b.low + (b.deck - b.low) * (0.47 + i * 0.12), 0.0035)
}
// A wing on two posts over the tail. swan: hung from above.
function wing(k: Kit, b: Body, fit: Fit, o: { up?: number; wide?: number; part?: Part; swan?: boolean; chord?: number }) {
  if (fit.spoiler) return
  const { up = 0.12, wide = 1, part = 'paint', swan = false, chord = 0.11 } = o
  const z = b.tz + 0.055, y = b.crown(b.tz + 0.08) + up, w = (b.tw + 0.02) * wide
  const foil = (dir: number) => face(steps(6).map((u) => [[0.5, 0], [0.25, 0.11], [0, 0.14], [-0.25, 0.1], [-0.5, 0.05], [-0.25, 0.03], [0, 0.02], [0.5, 0]].slice(dir > 0 ? 0 : 4, dir > 0 ? 5 : 8).map(([c, h]) => [w * (1 - 2 * u), y + h * chord - c * chord * 0.14, z + c * chord] as V3)), [0, dir, 0])
  k.add(part, foil(1)); k.add('black', foil(-1))
  for (const sd of SIDES) {
    k.add('black', rbox(0.007, 0.055, chord * 1.25, 0.004), [sd * w, y, z])
    const x = sd * w * 0.5, fz = b.tz + (swan ? 0.15 : 0.075), foot = b.S.y(x, fz) - 0.005
    if (swan) tube(k, 'black', [[x, foot, fz], [x, y + 0.01, fz - 0.015], [x, y + 0.035, z + 0.03], [x, y + 0.012, z]], 0.008, 16, 6)
    else beam(k, 'black', [x, foot, fz], [x, y + 0.004, z + 0.005], 0.012, 0.034)
  }
}
function sharkFin(k: Kit, b: Body) {
  const a = b.roofR - 0.01, c = b.tz + 0.09
  const foot = (z: number) => Math.max(b.S.y(0, z), z > b.cr ? b.pane!.top(0, z, 1) : 0) - 0.004
  const rows = steps(12).map((t) => { const z = a + (c - a) * t, y = foot(z), h = y + 0.004 + 0.042 * Math.min(1, t * 4) * (1 - 0.7 * t * t); return { z, y, h } })
  for (const sd of SIDES) k.add('paint', face(rows.map((r) => [[sd * 0.006, r.y, r.z], [sd * 0.005, Math.max(r.h, r.y), r.z]] as V3[]), [sd, 0, 0]))
  k.add('paint', face(rows.map((r) => [[0.005, Math.max(r.h, r.y), r.z], [-0.005, Math.max(r.h, r.y), r.z]] as V3[]), [0, 1, 0]))
  const e = rows[12]; k.add('paint', face([[[0.006, e.y, e.z], [-0.006, e.y, e.z]], [[0.005, e.h, e.z], [-0.005, e.h, e.z]]], [0, 0, -1]))
}
function roofScoop(k: Kit, b: Body, part: Part = 'paint') {
  const z0 = b.roofF - 0.04, z1 = b.roofR + 0.01
  const rows = steps(8).map((t) => { const z = z0 + (z1 - z0) * t, y = roofAt(b, 0, z) - 0.004, w = 0.062 - 0.022 * t, up = 0.036 * (1 - t) ** 0.7 + 0.005; return [[w, y, z], [w - 0.004, y + up * 0.75, z], [w - 0.016, y + up, z], [0, y + up + 0.002, z], [-w + 0.016, y + up, z], [-w + 0.004, y + up * 0.75, z], [-w, y, z]] as V3[] })
  for (const s of [0, 3]) k.add(part, face(rows.map((r) => r.slice(s, s + 4)), [s ? -0.6 : 0.6, 1, 0]))
  k.add('black', face([rows[0], rows[0].map(([x, , z]) => [x, roofAt(b, 0, z0) - 0.004, z + 0.001] as V3)], [0, 0, 1]))
}
// Four spot lamps on a bar across the nose.
function lightPods(k: Kit, b: Body) {
  const z = b.fz - 0.03, y = b.noseY + 0.035
  k.add('black', rbox(b.nose * 1.5, 0.012, 0.016, 0.004), [0, y - 0.022, z - 0.01])
  for (const x of [-0.7, -0.27, 0.27, 0.7]) { k.add('black', cyl(0.033, 0.03, 18, 0.024), [x * b.nose, y, z - 0.012], [Math.PI / 2, 0, 0]); roundLamp(k, x * b.nose, y, z + 0.004, 0.028, 1) }
}
function crates(k: Kit, b: Body) {
  const y = b.deck + 0.012, z = b.tz + 0.2
  const crate = (w: number, h: number, x: number, yy: number, zz: number, a: number) => {
    k.add('wood', new BoxGeometry(w, h, w), [x, yy + h / 2, zz], [0, a, 0])
    for (const t of [0.12, 0.88]) k.add('black', new BoxGeometry(w + 0.006, 0.008, w + 0.006), [x, yy + h * t, zz], [0, a, 0])
  }
  crate(0.17, 0.11, -0.12, y, z, 0); crate(0.14, 0.1, 0.13, y, z + 0.03, 0.3); crate(0.11, 0.085, -0.11, y + 0.11, z, -0.25)
}
function beacon(k: Kit, b: Body) {
  const z = mid(b), y = roofAt(b, 0, z)
  k.add('black', cyl(0.036, 0.014, 18), [0, y + 0.006, z])
  k.add('amber', new SphereGeometry(0.029, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), [0, y + 0.012, z], [0, 0, 0], [1, 1.35, 1])
}
function bullBar(k: Kit, b: Body, fit: Fit) {
  if (fit.kit) return
  const z = b.fz + 0.05, y0 = b.by - 0.01, y1 = b.noseY + 0.01
  for (const x of [0.15, 0.3]) tube(k, 'black', [[-x * b.nose / 0.36, y0, z - 0.04], [-x * b.nose / 0.36, y0 + 0.03, z], [-x * b.nose / 0.36, x < 0.2 ? y1 : (y0 + y1) / 2, z], [x * b.nose / 0.36, x < 0.2 ? y1 : (y0 + y1) / 2, z], [x * b.nose / 0.36, y0 + 0.03, z], [x * b.nose / 0.36, y0, z - 0.04]], 0.011, 40, 8)
}
function snorkel(k: Kit, b: Body) {
  const x = b.halfW(b.cf + 0.05) + 0.012, p = b.pane!.near(b.roofF).pts[2]
  tube(k, 'black', [[x - 0.03, b.deck - 0.1, b.cf + 0.1], [x, b.deck - 0.06, b.cf + 0.09], [x - 0.006, b.deck + 0.02, b.cf + 0.035], [p[0] + 0.028, p[1], b.roofF + 0.012], [p[0] + 0.026, p[1] + 0.045, b.roofF + 0.004]], 0.014, 28, 8)
  k.add('black', rbox(0.04, 0.034, 0.05, 0.01), [p[0] + 0.026, p[1] + 0.055, b.roofF + 0.012])
}
function stepBars(k: Kit, b: Body, part: Part) {
  const a = b.wz - b.R - 0.04, c = -b.wz + b.R + 0.04
  for (const sd of SIDES) {
    const x = sd * (b.halfW(0) + 0.018)
    tube(k, part, [[x - sd * 0.05, b.low + 0.01, a], [x, b.low - 0.008, a - 0.03], [x, b.low - 0.008, c + 0.03], [x - sd * 0.05, b.low + 0.01, c]], 0.013, 24, 8)
    k.add('black', rbox(0.034, 0.006, 0.12, 0.002), [x, b.low + 0.006, (b.cf + b.cr) / 2])
  }
}
// A chrome line along the side at a share of its height.
const spear = (k: Kit, b: Body, at: number, w = 0.03) => {
  const h = b.deck - b.low
  for (const [a, c] of [[b.fz - 0.05, b.wz + b.R + 0.006], [b.wz - b.R - 0.006, -b.wz + b.R + 0.006], [-b.wz - b.R - 0.006, b.tz + 0.05]]) if (a - c > 0.03) band(k, b, 'chrome', a, c, () => b.low + h * at, () => b.low + h * (at + w), 0.004)
}
// The roof in a colour of its own.
function vinyl(k: Kit, b: Body, part: Part) {
  const w = roofW(b) - 0.004
  onRoof(k, b, part, -w, w, b.roofF - 0.004, b.roofR + 0.004, 0.0035)
}
const tee = (k: Kit, b: Body) => { const w = roofW(b) - 0.02; for (const sd of SIDES) onRoof(k, b, 'glass', sd * 0.022, sd * w, b.roofF - 0.02, b.roofR + (b.roofF - b.roofR) * 0.35, 0.0035) }

const CARS: Record<string, (k: Kit, b: Body, fit: Fit) => void> = {
  // The Breakaway (tools/rollcars/cars.mjs): an outlaw fastback, its engine out through the hood, its
  // tow chain snapped at both ends.
  breakaway(k, b, fit) {
    const h = b.deck - b.low
    const za = b.fz - b.st.round - 0.035, zb = b.cf + 0.05
    b.decal('black', (u, v) => { const z = za + (zb - za) * v; return [(0.15 + 0.06 * v) * (1 - 2 * u), z] }, 0.0042, 16, 14)
    if (!fit.hood) { const z = (za + zb) / 2 + 0.02; engineOut(k, b.S.y(0, z) - 0.022, z, 1.12) }
    // A black mouth right across the nose, two slits of light glaring out of it.
    const gy = b.ly + 0.008, w = b.nose * 0.97
    k.add('black', rbox(w * 2, 0.074, 0.014, 0.012), [0, gy, b.fz + 0.004]); honey(k, 0, gy, b.fz + 0.0125, w * 0.96, 0.056, 0.009, 1)
    glare(k, b, gy + 0.012, b.nose * 0.44, b.nose * 0.9, 0.016, 0.0105)
    // The same across the tail: one long line of light.
    k.add('black', rbox(b.tw * 1.96, 0.074, 0.012, 0.012), [0, b.ty + 0.004, b.tz - 0.004])
    for (const sd of SIDES) for (let i = 0; i < 5; i++) k.add('tail', rbox(0.038, 0.034, 0.006, 0.004), [sd * (b.tw - 0.035 - i * 0.046), b.ty + 0.004, b.tz - 0.0115])
    for (const [lo, hi] of [[0.14, 0.24], [0.265, 0.295]]) band(k, b, 'black', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + h * lo, () => b.low + h * hi, 0.003)
    louvres(k, b, 7); if (!fit.exhaust) sidePipes(k, b); fenderVents(k, b, 3)
    if (!fit.kit) { flares(k, b, 'paint', 0.026, false); splitter(k, b, 0.026) }
    towChain(k, b, b.nose * 0.6)
  },
  pip(k, b, fit) {
    if (roofFree(fit)) { const y = rack(k, b); k.add('black', rbox(roofW(b) * 1.35, 0.075, 0.27, 0.03), [0, y + 0.04, mid(b) - 0.01]) }
  },
  bug(k, b, fit) {
    // Slots in the engine lid, and chrome hoops on the bumpers.
    deckSlots(b, 4, 0.13)
    if (!fit.kit) for (const e of [1, -1]) for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.13, b.low - 0.006, e * (b.fz + 0.004)], [sd * 0.13, b.low + 0.02, e * (b.fz + 0.03)], [sd * 0.13, b.low + 0.07, e * (b.fz + 0.024)], [sd * 0.13, b.low + 0.09, e * (b.fz - 0.012)]], 0.009, 14, 8)
    band(k, b, 'chrome', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + 0.02, () => b.low + 0.036, 0.003)
    if (!fit.spoiler) { const z = b.tz + 0.17; for (let i = 0; i < 4; i++) k.add('chrome', rbox(0.3, 0.007, 0.007, 0.003), [0, b.S.y(0, z) + 0.026, z - 0.03 + i * 0.03]) }
  },
  hotshot(k, b, fit) {
    if (!fit.hood) hoodSlots(b, 0.13)
    if (!fit.kit) splitter(k, b, 0.016)
    band(k, b, 'black', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + 0.03, () => b.low + 0.06, 0.003)
    roundel(k, b, fit)
    if (!fit.spoiler) { const z = b.roofR - 0.03, y = roofAt(b, 0, b.roofR + 0.01), w = roofW(b); k.add('paint', rbox(w * 2, 0.016, 0.11, 0.006), [0, y + 0.002, z], [-0.12, 0, 0]); for (const sd of SIDES) k.add('black', rbox(0.008, 0.036, 0.1, 0.004), [sd * w, y - 0.006, z], [-0.12, 0, 0]) }
  },
  civic(k, b) {
    onRoof(k, b, 'black', -0.13, 0.13, b.roofF - 0.03, b.roofF - 0.17, 0.002)
    onRoof(k, b, 'glass', -0.118, 0.118, b.roofF - 0.04, b.roofF - 0.16, 0.004)
  },
  kreis(k, b, fit) {
    if (!fit.kit) { flares(k, b, 'paint', 0.022, false); splitter(k, b, 0.022); diffuser(k, b, 5, b.tw * 0.55) }
    roundel(k, b, fit)
    wing(k, b, fit, { up: 0.07, wide: 0.86, part: 'black' })
  },
  current(k, b) {
    const w = roofW(b) - 0.018
    onRoof(k, b, 'black', -w, w, b.roofF - 0.008, b.roofR + 0.01, 0.002)
    onRoof(k, b, 'glass', -w + 0.012, w - 0.012, b.roofF - 0.018, b.roofR + 0.02, 0.0035)
  },
  salon(k, b, fit) {
    vinyl(k, b, 'chrome'); spear(k, b, 0.42)
    if (!fit.kit) {
      // A tall upright radiator, and the figure over it.
      const h = b.noseY - b.by - 0.01, y = b.by + h / 2 + 0.016, z = b.fz + 0.01
      k.add('chrome', rbox(0.21, h + 0.02, 0.03, 0.01), [0, y, z]); k.add('black', rbox(0.186, h - 0.004, 0.032, 0.006), [0, y - 0.002, z])
      for (let i = 0; i < 11; i++) k.add('chrome', rbox(0.006, h - 0.006, 0.006, 0.002), [-0.08 + i * 0.016, y - 0.002, z + 0.017])
    }
    const z = b.fz - b.st.round - 0.01, y = b.S.y(0, z)
    k.add('chrome', cyl(0.006, 0.03, 10, 0.011), [0, y + 0.012, z]); k.add('chrome', new SphereGeometry(0.014, 12, 8), [0, y + 0.036, z], [0.5, 0, 0], [0.6, 1.2, 1.5])
  },
  woodie(k, b, fit) {
    const h = b.deck - b.low
    for (const [a, c] of [[b.wz - b.R - 0.03, -b.wz + b.R + 0.03], [-b.wz - b.R - 0.03, b.tz + 0.04]]) {
      if (a - c < 0.13) continue
      band(k, b, 'wood', a, c, () => b.low + h * 0.26, () => b.low + h * 0.78, 0.0035)
      for (const y of [0.23, 0.78]) band(k, b, 'seat', a + 0.004, c - 0.004, () => b.low + h * y, () => b.low + h * (y + 0.045), 0.006)
      // Posts between the panels. On a four-door the shut line between the doors runs down one of them
      // (its line leans back a little), never loose across a panel.
      const four = (b.cf + b.cr) / 2 - 0.0345, cut = b.st.four && four < a - 0.04 && four > c + 0.04 ? [a, four, c] : [a, c]
      const post = (z: number, w: number) => band(k, b, 'seat', z + w, z - w, () => b.low + h * 0.25, () => b.low + h * 0.8, 0.006)
      for (let s = 0; s + 1 < cut.length; s++) {
        const from = cut[s], to = cut[s + 1], n = Math.max(1, Math.round((from - to) / 0.17))
        for (let i = s ? 1 : 0; i <= n; i++) post(from - ((from - to) * i) / n, i === n && to === four ? 0.0075 : 0.006)
      }
    }
    if (roofFree(fit)) surfboard(k, b, rack(k, b), 0.52)
  },
  cruiser(k, b, fit) {
    vinyl(k, b, 'chrome'); spear(k, b, 0.5, 0.04)
    // Tail fins growing out of the rear fenders, a round lamp in the end of each.
    const za = b.cr + 0.12, zb = b.tz + 0.004
    for (const sd of SIDES) {
      const rows = steps(12).map((t) => { const z = za + (zb - za) * t, x = b.halfW(Math.max(z, b.tz + 0.06)) - 0.018, y = b.S.y(x - 0.02, z) - 0.012, up = 0.012 + 0.088 * t ** 1.4; return [[sd * (x + 0.012), y - 0.02, z], [sd * (x + 0.01), y + up * 0.7, z], [sd * (x + 0.004), y + up, z], [sd * (x - 0.006), y + up, z], [sd * (x - 0.02), y + up * 0.5, z], [sd * (x - 0.05), y, z]] as V3[] })
      k.add('paint', face(rows.map((r) => r.slice(0, 3)), [sd, 0.2, 0])); k.add('paint', face(rows.map((r) => r.slice(2)), [-sd, 0.8, 0]))
      const e = rows[12]; k.add('paint', face([e, e.map(([, , z]) => [e[5][0], e[5][1] - 0.02, z] as V3)], [0, 0, -1]))
      tube(k, 'chrome', rows.map((r) => [r[2][0] - sd * 0.004, r[2][1] + 0.002, r[2][2]] as V3), 0.0035, 20, 5)
      k.add('chrome', new TorusGeometry(0.02, 0.005, 8, 20), [e[1][0] - sd * 0.022, e[0][1] + 0.055, b.tz - 0.001]); k.add('tail', new SphereGeometry(0.018, 14, 8), [e[1][0] - sd * 0.022, e[0][1] + 0.055, b.tz - 0.001], [0, 0, 0], [1, 1, 0.8])
    }
    // The spare in its case on the back bumper.
    if (!fit.kit) { const r = b.r * 0.78, y = b.low + r + 0.02, z = b.tz - 0.05; k.add('paint', cyl(r, 0.07, 28), [0, y, z], [Math.PI / 2, 0, 0]); k.add('chrome', new TorusGeometry(r, 0.009, 8, 28), [0, y, z - 0.035]); k.add('chrome', disc(r * 0.42, 20), [0, y, z - 0.0365], [0, Math.PI, 0]) }
  },
  trail(k, b, fit) {
    bullBar(k, b, fit); stepBars(k, b, 'chrome'); snorkel(k, b)
    const z = Math.min(b.cr - 0.09, 0.1), w = b.halfW(z) - 0.06
    k.add('chrome', rbox(w * 2, 0.075, 0.1, 0.008), [0, b.deck + 0.045, z]); k.add('black', rbox(0.05, 0.012, 0.006, 0.003), [0, b.deck + 0.06, z - 0.052])
  },
  hauler(k, b, fit) { bullBar(k, b, fit); if (roofFree(fit)) beacon(k, b); crates(k, b); stepBars(k, b, 'black') },
  stomper(k, b, fit) {
    if (!fit.kit) flares(k, b, 'black', 0.03, true)
    bullBar(k, b, fit); stepBars(k, b, 'black'); snorkel(k, b); crates(k, b)
    if (roofFree(fit)) { const z = b.roofF - 0.05, w = roofW(b), y = roofAt(b, 0, z) + 0.03; k.add('black', rbox(w * 1.9, 0.042, 0.045, 0.012), [0, y, z]); for (let i = 0; i < 6; i++) k.add('lamp', disc(0.0165, 16), [w * (-0.78 + i * 0.312), y, z + 0.0235]) }
  },
  camper(k, b, fit) {
    // The V on its nose, sweeping round to the sides in the second look's chrome.
    const y1 = b.noseY - 0.004, z = b.fz + 0.004
    for (const sd of SIDES) beam(k, 'chrome', [0, b.by + 0.045, z + 0.004], [sd * b.nose * 0.4, y1, z - 0.004], 0.01, 0.006)
    spear(k, b, 0.6, 0.035)
    if (roofFree(fit)) surfboard(k, b, rack(k, b), 0.52)
  },
  shaggy(k, b, fit) {
    // A dog: ears over the windscreen's corners, eyes above it, a nose and a tongue on the front.
    const w = roofW(b), y = roofAt(b, 0, b.roofF - 0.03)
    for (const sd of SIDES) {
      k.add('dark', new SphereGeometry(1, 16, 12), [sd * (w + 0.03), y - 0.075, b.roofF - 0.05], [0.1, 0, sd * 0.28], [0.03, 0.12, 0.075])
      k.add('lamp', new SphereGeometry(0.046, 18, 12), [sd * 0.1, y + 0.03, b.roofF - 0.02]); k.add('black', new SphereGeometry(0.024, 14, 10), [sd * 0.093, y + 0.035, b.roofF + 0.02], [0, 0, 0], [1, 1, 0.55])
    }
    k.add('black', new SphereGeometry(0.05, 18, 12), [0, b.noseY - 0.012, b.fz + 0.02], [0, 0, 0], [1.25, 0.85, 0.8])
    tube(k, 'black', [[-0.1, b.ly - 0.012, b.fz + 0.004], [-0.055, b.ly - 0.034, b.fz + 0.007], [0, b.ly - 0.014, b.fz + 0.009], [0.055, b.ly - 0.034, b.fz + 0.007], [0.1, b.ly - 0.012, b.fz + 0.004]], 0.006, 30, 6)
    if (!fit.kit) k.add('tail', rbox(0.055, 0.1, 0.014, 0.007), [0.03, b.ly - 0.075, b.fz + 0.022], [0.12, 0, 0])
    if (roofFree(fit)) { const yy = rack(k, b) + 0.024, z = mid(b); k.add('lamp', cyl(0.022, 0.3, 14), [0, yy, z], [Math.PI / 2, 0, 0]); for (const e of [-1, 1]) for (const sd of SIDES) k.add('lamp', new SphereGeometry(0.034, 14, 10), [sd * 0.027, yy, z + e * 0.16]) }
  },
  schoolbus(k, b, fit) {
    const h = b.deck - b.low
    for (const [a, c] of [[b.wz - b.R - 0.02, -b.wz + b.R + 0.02], [-b.wz - b.R - 0.02, b.tz + 0.03]]) for (const y of [0.42, 0.86]) band(k, b, 'black', a, c, () => b.low + h * y, () => b.low + h * (y + 0.05), 0.005)
    band(k, b, 'black', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + 0.03, () => b.low + 0.055, 0.005)
    const zf = b.roofF + 0.026, y = roofAt(b, 0, b.roofF) - 0.028, w = roofW(b)
    // The name board between its warning lamps. (Dark bars for letters, as it always had.)
    k.add('black', rbox(w * 1.36, 0.052, 0.02, 0.006), [0, y, zf]); k.add('amber', rbox(w * 1.28, 0.038, 0.02, 0.005), [0, y, zf + 0.002])
    for (let i = 0; i < 9; i++) if (i !== 6) k.add('black', rbox(0.018, 0.02, 0.004, 0.002), [w * (-0.52 + i * 0.13), y, zf + 0.0125])
    for (const sd of SIDES) for (const [e, z] of [[1, zf - 0.004], [-1, b.cab!.zb - 0.01]] as const) { k.add('black', cyl(0.027, 0.02, 18), [sd * w * 0.84, y, z], [Math.PI / 2, 0, 0]); k.add(e > 0 ? 'amber' : 'tail', disc(0.021, 18), [sd * w * 0.84, y, z + e * 0.0105], [0, e > 0 ? 0 : Math.PI, 0]) }
    if (roofFree(fit)) for (const t of [0.26, 0.74]) { const z = b.roofF + (b.roofR - b.roofF) * t; k.add('black', rbox(0.27, 0.016, 0.2, 0.006), [0, roofAt(b, 0, z) + 0.006, z]); k.add('dark', rbox(0.23, 0.02, 0.16, 0.006), [0, roofAt(b, 0, z) + 0.01, z]) }
    // The stop sign, folded against the driver's side.
    { const z = b.cf - 0.28, yy = b.low + h * 0.68, x = Math.max(...[-0.066, 0, 0.066].map((d) => b.sideAt(z, yy + d))) + 0.022; k.add('black', rbox(0.024, 0.018, 0.08, 0.004), [x - 0.008, yy, z + 0.06]); k.add('lamp', new CylinderGeometry(0.066, 0.066, 0.006, 8), [x, yy, z], [Math.PI / 8, 0, Math.PI / 2]); k.add('tail', new CylinderGeometry(0.057, 0.057, 0.008, 8), [x + 0.0005, yy, z], [Math.PI / 8, 0, Math.PI / 2]); k.add('lamp', box(0.002, 0.012, 0.066), [x + 0.0055, yy, z]) }
    // Round mirrors out on the front corners, and the crossing arm along the bumper.
    for (const sd of SIDES) { const x = sd * (b.nose + 0.04), z = b.fz + 0.03; tube(k, 'black', [[sd * (b.nose - 0.05), b.S.y(b.nose - 0.05, b.fz - 0.07) - 0.006, b.fz - 0.07], [x - sd * 0.02, b.noseY + 0.07, b.fz - 0.01], [x, b.noseY + 0.11, z]], 0.006, 12, 6); k.add('black', new SphereGeometry(0.032, 14, 10), [x, b.noseY + 0.12, z], [0, 0, 0], [1, 1.1, 0.5]) }
    if (!fit.kit) k.add('amber', rbox(b.nose * 1.1, 0.012, 0.012, 0.004), [-b.nose * 0.3, b.by + 0.03, b.fz + 0.026])
  },
  buggy(k, b, fit) {
    const x = -b.halfW(b.tz + 0.1) + 0.06, z = b.tz + 0.1, y = b.S.y(x, z)
    k.add('black', cyl(0.0035, 0.56, 6), [x, y + 0.28, z]); k.add('tail', face([[[x, y + 0.55, z], [x, y + 0.48, z]], [[x, y + 0.54, z - 0.06], [x, y + 0.49, z - 0.06]], [[x, y + 0.53, z - 0.12], [x, y + 0.5, z - 0.12]]], [1, 0, 0])); k.add('tail', face([[[x, y + 0.55, z], [x, y + 0.48, z]], [[x, y + 0.54, z - 0.06], [x, y + 0.49, z - 0.06]], [[x, y + 0.53, z - 0.12], [x, y + 0.5, z - 0.12]]], [-1, 0, 0]))
    // Four lamps across the top of the cage.
    if (!fit.lights) { const hz = (b.cf + b.cr) / 2 - 0.13, hy = b.crown(hz) + 0.254; k.add('black', rbox(b.wb(hz) * 1.3, 0.014, 0.016, 0.004), [0, hy + 0.022, hz]); for (const t of [-0.75, -0.25, 0.25, 0.75]) roundLamp(k, t * b.wb(hz) * 0.6, hy + 0.05, hz + 0.014, 0.026, 1) }
  },
  miata(k, b, fit) {
    if (!fit.hood) hoodSlots(b, 0.12, 3)
    if (!fit.spoiler) { const z = b.tz + 0.16; for (let i = 0; i < 4; i++) k.add('chrome', rbox(0.3, 0.007, 0.007, 0.003), [0, b.S.y(0, z) + 0.022, z - 0.04 + i * 0.03]); for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.15, b.S.y(0.15, z + 0.07) - 0.002, z + 0.07], [sd * 0.15, b.S.y(0, z) + 0.022, z + 0.05], [sd * 0.15, b.S.y(0, z) + 0.022, z - 0.04], [sd * 0.15, b.S.y(0.15, z - 0.06) - 0.002, z - 0.06]], 0.005, 16, 6) }
  },
  speedster(k, b, fit) {
    // A fairing behind each head.
    const z = b.cr - 0.02
    for (const sd of SIDES) { const x = sd * 0.13; k.add('paint', face(steps(10).map((t) => steps(10).map((u) => { const zz = z - (z - b.tz - 0.1) * t, a = Math.PI * u, h = 0.075 * Math.cos((t * Math.PI) / 2) ** 0.8, xx = x + Math.cos(a) * 0.078 * (1 - t * 0.55); return [xx, b.S.y(xx, zz) + Math.sin(a) ** 0.7 * h - 0.003, zz] as V3 })), [0, 1, 0])); k.add('black', face([0, 1].map((v) => steps(10).map((u) => { const a = Math.PI * u, xx = x + Math.cos(a) * 0.078; return [xx, b.S.y(xx, z) + Math.sin(a) ** 0.7 * 0.075 * (1 - v) - 0.003, z + 0.001] as V3 })), [0, 0, 1])) }
    roundel(k, b, fit, b.cf - 0.12)
  },
  stallion(k, b, fit) {
    const h = b.deck - b.low
    for (const [lo, hi] of [[0.1, 0.18], [0.2, 0.23]]) band(k, b, 'black', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + h * lo, () => b.low + h * hi, 0.003)
    louvres(k, b); hoodPins(k, b)
    if (!fit.kit) splitter(k, b, 0.012)
  },
  bandit(k, b, fit) {
    if (!fit.hood) {
      // The gold bird, wings spread over the nose of the hood.
      const z0 = b.fz - b.st.round - 0.05
      for (const sd of SIDES) for (let i = 0; i < 4; i++) b.decal('amber', (u, v) => { const t = sd > 0 ? 1 - u : u; return [sd * (0.012 + t * (0.17 - i * 0.032)), z0 - i * 0.022 - 0.05 * t * t + 0.034 * t - (0.013 * (1 - t * 0.6)) * v] }, 0.0045, 8, 1)
      b.decal('amber', (u, v) => [0.014 * (1 - 2 * u) * (1 - v * 0.6), z0 + 0.026 - 0.12 * v], 0.0045, 4, 6)
    }
    tee(k, b); louvres(k, b)
    if (!fit.kit) { splitter(k, b, 0.016); flares(k, b, 'paint', 0.014, false) }
  },
  rattler(k, b, fit) { if (!fit.exhaust) sidePipes(k, b); hoodPins(k, b); roundel(k, b, fit); if (!fit.kit) splitter(k, b, 0.02) },
  hellcat(k, b, fit) {
    if (!fit.kit) { flares(k, b, 'paint', 0.03, false); splitter(k, b, 0.026); diffuser(k, b, 5, b.tw * 0.5) }
    if (!fit.hood) hoodSlots(b, 0.2, 4, 0.034)
  },
  gtr(k, b, fit) {
    if (!fit.kit) { flares(k, b, 'paint', 0.016, false); splitter(k, b, 0.024); diffuser(k, b, 5, b.tw * 0.5) }
    fenderVents(k, b); wing(k, b, fit, { up: 0.095, wide: 0.94, part: 'black' })
  },
  vette(k, b, fit) { tee(k, b); fenderVents(k, b, 4); if (!fit.exhaust) sidePipes(k, b); if (!fit.kit) splitter(k, b, 0.014) },
  gullwing(k, b, fit) {
    // Two long ridges down the hood, and a chrome brow over each wheel.
    if (!fit.hood) for (const sd of SIDES) { const a = b.fz - b.st.round - 0.04, c = b.cf + 0.07; k.add('paint', face(steps(12).map((t) => steps(8).map((u) => { const z = a + (c - a) * t, x = sd * 0.13 + 0.042 * (1 - 2 * u), up = 0.02 * Math.sin(Math.PI * u) * Math.sin(Math.PI * Math.min(1, t * 0.9 + 0.1)) ** 0.5; return [x, b.S.y(x, z) + up + 0.0008, z] as V3 })), [0, 1, 0])) }
    if (!fit.kit) for (const zz of [b.wz, -b.wz]) for (const sd of SIDES) tube(k, 'chrome', steps(16).map((t) => { const a = Math.PI * (0.14 + 0.72 * t), z = zz + Math.cos(a) * (b.R + 0.022), y = b.r + Math.sin(a) * (b.R + 0.022); return [sd * (b.sideAt(z, y) + 0.006), y, z] as V3 }), 0.006, 30, 6)
    fenderVents(k, b, 2); spear(k, b, 0.16, 0.05)
    onRoof(k, b, 'chrome', -0.006, 0.006, b.roofF - 0.01, b.roofR + 0.01, 0.003)
    for (const sd of SIDES) onRoof(k, b, 'black', sd * 0.13, sd * 0.133, b.roofF - 0.01, b.roofR + 0.01, 0.002)
  },
  bergmeister(k, b, fit) {
    deckSlots(b, 5, 0.15)
    band(k, b, 'black', b.wz - b.R - 0.02, -b.wz + b.R + 0.02, () => b.low + 0.03, () => b.low + 0.062, 0.003)
    if (!fit.kit) splitter(k, b, 0.014)
    const z = b.fz - 0.24, x = 0.17; k.add('chrome', cyl(0.022, 0.008, 20), [x, b.S.y(x, z) + 0.003, z])
  },
  cottonmouth(k, b, fit) {
    for (const sd of SIDES) { const x = sd * roofW(b) * 0.5; k.add('paint', face(steps(8).map((t) => steps(8).map((u) => { const z = b.roofF - 0.004 - (b.roofF - b.roofR - 0.008) * t, xx = x + roofW(b) * 0.4 * (1 - 2 * u); return [xx, roofAt(b, xx, z) + 0.016 * Math.sin(Math.PI * u) * Math.sin(Math.PI * t) ** 0.4 + 0.0005, z] as V3 })), [0, 1, 0])) }
    if (!fit.exhaust) sidePipes(k, b)
    fenderVents(k, b, 4)
    if (!fit.kit) { splitter(k, b, 0.028); diffuser(k, b, 7, b.tw * 0.7) }
  },
  rally(k, b, fit) {
    if (!fit.lights) lightPods(k, b)
    if (roofFree(fit)) roofScoop(k, b)
    roundel(k, b, fit)
    if (!fit.kit) { flares(k, b, 'paint', 0.018, false); for (const zz of [b.wz, -b.wz]) for (const sd of SIDES) k.add('tail', rbox(0.075, 0.075, 0.006, 0.003), [sd * (b.halfW(zz) - 0.04), b.low - 0.018, zz - b.R - 0.008], [0.1, 0, 0]) }
  },
  lambo(k, b, fit) { if (roofFree(fit)) roofScoop(k, b, 'black'); deckSlots(b, 5, 0.17); if (!fit.kit) { splitter(k, b, 0.026); diffuser(k, b, 7, b.tw * 0.8) } },
  nightfall(k, b, fit) {
    fenderVents(k, b, 3)
    if (!fit.kit) { splitter(k, b, 0.032); diffuser(k, b, 7, b.tw * 0.8) }
    band(k, b, 'black', b.wz - b.R - 0.03, -b.wz + b.R + 0.03, () => b.low + 0.026, () => b.low + 0.055, 0.003)
  },
  hyper(k, b, fit) { sharkFin(k, b); if (!fit.kit) { splitter(k, b, 0.028); diffuser(k, b, 7, b.tw * 0.8) } },
  lemans(k, b, fit) { if (!fit.lights) lightPods(k, b); roundel(k, b, fit); wing(k, b, fit, { up: 0.13, part: 'black' }); if (!fit.kit) { splitter(k, b, 0.024); diffuser(k, b, 5, b.tw * 0.6) } },
  ringmeister(k, b, fit) {
    // A black blade standing behind each door.
    const z = b.cr + 0.24, h = b.deck - b.low
    band(k, b, 'black', z, z - 0.075, () => b.low + 0.03, () => b.low + h * 0.9, 0.0125)
    if (!fit.kit) { splitter(k, b, 0.02); diffuser(k, b, 5, b.tw * 0.7) }
    if (!fit.spoiler) k.add('black', rbox(b.tw * 1.8, 0.012, 0.05, 0.004), [0, b.S.y(0, b.tz + 0.04) + 0.014, b.tz + 0.03], [0.16, 0, 0])
  },
  sovereign(k, b, fit) {
    // The horseshoe, and a chrome curve sweeping down behind each door.
    if (!fit.kit) { const y = b.ly - 0.008, z = b.fz + 0.008; k.add('black', rbox(0.1, 0.1, 0.012, 0.04), [0, y, z]); honey(k, 0, y, z + 0.007, 0.07, 0.075, 0.005, 1); tube(k, 'chrome', steps(20).map((t) => { const a = -Math.PI * 0.22 + Math.PI * 1.44 * t; return [Math.cos(a) * 0.053, y + Math.sin(a) * 0.056, z + 0.006] as V3 }), 0.0065, 40, 6) }
    const z0 = b.cr + 0.3, h = b.deck - b.low
    for (const sd of SIDES) tube(k, 'chrome', steps(18).map((t) => { const a = -Math.PI / 2 + Math.PI * t, y = b.low + h * (0.5 + 0.38 * Math.sin(a)), z = z0 - Math.cos(a) * 0.12; return [sd * (b.sideAt(z, y) + 0.004), y, z] as V3 }), 0.0065, 40, 6)
    if (roofFree(fit)) roofScoop(k, b, 'black')
    if (!fit.kit) diffuser(k, b, 7, b.tw * 0.8)
  },
  zenith(k, b, fit) { sharkFin(k, b); wing(k, b, fit, { up: 0.13, swan: true, part: 'black', chord: 0.12 }); if (!fit.kit) { splitter(k, b, 0.036); diffuser(k, b, 7, b.tw * 0.86) } },
  raiden(k, b, fit) { sharkFin(k, b); if (roofFree(fit)) roofScoop(k, b); roundel(k, b, fit); wing(k, b, fit, { up: 0.15, swan: true, chord: 0.13 }); if (!fit.kit) { splitter(k, b, 0.04); diffuser(k, b, 7, b.tw * 0.86) } },
}

// ---- The Breakaway's own ----
// A snapped tow chain through points, each link turned a quarter from the last.
function chain(k: Kit, pts: V3[], r: number) {
  pts.forEach(([x, y, z], i) => {
    const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)]
    const pitch = Math.atan2(b[1] - a[1], Math.hypot(b[0] - a[0], b[2] - a[2])), yaw = Math.atan2(b[0] - a[0], b[2] - a[2])
    const g = new TorusGeometry(r, r * 0.32, 7, 16)
    g.scale(1.45, 1, 1).rotateX(i % 2 ? Math.PI / 2 : 0).rotateY(-Math.PI / 2).rotateX(-pitch).rotateY(yaw)
    k.add('chrome', g, [x, y, z])
  })
}
function towChain(k: Kit, b: Body, x: number) {
  const z = b.fz + 0.02, y = b.low + 0.04, t = b.tz - 0.02
  k.add('tail', new TorusGeometry(0.021, 0.0065, 8, 20), [x, y, z + 0.006], [0, Math.PI / 2, 0])
  chain(k, [0, 1, 2].map((i) => [x + i * 0.002, y - 0.024 - i * 0.021, z + 0.014 + i * 0.002] as V3).filter((p) => p[1] > 0.012), 0.0125)
  k.add('tail', new TorusGeometry(0.023, 0.007, 8, 20), [0, b.low + 0.012, t - 0.012], [0, Math.PI / 2, 0])
  chain(k, [[0, 0.046, t - 0.032], [0.003, 0.028, t - 0.052], [0.008, 0.017, t - 0.077], [0.013, 0.013, t - 0.104], [0.012, 0.012, t - 0.131], [0.004, 0.012, t - 0.157], [-0.008, 0.012, t - 0.182], [-0.022, 0.012, t - 0.206]], 0.0165)
}
// Two slits of light, slanting in and down.
function glare(k: Kit, b: Body, y: number, x0: number, x1: number, drop: number, h: number) {
  const z = b.fz + 0.012
  for (const sd of SIDES) {
    const at = (o: number, zz: number): V3[][] => [0, 1].map((v) => steps(6).map((u) => { const x = x0 - o + (x1 - x0 + 2 * o) * u, yy = y - drop * (1 - u) + (v ? -1 : 1) * (h * (0.55 + 0.45 * u) + o); return [sd * x, yy, zz] as V3 }))
    k.add('black', face(at(0.006, z), [0, 0, 1])); k.add('lamp', face(at(0, z + 0.002), [0, 0, 1]))
  }
}

export function everydayGeo(id: string, key: string, base: string, style: Partial<Style>) {
  return (k: Kit, fit: ExoticFit, h: ExoticHelpers) => CARS[id](k, draw(k, fit, h, id, key, style, base), fit as Fit)
}
export const EVERYDAY = Object.keys(CARS)
