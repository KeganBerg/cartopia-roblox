// The showroom's rare cars that used to be drawn with the everyday box body, redrawn on Sparkplug
// Customs' lofted bodies (Roblox only; tools/workshop/apply.mjs copies this file to the web game's
// src/scene/workshopRares.ts). Each is one of those bodies with its own proportions (rares.mjs) and
// character, and pieces no built car can have, so it still reads as its own car.
import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from './CarModel'
import { disc, type ExoticFit, type ExoticHelpers } from './exoticCars'
import { SIDES, beam, rbox, sheet as face, tube, type V3 } from './rollCars/kit'
import { draw, type Style } from './workshopGeo'
import { ringsAt } from './workshopParts'

type Body = ReturnType<typeof draw>
type Rare = { key: string; style: Partial<Style>; add: (k: Kit, b: Body, fit: ExoticFit) => void }

const clamp = (x: number, a: number, b: number) => Math.min(b, Math.max(a, x))
const steps = (n: number) => Array.from({ length: n + 1 }, (_, i) => i / n)

// A band along the side between two heights (shares of the body's height), on the body's own rings.
function band(k: Kit, b: Body, part: Parameters<Kit['add']>[0], z0: number, z1: number, lo: (z: number) => number, hi: (z: number) => number, out = 0.0026) {
  for (const sd of SIDES) k.add(part, face(ringsAt(b.loft, z0, z1).map((z) => {
    const p = b.loft.near(z).pts, y0 = lo(z), y1 = hi(z)
    const a = clamp(p[3][1], y0, y1), c = clamp(p[4][1], a, y1)
    return [y0, (y0 + a) / 2, a, (a + c) / 2, c, y1].map((y) => [sd * (b.sideAt(z, y) + out), y, z] as V3)
  }), [sd, 0, 0]))
}

// A bolt-on fender round each wheel: a lip standing out over the tyre, rolled back down to the body.
function flares(k: Kit, b: Body, part: Parameters<Kit['add']>[0], wide: number, bolts: boolean) {
  for (const zz of [b.wz, -b.wz]) for (const sd of SIDES) {
    const n = 28
    // The body's side at each angle, just outside its own arch.
    const at = (i: number, e: number, x: number): V3 => {
      const a = -0.05 + (Math.PI + 0.1) * (i / n), c = Math.cos(a), g = b.R + e
      const z = clamp(zz + c * g, b.tz + 0.014, b.fz - 0.014), y = Math.max(b.low + 0.004, b.r + Math.sin(a) * g)
      const side = b.sideAt(z, clamp(y, b.low + 0.022, b.loft.near(z).pts[4][1]))
      return [sd * (side + x), Math.min(y, b.loft.near(z).pts[5][1] + 0.004 + x * 0.25), z]
    }
    const row = (e: number, x: number) => Array.from({ length: n + 1 }, (_, i) => at(i, e, x))
    // (In short runs, so each faces out from the wheel for itself.)
    const lay = (p: Parameters<Kit['add']>[0], rows: V3[][], way: (a: number) => V3) => {
      for (let i = 0; i < n; i += 4) k.add(p, face(rows.map((r) => r.slice(i, i + 5)), way(-0.05 + (Math.PI + 0.1) * ((i + 2) / n))))
    }
    const rows = [row(0.001, wide * 0.8), row(0.004, wide), row(0.016, wide), row(0.026, wide * 0.72), row(0.036, 0.001)]
    // (Its foot runs on in under the shoulder, so no light shows between them from above.)
    const foot = steps(n).map((t, i) => {
      const [x, y, z] = at(i, 0.036, -0.045)
      return [x, Math.min(y, b.S.y(Math.abs(x), z)) - 0.003, z] as V3
    })
    rows.push(foot)
    lay(part, rows, (a) => [sd, Math.sin(a) * 0.4, Math.cos(a) * 0.4])
    lay('black', [row(0.001, wide * 0.8), row(0.001, -0.02)], (a) => [0, -Math.sin(a), -Math.cos(a)])
    if (bolts) for (const i of [5, 9, 12, 16, 19, 23]) k.add('chrome', new SphereGeometry(0.005, 8, 6), at(i, 0.026, wide * 0.72))
  }
}

// A splitter: a black blade under the nose, its ends turned up.
function splitter(k: Kit, b: Body, reach: number) {
  k.add('black', face([b.fz + reach, b.fz - 0.06].map((z, j) => steps(12).map((t) => {
    const x = (b.nose + 0.028) * (1 - 2 * t)
    return [x, b.low + 0.002, z - (j ? 0 : 0.055 * (Math.abs(x) / b.nose) ** 3)] as V3
  })), [0, 1, 0]))
  k.add('black', face([0.002, -0.008].map((dy) => steps(12).map((t) => {
    const x = (b.nose + 0.028) * (1 - 2 * t)
    return [x, b.low + dy, b.fz + reach - 0.055 * (Math.abs(x) / b.nose) ** 3] as V3
  })), [0, 0, 1]))
  for (const sd of SIDES) k.add('black', rbox(0.005, 0.034, 0.08, 0.002), [sd * (b.nose + 0.026), b.low + 0.014, b.fz + reach - 0.095])
}

// A diffuser: a black tray rising under the tail with upright fins.
function diffuser(k: Kit, b: Body, fins: number, w: number) {
  k.add('black', rbox(w * 2, 0.05, 0.02, 0.006), [0, b.low + 0.03, b.tz + 0.0055])
  k.add('black', rbox(w * 2, 0.008, 0.07, 0.003), [0, b.low + 0.008, b.tz + 0.02], [0.2, 0, 0])
  // (None behind the number plate.)
  for (let i = 0; i < fins; i++) {
    const x = -w * 0.88 + (i * w * 1.76) / (fins - 1)
    if (Math.abs(x) > 0.066) k.add('black', rbox(0.006, 0.044, 0.036, 0.002), [x, b.low + 0.026, b.tz - 0.012])
  }
}

export const RARES: Record<string, Rare> = {
  // Kazumi Kitsune Drift: a low drift coupe on bolt-on fenders, lamps folded into the hood, a
  // ducktail, a long dark stripe climbing its flank and a tow strap.
  kitsune: {
    key: 'coupe',
    style: { nose: 0.72, tail: 0.9, plan: 0.1, fall: 0.045, round: 0.07, haunch: 0.018, pillar: 0.2, tails: 'round', panel: true },
    add(k, b, fit) {
      if (!fit.kit) { flares(k, b, 'paint', 0.026, true); splitter(k, b, 0.02) }
      const z0 = b.wz - b.R - 0.055, z1 = -b.wz + b.R + 0.055, h = b.deck - b.low
      band(k, b, 'black', z0, z1, () => b.low + h * 0.2, (z) => b.low + h * (0.27 + 0.13 * ((z0 - z) / (z0 - z1))))
      band(k, b, 'pink', z0, z1, (z) => b.low + h * (0.295 + 0.13 * ((z0 - z) / (z0 - z1))), (z) => b.low + h * (0.33 + 0.13 * ((z0 - z) / (z0 - z1))))
      // Slats in the hood over the engine.
      if (!fit.hood) for (const sd of SIDES) for (let i = 0; i < 3; i++) b.patch('black', sd * 0.11 - 0.036, sd * 0.11 + 0.036, b.cf + 0.15 - i * 0.027, b.cf + 0.135 - i * 0.027, 0.004)
      // The tow strap.
      if (!fit.kit) k.add('tail', rbox(0.016, 0.05, 0.006, 0.003), [-b.nose * 0.62, b.by - 0.008, b.fz + 0.012])
      // One pipe fatter than the other.
      if (!fit.exhaust) k.add('chrome', new CylinderGeometry(0.022, 0.022, 0.05, 16), [-(b.tw - 0.12), b.low + 0.014, b.tz - 0.018], [Math.PI / 2, 0, 0])
      if (!fit.exhaust) k.add('black', disc(0.018, 16), [-(b.tw - 0.12), b.low + 0.014, b.tz - 0.0435], [0, Math.PI, 0])
      if (!fit.kit) diffuser(k, b, 5, b.tw * 0.55)
    },
  },
  // Liberty Brawler: the long black muscle car. Lamps hidden behind a full-width grille, two long
  // black scallops down the hood, a black band round the tail and one lamp across it.
  charger: {
    key: 'muscle',
    style: { nose: 0.88, tail: 0.95, haunch: 0.026, pinch: 0.003, fall: 0.014, roof: 0.375, pillar: 0.3 },
    add(k, b, fit) {
      const h = b.deck - b.low
      // The band over the tail, sill to sill.
      const zc = b.tz + 0.115, zd = b.tz + 0.06
      // (One sheet a side, up over the shoulder to the middle, on the body's own edges.)
      for (const sd of SIDES) k.add('cream', face(ringsAt(b.loft, zc, zd).map((z) => {
        const p = b.loft.near(z).pts, y0 = b.low + 0.03, o = 0.0028
        return [
          ...[y0, (y0 + p[3][1]) / 2, p[3][1], p[4][1]].map((y) => [sd * (b.sideAt(z, y) + o), y, z] as V3),
          [sd * (p[5][0] + o * 0.8), p[5][1] + o * 0.7, z] as V3,
          [sd * p[6][0], p[6][1] + o, z] as V3,
          ...steps(8).map((t) => { const x = Math.min(p[7][0], p[6][0]) * (1 - t); return [sd * x, b.S.y(x, z) + o, z] as V3 }),
        ]
      }), [sd * 0.6, 0.8, 0]))
      // A chrome belt low along the side and round the wheels.
      for (const [z0, z1] of [[b.wz - b.R - 0.02, -b.wz + b.R + 0.02]]) band(k, b, 'chrome', z0, z1, () => b.low + h * 0.2, () => b.low + h * 0.235, 0.004)
      // Two black scallops down the hood, from the windshield to the lamp lids.
      if (!fit.hood) for (const sd of SIDES) {
        const za = b.fz - b.st.round - 0.13, zb = b.cf + 0.07
        b.decal('black', (u, v) => { const z = za + (zb - za) * v; return [sd * 0.15 + 0.03 * (1 - 2 * u) * (0.65 + 0.35 * v), z] }, 0.0035, 6, 14)
      }
      if (!fit.kit) k.add('black', rbox(b.nose * 1.7, 0.02, 0.05, 0.006), [0, b.low - 0.008, b.fz - 0.03])
      // The filler cap up on the rear fender.
      const fz = -b.wz + 0.13, fx = b.halfW(fz) - 0.04 // (clear of the back glass)
      k.add('chrome', new CylinderGeometry(0.02, 0.02, 0.008, 20), [fx, b.S.y(fx, fz) + 0.003, fz], [0, 0, -0.3])
      k.add('black', new CylinderGeometry(0.008, 0.008, 0.009, 14), [fx, b.S.y(fx, fz) + 0.004, fz], [0, 0, -0.3])
    },
  },
  // Kodiak Ridgeback 4x4: the off-roader ready for a crossing. Rack, snorkel, ladder, light bar,
  // a matt black hood and rope hooks.
  ridgeback: {
    key: 'offroad',
    style: { nose: 0.9 },
    add(k, b, fit) {
      const h = b.deck - b.low
      const za = b.fz - 0.06, zb = b.cf + 0.06
      if (!fit.hood) b.decal('black', (u, v) => { const z = za + (zb - za) * v; return [b.halfW(za) * 0.62 * (1 - 2 * u), z] }, 0.0045, 16, 14)
      band(k, b, 'black', b.wz - b.R - 0.06, -b.wz + b.R + 0.06, () => b.low + 0.03, () => b.low + h * 0.3, 0.003)
      band(k, b, 'amber', b.wz - b.R - 0.06, -b.wz + b.R + 0.06, () => b.low + h * 0.345, () => b.low + h * 0.375, 0.003)
      // A ladder up the back beside the spare, to the rack.
      // (Gone with the rack when a garage wing or light bar stands there.)
      const racked = !fit.spoiler && (fit as { lights?: string }).lights !== 'roofbar'
      const y1 = b.top(b.roofR + 0.02), x0 = -b.tw + 0.03
      if (racked) for (const dx of [0, 0.075]) tube(k, 'black', [[x0 + dx, b.low + 0.12, b.tz - 0.035], [x0 + dx, b.deck, b.tz - 0.04], [x0 + dx, y1, b.roofR - 0.045], [x0 + dx, y1 + 0.035, b.roofR + 0.01]], 0.0055, 20, 6)
      if (racked) for (let i = 0; i < 6; i++) { const y = b.low + 0.15 + ((y1 - b.low - 0.18) * i) / 5, t = clamp((y - b.deck) / (y1 - b.deck), 0, 1); beam(k, 'black', [x0, y, b.tz - 0.038 + (b.roofR - b.tz - 0.006) * t], [x0 + 0.075, y, b.tz - 0.038 + (b.roofR - b.tz - 0.006) * t], 0.007) }
    },
  },
  // Nordvik Wraith: a hypercar out of the north. A wing hung from two swan necks, a scoop on the
  // roof, blades at the nose, amber light lines, and a tail that's all diffuser.
  wraith: {
    key: 'wedge',
    style: { nose: 0.38, tail: 0.98, haunch: 0.03, pinch: 0.024, plan: 0.12, endW: 0.78, fall: 0.11, roof: 0.33, pillar: 0.3 },
    add(k, b, fit) {
      const h = b.deck - b.low
      if (!fit.kit) {
        splitter(k, b, 0.036); diffuser(k, b, 7, b.tw * 0.86)
      }
      // An amber line along the sill, rising into the intake.
      band(k, b, 'black', b.wz - b.R - 0.03, -b.wz + b.R + 0.03, () => b.low + 0.026, () => b.low + h * 0.2, 0.003)
      band(k, b, 'amber', b.wz - b.R - 0.03, -b.wz + b.R + 0.03, () => b.low + h * 0.215, () => b.low + h * 0.24, 0.0032)
      // The roof scoop: a black mouth under a painted hood that runs back into the engine cover.
      {
        const z0 = b.roofF - 0.06, z1 = b.roofR + 0.012
        const at = (t: number) => z0 + (z1 - z0) * t
        const row = (t: number): V3[] => {
          const z = at(t), y = b.top(z) - 0.004, w = 0.06 - 0.03 * t, up = 0.04 * (1 - t) ** 0.8 + 0.006
          return [[w, y, z], [w - 0.004, y + up * 0.7, z], [w - 0.02, y + up, z], [0, y + up + 0.003, z], [-w + 0.02, y + up, z], [-w + 0.004, y + up * 0.7, z], [-w, y, z]]
        }
        const rows = steps(8).map(row)
        k.add('paint', face(rows, [0, 1, 0]))
        k.add('black', face([rows[0], rows[0].map(([x, , z]) => [x, b.top(z) - 0.004, z + 0.001] as V3)], [0, 0, 1]))
      }
      // Louvres over the engine.
      const e0 = b.cr - 0.05, e1 = b.tz + 0.13
      for (let i = 0; i < 6; i++) { const z = e0 + ((e1 - e0) * i) / 6; b.patch('black', -0.13, 0.13, z, z + (e1 - e0) / 6 * 0.62, 0.005) }
      // The wing.
      if (!fit.spoiler) {
        const wy = b.crown(b.tz + 0.08) + 0.125, wz = b.tz + 0.035, span = b.tw + 0.05
        const foil = (c: number, z: number, y: number, a: number) => {
          const sec = [[0.5, 0], [0.3, 0.13], [0, 0.17], [-0.3, 0.1], [-0.5, 0], [-0.3, -0.04], [0, -0.03], [0.3, -0.03], [0.5, 0]]
          const row = (x: number) => sec.map(([u, v]) => { const dz = u * c, dy = v * c * 0.75; return [x, y + dy * Math.cos(a) - dz * Math.sin(a), z + dz * Math.cos(a) + dy * Math.sin(a)] as V3 })
          k.add('black', face([row(span), row(0), row(-span)].map((r) => r.slice(0, 5)), [0, 1, 0]))
          k.add('black', face([row(span), row(0), row(-span)].map((r) => r.slice(4)), [0, -1, 0]))
        }
        foil(0.12, wz, wy, 0.12)
        k.add('amber', rbox(span * 2, 0.004, 0.006, 0.002), [0, wy + 0.0085, wz - 0.062])
        for (const sd of SIDES) {
          k.add('black', rbox(0.006, 0.066, 0.15, 0.004), [sd * span, wy - 0.008, wz])
          const x = sd * span * 0.42, fz = b.tz + 0.16
          tube(k, 'black', [[x, b.S.y(x, fz) - 0.004, fz], [x, wy - 0.02, fz - 0.012], [x, wy + 0.03, wz + 0.055], [x, wy + 0.014, wz + 0.004]], 0.0075, 18, 6)
        }
      }
      // A light line right across the tail.
      k.add('tail', rbox(b.tw * 1.9, 0.007, 0.006, 0.003), [0, b.ty + 0.03, b.tzF - 0.002])
    },
  },
}

export function rareGeo(id: string) {
  const c = RARES[id]
  return (k: Kit, fit: ExoticFit, h: ExoticHelpers) => c.add(k, draw(k, fit, h, id, c.key, c.style), fit)
}
