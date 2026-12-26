// Models the Sundown Badlands' gold nuggets as real 3D meshes (Kegan, 2026-12-26, asked what the
// yellow thing in the pool was): heavy, chunky lumps of gold, three of them. Each is a distance
// field as the Catacombs' bones are (bones.mjs): a few blocks of gold, every one cut by flat faces
// with worn, rounded edges, grown into each other with tight creases between, and a little
// hammered all over, shaded from the field itself so faces lie flat and edges catch the light. And a
// spray of pointed quartz crystals, six-sided, for the ones still in their rock.
//
// Roblox has no gold that reads as metal: one flat colour, whatever its material, came out as yellow
// plastic by day and an orange rock by night (Studio, 2026-12-26). So the metal's own light and dark
// is part of the model: every point has a tone, deep amber down in the creases, bright on the worn
// edges and lighter towards the top, and the mesh is cut along those tones (TONES), one colour each.
//
//   node tools/models/props/nuggets.mjs
//
// Writes tools/models/props/nuggets.json (build.mjs adds each as models "nuggets:<name>",
// uploaded with the other meshes; client/DesertNuggets draws them). One unit is one stud, y up, the
// middle at the origin.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { MeshoptSimplifier } from 'meshoptimizer'
import { clamp, grad, r4, smax, smin, surface } from './bones.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const LONG = 3 // studs along the longest side
// The gold's tones, darkest first, and the tone (0 to 1) each one starts at.
const TONES = ['#a04c00', '#b86000', '#ce7400', '#e08600', '#f09806', '#fdab16', '#ffbf2c', '#ffd34c', '#ffe780']
const STARTS = [0, 0.17, 0.27, 0.37, 0.47, 0.57, 0.67, 0.78, 0.9]

// Smooth noise about -1..1 over space.
function noise(seed) {
  const at = (i, j, k) => {
    let h = Math.imul(i, 374761393) ^ Math.imul(j, 668265263) ^ Math.imul(k, 2147483647) ^ Math.imul(seed, 1274126177)
    h = Math.imul(h ^ (h >>> 13), 1274126177)
    return (((h ^ (h >>> 16)) >>> 0) / 4294967295) * 2 - 1
  }
  const ease = (t) => t * t * (3 - 2 * t), mix = (a, b, t) => a + (b - a) * t
  return (x, y, z) => {
    const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), u = ease(x - i), v = ease(y - j), w = ease(z - k)
    return mix(
      mix(mix(at(i, j, k), at(i + 1, j, k), u), mix(at(i, j + 1, k), at(i + 1, j + 1, k), u), v),
      mix(mix(at(i, j, k + 1), at(i + 1, j, k + 1), u), mix(at(i, j + 1, k + 1), at(i + 1, j + 1, k + 1), u), v),
      w,
    )
  }
}

// blocks: the lump's blocks of gold ([middle, radii]); their faces, `chips` smaller blocks on the skin
// come from the seed.
function nugget(name, seed, blocks, chips, tones = TONES, long = LONG) {
  let s = seed
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  // Faces all round, evenly spread (a spiral over the ball), each a little off and at its own depth.
  const block = ([c, r], n, worn) => {
    const turn = rnd() * 6
    const faces = Array.from({ length: n }, (_, k) => {
      const h = 1 - (2 * (k + 0.5)) / n, q = Math.sqrt(1 - h * h), a = k * 2.39996 + turn
      const d = [q * Math.cos(a), h, q * Math.sin(a)].map((v) => v + (rnd() - 0.5) * 0.45)
      const l = Math.hypot(...d)
      return [...d.map((v) => v / l), 0.8 + rnd() * 0.2]
    })
    const small = Math.min(...r)
    return (x, y, z) => {
      const px = (x - c[0]) / r[0], py = (y - c[1]) / r[1], pz = (z - c[2]) / r[2]
      let d = -9
      for (const [nx, ny, nz, o] of faces) d = smax(d, px * nx + py * ny + pz * nz - o, worn)
      return d * small
    }
  }
  const cores = blocks.map((q) => block(q, 15, 0.12))
  const big = (x, y, z) => cores.reduce((d, g) => smin(d, g(x, y, z), 0.05), 9)
  // A point on the core's skin, some way round it.
  const skin = () => {
    const a = rnd() * Math.PI * 2, h = rnd() * 2 - 1, q = Math.sqrt(1 - h * h), d = [q * Math.cos(a), h, q * Math.sin(a)]
    let t = 3
    for (let k = 0; k < 120 && big(...d.map((v) => v * t)) > 0; k++) t -= 0.025
    return d.map((v) => v * t)
  }
  const grown = Array.from({ length: chips }, () => {
    const r = 0.32 + rnd() * 0.14
    return block([skin().map((v) => v * 0.88), [r * (1 + rnd() * 0.4), r * (0.8 + rnd() * 0.3), r * (1 + rnd() * 0.4)]], 10, 0.12)
  })
  const wide = noise(seed), fine = noise(seed + 7)
  const f = (x, y, z) => {
    let d = big(x, y, z)
    for (const g of grown) d = smin(d, g(x, y, z), 0.035)
    return d - 0.025 * wide(x * 2.6, y * 2.6, z * 2.6) - 0.007 * fine(x * 7, y * 7, z * 7)
  }
  const from = surface(f, { lo: [-2.1, -1.7, -1.6], hi: [2.1, 1.7, 1.6], step: 0.035, err: 0.01 }, 3200)
  const used = [...new Set(from.idx)]
  const lo = [0, 1, 2].map((k) => Math.min(...used.map((v) => from.pos[v * 3 + k]))), hi = [0, 1, 2].map((k) => Math.max(...used.map((v) => from.pos[v * 3 + k])))
  const mid = lo.map((v, k) => (v + hi[k]) / 2), fit = long / Math.max(...hi.map((v, k) => v - lo[k]))
  // A point's tone: how open it is (a crease has gold close in front of it), how sharp the edge it's
  // on (little gold behind it), and how far it faces up.
  const tone = (p, n) => {
    const off = (h) => f(p[0] + n[0] * h, p[1] + n[1] * h, p[2] + n[2] * h) / h
    const open = Math.min(1, (off(0.12) + off(0.28) + off(0.5)) / 3)
    const edge = Math.max(0, 1 + (off(-0.1) + off(-0.2)) / 2 * -1)
    return clamp(0.56 + 0.13 * n[1] - 1.6 * (1 - open) + Math.min(0.5, 1.9 * edge), 0, 0.999)
  }
  const ids = new Map(), pts = []
  for (const v of used) {
    const p = from.pos.slice(v * 3, v * 3 + 3), n = grad(f, ...p, 0.012)
    ids.set(v, pts.length)
    pts.push({ p: p.map((x, k) => (x - mid[k]) * fit), n, t: tone(p, n) })
  }
  // (Evened out a little with its neighbours', so the tones' borders run smoothly.)
  for (let pass = 0; pass < 3; pass++) {
    const sum = pts.map((q) => [q.t * 3, 3])
    for (let i = 0; i < from.idx.length; i += 3) for (let k = 0; k < 3; k++) {
      const a = ids.get(from.idx[i + k]), b = ids.get(from.idx[i + ((k + 1) % 3)])
      sum[a][0] += pts[b].t
      sum[a][1]++
    }
    pts.forEach((q, k) => { q.t = sum[k][0] / sum[k][1] })
  }
  const subs = {}
  const put = (q, k) => {
    const sub = (subs[tones[k]] ??= { pos: [], nrm: [], idx: [], ids: new Map() })
    const key = q.p.map(r4).join()
    if (!sub.ids.has(key)) {
      const l = Math.hypot(...q.n)
      sub.ids.set(key, sub.pos.length / 3)
      sub.pos.push(...q.p.map(r4))
      sub.nrm.push(...q.n.map((x) => Math.round(clamp(x / l, -1, 1) * 1000) / 1000))
    }
    return sub.ids.get(key)
  }
  // Every triangle cut along the tones it crosses, so the tones meet in smooth lines.
  const between = (a, b, t) => {
    if (a.t > b.t) [a, b] = [b, a]
    const w = (t - a.t) / (b.t - a.t), m = (u, v) => u.map((x, k) => x + (v[k] - x) * w)
    return { p: m(a.p, b.p), n: m(a.n, b.n), t }
  }
  for (let i = 0; i < from.idx.length; i += 3) {
    let rest = [0, 1, 2].map((k) => pts[ids.get(from.idx[i + k])])
    for (let k = 0; k < tones.length && rest.length > 2; k++) {
      const top = STARTS[k + 1] ?? 2, under = [], over = []
      rest.forEach((a, j) => {
        const b = rest[(j + 1) % rest.length]
        if (a.t <= top) under.push(a)
        if (a.t >= top) over.push(a)
        if ((a.t < top && b.t > top) || (a.t > top && b.t < top)) { const c = between(a, b, top); under.push(c); over.push(c) }
      })
      const flat = under.every((q) => q.t === top)
      if (!flat) for (let j = 1; j + 1 < under.length; j++) {
        const t = [under[0], under[j], under[j + 1]].map((q) => put(q, k))
        if (new Set(t).size === 3) subs[tones[k]].idx.push(...t)
      }
      rest = over
    }
  }
  for (const sub of Object.values(subs)) delete sub.ids
  return { name, size: hi.map((v, k) => r4((v - lo[k]) * fit)), subs, deep: (p) => -f(...p.map((x, k) => x / fit + mid[k])) * fit }
}

// Milky quartz, darkest first: the rock the crystals stand in.
const MILKY = ['#8fa3c4', '#a3b5d2', '#b6c6df', '#c7d4e8', '#d6e0f0', '#e2eaf5', '#ecf1f9', '#f5f8fc', '#ffffff']
const FACETS = ['#ffffff', '#cddcf4', '#eef4ff', '#b4c8ea']

// Quartz points ([foot, the way it grows, length, radius]): a six-sided prism with a pointed end,
// its foot closed too (it sits deep inside its rock), every face flat, white to a pale blue in turn
// so it reads as cut crystal in any light.
function crystals(name, list, golds) {
  const subs = Object.fromEntries(FACETS.map((c) => [c, { pos: [], nrm: [], idx: [] }]))
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
  const unit = (a) => { const l = Math.hypot(...a); return a.map((v) => v / l) }
  const tri = (a, b, c, k) => {
    const { pos, nrm, idx } = subs[FACETS[k % FACETS.length]]
    const n = unit(cross(b.map((v, k) => v - a[k]), c.map((v, k) => v - a[k])))
    for (const p of [a, b, c]) { idx.push(pos.length / 3); pos.push(...p.map(r4)); nrm.push(...n.map(r4)) }
  }
  list.forEach(([foot, way, long, r], q) => {
    const d = unit(way), u = unit(cross(d, Math.abs(d[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), v = cross(d, u)
    const at = (k, h, rr) => { const a = (k / 6) * Math.PI * 2 + q; return foot.map((x, i) => x + d[i] * h + (u[i] * Math.cos(a) + v[i] * Math.sin(a)) * rr) }
    const tip = foot.map((x, i) => x + d[i] * long + u[i] * r * 0.2)
    for (const g of golds) for (let k = 0; k < 6; k++) if (g.deep(at(k, 0.12, r)) < 0) console.log(`crystal ${q + 1} shows its foot in ${g.name}: ${g.deep(at(k, 0.12, r)).toFixed(2)}`)
    for (let k = 0; k < 6; k++) {
      // (Its shoulders at uneven heights, as real ones have.)
      const h = (j) => long * 0.7 + (((j % 6) * 7 + q * 3) % 5) * 0.03 * long
      const a = at(k, 0, r * 0.86), b = at(k + 1, 0, r * 0.86), c = at(k + 1, h(k + 1), r), e = at(k, h(k), r)
      tri(a, b, c, k)
      tri(a, c, e, k)
      tri(e, c, tip, k * 3 + 2)
      tri(foot, b, a, k)
    }
  })
  const pos = Object.values(subs).flatMap((q) => q.pos)
  const lo = [0, 1, 2].map((k) => Math.min(...pos.filter((_, i) => i % 3 === k))), hi = [0, 1, 2].map((k) => Math.max(...pos.filter((_, i) => i % 3 === k)))
  return { name, size: hi.map((v, k) => r4(v - lo[k])), subs }
}

await MeshoptSimplifier.ready
const golds = [
  nugget('a', 62011, [[[-0.3, 0, 0], [0.9, 0.78, 0.8]], [[0.55, 0.02, 0.08], [0.72, 0.68, 0.7]], [[0.1, 0.36, -0.1], [0.62, 0.52, 0.6]]], 8),
  nugget('b', 90731, [[[0, -0.2, 0], [1.0, 0.8, 0.84]], [[-0.18, 0.42, 0.06], [0.72, 0.62, 0.66]], [[0.52, 0.12, -0.1], [0.62, 0.6, 0.62]]], 5),
  nugget('c', 777, [[[-0.5, -0.1, 0], [0.72, 0.66, 0.7]], [[0.05, 0.1, 0.08], [0.82, 0.76, 0.76]], [[0.6, -0.1, -0.05], [0.68, 0.62, 0.64]]], 8),
]
// The crystals fan out of a lump of milky quartz grown onto one end of the gold (so none shows a cut
// foot: a crystal meets its own rock, not the metal).
const rock = nugget('rock', 90731, [[[0, 0, 0], [0.9, 0.62, 0.8]], [[0.2, 0.2, 0.3], [0.6, 0.5, 0.5]]], 6, MILKY, 1.9)
const ROCK = [-0.75, 0.45, 0] // its middle
const spray = crystals('quartz', [
  [[-0.7, 0.35, 0], [-0.3, 1, 0.05], 1.95, 0.27],
  [[-0.75, 0.4, 0.05], [-1, 0.8, 0.3], 1.5, 0.21],
  [[-0.6, 0.35, -0.1], [0.3, 1, -0.5], 1.4, 0.19],
  [[-0.7, 0.4, -0.1], [-0.9, 0.5, -0.8], 1.35, 0.17],
  [[-0.65, 0.4, 0.15], [-0.25, 0.9, 0.95], 1.35, 0.17],
  [[-0.7, 0.4, 0.05], [-1, 0.05, 0.45], 1.25, 0.15],
], [{ name: 'its rock', deep: (p) => rock.deep(p.map((v, k) => v - ROCK[k])) }])
for (const [c, sub] of Object.entries(rock.subs)) {
  const to = (spray.subs[c] ??= { pos: [], nrm: [], idx: [] }), base = to.pos.length / 3
  to.pos.push(...sub.pos.map((v, k) => r4(v + ROCK[k % 3])))
  to.nrm.push(...sub.nrm)
  to.idx.push(...sub.idx.map((v) => v + base))
}
const models = [...golds, spray]
writeFileSync(join(HERE, 'nuggets.json'), JSON.stringify(models.map(({ name, size, subs }) => ({ name, size, subs }))))
for (const m of models) console.log(m.name, m.size.join(' x '), `${Object.values(m.subs).reduce((n, q) => n + q.idx.length / 3, 0)} triangles in ${Object.keys(m.subs).length} tones`)
