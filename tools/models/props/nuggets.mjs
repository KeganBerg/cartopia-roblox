// Models the Sundown Badlands' gold nuggets as real 3D meshes (Kegan, 2026-12-26, asked what the
// yellow thing in the pool was): heavy, chunky lumps of gold, three of them. Each is a distance
// field as the Catacombs' bones are (bones.mjs): a few blocks of gold, every one cut by flat faces
// with worn, rounded edges, grown into each other with tight creases between, dented and a little
// hammered all over, shaded from the field itself so faces lie flat and edges catch the light. And a
// spray of pointed quartz crystals, six-sided, for the ones still in their rock.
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
import { clamp, ellipsoid, grad, r4, smax, smin, surface } from './bones.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const LONG = 3 // studs along the longest side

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
// and `dents` pressed into it come from the seed.
function nugget(name, seed, blocks, chips, dents) {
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
  const cores = blocks.map((q) => block(q, 15, 0.09))
  const big = (x, y, z) => cores.reduce((d, g) => smin(d, g(x, y, z), 0.05), 9)
  // A point on the core's skin, some way round it.
  const skin = () => {
    const a = rnd() * Math.PI * 2, h = rnd() * 2 - 1, q = Math.sqrt(1 - h * h), d = [q * Math.cos(a), h, q * Math.sin(a)]
    let t = 3
    for (let k = 0; k < 120 && big(...d.map((v) => v * t)) > 0; k++) t -= 0.025
    return d.map((v) => v * t)
  }
  const grown = Array.from({ length: chips }, () => {
    const r = 0.2 + rnd() * 0.18
    return block([skin().map((v) => v * 0.94), [r * (1 + rnd() * 0.4), r * (0.8 + rnd() * 0.3), r * (1 + rnd() * 0.4)]], 10, 0.12)
  })
  const pressed = Array.from({ length: dents }, () => {
    const r = 0.14 + rnd() * 0.14
    return [skin().map((v) => v * (1 + r * 0.6)), [r, r, r], r]
  })
  const wide = noise(seed), fine = noise(seed + 7)
  const f = (x, y, z) => {
    let d = big(x, y, z)
    for (const g of grown) d = smin(d, g(x, y, z), 0.035)
    for (const [c, r] of pressed) d = smax(d, -ellipsoid(x, y, z, c, r), 0.05)
    return d - 0.025 * wide(x * 2.6, y * 2.6, z * 2.6) - 0.007 * fine(x * 7, y * 7, z * 7)
  }
  const from = surface(f, { lo: [-2.1, -1.7, -1.6], hi: [2.1, 1.7, 1.6], step: 0.035, err: 0.014 }, 2400)
  const used = [...new Set(from.idx)]
  const lo = [0, 1, 2].map((k) => Math.min(...used.map((v) => from.pos[v * 3 + k]))), hi = [0, 1, 2].map((k) => Math.max(...used.map((v) => from.pos[v * 3 + k])))
  const mid = lo.map((v, k) => (v + hi[k]) / 2), fit = LONG / Math.max(...hi.map((v, k) => v - lo[k]))
  const ids = new Map(), pos = [], nrm = [], idx = []
  for (const v of from.idx) {
    if (!ids.has(v)) {
      const p = from.pos.slice(v * 3, v * 3 + 3)
      ids.set(v, pos.length / 3)
      pos.push(...p.map((x, k) => r4((x - mid[k]) * fit)))
      nrm.push(...grad(f, ...p, 0.012).map((x) => Math.round(clamp(x, -1, 1) * 1000) / 1000))
    }
    idx.push(ids.get(v))
  }
  return { name, size: hi.map((v, k) => r4((v - lo[k]) * fit)), mesh: { pos, nrm, idx } }
}

// Quartz points ([foot, the way it grows, length, radius]): a six-sided prism with a pointed end,
// its foot closed too (it sits inside the gold), every face flat.
function crystals(name, list) {
  const pos = [], nrm = [], idx = []
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
  const unit = (a) => { const l = Math.hypot(...a); return a.map((v) => v / l) }
  const tri = (a, b, c) => {
    const n = unit(cross(b.map((v, k) => v - a[k]), c.map((v, k) => v - a[k])))
    for (const p of [a, b, c]) { idx.push(pos.length / 3); pos.push(...p.map(r4)); nrm.push(...n.map(r4)) }
  }
  list.forEach(([foot, way, long, r], q) => {
    const d = unit(way), u = unit(cross(d, Math.abs(d[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), v = cross(d, u)
    const at = (k, h, rr) => { const a = (k / 6) * Math.PI * 2 + q; return foot.map((x, i) => x + d[i] * h + (u[i] * Math.cos(a) + v[i] * Math.sin(a)) * rr) }
    const tip = foot.map((x, i) => x + d[i] * long + u[i] * r * 0.2)
    for (let k = 0; k < 6; k++) {
      // (Its shoulders at uneven heights, as real ones have.)
      const h = (j) => long * 0.7 + (((j % 6) * 7 + q * 3) % 5) * 0.03 * long
      const a = at(k, 0, r * 0.86), b = at(k + 1, 0, r * 0.86), c = at(k + 1, h(k + 1), r), e = at(k, h(k), r)
      tri(a, b, c)
      tri(a, c, e)
      tri(e, c, tip)
      tri(foot, b, a)
    }
  })
  const lo = [0, 1, 2].map((k) => Math.min(...pos.filter((_, i) => i % 3 === k))), hi = [0, 1, 2].map((k) => Math.max(...pos.filter((_, i) => i % 3 === k)))
  return { name, size: hi.map((v, k) => r4(v - lo[k])), mesh: { pos, nrm, idx } }
}

await MeshoptSimplifier.ready
const models = [
  nugget('a', 4217, [[[-0.4, 0, 0], [1.0, 0.8, 0.78]], [[0.66, 0.16, 0.08], [0.78, 0.66, 0.7]], [[0.15, -0.36, 0.25], [0.8, 0.5, 0.62]]], 5, 6),
  nugget('b', 90731, [[[0, -0.3, 0], [0.98, 0.78, 0.82]], [[-0.22, 0.48, 0.06], [0.72, 0.7, 0.66]], [[0.52, 0.2, -0.1], [0.58, 0.6, 0.6]]], 5, 6),
  nugget('c', 5551, [[[-0.72, -0.1, 0], [0.7, 0.62, 0.68]], [[0.05, 0.08, 0.08], [0.88, 0.76, 0.76]], [[0.84, -0.12, -0.05], [0.64, 0.52, 0.6]]], 5, 6),
  crystals('quartz', [
    [[-0.55, 0.3, 0.1], [-0.35, 1, 0.1], 1.75, 0.27],
    [[-0.7, 0.2, 0.15], [-1, 0.75, 0.35], 1.4, 0.21],
    [[-0.4, 0.35, -0.2], [0.15, 1, -0.45], 1.25, 0.19],
    [[-0.75, 0.05, -0.1], [-1, 0.2, -0.35], 1.2, 0.17],
    [[-0.5, 0.3, 0.35], [-0.35, 0.9, 0.9], 1.1, 0.15],
    [[0.7, -0.3, 0.2], [1, -0.55, 0.45], 1.0, 0.18],
    [[0.75, -0.2, 0], [1, 0.05, -0.2], 0.8, 0.13],
  ]),
]
writeFileSync(join(HERE, 'nuggets.json'), JSON.stringify(models))
for (const m of models) console.log(m.name, m.size.join(' x '), `${m.mesh.idx.length / 3} triangles`)
