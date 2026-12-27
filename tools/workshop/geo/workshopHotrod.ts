// Sparkplug Customs' hot rod (Roblox only; tools/workshop/apply.mjs copies this file to the web
// game's src/scene/workshopHotrod.ts). A 1930s coupe with its front fenders off: a tall chrome
// grille between the open front wheels, a long narrow hood with the engine standing out of it,
// headers down the sides, a chopped box of a cabin and round fenders over the back tyres. It reads
// the same shape flags as the other bodies (geo/workshop.ts): the FRONT, BACK, HOOD and TWO-TONE
// steps, and its roofs (chopped, open, low chop). Our own drawing; no real badge or logo.
import { CylinderGeometry, SphereGeometry } from 'three'
import { carFrame, type Kit, type Part } from './CarModel'
import { MODEL_SHAPE } from './carLooks'
import { SOLIDS, TOPS, solids } from './workshopSeat'
import { Loft } from './loft'
import { Surface, bodyRing, box, disc, frame, glassRing, greenhouse, poly, type ExoticFit, type ExoticHelpers } from './exoticCars'
import { SIDES, beam, cabin, lampPod, rbox, sheet, tube, wellX, type V3 } from './rollCars/kit'
import { engineOut, over, ringsAt, shell } from './workshopParts'

const range = (n: number) => Array.from({ length: n + 1 }, (_, i) => i / n)

export function hotrod(k: Kit, fit: ExoticFit, h: ExoticHelpers, id: string) {
  const own = MODEL_SHAPE[id] as { body: string; shape: Record<string, any> }
  const s = own.shape
  const F = carFrame(own.body as never, id)
  const r = s.wheel, wz = s.len * 0.33, wx = s.wid / 2 - 0.02
  const fz = s.len / 2 - 0.09, tz = -s.len / 2 + 0.01
  const open = !!s.open
  const belt = F.deck + 0.012, low = 0.125
  const cf = s.cabinZ + s.cabinLen / 2, cr = s.cabinZ - s.cabinLen / 2
  const bonnet: string = s.bonnet ?? 'engine'
  const tone: string | undefined = s.tone
  const lamps: string = s.quad ? 'quad' : s.lamps === 'strip' ? 'slim' : s.lamps === 'hidden' ? 'hidden' : 'round'

  // ---- The body: a narrow hood widening at the cowl into the cabin, then the rounded tail ----
  const floor = open ? 0.25 : belt + 0.004
  const loft = new Loft([
    bodyRing(fz - 0.03, 0.118, low + 0.03, belt - 0.045, belt - 0.02, 0.07, belt - 0.008, true),
    bodyRing(fz - 0.15, 0.13, low + 0.02, belt - 0.042, belt - 0.015, 0.08, belt - 0.004, true),
    bodyRing(cf + 0.2, 0.152, low + 0.01, belt - 0.038, belt - 0.01, 0.1, belt + 0.002, true),
    bodyRing(cf + 0.09, 0.182, low, belt - 0.036, belt - 0.006, 0.13, belt + 0.006, true),
    bodyRing(cf + 0.035, 0.238, low, belt - 0.034, belt - 0.004, 0.18, belt + 0.008, true),
    bodyRing(cf, 0.262, low, belt - 0.034, belt - 0.004, 0.2, open ? belt - 0.02 : belt + 0.006, true),
    bodyRing(cf - 0.045, 0.272, low, belt - 0.034, belt - 0.004, 0.216, floor, true),
    bodyRing((cf + cr) / 2, 0.28, low, belt - 0.034, belt - 0.004, 0.22, floor, true),
    bodyRing(cr + 0.045, 0.274, low + 0.005, belt - 0.034, belt - 0.004, 0.216, floor, true),
    bodyRing(cr - 0.005, 0.27, low + 0.01, belt - 0.035, belt - 0.005, 0.2, belt + 0.004, true),
    bodyRing(cr - 0.09, 0.262, low + 0.02, belt - 0.046, belt - 0.018, 0.18, belt - 0.008, true),
    bodyRing(tz + 0.1, 0.24, low + 0.035, belt - 0.085, belt - 0.055, 0.16, belt - 0.042, true),
    bodyRing(tz + 0.035, 0.21, low + 0.05, belt - 0.125, belt - 0.095, 0.14, belt - 0.082, true),
    bodyRing(tz, 0.18, low + 0.06, belt - 0.155, belt - 0.13, 0.12, belt - 0.12, true),
  ], 5)
  k.add('paint', loft.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, loft, 5, 3)
  TOPS[id] = { y: (x, z) => S.y(x, z), back: cf + 0.065 }
  const patch = (part: Part, xa: number, xb: number, za: number, zb: number, out: number, n = 6, m = 8) =>
    k.add(part, sheet(range(m).map((v) => range(n).map((u) => { const x = xa + (xb - xa) * u, z = za + (zb - za) * v; return [x, S.y(x, z) + out, z] as V3 })), [0, 1, 0]))

  // ---- Frame, axle and springs, out in the open ----
  for (const sd of SIDES) {
    const rail: V3[] = [[sd * 0.13, 0.13, fz + 0.03], [sd * 0.14, 0.13, wz - 0.12], [sd * 0.21, 0.118, cf], [sd * 0.21, 0.118, -wz + 0.16]]
    for (let i = 1; i < rail.length; i++) beam(k, 'black', rail[i - 1], rail[i], 0.03, 0.045)
    k.add('chrome', new SphereGeometry(0.017, 12, 8), [sd * 0.13, 0.13, fz + 0.032])
    // Hairpin rods, a kingpin and a shock at each front wheel.
    for (const dy of [0.022, -0.02]) tube(k, 'chrome', [[sd * (wx - 0.1), r + dy, wz], [sd * 0.24, r + dy * 0.6, wz - 0.12], [sd * 0.19, r - 0.012, wz - 0.26]], 0.0065, 10, 6)
    k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.06, 12), [sd * (wx - 0.09), r, wz])
    beam(k, 'chrome', [sd * (wx - 0.13), r, wz + 0.02], [sd * 0.15, belt - 0.13, wz + 0.03], 0.009)
    beam(k, 'black', [sd * (wx - 0.14), r + 0.012, wz + 0.02], [sd * 0.18, belt - 0.17, wz + 0.028], 0.02)
  }
  const ax = [[-1, 0.004], [-0.72, -0.02], [-0.5, -0.045], [0.5, -0.045], [0.72, -0.02], [1, 0.004]].map(([x, y]) => [x * (wx - 0.085), r + y, wz] as V3)
  tube(k, 'chrome', ax, 0.013, 24, 8)
  for (let i = 0; i < 3; i++) {
    const w = 0.2 - i * 0.05
    tube(k, 'black', [[-w, r - 0.016 + i * 0.012, wz], [0, r + 0.02 + i * 0.006, wz], [w, r - 0.016 + i * 0.012, wz]], 0.007, 12, 4)
  }

  // ---- The back: round fenders over the tyres ----
  const half = [wx - 0.105, wx + 0.095]
  const arc = (e: number, x: number, a0 = 0.12, a1 = Math.PI - 0.16): V3[] => range(20).map((t) => {
    const a = a0 + (a1 - a0) * t
    return [x, r + Math.sin(a) * (r + e), -wz + Math.cos(a) * (r + e)]
  })
  for (const sd of SIDES) {
    // (A crowned section: tall in the middle, rolling down to its outer edge.)
    const sec: [number, number][] = [[half[0], 0.03], [half[0] + 0.04, 0.04], [(half[0] + half[1]) / 2, 0.044], [half[1] - 0.045, 0.04], [half[1] - 0.015, 0.03], [half[1], 0.012]]
    k.add('paint', sheet(sec.map(([x, e]) => arc(e, sd * x)), [0, 1, 0]))
    if (tone === 'split') k.add('stripe', sheet(sec.map(([x, e]) => arc(e + 0.0025, sd * x)), [0, 1, 0]))
    k.add('black', sheet([half[0], half[1] - 0.002].map((x) => arc(0.01, sd * x)), [0, -1, 0]))
    tube(k, 'chrome', arc(0.012, sd * half[1]), 0.005, 24, 5)
    k.add('paint', sheet([arc(0.03, sd * half[0]), arc(-0.03, sd * half[0])], [-sd, 0, 0]))
    // The ends, closed in paint.
    for (const e of [0, 20]) k.add('paint', sheet([sec.map(([x, o]) => arc(o, sd * x)[e]), sec.map(([x]) => arc(0.01, sd * x)[e])], [0, -0.3, e ? -1 : 1]))
  }
  const R = r * 1.1
  for (const sd of SIDES) k.add('black', sheet(range(16).map((t) => {
    const a = Math.PI * t, z = -wz + Math.cos(a) * R, y = r + Math.sin(a) * R
    return [low + 0.04, y].map((yy) => [sd * (S.side(z) + 0.004), Math.max(low + 0.03, Math.min(yy, S.wallTop(z) - 0.004)), z] as V3)
  }), [sd, 0, 0]))

  // ---- The grille: a tall chrome shell ----
  const gy = low + 0.004, gh = belt - low + 0.012, gz = fz - 0.012
  const outline = (i: number): [number, number][] => {
    const w = 0.128 - i, b = i * 0.8, t = gh - i, c = 0.05 - i * 0.6
    const side: [number, number][] = [[w * 0.72, b], [w * 0.9, b + 0.02], [w, t - c], ...range(5).slice(1).map((q) => [w - c + Math.cos(q * Math.PI / 2) * c, t - c + Math.sin(q * Math.PI / 2) * c] as [number, number])]
    return [...side, [0, t + 0.006], ...side.map(([x, y]) => [-x, y] as [number, number]).reverse()]
  }
  k.add('chrome', frame(outline(0), outline(0.016), 0.04), [0, gy, gz])
  k.add('black', poly(outline(0.014)), [0, gy, gz - 0.002])
  for (let i = -6; i <= 6; i++) {
    const x = i * 0.0155, cut = Math.max(0, Math.abs(x) - 0.062) * 0.5
    k.add('chrome', box(i ? 0.004 : 0.009, gh - 0.052 - cut * 2, 0.008), [x, gy + gh / 2 - cut * 0.6 + 0.002, gz + (i ? 0.004 : 0.008)])
  }
  k.add('chrome', new CylinderGeometry(0.014, 0.018, 0.016, 14), [0, gy + gh + 0.01, gz])
  k.add('chrome', new SphereGeometry(0.01, 10, 8), [0, gy + gh + 0.022, gz])

  // ---- The FRONT step: its lamps, on chrome stalks beside the grille ----
  const ly = belt - 0.075, lz = fz - 0.05, lx = 0.208
  const stalk = (x: number, y: number, z: number) => {
    for (const sd of SIDES) tube(k, 'chrome', [[sd * 0.13, 0.15, z - 0.005], [sd * (x - 0.02), 0.19, z - 0.012], [sd * x, y - 0.03, z - 0.018]], 0.007, 10, 6)
  }
  if (lamps === 'round') {
    stalk(lx, ly, lz)
    for (const sd of SIDES) lampPod(k, sd * lx, ly, lz, 0.046, 1)
  } else if (lamps === 'quad') {
    stalk(lx, ly - 0.035, lz)
    for (const sd of SIDES) for (const [dx, dy] of [[-0.012, 0.03], [0.012, -0.036]]) lampPod(k, sd * (lx + dx), ly + dy, lz + 0.002, 0.031, 1)
  } else if (lamps === 'slim') {
    // A slim light bar either side, standing on the same stalks.
    stalk(lx + 0.01, ly, lz)
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.13, 0.034, 0.05, 0.014), [sd * (lx + 0.012), ly, lz - 0.018])
      k.add('black', rbox(0.118, 0.022, 0.006, 0.008), [sd * (lx + 0.012), ly, lz + 0.008])
      k.add('lamp', rbox(0.108, 0.011, 0.006, 0.004), [sd * (lx + 0.012), ly, lz + 0.011])
    }
  } else {
    // Sleepy lamps: painted buckets with their lids half down.
    stalk(lx, ly, lz)
    for (const sd of SIDES) {
      lampPod(k, sd * lx, ly, lz, 0.044, 1)
      k.add('paint', new SphereGeometry(0.05, 18, 10, 0, Math.PI * 2, 0, Math.PI / 2), [sd * lx, ly + 0.001, lz - 0.014], [0.2, 0, 0], [1, 1, 0.92])
    }
  }
  for (const sd of SIDES) k.add('amber', new SphereGeometry(0.012, 10, 8), [sd * 0.155, 0.17, fz - 0.03])

  // ---- The hood ----
  const h0 = fz - 0.04, h1 = cf + 0.065 // front and back of the hood panel
  const hw = (z: number) => Math.min(0.15, S.side(z) - 0.03) // (not out along the cowl's flare)
  for (const sd of SIDES) {
    // Louvres and a chrome latch down its sides, a hinge along the middle.
    for (let i = 0; i < 7; i++) {
      const z = h0 - 0.05 - i * 0.034
      if (z < h1 + 0.03) break
      beam(k, 'black', [sd * (S.side(z) + 0.001), belt - 0.075, z], [sd * (S.side(z - 0.006) + 0.001), belt - 0.135, z - 0.006], 0.004, 0.012)
    }
    beam(k, 'black', [sd * (S.side(h1) + 0.001), belt - 0.05, h1], [sd * (S.side(h1) + 0.001), low + 0.03, h1], 0.004, 0.004)
  }
  const mid = (h0 + h1) / 2 + 0.005
  const top = S.y(0, mid)
  if (!fit.hood) {
    if (bonnet === 'engine') engineOut(k, top - 0.006, mid, 0.86)
    else if (bonnet === 'scoop') {
      const w = 0.07, len = 0.19
      const row = (t: number): V3[] => {
        const z = mid - len / 2 + len * t, y = S.y(0, z), up = 0.008 + 0.038 * t * t * (3 - 2 * t), ww = w * (0.8 + 0.2 * t), foot = S.y(ww, z) - 0.006
        return [[ww, foot, z], [ww - 0.004, y + up * 0.6, z], [ww - 0.018, y + up, z], [0, y + up + 0.004, z], [-ww + 0.018, y + up, z], [-ww + 0.004, y + up * 0.6, z], [-ww, foot, z]]
      }
      const rows = range(6).map((t) => row(1 - t))
      const down = (m: V3[]) => m.map(([x, , z]) => [x, S.y(x, z) - 0.006, z - 0.003] as V3)
      k.add('dark', sheet(rows, [0, 1, 0]))
      k.add('black', sheet([rows[0], down(rows[0])], [0, 0, 1]))
      k.add('dark', sheet([rows[6], down(rows[6])], [0, 0, -1]))
    } else if (bonnet === 'vents') for (const sd of SIDES) {
      patch('black', sd * 0.028, sd * 0.088, mid + 0.075, mid - 0.075, 0.0045)
      for (let i = 0; i < 6; i++) patch('dark', sd * 0.031, sd * 0.085, mid + 0.066 - i * 0.0245, mid + 0.054 - i * 0.0245, 0.0085, 4, 1)
    }
  }
  // (The hinge, lying on the hood over any second color.)
  if (bonnet !== 'engine' || fit.hood) k.add('black', sheet(ringsAt(loft, h0, h1).map((z) => [0.002, -0.002].map((x) => [x, S.y(x, z) + 0.0055, z] as V3)), [0, 1, 0]))

  // ---- Headers down the sides ----
  if (!fit.exhaust) for (const sd of SIDES) {
    for (let i = 0; i < 4; i++) {
      const z = mid + 0.085 - i * 0.055
      tube(k, 'chrome', [[sd * (S.side(z) - 0.01), belt - 0.155, z], [sd * (S.side(z) + 0.035), belt - 0.165, z - 0.012], [sd * (S.side(z) + 0.055), 0.2, z - 0.05], [sd * 0.252, 0.155, cf + 0.045]], 0.0105, 14, 6)
    }
    tube(k, 'chrome', [[sd * 0.25, 0.155, cf + 0.07], [sd * 0.296, 0.125, cf - 0.02], [sd * 0.306, 0.115, cf - 0.12], [sd * 0.306, 0.115, -wz + r + 0.08]], 0.019, 16, 10)
    k.add('black', disc(0.015, 14), [sd * 0.306, 0.115, -wz + r + 0.0785], [0, Math.PI, 0])
  }

  // ---- The cabin ----
  const wb = (z: number) => S.side(z) - 0.024
  const base = belt - 0.002
  let cab: ReturnType<typeof shell> | undefined
  const roofY = F.roof - 0.026
  // (What custom paint panels color: the hood with its sides, the doors and the roof.)
  SOLIDS[id] = solids({ za: h1, xa: 0.3, zb: h0, xb: 0.3, under: low + 0.02, d0: cf - 0.02, d1: cr + 0.09, y0: low + 0.035, y1: belt - 0.04, lean: 0, roof: roofY - 0.03, lid: open ? { za: tz + 0.09, xa: 0.15, zb: cr - 0.035, xb: 0.17 } : undefined })
  const front = cf - 0.008, back = cr + 0.0
  if (!open) {
    const roofF = Math.min(front - 0.05, F.roofZ + F.roofLen / 2), roofR = Math.max(back + 0.05, F.roofZ - F.roofLen / 2)
    const wr = 0.212
    const ring = (z: number, t: number) => glassRing(z, wb(z), base, wb(z) - (wb(z) - wr) * Math.min(1, t), base + Math.max(0.02, (roofY - base) * t), true)
    const glass = new Loft([
      ring(front, 0.03), ring(front - (front - roofF) * 0.4, 0.42), ring(front - (front - roofF) * 0.8, 0.84), ring(roofF, 1),
      ring((roofF + roofR) / 2, 1.02), ring(roofR, 1), ring(roofR - (roofR - back) * 0.3, 0.86), ring(roofR - (roofR - back) * 0.65, 0.5), ring(back, 0.03),
    ], 5)
    k.add('glass', glass.geometry({ capFront: true, capBack: true }))
    greenhouse(k, h, glass, { roof: [roofF, roofR], pillar: [front, roofF], belt: [front, back + 0.195], mirror: [front - 0.04, wb(front) - 0.012, base + 0.03], roofPart: 'paint' })
    cab = shell(k, glass, { front, back, roofF, roofR, post: back + 0.2, rear: [{ u: [-0.56, 0.56], v: [0.34, 0.78] }] })
    if (tone === 'roof') cab.roof('stripe', 0.003)
    k.add('black', sheet(range(8).map((v) => range(8).map((u) => { const z = front - 0.01 + (back - front + 0.02) * v; return [(wb(z) - 0.02) * (1 - 2 * u), belt + 0.012, z] as V3 })), [0, 1, 0]))
  } else {
    // A roadster: a raked chrome windscreen, a padded rim and a roll hoop behind the seats.
    const ww = 0.225, wh = 0.12, by = S.y(0, cf) + 0.002, lean = 0.055
    k.add('glass', sheet([[[-ww, by, cf], [ww, by, cf]], [[-ww + 0.012, by + wh, cf - lean], [ww - 0.012, by + wh, cf - lean]]], [0, 0.4, 1]))
    tube(k, 'chrome', [[-ww, by - 0.03, cf + 0.012], [-ww, by, cf], [-ww + 0.012, by + wh - 0.01, cf - lean + 0.004], [-ww + 0.03, by + wh, cf - lean], [0, by + wh + 0.003, cf - lean], [ww - 0.03, by + wh, cf - lean], [ww - 0.012, by + wh - 0.01, cf - lean + 0.004], [ww, by, cf], [ww, by - 0.03, cf + 0.012]], 0.009, 48, 6)
    k.add('dash', sheet(range(1).map((v) => range(1).map((u) => [0.2 * (1 - 2 * u), 0.262, cf - 0.05 + (cr - cf + 0.1) * v] as V3)), [0, 1, 0]))
    const rim: V3[] = [[0.205, 0, cf - 0.02], [0.225, 0, cf - 0.06], [0.228, 0, (cf + cr) / 2], [0.225, 0, cr + 0.05], [0.19, 0, cr + 0.015], [0, 0, cr + 0.008], [-0.19, 0, cr + 0.015], [-0.225, 0, cr + 0.05], [-0.228, 0, (cf + cr) / 2], [-0.225, 0, cf - 0.06], [-0.205, 0, cf - 0.02]].map(([x, , z]) => [x, belt + 0.004, z] as V3)
    tube(k, 'black', rim, 0.012, 48, 6)
    const hoop = range(12).map((t) => [Math.cos(Math.PI * t) * 0.17, S.y(0.17, cr - 0.03) - 0.01 + Math.sin(Math.PI * t) * 0.17, cr - 0.03] as V3)
    tube(k, 'chrome', hoop, 0.011, 24, 8)
    for (const sd of SIDES) {
      beam(k, 'chrome', [sd * 0.13, belt + 0.09, cr - 0.032], [sd * 0.15, S.y(0.15, cr - 0.14) - 0.004, cr - 0.14], 0.012)
      beam(k, 'chrome', [sd * 0.24, belt - 0.004, cf + 0.01], [sd * 0.29, belt + 0.05, cf - 0.005], 0.007)
      k.add('chrome', new CylinderGeometry(0.024, 0.024, 0.012, 16), [sd * 0.295, belt + 0.062, cf - 0.006], [Math.PI / 2, 0, 0])
      k.add('glass', disc(0.02, 16), [sd * 0.295, belt + 0.062, cf - 0.0125], [0, Math.PI, 0])
    }
  }
  cabin(k, h, { seatY: open ? 0.27 : belt - 0.045, seatZ: cr + 0.17, dashZ: cf - 0.07, dashY: open ? belt - 0.025 : belt + 0.03, x: 0.105, w: 0.14, back: 0.14 })

  // ---- Doors, tail and trim ----
  for (const sd of SIDES) {
    const at = (z: number, y: number): V3 => [sd * (S.side(z) + 0.002), y, z]
    for (const z of [cf - 0.02, cr + 0.09]) beam(k, 'black', at(z, belt - 0.04), at(z, low + 0.035), 0.004, 0.004)
    k.add('chrome', rbox(0.01, 0.011, 0.05, 0.004), [sd * (S.side(cr + 0.14) + 0.006), belt - 0.07, cr + 0.14])
    // The body line running back from the cowl.
    tube(k, 'chrome', [cf + 0.02, cf - 0.1, (cf + cr) / 2, cr + 0.05, cr - 0.08].map((z) => at(z, belt - 0.05)), 0.0035, 24, 5)
  }
  for (const [z, w] of [[cr - 0.035, 0.17], [tz + 0.09, 0.15]] as const) k.add('dark', sheet([range(12).map((u) => [w * (1 - 2 * u), S.y(w * (1 - 2 * u), z) + 0.004, z] as V3), range(12).map((u) => [w * (1 - 2 * u), S.y(w * (1 - 2 * u), z - 0.004) + 0.004, z - 0.004] as V3)], [0, 1, 0]))
  k.add('chrome', new CylinderGeometry(0.022, 0.024, 0.012, 16), [0.12, S.y(0.12, cr - 0.11) + 0.004, cr - 0.11])

  // The tail: lamps on chrome stalks (or the light bar), the plate, a chrome nerf bar.
  const ty = low + 0.105
  if (s.lightbar) {
    k.add('chrome', rbox(0.36, 0.036, 0.022, 0.012), [0, ty + 0.012, tz - 0.012])
    k.add('tail', rbox(0.34, 0.018, 0.006, 0.006), [0, ty + 0.012, tz - 0.0235])
    k.add('lamp', rbox(0.06, 0.008, 0.004, 0.003), [0, ty + 0.012, tz - 0.026])
  } else for (const sd of SIDES) {
    beam(k, 'chrome', [sd * 0.14, ty, tz + 0.02], [sd * 0.165, ty + 0.01, tz - 0.008], 0.01)
    lampPod(k, sd * 0.165, ty + 0.01, tz - 0.022, 0.028, -1, 'tail')
  }
  k.add('black', box(0.12, 0.05, 0.004), [0, ty - 0.04, tz - 0.004])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, ty - 0.04, tz - 0.006])
  if (!fit.kit) {
    tube(k, 'chrome', [[-0.2, 0.135, tz + 0.05], [-0.18, 0.135, tz - 0.03], [0, 0.135, tz - 0.042], [0.18, 0.135, tz - 0.03], [0.2, 0.135, tz + 0.05]], 0.011, 24, 6)
    tube(k, 'chrome', [[-0.15, 0.122, fz + 0.02], [-0.13, 0.122, fz + 0.045], [0, 0.122, fz + 0.05], [0.13, 0.122, fz + 0.045], [0.15, 0.122, fz + 0.02]], 0.01, 20, 6)
  }

  // ---- The BACK step ----
  if (!fit.spoiler) {
    if (s.ducktail) {
      const za = tz + 0.13, zb = tz + 0.045, w = 0.19
      const edge = (x: number) => S.y(x, zb) + 0.036 * Math.min(1, (1 - Math.abs(x) / w) * 5)
      const xs = range(16).map((u) => w * (1 - 2 * u))
      k.add('paint', sheet(range(4).map((t) => xs.map((x) => { const z = za + (zb - za) * t; return [x, S.y(x, z) + (edge(x) - S.y(x, zb)) * t * t + 0.001, z] as V3 })), [0, 1, 0]))
      k.add('black', sheet([xs.map((x) => [x, edge(x) + 0.001, zb] as V3), xs.map((x) => [x, S.y(x, zb - 0.01) - 0.004, zb - 0.01] as V3)], [0, 0.2, -1]))
    }
    if (s.wing) {
      const z = tz + 0.08, y = belt + 0.09, span = 0.33
      for (const sd of SIDES) k.add('black', rbox(0.012, y - S.y(0.13, z) + 0.01, 0.04, 0.004), [sd * 0.13, (y + S.y(0.13, z)) / 2, z])
      k.add('paint', rbox(span * 2, 0.014, 0.1, 0.006), [0, y + 0.006, z - 0.01], [0.1, 0, 0])
      k.add('black', rbox(span * 2, 0.004, 0.02, 0.002), [0, y + 0.01, z - 0.062], [0.1, 0, 0])
      for (const sd of SIDES) k.add('black', rbox(0.006, 0.05, 0.13, 0.006), [sd * span, y + 0.002, z - 0.012])
    }
  }

  // ---- Racing stripes and the second colour (drawn only when painted on) ----
  const runs = (a: number, b: number, e: number) => {
    patch('stripe', a, b, h0 - 0.01, h1 + 0.006, e, 6, 12)
    patch('stripe', a, b, cr - 0.045, tz + 0.1, e, 6, 8)
    if (cab) k.add('stripe', sheet(range(8).map((t) => { const z = cab!.za - 0.012 + (cab!.zb - cab!.za + 0.024) * t; return [a, b].map((x) => [x, cab!.top(z) + 0.003, z] as V3) }), [0, 1, 0]))
  }
  if (tone === undefined) for (const sd of SIDES) runs(sd * 0.05 - 0.02, sd * 0.05 + 0.02, 0.006)
  if (tone === 'stripes') for (const [a, b] of [[-0.05, 0.05], [0.064, 0.076], [-0.076, -0.064]]) runs(a, b, 0.003)
  if (tone === 'hood') {
    const z0 = h0 - 0.004, z1 = h1 - 0.001
    k.add('stripe', sheet(over(loft, 5, z0, z1, hw, 0.003), [0, 1, 0]))
    for (const sd of SIDES) k.add('stripe', sheet(ringsAt(loft, z0, z1).map((z) => range(3).map((u) => [sd * (S.side(z) + 0.0022), belt - 0.05 - (belt - 0.05 - low - 0.045) * u, z] as V3)), [sd, 0, 0]))
  }
  if (tone === 'roof' && open) k.add('stripe', sheet(over(loft, 5, cr - 0.045, tz + 0.1, (z) => S.side(z) - 0.05, 0.003), [0, 1, 0]))
  if (tone === 'split') for (const sd of SIDES) k.add('stripe', sheet(ringsAt(loft, h1 - 0.006, -wz + R + 0.012).map((z) => range(4).map((u) => [sd * (S.side(z) + 0.0022), low + 0.032 + (belt - 0.054 - low - 0.032) * u, z] as V3)), [sd, 0, 0]))
  h.brakes(k, (z) => (z > 0 ? wx - 0.095 : wellX(S, z, R) - 0.02), wz, r, 0.14)
}
