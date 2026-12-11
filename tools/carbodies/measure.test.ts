// @vitest-environment jsdom
// Measures where bolt-on mods meet each redrawn car (tools/carbodies), off the drawing itself:
// its floor, the widest point of its sides at sill height, its ends, the hood, the rear deck
// and the roof where a roof bar's feet stand. measure.mjs copies this into a patched web
// checkout, runs it and writes tools/carbodies/frames.json, which apply.mjs bakes in.
import './testCanvas'
import { writeFileSync } from 'node:fs'
import { expect, it } from 'vitest'
import type { BufferGeometry } from 'three'
import { baseFrame, freshGeo } from './CarModel'
import { MODEL_BODIES } from './carBodies'

// Drawn with every slot filled, so the car's own spoiler, hood trim and kit pieces are left off
// and what's measured is the body a mod bolts onto.
const BARE = { spoiler: 'gtwing', hood: 'vented', kit: 'streetkit', exhaust: 'twintips' }
const SKIP = new Set(['glass', 'screen', 'caliper'])

type Tris = number[]
function trisOf(parts: Partial<Record<string, BufferGeometry>>, glass = false) {
  const out: Tris = []
  for (const [k, g] of Object.entries(parts)) {
    if (!g || (SKIP.has(k) && !(glass && k === 'glass'))) continue
    const p = (g.index ? g.toNonIndexed() : g).getAttribute('position').array
    for (let i = 0; i < p.length; i++) out.push(p[i])
  }
  return out
}
// Hits along axis c (0 x, 1 y, 2 z) through the point whose other two coords are u, v (in axis
// order); all of them, sorted.
function hits(t: Tris, c: number, u: number, v: number) {
  const [a, b] = [0, 1, 2].filter((i) => i !== c)
  const out: number[] = []
  for (let i = 0; i + 8 < t.length; i += 9) {
    const ax = t[i + a], ay = t[i + b], bx = t[i + 3 + a], by = t[i + 3 + b], cx = t[i + 6 + a], cy = t[i + 6 + b]
    const d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if (Math.abs(d) < 1e-12) continue
    const l1 = ((by - cy) * (u - cx) + (cx - bx) * (v - cy)) / d
    const l2 = ((cy - ay) * (u - cx) + (ax - cx) * (v - cy)) / d
    const l3 = 1 - l1 - l2
    if (l1 < -1e-7 || l2 < -1e-7 || l3 < -1e-7) continue
    out.push(l1 * t[i + c] + l2 * t[i + 3 + c] + l3 * t[i + 6 + c])
  }
  return out.sort((p, q) => p - q)
}
const r3 = (n: number) => Math.round(n * 1000) / 1000

it('measures every redrawn car', () => {
  const out: Record<string, Record<string, number>> = {}
  for (const [id, own] of Object.entries(MODEL_BODIES)) {
    const g = freshGeo(own.body, BARE, id)
    const t = trisOf(g.parts as Partial<Record<string, BufferGeometry>>)
    // A drawing can say where its hood, deck or roof is when the stock proportions guess wrong.
    const f = { ...baseFrame(own.body, id), ...own.hint }
    const top = (x: number, z: number) => hits(t, 1, x, z).at(-1) ?? -Infinity
    // Roof bars may stand on a glass canopy.
    const tg = trisOf(g.parts as Partial<Record<string, BufferGeometry>>, true)
    const roofTop = (x: number, z: number) => hits(tg, 1, x, z).at(-1) ?? -Infinity
    const bottom = (x: number, z: number) => hits(t, 1, x, z)[0] ?? Infinity
    // The sides at sill height, between the wheels: out to the widest point, but no further than
    // just past the narrowest (side pipes' hangers and skirts must reach the body all along).
    const widthAt = (y: number) => {
      const ws: number[] = []
      for (let i = -7; i <= 7; i++) ws.push(hits(t, 0, y, (i / 7) * f.len * 0.21).at(-1) ?? 0)
      return Math.min(Math.max(...ws), Math.min(...ws.filter((w) => w > 0)) + 0.012)
    }
    // The floor: the underside along the middle, between the axles, then out near the sills where
    // mud flaps and skirts hang (a rounded sill sits higher than the middle of the floor).
    const mid = Math.min(...[-0.2, 0, 0.2].map((z) => bottom(0, z * f.wz * 2)))
    const side0 = widthAt(mid + 0.03)
    const near = Math.min(...[-0.2, 0, 0.2].map((z) => bottom(side0 - 0.065, z * f.wz * 2)))
    const lift = Number.isFinite(near) ? Math.max(mid, Math.min(near, mid + 0.02)) : mid
    const side = widthAt(lift + 0.03)
    // The ends: furthest forward low on the nose, furthest back at exhaust height.
    const pipeY = lift + 0.06
    // (Off the middle, clear of the number plates.)
    const front = Math.max(...[lift + 0.025, lift + 0.05].flatMap((y) => [-0.15, 0.15].map((x) => hits(t, 2, x, y).at(-1) ?? -Infinity)))
    const rear = Math.min(...[-0.15, 0.15].map((x) => hits(t, 2, x, pipeY)[0] ?? Infinity))
    const m: Record<string, number> = { lift, side, bodyW: side * 2, front, rear, pipeY }
    // A nose that narrows ahead of the wheels: the lip is cut to its width and set under it.
    const nz = front - 0.03
    // (Measured up where canards bolt to its corners.)
    // (A low wedge nose doesn't reach that high: then its width as high up as it goes.)
    let nose = 0
    for (let dy = 0.12; dy >= 0.02 && !nose; dy -= 0.01) nose = hits(t, 0, lift + dy, nz).at(-1) ?? 0
    if (nose < side - 0.04) {
      m.nose = nose
      m.noseY = Math.min(bottom(0.1, nz), bottom(-0.1, nz))
    }
    // The hood where hood mods sit, the deck under a wing's posts, the roof under a roof bar's feet.
    const hz = f.hoodZ
    if (own.hint?.hoodTop === undefined) m.hoodTop = Math.min(...[-0.12, 0, 0.12].flatMap((x) => [-0.07, 0, 0.07].map((dz) => top(x * f.hs, Math.min(hz + dz * f.hs, front - 0.02)))).filter((y) => y > 0))
    const px = (f.postW ?? f.deckW) * 0.3
    if (own.hint?.deck === undefined) m.deck = Math.min(...[px, -px, px * 0.67, -px * 0.67].flatMap((x) => [-0.05, 0, 0.04].map((dz) => top(x, f.deckZ + dz))).filter((y) => y > 0))
    // The roof: the run of the top line within a little of its highest point (closed cars).
    if (own.body !== 'roadster' && !own.hint?.roofZ) {
      const zs = Array.from({ length: Math.round(f.len * 100) + 1 }, (_, i) => -f.len / 2 + i * 0.01)
      const ys = zs.map((z) => roofTop(0.06, z))
      const hi = ys.indexOf(Math.max(...ys))
      let a = hi, b = hi
      while (a > 0 && ys[a - 1] >= ys[hi] - 0.012) a--
      while (b < zs.length - 1 && ys[b + 1] >= ys[hi] - 0.012) b++
      m.roofZ = (zs[a] + zs[b]) / 2
      m.roofLen = Math.max(0.12, zs[b] - zs[a])
    }
    const rz = (m.roofZ ?? f.roofZ) + (m.roofLen ?? f.roofLen) * 0.32
    // (Raised a touch so the feet's soles stay clear of a thin roof panel's underside.)
    m.roof = Math.min(...[0, 0.32, -0.32].map((x) => roofTop(f.roofW * x, rz)).filter((y) => y > 0)) + 0.004
    if (process.env.FRAMES_DEBUG) console.log(id, JSON.stringify(m), f.roofZ, f.roofLen, f.roofW)
    for (const [k, v] of Object.entries(m)) {
      expect(Number.isFinite(v), `${id} ${k}`).toBe(true)
      m[k] = r3(v)
    }
    out[id] = { ...m, ...own.hint }
  }
  writeFileSync(process.env.FRAMES_OUT ?? 'frames.json', JSON.stringify(out, null, 1) + '\n')
}, 300_000)
