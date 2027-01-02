// Wheels that sit in the body (Roblox only, tools/coachwork/apply.mjs copies this file to the web
// game's src/scene/coach.ts). Kegan, 2026-12-28: the cars should look halfway between the game's
// and a set of realistic ones. What gave ours away as toys, whatever their body, was the wheels:
// big, stood out past the body's side, in front of a flat black half disc painted on it.
//
// This runs on every car's Kit once its body is drawn, before its cabin is furnished:
//   - its painted wells, lips and brakes come off;
//   - its wheels get a little smaller and narrower and move in until the body covers them;
//   - where a tyre still stood higher than the fender over it, the fender swells up to clear it
//     (everything lying on it goes with it);
//   - a round opening is cut through the body for each wheel, with a rolled edge, and a dark
//     tub behind it, so there's real depth round the tyre.
// COACH keeps where each car's wheels ended up, for CarModel's wheels and the garage's mods.

import { BufferGeometry, Float32BufferAttribute, SphereGeometry } from 'three'

type V3 = [number, number, number]
type Kit = { parts: Map<string, BufferGeometry[]>; add(part: string, geo: BufferGeometry, p?: V3, r?: V3, s?: V3): void }
export type Coach = { r: number; tyre: number; track: [number, number]; wz: [number, number]; open: number; nose: [number, number, number] }
// A wide fender edge a car asks for as it's drawn (geo/rares.ts flares).
export type Flare = { part: string; wide: number; bolts: boolean }

export const COACH: Record<string, Coach> = {}

// How round the opening is to the tyre. (Close: Kegan doesn't want dark gaps round the tyres.)
export const OPEN = 1.075
const SEG = 28

export type Fit = {
  r?: number // the wheel's radius (none: a little under the drawing's own)
  tyre?: number // the tyre's width
  track?: [number, number] // how far out each axle's wheels stand (none: just inside the body)
  lift?: boolean // false: fenders already clear the tyres
  lip?: string // the arch edge's part
  keep?: boolean // the fender lips and trim it was drawn with are right as they are
}

export const tri = (g: BufferGeometry) => g.getAttribute('position').array as ArrayLike<number>

// The widest the body reaches at (y, z) on one side: rays from outside, against the painted skin.
export function skin(k: Kit, parts: string[]) {
  const cells = new Map<number, number[][]>(), size = 0.03
  for (const p of parts) for (const g of k.parts.get(p) ?? []) {
    const a = tri(g)
    for (let i = 0; i < a.length; i += 9) {
      const t = Array.from({ length: 9 }, (_, j) => a[i + j])
      const z0 = Math.floor(Math.min(t[2], t[5], t[8]) / size), z1 = Math.floor(Math.max(t[2], t[5], t[8]) / size)
      for (let c = z0; c <= z1; c++) { if (!cells.has(c)) cells.set(c, []); cells.get(c)!.push(t) }
    }
  }
  return (sd: number, y: number, z: number) => {
    let best = -Infinity
    for (const t of cells.get(Math.floor(z / size)) ?? []) {
      const d = (t[4] - t[1]) * (t[8] - t[2]) - (t[7] - t[1]) * (t[5] - t[2])
      if (Math.abs(d) < 1e-12) continue
      const u = ((y - t[1]) * (t[8] - t[2]) - (t[7] - t[1]) * (z - t[2])) / d
      const v = ((t[4] - t[1]) * (z - t[2]) - (y - t[1]) * (t[5] - t[2])) / d
      if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue
      best = Math.max(best, sd * (t[0] + (t[3] - t[0]) * u + (t[6] - t[0]) * v))
    }
    return best
  }
}

export const box3 = (a: ArrayLike<number>) => {
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
  for (let i = 0; i < a.length; i++) { const c = i % 3; if (a[i] < lo[c]) lo[c] = a[i]; if (a[i] > hi[c]) hi[c] = a[i] }
  return { lo, hi }
}

// Is this shape the painted well, the lip or the brake of the wheel at (r, z)?
function ofWheel(part: string, a: ArrayLike<number>, r: number, zz: number) {
  const { lo, hi } = box3(a)
  if (part === 'caliper') return true
  if (lo[0] * hi[0] <= 0 || hi[0] - lo[0] > r * 1.1) return false
  const span = Math.max(hi[2] - lo[2], hi[1] - lo[1])
  if (span < r * 0.45) return false
  let far = 0, near = Infinity
  for (let i = 0; i < a.length; i += 3) { const d = Math.hypot(a[i + 1] - r, a[i + 2] - zz); far = Math.max(far, d); near = Math.min(near, d) }
  if (part === 'dash') return far < r && Math.max(-lo[0], hi[0]) > 0.18
  return far < r * 1.5 && (near < r * 0.4 || near > r * 0.9) && lo[2] < zz + r * 0.5 && hi[2] > zz - r * 0.5
}

// Is it a band of the car's own round that wheel (a fender's lip, a flare, a trim line)? How far in
// and out from the axle it lies, and across which part of x; null if it isn't one.
function ringOf(a: ArrayLike<number>, r: number, zz: number) {
  const { lo, hi } = box3(a)
  if (lo[0] * hi[0] <= 0 || Math.max(-lo[0], hi[0]) < 0.2) return null
  let far = 0, near = Infinity
  const seen = new Set<number>()
  for (let i = 0; i < a.length; i += 3) {
    const y = a[i + 1] - r, z = a[i + 2] - zz, d = Math.hypot(y, z)
    far = Math.max(far, d); near = Math.min(near, d)
    if (y > 0) seen.add(Math.floor((Math.atan2(y, z) / Math.PI) * 8))
  }
  return near > r * 0.68 && far < r * 2 && seen.size >= 6 ? { near, far, x0: lo[0], x1: hi[0] } : null
}

const ease = (t: number) => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t) }

type Cut = { zz: number; sd: number; r: number; R: number; xin: number }

// Everything of a triangle list outside the wheel's opening: a half round over the axle running
// straight down below it, from xin outward.
function cutOut(g: BufferGeometry, cuts: Cut[]) {
  const names = ['position', ...Object.keys(g.attributes).filter((n) => n !== 'position')]
  const at = names.map((n) => g.getAttribute(n))
  const count = at[0].count
  const planes = cuts.map((c) => {
    // n . (x, y, z) <= d is inside.
    const list: [number, number, number, number][] = [[-c.sd, 0, 0, -c.xin]]
    for (let i = 0; i < SEG; i++) {
      const a = (Math.PI * (i + 0.5)) / SEG, ny = Math.sin(a), nz = Math.cos(a)
      list.push([0, ny, nz, c.R * Math.cos(Math.PI / SEG / 2) + ny * c.r + nz * c.zz])
    }
    list.push([0, 0, 1, c.zz + c.R], [0, 0, -1, -(c.zz - c.R)])
    return list
  })
  // (Most pieces are clear of every arch: seen from their corners alone.)
  const P = at[0].array
  let near = false
  for (let i = 0; i < count * 3 && !near; i += 9) for (const c of cuts) {
    if (!(Math.max(P[i] * c.sd, P[i + 3] * c.sd, P[i + 6] * c.sd) <= c.xin || Math.min(P[i + 2], P[i + 5], P[i + 8]) >= c.zz + c.R || Math.max(P[i + 2], P[i + 5], P[i + 8]) <= c.zz - c.R || Math.min(P[i + 1], P[i + 4], P[i + 7]) >= c.r + c.R)) { near = true; break }
  }
  if (!near) return g
  let polys: number[][][] = [], changed = false
  const keep: number[][][] = []
  for (let t = 0; t < count; t += 3) {
    const v = [0, 1, 2].map((j) => { const o: number[] = []; for (const q of at) for (let c = 0, m = q.itemSize; c < m; c++) o.push(q.array[(t + j) * m + c]); return o })
    polys = [v]
    cuts.forEach((c, n) => {
      const zs = v.map((p) => p[2]), xs = v.map((p) => p[0] * c.sd), ys = v.map((p) => p[1])
      if (Math.max(...xs) <= c.xin || Math.min(...zs) >= c.zz + c.R || Math.max(...zs) <= c.zz - c.R || Math.min(...ys) >= c.r + c.R) return
      const next: number[][][] = []
      for (const poly of polys) {
        let inside = poly
        const out: number[][][] = []
        for (const [a, b, d, e] of planes[n]) {
          const f = inside.map((p) => a * p[0] + b * p[1] + d * p[2] - e)
          if (f.every((x) => x >= -1e-7)) { out.push(inside); inside = []; break }
          if (f.every((x) => x <= 1e-7)) continue
          const I: number[][] = [], O: number[][] = []
          inside.forEach((p, i) => {
            const j = (i + 1) % inside.length, q = inside[j]
            if (f[i] <= 0) I.push(p)
            if (f[i] >= 0) O.push(p)
            if ((f[i] < 0 && f[j] > 0) || (f[i] > 0 && f[j] < 0)) {
              const s = f[i] / (f[i] - f[j]), m = p.map((x, h) => x + (q[h] - x) * s)
              I.push(m); O.push(m)
            }
          })
          if (O.length > 2) out.push(O)
          inside = I
          if (inside.length < 3) { inside = []; break }
        }
        if (inside.length) { changed = true; next.push(...out) } else next.push(poly)
      }
      polys = next
    })
    keep.push(...polys)
  }
  if (!changed) return g
  const out = new BufferGeometry(), data: number[][] = names.map(() => [])
  for (const p of keep) for (let i = 1; i + 1 < p.length; i++) for (const v of [p[0], p[i], p[i + 1]]) {
    let off = 0
    at.forEach((q, n) => { for (let c = 0; c < q.itemSize; c++) data[n].push(v[off + c]); off += q.itemSize })
  }
  names.forEach((n, i) => out.setAttribute(n, new Float32BufferAttribute(data[i], at[i].itemSize)))
  g.dispose()
  return out
}

// A strip between two lines of points (the same number each), its faces turned towards `to`.
function band(a: V3[], b: V3[], to: (p: V3) => V3) {
  const pos: number[] = []
  const face = (p: V3, q: V3, r: V3) => {
    const n = [(q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1]), (q[2] - p[2]) * (r[0] - p[0]) - (q[0] - p[0]) * (r[2] - p[2]), (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])]
    const d = to(p)
    pos.push(...p, ...(n[0] * d[0] + n[1] * d[1] + n[2] * d[2] >= 0 ? [...q, ...r] : [...r, ...q]))
  }
  for (let i = 0; i + 1 < a.length; i++) { face(a[i], a[i + 1], b[i + 1]); face(a[i], b[i + 1], b[i]) }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  g.computeVertexNormals()
  return g
}

// The nose's underside, 3 cm back from its tip: half its width and its height (as CarMods.tsx's
// BODY_SIDE has them for the bodies measured by hand), and how far forward it's still that wide, so
// a kit's front blade fits under it.
function noseOf(k: Kit, side: (sd: number, y: number, z: number) => number): [number, number, number] {
  let front = -Infinity
  for (const g of k.parts.get('paint') ?? []) { const a = tri(g); for (let i = 0; i < a.length; i += 3) if (Math.abs(a[i]) < 0.15 && a[i + 1] < 0.4) front = Math.max(front, a[i + 2]) }
  for (let y = 0.03; y < 0.35; y += 0.004) {
    const w = Math.min(side(1, y, front - 0.03), side(-1, y, front - 0.03))
    if (!(w > 0.1)) continue
    const half = w * 0.96
    let z = front
    while (z > front - 0.2 && !(Math.max(side(1, y + 0.012, z), side(1, y + 0.03, z), side(1, y + 0.05, z)) > half - 0.03)) z -= 0.004
    return [half, y, z]
  }
  return [0, 0, 0]
}

// How high the paint stands at a place seen from above, as it is now.
export function tops(k: Kit, only: (g: BufferGeometry) => boolean = () => true, part = 'paint') {
  const cells = new Map<number, number[][]>(), size = 0.04, at = (x: number, z: number) => Math.floor(x / size) * 4096 + Math.floor(z / size)
  for (const g of k.parts.get(part) ?? []) if (only(g)) {
    const a = tri(g)
    for (let i = 0; i < a.length; i += 9) {
      const t = Array.from({ length: 9 }, (_, j) => a[i + j])
      const [x0, x1] = [Math.min(t[0], t[3], t[6]), Math.max(t[0], t[3], t[6])], [z0, z1] = [Math.min(t[2], t[5], t[8]), Math.max(t[2], t[5], t[8])]
      for (let x = Math.floor(x0 / size); x <= Math.floor(x1 / size); x++) for (let z = Math.floor(z0 / size); z <= Math.floor(z1 / size); z++) {
        const key = x * 4096 + z
        cells.get(key)?.push(t) ?? cells.set(key, [t])
      }
    }
  }
  return (x: number, z: number) => {
    let top = -Infinity
    for (const t of cells.get(at(x, z)) ?? []) {
      const d = (t[3] - t[0]) * (t[8] - t[2]) - (t[6] - t[0]) * (t[5] - t[2])
      if (Math.abs(d) < 1e-12) continue
      const u = ((x - t[0]) * (t[8] - t[2]) - (t[6] - t[0]) * (z - t[2])) / d, v = ((t[3] - t[0]) * (z - t[2]) - (x - t[0]) * (t[5] - t[2])) / d
      if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue
      top = Math.max(top, t[1] + (t[4] - t[1]) * u + (t[7] - t[1]) * v)
    }
    return top
  }
}

// The pieces lying on top of the paint (every corner within 2.5 cm of it), or set into it on one side
// of the car (a headlamp and its socket: within 7 cm), and how far off it each corner is. Returns what
// lays them on the paint as it is by then.
function lying(k: Kit) {
  // (Small ones in the paint itself lie on the body's big panels.)
  const small = new Set((k.parts.get('paint') ?? []).filter((g) => { const { lo, hi } = box3(tri(g)); return Math.max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) < 0.16 }))
  const panel = (g: BufferGeometry) => !small.has(g)
  const was = tops(k), body = tops(k, panel), pieces: { g: BufferGeometry; off: number[] }[] = []
  for (const [part, list] of k.parts) if (!['glass', 'dash', 'cabin', 'floor', 'helm', 'seat'].includes(part)) for (const g of list) {
    if (part === 'paint' && !small.has(g)) continue
    const a = tri(g), off: number[] = [], on = part === 'paint' ? body : was, { lo, hi } = box3(a)
    const set = part !== 'paint' && (lo[0] > 0.02 || hi[0] < -0.02) && Math.max(hi[0] - lo[0], hi[2] - lo[2]) < 0.3 && hi[1] - lo[1] < 0.12
    const [low, high] = set ? [-0.07, 0.05] : [-0.012, 0.025]
    for (let i = 0; i < a.length; i += 3) {
      const d = a[i + 1] - on(a[i], a[i + 2])
      if (!(d > low && d < high)) break
      off.push(d)
    }
    if (off.length === a.length / 3) pieces.push({ g, off })
  }
  return () => {
    const lay = (now: ReturnType<typeof tops>, paint: boolean) => {
      for (const { g, off } of pieces) if (small.has(g) === paint) {
        const pos = g.getAttribute('position'), a = pos.array as Float32Array
        off.forEach((d, n) => { const y = now(a[n * 3], a[n * 3 + 2]); if (Number.isFinite(y)) a[n * 3 + 1] = y + d })
        pos.needsUpdate = true
      }
    }
    lay(tops(k, panel), true)
    lay(tops(k), false)
  }
}

// Round `id`'s wheels. wz, r, tyre: the drawing's own axle, wheel radius and tyre width.
export function coach(k: Kit, id: string, own: { wz: number; r: number; tyre: number }, fit: Fit = {}) {
  const r0 = own.r
  const r = fit.r ?? r0 * 0.93
  const tyre = fit.tyre ?? Math.min(own.tyre, r * 0.86)
  const wz = [own.wz, -own.wz]
  const R = r * OPEN
  for (const part of ['black', 'dark', 'chrome', 'paint', 'dash', 'caliper']) {
    const list = k.parts.get(part)
    if (!list) continue
    k.parts.set(part, list.filter((g) => ![own.wz, -own.wz].some((z) => ofWheel(part, tri(g), r0, z))))
    if (!k.parts.get(part)!.length) k.parts.delete(part)
  }
  // Fender lips, flares and trim lines drawn round the old wheels go too, with the bolts and drips
  // on them. A coloured one comes back as a line round the new opening.
  let trim: string | null = null
  if (!fit.keep) for (const z of wz) {
    const rings: NonNullable<ReturnType<typeof ringOf>>[] = []
    for (const [part, list] of k.parts) k.parts.set(part, list.filter((g) => {
      const ring = ringOf(tri(g), r0, z)
      if (!ring) return true
      rings.push(ring)
      if (!['paint', 'black', 'dark'].includes(part)) trim = part
      return false
    }))
    // (And the ones drawn as a row of short pieces.)
    for (const [part, list] of k.parts) if (part !== 'paint') for (const sd of [-1, 1]) {
      const bits = list.flatMap((g) => {
        const a = tri(g), { lo, hi } = box3(a)
        if (Math.max(hi[1] - lo[1], hi[2] - lo[2]) > r0 * 0.9) return []
        let far = 0, near = Infinity
        for (let i = 0; i < a.length; i += 3) { const d = Math.hypot(a[i + 1] - r0, a[i + 2] - z); far = Math.max(far, d); near = Math.min(near, d) }
        const x = ((lo[0] + hi[0]) / 2) * sd, y = (lo[1] + hi[1]) / 2 - r0
        return near > r0 * 0.85 && far < r0 * 1.7 && x > 0.2 && y > -0.02 ? [{ g, near, far, x0: lo[0], x1: hi[0], x, at: Math.floor((Math.atan2(Math.max(y, 0), (lo[2] + hi[2]) / 2 - z) / Math.PI) * 7.99) }] : []
      }).sort((p, q) => p.x - q.x)
      for (let i = 0; i < bits.length; i++) {
        const row = bits.filter((b) => b.x >= bits[i].x && b.x < bits[i].x + 0.03)
        if (row.length < 7 || new Set(row.map((b) => b.at)).size < 7) continue
        const gone = new Set(row.map((b) => b.g))
        k.parts.set(part, k.parts.get(part)!.filter((g) => !gone.has(g)))
        rings.push(...row)
        if (!['black', 'dark'].includes(part)) trim = part
        break
      }
    }
    if (rings.length) for (const [part, list] of k.parts) k.parts.set(part, list.filter((g) => {
      const a = tri(g), { lo, hi } = box3(a)
      // (The ring's own underside, drawn apart: all of it within the ring.)
      const within = (q: (typeof rings)[number]) => {
        for (let i = 0; i < a.length; i += 3) { const d = Math.hypot(a[i + 1] - r0, a[i + 2] - z); if (d < q.near - 0.012 || d > q.far + 0.004 || a[i] < q.x0 - 0.004 || a[i] > q.x1 + 0.004) return false }
        return true
      }
      if (rings.some(within)) return false
      if (hi[0] - lo[0] > 0.05 || hi[1] - lo[1] > 0.05 || hi[2] - lo[2] > 0.05) return true
      const d = Math.hypot((lo[1] + hi[1]) / 2 - r0, (lo[2] + hi[2]) / 2 - z), x = (lo[0] + hi[0]) / 2
      return !rings.some((q) => d > q.near - 0.01 && d < q.far + 0.01 && x > q.x0 - 0.02 && x < q.x1 + 0.02)
    }))
  }
  for (const [part, list] of k.parts) if (!list.length) k.parts.delete(part)
  // Where the wheels go: just inside the narrowest the body gets round the top of the tyre.
  let side = skin(k, ['paint'])
  // (A car's wheels stay where they are when a mod takes something of its body away.)
  const track = COACH[id]?.track ?? wz.map((zz, n) => {
    if (fit.track) return fit.track[n]
    const wide: number[] = []
    for (const [dz, y] of [[0, 1.75], [0.55, 1.5], [-0.55, 1.5], [0.8, 1.05], [-0.8, 1.05], [0.2, 1.75], [-0.2, 1.75]]) {
      const w = Math.min(side(1, y * r, zz + dz * r), side(-1, y * r, zz + dz * r))
      if (w > 0.12) wide.push(w)
    }
    // (A low fender's crown can be under the highest of those: the hood there says nothing of its side.)
    const x = Math.min(...wide.filter((w) => w > Math.max(...wide) - 0.075))
    return (Number.isFinite(x) ? x : own.r * 2.5) - tyre / 2 - 0.007
  }) as [number, number]
  // How high the paint stands at a place seen from above.
  const over = (x: number, zz: number) => {
    let top = -Infinity
    for (const g of k.parts.get('paint') ?? []) {
      const a = tri(g)
      for (let i = 0; i < a.length; i += 9) {
        const X = [a[i], a[i + 3], a[i + 6]], Y = [a[i + 1], a[i + 4], a[i + 7]], Z = [a[i + 2], a[i + 5], a[i + 8]]
        const d = (X[1] - X[0]) * (Z[2] - Z[0]) - (X[2] - X[0]) * (Z[1] - Z[0])
        if (Math.abs(d) < 1e-12) continue
        const u = ((x - X[0]) * (Z[2] - Z[0]) - (X[2] - X[0]) * (zz - Z[0])) / d, v = ((X[1] - X[0]) * (zz - Z[0]) - (x - X[0]) * (Z[1] - Z[0])) / d
        if (u < 0 || v < 0 || u + v > 1) continue
        top = Math.max(top, Y[0] + (Y[1] - Y[0]) * u + (Y[2] - Y[0]) * v)
      }
    }
    return top
  }
  // The cabin's glass: its foot and its top.
  let belt = Infinity, roof = Infinity, cab = [0, 0]
  for (const g of k.parts.get('glass') ?? []) {
    const { lo, hi } = box3(tri(g))
    if (hi[0] - lo[0] < 0.2 || hi[2] - lo[2] < 0.12 || (roof < Infinity && hi[1] <= roof)) continue
    belt = lo[1]; roof = hi[1]; cab = [lo[2] - 0.02, hi[2] + 0.02]
  }
  // Fenders up over the tyres.
  // (What lies on the paint, strips, vents and shut lines, is laid on it again afterwards: a flat piece
  // moved corner by corner would sink into the swell or stand off it.)
  const laid = fit.lift !== false ? lying(k) : null
  // (And the body under a low back glass stays under it.)
  const glass = tops(k, undefined, 'glass')
  if (fit.lift !== false) wz.forEach((zz, n) => {
    // (The lowest the paint gets over the whole of the tyre, inside edge to out.)
    const top = Math.min(...[-0.52, -0.2, 0.18].map((at) => over(track[n] + tyre * at, zz)))
    let need = r + R + 0.03 - top
    if (!Number.isFinite(top) || need > r) return
    // (And ahead of the axle and behind it, where a hood falling away would leave a hole over the tub.)
    const most = Math.max(need, 0) + 0.04
    for (const dz of [-0.75, -0.55, -0.3, 0.3, 0.55, 0.75]) for (const at of [-0.58, -0.3]) {
      const y = over(track[n] + tyre * at, zz + dz * r), f = Math.exp(-((dz / 1.55) ** 2)) * ease((y - r) / (top - r - 0.01))
      if (f > 0.3) need = Math.max(need, Math.min(most, (r + Math.sqrt(R * R - (dz * r) ** 2) + 0.012 - y) / f))
    }
    if (!(need > 0)) return
    // (The cabin over them stays as it was drawn, or a wheel close by would bend its roof: nothing moves
    // from halfway up the glass, and a small piece moves whole, from where it stands. What stands on
    // one fender, ahead of the cabin or behind it, goes up with it.)
    const from = Math.max(belt, top + 0.004), stays = (y: number, z: number) => {
      // (Ahead of the cabin and behind it there's no roof to bend: a low car's fenders stand higher than its glass's foot.)
      const clear = ease(Math.max(cab[0] - z, z - cab[1]) / 0.07)
      return 1 - (1 - clear) * ease((y - from) / Math.max(0.02, (roof - from) * 0.5))
    }
    for (const [part, list] of k.parts) for (const g of list) {
      const pos = g.getAttribute('position'), a = pos.array as Float32Array
      const { lo, hi } = box3(a), alone = (lo[0] > 0.02 || hi[0] < -0.02) && (hi[2] < cab[0] || lo[2] > cab[1])
      const foot = alone ? 1 : part !== 'paint' && hi[1] - lo[1] < 0.1 ? stays(lo[1], (lo[2] + hi[2]) / 2) : null
      let moved = false
      for (let i = 0; i < a.length; i += 3) {
        const q = (a[i + 2] - zz) / (r * 1.55), f = Math.exp(-q * q)
        if (f < 0.01) continue
        const w = f * ease((Math.abs(a[i]) - (track[n] - tyre * 2.1)) / (tyre * 1.4)) * ease((a[i + 1] - r) / (top - r - 0.01)) * (foot ?? stays(a[i + 1], a[i + 2]))
        if (!(w > 0.001)) continue // (no number at all on a car without glass over it)
        const lid = part === 'paint' ? glass(a[i], a[i + 2]) - 0.008 : Infinity
        a[i + 1] = Math.max(a[i + 1], Math.min(a[i + 1] + need * w, a[i + 1] < lid + 0.008 ? lid : Infinity))
        moved = true
      }
      if (moved) { pos.needsUpdate = true }
    }
  })
  laid?.()
  side = skin(k, ['paint'])
  const cuts: Cut[] = wz.flatMap((zz, n) => [-1, 1].map((sd) => ({ zz, sd, r, R, xin: track[n] - tyre / 2 - 0.012 })))
  for (const [part, list] of k.parts) if (!['dash', 'cabin', 'caliper', 'floor', 'helm', 'seat'].includes(part)) k.parts.set(part, list.map((g) => cutOut(g, cuts)))
  // The opening's edge, turned in, and the tub behind it.
  for (const c of cuts) {
    const line: { y: number; z: number; x: number }[] = []
    for (let i = 0; i <= SEG; i++) {
      const a = (Math.PI * i) / SEG
      line.push({ y: c.r + Math.sin(a) * R, z: c.zz + Math.cos(a) * R, x: NaN })
    }
    // Down below the axle as far as the body goes.
    const drop = (z: number) => { let y = c.r; while (y > 0.02 && side(c.sd, y - 0.01, z + Math.sign(z - c.zz) * 0.004) > c.xin) y -= 0.01; return y }
    const f = drop(c.zz + R), b = drop(c.zz - R)
    if (f < c.r - 0.005) line.unshift({ y: f, z: c.zz + R, x: NaN })
    if (b < c.r - 0.005) line.push({ y: b, z: c.zz - R, x: NaN })
    for (const p of line) {
      const out = 0.004, dy = Math.max(0, p.y - c.r), dz = p.z - c.zz, l = Math.hypot(dy, dz) || 1
      p.x = side(c.sd, p.y + (dy / l) * out, p.z + (dz / l) * out)
    }
    const ok = line.filter((p) => p.x > c.xin + 0.01)
    if (ok.length < 4) continue
    const inward = (p: V3): V3 => [0, c.r - p[1], c.zz - p[2]]
    const at = (p: { y: number; z: number }, x: number, m = 1): V3 => [c.sd * x, p.y > c.r ? c.r + (p.y - c.r) * m : p.y, c.zz + (p.z - c.zz) * m]
    k.add(fit.lip ?? 'paint', band(ok.map((p) => at(p, p.x + 0.0005, 1.004)), ok.map((p) => at(p, p.x - 0.014, 0.992)), inward))
    // The arch's own edge, pressed out from the skin: a slim one in the body's paint (or the color of
    // the trim that was there), or the wide one a car asks for (its `flare`).
    const flare = (k as { flare?: Flare }).flare
    const part = flare?.part ?? trim ?? 'paint', out = flare?.wide ?? (trim ? 0.006 : 0.0048), wide = flare ? 0.17 : trim ? 0.06 : 0.05
    const sideOut = (p: { y: number; z: number }, m: number) => side(c.sd, p.y > c.r ? c.r + (p.y - c.r) * m : p.y, c.zz + (p.z - c.zz) * m)
    // (A place the skin has turned in under, by the hood's top, keeps to its neighbor's.)
    const rim = ok.map((p) => { const o = sideOut(p, 1 + wide); return { p, x: Math.max(p.x, sideOut(p, 1 + wide * 0.5) || 0), e: o > p.x - 0.03 ? o : p.x - 0.03 } })
    const rows = ([[-0.012, 1.0, 0], [out * 0.75, 1.0, 0], [out, 1 + wide * 0.18, 0], [out * 0.92, 1 + wide * 0.62, 0], [out * 0.45, 1 + wide * 0.88, 0.5], [-0.002, 1 + wide, 1]] as const)
      .map(([o, m, t]) => rim.map(({ p, x, e }) => at(p, x + (e - x) * t + o, m)))
    k.add(part, band(rows[0], rows[1], inward))
    for (let j = 1; j + 1 < rows.length; j++) k.add(part, band(rows[j], rows[j + 1], j < 3 ? () => [c.sd, 0, 0] : (p) => [c.sd * 0.6, Math.max(0, p[1] - c.r), p[2] - c.zz]))
    if (flare?.bolts) for (const u of [0.14, 0.3, 0.44, 0.56, 0.7, 0.86]) k.add('chrome', new SphereGeometry(0.005, 8, 6), rows[3][Math.round(u * (rim.length - 1))])
    k.add('black', band(ok.map((p) => at(p, p.x - 0.013, 0.994)), ok.map((p) => at(p, c.xin, 0.994)), inward))
    // (Where the hood beside a high fender lies lower than the opening, the fender's own hump over the tub.)
    if (ok.some((p) => p.y > c.r && [0.004, 0.03, 0.06].some((d) => c.xin + d < p.x && over(c.sd * (c.xin + d), p.z) < p.y))) {
      const outward = (p: V3): V3 => [0, p[1] - c.r, p[2] - c.zz], in3 = c.xin - 0.004
      const crown = ok.filter((p) => p.y >= c.r)
      k.add('paint', band(crown.map((p) => at(p, p.x - 0.006, 1.02)), crown.map((p) => at(p, in3, 1.02)), outward))
      k.add('paint', band(crown.map((p) => at(p, in3, 1.02)), crown.map((p) => at(p, in3, 0.6)), () => [-c.sd, 0, 0]))
    }
    const wall = line.map((p) => at({ y: Math.max(p.y, Math.min(f, b)), z: p.z }, c.xin, 1))
    k.add('black', band(wall, wall.map((): V3 => [c.sd * c.xin, c.r * 0.75, c.zz]), () => [c.sd, 0, 0]))
  }
  if (!COACH[id]) COACH[id] = { r, tyre, track, wz: [wz[0], wz[1]], open: R, nose: noseOf(k, side) }
  return COACH[id]
}

// The floor of the finished car's nose, bumper and all, where a kit's front lip bolts on: half its
// width, its height and its tip. (noseOf's, of the bare body, where there's nothing low enough.)
const NOSES: Record<string, [number, number, number]> = {}
function floorOf(id: string, parts: Partial<Record<string, BufferGeometry>>): [number, number, number] {
  if (NOSES[id]) return NOSES[id]
  const tris: number[][] = []
  let front = -Infinity
  for (const part of ['paint', 'black', 'dark', 'stripe', 'chrome']) {
    const g = parts[part]
    if (!g) continue
    const a = tri(g)
    for (let i = 0; i < a.length; i += 9) {
      const t = Array.from({ length: 9 }, (_, j) => a[i + j])
      if (Math.max(t[2], t[5], t[8]) < 0.35 || Math.min(t[1], t[4], t[7]) > 0.35) continue
      tris.push(t)
      for (const j of [0, 3, 6]) if (Math.abs(t[j]) < 0.15 && t[j + 1] < 0.2) front = Math.max(front, t[j + 2])
    }
  }
  // How high the lowest thing over (x, z) is.
  const over = (x: number, z: number) => {
    let y = Infinity
    for (const t of tris) {
      const d = (t[3] - t[0]) * (t[8] - t[2]) - (t[6] - t[0]) * (t[5] - t[2])
      if (Math.abs(d) < 1e-12) continue
      const s = ((x - t[0]) * (t[8] - t[2]) - (t[6] - t[0]) * (z - t[2])) / d
      const r = ((t[3] - t[0]) * (z - t[2]) - (x - t[0]) * (t[5] - t[2])) / d
      if (s >= -1e-6 && r >= -1e-6 && s + r <= 1 + 1e-6) y = Math.min(y, t[1] + s * (t[4] - t[1]) + r * (t[7] - t[1]))
    }
    return y
  }
  const col = (x: number) => Math.min(...[0.025, 0.04, 0.055].map((d) => Math.min(over(x, front - d), over(-x, front - d))))
  const mid = Math.min(col(0.02), col(0.06), col(0.1))
  let half = 0, top = 0
  for (let x = 0.02; x < 0.6; x += 0.01) {
    const y = col(x)
    if (y > mid + 0.03) { if (x > 0.12) break; continue }
    half = x
    top = Math.max(top, y)
  }
  return (NOSES[id] = half > 0.1 && mid < 0.25 ? [half, top - 0.022, front - 0.005] : COACH[id].nose)
}

// A mod's frame (CarMods) with the car's wheels and nose where they really are.
export function coached<F extends { wheel: number; wx: number; bodyW: number; nose?: number; noseY?: number; front: number }>(f: F, id: string, parts?: Partial<Record<string, BufferGeometry>>): F {
  const c = COACH[id]
  if (!c) return f
  const [nose, noseY, front] = parts ? floorOf(id, parts) : c.nose
  return { ...f, wheel: c.r, wx: Math.max(...c.track), ...(nose > 0 && { nose, noseY, front }) }
}

// How far out the finished body's flank is at (y, z), or 0 where there's none.
const FLANKS: Record<string, (sd: number, y: number, z: number) => number> = {}
function flankOf(id: string, parts: Partial<Record<string, BufferGeometry>>) {
  if (FLANKS[id]) return FLANKS[id]
  const rows = new Map<number, number[][]>()
  const STEP = 0.05
  const a = parts.paint ? tri(parts.paint) : []
  for (let i = 0; i < a.length; i += 9) {
    const t = Array.from({ length: 9 }, (_, j) => a[i + j])
    if (Math.max(...[0, 3, 6].map((j) => Math.abs(t[j]))) < 0.12) continue
    for (let q = Math.floor(Math.min(t[2], t[5], t[8]) / STEP); q <= Math.floor(Math.max(t[2], t[5], t[8]) / STEP); q++) rows.get(q)?.push(t) ?? rows.set(q, [t])
  }
  return (FLANKS[id] = (sd, y, z) => {
    let x = 0
    for (const t of rows.get(Math.floor(z / STEP)) ?? []) {
      const d = (t[4] - t[1]) * (t[8] - t[2]) - (t[7] - t[1]) * (t[5] - t[2])
      if (Math.abs(d) < 1e-12) continue
      const s = ((y - t[1]) * (t[8] - t[2]) - (t[7] - t[1]) * (z - t[2])) / d
      const r = ((t[4] - t[1]) * (z - t[2]) - (y - t[1]) * (t[5] - t[2])) / d
      if (s >= -1e-6 && r >= -1e-6 && s + r <= 1 + 1e-6) x = Math.max(x, sd * (t[0] + s * (t[3] - t[0]) + r * (t[6] - t[0])))
    }
    return x
  })
}

// The Widebody and Box Flares kits' arches on a body with its wheels inside it: bolted onto its
// flank round each opening and following it, round and smooth or square and faceted. paint and
// bolts to draw, how far out from the middle they reach, and how far from the axle; or null where
// the wheels stand outside the body (the kits' own free-standing arches fit those).
type Flares = { paint: BufferGeometry; bolts: [number, number, number][]; out: number; reach: number }
const FLARES: Record<string, Flares | null> = {}
export const flares = (id: string, parts: Partial<Record<string, BufferGeometry>>, square: boolean): Flares | null => (FLARES[id + square] === undefined ? (FLARES[id + square] = drawFlares(id, parts, square)) : FLARES[id + square])
function drawFlares(id: string, parts: Partial<Record<string, BufferGeometry>>, square: boolean): Flares | null {
  const c = COACH[id]
  if (!c) return null
  const side = flankOf(id, parts)
  const OUT = square ? 0.04 : 0.036
  const [IN, LIP, EDGE] = [c.open + 0.004, c.r * (square ? 1.27 : 1.2), c.r * (square ? 1.29 : 1.42)]
  const n = square ? 7 : 22
  const pos: number[] = [], bolts: [number, number, number][] = []
  let out = 0
  for (const e of [0, 1]) for (const sd of [-1, 1]) {
    const zz = c.wz[e], tyre = c.track[e] + c.tyre / 2
    // Down both legs to the sill.
    let y0 = c.r * 0.45
    while (y0 < c.r * 0.95 && !(side(sd, y0, zz + EDGE + 0.01) > tyre * 0.8 && side(sd, y0, zz - EDGE - 0.01) > tyre * 0.8)) y0 += 0.01
    const a0 = Math.asin(Math.max(-0.6, (y0 - c.r) / EDGE))
    const at = (ang: number, R: number) => [c.r + Math.sin(ang) * R, zz + Math.cos(ang) * R] as const
    const row = Array.from({ length: n + 1 }, (_, i) => {
      const ang = a0 + ((Math.PI - 2 * a0) * i) / n
      const on = (R: number) => { const [y, z] = at(ang, R); return side(sd, y, z) }
      const edge = on(EDGE), skin = Math.max(edge, on(LIP + 0.01))
      // (Over the top of a low fender there's no flank that high: the arch ends at its lip there,
      // or it would run in over the hood.)
      return edge < skin - 0.12 ? { ang, edge: skin - 0.03, skin, far: LIP + 0.012 } : { ang, edge, skin, far: EDGE }
    })
    if (row.filter((q) => q.skin < tyre * 0.72).length > 2) return null
    // The lip runs level with its neighbours, so a crease in the flank doesn't kink it.
    const lip = row.map((_, i) => { const near = row.slice(Math.max(0, i - 2), i + 3).map((q) => q.skin); return near.reduce((a, b) => a + b, 0) / near.length + OUT })
    const ring = row.map((q, i) => {
      const p = (R: number, x: number) => { const [y, z] = at(q.ang, R); return [sd * x, y, z] }
      const x = Math.max(lip[i], q.skin + OUT * 0.6)
      out = Math.max(out, x)
      return [p(IN, x - 0.075), p(IN, x - 0.008), p(IN + 0.006, x), p(LIP, x), ...(square ? [p(EDGE, x - 0.012)] : [p((LIP + q.far) / 2, x - (x - q.edge) * 0.35)]), p(q.far, q.edge - 0.012)]
    })
    const tris = (a: number[], b: number[], d: number[]) => pos.push(...a, ...(sd > 0 ? [...b, ...d] : [...d, ...b]))
    for (let i = 0; i < n; i++) for (let k = 0; k < 5; k++) {
      const [a, b, d, g] = [ring[i][k], ring[i + 1][k], ring[i + 1][k + 1], ring[i][k + 1]]
      tris(a, b, d); tris(a, d, g)
    }
    for (const [i, flip] of [[0, true], [n, false]] as const) for (let k = 1; k < 5; k++) { const r = ring[i]; if (flip) tris(r[0], r[k], r[k + 1]); else tris(r[0], r[k + 1], r[k]) }
    for (let i = square ? 0 : 2; i < n; i += square ? 1 : 3) {
      const u = (i + 0.5) / n, ang = a0 + (Math.PI - 2 * a0) * u
      const [y, z] = at(ang, (IN + LIP) / 2)
      bolts.push([sd * ((Math.max(lip[i], row[i].skin + OUT * 0.6) + Math.max(lip[i + 1], row[i + 1].skin + OUT * 0.6)) / 2), y, z])
    }
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  g.computeVertexNormals()
  return { paint: g, bolts, out, reach: EDGE }
}
