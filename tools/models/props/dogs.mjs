// Models the townspeople's dogs (Kegan, 2026-12-26: the old ones, a dozen plain boxes, "look way
// too low poly"): seven breeds, each a smooth body with a neck, a head (muzzle, nose, eyes, ears,
// mouth), legs in two jointed lengths, paws with toes and a tail, in up to three coat colours.
// Shaped as the Catacombs' bones are (bones.mjs: distance fields melted together, turned into
// triangles, simplified). client/Dogs moves them.
//
//   node tools/models/props/dogs.mjs            (ONLY=husky,corgi remakes just those)
//
// Writes tools/models/props/dogs.json (build.mjs adds each piece as a model "dogs:<breed>:<piece>",
// uploaded with the other meshes) and src/shared/DogShapes.luau (where the joints are). One unit is
// one stud, a dog faces +z with y up, and every piece's origin is the joint it turns on. A piece
// is one mesh per colour: each colour's job ("role": coat, light, mark, nose, ...) is told by a
// code colour (ROLES), which client/Dogs swaps for the dog's own.

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'
import { C, E, S, chain, clamp, cut, grad, len3, meld, meldLight, place, r4, smax, smin, surface, union } from './bones.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../..')
const { MeshoptSimplifier } = createRequire(join(ROOT, 'tools/models/package.json'))('meshoptimizer')

// Each role's code colour (0 to 1).
export const ROLES = {
  coat: [1, 1, 1],
  light: [0.8, 0.8, 0.8],
  mark: [0.6, 0.6, 0.6],
  nose: [0, 0, 0],
  eye: [0, 0, 1],
  pupil: [0, 0, 0.4],
  glint: [1, 1, 0],
  tongue: [1, 0, 1],
  inner: [1, 0.6, 0.6],
  collar: [1, 0, 0],
  tag: [0, 1, 0],
}

// ---------------------------------------------------------------------------------------------
// Helpers

export const both = (g) => [g(-1), g(1)]
export const lerp = (a, b, t) => a + (b - a) * t
export const add3 = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
// A field's bumps: locks of fur (soft waves) or a poodle's curls, `amp` studs deep.
export const fur = (f, amp, freq) => (x, y, z) => f(x, y, z) + amp * Math.sin(x * freq + 1.3 * Math.sin(z * freq * 0.7)) * Math.sin(y * freq * 0.9 + 0.8) * Math.sin(z * freq * 0.8 + 1.7 * Math.sin(y * freq * 0.5))
// A poodle's curls: `n` little round tufts packed over a field (soft: how far they melt into each other), from a box's middle c and half-size r.
export function tufts(f, n, c, r, q, soft = 0.022) {
  const list = Array.from({ length: n }, (_, i) => {
    const y = 1 - (2 * (i + 0.5)) / n, a = i * 2.39996, m = Math.sqrt(1 - y * y)
    return [...onto(f, [c[0] + r[0] * m * Math.cos(a), c[1] + r[1] * y, c[2] + r[2] * m * Math.sin(a)]), q * (0.85 + 0.3 * rnd())]
  })
  return (x, y, z) => {
    const d = f(x, y, z)
    if (d > q * 2 || d < -q * 2) return d
    let m = d
    for (const [a, b, e, k] of list) {
      const dx = x - a, dy = y - b, dz = z - e
      if (dx * dx + dy * dy + dz * dz < 9 * q * q) m = smin(m, len3(dx, dy, dz) - k, soft)
    }
    return m
  }
}
// Long fur: `n` tapering locks laid over a field, keep(p) of the full size (none under a quarter), each running down flow(p), `len` long
// and `q` thick at its root, its tip standing a little proud. c, r: as tufts.
export function locks(f, n, c, r, keep, flow, len, q) {
  const list = []
  for (let i = 0; i < n; i++) {
    const y = 1 - (2 * (i + 0.5)) / n, a = i * 2.39996, m = Math.sqrt(1 - y * y)
    const p = onto(f, [c[0] + r[0] * m * Math.cos(a), c[1] + r[1] * y, c[2] + r[2] * m * Math.sin(a)])
    const much = clamp(keep(p), 0, 1)
    if (much < 0.25) continue
    const d = flow(p), k = (0.8 + 0.4 * rnd()) * (0.4 + 0.6 * much), w = (len * k) / len3(...d)
    const tip = onto((...v) => f(...v) - q * 0.2, p.map((v, j) => v + d[j] * w)), root = onto((...v) => f(...v) + q * 0.45, p)
    list.push([C(root, tip, q * k, q * 0.16), root.map((v, j) => (v + tip[j]) / 2), len * 0.75 + q])
  }
  return (x, y, z) => {
    const d = f(x, y, z)
    if (d > q * 2.5 || d < -q * 2.5) return d
    let m = d
    for (const [g, mid, far] of list) if (len3(x - mid[0], y - mid[1], z - mid[2]) < far) m = smin(m, g(x, y, z), 0.03)
    return m
  }
}
// Moves a point onto a field's surface.
export function onto(f, p) {
  let q = [...p]
  for (let i = 0; i < 12; i++) {
    const d = f(...q)
    const g = grad(f, ...q)
    q = q.map((v, k) => v - g[k] * d * 0.9)
  }
  return q
}
// A line drawn on a surface: a thin tube through points pulled onto it.
export function lineOn(f, pts, r) {
  const fine = []
  for (let i = 0; i + 1 < pts.length; i++) for (let t = 0; t < 4; t++) fine.push(onto(f, pts[i].map((v, k) => lerp(v, pts[i + 1][k], t / 4))))
  fine.push(onto(f, pts[pts.length - 1]))
  return chain(0, fine, r)
}

// Cuts triangles along g = 0, so a coat's colours meet on a smooth line: [inside, outside].
function cutBy(tris, g) {
  const inside = [], outside = []
  // (Always worked out from the same end, so the two triangles either side of an edge cut it at the
  // very same point.)
  const cross = (a, ga, b, gb) => {
    if ((a[0] - b[0] || a[1] - b[1] || a[2] - b[2]) > 0) [a, ga, b, gb] = [b, gb, a, ga]
    let lo = 0, hi = 1
    for (let i = 0; i < 14; i++) {
      const t = (lo + hi) / 2
      if (g(...a.map((v, k) => lerp(v, b[k], t))) < 0 === ga < 0) lo = t
      else hi = t
    }
    return a.map((v, k) => lerp(v, b[k], lo))
  }
  for (const t of tris) {
    const v = t.map((p) => {
      const d = g(...p)
      return Math.abs(d) < 1e-4 ? 1e-4 : d
    })
    const n = v.filter((d) => d < 0).length
    if (n === 0) outside.push(t)
    else if (n === 3) inside.push(t)
    else {
      // The corner on its own side, then the other two in order.
      const i = v.findIndex((d) => d < 0 === (n === 1))
      const [a, b, c] = [t[i], t[(i + 1) % 3], t[(i + 2) % 3]]
      const [ga, gb, gc] = [v[i], v[(i + 1) % 3], v[(i + 2) % 3]]
      const ab = cross(a, ga, b, gb), ac = cross(a, ga, c, gc)
      const alone = n === 1 ? inside : outside, pair = n === 1 ? outside : inside
      alone.push([a, ab, ac])
      pair.push([ab, b, c], [ab, c, ac])
    }
  }
  return [inside, outside]
}

// Splits triangles where a colour line (g = 0) runs, till they're `size` long there, each new corner
// on the surface: so the line comes out smooth on an otherwise light mesh. An edge is split or not
// by its own two ends, so neighbours always agree and no gaps open.
function refine(tris, f, g, size) {
  const mids = new Map()
  const key = (p) => p.map((v) => Math.round(v * 2e4)).join()
  const midOf = (a, b) => {
    const ka = key(a), kb = key(b), k = ka < kb ? ka + '|' + kb : kb + '|' + ka
    let m = mids.get(k)
    if (m === undefined) {
      const l = len3(a[0] - b[0], a[1] - b[1], a[2] - b[2])
      const c = a.map((v, i) => (v + b[i]) / 2)
      m = l > size && Math.abs(g(...c)) < l * 0.55 ? onto(f, c) : null
      mids.set(k, m)
    }
    return m
  }
  for (let round = 0; round < 5; round++) {
    const out = []
    let split = 0
    for (const [a, b, c] of tris) {
      const ab = midOf(a, b), bc = midOf(b, c), ca = midOf(c, a)
      const n = (ab ? 1 : 0) + (bc ? 1 : 0) + (ca ? 1 : 0)
      if (n) split++
      if (n === 0) out.push([a, b, c])
      else if (n === 3) out.push([a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca])
      else if (n === 1) {
        if (ab) out.push([a, ab, c], [ab, b, c])
        else if (bc) out.push([b, bc, a], [bc, c, a])
        else out.push([c, ca, b], [ca, a, b])
      } else if (!ab) out.push([c, ca, bc], [ca, a, b], [ca, b, bc])
      else if (!bc) out.push([a, ab, ca], [ab, b, c], [ab, c, ca])
      else out.push([b, bc, ab], [bc, c, a], [bc, a, ab])
    }
    tris = out
    if (!split) break
  }
  return tris
}

// A piece: main field `f` cut into coat colours by `regions` ([role, g], the first that claims a
// spot wins), and `extra` fields with a role each (eyes, nose, collar). light: which way it
// faces for the light, if not its own slope (bones.mjs meldLight). joins: the shapes it runs into, finer
// along the lines where it does, so the light there matches theirs.
export function piece(name, { f, lo, hi, tris, step = 0.022, regions = [], extra = [], role = 'coat', err = 0.005, fine = 0.05, light, joins = [] }) {
  const subs = {}
  // (Thins a colour's inside again after the splitting along its edge, the edge itself kept.)
  const thin = (list) => {
    if (!regions.length || !list.length) return list
    const seen = new Map(), pos = [], idx = []
    for (const t of list) for (const p of t) {
      const k = p.map((v) => Math.round(v * 2e4)).join()
      if (!seen.has(k)) {
        seen.set(k, pos.length / 3)
        pos.push(...p)
      }
      idx.push(seen.get(k))
    }
    const ok = []
    for (let i = 0; i < idx.length; i += 3) if (idx[i] !== idx[i + 1] && idx[i + 1] !== idx[i + 2] && idx[i] !== idx[i + 2]) ok.push(idx[i], idx[i + 1], idx[i + 2])
    const [out] = MeshoptSimplifier.simplify(new Uint32Array(ok), new Float32Array(pos), 3, 0, err * 1.2, ['LockBorder', 'ErrorAbsolute'])
    const at = (v) => pos.slice(v * 3, v * 3 + 3)
    const res = []
    for (let i = 0; i < out.length; i += 3) res.push([at(out[i]), at(out[i + 1]), at(out[i + 2])])
    return res
  }
  // Two colours' meshes meet on the very same line, but Roblox stores each one's corners a hair off, and
  // light showed between them. So a colour's edge runs on a little, tucked under its neighbour.
  const tuck = (s, ids) => {
    const used = new Set()
    for (const t of ids) for (let k = 0; k < 3; k++) used.add(t[k] + '|' + t[(k + 1) % 3])
    const out = new Map(), rim = []
    for (const e of used) {
      const [a, b] = e.split('|').map(Number)
      if (used.has(b + '|' + a)) continue
      rim.push([a, b])
      const d = [0, 1, 2].map((k) => s.pos[b * 3 + k] - s.pos[a * 3 + k])
      for (const v of [a, b]) {
        const n = s.nrm.slice(v * 3, v * 3 + 3), o = out.get(v) ?? [0, 0, 0]
        out.set(v, [o[0] + d[1] * n[2] - d[2] * n[1], o[1] + d[2] * n[0] - d[0] * n[2], o[2] + d[0] * n[1] - d[1] * n[0]])
      }
    }
    const w = fine * 0.15, under = new Map()
    for (const [v, o] of out) {
      const l = len3(...o) || 1, n = s.nrm.slice(v * 3, v * 3 + 3)
      under.set(v, s.pos.length / 3)
      s.pos.push(...[0, 1, 2].map((k) => r4(s.pos[v * 3 + k] + (o[k] / l) * w - n[k] * w)))
      s.nrm.push(...n)
    }
    for (const [a, b] of rim) s.tucked.push(b, a, under.get(a), b, under.get(a), under.get(b))
  }
  const put = (key, list, field, way = (...p) => grad(field, ...p, 0.006), edge = false) => {
    const s = (subs[key] ??= { pos: [], nrm: [], idx: [], tucked: [], seen: new Map() })
    const mine = []
    for (const t of list) {
      const ids = t.map((p) => {
        const k = p.map((v) => Math.round(v * 2e4)).join()
        let id = s.seen.get(k)
        if (id === undefined) {
          id = s.pos.length / 3
          s.seen.set(k, id)
          s.pos.push(...p.map(r4))
          s.nrm.push(...way(...p).map((x) => Math.round(x * 100) / 100))
        }
        return id
      })
      if (ids[0] !== ids[1] && ids[1] !== ids[2] && ids[0] !== ids[2]) mine.push(ids)
    }
    s.idx.push(...mine.flat())
    if (edge && !name.startsWith('far')) tuck(s, mine)
  }
  const trisOf = (m) => {
    const p = (v) => m.pos.slice(v * 3, v * 3 + 3)
    const out = []
    for (let i = 0; i < m.idx.length; i += 3) out.push([p(m.idx[i]), p(m.idx[i + 1]), p(m.idx[i + 2])])
    return out
  }
  const speck = (list) => list.length > 0 && [0, 1, 2].some((k) => { const v = list.flat().map((p) => p[k]); return Math.max(...v) - Math.min(...v) < 0.004 })
  const joined = (list) => joins.reduce((l, g) => refine(l, f, g, fine * 1.7), list)
  let rest = trisOf(surface(f, { f, lo, hi, step, err }, tris))
  // (Split along every colour line before any is cut: split after, a colour's edge would move and leave
  // a crack beside the one already cut from it.)
  for (const [, g] of regions) rest = refine(rest, f, g, fine)
  for (const [key, g] of regions) {
    const [a, b] = cutBy(rest, g)
    // (A speck of a few flat triangles left between two colours would be a mesh of its own, with no
    // thickness, which Roblox may drop from the pack: it goes to its neighbour's colour.)
    const [mine, others] = speck(b) ? [[...a, ...b], []] : speck(a) ? [[], [...b, ...a]] : [a, b]
    put(key, joined(thin(mine)), f, light, true)
    rest = others
  }
  put(role, joined(thin(rest)), f, light)
  for (const e of extra) put(e.role, trisOf(surface(e.f, { f: e.f, lo: e.lo, hi: e.hi, step: e.step ?? 0.012, err: e.err ?? 0.0015 }, e.tris)), e.f)
  // (tuck: how many of its triangles, the last ones, are such edges, for tools/check/meshholes.mjs.)
  for (const s of Object.values(subs)) {
    s.idx.push(...s.tucked)
    if (s.tucked.length) s.tuck = s.tucked.length / 3
    delete s.seen
    delete s.tucked
  }
  for (const k of Object.keys(subs)) if (!subs[k].idx.length) delete subs[k]
  return { name, subs, count: Object.values(subs).reduce((n, s) => n + s.idx.length / 3, 0) }
}
export const box = (c, r) => ({ lo: c.map((v, k) => v - (Array.isArray(r) ? r[k] : r)), hi: c.map((v, k) => v + (Array.isArray(r) ? r[k] : r)) })

let seed = 5
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

// ---------------------------------------------------------------------------------------------
// A dog, from its breed's proportions:
//   leg   ankle to shoulder joint     len   shoulder to hip        girth  the body's thickness
//   head  head size                   muzzle [length, thickness]   ears, tail: which kind
function dog(b) {
  const g = b.girth, leg = b.leg, ph = 0.13 * b.paw // the ankle's height over the sole
  const sh = leg + ph // the shoulder joint's height
  const by = sh + 0.07 * g // the body's middle
  const z1 = b.len / 2, z2 = -b.len / 2
  const curls = b.curls ? (f) => f : (f) => (b.fluff ? fur(f, 0.012 * b.fluff, 11) : f)
  const joints = {
    front: [0.19 * g, sh, z1],
    hind: [0.19 * g, sh, z2],
    a1: leg * 0.46, b1: leg * 0.58,
    a2: leg * 0.52, b2: leg * 0.57,
    ankle: ph,
    neck: [0, by + 0.2 * g, z1 + 0.05],
    tail: [0, by + (b.tail === 'nub' ? 0.16 : 0.2) * g, z2 - 0.27 * g],
    // The neck's own length and slope: up and forward.
    head: [0, b.neck * 0.8, b.neck * 0.52],
  }
  const pieces = []

  // The legs' upper lengths, from their joints straight down.
  const f1 = union(0.05, C([0, 0.02, 0], [0, -joints.a1, 0], 0.135 * b.legs, 0.08 * b.legs))
  const h1 = union(0.07, C([0, 0.02, 0], [0, -joints.a2, 0], 0.17 * b.legs, 0.084 * b.legs), E([0, -joints.a2 * 0.36, -0.04], [0.12 * b.legs, joints.a2 * 0.58, 0.165 * b.legs]))
  const legsOn = union(0, ...[[f1, joints.front], [h1, joints.hind]].map(([f, j]) => (x, y, z) => f(Math.abs(x) - j[0], y - j[1], z - j[2])))

  // The body: ribs, a tucked-up belly, hips, shoulder and thigh muscle, the chest's keel in front.
  const ribs = E([0, by - 0.02 * g, z1 - 0.12], [0.33 * g, 0.42 * g, 0.36 * g + b.len * 0.18])
  const loin = E([0, by + 0.075 * g, (z1 + z2) / 2 - 0.1], [0.275 * g, 0.31 * g * b.belly, b.len * 0.5])
  const hips = E([0, by + 0.04 * g, z2 - 0.02], [0.28 * g, 0.31 * g, 0.32 * g])
  const keel = E([0, by - 0.02 * g, z1 + 0.2 * g], [0.2 * g, 0.3 * g, 0.2 * g])
  const withers = E([0, by + 0.24 * g, z1 - 0.06], [0.17 * g, 0.15 * g, 0.34 * g])
  const muscle = both((e) => union(0.1, E([e * 0.2 * g, sh + 0.02, z1], [0.13 * g, 0.24 * g, 0.18 * g]), E([e * 0.2 * g, sh, z2 + 0.02], [0.13 * g, 0.25 * g, 0.23 * g])))
  const ruffs = b.ruff ? [E([0, by + 0.05 * g, z1 + 0.18 * g], [0.31 * g, 0.38 * g, 0.24 * g])] : []
  // (The neck's root, so the neck grows out of the shoulders.)
  const root = C([0, joints.neck[1] - 0.1, joints.neck[2] - 0.1], [0, joints.neck[1] - 0.02, joints.neck[2] + 0.01], 0.27 * g * b.thick, 0.235 * g * b.thick)
  const body = curls(union(0.15 * g, ribs, loin, hips, keel, withers, root, ...ruffs, ...muscle))
  // (The coat, curled if it's a curly one.)
  // (Long fur hangs in locks down the chest and the backs of the thighs.)
  const shaggy = (f) => locks(locks(f, 190, [0, by, z1], [0.34 * g, 0.42 * g, 0.42 * g], (p) => Math.min((p[2] - z1) / g / 0.14 - 1, (p[1] - by) / g / 0.2 + 2.6, (by - p[1]) / g / 0.25 + 0.9, legsOn(...p) / 0.08), (p) => [p[0] * 0.5, -1, -0.12], 0.17 * g, 0.052 * g),
    170, [0, by, z2], [0.32 * g, 0.4 * g, 0.4 * g], (p) => Math.min((z2 - p[2]) / g / 0.2 - 0.1, (by - p[1]) / g / 0.2 + 0.9), (p) => [p[0] * 0.3, -1, -0.25], 0.16 * g, 0.05 * g)
  const coat = b.long ? shaggy(body) : b.curls ? tufts(body, 260, [0, by, -0.02], [0.3 * g, 0.36 * g, b.len / 2 + 0.3 * g], 0.075) : body
  const R = b.regions ?? {}
  const ctx = { by, g, z1, z2, sh, leg, f: body }

  // The neck, thick at the chest, a collar round it and a tag hanging in front.
  const n1 = joints.head
  const nr = [0.25 * g * b.thick, 0.185 * b.head * b.thick]
  const neck = curls(union(0.08, C([0, -0.08, -0.05], n1, nr[0], nr[1]), ...(b.ruff ? [E([0, n1[1] * 0.45, n1[2] * 0.5 - 0.01], [0.28 * g, 0.24 * g, 0.24 * g])] : [])))
  const nl = len3(...n1), nd = n1.map((v) => v / nl), along = 0.6 // (along: how far up it the collar sits)
  // (Long fur lies down it, clear of the collar.)
  const mane = b.long ? locks(neck, 150, n1.map((v) => v / 2), [0.3 * g, 0.34 * g, 0.3 * g], (p) => (Math.abs((p[0] * nd[0] + p[1] * nd[1] + p[2] * nd[2]) / nl - along) * nl - 0.07) / 0.06, (p) => [p[0] * 0.3, -nd[1], -nd[2]], 0.15 * g, 0.036 * g) : neck
  // (Neck and body grow out of each other in one soft curve, so no seam shows between them.)
  const neckOn = (x, y, z) => neck(x - joints.neck[0], y - joints.neck[1], z - joints.neck[2])
  const bodyOn = (x, y, z) => coat(x + joints.neck[0], y + joints.neck[1], z + joints.neck[2])
  // (A coat's colours run on over a join: the neck's are the body's up to its collar.)
  // (A pale chest stops at the throat, and under the neck it's the coat's: turned down to sniff, the neck
  // bares that, and white came out on top of it. By the neck its sides run
  // straight up, so they still meet the neck's own once it turns. Spots keep clear of where the legs fold up, too.)
  const nape = (x, y, z) => ((y - joints.neck[1]) * n1[2] - (z - joints.neck[2]) * n1[1]) / len3(...n1)
  const throated = (list) => list.map(([role, fn]) => [role, role === 'light' ? (x, y, z) => smax(smax(lerp(fn(x, y, z), Math.abs(x) - 0.19 * g, R.neck ? clamp((0.17 - neckOn(x, y, z)) / 0.12, 0, 1) : 0), nape(x, y, z) + (b.ruff ? 0.16 : 0.1) * g, 0.05), -0.035 - neckOn(x, y, z), 0.01) : fn])
  const bodyR = throated(R.body?.({ ...ctx, off: (p, r) => Math.min(neckOn(...p), p[2] > 0 && p[1] > sh + 0.06 ? 1 : legsOn(...p) - 0.03) > r + 0.02 }) ?? [])
  const pale = bodyR.find(([role]) => role === 'light')?.[1]
  const onward = (list, t) => {
    const j = joints.neck
    if (!pale || b.spots) return list
    const own = list.find(([role]) => role === 'light')?.[1] ?? (() => 0.1)
    // (Nor on its root, hidden in the chest till it turns down.)
    return [['light', (x, y, z) => smax(-0.035 - bodyOn(x, y, z), lerp(pale(x + j[0], y + j[1], z + j[2]), own(x, y, z), clamp(t(x, y, z), 0, 1)), 0.01)], ...list.filter(([role]) => role !== 'light')]
  }
  pieces.push(piece('body', { f: meld(0.09, coat, neckOn, 0.004), light: meldLight(0.16, coat, neckOn), ...box([0, by, 0], [0.46 * g, 0.75 * g, b.len / 2 + 0.6 * g]), err: b.curls ? 0.005 : 0.002, tris: b.curls ? 3600 : b.long ? 4200 : 2400, regions: bodyR, joins: b.curls ? [] : [neckOn, legsOn] }))
  const ring = (x, y, z) => smax(neck(x, y, z) - 0.028, Math.abs(x * nd[0] + y * nd[1] + z * nd[2] - nl * along) - 0.042, 0.012)
  const collarBox = box(n1.map((v) => v * along), nr[0] + 0.14)
  // (The tag, lying on the throat just under the band, so it stays there whichever way the neck turns.)
  const lies = (x, y, z) => Math.min(mane(x, y, z), bodyOn(x, y, z)) - 0.016
  const tagAt = onto(lies, add3(n1.map((v, i) => v * along - nd[i] * 0.095), [0, -0.3 * nd[2], 0.3 * nd[1]]))
  const tagN = grad(lies, ...tagAt, 0.03)
  const tag = (x, y, z) => { const p = [x - tagAt[0], y - tagAt[1], z - tagAt[2]], h = p[0] * tagN[0] + p[1] * tagN[1] + p[2] * tagN[2]; return smax(len3(...p.map((v, i) => v - tagN[i] * h)) - 0.06, Math.abs(h) - 0.013, 0.01) }
  pieces.push(piece('neck', {
    f: meld(0.09, mane, bodyOn), light: meldLight(0.16, mane, bodyOn), ...box([0, n1[1] / 2, n1[2] / 2], [0.42 * g, 0.62 * g, 0.55 * g]), err: 0.002, tris: b.long ? 1300 : 700, regions: onward(R.neck?.({ ...ctx, n1, nl, nd, off: (p, r) => bodyOn(...p) > r + 0.02 }) ?? [], (x, y, z) => ((x * nd[0] + y * nd[1] + z * nd[2]) / nl - along) * 6 + 0.5), joins: b.curls ? [] : [bodyOn],
    extra: [
      { role: 'collar', f: ring, ...collarBox, step: 0.013, tris: 420 },
      { role: 'tag', f: tag, ...box(tagAt, 0.1), tris: 60 },
    ],
  }))
  joints.collar = onto((x, y, z) => neck(x, y, z) - 0.03, add3(n1.map((v) => v * along), [0, 0.2, -0.3])).map(r4)

  // The head, its origin at the neck's top.
  const s = b.head
  const [ml, mt] = b.muzzle
  const P = (x, y, z) => [x * s, y * s, z * s]
  const Q = (x, y, z) => [x * s, y * s, z * s]
  const tip = 0.3 + ml
  const skull = union(0.08 * s, E(P(0, 0.1, 0.07), Q(0.265 * b.wide, 0.235, 0.28)), ...both((e) => E(P(e * 0.14 * b.wide, 0, 0.13), Q(0.15, 0.16, 0.19))), ...both((e) => E(P(e * 0.09, 0.2, 0.21), Q(0.09, 0.07, 0.1))))
  // The upper muzzle with its lips hanging either side, the chin below: open a little when panting.
  const open = b.pant ? 0.055 : 0.0
  const upper = union(0.05 * s, C(P(0, 0.015, 0.24), P(0, 0.005, tip), 0.145 * mt * s, 0.108 * mt * s), ...both((e) => E(P(e * 0.055 * mt, -0.035, tip - 0.07), Q(0.075 * mt, 0.085 * mt, 0.13))))
  const jaw = C(P(0, -0.09, 0.18), P(0, -0.108 * mt - open, tip - 0.07), 0.1 * mt * s, 0.062 * mt * s)
  const beard = b.ears === 'poodle' ? [E(P(0, 0.3, 0.02), Q(0.27, 0.22, 0.27))] : []
  const cheeks = b.ruff ? both((e) => E(P(e * 0.2, -0.05, 0.0), Q(0.12, 0.2, 0.16))) : []
  let headF = union(0.075 * s, skull, upper, ...cheeks)
  headF = union(0.025 * s, headF, jaw)
  if (beard.length) headF = union(0.04, headF, tufts(beard[0], 90, P(0, 0.3, 0.02), Q(0.27, 0.22, 0.27), 0.065))
  if (b.long && b.ears === 'prick') headF = locks(headF, 150, P(0, 0, 0.02), Q(0.27, 0.22, 0.25), (p) => (Math.abs(p[0]) < 0.12 * s ? 0 : Math.min(0.16 - p[2] / s, p[2] / s + 0.22, 0.12 - p[1] / s, p[1] / s + 0.19) / 0.12), (p) => [p[0] * 0.8, -1, -0.7], 0.15 * s, 0.038 * s)
  // Sockets, so the eyes sit in the face.
  const eyeAt = (e) => P(e * 0.135 * b.wide, 0.115, 0.315)
  const plain = headF
  headF = cut(0.035 * s, headF, ...both((e) => S(add3(onto(plain, eyeAt(e)), [e * 0.03 * s, 0.01 * s, 0.05 * s]), 0.068 * s)))
  const eyes = both((e) => {
    const c = onto(plain, eyeAt(e))
    return add3(c, [-e * 0.022 * s, -0.004 * s, -0.026 * s])
  })
  const er = 0.066 * s
  // Which way an eye looks: ahead, a little out.
  const eyeDir = (e) => [e * 0.42, 0.06, 0.905]
  const extra = []
  for (const e of [-1, 1]) {
    const c = eyes[e < 0 ? 0 : 1], d = eyeDir(e)
    extra.push({ role: 'eye', f: S(c, er), ...box(c, er + 0.03), step: 0.01, err: 0.0005, tris: 260 })
    const pc = add3(c, d.map((v) => v * er * 0.42))
    extra.push({ role: 'pupil', f: S(pc, er * 0.66), ...box(pc, er), step: 0.007, err: 0.0004, tris: 200 })
    const gc = add3(c, [d[0] * er * 0.8 - 0.012 * s, d[1] * er + 0.024 * s, d[2] * er * 0.92])
    extra.push({ role: 'glint', f: S(gc, 0.013 * s), ...box(gc, 0.03), step: 0.006, tris: 24 })
  }
  // The nose: a rounded pad with its nostrils, on the muzzle's tip.
  const na = onto(headF, P(0, 0.07, tip + 0.13))
  const noseF = cut(0.008, union(0.02 * s, E(na, Q(0.062 * mt + 0.012, 0.045, 0.045)), E(add3(na, P(0, -0.035, -0.004)), Q(0.028, 0.035, 0.03))), ...both((e) => S(add3(na, P(e * 0.034, -0.012, 0.04)), 0.014 * s)))
  extra.push({ role: 'nose', f: noseF, ...box(na, 0.13 * s), err: 0.0008, tris: 300 })
  // The mouth: a line under the nose, back along both lips; open, a dark gap and the tongue.
  const lip = lineOn(headF, [P(-0.13 * mt, -0.095, tip - 0.2), P(-0.1 * mt, -0.1, tip - 0.05), P(-0.045 * mt, -0.085, tip + 0.08), P(0, -0.062, tip + 0.11), P(0.045 * mt, -0.085, tip + 0.08), P(0.1 * mt, -0.1, tip - 0.05), P(0.13 * mt, -0.095, tip - 0.2)], 0.0085 * s)
  const split = lineOn(headF, [add3(na, P(0, -0.05, 0)), P(0, -0.062, tip + 0.11)], 0.007 * s)
  extra.push({ role: 'nose', f: union(0, lip, split), ...box(P(0, -0.05, tip - 0.05), Q(0.24, 0.16, 0.26)), step: 0.008, tris: 420 })
  if (b.pant) {
    const tongue = union(0.02, C(P(0, -0.1, tip - 0.1), P(0.01, -0.115, tip + 0.045), 0.045 * s, 0.045 * s), E(P(0.012, -0.17, tip + 0.065), Q(0.05, 0.085, 0.02)))
    extra.push({ role: 'tongue', f: tongue, ...box(P(0, -0.14, tip), Q(0.12, 0.18, 0.22)), tris: 150 })
  }
  // Ears.
  const earList = both((e) => {
    if (b.ears === 'prick') {
      const k = b.earSize ?? 1
      const base = P(e * 0.15 * b.wide, 0.24, 0.0), top = P(e * (0.15 * b.wide + 0.075 * k), 0.24 + 0.27 * k, 0.0)
      const cone = (x, y, z) => {
        // A triangle seen from the front, curved round a hollow, thick enough to hold.
        const t = clamp((y - base[1]) / (top[1] - base[1]), -0.4, 1)
        const cx = lerp(base[0], top[0], t), w = lerp(0.125 * k * s, 0.022 * s, Math.max(0, t) ** 1.15)
        const d = len3((x - cx) / w, (z - base[2]) / (w * 0.52), 0)
        return smax(smax((d - 1) * w * 0.52, y - top[1], 0.03), 0.1 * s - y, 0.02)
      }
      const hollow = (x, y, z) => {
        const t = clamp((y - base[1]) / (top[1] - base[1]), -0.4, 1)
        const cx = lerp(base[0], top[0], t), w = lerp(0.085 * k * s, 0.006 * s, Math.max(0, t) ** 1.1)
        const d = len3((x - cx) / w, (z - base[2] - 0.075 * k * s) / (0.075 * k * s), 0)
        return smax((d - 1) * w * 0.6, y - lerp(base[1], top[1], 0.86), 0.02)
      }
      return { f: cut(0.012, cone, hollow), hollow }
    }
    // Hanging: from the skull's side, out, then down, flat against the cheek.
    const L = b.earSize ?? 1
    const root = P(e * 0.2 * b.wide, 0.2, 0.02), knee = P(e * 0.295 * b.wide, 0.17, 0.05), end = P(e * 0.315 * b.wide, 0.17 - 0.33 * L, 0.07)
    const flat = (x, y, z) => {
      const t = clamp((knee[1] - y) / (knee[1] - end[1]), 0, 1)
      const w = lerp(0.085, 0.13, Math.sin(Math.min(1, t * 1.25) * Math.PI * 0.62)) * s
      const cx = lerp(knee[0], end[0], t) + e * 0.03 * s * Math.sin(t * Math.PI), cz = lerp(knee[2], end[2], t)
      const lowEnd = smax(len3((x - cx) / (0.036 * s), (z - cz) / w, 0) - 1, -1e9, 0) * 0.036 * s
      const drop = len3(0, Math.max(0, end[1] + w - y), z - cz) - w
      return smax(smax(lowEnd, drop, 0.02), y - knee[1] - 0.03 * s, 0.03)
    }
    const f = union(0.04 * s, C(root, knee, 0.06 * s, 0.05 * s), flat)
    return { f: b.ears === 'poodle' ? union(0.02, f, tufts(E(P(e * 0.33, -0.04, 0.05), Q(0.085, 0.2 * L, 0.13)), 60, P(e * 0.33, -0.04, 0.05), Q(0.085, 0.2 * L, 0.13), 0.05)) : f }
  })
  const whole = union(0.03 * s, headF, ...earList.map((x) => x.f))
  const hr = R.head?.({ ...ctx, s, tip, P, ears: earList.map((x) => x.f), headF }) ?? []
  const inner = b.ears === 'prick' ? [['inner', (x, y, z) => Math.max(Math.min(...earList.map((x2) => x2.hollow(x, y, z))) - 0.004, 0.012 * s - headF(x, y, z))]] : []
  const H = Q(0.52, 0.72, 0)
  pieces.push(piece('head', { f: whole, lo: [-H[0], -0.36 * s - 0.05, -0.36 * s], hi: [H[0], H[1], (tip + 0.24) * s], step: 0.018, err: b.curls ? 0.004 : 0.0016, tris: b.curls ? 3600 : 3000, fine: 0.035, regions: [...inner, ...hr], extra }))

  // Legs, each length from its joint straight down (client/Dogs turns them at the joints).
  const lt = b.legs // thickness
  const { a1, b1, a2, b2 } = joints
  const puff = (at, r) => (b.curls ? [tufts(E([0, at, 0], [r, r * 0.95, r]), 34, [0, at, 0], [r, r, r], 0.05)] : [])
  const feather = (y, z, r) => (b.feather ? [E([0, y, z], r)] : [])
  const f2 = union(0.05, C([0, 0, 0], [0, -b1, 0], 0.077 * lt, 0.064 * lt), S([0, -b1, 0.005], 0.068 * lt), ...feather(-b1 * 0.3, -0.07, [0.03, b1 * 0.32, 0.06]), ...puff(-b1 * 0.72, 0.13))
  // (The hock, the back leg's backward joint, is part of its shape.)
  const hock = [0, -b2 * 0.56, -0.17 * b2 - 0.03]
  const h2 = union(0.045, C([0, 0, 0], hock, 0.08 * lt, 0.058 * lt), C([0, -b2 * 0.1, -0.03], [0, -b2 * 0.36, -0.1 * b2 - 0.04], 0.074 * lt, 0.05 * lt), S(hock, 0.061 * lt), C(hock, [0, -b2, 0], 0.06 * lt, 0.062 * lt), ...(b.curls ? [tufts(E([0, -b2 * 0.76, -0.05], [0.13, 0.125, 0.13]), 34, [0, -b2 * 0.76, -0.05], [0.13, 0.13, 0.13], 0.05)] : []))
  const w = 0.24 * lt + 0.03
  const legBox = (l, r = w) => ({ lo: [-r, -l - r, -r - 0.16], hi: [r, r, r + 0.03] })
  const legR = (key, extraCtx) => R[key]?.({ ...ctx, ...joints, ...extraCtx }) ?? []
  const lit = (f, g, a) => (b.curls ? undefined : meldLight(0.08, f, (x, y, z) => g(x, y + a, z)))
  const limb = (key, j, a, f, next) => {
    const on = (x, y, z) => body(x + j[0], y + j[1], z + j[2])
    return { light: lit(f, next, a), regions: legR(key, { off: (p, r) => on(...p) > r + 0.05 && p[1] > r - a }), joins: b.curls ? [] : [on] }
  }
  pieces.push(piece('foreUpper', { f: f1, ...legBox(a1), err: 0.0035, tris: 200, ...limb('foreUpper', joints.front, a1, f1, f2) }))
  pieces.push(piece('foreLower', { f: f2, ...legBox(b1), err: 0.0035, tris: b.curls ? 700 : 240, regions: legR('foreLower'), light: lit(f2, f1, -a1) }))
  pieces.push(piece('hindUpper', { f: h1, ...legBox(a2, 0.3 * lt), err: 0.0035, tris: 260, ...limb('hindUpper', joints.hind, a2, h1, h2) }))
  pieces.push(piece('hindLower', { f: h2, ...legBox(b2), err: 0.0035, tris: b.curls ? 760 : 280, regions: legR('hindLower'), light: lit(h2, h1, -a2) }))
  // A paw: four toes in a row, grooves between, a claw on each.
  const q = b.paw
  const toes = [-1.5, -0.5, 0.5, 1.5].map((i) => [i * 0.052 * q, -ph + 0.052 * q, (Math.abs(i) > 1 ? 0.1 : 0.135) * q])
  const paw = smaxPlane(union(0.022 * q, E([0, -ph * 0.55, 0.03 * q], [0.095 * q, ph * 0.62, 0.115 * q]), ...toes.map((c) => E(c, [0.036 * q, 0.05 * q, 0.062 * q]))), -ph)
  const claws = toes.map((c) => C(add3(c, [0, -0.008 * q, 0.045 * q]), add3(c, [0, -0.028 * q, 0.082 * q]), 0.013 * q, 0.006 * q))
  pieces.push(piece('paw', { f: paw, ...box([0, -ph * 0.4, 0.04 * q], [0.17 * q, ph + 0.05, 0.22 * q]), step: 0.012, tris: 230, regions: legR('paw'), extra: [{ role: 'nose', f: union(0, ...claws), ...box([0, -ph + 0.04 * q, 0.16 * q], [0.12 * q, 0.06 * q, 0.1 * q]), step: 0.008, tris: 90 }] }))

  // The tail, from its root: +z is along it (out behind when client/Dogs turns it round).
  const T = b.tailLen
  const curve = (fn, n = 25) => Array.from({ length: n }, (_, i) => fn(i / (n - 1)))
  let tailF
  if (b.tail === 'curl') {
    // Up and over onto the back, thick with fur.
    const pts = curve((t) => { const a = t * 3.7; return [0.03 * t, 0.26 * (1 - Math.cos(a)) * T, 0.26 * Math.sin(a) * T + 0.05 * (1 - t)] })
    tailF = fur(chain(0.05, pts, pts.map((_, i) => lerp(0.08, 0.135, Math.sin((i / 24) * Math.PI * 0.8)) * T)), 0.012, 13)
  } else if (b.tail === 'nub') tailF = fur(E([0, 0.02, 0.07], [0.09, 0.09, 0.13]), 0.01, 13)
  else if (b.tail === 'pom') tailF = union(0.03, C([0, 0, -0.03], [0, 0.03, 0.34 * T], 0.05, 0.04), tufts(S([0, 0.05, 0.43 * T], 0.14), 40, [0, 0.05, 0.43 * T], [0.14, 0.14, 0.14], 0.055))
  else {
    const plume = b.tail === 'plume'
    const pts = curve((t) => [0, T * (0.04 * t - 0.09 * Math.sin(t * Math.PI) + (plume ? 0 : 0.2 * t * t)), T * t])
    tailF = chain(0.03, pts, pts.map((_, i) => lerp(0.075, plume ? 0.032 : 0.024, i / 24) * b.legs))
    if (plume) tailF = locks(union(0.06, tailF, E([0, -0.1 * T, 0.52 * T], [0.062, 0.12, 0.38 * T])), 90, [0, -0.08 * T, 0.5 * T], [0.07, 0.14, 0.45 * T], (p) => (p[1] < 0 && p[2] > 0.14 * T ? 1 : 0), () => [0, -0.55, 1], 0.17 * T, 0.036)
  }
  const tw = 0.24 * Math.max(1, T)
  pieces.push(piece('tail', { f: tailF, lo: [-tw, b.tail === 'curl' ? -0.15 : -0.32, b.tail === 'curl' ? -0.45 * T : -0.15], hi: [tw, 0.75 * T, 0.75 * T + 0.5], step: 0.016, err: b.curls ? 0.005 : 0.0025, tris: b.curls ? 700 : 900, regions: R.tail?.({ ...ctx, T, f: tailF }) ?? [] }))

  // The copy for far off: neck, head and body in one light mesh, and whole legs.
  const shift = (f, o) => (x, y, z) => f(x - o[0], y - o[1], z - o[2])
  const headO = add3(joints.neck, joints.head)
  const farF = union(0.02, body, shift(neck, joints.neck), shift(whole, headO))
  const move = (list, o) => list.map(([role, fn]) => [role, shift(fn, o)])
  const neckZ = joints.neck[2] + joints.head[2] * 0.5
  const only = (list, test) => list.map(([role, fn]) => [role, (x, y, z) => (test(x, y, z) ? fn(x, y, z) : 1)])
  const isHead = (x, y, z) => (y - headO[1]) * 0.6 + (z - headO[2]) > -0.12
  const isNeck = (x, y, z) => !isHead(x, y, z) && y > joints.neck[1] && z > joints.neck[2] - 0.1
  const farRegions = [
    ...only(move(hr, headO), isHead),
    ...only(move(R.neck?.({ ...ctx, n1, nl, nd }) ?? [], joints.neck), isNeck),
    ...only(throated(R.body?.(ctx) ?? []), (x, y, z) => !isHead(x, y, z) && !isNeck(x, y, z)),
  ]
  const reach = [0.52 * Math.max(g, s), 0, 0]
  const nose = add3(headO, na)
  const noseFar = E(nose, [0.07 * s, 0.05 * s, 0.05 * s])
  const eyeFar = union(0, ...eyes.map((c) => S(add3(headO, c), er)))
  pieces.push(piece('farBody', {
    f: farF, lo: [-reach[0], by - 0.6 * g, z2 - 0.55 * g], hi: [reach[0], headO[1] + 0.72 * s, headO[2] + (tip + 0.24) * s], step: 0.034, tris: 420, err: 0.018, fine: 0.13, regions: farRegions,
    extra: [{ role: 'nose', f: noseFar, ...box(nose, 0.1 * s), step: 0.02, tris: 24 }, { role: 'nose', f: eyeFar, ...box(headO.map((v, k) => v + (eyes[0][k] + eyes[1][k]) / 2), [0.26 * s, 0.1 * s, 0.1 * s]), step: 0.022, tris: 36 }],
  }))
  const farPaw = shift(E([0, -ph * 0.5, 0.05 * q], [0.1 * q, ph * 0.55, 0.14 * q]), [0, -leg, 0])
  const farFore = union(0.04, C([0, 0, 0], [0, -leg, 0], 0.125 * lt, 0.065 * lt), farPaw, ...(b.curls ? [E([0, -leg * 0.85, 0], [0.14, 0.14, 0.14])] : []))
  const farHind = union(0.04, C([0, 0, 0], [0, -leg * 0.45, 0.08], 0.16 * lt, 0.09 * lt), C([0, -leg * 0.45, 0.08], [0, -leg * 0.75, -0.1], 0.09 * lt, 0.06 * lt), C([0, -leg * 0.75, -0.1], [0, -leg, 0], 0.06 * lt, 0.062 * lt), farPaw, ...(b.curls ? [E([0, -leg * 0.85, -0.04], [0.14, 0.14, 0.14])] : []))
  const farLeg = R.farLeg?.({ ...ctx }) ?? []
  const fl = { lo: [-0.3 * lt, -leg - ph - 0.03, -0.32], hi: [0.3 * lt, 0.3, 0.34], step: 0.03, err: 0.01, fine: 0.2 }
  pieces.push(piece('farFore', { f: farFore, ...fl, tris: 60, regions: farLeg }))
  pieces.push(piece('farHind', { f: farHind, ...fl, tris: 80, regions: farLeg }))
  return { joints, pieces }
}
const smaxPlane = (f, y0) => (x, y, z) => smax(f(x, y, z), y0 - y, 0.012)

// ---------------------------------------------------------------------------------------------
// The breeds. regions: where a coat's second and third colours go, piece by piece.

const base = { leg: 1.0, len: 1.02, girth: 1, belly: 1, neck: 0.6, thick: 1, head: 1.06, wide: 1, muzzle: [0.24, 1], ears: 'hang', earSize: 1, tail: 'whip', tailLen: 0.95, legs: 1.14, paw: 1 }
// Below a height / in front of a depth, with a soft wave to the line.
const under = (y0, amp = 0.03, k = 9) => (x, y, z) => y - y0 - amp * Math.sin(z * k) - amp * 0.6 * Math.sin(z * k * 2.3 + x * 7)
// A pale belly (below `drop` under the body's middle; under the hips only between the thighs)
// running up into a bib on the chest `wide` across.
const bellyBib = (drop, wide, amp = 0.03, tall = 1.5) => ({ by, g, z1, z2 }) => (x, y, z) => {
  const belly = under(by - drop * g, amp, 8)(x, y, z) + 0.45 * Math.max(0, z2 + 0.5 * g - z) * (Math.abs(x) > 0.06 ? 1 : 0.6)
  const bib = len3(x / 1.05, (y - by - 0.04) / tall, (z - z1 - 0.46 * g) / 1.1) - wide - 0.012 * Math.sin(y * 16 + x * 9)
  return smin(belly, bib, 0.14)
}
const all = () => -1
const white = () => [['light', all]]
const lowerThan = (frac) => (key) => (c) => [['light', (x, y, z) => y + c[key] * frac + 0.015 * Math.sin(x * 40 + z * 31)]]

// A spotted coat: rounded blots scattered over a piece.
function spots(n, lo, hi, r) {
  const list = Array.from({ length: n }, () => [lerp(lo[0], hi[0], rnd()), lerp(lo[1], hi[1], rnd()), lerp(lo[2], hi[2], rnd()), lerp(r[0], r[1], rnd() ** 1.6)])
  return (x, y, z) => {
    let d = 1
    for (const [a, b, c, q] of list) d = Math.min(d, len3(x - a, y - b, z - c) - q)
    return d + 0.012 * Math.sin(x * 23 + y * 17 + z * 29)
  }
}
// Spots that sit on the surface: scattered over the shell of a box shape.
// (off(p, r): whether one there is clear of the piece's joins, so none is cut in half; none touch.)
// strict: only where f runs smooth, for a broad piece (a tail is too thin to ask that of).
export const shell = (n, c, r, q, f, off = () => true, strict = true) => {
  const kept = []
  const list = Array.from({ length: n }, (_, i) => {
    // (Evenly round it: the golden spiral, nudged.)
    const y = 1 - (2 * (i + 0.5)) / n, a = i * 2.39996 + rnd() * 0.5, m = Math.sqrt(1 - y * y)
    const p = [c[0] + r[0] * m * Math.cos(a), c[1] + r[1] * m * Math.sin(a), c[2] + r[2] * y]
    return [...(f ? onto(f, p) : p), lerp(q[0], q[1], rnd() ** 1.5)]
  })
  // (Whole on a smooth stretch: over a crease by the nose or an eye it came out as a sliver.)
  const smooth = ([x, y, z, k]) => {
    if (!f || !strict) return true
    const n = grad(f, x, y, z, 0.004)
    return Array.from({ length: 12 }, (_, i) => {
      const a = (i / 6) * Math.PI, d = [Math.cos(a), Math.sin(a) * (i % 2), Math.sin(a) * (1 - (i % 2))].map((v) => v * k * 1.3), t = d[0] * n[0] + d[1] * n[1] + d[2] * n[2]
      const at = [x + d[0] - n[0] * t, y + d[1] - n[1] * t, z + d[2] - n[2] * t], m = grad(f, ...at, 0.004)
      return Math.abs(f(...at)) < k * 0.4 && m[0] * n[0] + m[1] * n[1] + m[2] * n[2] > 0.88
    }).every(Boolean)
  }
  for (const s of list) if (smooth(s) && off(s.slice(0, 3), s[3]) && kept.every((k) => len3(s[0] - k[0], s[1] - k[1], s[2] - k[2]) > s[3] + k[3] + 0.03)) kept.push(s)
  return (x, y, z) => {
    let d = 1
    for (const [a, b, e, k] of kept) d = Math.min(d, len3(x - a, y - b, z - e) - k)
    return d + 0.01 * Math.sin(x * 31 + y * 27 + z * 25)
  }
}

const BREEDS = {
  // Golden and Labrador colours: broad head, hanging ears, a feathered tail.
  retriever: {
    ...base, long: true, girth: 1.04, wide: 1.04, tail: 'plume', feather: true, fluff: 0.6, pant: true, muzzle: [0.25, 1.06],
    regions: {
      // A paler chest, belly and backs of the legs.
      body: (c) => [['light', bellyBib(0.24, 0.26, 0.025, 1.7)(c)]],
      neck: () => [['light', (x, y, z) => y - z * 1.5 + 0.17 + 0.02 * Math.sin(x * 25)]],
      head: ({ s, ears }) => [['mark', (x, y, z) => Math.max(Math.min(...ears.map((e) => e(x, y, z))) - 0.012, 0.215 * s - Math.abs(x))], ['light', (x, y, z) => y + 0.11 * s - 0.03 * s * Math.sin(z * 9)]],
      tail: ({ T }) => [['light', (x, y, z) => y + 0.13 * T + 0.02 * Math.sin(z * 14)]],
    },
  },
  // A grey back and cap over white, pale eyes, a tail curled on the back.
  husky: {
    ...base, long: true, girth: 1.06, ears: 'prick', tail: 'curl', tailLen: 1.05, fluff: 1.1, ruff: true, muzzle: [0.21, 0.94], pant: true, thick: 1.05,
    regions: {
      body: (c) => [['light', bellyBib(0.14, 0.27, 0.04)(c)]],
      neck: () => [['light', (x, y, z) => y - z * 1.3 + 0.02 + 0.03 * Math.sin(x * 19)]],
      // The mask: white face and brows, the grey coming to a point between the eyes.
      head: ({ s, tip }) => [['light', (x, y, z) => {
        const u = Math.abs(x) / s, v = y / s, w = z / s
                const face = len3((u - 0.12) / 0.15, (v - 0.02) / 0.19, 0) - 1 // each cheek and eye
        const brow = len3((u - 0.1) / 0.055, (v - 0.225) / 0.045, 0) - 1
        const muzzle = Math.max(v - 0.075 + u * 0.1, 0.36 - w)
        const chin = v + 0.05 + Math.max(0, 0.22 - w) * 0.8
        const stripe = Math.max(u - 0.055 + (w - 0.3) * 0.12, w - tip - 0.03) // grey down the nose
        return Math.max(Math.min(w < 0.05 ? 1 : Math.max(face * 0.12, 0.1 - w + v * 0.4), w < 0.05 ? 1 : brow * 0.05, muzzle, chin), v > 0.04 ? -stripe : -1)
      }]],
      foreUpper: ({ a1 }) => [['light', (x, y) => y + a1 * 0.3 + 0.012 * Math.sin(x * 30)]],
      foreLower: white,
      hindUpper: ({ a2 }) => [['light', (x, y, z) => y + a2 * 0.75 + z * 0.8]],
      hindLower: white,
      paw: white,
      tail: ({ T }) => [['light', (x, y, z) => len3(0, y - 0.24 * T, z + 0.02 * T) - 0.215 * T]],
      farLeg: ({ leg }) => [['light', (x, y) => y + leg * 0.3]],
    },
  },
  // Long and low, great big ears, white chest and socks.
  corgi: {
    ...base, long: true, leg: 0.46, len: 1.06, girth: 0.92, belly: 1.12, neck: 0.46, thick: 1.08, head: 1, ears: 'prick', earSize: 1.22, tail: 'nub', fluff: 0.9, muzzle: [0.18, 0.88], pant: true, legs: 1.12, paw: 1.02,
    regions: {
      body: (c) => [['light', bellyBib(0.24, 0.27, 0.03, 1.7)(c)]],
      neck: () => [['light', (x, y, z) => y - z * 1.7 - 0.03 + 0.015 * Math.sin(x * 22)]],
      head: ({ s }) => [['light', (x, y, z) => {
        const u = Math.abs(x) / s, v = y / s, w = z / s
        const muzzle = Math.max(v - 0.06, 0.33 - w)
        const blaze = Math.max(u - 0.035 - Math.max(0, w - 0.3) * 0.35, 0.16 - w)
        return Math.min(muzzle, blaze, v + 0.07)
      }]],
      foreUpper: white,
      foreLower: white,
      hindLower: ({ b2 }) => [['light', (x, y) => y + b2 * 0.45]],
      paw: white,
      tail: () => [['light', (x, y) => y + 0.03]],
      farLeg: ({ leg }) => [['light', (x, y) => y + leg * 0.5]],
    },
  },
  // Black saddle, tan head, white muzzle, chest, legs and tail tip.
  beagle: {
    ...base, leg: 0.78, len: 0.9, girth: 0.84, neck: 0.5, head: 0.86, earSize: 1.12, tailLen: 0.72, muzzle: [0.22, 1], legs: 1.04, paw: 0.94,
    regions: {
      body: (c) => [
        ['light', bellyBib(0.2, 0.26, 0.03, 1.6)(c)],
        ['mark', (x, y, z) => -(y - c.by - 0.02 - 0.13 * Math.exp(-(((z - c.z2) / 0.3) ** 2))) + 0.03 * Math.sin(z * 8) + Math.max(0, z - c.z1 + 0.3) * 2.6],
      ],
      neck: () => [['light', (x, y, z) => y - z * 1.25 + 0.05]],
      head: ({ s, ears }) => [['light', (x, y, z) => {
        const u = Math.abs(x) / s, v = y / s, w = z / s
        const blaze = Math.max(u - 0.028 - Math.max(0, w - 0.32) * 0.3, 0.12 - w)
        return Math.max(Math.min(Math.max(v - 0.05, 0.37 - w), blaze, v + 0.12), 0.03 - Math.min(...ears.map((e) => e(x, y, z))))
      }]],
      foreUpper: white,
      foreLower: white,
      hindUpper: ({ a2 }) => [['light', (x, y, z) => y + a2 * 0.8 + z * 0.6]],
      hindLower: white,
      paw: white,
      tail: ({ T }) => [['light', (x, y, z) => T * 0.68 - z], ['mark', (x, y) => -y - 0.1]],
      farLeg: ({ leg }) => [['light', (x, y) => y + leg * 0.35]],
    },
  },
  // A long back on short legs, a long nose, big hanging ears.
  dachshund: {
    ...base, leg: 0.36, len: 1.28, girth: 0.72, belly: 1.1, neck: 0.44, head: 0.78, wide: 0.94, muzzle: [0.31, 0.86], earSize: 1.12, tailLen: 0.78, legs: 0.94, paw: 0.9,
    regions: {
      body: ({ by, g, z1 }) => [['light', (x, y, z) => both((e) => len3((x - e * 0.11 * g) / 1, (y - by + 0.06) / 0.9, z - z1 - 0.38 * g) - 0.095).reduce((a, b) => Math.min(a, b))]],
      // Tan points: brows, muzzle's sides, feet.
      head: ({ s, tip }) => [['light', (x, y, z) => {
        const u = Math.abs(x) / s, v = y / s, w = z / s
        const brow = len3((u - 0.115) / 1.1, (v - 0.225) / 0.8, 0) - 0.034
        const side = Math.max(v - 0.03 + (0.45 - w) * 0.25, 0.26 - w)
        return Math.min(w > 0.15 ? brow : 1, side)
      }]],
      foreLower: ({ b1 }) => [['light', (x, y) => y + b1 * 0.3]],
      hindLower: ({ b2 }) => [['light', (x, y) => y + b2 * 0.5]],
      paw: white,
      farLeg: ({ leg }) => [['light', (x, y) => y + leg * 0.6]],
    },
  },
  // Curls clipped into a topknot, cuffs and a pom-pom tail.
  poodle: {
    ...base, leg: 0.96, len: 0.84, girth: 0.86, belly: 0.88, neck: 0.62, head: 0.86, wide: 0.92, muzzle: [0.29, 0.76], ears: 'poodle', earSize: 1.05, tail: 'pom', tailLen: 1, curls: true, legs: 0.95, paw: 0.9,
    regions: {},
  },
  // White, spotted black all over.
  dalmatian: {
    ...base, girth: 0.96, neck: 0.62, tail: 'whip', tailLen: 1, muzzle: [0.25, 0.98], legs: 1.08, spots: true,
    regions: {
      body: ({ by, g, f, off }) => [['mark', shell(130, [0, by, 0], [0.33 * g, 0.4 * g, 0.95], [0.035, 0.085], f, off)]],
      neck: ({ n1, off }) => [['mark', shell(26, n1.map((v) => v / 2), [0.23, 0.32, 0.26], [0.03, 0.055], undefined, off)]],
      head: ({ s, ears, headF }) => [
        ['mark', (x, y, z) => Math.max(Math.min(...ears.map((e) => e(x, y, z))) - 0.012, 0.235 * s - Math.abs(x))],
        ['mark', shell(26, [0, 0.07, 0.16], [0.26, 0.24, 0.36], [0.016, 0.036], headF)],
      ],
      foreUpper: ({ a1, off }) => [['mark', shell(14, [0, -a1 / 2, 0], [0.11, a1 / 2, 0.12], [0.03, 0.05], undefined, off)]],
      foreLower: ({ b1 }) => [['mark', shell(8, [0, -b1 / 2, 0], [0.075, b1 / 2, 0.075], [0.025, 0.04])]],
      hindUpper: ({ a2, off }) => [['mark', shell(18, [0, -a2 / 2, 0], [0.14, a2 / 2, 0.16], [0.03, 0.055], undefined, off)]],
      hindLower: ({ b2 }) => [['mark', shell(7, [0, -b2 * 0.4, -0.05], [0.07, b2 / 2, 0.09], [0.025, 0.04])]],
      tail: ({ T, f }) => [['mark', shell(9, [0, 0, T * 0.45], [0.05, 0.08, T * 0.4], [0.028, 0.042], f, undefined, false)]],
    },
  },
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await MeshoptSimplifier.ready
  const only = process.env.ONLY?.split(',')
  const file = join(HERE, 'dogs.json')
  const old = only && existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
  const list = Object.entries(BREEDS).map(([name, b], i) => {
    const kept = only && !only.includes(name) && old.find((m) => m.name === name)
    if (kept) return kept
    seed = 100 + i * 7
    const t0 = Date.now()
    const d = dog(b)
    const near = { body: 1, neck: 1, head: 1, tail: 1, foreUpper: 2, foreLower: 2, hindUpper: 2, hindLower: 2, paw: 4 }, far = { farBody: 1, farFore: 2, farHind: 2 }
    const sum = (w, fn) => d.pieces.reduce((n, p) => n + (w[p.name] ?? 0) * fn(p), 0)
    console.log(`${name}: near ${sum(near, (p) => p.count)} triangles in ${sum(near, (p) => Object.keys(p.subs).length)} parts, far ${sum(far, (p) => p.count)} in ${sum(far, (p) => Object.keys(p.subs).length)} (${Date.now() - t0} ms)`)
    return { name, joints: d.joints, pieces: d.pieces.map(({ name, subs }) => ({ name, subs })) }
  })
  writeFileSync(file, JSON.stringify(list))
  const v = (a) => (Array.isArray(a) ? `{ ${a.map(r4).join(', ')} }` : r4(a))
  const hex = (c) => '#' + c.map((x) => Math.round(x * 255).toString(16).padStart(2, '0')).join('')
  writeFileSync(join(ROOT, 'src/shared/DogShapes.luau'), `-- GENERATED by tools/models/props/dogs.mjs. Don't edit by hand.
-- The dogs' joints, in studs (client/Dogs, which draws their pieces: Catalog models
-- "dogs:<breed>:<piece>"). Standing at the origin facing +z: front and hind are the right legs'
-- shoulder and hip, a1/b1 and a2/b2 the front and hind legs' two lengths, ankle its height over the
-- sole, neck and tail their roots, head the neck's top from its root, collar the collar's ring
-- from the same.
local DogShapes = {}

-- The code colour each part of a coat was uploaded in, by its role.
DogShapes.ROLES = {
${Object.entries(ROLES).map(([k, c]) => `\t${k} = "${hex(c)}",`).join('\n')}
}

DogShapes.BREEDS = {
${list.map((d) => `\t${d.name} = { ${Object.entries(d.joints).map(([k, x]) => `${k} = ${v(x)}`).join(', ')} },`).join('\n')}
}

return DogShapes
`)
}
