// Which cars get their wheels put inside their bodies, and how (Roblox only, tools/coachwork).
import { Triangle, Vector3 } from 'three'
import { box3, coach, tri, type Fit } from './coach'
import { finish } from './finish'
import { TOPS } from './workshopSeat'

// Wheels out in the open by design: open-wheelers, hot rods, monster trucks, period cars with
// fenders of their own, tanks and rockets. Drawn as they were.
const OPEN_WHEELS = new Set(['monoposto', 'svc:transporter', 'svc:boxrig', 'svc:tuktuk', 'lancer', 'comet', 'orbita', 'firebolt', 'dunerunner', 'tusker', 'crusher', 'tomahawk', 'sunskate', 'paddle', 'phantom', 'motherlode', 'tidebreaker', 'hayloft', 'phantasm', 'silvercomet', 'svc:pickup55', 'svc:truck55', 'svc:fire34', 'cw_hotrod_n', 'cw_hotrod_f', 'cw_hotrod_l'])
// (The Skeleton Key's flat deck: smaller wheels, so its fenders hardly have to swell.)
// (The Wayfinder's nose falls away over its front tires: its wheels stand out as far as the rear ones.)
export const FITS: Record<string, Fit> = { skeletonkey: { r: 0.122 }, wayfinder: { track: [0.312, 0.318] } }

export function coachCar(k: Parameters<typeof coach>[0], id: string, own: { wz: number; r: number; tyre: number }) {
  if (OPEN_WHEELS.has(id)) { if (!TOPS[id]) finish(k, id, null); return null }
  // (The workshop's bodies, TOPS, are drawn round wheels already the right size.)
  const c = coach(k, id, own, { ...(TOPS[id] && { r: own.r, keep: true }), ...FITS[id] })
  if (!TOPS[id]) finish(k, id, c)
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
