// Which cars get their wheels put inside their bodies, and how (Roblox only, tools/coachwork).
import { type BufferGeometry, Triangle, Vector3 } from 'three'
import { box3, coach, tops, tri, type Fit } from './coach'
import { finish } from './finish'
import { TOPS } from './workshopSeat'

// Wheels out in the open by design: open-wheelers, hot rods, monster trucks, period cars with
// fenders of their own, tanks and rockets. Drawn as they were.
const OPEN_WHEELS = new Set(['monoposto', 'svc:transporter', 'svc:boxrig', 'svc:tuktuk', 'lancer', 'comet', 'orbita', 'firebolt', 'dunerunner', 'tusker', 'crusher', 'tomahawk', 'sunskate', 'paddle', 'phantom', 'motherlode', 'tidebreaker', 'hayloft', 'phantasm', 'silvercomet', 'svc:pickup55', 'svc:truck55', 'svc:fire34', 'cw_hotrod_n', 'cw_hotrod_f', 'cw_hotrod_l'])
// (The Skeleton Key's flat deck: smaller wheels, so its fenders hardly have to swell.)
// (The Ronin's shoulder guards and the Dragon's scales lie round its wheels: they stay as drawn.)
// (The Wayfinder's nose falls away over its front tires: its wheels stand out as far as the rear ones.)
export const FITS: Record<string, Fit> = { skeletonkey: { r: 0.122 }, wayfinder: { track: [0.312, 0.318] }, ronin: { keep: true }, dragon: { keep: true } }

export function coachCar(k: Parameters<typeof coach>[0], id: string, own: { wz: number; r: number; tyre: number }) {
  if (OPEN_WHEELS.has(id)) { if (!TOPS[id]) finish(k, id, null); return null }
  // (The workshop's bodies, TOPS, are drawn round wheels already the right size.)
  const c = coach(k, id, own, { ...(TOPS[id] && { r: own.r, keep: true }), ...FITS[id] })
  if (!TOPS[id]) finish(k, id, c)
  lampsOut(k)
  strays(k)
  for (const [part, list] of k.parts) for (const g of list) if (Array.prototype.some.call(tri(g), (x: number) => !Number.isFinite(x))) throw new Error(`coachwork: ${id}'s ${part} has a corner nowhere`)
  return c
}

// Rivets and slots left hanging in the air, where what they were on (a flare, an old arch) has gone.
function strays(k: Parameters<typeof coach>[0]) {
  const all = [...k.parts.values()].flat().map((g) => ({ g, a: tri(g), ...box3(tri(g)) })), gone = new Set<unknown>()
  const t = new Triangle(), at = new Vector3()
  for (const p of all) {
    const size = Math.max(...p.hi.map((h, c) => h - p.lo[c])), reach = size / 2 + 0.011
    if (!(size > 0 && size < 0.035)) continue
    const mid = new Vector3(...p.lo.map((l, c) => (l + p.hi[c]) / 2)), m = mid.toArray()
    const held = all.some((q) => {
      if (q === p) return false
      // (By another as small only if they all but touch: a chain does hold itself up, a row of rivets doesn't.)
      if (Math.max(...q.hi.map((h, c) => h - q.lo[c])) < 0.035) return !p.lo.some((l, c) => l > q.hi[c] + 0.008 || p.hi[c] < q.lo[c] - 0.008)
      if (m.some((x, c) => q.lo[c] > x + reach || q.hi[c] < x - reach)) return false
      for (let i = 0; i < q.a.length; i += 9) {
        if (m.some((x, c) => Math.min(q.a[i + c], q.a[i + 3 + c], q.a[i + 6 + c]) > x + reach || Math.max(q.a[i + c], q.a[i + 3 + c], q.a[i + 6 + c]) < x - reach)) continue
        t.a.fromArray(q.a as number[], i); t.b.fromArray(q.a as number[], i + 3); t.c.fromArray(q.a as number[], i + 6)
        if (t.closestPointToPoint(mid, at).distanceTo(mid) < reach) return true
      }
      return false
    })
    if (!held) gone.add(p.g)
  }
  if (gone.size) for (const [part, list] of [...k.parts]) {
    const left = list.filter((g) => !gone.has(g))
    if (left.length) k.parts.set(part, left)
    else k.parts.delete(part)
  }
}

// A lamp the paint has come over (a nose raised with its fenders, or drawn a little proud of it) comes
// out again, forward or up, whichever is less, with its rim, its bulb and what else is round it.
function lampsOut(k: Parameters<typeof coach>[0]) {
  const size = (g: BufferGeometry) => { const { lo, hi } = box3(tri(g)); return Math.max(...hi.map((h, c) => h - lo[c])) }
  const panel = (g: BufferGeometry) => size(g) > 0.16, up = tops(k, panel), done = new Set<BufferGeometry>()
  const paint = (k.parts.get('paint') ?? []).filter(panel).map(tri)
  const out = (x: number, y: number, dir: number) => {
    let best = -Infinity
    for (const a of paint) for (let i = 0; i < a.length; i += 9) {
      const d = (a[i + 3] - a[i]) * (a[i + 7] - a[i + 1]) - (a[i + 6] - a[i]) * (a[i + 4] - a[i + 1])
      if (Math.abs(d) < 1e-12) continue
      const u = ((x - a[i]) * (a[i + 7] - a[i + 1]) - (a[i + 6] - a[i]) * (y - a[i + 1])) / d, v = ((a[i + 3] - a[i]) * (y - a[i + 1]) - (x - a[i]) * (a[i + 4] - a[i + 1])) / d
      if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue
      best = Math.max(best, dir * (a[i + 2] + (a[i + 5] - a[i + 2]) * u + (a[i + 8] - a[i + 2]) * v))
    }
    return best
  }
  for (const part of ['lamp', 'tail']) for (const g of k.parts.get(part) ?? []) {
    const a = tri(g), { lo, hi } = box3(a), dir = lo[2] + hi[2] > 0 ? 1 : -1
    if (done.has(g) || size(g) > 0.3 || Math.min(Math.abs(lo[2]), Math.abs(hi[2])) < 0.4 || (lo[0] < 0 && hi[0] > 0)) continue
    const on: number[] = [], over: number[] = []
    for (let i = 0; i < a.length; i += 9) {
      const [x, y, z] = [0, 1, 2].map((c) => (a[i + c] + a[i + 3 + c] + a[i + 6 + c]) / 3)
      on.push(out(x, y, dir) - dir * z); over.push(up(x, z) - y)
    }
    // (Only one mostly hidden, and by a little: a lamp behind a mouth or under a lid is where it was drawn.)
    if (on.filter((d, i) => d > 0.0005 && over[i] > 0.0005).length < on.length * 0.6) continue
    const f = Math.max(...on) + 0.003, h = Math.max(...over) + 0.003
    if (!(Math.min(f, h) < 0.06)) continue
    const move: [number, number] = f <= h ? [0, dir * f] : [h, 0]
    for (const [, list] of k.parts) for (const q of list) {
      if (done.has(q) || size(q) > Math.max(0.12, size(g) * 1.6)) continue
      const b = box3(tri(q)), m = [0, 1, 2].map((c) => (b.lo[c] + b.hi[c]) / 2)
      if (q !== g && (m[0] < lo[0] - 0.012 || m[0] > hi[0] + 0.012 || m[1] < lo[1] - 0.012 || m[1] > hi[1] + 0.025 || m[2] < lo[2] - 0.05 || m[2] > hi[2] + 0.05)) continue
      q.translate(0, move[0], move[1]); done.add(q)
    }
  }
}
