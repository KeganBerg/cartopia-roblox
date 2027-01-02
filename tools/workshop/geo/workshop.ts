// Sparkplug Customs' bodies drawn as lofted cars (Roblox only, tools/workshop/apply.mjs
// copies this file to the web game's src/scene/workshopGeo.ts). Kegan's call 2026-12-26: the
// built cars must look as good as the best cars in the game (the Lucky Roll cars, the Nocturne),
// so each body is a smooth loft like theirs, with real glass, lamps, trim and wheel arches,
// instead of the parametric box body.
//
// Each base car "cw_<body>_<roof>" keeps its parametric body's numbers (carLooks MODEL_SHAPE over
// CarModel's SHAPES), so wheels, mods, hats and the cabin all land where they did. The loft is
// drawn to those numbers: the deck at lift + body, the hood at the frame's hood line, the roof at
// the frame's roof over its span. The FRONT and BACK steps are the shape flags (lamps, quad,
// grille, ducktail, lightbar, wing) read at draw time, so tools/models/export.test.tsx's kit
// split (each front and back drawn, then compared triangle by triangle) works as before: the body
// loft never changes with them, only the pieces they add.
import { BufferGeometry, CylinderGeometry, Float32BufferAttribute, SphereGeometry, TorusGeometry } from 'three'
import { carFrame, type Kit, type Part } from './CarModel'
import { MODEL_SHAPE } from './carLooks'
import { Loft } from './loft'
import { Surface, box, disc, glassRing, greenhouse, honey, poly, type ExoticFit, type ExoticHelpers } from './exoticCars'
import { SIDES, beam, cabin, rbox, sheet as face, tube, wellX, type V3 } from './rollCars/kit'
import { hotrod } from './workshopHotrod'
import { engineOut, ringsAt, shell } from './workshopParts'
import { SOLIDS, TOPS, solids } from './workshopSeat'

type Sh = Record<string, any>

// CarModel's SHAPES for the bodies (its own numbers; MODEL_SHAPE goes over them).
const BASE: Record<string, Sh> = {
  hatch: { len: 1.06, wid: 0.68, body: 0.25, lift: 0.09, cabinLen: 0.66, cabinH: 0.25, cabinZ: -0.13, taper: 0.84, hood: 0.02, wheel: 0.15, drop: 0.05, nose: 0.05 },
  truck: { len: 1.38, wid: 0.74, body: 0.32, lift: 0.18, cabinLen: 0.5, cabinH: 0.31, cabinZ: 0.2, taper: 0.88, hood: 0, wheel: 0.2, drop: 0.03, nose: 0.06, bed: true },
  coupe: { len: 1.26, wid: 0.72, body: 0.21, lift: 0.08, cabinLen: 0.5, cabinH: 0.2, cabinZ: -0.16, taper: 0.62, hood: 0.03, wheel: 0.16, drop: 0.03, nose: 0.06 },
  roadster: { len: 1.08, wid: 0.66, body: 0.2, lift: 0.08, cabinLen: 0.42, cabinH: 0.16, cabinZ: -0.12, taper: 0.7, hood: 0.02, wheel: 0.14, drop: 0.02, nose: 0.06, open: true },
  muscle: { len: 1.32, wid: 0.7, body: 0.25, lift: 0.1, cabinLen: 0.52, cabinH: 0.21, cabinZ: -0.16, taper: 0.76, hood: 0.05, wheel: 0.16, drop: 0.02, nose: 0.05, scoop: true },
  rally: { len: 1.2, wid: 0.68, body: 0.24, lift: 0.11, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.74, hood: 0.02, wheel: 0.16, drop: 0.05, nose: 0.05, scoop: true },
  wedge: { len: 1.3, wid: 0.78, body: 0.14, lift: 0.07, cabinLen: 0.56, cabinH: 0.15, cabinZ: 0.02, taper: 0.42, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  van: { len: 1.28, wid: 0.72, body: 0.27, lift: 0.12, cabinLen: 1.08, cabinH: 0.33, cabinZ: -0.06, taper: 0.97, hood: 0, wheel: 0.15, drop: 0, nose: 0.02 },
  suv: { len: 1.18, wid: 0.74, body: 0.3, lift: 0.17, cabinLen: 0.7, cabinH: 0.27, cabinZ: -0.14, taper: 0.95, hood: 0, wheel: 0.19, drop: 0.03, nose: 0.03 },
  super: { len: 1.28, wid: 0.76, body: 0.16, lift: 0.07, cabinLen: 0.5, cabinH: 0.16, cabinZ: -0.04, taper: 0.56, hood: 0.02, wheel: 0.15, drop: 0.03, nose: 0.07, scoop: true },
}

// Each body's character: how high its nose and tail stand (share of the body's height), how
// round its corners are seen from above, how far its haunches swell over the wheels and its waist
// pinches, its own lamps (the FRONT step's "stock"), its tail lamps, chrome or black bumpers.
export type Style = {
  nose: number; tail: number; endW: number; plan: number; haunch: number; pinch: number
  // How far the hood falls from the windscreen to the nose, how long the nose's own rounding is,
  // how wide the roof is (share of the width), how long the painted rear pillar is, and whether
  // the shoulder is a crisp edge.
  fall: number; round: number; roof: number; pillar: number; crisp?: boolean; panel?: boolean
  lamps: 'oval' | 'round' | 'swept' | 'faired' | 'twin' | 'square' | 'blade' | 'pods' | 'none'
  tails: 'block' | 'round' | 'strip' | 'wide' | 'tall' | 'none'
  chrome: boolean; hoodVents?: boolean; intakes?: boolean; skirts?: boolean
  // A boxy cabin of painted panels (the van and the off-roader).
  boxy?: boolean
  // Its own windows, in shares of the cabin from the windscreen's foot (0) to its back (1): where the
  // painted side panel starts, the posts between the open windows ahead of it, the windows cut in it.
  cab?: { post: number; posts?: number[]; windows?: { z: [number, number]; v: [number, number] }[]; rear: { u: [number, number]; v: [number, number] }[] }
  // How far the glass bows between the body and the roof (0: straight lines).
  arc?: number
  // Four doors: a second shut line and handle on each side.
  four?: boolean
}
const STYLE: Record<string, Style> = {
  hatch: { nose: 0.72, tail: 0.94, endW: 0.88, plan: 0.09, haunch: 0.01, pinch: 0.002, fall: 0.03, round: 0.09, roof: 0.42, pillar: 0.13, lamps: 'oval', tails: 'tall', chrome: false },
  truck: { nose: 0.9, tail: 0.97, endW: 0.95, plan: 0.045, haunch: 0.014, pinch: 0, fall: 0.008, round: 0.04, roof: 0.42, pillar: 0.08, crisp: true, lamps: 'round', tails: 'tall', chrome: true },
  coupe: { nose: 0.6, tail: 0.86, endW: 0.82, plan: 0.12, haunch: 0.014, pinch: 0.008, fall: 0.055, round: 0.08, roof: 0.375, pillar: 0.25, lamps: 'swept', tails: 'strip', chrome: false, skirts: true, panel: true },
  roadster: { nose: 0.62, tail: 0.8, endW: 0.76, plan: 0.15, haunch: 0.022, pinch: 0.01, fall: 0.05, round: 0.1, roof: 0.38, pillar: 0.2, lamps: 'faired', tails: 'round', chrome: true },
  muscle: { nose: 0.86, tail: 0.94, endW: 0.94, plan: 0.05, haunch: 0.014, pinch: 0.008, fall: 0.012, round: 0.035, roof: 0.385, pillar: 0.24, crisp: true, lamps: 'twin', tails: 'wide', chrome: true, panel: true },
  rally: { nose: 0.74, tail: 0.92, endW: 0.9, plan: 0.06, haunch: 0.03, pinch: 0.002, fall: 0.035, round: 0.05, roof: 0.41, pillar: 0.12, crisp: true, lamps: 'square', tails: 'block', chrome: false, skirts: true },
  wedge: { nose: 0.36, tail: 0.96, endW: 0.84, plan: 0.08, haunch: 0.014, pinch: 0.008, fall: 0.115, round: 0.03, roof: 0.36, pillar: 0.26, crisp: true, lamps: 'blade', tails: 'strip', chrome: false, hoodVents: true, intakes: true, skirts: true, panel: true },
  super: { nose: 0.46, tail: 0.92, endW: 0.78, plan: 0.13, haunch: 0.03, pinch: 0.018, fall: 0.085, round: 0.05, roof: 0.36, pillar: 0.2, lamps: 'pods', tails: 'wide', chrome: false, hoodVents: true, intakes: true, skirts: true, panel: true },
  van: { nose: 0.84, tail: 0.985, endW: 0.95, plan: 0.06, haunch: 0.012, pinch: 0, fall: 0.03, round: 0.05, roof: 0.44, pillar: 0.5, lamps: 'round', tails: 'tall', chrome: true, boxy: true },
  suv: { nose: 0.93, tail: 0.985, endW: 0.96, plan: 0.035, haunch: 0.008, pinch: 0, fall: 0.008, round: 0.03, roof: 0.44, pillar: 0.1, crisp: true, lamps: 'round', tails: 'tall', chrome: false, boxy: true },
}

// A half section of the body at z: tucked in under the sill, fullest a little below the
// shoulder, the shoulder one crisp line under a crowned top (9 points; the side is point 4, the top
// starts at point 6). Hard only along the sill and that line, so the sides and top read smooth.
function sideRing(z: number, w: number, yb: number, ysh: number, yd: number, yc: number, flat: boolean, crisp = false) {
  const mid = yb + (ysh - yb) * 0.5
  return {
    z,
    pts: [
      [0, yb], [w - 0.05, yb, true], [w - (crisp ? 0.022 : 0.014), yb + 0.02, true], [w, mid], [w - 0.005, ysh],
      [w - 0.015, ysh + (yd - ysh) * 0.7, true], [w - 0.06, yd], [w * (flat ? 0.66 : 0.48), yc + 0.002], [0, yc],
    ] as [number, number, boolean?][],
  }
}

// A sheet through a grid of points (rows along the car, front first; each row left to right as
// seen from the driver's seat, +x first), facing up and out.
function sheet(rows: V3[][]) {
  const n = rows[0].length
  const idx: number[] = []
  for (let j = 0; j + 1 < rows.length; j++) for (let i = 0; i + 1 < n; i++) {
    const a = j * n + i, b = a + 1, c = b + n, d = a + n
    idx.push(a, c, b, a, d, c)
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(rows.flat(2), 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array(rows.length * n * 2).fill(0), 2))
  g.setIndex(idx)
  g.computeVertexNormals()
  return g
}

// A band between two lines of points, facing `out`.
function strip(a: V3[], b: V3[], out: V3) {
  const g = sheet([a, b])
  const n = g.getAttribute('normal')
  const i = Math.floor(a.length / 2)
  if (n.getX(i) * out[0] + n.getY(i) * out[1] + n.getZ(i) * out[2] >= 0) return g
  return sheet([b, a])
}

// A round headlight: a chrome bezel round a black bowl, the lens in it, and a fine ring in the lens.
export function roundLamp(k: Kit, x: number, y: number, z: number, r: number, dir: 1 | -1) {
  k.add('black', new CylinderGeometry(r * 1.14, r * 1.14, 0.014, 24), [x, y, z - dir * 0.005], [Math.PI / 2, 0, 0])
  k.add('chrome', new TorusGeometry(r * 1.04, r * 0.13, 8, 28), [x, y, z + dir * 0.003])
  k.add('lamp', new SphereGeometry(r * 0.86, 20, 8, 0, Math.PI * 2, 0, Math.PI / 2), [x, y, z + dir * 0.002], [dir * Math.PI / 2, 0, 0], [1, 0.28, 1])
  k.add('chrome', new TorusGeometry(r * 0.4, r * 0.05, 5, 20), [x, y, z + dir * (0.003 + r * 0.24)])
}
// One bulb of a modern lamp: a small lens in a chrome cup.
function bulb(k: Kit, x: number, y: number, z: number, r: number) {
  k.add('chrome', new TorusGeometry(r, r * 0.2, 6, 20), [x, y, z])
  k.add('lamp', new SphereGeometry(r * 0.92, 16, 6, 0, Math.PI * 2, 0, Math.PI / 2), [x, y, z - 0.001], [Math.PI / 2, 0, 0], [1, 0.35, 1])
}

const ease = (t: number) => t * t * (3 - 2 * t)
const clamp = (x: number, a: number, b: number) => Math.min(b, Math.max(a, x))

// The draw for one base car (id "cw_<key>_<roof>", drawn on its parametric body `body`).
export function workshopGeo(id: string, key: string) {
  return (k: Kit, fit: ExoticFit, h: ExoticHelpers) => { if (key === 'hotrod') hotrod(k, fit, h, id); else draw(k, fit, h, id, key) }
}

// (`tweak`: a car of its own on one of these bodies, geo/rares.ts, changes the body's character and
// adds its own pieces to what this returns. `base`: the body it's drawn on, when its own is one of
// the everyday bodies, geo/everyday.ts.)
export function draw(k: Kit, fit: ExoticFit, h: ExoticHelpers, id: string, key: string, tweak: Partial<Style> = {}, base?: string) {
  const own = MODEL_SHAPE[id] as { body: string; shape: Sh }
  const s: Sh = { ...BASE[base ?? own.body], ...own.shape }
  const st = { ...STYLE[base ?? own.body], ...tweak }
  const F = carFrame(own.body as never, id)
  const L = s.len, fz = L / 2, tz = -L / 2, wz = L * 0.33
  // (Road cars' wheels in proportion, as real ones are; the tall ones keep theirs.)
  const r = s.wheel * (s.lift >= 0.12 ? 1 : 0.88)
  const W = s.wid / 2 + 0.012
  const deck = F.deck > s.lift + 0.05 && !(F.deck > s.lift + s.body + 0.08) ? F.deck : s.lift + s.body
  const hood = Math.min(deck, F.hoodTop - s.hood)
  const low = s.lift + 0.004
  const noseY = low + (hood - low) * st.nose
  const tailY = low + (deck - low) * st.tail
  const cf = s.cabinZ + s.cabinLen / 2 // where the cabin starts (the windscreen's foot)
  const cr = s.cabinZ - s.cabinLen / 2
  const bed = !!s.bed
  const open = !!s.open
  const R = r * 1.07
  const boxy = !!st.boxy && !open
  const off = key === 'offroad'
  // How near the tail the cabin's back may stand.
  const inset = st.boxy ? 0.022 : 0.05
  // The HOOD step, and the second colour's.
  const bonnet: string = s.bonnet ?? (st.hoodVents ? 'vents' : s.scoop ? 'scoop' : 'flat')
  const tone: string | undefined = s.tone

  // ---- The body: one loft nose to tail ----
  // Plan: full width, rounded in at the ends, swelling over each axle, pinched at the doors.
  const halfW = (z: number) => {
    const t = Math.min(fz - z, z - tz)
    const end = t >= st.plan ? 1 : st.endW + (1 - st.endW) * Math.sqrt(1 - (1 - t / st.plan) ** 2)
    const bump = st.haunch * (Math.exp(-(((z - wz) / (r * 1.5)) ** 2)) + Math.exp(-(((z + wz) / (r * 1.5)) ** 2)))
    return (W - st.haunch * 0.4) * end + bump - st.pinch * Math.exp(-((z / 0.22) ** 2))
  }
  // Crown height along the car: the nose rising to the hood, the hood to the cowl, the deck, the
  // tail dropping to its own height.
  const hoodEnd = Math.min(cf + 0.04, fz - 0.16)
  const hoodAt = (z: number) => hood - st.fall * clamp((z - hoodEnd) / (fz - hoodEnd), 0, 1) ** 1.25
  const crown = (z: number) => {
    if (z >= fz - st.round) {
      const t = clamp((fz - z) / st.round, 0, 1)
      const top = hoodAt(fz - st.round)
      return Math.min(noseY, top) + (top - Math.min(noseY, top)) * Math.sqrt(1 - (1 - t) ** 2)
    }
    if (z >= hoodEnd) return hoodAt(z)
    if (z > cf) return hood + (deck - hood) * ease(clamp((hoodEnd - z) / Math.max(0.02, hoodEnd - cf), 0, 1))
    if (z >= tz + 0.14) return deck
    const t = clamp((tz + 0.14 - z) / 0.14, 0, 1)
    return deck + (tailY - deck) * t * t
  }
  const zs: number[] = [fz, fz - 0.008, fz - 0.02, fz - 0.036, fz - 0.056, fz - 0.082, fz - 0.115, fz - 0.16].concat(Array.from({ length: 5 }, (_, i) => cf + 0.04 + ((fz - 0.2 - cf - 0.04) * i) / 5))
  for (const z of [...[wz, -wz].flatMap((c) => [-1, -0.7, -0.35, 0, 0.35, 0.7, 1].map((t) => c + t * R)), cf, (cf + cr) / 2 + 0.06, (cf + cr) / 2 - 0.06, cr]) if (z < fz - 0.19 && z > tz + 0.17) zs.push(z)
  zs.push(tz + 0.15, tz + 0.11, tz + 0.078, tz + 0.052, tz + 0.032, tz + 0.017, tz + 0.006, tz)
  zs.sort((a, b) => b - a)
  const uniq = zs.filter((z, i) => i === 0 || zs[i - 1] - z > 0.005)
  const rings = uniq.map((z) => {
    const w = halfW(z)
    let yc = crown(z)
    const endLift = Math.max(0, 1 - Math.min(fz - z, z - tz) / 0.08)
    const yb = low + endLift * 0.025
    // A crowned top falling away to the shoulder, so light runs along the fenders.
    let yd = yc - (st.crisp ? 0.012 : 0.02)
    // Fenders: where the wheel would stand above the body's shoulder (the low sports bodies), the
    // shoulder swells up over it, so each wheel sits under a rounded fender, the hood running
    // down between them, instead of a tyre poking up past a flat slab.
    // It fades out into the nose and tail, but never dips under the wheel arch itself.
    const hump = (c: number) => Math.exp(-(((z - c) / (r * 1.9)) ** 2))
    const fade = ease(clamp(Math.min(fz - z, z - tz) / 0.14, 0, 1))
    const fen = Math.max(hump(wz) * fade, hump(-wz) * fade)
    const arch = (c: number) => Math.abs(z - c) < R ? r + Math.sqrt(R * R - (z - c) ** 2) + 0.024 : 0
    const over = r + R + 0.024 - yd
    if (over > 0) yd += over * fen
    yd = Math.max(yd, arch(wz), arch(-wz))
    // (The hood and the deck come up between them, so they're one surface with their fenders.)
    if (!bed) yc = Math.max(yc, yc + (yd - 0.006 - yc) * 0.8 * ease(clamp(Math.max(z - hoodEnd - 0.02, cr - 0.06 - z) / 0.1, 0, 1)))
    const ysh = Math.max(yb + 0.04, yd - 0.024)
    return sideRing(z, w, yb, ysh, yd, yc, bed, st.crisp)
  })
  const loft = new Loft(rings, 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 6, 4)
  TOPS[id] = { y: (x, z) => S.y(x, z), back: cf + 0.045, r }

  // A decal lying on the body, following its curve, lifted `out`: at(u, v) gives its x and z, u
  // across from the car's left (+x) and v from front to back, both 0 to 1.
  const decal = (part: Parameters<Kit['add']>[0], at: (u: number, v: number) => [number, number], out: number, n = 6, m = 4) =>
    k.add(part, sheet(Array.from({ length: m + 1 }, (_, j) => Array.from({ length: n + 1 }, (_, i) => {
      const [x, z] = at(i / n, j / m)
      return [x, S.y(x, z) + out, z] as V3
    }))))
  const patch = (part: Parameters<Kit['add']>[0], xa: number, xb: number, za: number, zb: number, out: number, n = 6, m = 4) =>
    decal(part, (u, v) => [Math.max(xa, xb) + (Math.min(xa, xb) - Math.max(xa, xb)) * u, za + (zb - za) * v], out, n, m)
  const dot = (part: Parameters<Kit['add']>[0], x: number, z: number, rad: number, out: number) =>
    decal(part, (u, v) => [x + rad * v * Math.cos(u * Math.PI * 2), z - rad * v * Math.sin(u * Math.PI * 2)], out, 14, 2)

  // How far out the body's side is at a place along it and a height. (Its wheel openings are cut
  // afterwards, with every other car's: tools/coachwork.)
  const sideAt = (z: number, y: number) => {
    const p = loft.near(z).pts
    for (let i = 1; i < 6; i++) if (y <= p[i + 1][1]) return p[i][0] + (p[i + 1][0] - p[i][0]) * clamp((y - p[i][1]) / Math.max(1e-4, p[i + 1][1] - p[i][1]), 0, 1)
    return p[6][0]
  }

  // ---- The cabin ----
  const roofY = F.roof - (boxy ? 0.028 : 0.015)
  let roofF = F.roofZ + F.roofLen / 2, roofR = F.roofZ - F.roofLen / 2
  const baseAt = (z: number) => crown(z) - 0.006
  const wb = (z: number) => Math.min(halfW(z) - 0.03, s.wid / 2 - 0.035)
  const wr = Math.max(0.12, Math.min(s.wid * st.roof, s.wid / 2 - 0.035) - 0.01)
  let pane: Loft | undefined
  let cab: ReturnType<typeof shell> | undefined
  let top = (_z: number) => roofY + 0.01
  if (!open) {
    // The glass runs from the cabin's foot to its back, and the roof lies where the body's frame
    // has it (cars.mjs: taper and fastback set the rake of each end), so hats and roof mods land on it.
    const front = clamp(cf, cr + 0.25, fz - 0.14)
    const back = clamp(cr, tz + inset, front - 0.25)
    roofF = Math.min(roofF, front - 0.04)
    roofR = Math.max(roofR, back + (boxy ? 0.045 : 0.03))
    const g: { z: number; t: number }[] = [
      { z: front, t: 0.03 },
      { z: front - (front - roofF) * 0.36, t: 0.4 },
      { z: front - (front - roofF) * 0.72, t: 0.76 },
      { z: front - (front - roofF) * 0.92, t: 0.96 },
      { z: roofF, t: 1 },
      { z: (roofF + roofR) / 2, t: 1.012 },
      { z: roofR, t: 1 },
      { z: roofR - (roofR - back) * 0.12, t: 0.95 },
      { z: roofR - (roofR - back) * 0.45, t: 0.62 },
      { z: roofR - (roofR - back) * 0.78, t: 0.28 },
      { z: back, t: 0.03 },
    ].map(({ z, t }) => ({ z, t: t < 1 ? t ** (1 / (1 + (st.arc ?? 0.18))) : t }))
    const keys = g.filter((p, i) => i === 0 || g[i - 1].z - p.z > 0.012).map(({ z, t }) => {
      const b = baseAt(z)
      const top = b + (roofY - b) * t
      const lean = (wb(z) - wr) * clamp(t, 0, 1)
      return glassRing(z, wb(z), b, Math.max(0.1, wb(z) - lean), Math.max(b + 0.02, top), true)
    })
    const glass = new Loft(keys, 5)
    pane = glass
    k.add('glass', glass.geometry({ capFront: true, capBack: true }))
    greenhouse(k, h, glass, {
      roof: [roofF, roofR],
      pillar: boxy ? [front, roofF] : [back + 0.002, back], // (painted posts stand there instead, below)
      // (A boxy cabin's painted panels cover the rest of it.)
      belt: [front, st.cab ? front + (back - front) * st.cab.post : boxy ? (off ? back + 0.095 : front - 0.445) : back],
      mirror: [front - 0.05, wb(front) - 0.035, baseAt(front) + 0.012],
      roofPart: 'paint',
    })
    // The rear pillars in the body's paint, leaning forward, and a black post behind each door.
    const lie = (sd: number, z: number, v: number, o: number): V3 => {
      const p = glass.near(z).pts
      return [sd * (p[1][0] + (p[2][0] - p[1][0]) * v + o), p[1][1] + (p[2][1] - p[1][1]) * v + o * 0.7, z]
    }
    const lean = bed ? 0 : 0.07
    if (!boxy) for (const sd of SIDES) {
      // The windscreen's posts in the body's paint, running up into the roof (over greenhouse's black ones).
      const foot = front - (front - roofF) * 0.04
      k.add('paint', face(Array.from({ length: 17 }, (_, i) => {
        const z = foot - (foot - (roofF - 0.05)) * (i / 16), p = glass.near(z).pts
        const q = ease(clamp((roofF + 0.03 - z) / 0.08, 0, 1)), m = 1 - 0.62 * q, d1 = 1 - 0.9 * q // (melting into the roof's edge)
        const [sx, sy] = [p[2][0] - p[1][0], p[2][1] - p[1][1]], l = Math.hypot(sx, sy) || 1
        // (Its outer foot down the side glass, its inner one on the windscreen.)
        const d = Math.min(0.019, l * 0.8)
        return [[p[2][0] - sx / l * d * d1 + 0.004, p[2][1] - sy / l * d * d1, z], [p[2][0] + 0.0125 * m, p[2][1] + 0.004 * m, z], [p[2][0] + 0.004 * m, p[2][1] + 0.0145 * m, z], ...[0.005, 0.01, 0.014].map((dx) => [p[2][0] - dx, glass.top(p[2][0] - dx, z, 1) + 0.0105 * m, z]), [p[2][0] - 0.0215, glass.top(p[2][0] - 0.0215, z, 1) - 0.002, z]].map(([x, y, zz]) => [sd * x, y, zz] as V3)
      }), [sd, 0.8, 0.3]))
      // (A long back glass gets a long pillar, so a fastback's flank runs down with its roof.)
      const post = back + (bed ? st.pillar : Math.max(st.pillar, (roofR - back) * 0.78))
      const lines = Array.from({ length: 25 }, (_, i) => Array.from({ length: 6 }, (_, j) => {
        const v = j / 5
        const za = Math.min(post + lean * v, roofF - 0.05)
        return lie(sd, za + (back + 0.004 - za) * (i / 24), v, 0.01)
      }))
      k.add('paint', sheet(sd > 0 ? lines.map((l) => [...l]) : lines.map((l) => [...l].reverse())))
      const mid = (front + back) / 2 - 0.05
      if (!bed && mid - post > 0.12) {
        const edge = (dz: number) => Array.from({ length: 6 }, (_, j) => lie(sd, mid + dz + 0.03 * (j / 5), j / 5, 0.003))
        k.add('black', strip(edge(0.012), edge(-0.012), [sd, 0.2, 0]))
      }
    }
    if (boxy) {
      const mid = off ? (front + back) / 2 + 0.03 : front - 0.44
      const at = (t: number) => front + (back - front) * t
      const c = st.cab
      cab = shell(k, glass, c ? {
        front, back, roofF, roofR, post: at(c.post), posts: (c.posts ?? []).map(at),
        windows: (c.windows ?? []).map((w) => ({ z: [at(w.z[0]), at(w.z[1])] as [number, number], v: w.v })), rear: c.rear,
      } : {
        front, back, roofF, roofR,
        post: off ? back + 0.1 : mid,
        posts: off ? [mid] : [],
        windows: off ? [] : [{ z: [mid - 0.09, mid - 0.34], v: [0.3, 0.82] }],
        rear: off ? [{ u: [-0.78, 0.78], v: [0.24, 0.8] }] : [{ u: [-0.84, -0.09], v: [0.26, 0.82] }, { u: [0.09, 0.84], v: [0.26, 0.82] }],
      })
      top = cab.top
      if (tone === 'roof') cab.roof('stripe', 0.003)
      if (off) {
        // A gutter along the roof, a snorkel up the windscreen's side, and on the Safari roof a rack.
        const wd = cab.half((roofF + roofR) / 2)
        // (A garage wing, rack or light bar up there takes the rack's place.)
        if (s.rack && !fit.spoiler && (fit as { lights?: string }).lights !== 'roofbar') {
          const y0 = top((roofF + roofR) / 2), a = roofF - 0.03, b = roofR + 0.03, x = wd - 0.05
          for (const y of [y0 + 0.03, y0 + 0.06]) {
            for (const sd of SIDES) beam(k, 'black', [sd * x, y, a], [sd * x, y, b], 0.011)
            for (const z of [a, b]) beam(k, 'black', [-x, y, z], [x, y, z], 0.011)
          }
          for (let i = 1; i < 8; i++) beam(k, 'black', [-x, y0 + 0.03, a + ((b - a) * i) / 8], [x, y0 + 0.03, a + ((b - a) * i) / 8], 0.009, 0.014)
          for (const sd of SIDES) for (const z of [a, (a + b) / 2, b]) beam(k, 'black', [sd * x, y0 - 0.006, z], [sd * x, y0 + 0.06, z], 0.012)
          // Four spot lamps along its front, a jerry can and a rolled tarp on it.
          for (const dx of [-0.21, -0.07, 0.07, 0.21]) roundLamp(k, dx, y0 + 0.052, a + 0.018, 0.028, 1)
          k.add('tail', rbox(0.15, 0.06, 0.1, 0.012), [0.16, y0 + 0.067, b + 0.1])
          k.add('black', rbox(0.05, 0.014, 0.02, 0.005), [0.16, y0 + 0.103, b + 0.1])
          k.add('seat', new CylinderGeometry(0.036, 0.036, 0.32, 14), [-0.12, y0 + 0.073, b + 0.09], [0, 0, Math.PI / 2])
          for (const dx of [-0.22, -0.02]) k.add('black', new TorusGeometry(0.037, 0.004, 5, 16), [dx, y0 + 0.073, b + 0.09], [0, Math.PI / 2, 0])
        }
      } else if (!c) {
        const cab_ = cab
        // The sliding door's rail and shut lines, and a chrome strip round the window line.
        for (const sd of SIDES) {
          const at = (z: number, v: number): V3 => cab_.side(sd, z, v, v < 0.03 ? 0.019 : 0.0135)
          for (const z of [mid - 0.055, mid - 0.375]) beam(k, 'black', at(z, 0.02), at(z, 0.92), 0.0035, 0.004)
          tube(k, 'chrome', [front - 0.03, front - 0.2, mid, mid - 0.2, (mid + back) / 2 - 0.1, back + 0.02].map((z) => at(z, 0.02)), 0.004, 20, 5)
        }
        if (s.hightop) {
          // The high roof's vent, and a chrome ladder up the back door.
          k.add('black', rbox(0.2, 0.02, 0.14, 0.008), [0, top(roofR + 0.3) + 0.008, roofR + 0.3])
          k.add('chrome', new CylinderGeometry(0.045, 0.05, 0.022, 18), [0, top(roofR + 0.3) + 0.026, roofR + 0.3])
          for (const x of [0.07, 0.17]) beam(k, 'chrome', cab_.rear(-x / 0.36, 0.02, 0.03), cab_.rear(-x / 0.36, 0.98, 0.03), 0.008)
          for (let i = 0; i < 6; i++) { const v = 0.08 + i * 0.16; beam(k, 'chrome', cab_.rear(-0.07 / 0.36, v, 0.03), cab_.rear(-0.17 / 0.36, v, 0.03), 0.007) }
        }
      }
    } else if (tone === 'roof') {
      // The roof (and its rear pillars) in the second colour.
      // (Its ends stand just past the painted roof's own, and close over them.)
      const rows = Array.from({ length: 13 }, (_, j) => {
        const z = roofF - ((roofF - roofR) * j) / 12
        const p = glass.near(z).pts, w = p[2][0] - 0.01, y = p[4][1], zo = z + (j === 0 ? 0.002 : j === 12 ? -0.002 : 0)
        return [[w, y - 0.0105, zo], [w, y + 0.004, zo], [w - 0.016, y + 0.0105, zo], [0, y + 0.0115, zo], [-w + 0.016, y + 0.0105, zo], [-w, y + 0.004, zo], [-w, y - 0.0105, zo]] as V3[]
      })
      k.add('stripe', sheet(rows))
      for (const [row, d] of [[rows[0], 1], [rows[12], -1]] as const) k.add('stripe', face([row, row.map(([x, , z]) => [x, row[0][1], z] as V3)], [0, 0, d]))
      for (const sd of SIDES) {
        const post = back + (bed ? st.pillar : Math.max(st.pillar, (roofR - back) * 0.78))
        k.add('stripe', face(Array.from({ length: 25 }, (_, i) => Array.from({ length: 6 }, (_, j) => {
          const v = j / 5, za = Math.min(post + lean * v, roofF - 0.05)
          return lie(sd, za + (back + 0.004 - za) * (i / 24), v, 0.012)
        })), [sd, 0.3, 0]))
        // (Turned in over the painted pillar's edges, front and back.)
        for (const d of [1, -1]) k.add('stripe', face([0.012, 0.0105, -0.003].map((o) => Array.from({ length: 6 }, (_, j) => {
          const v = j / 5, [x, y, z] = lie(sd, d > 0 ? Math.min(post + lean * v, roofF - 0.05) : back + 0.004, v, o)
          return [x, y, z + (o < 0.012 ? d * 0.0012 : 0)] as V3
        })), [0, 0, d]))
        // (And over its top edge, which runs down the back glass.)
        const run = Math.min(post + lean, roofF - 0.05), up: V3 = [-sd * 0.6, 0.85, -0.5]
        k.add('stripe', face([0.012, 0.0105, -0.003].map((o) => Array.from({ length: 25 }, (_, i) => {
          const p = lie(sd, run + (back + 0.004 - run) * (i / 24), 1, o)
          return p.map((c, n) => c + (o < 0.012 ? up[n] * 0.0012 : 0)) as V3
        })), up))
      }
    }
    // A shark-fin aerial and a thin drip rail along the roof's edge.
    k.add('black', rbox(0.016, 0.022, 0.05, 0.006), [0, top(roofR + 0.04) + 0.006, roofR + 0.04], [0.2, 0, 0])
  } else {
    // An open car: a raked windscreen in a chrome (or black) frame, mirrors on the doors, the
    // seats out in the air, and a roll hoop behind them on the Roll Bar roof.
    const sz = clamp(cf, cr + 0.12, fz - 0.16)
    const b = baseAt(sz)
    const ww = wb(sz) - 0.02
    const wh = 0.11
    const tilt = -0.55
    k.add('glass', box(ww * 2, wh, 0.006), [0, b + wh / 2 * Math.cos(tilt) + 0.006, sz - (wh / 2) * Math.sin(-tilt)], [tilt, 0, 0])
    const top: V3 = [0, b + wh * Math.cos(tilt) + 0.006, sz - wh * Math.sin(-tilt)]
    for (const sd of SIDES) beam(k, st.chrome ? 'chrome' : 'black', [sd * ww, b, sz], [sd * ww, top[1], top[2]], 0.01, 0.012)
    beam(k, st.chrome ? 'chrome' : 'black', [-ww, top[1], top[2]], [ww, top[1], top[2]], 0.01, 0.012)
    for (const sd of SIDES) {
      const mz = sz - 0.04
      beam(k, 'black', [sd * (S.side(mz) - 0.01), b + 0.004, mz], [sd * (S.side(mz) + 0.02), b + 0.04, mz - 0.01], 0.008)
      k.add('paint', rbox(0.05, 0.03, 0.02, 0.008), [sd * (S.side(mz) + 0.035), b + 0.048, mz - 0.012])
      k.add('glass', box(0.042, 0.022, 0.003), [sd * (S.side(mz) + 0.035), b + 0.048, mz - 0.024])
    }
    // Cockpit tub: a dark floor and a padded rim round the opening. (tools/interiors cuts the real
    // tub through it, so it ends where that does, just behind the front seats.)
    const tubR = Math.max(cr + 0.02, (cf + cr) / 2 - 0.15)
    k.add('black', rbox(wb(sz) * 2 - 0.06, 0.012, sz - 0.02 - tubR, 0.006), [0, b - 0.002, (sz - 0.02 + tubR) / 2])
    if (off) {
      // A black roll cage: a hoop behind the seats, bars forward to the windscreen and back to the tail.
      const hz = (cf + cr) / 2 - 0.13, hb = baseAt(hz) - 0.01, x = wb(hz) - 0.03, up = 0.27
      const bars = (part: Part, more: number) => {
        tube(k, part, [[-x, hb, hz], [-x + 0.006, hb + up * 0.55, hz], [-x + 0.02, hb + up * 0.92, hz], [-x + 0.06, hb + up, hz], [x - 0.06, hb + up, hz], [x - 0.02, hb + up * 0.92, hz], [x - 0.006, hb + up * 0.55, hz], [x, hb, hz]], 0.013 + more, 50, 8)
        for (const sd of SIDES) {
          tube(k, part, [[sd * (x - 0.04), hb + up - 0.012, hz], [sd * (x - 0.04), hb + up - 0.03, hz + 0.12], [sd * (ww - 0.03), top[1], top[2]]], 0.011 + more, 20, 8)
          tube(k, part, [[sd * (x - 0.04), hb + up - 0.012, hz], [sd * (x - 0.03), hb + up * 0.62, hz - 0.13], [sd * (x - 0.02), hb, cr + 0.05]], 0.011 + more, 20, 8)
        }
      }
      bars('black', 0)
      // (With no roof or deck, the second colour goes on the cage.)
      if (tone === 'roof') bars('stripe', 0.0025)
      for (const sd of SIDES) beam(k, 'black', [sd * (x - 0.02), hb + 0.02, hz], [-sd * (x - 0.05), hb + up - 0.02, hz], 0.01)
      k.add('black', rbox(x * 1.1, 0.012, 0.012, 0.004), [0, hb + up * 0.5, hz])
    } else if (s.rollbar) {
      const hz = cr + 0.04
      const hb = baseAt(hz)
      const pts: V3[] = []
      for (let i = 0; i <= 10; i++) {
        const a = Math.PI * (i / 10)
        pts.push([Math.cos(a) * (wb(hz) - 0.05), hb + Math.sin(a) * 0.16, hz])
      }
      tube(k, 'chrome', pts, 0.012, 18, 6)
      for (const sd of SIDES) beam(k, 'chrome', [sd * (wb(hz) - 0.05) * 0.66, hb + 0.12, hz], [sd * (wb(hz) - 0.08), S.y(wb(hz) - 0.08, hz - 0.14) - 0.004, hz - 0.14], 0.012)
    }
  }
  // The cabin's floor and parcel shelf in dark trim, so no body paint shows through the glass, a
  // black cowl with two wipers at the windscreen's foot, and a seal under the back glass.
  if (!open) {
    const b1 = clamp(cr, tz + inset, cf - 0.25)
    // (Only as far out as the glass still stands over the body, whose fenders rise at the sides.)
    const xw = (z: number) => {
      const at = clamp(z, b1 + 0.006, cf - 0.006)
      let x = wb(at) - 0.02
      while (x > 0.12 && pane!.top(x, at, 1) < S.y(x, at) + 0.007) x -= 0.004
      return x
    }
    const across = (part: Parameters<Kit['add']>[0], za: number, zb: number, o: number, m: number) =>
      decal(part, (u, v) => { const z = za + (zb - za) * v; return [xw(z) * (1 - 2 * u), z] }, o, 18, m)
    // (Well clear of the body where the glass leaves room: laid close, its swells came up through it.)
    k.add('black', face(Array.from({ length: 29 }, (_, j) => {
      const z = cf - 0.004 + (b1 + 0.008 - cf) * (j / 28), at = clamp(z, b1 + 0.006, cf - 0.006)
      return Array.from({ length: 25 }, (_, i) => {
        const x = xw(z) * (1 - i / 12), y = S.y(x, z)
        return [x, y + clamp((pane!.top(x, at, 1) - y) * 0.55, 0.0035, 0.014), z] as V3
      })
    }), [0, 1, 0]))
    across('black', cf + 0.034, cf - 0.004, 0.0062, 3)
    let cut: number | undefined // (how far out its foot runs, where the fenders cut it off)
    // Where a long back glass runs down between the rear fenders, the line it meets them on wanders
    // with their swell: paint covers that, up to a clean edge along the glass with a rubber seal on it.
    if (!bed && !boxy) {
      const met: { z: number; x: number }[] = []
      for (let i = 0; i <= 48; i++) {
        const z = b1 - 0.004 + (roofR - b1) * (i / 48), at = Math.max(z, b1 + 0.004)
        const above = (x: number) => pane!.top(x, at, 1) - S.y(x, at)
        let a = 0.1, b = pane!.near(at).pts[2][0]
        if (above(b) > 0.001 || above(a) < 0) { if (met.length) break; continue }
        for (let n = 0; n < 20; n++) { const m = (a + b) / 2; if (above(m) > 0) a = m; else b = m }
        met.push({ z, x: a })
      }
      // (The seal goes on up beside the painted pillar to the roof.)
      const z0 = met.length > 2 ? met[met.length - 1].z - 0.004 : b1 + 0.004, z1 = Math.min(b1 + Math.max(st.pillar, (roofR - b1) * 0.78) + 0.07, roofF - 0.05)
      for (const sd of SIDES) k.add('black', face(Array.from({ length: 21 }, (_, i) => {
        const z = z0 + (z1 - z0) * (i / 20), [x, y] = pane!.near(z).pts[2]
        return [[sd * (x + 0.0122), y + 0.007, z], [sd * (x + 0.0095), y + 0.0112, z], [sd * (x + 0.001), y + 0.0112, z], [sd * (x - 0.005), pane!.top(x - 0.005, z, 1) + 0.0005, z]] as V3[]
      }), [sd * 0.3, 1, 0]))
      if (met.length > 2) {
        // The edge: straight runs inside every place they meet, narrowest at the back.
        const edge = met.map((p) => ({ z: p.z, x: p.x - 0.006 }))
        const least = Math.min(...edge.map((p) => p.x)), waist = edge.findIndex((p) => p.x === least)
        const hull: typeof edge = []
        for (const p of edge.map((q, i) => (i < waist ? { z: q.z, x: least } : q))) {
          while (hull.length > 1) {
            const [q, o] = [hull[hull.length - 2], hull[hull.length - 1]]
            if ((o.x - q.x) * (p.z - q.z) < (p.x - q.x) * (o.z - q.z)) break
            hull.pop()
          }
          hull.push(p)
        }
        const line = (z: number) => {
          const i = Math.max(1, hull.findIndex((q) => q.z >= z)), a = hull[i - 1], b = hull[i]
          return a.x + (b.x - a.x) * clamp((z - a.z) / (b.z - a.z), 0, 1)
        }
        cut = line(b1 - 0.004)
        for (const sd of SIDES) {
          const lie = (x: number, z: number, o: number): V3 => { const at = Math.max(z, b1 + 0.004); return [sd * x, Math.max(pane!.top(x, at, 1), S.y(x, at)) + o, z] }
          // (The dark shelf under the glass runs right out to the edge.)
          k.add('black', face(met.filter((p) => p.z > b1).map((p) => { const e = line(p.z) + 0.003, a = Math.min(e - 0.001, xw(p.z) - 0.004); return [0, 0.35, 0.7, 1].map((t) => { const x = a + (e - a) * t, y = S.y(x, p.z); return [sd * x, y + Math.min(0.0045, (pane!.top(x, p.z, 1) - y) * 0.6), p.z] as V3 }) }), [0, 1, 0]))
          k.add('paint', face(met.map((p) => { const e = line(p.z), out = p.x + 0.014; return [[0, 0.001], [0.03, 0.005], [0.35, 0.005], [0.7, 0.004], [1, -0.001]].map(([t, o]) => lie(e + (out - e) * t, p.z, o)) }), [0, 1, 0]))
          k.add('black', face(met.map((p) => { const e = line(p.z); return [[0.002, 0.004], [0, 0.0062], [-0.004, 0.0055], [-0.007, 0.0005]].map(([x, o]) => lie(e + x, p.z, o)) }), [0, 1, 0]))
        }
      }
    }
    if (!bed && !boxy && cut === undefined) across('black', b1 + 0.004, b1 - 0.012, 0.004, 2)
    else if (cut !== undefined) k.add('black', face([0.007, 0.004, -0.004, -0.012].map((dz, i) => Array.from({ length: 25 }, (_, j) => {
      const x = (cut! + 0.004) * (1 - j / 12), z = b1 + dz
      return [x, Math.max(S.y(x, z), dz > 0.002 ? pane!.top(x, z, 1) : 0) + (i % 3 ? 0.0055 : 0.001), z] as V3
    })), [0, 1, 0]))
    // Two wipers: an arm from the cowl, its blade lying along the foot of the glass.
    for (const x of [0.17, -0.03]) {
      const on = (dx: number, z: number, o: number): V3 => [x - dx, Math.max(S.y(x - dx, z), z < cf - 0.004 ? pane!.top(x - dx, z, 1) : 0) + o, z]
      k.add('black', new CylinderGeometry(0.008, 0.009, 0.01, 12), on(0, cf + 0.02, 0.01))
      beam(k, 'chrome', on(0, cf + 0.02, 0.0135), on(0.075, cf - 0.012, 0.012), 0.005, 0.004)
      for (let i = 0; i < 4; i++) beam(k, 'black', on(-0.012 + i * 0.043, cf - 0.007 - i * 0.004, 0.0075), on(-0.012 + (i + 1) * 0.043, cf - 0.011 - i * 0.004, 0.0075), 0.005, 0.007)
    }
  }
  // Shut lines for the hood and the boot lid.
  const seam = (x0: number, z0: number, x1: number, z1: number) => {
    const wide = Math.abs(x1 - x0) > Math.abs(z1 - z0)
    for (const sd of wide ? [1] : SIDES) decal('black', (u, v) => wide
      ? [Math.max(x0, x1) + (Math.min(x0, x1) - Math.max(x0, x1)) * u, z0 - 0.004 * v]
      : [sd * (x0 + (x1 - x0) * v) + 0.002 - 0.004 * u, z0 + (z1 - z0) * v], 0.005, wide ? 24 : 1, wide ? 1 : 24)
  }
  {
    const za = cf + 0.045, zb = fz - (st.lamps === 'blade' || st.lamps === 'pods' ? 0.115 : st.round + 0.012)
    const xa = wb(za) - 0.045, xb = halfW(zb) * 0.72
    seam(xb, zb, xa, za)
    // (What custom paint panels color: inside those lines, the doors' below, and the roof.)
    const d0 = wz - R - 0.018, d1 = clamp(cr + (open ? 0.06 : 0.02), -wz + R + 0.024, d0 - 0.1)
    const lb = Math.max(cr - 0.03, tz + 0.29) // (the open off-roader's seats run nearly to its tail)
    SOLIDS[id] = solids({ za: za - 0.001, xa, zb: zb - 0.004, xb, under: low + (hood - low) * 0.5, d0, d1, y0: low + 0.02, y1: crown(d1) - 0.035, lean: 0.008, roof: roofY - (boxy ? 0.03 : 0.012), lid: open ? { za: tz + 0.045, xa: halfW(tz + 0.045) * 0.74, zb: lb, xb: halfW(lb) * 0.74 } : undefined })
    seam(-xb, zb, xb, zb)
    const zc = (open ? cr : clamp(cr, tz + inset, cf - 0.25)) - 0.03, zd = tz + 0.045
    if (!bed && zc - zd > 0.06) {
      const xc = halfW(zc) * 0.74, xd = halfW(zd) * 0.74
      seam(xc, zc, xd, zd)
      if (open) seam(-xc, zc, xc, zc)
    }
  }
  // Racing stripes along the hood, the roof and the deck (drawn only when a player paints them on).
  if (tone === undefined) {
    const [sx, sw] = st.hoodVents ? [0.034, 0.048] : [0.07, 0.066]
    const lampIn = st.lamps === 'blade' || st.lamps === 'pods' ? 0.119 : st.round + 0.018
    // (Behind the super's engine louvres, which cover the front of its deck.)
    const zc = key === 'super' ? Math.max(tz + 0.16, cr - 0.26) - 0.008 : (open ? cr : clamp(cr, tz + inset, cf - 0.25)) - 0.036, zd = tz + 0.05
    for (const sd of SIDES) {
      const x0 = sd * sx - sw / 2, x1 = sd * sx + sw / 2
      patch('stripe', x0, x1, fz - lampIn, cf + 0.041, 0.006, 4, 14)
      if (!bed && zc - zd > 0.06) patch('stripe', x0, x1, zc, zd, 0.0065, 4, 6)
      if (pane) k.add('stripe', sheet(Array.from({ length: 9 }, (_, j) => {
        const z = roofF - 0.006 + ((roofR - roofF + 0.012) * j) / 8
        const y = (boxy ? top(z) : pane!.near(z).pts[4][1] + 0.0085) + 0.004
        return [[x1, y, z], [x0, y, z]] as V3[]
      })))
    }
  }
  // The second colour (the TWO-TONE step), drawn like the racing stripes: only when it's painted on.
  {
    const za = fz - (st.lamps === 'blade' || st.lamps === 'pods' ? 0.119 : st.round + 0.016), zb = cf + 0.049
    const x = (z: number) => halfW(za) * 0.72 + (wb(zb) - 0.045 - halfW(za) * 0.72) * ((za - z) / (za - zb))
    if (tone === 'hood') decal('stripe', (u, v) => { const z = za + (zb - za) * v; return [x(z) * (1 - 2 * u), z] }, 0.0025, 24, 20) // (its edges under the shut lines)
    if (tone === 'stripes') {
      // One broad band with a thin line each side, nose to tail.
      const zc = key === 'super' ? Math.max(tz + 0.16, cr - 0.26) - 0.008 : (open ? cr : clamp(cr, tz + inset, cf - 0.25)) - 0.036, zd = tz + 0.05
      for (const [a, b] of [[-0.075, 0.075], [0.095, 0.112], [-0.112, -0.095]]) {
        patch('stripe', a, b, za, zb, 0.0025, 10, 18)
        if (!bed && zc - zd > 0.06) patch('stripe', a, b, zc, zd, 0.0035, 10, 8)
        if (pane) k.add('stripe', face(Array.from({ length: 9 }, (_, j) => {
          const z = roofF - 0.006 + ((roofR - roofF + 0.012) * j) / 8
          const y = (boxy ? top(z) : pane!.near(z).pts[4][1] + 0.0085) + 0.004
          return [[a, y, z], [b, y, z]] as V3[]
        }), [0, 1, 0]))
      }
    }
    if (tone === 'roof' && open && zb > cr) {
      const zc = cr - 0.034, zd = tz + 0.05
      if (zc - zd > 0.06) decal('stripe', (u, v) => { const z = zc + (zd - zc) * v; return [halfW(z) * 0.73 * (1 - 2 * u), z] }, 0.0025, 24, 10)
    }
    if (tone === 'split') {
      // The lower half of the body all the way round, stepping over the wheel arches.
      const L = low + (deck - low) * (bed || st.boxy ? 0.64 : 0.6)
      const END = [0.0018, 0.0016] // how far it stands off the nose and the tail
      const foot = (z: number) => loft.near(z).pts[2][1]
      const head = (z: number) => Math.max(foot(z) + 0.004, Math.min(L, loft.near(z).pts[4][1] - 0.004))
      // (Lifted straight off the side, which turns in hard at the corners.)
      const lift = (z: number) => {
        const at = clamp(z, tz + 0.001, fz - 0.001), t = Math.atan2(halfW(at - 0.001) - halfW(at + 0.001), 0.002)
        return [0.0022 * Math.max(0.5, Math.cos(t)), 0.0022 * Math.sin(t)]
      }
      for (const sd of SIDES) {
        // (Columns on the body's own rings and rows along its own edges, so no body color shows at a
        // crease or at the car's corners.)
        const run = (z0: number, z1: number) => {
          const cols = ringsAt(loft, z0, z1).map((z) => {
            const p = loft.near(z).pts, f = foot(z), h = head(z), [ox, oz] = lift(z)
            const zo = z === fz ? fz + END[0] : z === tz ? tz - END[1] : z + oz
            const a = clamp(p[3][1], f, h), b = clamp(p[4][1], a, h)
            const side = [f, (f + a) / 2, a, (a + b) / 2, b, h].map((y) => [sd * (sideAt(z, y) + ox), y, zo] as V3)
            return { side, sill: [[sd * (p[1][0] + ox), p[1][1] - 0.0016, zo] as V3, side[0]] }
          })
          k.add('stripe', face(cols.map((c) => c.side), [sd, 0, 0]))
          // (Round the sill's bevel on its own: a hard edge, as the body's is, so the side shades clean.)
          k.add('stripe', face(cols.map((c) => c.sill), [sd, -0.5, 0]))
        }
        // (Over an arch, from its lip up, where the split stands above it.)
        const g = R + 0.005
        const over = (zz: number) => {
          const cols = [...ringsAt(loft, zz + g, zz - g), ...Array.from({ length: 25 }, (_, i) => zz + g * Math.cos((Math.PI * i) / 24))].sort((a, b) => b - a).filter((z, i, a) => i === 0 || a[i - 1] - z > 1e-6).map((z) => ({ z, y0: r + Math.sqrt(Math.max(0, g * g - (z - zz) ** 2)), y1: head(z) }))
          k.add('stripe', face(cols.map(({ z, y0, y1 }) => Array.from({ length: 5 }, (_, j) => {
            const a = Math.min(Math.max(y0, foot(z)), y1), y = a + (y1 - a) * (j / 4)
            const [ox, oz] = lift(z)
            return [sd * (sideAt(z, y) + ox), y, z + oz] as V3
          })), [sd, 0, 0]))
        }
        const E = R - 0.007 // (in under the black wells' edges)
        run(fz, wz + E)
        over(wz)
        run(wz - E, -wz + E)
        over(-wz)
        // The arches' lips, below the split, in its color too. (Each line along a lip stops where it
        // meets the split's own height, so the two colors change on one level line.)
        for (const zz of [wz, -wz]) for (const end of [1, -1]) {
          const at = (a: number, q: number): V3 => {
            const g = R + 0.0118 * Math.sin(q), z = zz + end * Math.cos(a) * g, y = r + Math.sin(a) * g
            const c = zz + end * Math.cos(a) * R
            return [sd * (sideAt(c, r + Math.sin(a) * R) + 0.004 + 0.0118 * Math.cos(q)), y, z]
          }
          const lines = Array.from({ length: 9 }, (_, j) => {
            const q = (Math.PI * 2 * j) / 8
            let a0 = 0, a1 = Math.PI / 2
            const under = (a: number) => { const [, y, z] = at(a, q); return y <= head(z) }
            if (!under(a1)) for (let i = 0; i < 24; i++) { const m = (a0 + a1) / 2; if (under(m)) a0 = m; else a1 = m }
            return Array.from({ length: 13 }, (_, i) => at((a1 * i) / 12, q))
          })
          const g = sheet(lines), n = g.getAttribute('normal')
          // (The first line, q = 0, is the lip's outermost: it has to face out.)
          k.add('stripe', n.getX(6) * sd >= 0 ? g : sheet(lines.map((l) => [...l].reverse())))
        }
        run(-wz - E, tz)
      }
      for (const [z, e, d] of [[fz, END[0], 1], [tz, -END[1], -1]] as const) k.add('stripe', face(Array.from({ length: 10 }, (_, j) => {
        const p = loft.near(z).pts[1]
        const y = j ? foot(z) + (head(z) - foot(z)) * ((j - 1) / 8) : p[1] - 0.0016, x = (j ? sideAt(z, y) : p[0]) + 0.0022
        return [-x, -x / 2, 0, x / 2, x].map((xx) => [xx, y, z + e] as V3)
      }), [0, 0, d]))
    }
  }
  // Seats, dash and wheel inside.
// (The dash stands back from a raked windscreen to where there's room under the glass for the
  // gauges on it, with a black shelf from there out to the cowl.)
  const rake = clamp(cf, cr + 0.25, fz - 0.14) - roofF
  const dashZ = open ? cf - 0.06 : cf - rake * Math.min(0.85, 0.1 / Math.max(0.05, roofY - deck)) - 0.03
  if (!open && cf - 0.05 - dashZ > 0.03) k.add('black', rbox(0.5, 0.02, cf - 0.05 - dashZ, 0.004), [0, deck + 0.014, (cf - 0.05 + dashZ) / 2])
  cabin(k, h, { seatY: deck - 0.05, seatZ: Math.min((cf + cr) / 2 - 0.05, dashZ - 0.2), dashZ, dashY: deck + 0.03, x: Math.min(0.13, s.wid * 0.19) })

  // ---- The pickup's bed ----
  if (bed) {
    const b0 = clamp(cr - 0.02, tz + 0.2, 0.1), b1 = tz + 0.02
    const by = deck, top = by + 0.07, foot = by - 0.05
    // Its sides carry the body's own sides straight up, rounding in with them at the tail.
    const out = (z: number) => halfW(z) + 0.003
    const zz = [...Array.from({ length: 9 }, (_, i) => b0 + ((tz + 0.1 - b0) * i) / 8), tz + 0.08, tz + 0.06, tz + 0.042, tz + 0.03, b1]
    const bw = out(tz + 0.1) - 0.03
    for (let i = 0; i < 5; i++) k.add('black', box(0.012, 0.006, b0 - b1 - 0.06), [-bw * 0.7 + i * bw * 0.35, by + 0.011, (b0 + b1) / 2])
    k.add('dark', box(bw * 2, 0.01, b0 - b1 - 0.03), [0, by + 0.004, (b0 + b1) / 2])
    for (const sd of SIDES) {
      // (Run on past the tailgate's ends, so no gap opens at the corners.)
      const line = (x: number, y: number) => [...zz.map((z) => [sd * (out(z) - x), y, z] as V3), [sd * (out(b1) - x), y, b1 - 0.02] as V3]
      k.add('paint', strip(line(0, foot), line(0, top), [sd, 0, 0]))
      k.add('paint', strip(line(0.026, foot), line(0.026, top), [-sd, 0, 0]))
      // A black cap along the top.
      const c0 = top - 0.001, c1 = top + 0.006
      k.add('black', strip(line(-0.0015, c0), line(-0.0015, c1), [sd, 0, 0]))
      k.add('black', strip(line(-0.0015, c1), line(0.0275, c1), [0, 1, 0]))
      k.add('black', strip(line(0.0275, c0), line(0.0275, c1), [-sd, 0, 0]))
      // The wheel tub inside the bed.
      k.add('dark', rbox(0.06, 0.05, R * 1.6, 0.02), [sd * (bw - 0.03), by + 0.03, -wz])
    }
    k.add('paint', rbox(out(b0) * 2 - 0.02, top - by, 0.026, 0.008), [0, (by + top) / 2, b0 + 0.006])
    // The tailgate, with its handle and a black cap.
    const gate = out(b1) * 2 - 0.002
    k.add('paint', rbox(gate, top - foot, 0.026, 0.006), [0, (foot + top) / 2, b1 - 0.008])
    k.add('black', rbox(gate, 0.007, 0.029, 0.002), [0, top + 0.003, b1 - 0.008])
    k.add('chrome', rbox(0.1, 0.014, 0.006, 0.004), [0, by + 0.035, b1 - 0.023])
  }

  // ---- The hood ----
  // (The scoop is in 'dark', which no body kit redraws, so a kit's own copy of the paint can't bring
  // it back under a hood mod.)
  if (!fit.hood) {
    const mid = (hoodEnd + fz - 0.1) / 2
    const fits = clamp((fz - cf - 0.1) / 0.36, 0.62, 1)
    if (bonnet === 'scoop') {
      // A raised scoop with a black mouth: low at the windscreen, standing up towards the nose.
      const n = 6, len = 0.2 * fits, w = 0.085
      const at = (t: number) => mid - len / 2 + len * t // 0 at the back
      const row = (t: number): V3[] => {
        const z = at(t), y = S.y(0, z), up = 0.008 + 0.034 * ease(t), ww = w * (0.8 + 0.2 * t)
        const foot = S.y(ww, z) - 0.006
        return [[ww, foot, z], [ww - 0.004, y + up * 0.6, z], [ww - 0.018, y + up, z], [0, y + up + 0.004, z], [-ww + 0.018, y + up, z], [-ww + 0.004, y + up * 0.6, z], [-ww, foot, z]]
      }
      const rows = Array.from({ length: n + 1 }, (_, i) => row(1 - i / n))
      k.add('dark', face(rows, [0, 1, 0]))
      const m = rows[0]
      k.add('black', face([m, m.map(([x, , z]) => [x, S.y(x, z) - 0.006, z - 0.003] as V3)], [0, 0, 1]))
      const e = rows[n]
      k.add('dark', face([e, e.map(([x, , z]) => [x, S.y(x, z) - 0.006, z - 0.003] as V3)], [0, 0, -1]))
      for (const x of [-0.03, 0.03]) k.add('dark', box(0.004, 0.036, 0.004), [x, S.y(0, at(1)) + 0.018, at(1) + 0.001])
    } else if (bonnet === 'vents') for (const sd of SIDES) {
      // (The wedge's and the super's own are smaller, between their lamps.)
      const big = !st.hoodVents, vz = (hoodEnd + fz) / 2 - 0.035, l = (big ? 0.075 : 0.05) * fits, w = big ? 0.048 : 0.035
      // (Slots alone, so the hood shows between them in whatever color it's painted.)
      for (let i = 0; i < 5; i++) patch('black', sd * 0.1 - w, sd * 0.1 + w, vz + l * (0.92 - i * 0.4), vz + l * (0.68 - i * 0.4), 0.0045)
    } else if (bonnet === 'engine') {
      engineOut(k, S.y(0, mid) - 0.004, mid, Math.max(0.74, fits))
    }
    if (key === 'muscle' && s.lamps !== 'hidden') { // (hidden lamps' lids lie there)
      // Two hood pins.
      for (const sd of SIDES) k.add('chrome', new CylinderGeometry(0.008, 0.008, 0.004, 12), [sd * 0.2, S.y(0.2, fz - 0.08) + 0.003, fz - 0.08])
    }
  }

  // The super's engine cover: black louvres on the deck behind the cabin, so it reads mid-engined
  // (and not as a second wedge).
  if (key === 'super' && !bed) {
    const z0 = cr - 0.04, z1 = Math.max(tz + 0.16, z0 - 0.22)
    if (z0 - z1 > 0.08) {
      patch('black', -0.12, 0.12, z0, z1, 0.004)
      const gap = (z0 - z1) / 6
      for (let i = 0; i < 6; i++) patch('paint', -0.106, 0.106, z0 - gap * (i + 0.22), z0 - gap * (i + 0.78), 0.008)
    }
  }

  // ---- The flanks ----
  for (const sd of SIDES) {
    // Shut lines for the doors.
    const d0 = wz - R - 0.018, d1 = clamp(cr + (open ? 0.06 : 0.02), -wz + R + 0.024, d0 - 0.1)
    const dy0 = low + 0.02, dy1 = crown(d1) - 0.035
    // (Along the body's own edges, so a crease never comes through one.)
    const four = st.four ? (cf + cr) / 2 - 0.03 : undefined
    for (const dz of four ? [d0, four, d1] : [d0, d1]) {
      const p = loft.near(dz).pts
      const ys = [dy0, ...[p[2][1], p[3][1], p[4][1]].filter((y) => y > dy0 + 0.003 && y < dy1 - 0.003), dy1]
      const at = (y: number, w: number): V3 => { const z = dz - 0.008 * ((y - dy0) / (dy1 - dy0)) + w; return [sd * (sideAt(z, y) + 0.0045), y, z] }
      k.add('black', face([0.0017, -0.0017].map((w) => ys.map((y) => at(y, w))), [sd, 0, 0]))
      for (const w of [0.0017, -0.0017]) k.add('black', face([ys.map((y) => at(y, w)), ys.map((y) => { const [x, yy, z] = at(y, w); return [x - sd * 0.005, yy, z] as V3 })], [0, 0, w]))
    }
    // Door handle and a side marker lamp on each end.
    // (Ahead of the side intake on the cars that have one.)
    const hz = st.intakes ? Math.max(d1 + 0.05, -wz + R + 0.17) : d1 + 0.05
    for (const z of four ? [hz, four + 0.05] : [hz]) k.add('chrome', rbox(0.008, 0.01, 0.045, 0.004), [sd * (S.side(z) + 0.004), crown(z) - 0.05, z])
    // (Lying along the body, which turns in there.)
    for (const [part, z, y] of [['amber', fz - 0.07, low + (noseY - low) * 0.55], ['tail', tz + 0.07, low + (tailY - low) * 0.6]] as const) {
      const turn = Math.atan2(sideAt(z + 0.014, y) - sideAt(z - 0.014, y), 0.028)
      k.add(part, rbox(0.006, 0.014, 0.03, 0.004), [sd * ((sideAt(z + 0.014, y) + sideAt(z - 0.014, y)) / 2 + 0.001), y, z], [0, sd * turn, 0])
    }
    // A fuel filler on the rear quarter.
    const fzz = -wz + R + 0.05
    if (fzz < d1 - 0.04) {
      k.add('dark', new CylinderGeometry(0.02, 0.02, 0.003, 16), [sd * (S.side(fzz) + 0.0015), crown(fzz) - (bed ? 0.09 : 0.05), fzz], [0, 0, Math.PI / 2])
      k.add('paint', new CylinderGeometry(0.017, 0.017, 0.004, 16), [sd * (S.side(fzz) + 0.002), crown(fzz) - (bed ? 0.09 : 0.05), fzz], [0, 0, Math.PI / 2])
    }
    // Side skirts (or chrome rocker trim) between the wheels.
    if (!fit.kit) {
      const s0 = wz - R - 0.01, s1 = -wz + R + 0.01
      if (st.skirts) for (let i = 0; i < 6; i++) {
        // (In short runs that follow the waist, so no light shows between it and the body.)
        const a = s0 + ((s1 - s0) * i) / 6, b = s0 + ((s1 - s0) * (i + 1)) / 6
        beam(k, 'black', [sd * (S.side(a) - 0.012), low + 0.01, a + 0.002], [sd * (S.side(b) - 0.012), low + 0.01, b - 0.002], 0.034, 0.024)
      }
      else if (st.chrome) for (let i = 0; i < 8; i++) {
        const a = s0 + ((s1 - s0) * i) / 8, b = s0 + ((s1 - s0) * (i + 1)) / 8
        beam(k, 'chrome', [sd * (sideAt(a, low + 0.022) + 0.002), low + 0.022, a + 0.001], [sd * (sideAt(b, low + 0.022) + 0.002), low + 0.022, b - 0.001], 0.006, 0.004)
      }
    }
    // Side intakes ahead of the rear wheels (wedge and super).
    if (st.intakes) {
      const iz = -wz + R + 0.07
      const iy = low + (deck - low) * 0.55
      // (Laid along the side, which swells out towards the wheel.)
      const lay = (part: 'black' | 'paint' | 'stripe', y0: number, y1: number, z0: number, z1: number, o: number) => {
        // (On the body's own rings and edges, so nothing under it comes through.)
        k.add(part, face(ringsAt(loft, z0, z1).map((z) => {
          const p = loft.near(z).pts, a = clamp(p[3][1], y0, y1), b = clamp(p[4][1], a, y1)
          return [y0, (y0 + a) / 2, a, (a + b) / 2, b, y1].map((y) => [sd * (sideAt(z, y) + o), y, z] as V3)
        }), [sd, 0, 0]))
      }
      lay('black', iy - 0.03, iy + 0.03, iz + 0.06, iz - 0.05, 0.005)
      for (let i = 0; i < 3; i++) {
        const y0 = iy - 0.018 + i * 0.015, y1 = y0 + 0.006
        lay('paint', y0, y1, iz + 0.05, iz - 0.04, 0.01)
        // (Its slats below a split are in the split's color.)
        if (tone === 'split' && y1 < low + (deck - low) * 0.6) lay('stripe', y0 - 0.0004, y1 + 0.0004, iz + 0.0504, iz - 0.0404, 0.0112)
      }
    }
  }


  // ---- The off-roader's kit: wide black flares, side steps, a spare on the back ----
  if (off) {
    if (!fit.kit) for (const zz of [wz, -wz]) for (const sd of SIDES) {
      const arc = (e: number, x: number) => Array.from({ length: 19 }, (_, i) => {
        const a = -0.12 + ((Math.PI + 0.24) * i) / 18
        const z = zz + Math.cos(a) * (R + e), y = r + Math.sin(a) * (R + e)
        return [sd * (S.side(clamp(z, tz + 0.03, fz - 0.03)) + x), Math.max(low, y), z] as V3
      })
      const [a, b, c] = [arc(0.0, 0.03), arc(0.022, 0.03), arc(0.034, 0.0)]
      k.add('black', face([a, b], [sd, 0, 0]))
      k.add('black', face([b, c], [sd, 0.6, 0]))
      k.add('black', face([arc(0.0, 0.03), arc(0.0, -0.02)], [0, -1, 0]))
      // (Its foot runs on in over the shoulder, so no light shows between them from above.)
      k.add('black', face([c, arc(0.034, -0.05).map(([x, y, z]) => [x, Math.min(y, S.y(Math.abs(x), z)) - 0.003, z] as V3)], [0, 1, 0]))
    }
    if (!fit.kit) for (const sd of SIDES) {
      const x = sd * (halfW(0) + 0.02)
      beam(k, 'black', [x, low - 0.004, wz - R - 0.045], [x, low - 0.004, -wz + R + 0.045], 0.05, 0.016)
      for (const z of [wz - R - 0.08, -wz + R + 0.08]) beam(k, 'black', [x - sd * 0.02, low - 0.004, z], [x - sd * 0.06, low + 0.016, z], 0.013)
    }
    const sy = deck + (open ? -0.02 : 0.035), sz = tz - 0.046
    k.add('black', new TorusGeometry(0.1, 0.036, 10, 28), [0, sy, sz], [0, 0, 0], [1, 1, 1.05])
    k.add('chrome', new CylinderGeometry(0.075, 0.075, 0.05, 22), [0, sy, sz], [Math.PI / 2, 0, 0])
    k.add('black', new CylinderGeometry(0.056, 0.056, 0.052, 22), [0, sy, sz], [Math.PI / 2, 0, 0])
    for (let i = 0; i < 6; i++) { const a = (i / 6) * Math.PI * 2; beam(k, 'chrome', [0, sy, sz - 0.024], [Math.cos(a) * 0.066, sy + Math.sin(a) * 0.066, sz - 0.024], 0.014, 0.008) }
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.06, 14), [0, sy, sz], [Math.PI / 2, 0, 0])
    beam(k, 'black', [0, deck - 0.07, tz - 0.002], [0, sy, tz - 0.012], 0.06, 0.02)
  }

  // ---- The nose ----
  const faceX = (y: number) => halfW(fz - 0.012) * (0.92 - 0.0 * y)
  const nose = faceX(0)
  const ly = low + (noseY - low) * 0.66 // lamp line
  const by = low + Math.min(0.03, (noseY - low) * 0.3) // bumper line
  const flags = s as Sh
  const lamps: string = flags.quad ? 'quad' : flags.lamps === 'round' ? 'round' : flags.lamps === 'strip' ? 'slim' : flags.lamps === 'hidden' ? 'hidden' : st.lamps
  const grille: string = flags.grille ?? (lamps === 'round' && st.lamps !== 'round' ? 'big' : lamps === st.lamps ? 'own' : 'none')
  const lz = fz + 0.003
  const lh = Math.max(0.03, (noseY - by) * 0.42)
  const lx = nose * 0.66
  // The bumpers: the body's own lower lip standing out from it, wrapped round the corners to the
  // wheel, with a shut line over it (classics wear a slimmer chrome one).
  const FO = st.chrome ? 0.02 : 0.013
  const bumpers = !fit.kit && !off
  const bumper = (e: 1 | -1, part: Part, y0: number, y1: number, o: number, reach: number) => {
    const end = e > 0 ? fz : tz, stop = e > 0 ? Math.max(wz + R + 0.014, fz - reach) : Math.min(-wz - R - 0.014, tz + reach)
    const c = 0.016 // (how far in its corner is cut round)
    const side = Array.from({ length: 9 }, (_, i) => stop + (end - e * c - stop) * (i / 8))
    const row = (y: number, oo: number): V3[] => {
      const half: V3[] = side.map((z) => [sideAt(z, Math.max(y, low + 0.021)) + oo, y, z])
      const x = half[8][0]
      half.push([x - c * 0.45, y, end + e * oo * 0.6 - e * c * 0.35], [x - c * 1.3, y, end + e * oo], [x * 0.5, y, end + e * oo], [0, y, end + e * oo])
      return [...half, ...half.slice(0, -1).reverse().map(([a, b, d]) => [-a, b, d] as V3)]
    }
    const h = y1 - y0
    const rows = ([[0, -0.006], [0, o * 0.7], [h * 0.12, o], [h * 0.8, o], [h * 0.95, o * 0.75], [h, -0.003]] as const).map(([dy, oo]) => row(y0 + dy, oo))
    // (In four faces, so each leans the way it should: under, front, over, and its two ends.)
    const n = rows[0].length
    const cut = (from: number, to: number, a: number, b: number, out: V3) => k.add(part, face(rows.slice(from, to).map((q) => q.slice(a, b)), out))
    for (const [a, b, out] of [[0, 10, 1], [9, n - 9, 0], [n - 10, n, -1]] as const) {
      cut(1, 5, a, b, out ? [out, 0, 0] : [0, 0, e])
      cut(4, 6, a, b, out ? [out, 1, 0] : [0, 1, e])
      cut(0, 2, a, b, [0, -1, 0])
    }
    for (const j of [0, n - 1]) k.add(part, face([rows.map((q) => q[j]), rows.map((q) => [q[j][0] - Math.sign(q[j][0]) * 0.03, q[j][1], q[j][2]] as V3)], [0, 0, -e]))
  }
  const bz = lz + (bumpers && !st.chrome ? FO : 0) // what sits low on the nose stands on the bumper
  const lipF = low + Math.min((noseY - low) * 0.44, 0.095), lipR = low + Math.min((tailY - low) * 0.42, 0.1)
  if (bumpers) for (const e of [1, -1] as const) {
    const y0 = low + 0.004, y1 = e > 0 ? lipF : lipR, reach = 0.24
    if (st.chrome) {
      const c0 = e > 0 ? by - 0.018 : low + 0.004
      bumper(e, 'chrome', c0, c0 + 0.036, FO, 0.17)
      // Its two overriders.
      for (const sd of SIDES) k.add('chrome', rbox(0.02, 0.056, 0.018, 0.007), [sd * (e > 0 ? nose : halfW(tz + 0.012) * 0.92) * 0.46, c0 + 0.02, (e > 0 ? fz : tz) + e * (FO + 0.004)])
    } else {
      bumper(e, 'paint', y0, y1, FO, reach)
      bumper(e, 'black', y1 - 0.004, y1 + 0.0026, 0.0045, reach)
      if (tone === 'split') bumper(e, 'stripe', y0 - 0.0008, y1 - 0.0006, FO + 0.0016, reach + 0.001)
    }
  }
  const lampFront = () => {
    if (lamps === 'round') {
      for (const sd of SIDES) roundLamp(k, sd * lx, ly, lz, Math.min(0.04, lh * 0.75), 1)
    } else if (lamps === 'quad') {
      for (const sd of SIDES) for (const dx of [0, 0.085]) roundLamp(k, sd * (lx - 0.04 + dx), ly, lz, Math.min(0.03, lh * 0.6), 1)
    } else if (lamps === 'slim') {
      for (const sd of SIDES) {
        k.add('black', rbox(nose * 0.5, 0.026, 0.008, 0.008), [sd * nose * 0.5, ly, lz - 0.001])
        k.add('lamp', rbox(nose * 0.46, 0.01, 0.006, 0.004), [sd * nose * 0.5, ly + 0.004, lz + 0.002])
      }
      k.add('lamp', rbox(nose * 0.5, 0.006, 0.006, 0.003), [0, ly + 0.004, lz + 0.002])
    } else if (lamps === 'hidden') {
      // Pop-up lamps folded flat: two lids on the hood in their dark shut lines, slim parking lamps below.
      for (const sd of SIDES) {
        const w = Math.min(0.06, nose * 0.24)
        // (Inside the hood's own shut lines on the tall noses; on the low ones they lie ahead of the hood.)
        const ahead = st.lamps === 'blade' || st.lamps === 'pods'
        const z = ahead ? fz - 0.07 : fz - st.round - 0.068
        const mx = ahead ? lx : Math.min(lx, halfW(fz - st.round - 0.012) * 0.72 - w - 0.02)
        // The lid, with its shut line drawn on top all the way round, so it shows from every side.
        patch('paint', sd * mx - w, sd * mx + w, z + 0.034, z - 0.044, 0.0055, 12, 10)
        const t = 0.0022
        for (const x of [-w, w]) patch('black', sd * mx + x - t, sd * mx + x + t, z + 0.034 + t, z - 0.044 - t, 0.0082, 1, 10)
        for (const zz of [0.034, -0.044]) patch('black', sd * mx - w, sd * mx + w, z + zz + t, z + zz - t, 0.0082, 12, 1)
        k.add('amber', rbox(0.07, 0.012, 0.006, 0.004), [sd * lx, by + 0.03, bz + 0.002])
      }
    } else if (lamps === 'oval') {
      for (const sd of SIDES) {
        k.add('chrome', new TorusGeometry(0.036, 0.006, 6, 20), [sd * lx, ly, lz], [0, 0, 0], [1.3, 1, 1])
        k.add('lamp', disc(0.034, 20), [sd * lx, ly, lz + 0.002], [0, 0, 0], [1.3, 1, 1])
        k.add('chrome', new TorusGeometry(0.016, 0.003, 4, 14), [sd * lx, ly, lz + 0.004])
      }
    } else if (lamps === 'swept') {
      for (const sd of SIDES) {
        // A dark lens cover sweeping up and out, two bulbs behind it and a light line under them.
        const at = (q: number[][]) => poly(q.map(([x, y]) => [sd * x * 1.14, y * 1.18] as [number, number]))
        k.add('chrome', at([[-0.09, -0.021], [0.08, -0.031], [0.101, 0.025], [-0.074, 0.029]]), [sd * lx, ly, lz - 0.001])
        k.add('black', at([[-0.085, -0.017], [0.075, -0.027], [0.095, 0.021], [-0.07, 0.025]]), [sd * lx, ly, lz])
        bulb(k, sd * (lx - 0.04), ly + 0.005, lz + 0.002, 0.0175)
        bulb(k, sd * (lx + 0.02), ly + 0.002, lz + 0.002, 0.0175)
        k.add('lamp', at([[0.045, -0.018], [0.07, -0.02], [0.086, 0.015], [0.074, 0.016], [0.062, -0.01], [0.045, -0.009]]), [sd * lx, ly, lz + 0.002])
      }
    } else if (lamps === 'faired') {
      // Teardrop lamps under clear covers, set into the fenders.
      for (const sd of SIDES) {
        k.add('black', new SphereGeometry(0.04, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * lx, ly, lz - 0.012], [Math.PI / 2, 0, 0], [1.2, 0.5, 0.8])
        roundLamp(k, sd * lx, ly, lz - 0.004, 0.028, 1)
        k.add('glass', new SphereGeometry(0.04, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), [sd * lx, ly, lz - 0.01], [Math.PI / 2, 0, 0], [1.25, 0.6, 0.85])
      }
    } else if (lamps === 'twin') {
      for (const sd of SIDES) for (const dx of [0, 0.075]) {
        k.add('chrome', rbox(0.066, 0.05, 0.008, 0.008), [sd * (lx - 0.03 + dx), ly, lz])
        k.add('lamp', rbox(0.056, 0.04, 0.006, 0.006), [sd * (lx - 0.03 + dx), ly, lz + 0.003])
      }
    } else if (lamps === 'square') {
      for (const sd of SIDES) {
        k.add('black', rbox(0.1, 0.056, 0.008, 0.008), [sd * lx, ly, lz])
        k.add('chrome', rbox(0.09, 0.047, 0.006, 0.006), [sd * lx, ly, lz + 0.002])
        k.add('lamp', rbox(0.082, 0.04, 0.006, 0.006), [sd * lx, ly, lz + 0.004])
        for (const dx of [-0.02, 0, 0.02]) k.add('chrome', box(0.0015, 0.036, 0.002), [sd * lx + dx, ly, lz + 0.0075])
        k.add('amber', rbox(0.012, 0.047, 0.006, 0.003), [sd * (lx + 0.052), ly, lz + 0.002])
      }
      // Two rally spot lamps on the bumper.
      if (!fit.kit) for (const sd of SIDES) roundLamp(k, sd * 0.1, by + 0.05, lz + 0.02, 0.026, 1)
    } else if (lamps === 'blade') {
      // Slash lamps laid into the top of the low nose, swept back towards the fenders (on a
      // nose this low, lamps on its face would sit down in the bumper).
      for (const sd of SIDES) {
        // t runs from the inner end to the outer, which is further back and thicker.
        const slash = (g: number) => (u: number, v: number): [number, number] => {
          const t = clamp(sd > 0 ? 1 - u : u, 0, 1) * (1 - 2 * g) + g
          const half = 0.008 + 0.01 * t - g * 0.045
          return [sd * nose * (0.36 + 0.5 * t), fz - 0.034 - 0.045 * t * t + half * (1 - 2 * v)]
        }
        decal('black', slash(0), 0.003, 8, 2)
        decal('lamp', slash(0.07), 0.006, 8, 2)
      }
    } else if (lamps === 'pods') {
      // The super's own: a black pod on each front fender holding two round projectors, with a
      // light strip along its front edge.
      for (const sd of SIDES) {
        const back = (t: number) => fz - 0.03 - 0.03 * t * t
        const at = (t: number) => sd * nose * (0.36 + 0.5 * t)
        const pod = (a: number, b: number, f: number, e: number) => (u: number, v: number): [number, number] => {
          const t = a + (b - a) * (sd > 0 ? 1 - u : u)
          return [at(t), back(t) - f - (e - f) * v * (0.75 + 0.25 * t)]
        }
        decal('black', pod(0, 1, 0, 0.05), 0.003, 10, 4)
        decal('lamp', pod(0.05, 0.95, 0.004, 0.011), 0.006, 10, 1)
        for (const t of [0.3, 0.7]) {
          dot('chrome', at(t), back(t) - 0.028, 0.0145, 0.006)
          dot('lamp', at(t), back(t) - 0.028, 0.011, 0.009)
        }
      }
    }
  }
  lampFront()
  // The grille.
  const gw = nose * 0.62, gh = Math.max(0.03, (ly - by) * 1.1)
  const gy = (lamps === 'slim' || lamps === 'hidden' || lamps === 'blade' || lamps === 'pods') ? by + 0.035 : ly - 0.004
  if (grille === 'own' && key === 'van') {
    // A wide, low grille from lamp to lamp, with three chrome bars across it.
    const w = (lx - 0.056) * 2, hh = Math.min(0.075, lh * 1.3)
    k.add('chrome', rbox(w + 0.014, hh + 0.014, 0.01, 0.012), [0, ly, lz - 0.001])
    k.add('black', rbox(w, hh, 0.01, 0.01), [0, ly, lz + 0.002])
    for (let i = 0; i < 3; i++) k.add('chrome', box(w - 0.012, 0.005, 0.006), [0, ly + (i - 1) * hh * 0.28, lz + 0.006])
  } else if (grille === 'big' || (grille === 'own' && st.chrome)) {
    k.add('chrome', rbox(gw + 0.02, gh + 0.016, 0.01, 0.012), [0, gy, lz - 0.001])
    k.add('black', rbox(gw, gh, 0.01, 0.01), [0, gy, lz + 0.002])
    for (let i = 0; i < 9; i++) k.add('chrome', box(0.005, gh - 0.006, 0.006), [-gw / 2 + 0.02 + (i * (gw - 0.04)) / 8, gy, lz + 0.006])
  } else if (grille === 'own' && off) {
    // Seven upright slots between the round lamps.
    for (let i = 0; i < 7; i++) k.add('black', rbox(0.02, gh * 1.15, 0.008, 0.008), [(i - 3) * 0.036, gy + 0.004, lz])
  } else if (grille === 'own' || grille === 'small') {
    k.add('chrome', rbox(gw * 0.7 + 0.01, gh * 0.6 + 0.01, 0.01, 0.012), [0, gy, lz - 0.001])
    k.add('black', rbox(gw * 0.7, gh * 0.6, 0.01, 0.01), [0, gy, lz + 0.001])
    for (let i = 1; i < 4; i++) k.add('dark', box(gw * 0.68, 0.0035, 0.006), [0, gy - gh * 0.3 + (gh * 0.6 * i) / 4, lz + 0.008])
    honey(k, 0, gy, lz + 0.007, gw * 0.66, gh * 0.5, 0.005, 1)
  } else {
    // No grille: a wide black intake low in the bumper.
    const iw = nose * (lamps === 'quad' ? 0.66 : 1.1)
    if (!bumpers || st.chrome) {
      k.add('black', rbox(iw, 0.03, 0.01, 0.012), [0, by + 0.02, lz])
      honey(k, 0, by + 0.02, lz + 0.006, iw * 0.96, 0.022, 0.005, 1)
    }
  }
  if (lamps === 'hidden') {
    k.add('black', rbox(nose * 1.3, 0.022, 0.008, 0.008), [0, ly, lz])
    for (let i = 0; i < 14; i++) k.add('chrome', box(0.004, 0.016, 0.004), [-nose * 0.6 + (i * nose * 1.2) / 13, ly, lz + 0.005])
  }
  // Badge, bumper and splitter.
  {
    const y = Math.min(noseY - 0.015, gy + gh / 2 + 0.019)
    k.add('chrome', new CylinderGeometry(0.0135, 0.0145, 0.006, 24), [0, y, lz + 0.001], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.0105, 24), [0, y, lz + 0.0045])
    k.add('chrome', poly([[-0.0075, 0.004], [-0.0035, 0.004], [0, -0.0025], [0.0035, 0.004], [0.0075, 0.004], [0.0015, -0.0075], [-0.0015, -0.0075]]), [0, y, lz + 0.0052])
  }
  if (!fit.kit) {
    if (off) {
      // A steel bumper with a winch, two tow hooks and a bull bar.
      k.add('black', rbox(nose * 2 + 0.03, 0.05, 0.06, 0.012), [0, by, fz + 0.022])
      k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.13, 14), [0, by + 0.036, fz + 0.03], [0, 0, Math.PI / 2])
      for (const sd of SIDES) {
        k.add('tail', new TorusGeometry(0.013, 0.005, 6, 14), [sd * nose * 0.6, by, fz + 0.06])
        k.add('black', rbox(0.02, 0.034, 0.03, 0.004), [sd * 0.076, by + 0.036, fz + 0.03])
      }
      tube(k, 'black', [[-0.15, by + 0.01, fz + 0.045], [-0.15, by + 0.1, fz + 0.045], [-0.12, by + 0.13, fz + 0.045], [0, by + 0.132, fz + 0.045], [0.12, by + 0.13, fz + 0.045], [0.15, by + 0.1, fz + 0.045], [0.15, by + 0.01, fz + 0.045]], 0.01, 30, 6)
    } else if (st.chrome) {
      // (Its chrome bumper is drawn above.)
    } else {
      k.add('black', rbox(nose * 1.8, 0.008, 0.04, 0.004), [0, low + 0.002, fz - 0.018])
    }
    // A wide mouth low in the bumper, meshed, its corners cut back, with a fog lamp set in a black
    // pocket at each end (the mid-engined cars have a deep intake there instead).
    if (!st.chrome && !off) {
      const h = lipF - low - 0.026, y = low + 0.012 + h / 2, w = nose * 0.62, z = bz
      const mouth = (part: Part, g: number, o: number) => k.add(part, poly([[-w + g, -h / 2 + g], [w - g, -h / 2 + g], [w - 0.022 - g, h / 2 - g], [-w + 0.022 + g, h / 2 - g]]), [0, y, z + o])
      mouth('black', -0.005, -0.0015); mouth('dark', -0.0012, 0.0002); mouth('black', 0.0014, 0.0012)
      honey(k, 0, y, z + 0.003, (w - 0.022) * 1.9, h - 0.008, 0.008, 1)
      for (const sd of SIDES) {
        const x = sd * nose * 0.845, pw = nose * 0.15
        k.add('black', poly((sd > 0 ? [[-pw * 0.7, -h / 2], [pw, -h / 2 + 0.006], [pw, h / 2 - 0.004], [-pw, h / 2]] : [[-pw, -h / 2 + 0.006], [pw * 0.7, -h / 2], [pw, h / 2], [-pw, h / 2 - 0.004]]) as [number, number][]), [x, y, z - 0.001])
        if (st.intakes) for (let i = 0; i < 3; i++) k.add('dark', rbox(pw * 1.7, 0.0045, 0.008, 0.002), [x, y + (i - 1) * h * 0.3, z + 0.002])
        else bulb(k, x, y, z + 0.0015, Math.min(0.0165, h * 0.36))
      }
    }
  }
  // The front plate.
  const pz = off ? (fit.kit ? 0.013 : 0.053) : st.chrome ? (fit.kit ? 0.016 : FO + 0.003) : fit.kit ? 0.013 : FO + 0.008, py1 = by + (st.chrome || off ? 0 : 0.012)
  // (Up over a body kit's splitter.)
  const py0 = fit.kit ? Math.max(py1, Math.min(low + 0.066, noseY - 0.02)) : py1
  k.add('black', box(0.12, 0.04, 0.004), [0, py0, fz + pz])
  k.add('chrome', box(0.11, 0.032, 0.004), [0, py0, fz + pz + 0.002])

  // ---- The tail ----
  const tzF = tz - 0.003
  const tw = halfW(tz + 0.012) * 0.92
  const ty = low + (tailY - low) * 0.66
  const bar = !!flags.lightbar
  // A black panel across the tail that the lamps sit in, meshed between them.
  if (st.panel) {
    const ph = Math.min(0.085, (tailY - low) * 0.42)
    k.add('black', rbox(tw * 2 - 0.02, ph, 0.006, 0.012), [0, ty, tzF + 0.0025])
    honey(k, 0, ty, tzF - 0.0005, tw * 0.9, ph - 0.02, 0.008, -1)
  }
  if (bar) {
    k.add('black', rbox(tw * 2 - 0.02, 0.038, 0.008, 0.01), [0, ty, tzF + 0.001])
    k.add('tail', rbox(tw * 2 - 0.04, 0.016, 0.006, 0.006), [0, ty + 0.004, tzF - 0.002])
    k.add('lamp', rbox(0.1, 0.008, 0.004, 0.003), [0, ty - 0.01, tzF - 0.003])
  } else {
    const tx = tw - 0.07
    for (const sd of SIDES) {
      if (st.tails === 'round') {
        for (const dx of [0, 0.07]) {
          k.add('chrome', new TorusGeometry(0.026, 0.005, 6, 18), [sd * (tx - dx), ty, tzF])
          k.add('tail', disc(0.024, 18), [sd * (tx - dx), ty, tzF - 0.002], [0, Math.PI, 0])
        }
      } else if (st.tails === 'strip') {
        k.add('black', rbox(0.15, 0.03, 0.008, 0.008), [sd * (tw - 0.09), ty, tzF + 0.001])
        k.add('tail', rbox(0.14, 0.012, 0.006, 0.004), [sd * (tw - 0.09), ty + 0.003, tzF - 0.002])
        k.add('lamp', rbox(0.04, 0.008, 0.004, 0.003), [sd * (tw - 0.05), ty - 0.008, tzF - 0.003])
      } else if (st.tails === 'wide') {
        k.add('black', rbox(0.2, 0.042, 0.008, 0.008), [sd * (tw - 0.11), ty, tzF + 0.001])
        for (let i = 0; i < 3; i++) k.add('tail', rbox(0.055, 0.03, 0.006, 0.005), [sd * (tw - 0.05 - i * 0.062), ty, tzF - 0.002])
      } else if (st.tails === 'tall') {
        const th = Math.max(0.06, (tailY - low) * 0.45)
        k.add('black', rbox(0.05, th + 0.01, 0.008, 0.008), [sd * (tw - 0.03), ty, tzF + 0.001])
        k.add('tail', rbox(0.04, th * 0.62, 0.006, 0.006), [sd * (tw - 0.03), ty + th * 0.16, tzF - 0.002])
        k.add('amber', rbox(0.04, th * 0.2, 0.006, 0.004), [sd * (tw - 0.03), ty - th * 0.3, tzF - 0.002])
      } else if (st.tails !== 'none') {
        k.add('black', rbox(0.1, 0.05, 0.008, 0.008), [sd * (tw - 0.06), ty, tzF + 0.001])
        k.add('tail', rbox(0.088, 0.024, 0.006, 0.006), [sd * (tw - 0.06), ty + 0.008, tzF - 0.002])
        k.add('lamp', rbox(0.04, 0.012, 0.004, 0.004), [sd * (tw - 0.08), ty - 0.012, tzF - 0.002])
        k.add('amber', rbox(0.03, 0.012, 0.004, 0.004), [sd * (tw - 0.03), ty - 0.012, tzF - 0.002])
      }
    }
  }
  // The boot lid's shut line down the tail, to the lamps, and a slim brake lamp at the roof's back edge.
  if (!bed && !boxy) for (const sd of SIDES) k.add('black', box(0.0034, tailY - ty - 0.004, 0.002), [sd * halfW(tz + 0.045) * 0.74, (tailY - 0.012 + ty) / 2, tzF + 0.0025])
  if (pane && !boxy) { const z = roofR - 0.012, y = pane.top(0, z, 1) + 0.004; k.add('black', rbox(0.13, 0.009, 0.016, 0.003), [0, y, z], [0.35, 0, 0]); k.add('tail', rbox(0.118, 0.0055, 0.004, 0.0015), [0, y - 0.001, z - 0.0085], [0.35, 0, 0]) }
  // Plate, bumper, diffuser.
  const tb = bumpers ? FO : 0
  const py = low + (ty - low) * 0.45
  const pb = st.chrome ? py + 0.012 : py // (over a classic's slim bumper)
  k.add('black', box(0.12, 0.05, 0.004), [0, pb, tzF - 0.001 - (st.chrome ? 0 : tb)])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, pb, tzF - 0.003 - (st.chrome ? 0 : tb)])
  for (const x of [-0.034, 0.034]) k.add('lamp', rbox(0.014, 0.005, 0.006, 0.002), [x, pb + 0.0285, tzF - 0.004 - (st.chrome ? 0 : tb)])
  if (!fit.kit) {
    if (off) k.add('black', rbox(tw * 2 + 0.05, 0.045, 0.06, 0.012), [0, low + 0.016, tz - 0.018])
    else if (!st.chrome) {
      // A black valance under the bumper, a reflector at each of its corners.
      const h = (lipR - low) * 0.34
      k.add('black', poly([[-tw * 0.8, 0], [tw * 0.8, 0], [tw * 0.72, h], [-tw * 0.72, h]]), [0, low + 0.004, tzF - tb - 0.0015], [0, Math.PI, 0])
      for (const dx of [-0.2, -0.12, 0.12, 0.2]) k.add('dark', box(0.0045, h * 0.8, 0.008), [dx, low + 0.004 + h / 2, tzF - tb - 0.004])
      for (const sd of SIDES) k.add('tail', rbox(0.062, 0.0095, 0.005, 0.002), [sd * tw * 0.8, low + (lipR - low) * 0.66, tzF - tb - 0.001])
      k.add('black', rbox(tw * 2 - 0.03, 0.02, 0.03, 0.008), [0, low + 0.008, tz + 0.004])
      if (st.intakes) for (const dx of [-0.12, -0.04, 0.04, 0.12]) k.add('black', box(0.005, 0.026, 0.06), [dx, low + 0.01, tz + 0.02], [-0.3, 0, 0])
    }
  }
  if (!fit.exhaust) {
    const px = key === 'super' || key === 'wedge' ? [0.04] : [tw - 0.12]
    for (const x of px) for (const sd of SIDES) {
      k.add('chrome', new CylinderGeometry(0.016, 0.016, 0.05, 14), [sd * x, low + 0.012, tz - 0.012], [Math.PI / 2, 0, 0])
      k.add('black', disc(0.012, 14), [sd * x, low + 0.012, tz - 0.038], [0, Math.PI, 0])
    }
  }

  // ---- The BACK step ----
  if (!fit.spoiler) {
    if (flags.ducktail) {
      if (bed) {
        k.add('paint', rbox(tw * 2 - 0.02, 0.022, 0.05, 0.008), [0, deck + 0.084, tz + 0.012], [0.25, 0, 0])
        k.add('black', rbox(tw * 2 - 0.03, 0.006, 0.006, 0.002), [0, deck + 0.088, tz - 0.013])
      } else if (boxy) {
        // A visor off the back of the roof.
        const y = top(roofR + 0.02)
        k.add('paint', rbox(wr * 2 - 0.01, 0.016, 0.1, 0.007), [0, y - 0.012, roofR - 0.03], [-0.16, 0, 0])
        k.add('black', rbox(wr * 2 - 0.02, 0.006, 0.008, 0.002), [0, y - 0.021, roofR - 0.08])
      } else {
        // A lip kicked up out of the tail from fender to fender: a ramp off the deck, a crisp
        // edge and a face down to the tail, melting into the body at each end.
        const reach = tw - 0.03, za = tz + 0.11, zb = tz + 0.022, zc = tz + 0.012, n = 16
        const rows: V3[][] = [[], [], [], []], face: V3[][] = [[], []]
        for (let i = 0; i <= n; i++) {
          const x = reach - (2 * reach * i) / n
          const up = 0.034 * Math.min(1, (1 - Math.abs(x) / reach) * 5)
          const edge = S.y(x, zb) + up
          for (const [j, t] of [0, 0.4, 0.75, 1].entries()) rows[j].push([x, S.y(x, za + (zb - za) * t) + up * t * t + 0.001, za + (zb - za) * t])
          face[0].push([x, edge + 0.001, zb])
          face[1].push([x, S.y(x, zc) - 0.004, zc])
        }
        k.add('paint', sheet(rows))
        k.add('black', sheet(face))
      }
    }
    if (flags.wing) {
      const onRoof = (key === 'hatch' || st.boxy) && !open
      const wzz = onRoof ? roofR - 0.01 : tz + 0.07
      const base = onRoof ? top(wzz) - 0.006 : bed ? deck + 0.07 : crown(wzz)
      const wy = base + (onRoof ? 0.05 : 0.13)
      const span = Math.min(s.wid / 2 - 0.01, tw + 0.02)
      for (const sd of SIDES) {
        const x = sd * span * 0.55
        const foot = onRoof || bed ? base - 0.004 : S.y(x, wzz) - 0.006
        k.add('black', rbox(0.012, wy + 0.004 - foot, 0.04, 0.004), [x, (wy + 0.004 + foot) / 2, wzz])
      }
      k.add('paint', rbox(span * 2, 0.014, 0.1, 0.006), [0, wy + 0.008, wzz - 0.01], [0.1, 0, 0])
      k.add('black', rbox(span * 2, 0.004, 0.02, 0.002), [0, wy + 0.012, wzz - 0.062], [0.1, 0, 0])
      for (const sd of SIDES) k.add('black', rbox(0.006, 0.05, 0.13, 0.006), [sd * span, wy + 0.004, wzz - 0.012])
    }
  }

  // ---- The finish: creases, rails and trim ----
  // Two soft ribs down the hood, wide at the windscreen and closing in towards the nose.
  if (!off && fz - cf > 0.2) {
    const za = fz - st.round - 0.045, zb = cf + 0.075, x0 = halfW(za) * 0.5, x1 = Math.min(wb(zb) - 0.07, x0 + 0.05)
    if (za - zb > 0.08) for (const part of (tone === 'hood' ? ['stripe'] : ['paint']) as Part[]) for (const sd of SIDES) k.add(part, face(Array.from({ length: 13 }, (_, i) => {
      const t = i / 12, z = za + (zb - za) * t, x = x0 + (x1 - x0) * t, up = 0.0058 * Math.min(1, t * 5, (1 - t) * 5)
      return [[-0.013, -0.001], [-0.004, up * 0.55], [0.0015, up], [0.005, up * 0.4], [0.009, -0.001]].map(([dx, o]) => [sd * (x + dx), S.y(x + dx, z) + o + (tone === 'hood' ? 0.0026 : 0), z] as V3)
    }), [0, 1, 0]))
  }
  for (const sd of SIDES) {
    // A crease pressed along the side from wheel to wheel, broken at the doors' shut lines.
    const d0 = wz - R - 0.018, d1 = clamp(cr + (open ? 0.06 : 0.02), -wz + R + 0.024, d0 - 0.1), four = (cf + cr) / 2 - 0.03
    const stops = [d0 - 0.004, ...(st.four ? [four + 0.003, four - 0.011] : []), d1 + 0.003]
    if (!st.intakes) stops.push(d1 - 0.011, -wz + R + 0.012)
    const y = low + (crown(0) - low) * (st.chrome ? 0.3 : 0.36)
    if (!off) for (let i = 0; i + 1 < stops.length; i += 2) if (stops[i] - stops[i + 1] > 0.03) k.add(st.chrome ? 'chrome' : 'paint', face(Array.from({ length: 9 }, (_, j) => {
      const z = stops[i] + (stops[i + 1] - stops[i]) * (j / 8)
      return (st.chrome ? [[-0.0045, 0], [-0.003, 0.0045], [0.003, 0.0045], [0.0045, 0]] : [[-0.02, -0.001], [-0.004, 0.0065], [0.0005, 0.0065], [0.004, -0.001]]).map(([dy, o]) => [sd * (sideAt(z, y + dy) + o), y + dy, z] as V3)
    }), [sd, 0, 0]))
    // The drip rail over the side windows, up the windscreen's post and back along the roof.
    if (pane && !boxy) {
      const a = roofF + 0.012, b = roofR - (roofR - Math.max(cr, tz + inset)) * 0.3
      k.add(st.chrome ? 'chrome' : 'black', face(Array.from({ length: 19 }, (_, i) => {
        const p = pane!.near(a + (b - a) * (i / 18)), [x, y] = p.pts[2]
        return [[0.006, -0.0135], [0.0125, -0.0125], [0.0125, -0.0085], [0.008, -0.0075]].map(([dx, dy]) => [sd * (x + dx), y + dy, p.z ?? a + (b - a) * (i / 18)] as V3)
      }), [sd, 0, 0]))
      // (The roof's own edge, down to it.)
      k.add('paint', face(Array.from({ length: 19 }, (_, i) => {
        const z = a - 0.02 + (b - a + 0.02) * (i / 18), [x, y] = pane!.near(z).pts[2]
        return [[0.0095, -0.009], [0.0105, 0.001], [0.0065, 0.0085], [-0.012, 0.0115]].map(([dx, dy]) => [sd * (x + dx), y + dy, z] as V3)
      }), [sd, 0.7, 0]))
    }
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
  return { pane, cab, wb, s, st, loft, S, patch, decal, dot, sideAt, crown, halfW, top, low, deck, hood, noseY, tailY, fz, tz, wz, R, r, cf, cr, roofF, roofR, nose, by, ly, lz, tw, ty, tzF }
}
