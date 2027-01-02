// How a lofted car's body stands (Roblox only, tools/coachwork). Kegan, 2027-01-02: "Why do most cars
// look like this?": front fenders like balloons over a sunken hood, a nose pinched in ahead of its own
// wheels, no clean line down the side. Every body drawn with the exotics' bodyRing goes through here
// as its loft is made, so whatever is laid on it (lamps, vents, lines) follows:
//   - its fenders come down to just over the tyre, its hood up between them: one surface;
//   - its nose and tail stay wide past the wheels, then turn in;
//   - its side meets its top in one crisp line from end to end, everything over that smooth.
import type { Pt, Section } from './loft'

type Ring = Section & { ring?: true }
const ease = (t: number) => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t) }
const lerp = (a: number, b: number, t: number) => a + (b - a) * t

export const ringed = (s: Section): Section => Object.assign(s, { ring: true as const })

// The tyre's radius as coach.ts has it, near enough, and how high a fender must stand over the axle.
const TYRE = 0.118, OVER = 0.262

export function stance(keys: Section[], at: (z: number) => Section): Section[] {
  if (keys.length < 6 || !keys.every((k) => (k as Ring).ring)) return keys
  const zs = keys.map((k) => k.z), fz = Math.max(...zs), tz = Math.min(...zs), len = fz - tz
  if (len < 1 || Math.max(...keys.map((k) => k.pts[2][0])) < 0.3) return keys
  const wz = len * 0.33, down = zs[0] > zs[zs.length - 1]
  const wide = (z: number) => at(z).pts[2][0]
  const full = [wide(wz * 0.96), wide(-wz * 0.96)]
  const n = Math.max(keys.length, Math.round(len / 0.075))
  // (The drawing's own sections stay where the shape turns quickly: at its two ends.)
  const own = zs.filter((z) => z > wz + 0.06 || z < -wz - 0.06), even = Array.from({ length: n + 1 }, (_, i) => fz - (len * i) / n).filter((z) => own.every((o) => Math.abs(o - z) > 0.035) && z < fz - 0.01 && z > tz + 0.01)
  const list = [...new Set([...own, ...even, fz, tz])].sort((a, b) => (down ? b - a : a - b))
  return list.map((z) => {
    const p = at(z).pts
    const [W0, yb, ysh, yd, yc] = [p[2][0], p[1][1], p[3][1], p[5][1], p[7][1]]
    const front = z > 0, end = front ? fz : tz, q = (Math.abs(z) - wz) / Math.max(0.05, Math.abs(end) - wz)
    // Plan: as wide as at its axle until well past the tyre.
    let W = W0
    if (q > 0) { const F = full[front ? 0 : 1], k = front ? 0.5 : 0.4; W = Math.max(W0, lerp(W0, F * Math.sqrt(Math.max(0, 1 - 0.3 * Math.min(1, q) ** 3)), k)) }
    // (And no pinched waist between them.)
    else W = Math.max(W0, 0.972 * Math.min(...full))
    // Fender: no higher than the tyre or the hood asks for.
    // (And one line from there back to the door, never a dip between them.)
    const d = (Math.abs(z) - wz) / (TYRE * 1.5), arch = Math.abs(z) < wz ? OVER : lerp(0.2, OVER, Math.exp(-d * d))
    const cap = Math.max(arch, yc + 0.018)
    const low = Math.min(yd, cap + Math.max(0, yd - cap) * 0.12), top = q > 0 ? low : Math.max(low, Math.min(OVER - 0.002, yc + 0.034))
    // Hood: up to just under its fenders ahead of the axle and over it, its own by the windscreen.
    const near = ease((Math.abs(z) - wz + 0.17) / 0.14)
    const mid = Math.max(yc, lerp(yc, top - 0.012, near * (front ? 1 : 0.7)))
    const drop = Math.max(0.016, Math.min(0.03, (top - yb) * 0.16))
    const sh = Math.min(ysh, top - drop)
    const pts: Pt[] = [
      [0, yb], [W - 0.03, yb, true], [W, Math.min(yb + 0.025, sh - 0.004), true], [W - 0.003, sh], [W - 0.012, sh + 0.01, true],
      [W - 0.07, top], [Math.min(p[6][0], W - 0.1), lerp(mid, top, 0.35)], [0, mid],
    ]
    return { z, pts }
  })
}
