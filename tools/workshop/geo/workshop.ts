// Sparkplug Customs' eight bodies drawn as lofted cars (Roblox only, tools/workshop/apply.mjs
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
import { carFrame, type Kit } from './CarModel'
import { MODEL_SHAPE } from './carLooks'
import { Loft } from './loft'
import { Surface, box, disc, glassRing, greenhouse, honey, poly, vent, type ExoticFit, type ExoticHelpers } from './exoticCars'
import { SIDES, beam, cabin, rbox, roundLamp, tube, wellX, type V3 } from './rollCars/kit'

type Sh = Record<string, any>

// CarModel's SHAPES for the eight bodies (its own numbers; MODEL_SHAPE goes over them).
const BASE: Record<string, Sh> = {
  hatch: { len: 1.06, wid: 0.68, body: 0.25, lift: 0.09, cabinLen: 0.66, cabinH: 0.25, cabinZ: -0.13, taper: 0.84, hood: 0.02, wheel: 0.15, drop: 0.05, nose: 0.05 },
  truck: { len: 1.38, wid: 0.74, body: 0.32, lift: 0.18, cabinLen: 0.5, cabinH: 0.31, cabinZ: 0.2, taper: 0.88, hood: 0, wheel: 0.2, drop: 0.03, nose: 0.06, bed: true },
  coupe: { len: 1.26, wid: 0.72, body: 0.21, lift: 0.08, cabinLen: 0.5, cabinH: 0.2, cabinZ: -0.16, taper: 0.62, hood: 0.03, wheel: 0.16, drop: 0.03, nose: 0.06 },
  roadster: { len: 1.08, wid: 0.66, body: 0.2, lift: 0.08, cabinLen: 0.42, cabinH: 0.16, cabinZ: -0.12, taper: 0.7, hood: 0.02, wheel: 0.14, drop: 0.02, nose: 0.06, open: true },
  muscle: { len: 1.32, wid: 0.7, body: 0.25, lift: 0.1, cabinLen: 0.52, cabinH: 0.21, cabinZ: -0.16, taper: 0.76, hood: 0.05, wheel: 0.16, drop: 0.02, nose: 0.05, scoop: true },
  rally: { len: 1.2, wid: 0.68, body: 0.24, lift: 0.11, cabinLen: 0.6, cabinH: 0.24, cabinZ: -0.06, taper: 0.74, hood: 0.02, wheel: 0.16, drop: 0.05, nose: 0.05, scoop: true },
  wedge: { len: 1.3, wid: 0.78, body: 0.14, lift: 0.07, cabinLen: 0.56, cabinH: 0.15, cabinZ: 0.02, taper: 0.42, hood: 0, wheel: 0.15, drop: 0.02, nose: 0.08 },
  super: { len: 1.28, wid: 0.76, body: 0.16, lift: 0.07, cabinLen: 0.5, cabinH: 0.16, cabinZ: -0.04, taper: 0.56, hood: 0.02, wheel: 0.15, drop: 0.03, nose: 0.07, scoop: true },
}

// Each body's character: how high its nose and tail stand (share of the body's height), how
// round its corners are seen from above, how far its haunches swell over the wheels and its waist
// pinches, its own lamps (the FRONT step's "stock"), its tail lamps, chrome or black bumpers.
type Style = {
  nose: number; tail: number; endW: number; plan: number; haunch: number; pinch: number
  lamps: 'oval' | 'round' | 'swept' | 'faired' | 'twin' | 'square' | 'blade' | 'pods'
  tails: 'block' | 'round' | 'strip' | 'wide' | 'tall'
  chrome: boolean; hoodVents?: boolean; intakes?: boolean; skirts?: boolean
}
const STYLE: Record<string, Style> = {
  hatch: { nose: 0.62, tail: 0.9, endW: 0.82, plan: 0.12, haunch: 0.012, pinch: 0.004, lamps: 'oval', tails: 'tall', chrome: false },
  truck: { nose: 0.86, tail: 0.94, endW: 0.9, plan: 0.08, haunch: 0.016, pinch: 0, lamps: 'round', tails: 'tall', chrome: true },
  coupe: { nose: 0.5, tail: 0.82, endW: 0.76, plan: 0.14, haunch: 0.018, pinch: 0.01, lamps: 'swept', tails: 'strip', chrome: false, skirts: true },
  roadster: { nose: 0.46, tail: 0.8, endW: 0.7, plan: 0.16, haunch: 0.026, pinch: 0.014, lamps: 'faired', tails: 'round', chrome: true },
  muscle: { nose: 0.7, tail: 0.86, endW: 0.88, plan: 0.08, haunch: 0.02, pinch: 0.008, lamps: 'twin', tails: 'wide', chrome: true },
  rally: { nose: 0.62, tail: 0.86, endW: 0.8, plan: 0.11, haunch: 0.03, pinch: 0.006, lamps: 'square', tails: 'block', chrome: false, skirts: true },
  wedge: { nose: 0.42, tail: 0.92, endW: 0.7, plan: 0.13, haunch: 0.02, pinch: 0.012, lamps: 'blade', tails: 'strip', chrome: false, hoodVents: true, intakes: true, skirts: true },
  super: { nose: 0.5, tail: 0.9, endW: 0.72, plan: 0.15, haunch: 0.034, pinch: 0.02, lamps: 'pods', tails: 'wide', chrome: false, hoodVents: true, intakes: true, skirts: true },
}

// A half section of the body at z: tucked in under the sill, fullest a little below the
// shoulder, the shoulder rolling over into a crowned top (9 points; the side is point 4, the top
// starts at point 6). Hard only along the sill, so the sides and top read smooth.
function sideRing(z: number, w: number, yb: number, ysh: number, yd: number, yc: number, flat: boolean) {
  const mid = yb + (ysh - yb) * 0.5
  return {
    z,
    pts: [
      [0, yb], [w - 0.05, yb, true], [w - 0.014, yb + 0.02, true], [w - 0.002, mid], [w - 0.004, ysh],
      [w - 0.018, ysh + (yd - ysh) * 0.55], [w - 0.05, yd], [w * (flat ? 0.66 : 0.48), yc + 0.002], [0, yc],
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

const ease = (t: number) => t * t * (3 - 2 * t)
const clamp = (x: number, a: number, b: number) => Math.min(b, Math.max(a, x))

// The draw for one base car (id "cw_<key>_<roof>", drawn on its parametric body `body`).
export function workshopGeo(id: string, key: string) {
  return (k: Kit, fit: ExoticFit, h: ExoticHelpers) => draw(k, fit, h, id, key)
}

function draw(k: Kit, fit: ExoticFit, h: ExoticHelpers, id: string, key: string) {
  const own = MODEL_SHAPE[id] as { body: string; shape: Sh }
  const s: Sh = { ...BASE[own.body], ...own.shape }
  const st = STYLE[own.body]
  const F = carFrame(own.body as never, id)
  const L = s.len, fz = L / 2, tz = -L / 2, r = s.wheel, wz = L * 0.33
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
  const R = r * 1.1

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
  const crown = (z: number) => {
    if (z >= fz - 0.16) {
      const t = clamp((fz - z) / 0.16, 0, 1)
      return noseY + (hood - noseY) * Math.sqrt(1 - (1 - t) ** 2)
    }
    if (z >= hoodEnd) return hood + (Math.max(hood, deck - 0.005) - hood) * ease(clamp((fz - 0.16 - z) / Math.max(0.05, fz - 0.16 - hoodEnd), 0, 1)) * 0.25
    if (z > cf) return hood + (deck - hood) * ease(clamp((hoodEnd - z) / Math.max(0.02, hoodEnd - cf), 0, 1))
    if (z >= tz + 0.14) return deck
    const t = clamp((tz + 0.14 - z) / 0.14, 0, 1)
    return deck + (tailY - deck) * t * t
  }
  const zs: number[] = [fz, fz - 0.008, fz - 0.02, fz - 0.036, fz - 0.056, fz - 0.082, fz - 0.115, fz - 0.16]
  for (const z of [...[wz, -wz].flatMap((c) => [-1, -0.7, -0.35, 0, 0.35, 0.7, 1].map((t) => c + t * R)), cf, (cf + cr) / 2 + 0.06, (cf + cr) / 2 - 0.06, cr]) if (z < fz - 0.19 && z > tz + 0.17) zs.push(z)
  zs.push(tz + 0.15, tz + 0.11, tz + 0.078, tz + 0.052, tz + 0.032, tz + 0.017, tz + 0.006, tz)
  zs.sort((a, b) => b - a)
  const uniq = zs.filter((z, i) => i === 0 || zs[i - 1] - z > 0.005)
  const rings = uniq.map((z) => {
    const w = halfW(z)
    const yc = crown(z)
    const endLift = Math.max(0, 1 - Math.min(fz - z, z - tz) / 0.08)
    const yb = low + endLift * 0.025
    // A crowned top falling away to the shoulder, so light runs along the fenders.
    let yd = yc - (bed ? 0.016 : 0.026 + w * 0.03)
    // Fenders: where the wheel would stand above the body's shoulder (the low sports bodies), the
    // shoulder swells up over it, so each wheel sits under a rounded fender, the hood running
    // down between them, instead of a tyre poking up past a flat slab.
    // It fades out into the nose and tail, but never dips under the wheel arch itself.
    const hump = (c: number) => Math.exp(-(((z - c) / (r * 1.6)) ** 2))
    const fade = ease(clamp(Math.min(fz - z, z - tz) / 0.14, 0, 1))
    const fen = Math.max(hump(wz) * fade, hump(-wz) * fade, Math.abs(z) < wz ? 0.3 : 0)
    const arch = (c: number) => Math.abs(z - c) < R ? r + Math.sqrt(R * R - (z - c) ** 2) + 0.036 : 0
    const over = 2 * r + 0.05 - yd
    if (over > 0) yd += over * fen
    yd = Math.max(yd, arch(wz), arch(-wz))
    const ysh = Math.max(yb + 0.04, yd - 0.032)
    return sideRing(z, w, yb, ysh, yd, yc, bed)
  })
  const loft = new Loft(rings, 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 6, 4)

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

  // Wheel arches: black wells with a dark lip, brakes behind. Each well lies on the body's own side
  // from the sill up to the arch, so no paint shows between the spokes or breaks through its edge.
  const sideAt = (z: number, y: number) => {
    const p = loft.near(z).pts
    for (let i = 1; i < 6; i++) if (y <= p[i + 1][1]) return p[i][0] + (p[i + 1][0] - p[i][0]) * clamp((y - p[i][1]) / Math.max(1e-4, p[i + 1][1] - p[i][1]), 0, 1)
    return p[6][0]
  }
  for (const zz of [wz, -wz]) for (const sd of SIDES) {
    const cols = 20, rows = 8
    const grid = Array.from({ length: cols + 1 }, (_, i) => {
      const a = (Math.PI * i) / cols
      const z = zz + Math.cos(a) * R
      const top = r + Math.sin(a) * R
      return Array.from({ length: rows + 1 }, (_, j) => {
        // (The first row on the sill's own two edges, so the body never shows through a chord.)
        const sill = loft.near(z).pts
        const y0 = sill[1][1], y1 = sill[2][1]
        const y = j === 0 ? y0 : y1 + (top - y1) * ((j - 1) / (rows - 1))
        return [sd * (sideAt(z, y) + 0.004), y, z] as V3
      })
    })
    for (let i = 0; i < cols; i++) k.add('black', strip(grid[i], grid[i + 1], [sd, 0, 0]))
    tube(k, 'dark', grid.map((c) => c[rows]), 0.008, 20, 4)
  }

  // ---- The cabin ----
  const roofY = F.roof - 0.015
  let roofF = F.roofZ + F.roofLen / 2, roofR = F.roofZ - F.roofLen / 2
  const baseAt = (z: number) => crown(z) - 0.006
  const wb = (z: number) => Math.min(halfW(z) - 0.03, s.wid / 2 - 0.035)
  const wr = Math.max(0.12, Math.min(s.wid * 0.42, s.wid / 2 - 0.035) - 0.01)
  if (!open) {
    // A raked windscreen and back glass: their feet run out ahead of and behind the roof by the
    // cabin's height times the body's rake (upright on the hatch and pickup, laid back on the
    // sports cars), so the glass never stands like a box.
    const ch = roofY - deck
    const RAKE: Record<string, [number, number]> = { hatch: [0.75, 0.05], truck: [0.45, 0.05], coupe: [1.05, 0.85], roadster: [1.3, 1.1], muscle: [0.95, 0.8], rally: [0.85, 0.55], wedge: [1.3, 1.05], super: [1.25, 1.0] }
    const [rf, rb] = RAKE[own.body]
    // (The glass's feet stay at the cabin's ends, over the dash and the parcel shelf, and the roof
    // gives way instead: glass laid out over the hood would show the paint through it.)
    const front = clamp(cf, cr + 0.25, fz - 0.14)
    const back = clamp(cr, tz + 0.05, front - 0.25)
    let f2 = Math.min(roofF, front - ch * rf), r2 = Math.max(roofR, back + ch * rb)
    if (f2 - r2 < 0.2) {
      const mid = (f2 + r2) / 2
      f2 = mid + 0.1
      r2 = mid - 0.1
    }
    roofF = Math.min(f2, front - 0.04)
    roofR = Math.max(r2, back + 0.03)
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
    ]
    const keys = g.filter((p, i) => i === 0 || g[i - 1].z - p.z > 0.012).map(({ z, t }) => {
      const b = baseAt(z)
      const top = b + (roofY - b) * t
      const lean = (wb(z) - wr) * clamp(t, 0, 1)
      return glassRing(z, wb(z), b, Math.max(0.1, wb(z) - lean), Math.max(b + 0.02, top), true)
    })
    const glass = new Loft(keys, 5)
    k.add('glass', glass.geometry({ capFront: true, capBack: true }))
    greenhouse(k, h, glass, {
      roof: [roofF, roofR],
      pillar: [front, roofF],
      belt: [front, back],
      mirror: [front - 0.05, wb(front) - 0.035, baseAt(front) + 0.012],
      roofPart: 'paint',
    })
    // A shark-fin aerial and a thin drip rail along the roof's edge.
    k.add('black', rbox(0.016, 0.022, 0.05, 0.006), [0, roofY + 0.016, roofR + 0.04], [0.2, 0, 0])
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
    // Cockpit tub: a dark floor and a padded rim round the opening.
    k.add('dash', rbox(wb(sz) * 2 - 0.06, 0.012, sz - cr - 0.04, 0.006), [0, b - 0.002, (sz + cr) / 2])
    if (s.rollbar) {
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
  // Seats, dash and wheel inside.
  cabin(k, h, { seatY: deck - 0.05, seatZ: (cf + cr) / 2 - 0.05, dashZ: cf - 0.06, dashY: deck + 0.03, x: Math.min(0.13, s.wid * 0.19) })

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
  if (!fit.hood) {
    if (s.scoop && key !== 'super') {
      // A raised scoop with a black mouth (muscle and rally), or a power bulge.
      const sz = (hoodEnd + fz - 0.1) / 2
      const y = S.y(0, sz)
      k.add('paint', rbox(0.16, 0.04, 0.2, 0.018), [0, y + 0.012, sz])
      k.add('black', rbox(0.12, 0.022, 0.01, 0.008), [0, y + 0.018, sz + 0.1])
      honey(k, 0, y + 0.018, sz + 0.106, 0.11, 0.016, 0.004, 1)
    }
    if (st.hoodVents || (key === 'super' && s.scoop)) for (const sd of SIDES) vent(S, sd * 0.1, (hoodEnd + fz) / 2, 0.07, 0.1, 5, 0)
    if (key === 'muscle') {
      // Two hood pins and a centre crease.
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
    const side = (z: number) => sd * (S.side(z) + 0.003)
    // Shut lines for the doors.
    const d0 = clamp(cf - 0.02, wz - R - 0.01, fz), d1 = clamp(cr + (open ? 0.06 : 0.02), -wz + R + 0.02, d0 - 0.1)
    const dy0 = low + 0.02, dy1 = crown(d1) - 0.035
    for (const dz of [d0, d1]) beam(k, 'dark', [side(dz), dy0, dz], [side(dz), dy1, dz - 0.008], 0.003, 0.003)
    // Door handle and a side marker lamp on each end.
    // (Ahead of the side intake on the cars that have one.)
    const hz = st.intakes ? Math.max(d1 + 0.05, -wz + R + 0.17) : d1 + 0.05
    k.add('chrome', rbox(0.008, 0.01, 0.045, 0.004), [sd * (S.side(hz) + 0.004), crown(hz) - 0.05, hz])
    k.add('amber', rbox(0.006, 0.014, 0.03, 0.004), [sd * (S.side(fz - 0.07) + 0.002), low + (noseY - low) * 0.55, fz - 0.07])
    k.add('tail', rbox(0.006, 0.014, 0.03, 0.004), [sd * (S.side(tz + 0.07) + 0.002), low + (tailY - low) * 0.6, tz + 0.07])
    // A fuel filler on the rear quarter.
    const fzz = -wz + R + 0.05
    if (fzz < d1 - 0.04) {
      k.add('dark', new CylinderGeometry(0.02, 0.02, 0.003, 16), [sd * (S.side(fzz) + 0.0015), crown(fzz) - (bed ? 0.09 : 0.05), fzz], [0, 0, Math.PI / 2])
      k.add('paint', new CylinderGeometry(0.017, 0.017, 0.004, 16), [sd * (S.side(fzz) + 0.002), crown(fzz) - (bed ? 0.09 : 0.05), fzz], [0, 0, Math.PI / 2])
    }
    // Side skirts (or chrome rocker trim) between the wheels.
    if (!fit.kit) {
      const s0 = wz - R - 0.01, s1 = -wz + R + 0.01
      if (st.skirts) beam(k, 'black', [sd * (S.side(s0) - 0.002), low + 0.01, s0], [sd * (S.side(s1) - 0.002), low + 0.01, s1], 0.026, 0.024)
      else if (st.chrome) beam(k, 'chrome', [sd * (S.side(s0) + 0.003), low + 0.022, s0], [sd * (S.side(s1) + 0.003), low + 0.022, s1], 0.006, 0.004)
    }
    // Side intakes ahead of the rear wheels (wedge and super).
    if (st.intakes) {
      const iz = -wz + R + 0.07
      const iy = low + (deck - low) * 0.55
      // (Laid along the side, which swells out towards the wheel.)
      const lay = (part: 'black' | 'paint', y0: number, y1: number, z0: number, z1: number, o: number) => {
        const row = (y: number) => Array.from({ length: 9 }, (_, i) => {
          const z = z0 + ((z1 - z0) * i) / 8
          return [sd * (sideAt(z, y) + o), y, z] as V3
        })
        k.add(part, strip(row(y0), row(y1), [sd, 0, 0]))
      }
      lay('black', iy - 0.03, iy + 0.03, iz + 0.06, iz - 0.05, 0.005)
      for (let i = 0; i < 3; i++) lay('paint', iy - 0.018 + i * 0.015, iy - 0.012 + i * 0.015, iz + 0.05, iz - 0.04, 0.01)
    }
  }


  // ---- The nose ----
  const faceX = (y: number) => halfW(fz - 0.012) * (0.92 - 0.0 * y)
  const nose = faceX(0)
  const ly = low + (noseY - low) * 0.64 // lamp line
  const by = low + Math.min(0.03, (noseY - low) * 0.3) // bumper line
  const flags = s as Sh
  const lamps: string = flags.quad ? 'quad' : flags.lamps === 'round' ? 'round' : flags.lamps === 'strip' ? 'slim' : flags.lamps === 'hidden' ? 'hidden' : st.lamps
  const grille: string = flags.grille ?? (lamps === 'round' && st.lamps !== 'round' ? 'big' : lamps === st.lamps ? 'own' : 'none')
  const lz = fz + 0.003
  const lh = Math.max(0.03, (noseY - by) * 0.42)
  const lx = nose * 0.66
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
        const z = fz - 0.07
        const w = Math.min(0.06, nose * 0.24)
        patch('black', sd * lx - w - 0.006, sd * lx + w + 0.006, z + 0.04, z - 0.05, 0.007, 12, 10)
        patch('paint', sd * lx - w, sd * lx + w, z + 0.034, z - 0.044, 0.011, 12, 10)
        k.add('amber', rbox(0.07, 0.012, 0.006, 0.004), [sd * lx, by + 0.03, lz])
      }
    } else if (lamps === 'oval') {
      for (const sd of SIDES) {
        k.add('chrome', new TorusGeometry(0.036, 0.006, 6, 20), [sd * lx, ly, lz], [0, 0, 0], [1.3, 1, 1])
        k.add('lamp', disc(0.034, 20), [sd * lx, ly, lz + 0.002], [0, 0, 0], [1.3, 1, 1])
        k.add('chrome', new TorusGeometry(0.016, 0.003, 4, 14), [sd * lx, ly, lz + 0.004])
      }
    } else if (lamps === 'swept') {
      for (const sd of SIDES) {
        k.add('black', poly([[-0.07, -0.016], [0.06, -0.022], [0.075, 0.016], [-0.06, 0.022]].map(([x, y]) => [sd * x, y] as [number, number])), [sd * lx, ly, lz])
        k.add('lamp', poly([[-0.062, -0.01], [0.054, -0.015], [0.066, 0.01], [-0.054, 0.015]].map(([x, y]) => [sd * x, y] as [number, number])), [sd * lx, ly, lz + 0.002])
        k.add('lamp', rbox(0.11, 0.004, 0.004, 0.002), [sd * lx, ly - 0.018, lz + 0.002])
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
        k.add('lamp', rbox(0.088, 0.044, 0.006, 0.006), [sd * lx, ly, lz + 0.003])
        k.add('chrome', box(0.086, 0.003, 0.004), [sd * lx, ly, lz + 0.006])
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
  if (grille === 'big' || (grille === 'own' && st.chrome)) {
    k.add('chrome', rbox(gw + 0.02, gh + 0.016, 0.01, 0.012), [0, gy, lz - 0.001])
    k.add('black', rbox(gw, gh, 0.01, 0.01), [0, gy, lz + 0.002])
    for (let i = 0; i < 9; i++) k.add('chrome', box(0.005, gh - 0.006, 0.006), [-gw / 2 + 0.02 + (i * (gw - 0.04)) / 8, gy, lz + 0.006])
  } else if (grille === 'own' || grille === 'small') {
    k.add('black', rbox(gw * 0.7, gh * 0.6, 0.01, 0.01), [0, gy, lz + 0.001])
    honey(k, 0, gy, lz + 0.007, gw * 0.66, gh * 0.5, 0.005, 1)
  } else {
    // No grille: a wide black intake low in the bumper.
    const iw = nose * (lamps === 'quad' ? 0.66 : 1.1)
    k.add('black', rbox(iw, 0.03, 0.01, 0.012), [0, by + 0.02, lz])
    honey(k, 0, by + 0.02, lz + 0.006, iw * 0.96, 0.022, 0.005, 1)
  }
  if (lamps === 'hidden') {
    k.add('black', rbox(nose * 1.3, 0.022, 0.008, 0.008), [0, ly, lz])
    for (let i = 0; i < 14; i++) k.add('chrome', box(0.004, 0.016, 0.004), [-nose * 0.6 + (i * nose * 1.2) / 13, ly, lz + 0.005])
  }
  // Badge, bumper and splitter.
  k.add('chrome', new CylinderGeometry(0.012, 0.012, 0.004, 16), [0, Math.min(noseY - 0.012, gy + gh / 2 + 0.016), lz + 0.002], [Math.PI / 2, 0, 0])
  if (!fit.kit) {
    if (st.chrome) {
      k.add('chrome', rbox(nose * 2 + 0.02, 0.03, 0.03, 0.012), [0, by, fz])
    } else {
      k.add('black', rbox(nose * 2 - 0.04, 0.008, 0.04, 0.004), [0, low + 0.002, fz - 0.018])
    }
    if (st.intakes) for (const sd of SIDES) {
      k.add('black', rbox(0.1, 0.035, 0.012, 0.01), [sd * (nose - 0.07), by + 0.012, lz - 0.003])
      honey(k, sd * (nose - 0.07), by + 0.012, lz + 0.004, 0.09, 0.026, 0.005, 1)
    }
  }
  // The front plate.
  k.add('black', box(0.12, 0.04, 0.004), [0, by + (st.chrome ? 0.0 : 0.012), fz + (st.chrome ? 0.016 : 0.002)])
  k.add('chrome', box(0.11, 0.032, 0.004), [0, by + (st.chrome ? 0.0 : 0.012), fz + (st.chrome ? 0.018 : 0.004)])

  // ---- The tail ----
  const tzF = tz - 0.003
  const tw = halfW(tz + 0.012) * 0.92
  const ty = low + (tailY - low) * 0.66
  const bar = !!flags.lightbar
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
      } else {
        k.add('black', rbox(0.1, 0.05, 0.008, 0.008), [sd * (tw - 0.06), ty, tzF + 0.001])
        k.add('tail', rbox(0.088, 0.024, 0.006, 0.006), [sd * (tw - 0.06), ty + 0.008, tzF - 0.002])
        k.add('lamp', rbox(0.04, 0.012, 0.004, 0.004), [sd * (tw - 0.08), ty - 0.012, tzF - 0.002])
        k.add('amber', rbox(0.03, 0.012, 0.004, 0.004), [sd * (tw - 0.03), ty - 0.012, tzF - 0.002])
      }
    }
  }
  // Plate, bumper, diffuser.
  const py = low + (ty - low) * 0.45
  k.add('black', box(0.12, 0.05, 0.004), [0, py, tzF - 0.001])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, py, tzF - 0.003])
  if (!fit.kit) {
    if (st.chrome) k.add('chrome', rbox(tw * 2 + 0.03, 0.028, 0.03, 0.012), [0, low + 0.018, tz])
    else {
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
      const onRoof = key === 'hatch' && !open
      const wzz = onRoof ? roofR - 0.01 : tz + 0.07
      const base = onRoof ? roofY + 0.004 : bed ? deck + 0.07 : crown(wzz)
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

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
