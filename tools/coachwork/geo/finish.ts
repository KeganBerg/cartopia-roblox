// The finish on the cars the workshop didn't draw (Roblox only, tools/coachwork): what the everyday
// bodies have, measured off each car's own skin so it follows whatever shape it is:
//   - its faint shut lines (a shade of the paint) turn black, so doors, hood and boot read;
//   - a crease pressed along its side from wheel to wheel;
//   - a shut line round its nose and tail over the bumpers;
//   - a fuel door on the rear quarter.
// Anything already drawn there wins: a line stops where it meets another piece.
import { BufferGeometry, Float32BufferAttribute } from 'three'
import type { Kit, Part } from './CarModel'
import { box3, tri } from './coach'
import { extras } from './extras'

type V3 = [number, number, number]
type Plan = { part: Part; g: BufferGeometry }[]
const PLANS: Record<string, Plan> = {}
// Sides with a blade of their own along them: no crease beside it.
const BLADED = new Set(['sunchaser'])
const BODY = new Set(['paint'])

// Rays along one axis (0 across the car, 2 along it) from outside: how far out the first thing in
// the way is, and whether that's bare paint.
function caster(k: Kit, axis: 0 | 2, bare = false) {
  const other = axis === 0 ? 2 : 0, size = 0.03
  const cells = new Map<number, { t: number[]; paint: boolean }[]>()
  for (const [part, list] of k.parts) {
    if (['dash', 'cabin', 'caliper', 'floor', 'helm', 'seat'].includes(part) || (part === 'stripe' && !bare)) continue
    for (const g of list) {
      const a = tri(g)
      for (let i = 0; i < a.length; i += 9) {
        const t = Array.from({ length: 9 }, (_, j) => a[i + j])
        const at = { t, paint: BODY.has(part) }
        const lo = Math.floor(Math.min(t[other], t[other + 3], t[other + 6]) / size), hi = Math.floor(Math.max(t[other], t[other + 3], t[other + 6]) / size)
        for (let c = lo; c <= hi; c++) { if (!cells.has(c)) cells.set(c, []); cells.get(c)!.push(at) }
      }
    }
  }
  return (dir: number, y: number, w: number) => {
    let best = -Infinity, paint = false
    for (const { t, paint: p } of cells.get(Math.floor(w / size)) ?? []) {
      const a = t[1], b = t[other]
      const d = (t[4] - a) * (t[other + 6] - b) - (t[7] - a) * (t[other + 3] - b)
      if (Math.abs(d) < 1e-12) continue
      const u = ((y - a) * (t[other + 6] - b) - (t[7] - a) * (w - b)) / d, v = ((t[4] - a) * (w - b) - (y - a) * (t[other + 3] - b)) / d
      if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue
      const at = dir * (t[axis] + (t[axis + 3] - t[axis]) * u + (t[axis + 6] - t[axis]) * v)
      if (at > best + 1e-6) { best = at; paint = p } else if (at > best - 1e-4 && !p) paint = false
    }
    return { at: best, paint }
  }
}

// A ribbon through rows of points, facing `out`.
function ribbon(rows: V3[][], out: V3) {
  const pos: number[] = [], idx: number[] = [], n = rows[0].length
  for (const r of rows) for (const p of r) pos.push(...p)
  const [p, q, r] = [rows[0][0], rows[0][n - 1], rows[rows.length - 1][0]]
  const u = q.map((x, i) => x - p[i]), v = r.map((x, i) => x - p[i])
  const flip = (u[1] * v[2] - u[2] * v[1]) * out[0] + (u[2] * v[0] - u[0] * v[2]) * out[1] + (u[0] * v[1] - u[1] * v[0]) * out[2] < 0
  for (let j = 0; j + 1 < rows.length; j++) for (let i = 0; i + 1 < n; i++) {
    const a = j * n + i, b = a + 1, c = a + n, d = c + 1
    if (flip) idx.push(a, c, b, b, c, d); else idx.push(a, b, c, b, d, c)
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  g.setIndex(idx)
  g.computeVertexNormals()
  return g.toNonIndexed() // (as the kit keeps its pieces)
}

// Unbroken runs of a list, at least `n` long.
function runs<T>(list: (T | null)[], n: number) {
  const out: T[][] = []
  let run: T[] = []
  for (const p of [...list, null]) if (p) run.push(p); else { if (run.length >= n) out.push(run); run = [] }
  return out
}

function plan(k: Kit, id: string, c: { r: number; wz: [number, number]; open: number }): Plan {
  const out: Plan = [], across = caster(k, 0), along = caster(k, 2)
  let z0 = -Infinity, z1 = Infinity
  for (const g of k.parts.get('paint') ?? []) { const b = box3(tri(g)); z0 = Math.max(z0, b.hi[2]); z1 = Math.min(z1, b.lo[2]) }
  const mid = (c.wz[0] + c.wz[1]) / 2
  // Where the body's side starts and stops, halfway between the wheels.
  let y0 = NaN, y1 = NaN
  const widest = across(1, c.r * 1.3, mid).at
  for (let y = 0.03; y < 0.5; y += 0.01) { const h = across(1, y, mid).at; if (h > widest - 0.045) { if (Number.isNaN(y0)) y0 = y; y1 = y } else if (!Number.isNaN(y0)) break }
  if (Number.isNaN(y0) || y1 - y0 < 0.08) return out

  // The crease: at whichever height the side is barest, on both sides alike.
  const a = c.wz[0] - c.open - 0.03, b = c.wz[1] + c.open + 0.03, n = Math.round((a - b) / 0.022)
  const D: [number, number][] = [[-0.017, -0.001], [-0.004, 0.0056], [0.0005, 0.0056], [0.004, -0.001]]
  let best: { y: number; got: V3[][][]; len: number } | null = null
  for (const t of [0.34, 0.4, 0.28, 0.46, 0.52]) {
    const y = y0 + (y1 - y0) * t
    const got: V3[][][] = []
    for (const sd of [1, -1]) {
      const line = Array.from({ length: n + 1 }, (_, i) => {
        const z = a - ((a - b) * i) / n
        const hit = [-0.024, ...D.map(([dy]) => dy), 0.012].map((dy) => across(sd, y + dy, z))
        if (hit.some((h) => !h.paint || h.at < 0.2) || Math.max(...hit.map((h) => h.at)) - Math.min(...hit.map((h) => h.at)) > 0.02) return null
        return D.map(([dy, o], j) => [sd * (hit[j + 1].at + o), y + dy, z] as V3)
      })
      // (No jumps along it either.)
      for (let i = 1; i < line.length; i++) if (line[i] && line[i - 1] && Math.abs(line[i]![1][0] - line[i - 1]![1][0]) > 0.012) line[i] = null
      got.push(...runs(line, 5).map((r) => r))
    }
    const len = got.reduce((s, r) => s + r.length, 0)
    if (!best || len > best.len * 1.15) best = { y, got, len }
  }
  if (best && best.len > n * 0.8 && !BLADED.has(id)) for (const r of best.got) out.push({ part: 'paint', g: ribbon(r, [Math.sign(r[0][0][0]), 0, 0]) })

  // The shut lines over the bumpers.
  for (const e of [1, -1]) {
    const end = e > 0 ? z0 : z1, far = Math.abs(end)
    let lo = NaN, hi = NaN
    for (let y = 0.03; y < 0.5; y += 0.008) { const h = along(e, y, 0.2).at; if (h > far - 0.09) { if (Number.isNaN(lo)) lo = y; hi = y } }
    if (Number.isNaN(lo) || hi - lo < 0.07) continue
    let top: { y: number; list: V3[][][]; len: number } | null = null
    for (const t of [0.45, 0.4, 0.5, 0.35, 0.56, 0.3]) {
      const y = lo + (hi - lo) * t, H = 0.0017, list: V3[][][] = []
      const face = Array.from({ length: 45 }, (_, i) => {
        const x = 0.44 - (0.88 * i) / 44, h = [-0.006, 0, 0.006].map((dy) => along(e, y + dy, x))
        if (h.some((q) => !q.paint || q.at < far - 0.12)) return null
        return [[x, y - H, e * (h[1].at + 0.0022)], [x, y + H, e * (h[1].at + 0.0022)]] as V3[]
      })
      for (let i = 1; i < face.length; i++) if (face[i] && face[i - 1] && Math.abs(face[i]![0][2] - face[i - 1]![0][2]) > 0.03) face[i] = null
      list.push(...runs(face, 7))
      const wheel = (e > 0 ? c.wz[0] : c.wz[1]) + e * (c.open * 1.06)
      for (const sd of [1, -1]) {
        const m = 14, from = end - e * 0.035
        if (e * (from - wheel) < 0.05) continue
        const side = Array.from({ length: m + 1 }, (_, i) => {
          const z = from + ((wheel - from) * i) / m, h = [-0.006, 0, 0.006].map((dy) => across(sd, y + dy, z))
          if (h.some((q) => !q.paint || q.at < 0.15)) return null
          return [[sd * (h[1].at + 0.0022), y - H, z], [sd * (h[1].at + 0.0022), y + H, z]] as V3[]
        })
        for (let i = 1; i < side.length; i++) if (side[i] && side[i - 1] && Math.abs(side[i]![0][0] - side[i - 1]![0][0]) > 0.04) side[i] = null
        list.push(...runs(side, 6))
      }
      const len = list.reduce((s, r) => s + r.length, 0)
      if (!top || len > top.len * 1.12) top = { y, list, len }
    }
    if (top && top.len > 26) for (const r of top.list) {
      const along_ = Math.abs(r[0][0][2] - r[r.length - 1][0][2]) > Math.abs(r[0][0][0] - r[r.length - 1][0][0])
      out.push({ part: 'black', g: ribbon(r, along_ ? [Math.sign(r[0][0][0]), 0, 0] : [0, 0, e]) })
    }
  }

  // A fuel door on the rear quarter, on the driver's far side, wherever there's bare flat paint for it.
  const over = caster(k, 0, true)
  spot: for (const y of [0.78, 0.7, 0.86, 0.62]) for (const dz of [0.02, 0.05, -0.02, 0.08]) {
    const yy = y0 + (y1 - y0) * y, z = c.wz[1] + c.open + 0.03 + dz, ring = Array.from({ length: 17 }, (_, i) => (Math.PI * 2 * i) / 16)
    const at = (rad: number, o: number) => ring.map((q) => { const h = over(-1, yy + Math.sin(q) * rad, z + Math.cos(q) * rad); return h.paint ? [-(h.at + o), yy + Math.sin(q) * rad, z + Math.cos(q) * rad] as V3 : null })
    const rows = [at(0.0232, 0.0008), at(0.0225, 0.0038), at(0, 0.0038), at(0.0192, 0.003), at(0.0182, 0.0075), at(0, 0.0078)]
    if (at(0.03, 0).some((p) => !p) || rows.some((r) => r.some((p) => !p))) continue
    const xs = at(0.03, 0).map((p) => p![0])
    if (Math.max(...xs) - Math.min(...xs) > 0.016) continue
    out.push({ part: 'black', g: ribbon(rows.slice(1, 3) as V3[][], [-1, 0, 0]) }, { part: 'paint', g: ribbon(rows.slice(4) as V3[][], [-1, 0, 0]) }, { part: 'paint', g: ribbon(rows.slice(3, 5) as V3[][], [-1, 0, 0]) })
    break spot
  }
  return out
}

// Shut lines drawn as slim strips of the paint's darker shade: in black.
function shutLines(k: Kit) {
  const dark = k.parts.get('dark')
  if (!dark) return
  const slim = (g: BufferGeometry) => {
    const { lo, hi } = box3(tri(g)), [w, h, l] = hi.map((x, i) => x - lo[i])
    const x = Math.abs((lo[0] + hi[0]) / 2)
    return (l < 0.045 && h > 0.07 && w < 0.07 && x > 0.18) || (w < 0.012 && l > 0.08 && h < 0.06) || (l < 0.012 && w > 0.12 && h < 0.03)
  }
  const [out, stay] = [dark.filter(slim), dark.filter((g) => !slim(g))]
  if (!out.length) return
  k.parts.set('black', [...(k.parts.get('black') ?? []), ...out])
  if (stay.length) k.parts.set('dark', stay); else k.parts.delete('dark')
}

// (Planned once, on the car as it stands without mods, so a mod never moves it.)
export function finish(k: Kit, id: string, c: { r: number; wz: [number, number]; open: number } | null) {
  shutLines(k)
  if (c) PLANS[id] ??= plan(k, id, c)
  extras(k, id)
  if (!c) return
  for (const { part, g } of PLANS[id]) k.parts.set(part, [...(k.parts.get(part) ?? []), g.clone()])
}
