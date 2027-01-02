// Models the countryside's rocks, shrubs, grass, snow drifts and winter trees as real 3D meshes
// (Kegan, 2026-12-28: "noise displacement, procedural modeling, instanced foliage"). They used to
// be tipped blocks, stretched balls and wedges. Every shape is worked out here from a seed:
//
//   rocks    a few blocks cut by flat faces, their skin pushed in and out by layered noise, and
//            the snow or moss lying on them as a second mesh that follows the rock under it
//   drifts   low mounds of wind-blown snow: a steep side, a long side, rippled by noise
//   shrubs   leaves set all over a lumpy core, lit as one rounded crown; snow lies on top in winter
//   tufts    a dozen or more curved, tapering blades from one root; ferns and flowers the same way
//   trees    bare winter trees, each limb splitting into thinner ones, snow along their tops
//
// Each kind has a few variants, and the game turns, sizes and tints each one it plants, so few
// meshes make a varied land. Roblox draws copies of one mesh together, so many copies stay cheap.
//
//   node tools/models/props/nature.mjs
//
// Writes tools/models/props/nature.json (build.mjs adds each as "nature:<name>:<role>", uploaded
// with the other meshes) and src/shared/NatureShapes.luau (their boxes, for shared/Nature). One
// unit is one stud at size 1, y up, the ground at y = 0 where it meets the shape's middle.

import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { MeshoptSimplifier } from 'meshoptimizer'
import { grad, r4, smax, smin, surface } from './bones.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))

const random = (seed) => {
  let s = (seed * 7919 + 13) % 2147483647
  for (let i = 0; i < 5; i++) s = (s * 16807) % 2147483647
  return () => (s = (s * 16807) % 2147483647) / 2147483647
}
const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k]
const sub = (a, b) => add(a, b, -1)
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const unit = (a) => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l] }

// Smooth noise, -1 to 1, and layers of it (each half the size and strength of the last).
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
const layers = (n, count) => (x, y, z) => {
  let sum = 0, a = 1, f = 1
  for (let k = 0; k < count; k++) { sum += a * n(x * f, y * f, z * f); a /= 2; f *= 2.1 }
  return sum
}

// A mesh being put together: vertices with their own normals.
class Build {
  pos = []; nrm = []; idx = []
  v(p, n) { this.pos.push(...p.map(r4)); this.nrm.push(...unit(n).map((x) => Math.round(x * 1000) / 1000)); return this.pos.length / 3 - 1 }
  tri(a, b, c) { this.idx.push(a, b, c) }
}

// A field's surface, simplified, shaded from the field, without the triangles `drop` hides.
function fielded(f, shape, tris, drop) {
  const from = surface(f, shape, tris), out = new Build(), ids = new Map()
  for (let i = 0; i < from.idx.length; i += 3) {
    const t = [0, 1, 2].map((k) => from.idx[i + k]), p = t.map((v) => from.pos.slice(v * 3, v * 3 + 3))
    if (drop && drop(p)) continue
    out.tri(...t.map((v, k) => {
      if (!ids.has(v)) ids.set(v, out.v(p[k], grad(f, ...p[k], shape.soft ?? 0.02)))
      return ids.get(v)
    }))
  }
  return out
}

// ---- Rocks: about 1 stud across at size 1, a third of it in the ground ------------------------
function rock(seed, blocks, { tall = 0.75, snow = 0.055 } = {}) {
  const rnd = random(seed), n = layers(noise(seed), 3)
  const cores = blocks.map(([c, r]) => {
    const turn = rnd() * 6
    const faces = Array.from({ length: 13 }, (_, k) => {
      const h = 1 - (2 * (k + 0.5)) / 13, q = Math.sqrt(1 - h * h), a = k * 2.39996 + turn
      return [...unit([q * Math.cos(a), h, q * Math.sin(a)].map((v) => v + (rnd() - 0.5) * 0.7)), 0.74 + rnd() * 0.24]
    })
    return (x, y, z) => {
      const p = [(x - c[0]) / r, (y - c[1]) / (r * tall), (z - c[2]) / r]
      let d = -9
      for (const [a, b, e, o] of faces) d = smax(d, p[0] * a + p[1] * b + p[2] * e - o, 0.05)
      return d * r * tall
    }
  })
  const f = (x, y, z) => cores.reduce((d, g) => smin(d, g(x, y, z), 0.02), 9) - 0.03 * n(x * 3.2, y * 3.2, z * 3.2)
  const box = { lo: [-0.8, -0.35, -0.8], hi: [0.8, 0.95, 0.8], step: 0.028, err: 0.018 }
  const under = -0.24
  const cut = (x, y, z) => Math.max(f(x, y, z), under - y)
  // The snow: the rock itself lifted straight up and drawn in, so it only shows where the rock faces
  // the sky, its edge wandering with the noise.
  const edge = layers(noise(seed + 50), 2)
  const lies = (x, y, z) => f(x, y - snow * 1.9, z) + snow * (0.95 + 0.55 * edge(x * 4, y * 4, z * 4))
  return {
    stone: fielded(cut, box, 260, (t) => t.every((p) => p[1] < under + 0.02)),
    cap: fielded((x, y, z) => smax(lies(x, y, z), 0.06 - y, 0.02), box, 170, (t) => t.every((p) => f(...p) < -0.02)),
    // From far off (450 studs and more, client/Farmland), a few dozen triangles of the same two.
    farstone: fielded(cut, { ...box, err: 0.09 }, 64, (t) => t.every((p) => p[1] < under + 0.02)),
    farcap: fielded((x, y, z) => smax(lies(x, y, z), 0.06 - y, 0.02), { ...box, err: 0.09 }, 60, (t) => t.every((p) => f(...p) < -0.02)),
  }
}

// ---- Drifts: 1 stud long (x) at size 1, their edges running out under the snow around ---------
function drift(seed) {
  const n = layers(noise(seed), 3), out = new Build(), rnd = random(seed)
  const R = 7, A = 20, lean = 0.2 + rnd() * 0.12, bend = (rnd() - 0.5) * 0.5
  const height = (x, z) => {
    const q = Math.hypot(x / 0.5, (z - bend * x * x) / 0.27)
    if (q >= 1) return -0.03
    // (A crest set over to one side: long to windward, steep behind.)
    const s = (z - bend * x * x) / 0.27, crest = s < lean ? (s + 1) / (1 + lean) : (1 - s) / (1 - lean)
    const m = Math.min(1, crest * 1.25) * Math.sqrt(1 - q * q)
    return 0.105 * m * m * (3 - 2 * m) * (1 + 0.28 * n(x * 7, 1, z * 9)) - 0.03 * q ** 6
  }
  const at = (r, a) => {
    const q = 1.02 * Math.sqrt(r / R) * (1 + (r === R ? 0.1 : 0.04) * n(Math.cos(a) * 2, r, Math.sin(a) * 2)), x = 0.5 * q * Math.cos(a), z = 0.27 * q * Math.sin(a)
    return [x, z + bend * x * x]
  }
  const put = ([x, z]) => {
    const e = 0.02
    return out.v([x, height(x, z), z], [height(x - e, z) - height(x + e, z), 2 * e, height(x, z - e) - height(x, z + e)])
  }
  const mid = put([0, 0]), rings = []
  for (let r = 1; r <= R; r++) rings.push(Array.from({ length: A }, (_, k) => put(at(r, (k / A) * Math.PI * 2))))
  for (let k = 0; k < A; k++) {
    const j = (k + 1) % A
    out.tri(mid, rings[0][j], rings[0][k])
    for (let r = 1; r < R; r++) { out.tri(rings[r - 1][k], rings[r - 1][j], rings[r][j]); out.tri(rings[r - 1][k], rings[r][j], rings[r][k]) }
  }
  return { snow: out }
}

// ---- Shrubs: about 1 stud across at size 1 ------------------------------------------------------
function shrub(seed, lumps) {
  const rnd = random(seed), n = noise(seed)
  const field = (x, y, z) => lumps.reduce((d, [c, r]) => smin(d, Math.hypot(x - c[0], (y - c[1]) * 1.1, z - c[2]) - r, 0.05), 9) - 0.02 * n(x * 9, y * 9, z * 9)
  const box = { lo: [-0.7, -0.1, -0.7], hi: [0.7, 1, 0.7], step: 0.04, err: 0.03 }
  // The lumpy green mass inside: all there is of the shrub from far off, dark between its leaves near.
  const core = fielded((x, y, z) => field(x, y, z) + 0.03, box, 110, (t) => t.every((p) => p[1] < -0.04))
  const leaves = { leaf: new Build(), shade: new Build() }
  // Leaves on the crown's skin, evenly spread (a spiral), each a folded diamond lying outward and a
  // little up, shaded as the crown is under it so the whole bush is lit as one soft shape.
  const COUNT = 250, seat = [0, 0.3, 0]
  for (let k = 0; k < COUNT; k++) {
    const h = 1 - (1.42 * (k + 0.5)) / COUNT, q = Math.sqrt(Math.max(0, 1 - h * h)), a = k * 2.39996 + rnd() * 0.5
    const d = [q * Math.cos(a), h, q * Math.sin(a)]
    let t = 1
    while (t > 0.02 && field(...add(seat, d, t)) > 0) t -= 0.01
    const p = add(seat, d, t - 0.02)
    if (p[1] < 0.02) continue
    const nn = unit(grad(field, ...p, 0.05)), up = unit(add([(rnd() - 0.5) * 1.9, 0.3 + rnd() * 0.7, (rnd() - 0.5) * 1.9], nn, 0.25))
    const along = unit(add(up, nn, -dot(up, nn) * 0.72)), side = unit(cross(along, nn))
    const long = 0.115 + rnd() * 0.045, wide = long * 0.52
    const b = leaves[n(p[0] * 5, p[1] * 5 + 9, p[2] * 5) + (rnd() - 0.5) * 0.9 + p[1] * 0.5 > 0.12 ? 'leaf' : 'shade']
    const foot = add(p, along, -long * 0.35), tip = add(add(p, along, long * 0.65), nn, 0.03)
    const l = add(add(p, side, -wide), nn, -0.012), r = add(add(p, side, wide), nn, -0.012)
    const v = [foot, r, tip, l].map((x, i) => b.v(x, add(nn, side, i === 1 ? 0.35 : i === 3 ? -0.35 : 0)))
    const faces = [[v[0], v[1], v[2]], [v[0], v[2], v[3]]]
    for (const [x, y, z] of faces) {
      const P = [x, y, z].map((i) => b.pos.slice(i * 3, i * 3 + 3))
      if (dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), nn) > 0) b.tri(x, y, z)
      else b.tri(x, z, y)
    }
  }
  // Snow on the crown: thick on top, in lobes, stopping where the sides turn down.
  const edge = layers(noise(seed + 9), 2)
  const cap = fielded((x, y, z) => field(x, y - 0.13, z) + 0.052 + 0.05 * edge(x * 6, y * 6, z * 6), { ...box, soft: 0.04 }, 230, (t) => t.every((p) => field(...p) < 0.012))
  return { core, ...leaves, cap }
}

// ---- Blades: grass, ferns --------------------------------------------------------------------
// One blade: three-sided (seen from everywhere), tapering to a point, bending over as it goes.
function blade(b, foot, dir, tall, wide, lean, curl, parts = 3) {
  const out = [Math.cos(dir), 0, Math.sin(dir)], side = [-out[2], 0, out[0]]
  const spine = [], ups = []
  let p = foot
  for (let k = 0; k <= parts; k++) {
    const a = lean + (curl * k) / parts, up = [out[0] * Math.sin(a), Math.cos(a), out[2] * Math.sin(a)]
    spine.push(p); ups.push(up)
    p = add(p, up, tall / parts)
  }
  const rings = spine.slice(0, -1).map((c, k) => {
    const w = wide * (1 - (k / parts) ** 1.6), back = unit(cross(ups[k], side)), l = add(c, side, -w), r = add(c, side, w), m = add(c, back, w * 0.55)
    // (Lit mostly from above, as the grass round it is: blades lit by their own thin faces flicker.)
    const n = (s) => add([0, 1, 0], s, 0.55)
    return [b.v(l, n(add([0, 0, 0], side, -1))), b.v(r, n(side)), b.v(m, n(back))]
  })
  const tip = b.v(spine[parts], [0, 1, 0])
  const mids = rings.map((r) => [0, 1, 2].map((k) => (b.pos[r[0] * 3 + k] + b.pos[r[1] * 3 + k] + b.pos[r[2] * 3 + k]) / 3))
  const face = (x, y, z, c) => {
    const P = [x, y, z].map((i) => b.pos.slice(i * 3, i * 3 + 3)), m = P[0].map((_, k) => (P[0][k] + P[1][k] + P[2][k]) / 3)
    if (dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), sub(m, c)) > 0) b.tri(x, y, z)
    else b.tri(x, z, y)
  }
  for (let k = 0; k < rings.length; k++) for (let s = 0; s < 3; s++) {
    const t = (s + 1) % 3, r = rings[k], q = rings[k + 1]
    if (q) { const c = mids[k].map((x, i) => (x + mids[k + 1][i]) / 2); face(r[s], r[t], q[t], c); face(r[s], q[t], q[s], c) }
    else face(r[s], r[t], tip, mids[k])
  }
  return { spine, ups }
}

// A clump of grass, 1 stud tall at size 1, in two tones (or a light sprig of one, for thick grass
// made of many).
function tuft(seed, count, { spread = 0.12, thin = 0.04, wild = 1, parts = 3, one = false } = {}) {
  const rnd = random(seed), subs = one ? { blade: new Build() } : { blade: new Build(), deep: new Build() }
  for (let k = 0; k < count; k++) {
    const a = k * 2.39996 + rnd() * 0.8, r = spread * Math.sqrt((k + 0.5) / count), out = k / count
    const tall = (1.04 - 0.42 * out) * (0.8 + rnd() * 0.2)
    blade(one || k % 5 < 3 ? subs.blade : subs.deep, [Math.cos(a) * r, -0.07, Math.sin(a) * r], a, tall, thin * (0.8 + rnd() * 0.5), 0.06 + out * 0.34 * wild, (0.25 + rnd() * 0.75) * wild, parts)
  }
  return subs
}

// A fern, 1 stud from the middle to a frond's tip at size 1.
function fern(seed) {
  const rnd = random(seed), subs = { blade: new Build(), deep: new Build() }, N = 8
  for (let k = 0; k < N; k++) {
    const b = k % 2 ? subs.deep : subs.blade, a = (k / N) * Math.PI * 2 + rnd() * 0.4, long = 0.85 + rnd() * 0.3
    const { spine, ups } = blade(b, [0, -0.05, 0], a, long, 0.016, 0.35 + rnd() * 0.15, 1.35, 7)
    // Its leaflets, in pairs, longest a third of the way along.
    for (let j = 1; j < 7; j++) for (const s of [-1, 1]) {
      const c = spine[j], side = [-Math.sin(a) * s, 0, Math.cos(a) * s], size = 0.3 * Math.sin((Math.PI * (j + 0.9)) / 8.2)
      const tip = add(add(add(c, side, size), ups[j], size * 0.45), [0, -1, 0], size * 0.12), w = size * 0.24
      const v = [add(c, ups[j], -w), add(add(c, side, size * 0.45), ups[j], w * 1.9), tip, add(add(c, side, size * 0.5), ups[j], -w * 0.6)]
      for (const dir of [1, -1]) {
        const i = v.map((x) => b.v(x, [side[0] * 0.2, 1, side[2] * 0.2]))
        const up = dot(cross(sub(v[1], v[0]), sub(v[2], v[0])), [0, 1, 0]) > 0 === (dir > 0)
        for (const t of [[0, 1, 2], [0, 2, 3]]) up ? b.tri(i[t[0]], i[t[1]], i[t[2]]) : b.tri(i[t[0]], i[t[2]], i[t[1]])
      }
    }
  }
  return subs
}

// A patch of wildflowers, 1 stud across and about as tall at size 1: thin stems from a few roots, a
// cupped five-petalled bloom on each, its heart, and a few leaves at the foot.
function flowers(seed, count) {
  const rnd = random(seed), subs = { stem: new Build(), petal: new Build(), heart: new Build() }
  const flat = (b, pts, n) => {
    const i = pts.map((p) => b.v(p, n)), up = dot(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])), n) > 0
    for (let k = 2; k < i.length; k++) for (const side of [up, !up]) side ? b.tri(i[0], i[k - 1], i[k]) : b.tri(i[0], i[k], i[k - 1])
  }
  for (let k = 0; k < count; k++) {
    const a = k * 2.39996 + rnd(), r = 0.42 * Math.sqrt((k + 0.4) / count), foot = [Math.cos(a) * r * 0.75, -0.05, Math.sin(a) * r * 0.75]
    const { spine } = blade(subs.stem, foot, a, 0.55 + rnd() * 0.4, 0.011, 0.05 + rnd() * 0.12, 0.25, 2)
    const c = spine.at(-1), tip = unit([Math.cos(a) * 0.35 + (rnd() - 0.5) * 0.4, 1, Math.sin(a) * 0.35 + (rnd() - 0.5) * 0.4])
    const u = unit(cross(tip, [0, 0, 1])), v = cross(tip, u), size = 0.105 + rnd() * 0.035, turn = rnd() * 6
    for (let j = 0; j < 5; j++) {
      const at = (q, d, lift) => add(add(add(c, u, Math.cos(q) * d), v, Math.sin(q) * d), tip, lift), q = turn + (j / 5) * Math.PI * 2
      flat(subs.petal, [at(q, 0, 0), at(q - 0.5, size * 0.75, 0.018), at(q, size, 0.03), at(q + 0.5, size * 0.75, 0.018)], tip)
    }
    const ring = Array.from({ length: 5 }, (_, j) => add(add(add(c, u, Math.cos(j * 1.2566) * 0.032), v, Math.sin(j * 1.2566) * 0.032), tip, 0.008)), top = add(c, tip, 0.045)
    ring.forEach((p, j) => { const q = ring[(j + 1) % 5], i = [top, p, q].map((x) => subs.heart.v(x, tip)); dot(cross(sub(p, top), sub(q, top)), tip) > 0 ? subs.heart.tri(i[0], i[1], i[2]) : subs.heart.tri(i[0], i[2], i[1]) })
  }
  for (let k = 0; k < count + 2; k++) {
    const a = k * 2.39996 + 1.1, r = 0.32 * Math.sqrt((k + 0.5) / count)
    blade(subs.stem, [Math.cos(a) * r, -0.05, Math.sin(a) * r], a, 0.3 + rnd() * 0.2, 0.03, 0.2 + rnd() * 0.3, 0.7, 2)
  }
  return subs
}

// Tall wild grass gone to seed, 1 stud high at size 1: thin bending stems, a plump seed head along
// the end of each.
function weed(seed, count) {
  const rnd = random(seed), subs = { stem: new Build(), seed: new Build() }
  for (let k = 0; k < count; k++) {
    const a = k * 2.39996 + rnd(), r = 0.07 * Math.sqrt(k + 0.5), tall = 0.72 + rnd() * 0.32
    const { spine, ups } = blade(subs.stem, [Math.cos(a) * r, -0.05, Math.sin(a) * r], a, tall, 0.009, 0.06 + rnd() * 0.16, 0.5 + rnd() * 0.3)
    const end = spine.at(-1), up = ups.at(-1), u = unit(cross(up, [0, 0, 1])), v = cross(up, u), fat = 0.022 + rnd() * 0.008
    const at = (t, w) => Array.from({ length: 4 }, (_, j) => { const o = add(u.map((x) => x * Math.cos(j * 1.5708)), v, Math.sin(j * 1.5708)); return subs.seed.v(add(add(end, up, t), o, w), add(o, [0, 1, 0], 0.4)) })
    const foot = subs.seed.v(add(end, up, -0.17), up.map((x) => -x)), rings = [at(-0.12, fat * 0.8), at(-0.03, fat)], tip = subs.seed.v(add(end, up, 0.07), up)
    for (let j = 0; j < 4; j++) {
      const i = (j + 1) % 4
      subs.seed.tri(foot, rings[0][i], rings[0][j]); subs.seed.tri(rings[1][j], rings[1][i], tip)
      subs.seed.tri(rings[0][j], rings[0][i], rings[1][i]); subs.seed.tri(rings[0][j], rings[1][i], rings[1][j])
    }
  }
  return subs
}

// A boot's print, 1 stud from heel to toe (+z) at size 1: the pressed sole, a ball and a heel with the
// arch between, and the snow pushed up round it in a lip, with the treads' bars left standing in it.
function print(side) {
  const subs = { sole: new Build(), rim: new Build() }, U = [0, 1, 0], n = noise(90)
  const flat = (b, pts) => { const i = pts.map((p) => b.v(p, U)); for (let k = 2; k < i.length; k++) b.tri(i[0], i[k], i[k - 1]) }
  // Half its width at z, and how far its middle bends in toward the big toe.
  const wide = (z) => { const t = Math.max(0, Math.min(1, (z + 0.12) / 0.3)); return 0.135 + 0.05 * t * t * (3 - 2 * t) - 0.012 * Math.exp(-(((z + 0.08) / 0.1) ** 2)) }
  const half = (z) => wide(z) * Math.sqrt(Math.max(0, 1 - (z > 0.2 ? ((z - 0.2) / 0.3) ** 2.4 : z < -0.34 ? ((-0.34 - z) / 0.16) ** 2.4 : 0)))
  const bend = (z) => side * (0.055 * Math.max(0, z) - 0.02 * Math.cos(z * 6))
  const N = 13, zs = Array.from({ length: N }, (_, k) => -0.5 + (1 - Math.cos((k / (N - 1)) * Math.PI)) / 2)
  const loop = [...zs.map((z) => [bend(z) + half(z), z]), ...zs.slice(1, -1).reverse().map((z) => [bend(z) - half(z), z])]
  // (Wound so it faces up: seen from above, x right and z toward the toe.)
  flat(subs.sole, loop.map(([x, z]) => [x, 0.006 + 0.03 * z * z, z])) // (a little hollow: a mesh can't be quite flat)
  const M = loop.length, ring = (out, up, tip) => loop.map(([x, z], k) => {
    const a = loop[(k + M - 1) % M], b = loop[(k + 1) % M], o = unit([b[1] - a[1], 0, a[0] - b[0]]), w = out * (1 + 0.35 * n(x * 9, out * 40, z * 9))
    return subs.rim.v([x + o[0] * w, up * (1 + 0.4 * n(x * 7 + 3, 1, z * 7)), z + o[2] * w], [o[0] * tip, 1, o[2] * tip])
  })
  const rings = [ring(-0.006, 0.012, -1.2), ring(0.028, 0.05, 0), ring(0.085, -0.02, 1.2)]
  for (let r = 1; r < 3; r++) for (let k = 0; k < M; k++) {
    const j = (k + 1) % M
    for (const t of [[rings[r - 1][k], rings[r - 1][j], rings[r][j]], [rings[r - 1][k], rings[r][j], rings[r][k]]]) {
      const P = t.map((i) => subs.rim.pos.slice(i * 3, i * 3 + 3))
      cross(sub(P[1], P[0]), sub(P[2], P[0]))[1] > 0 ? subs.rim.tri(...t) : subs.rim.tri(t[0], t[2], t[1])
    }
  }
  for (const z of [0.36, 0.25, 0.14, 0.03, -0.24, -0.34]) {
    const w = half(z) * 0.78, m = bend(z), h = 0.016
    flat(subs.rim, [[m + w, 0.02, z - h], [m + w, 0.02, z + h], [m - w, 0.02, z + h], [m - w, 0.02, z - h]].map((p) => [p[0], p[1], p[2] + 0.03 * (1 - Math.abs(p[0] - m) / (w || 1))]))
  }
  return subs
}

// ---- Bare winter trees: 17.6 studs tall at size 1 (as the towns' oak, client/TownTrees) -------
// Drawn: how many levels of limb are drawn, how many sides each has and how many joints. A far
// tree is the same tree with its twigs left off and its limbs simpler, so one turns into the other
// without its shape changing.
function tree(seed, { drawn, sides, joints, reach = 1 }) {
  const bark = new Build(), snow = new Build()
  let top = 0
  // A limb: a tube through its points, thinning, closed by a point at its end.
  const limb = (pts, radii, n) => {
    // (A twig is a bare spike: three triangles, for there are dozens to a tree.)
    const twig = pts.length === 2 && n === 3, rings = []
    const first = unit(sub(pts[1], pts[0]))
    let u = unit(cross(first, Math.abs(first[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0]))
    ;(twig ? pts.slice(0, 1) : pts).forEach((p, k) => {
      const d = unit(sub(pts[Math.min(k + 1, pts.length - 1)], pts[Math.max(k - 1, 0)]))
      u = unit(add(u, d, -dot(u, d)))
      const v = cross(d, u)
      rings.push(Array.from({ length: n }, (_, j) => {
        const a = (j / n) * Math.PI * 2, o = add(u.map((x) => x * Math.cos(a)), v, Math.sin(a))
        return bark.v(add(p, o, radii[k]), o)
      }))
    })
    for (let k = 1; k < rings.length; k++) for (let j = 0; j < n; j++) {
      const i = (j + 1) % n
      bark.tri(rings[k - 1][j], rings[k - 1][i], rings[k][i]); bark.tri(rings[k - 1][j], rings[k][i], rings[k][j])
    }
    const end = pts.length - 1, d = unit(sub(pts[end], pts[end - 1])), tip = bark.v(add(pts[end], d, radii[end] * 1.5), d)
    const ring = rings.at(-1)
    for (let j = 0; j < n; j++) bark.tri(ring[j], ring[(j + 1) % n], tip)
    // Snow lying along its top, a ridge as wide as the limb, where it isn't too steep to hold any.
    let last = null
    pts.forEach((p, k) => {
      const w = unit(sub(pts[Math.min(k + 1, end)], pts[Math.max(k - 1, 0)])), flat = Math.hypot(w[0], w[2])
      if (flat < 0.5 || radii[k] < 0.045) { last = null; return }
      const side = unit([-w[2], 0, w[0]]), up = unit(cross(side, w)), top = up[1] < 0 ? up.map((x) => -x) : up
      const thick = (k === 0 || k === end ? 0.3 : 1) * (0.1 + radii[k] * 0.5), r = radii[k]
      const row = [add(add(p, side, -r * 0.92), top, r * 0.42), add(p, top, r + thick), add(add(p, side, r * 0.92), top, r * 0.42)].map((x, j) => snow.v(x, add(top, side, (j - 1) * 1.1)))
      if (last) for (let j = 0; j < 2; j++) for (const t of [[last[j], last[j + 1], row[j + 1]], [last[j], row[j + 1], row[j]]]) {
        const P = t.map((i) => snow.pos.slice(i * 3, i * 3 + 3))
        dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), top) > 0 ? snow.tri(...t) : snow.tri(t[0], t[2], t[1])
      }
      last = row
    })
  }
  const grow = (from, dir, long, r, level, id) => {
    const rnd = random(seed * 977 + id), steps = level === 0 ? 4 : level < 3 ? 3 : 1, pts = [from], radii = [r]
    let p = from, d = dir
    for (let k = 1; k <= steps; k++) {
      // (Wandering, and turning up toward the light.)
      d = unit([d[0] + (rnd() - 0.5) * 0.34, d[1] + (rnd() - 0.5) * 0.2 + (level ? 0.16 : 0.1), d[2] + (rnd() - 0.5) * 0.34])
      p = add(p, d, long / steps)
      pts.push(p); radii.push(r * (1 - (level === 0 ? 0.45 : 0.62) * (k / steps)))
    }
    if (level === 0) { radii.unshift(r * 1.45); pts.unshift(add(from, [0, -1, 0], 0.9)); radii[1] = r * 1.12 }
    for (const q of pts) top = Math.max(top, q[1])
    if (level < drawn) {
      const last = pts.length - 1, every = Array.from({ length: joints[level] + 1 }, (_, k) => Math.round((k * last) / joints[level]))
      limb(every.map((k) => pts[k]), every.map((k) => radii[k]), sides[level])
    }
    if (level === 3) return
    const kids = level === 0 ? 6 : level === 1 ? 4 : 3, turn = rnd() * 6
    const first = level === 0 ? 1 : 0
    for (let k = 0; k < kids; k++) {
      // From the upper part of the limb, one off its very end, the rest round its sides.
      const t = k === kids - 1 ? 1 : (level === 0 ? 0.5 : 0.35) + (0.6 * k) / kids, s = first + t * steps, i = Math.min(Math.floor(s), pts.length - 2), w = s - i
      const at = pts[i].map((x, j) => x + (pts[i + 1][j] - x) * w), rr = radii[i] + (radii[i + 1] - radii[i]) * w
      const axis = unit(sub(pts[i + 1], pts[i])), a = turn + k * 2.39996
      const u = unit(cross(axis, Math.abs(axis[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), v = cross(axis, u)
      const off = add(u.map((x) => x * Math.cos(a)), v, Math.sin(a)), open = k === kids - 1 ? 0.25 : (level === 0 ? 1.0 : 0.8) * reach
      grow(at, unit(add(axis, off, open)), long * (level === 0 ? 0.62 : 0.6) * (0.8 + rnd() * 0.35), rr * (k === kids - 1 ? 0.92 : 0.66), level + 1, id * 7 + k + 1)
    }
  }
  grow([0, 0, 0], [0, 1, 0], 8.2, 0.7, 0, 1)
  // To the towns' tree's height, its foot at the ground.
  for (const b of [bark, snow]) for (let i = 0; i < b.pos.length; i++) b.pos[i] = r4((b.pos[i] * 17.6) / top)
  return snow.idx.length ? { bark, snow } : { bark }
}

// ---- A Christmas wreath: 2.3 studs across at size 1, its middle at the origin, its front to -z -----
// Evergreen sprays laid round a ring, all sweeping one way, sprigs of berries, a ribbon bow with two
// tails at the foot and a dusting of snow on top. (It was eight green balls.)
function wreath(seed) {
  const rnd = random(seed), R = 0.84, r = 0.2
  const ring = (x, y, z) => Math.hypot(Math.hypot(x, y) - R, z * 1.15) - r
  const box = { lo: [-1.3, -1.3, -0.45], hi: [1.3, 1.5, 0.45], step: 0.05, err: 0.02, soft: 0.04 }
  const core = fielded(ring, box, 260), leaf = new Build(), shade = new Build(), berry = new Build(), bow = new Build(), knot = new Build()
  const both = (b, pts, n) => { // (one flat face, drawn from the side n is on)
    const i = pts.map((p, k) => b.v(p, Array.isArray(n[0]) ? n[k] : n)), m = Array.isArray(n[0]) ? n[0] : n
    for (let k = 2; k < i.length; k++) dot(cross(sub(pts[k - 1], pts[0]), sub(pts[k], pts[0])), m) > 0 ? b.tri(i[0], i[k - 1], i[k]) : b.tri(i[0], i[k], i[k - 1])
  }
  // The sprays: a twig lying along the ring, needles in pairs down it.
  const SPRAYS = 117
  for (let k = 0; k < SPRAYS; k++) {
    const a = ((k + rnd() * 0.5) / SPRAYS) * Math.PI * 2, lane = k % 3, q = [-0.95, 0, 0.95][lane] + (rnd() - 0.5) * 0.5 // round the tube: inside, front, outside
    const out = [Math.cos(a), Math.sin(a), 0], on = [-Math.sin(a), Math.cos(a), 0]
    const n = unit([out[0] * Math.sin(q), out[1] * Math.sin(q), -Math.cos(q)])
    const foot = add(out.map((x) => x * R), n, r * 0.94), side0 = unit(cross(n, on))
    const dir = unit(add(add(on, side0, (rnd() - 0.5) * 0.9 - Math.sign(q) * 0), n, 0.3 + rnd() * 0.25)), side = unit(cross(dir, n)), up = unit(cross(side, dir))
    const face = dot(up, n) > 0 ? up : up.map((x) => -x), long = 0.34 + rnd() * 0.12, to = rnd() + n[1] * 0.25 > 0.45 ? leaf : shade
    for (let j = 0; j < 6; j++) for (const s of [-1, 1]) {
      const at = add(foot, dir, long * (0.05 + j * 0.15)), len = 0.17 * (1 - j * 0.07)
      const tip = add(add(add(at, side, s * len * 0.72), dir, len * 0.72), face, 0.025), w = 0.02
      both(to, [add(at, dir, -w), tip, add(at, dir, w * 2.2)], [add(face, side, s * 0.3), add(n, face, 0.6), add(face, side, s * 0.3)])
    }
    both(to, [add(add(foot, dir, long * 0.8), side, -0.018), add(foot, dir, long * 1.2), add(add(foot, dir, long * 0.8), side, 0.018)], face)
  }
  // Berries, in threes.
  const ball = (b, c, rad) => {
    const N = 7, rows = [-0.62, 0.1, 0.72].map((h) => Array.from({ length: N }, (_, j) => { const t = (j / N) * Math.PI * 2 + h, w = Math.sqrt(1 - h * h), d = [w * Math.cos(t), w * Math.sin(t), -h]; return b.v(add(c, d, rad), d) }))
    const top = b.v(add(c, [0, 0, -1], rad), [0, 0, -1])
    const t = (x, y, z) => { const P = [x, y, z].map((i) => b.pos.slice(i * 3, i * 3 + 3)); dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), sub(P[0], c)) > 0 ? b.tri(x, y, z) : b.tri(x, z, y) }
    for (let j = 0; j < N; j++) { const i = (j + 1) % N; for (const g of [0, 1]) { t(rows[g][j], rows[g][i], rows[g + 1][i]); t(rows[g][j], rows[g + 1][i], rows[g + 1][j]) } t(rows[2][j], rows[2][i], top) }
  }
  for (const a of [0.25, 1.12, 2.05, 2.95, 3.85, 5.55]) {
    for (let j = 0; j < 3; j++) { const t = a * 2 + (j / 3) * Math.PI * 2; ball(berry, [Math.cos(a) * R + Math.cos(t) * 0.07, Math.sin(a) * R + Math.sin(t) * 0.07, -r - 0.09 - 0.02 * j], 0.068) }
  }
  // The bow: two plump loops pinched at the knot, and two tails cut to a V.
  const C = [0, -R + 0.02, -r - 0.16]
  for (const s of [-1, 1]) {
    const K = 9, M = 10, rings = []
    for (let k = 0; k <= K; k++) {
      const t = k / K, x = 0.05 + 0.55 * t, hgt = 0.065 + 0.17 * Math.sin(Math.min(1, t * 1.18) * Math.PI * 0.78) * (t > 0.85 ? Math.sqrt(Math.max(0, 1 - ((t - 0.85) / 0.15) ** 2)) * 0.5 + 0.5 : 1), deep = 0.05 + 0.08 * Math.sin(t * Math.PI * 0.85)
      const y = 0.17 * t - 0.03 * t * t
      rings.push(Array.from({ length: M }, (_, j) => {
        const q = (j / M) * Math.PI * 2, crease = 1 - 0.3 * Math.exp(-((Math.cos(q)) ** 2) * 9) * (Math.sin(q) < 0 ? 1 : 0) * (1 - t * 0.6)
        return bow.v([C[0] + s * x, C[1] + y + hgt * Math.cos(q), C[2] + deep * Math.sin(q) * crease], [s * (t - 0.45) * 0.6, Math.cos(q), Math.sin(q) * 1.5])
      }))
    }
    const mid = (r0) => r0.reduce((m, i) => m.map((x, e) => x + bow.pos[i * 3 + e] / r0.length), [0, 0, 0])
    const t3 = (x, y, z, c) => { const P = [x, y, z].map((i) => bow.pos.slice(i * 3, i * 3 + 3)); dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), sub(P[0], c)) > 0 ? bow.tri(x, y, z) : bow.tri(x, z, y) }
    for (let k = 1; k <= K; k++) for (let j = 0; j < M; j++) { const i = (j + 1) % M, c = mid([...rings[k - 1], ...rings[k]]); t3(rings[k - 1][j], rings[k - 1][i], rings[k][i], c); t3(rings[k - 1][j], rings[k][i], rings[k][j], c) }
    const last = rings[K], c = mid(last), tip = bow.v(add(c, [s, 0.2, 0], 0.03), [s, 0, 0])
    for (let j = 0; j < M; j++) t3(last[j], last[(j + 1) % M], tip, add(c, [s, 0, 0], -0.2))
    // A tail: a ribbon that swings out and waves.
    const T = 6, at = (t) => [C[0] + s * (0.04 + 0.27 * t + 0.03 * Math.sin(t * 6)), C[1] - 0.04 - 0.72 * t, C[2] + 0.07 + 0.045 * Math.sin(t * 7 + s)]
    for (let k = 0; k < T; k++) {
      const row = (t) => { const p = at(t), w = 0.05 + 0.06 * t, d = [Math.cos(0.35), s * Math.sin(0.35), 0]; return [add(p, d, -w), add(p, d, w)] }
      const [a, b] = row(k / T), [d, e] = row((k + 1) / T), tilt = [0, 0.5 * Math.cos(((k + 0.5) / T) * 7 + s), -1], m = add(a, sub(b, a), 0.5), end = add(d, sub(e, d), 0.5)
      for (const z of [1, -1]) {
        const n = tilt.map((x) => x * z)
        if (k < T - 1) both(bow, [a, b, e, d], n)
        else { const notch = add(end, sub(m, end), 0.75); both(bow, [a, m, notch, d], n); both(bow, [m, b, e, notch], n) }
      }
    }
  }
  ball(knot, add(C, [0, 0, 1], 0.0), 0.12)
  // Snow on its top, thinning down the sides.
  const edge = layers(noise(seed + 5), 2)
  const snow = fielded((x, y, z) => smax(ring(x, y - 0.1, z) + 0.035 + 0.045 * edge(x * 5, y * 5, z * 5), 0.46 - y + 0.12 * edge(x * 3, 2, z * 3), 0.05), box, 230, (t) => t.every((p) => ring(...p) < 0.0))
  return { core, leaf, shade, berry, bow, knot, snow }
}

// ---- Trees in leaf: 17.6 studs tall at size 1, as the bare ones -----------------------------------
// A trunk that splits into limbs, each ending in its own clump of leaves, so the crown is lumpy and
// open underneath. Clumps: [x, y, z, r]. Leaves: `count` folded ones `long` studs, in two tones over a
// dark core. (They were a pole with smooth balls on it: Kegan, 2027-01-02, "Trees look awful".)
function limb(b, pts, radii, n) {
  const rings = []
  const first = unit(sub(pts[1], pts[0]))
  let u = unit(cross(first, Math.abs(first[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0]))
  pts.forEach((p, k) => {
    const d = unit(sub(pts[Math.min(k + 1, pts.length - 1)], pts[Math.max(k - 1, 0)]))
    u = unit(add(u, d, -dot(u, d)))
    const v = cross(d, u)
    rings.push(Array.from({ length: n }, (_, j) => {
      const a = (j / n) * Math.PI * 2, o = add(u.map((x) => x * Math.cos(a)), v, Math.sin(a))
      return b.v(add(p, o, radii[k]), o)
    }))
  })
  for (let k = 1; k < rings.length; k++) for (let j = 0; j < n; j++) {
    const i = (j + 1) % n
    b.tri(rings[k - 1][j], rings[k - 1][i], rings[k][i]); b.tri(rings[k - 1][j], rings[k][i], rings[k][j])
  }
}
function leafy(seed, clumps, { count, long, sides, core: coreTris, fork = 5.6, step = 0.42, reach = 6.6 }) {
  const rnd = random(seed), n = layers(noise(seed), 2), bark = new Build()
  // The trunk, flared at its foot, leaning a little one way and back.
  const sway = [(rnd() - 0.5) * 0.9, (rnd() - 0.5) * 0.9]
  const at = (y) => [sway[0] * Math.sin((y / fork) * 2.2), y, sway[1] * Math.sin((y / fork) * 2.2)]
  const ys = sides > 5 ? [-0.9, 0.05, 0.6, 1.6, fork * 0.6, fork] : [-0.9, 0.5, fork]
  limb(bark, ys.map(at), ys.map((y) => (y < 0.1 ? 1.12 : y < 1 ? 0.82 : 0.72 - 0.16 * (y / fork))), sides)
  for (const [x, y, z, r] of clumps) {
    const end = [x * 0.8, y, z * 0.8], from = at(fork * (0.8 + 0.2 * rnd()))
    const mid = add([0, 0, 0].map((_, k) => from[k] * 0.55 + end[k] * 0.45), [0, -0.35 - rnd() * 0.5, 0]), R = 0.24 + r * 0.055
    limb(bark, sides > 5 ? [from, mid, end] : [from, end], sides > 5 ? [R * 1.35, R, R * 0.35] : [R * 1.2, R * 0.4], Math.max(3, sides - 3))
  }
  // Flat-bottomed clumps that run a little into each other.
  const field = (x, y, z) => clumps.reduce((d, [a, b, c, r]) => {
    const up = y - b
    return smin(d, Math.hypot(x - a, up * (up < 0 ? 1.7 : 1.12), z - c) - r, 0.5)
  }, 99) - 0.35 * n(x * 0.45, y * 0.45, z * 0.45)
  const R = 8.5, box = { lo: [-R, 4, -R], hi: [R, 19, R], step, err: 0.25 }
  const core = fielded((x, y, z) => field(x, y, z) + long * 0.28, { ...box, soft: 0.3 }, coreTris)
  const leaf = new Build(), shade = new Build()
  const total = clumps.reduce((t, c) => t + c[3] ** 2, 0)
  for (const [a, b, c, r] of clumps) {
    const each = Math.round((count * r * r) / total)
    for (let k = 0; k < each; k++) {
      const h = 1 - (2 * (k + 0.5)) / each, q = Math.sqrt(1 - h * h), t = k * 2.39996 + rnd() * 0.5
      const d = [q * Math.cos(t), h, q * Math.sin(t)], seat = [a, b, c]
      let far = r * 1.6
      while (far > 0.1 && field(...add(seat, d, far)) > 0) far -= 0.08
      const p = add(seat, d, far)
      // (Not inside the next clump along.)
      if (clumps.some(([x, y, z, o]) => (x !== a || y !== b || z !== c) && Math.hypot(p[0] - x, (p[1] - y) * (p[1] < y ? 1.7 : 1.12), p[2] - z) < o * 0.78)) continue
      const nn = unit(grad(field, ...p, 0.25)), hang = unit(add([(rnd() - 0.5) * 1.5, -0.55 - rnd() * 0.5, (rnd() - 0.5) * 1.5], nn, 0.45))
      const along = unit(add(hang, nn, -dot(hang, nn) * 0.5)), side = unit(cross(along, nn)), size = long * (0.78 + rnd() * 0.5), wide = size * 0.46
      // Lighter where the light falls, darker underneath and here and there.
      const to = nn[1] * 0.75 + (rnd() - 0.5) * 0.9 + n(p[0] * 0.5, p[1] * 0.5 + 7, p[2] * 0.5) * 0.35 > 0.1 ? leaf : shade
      const foot = add(p, along, -size * 0.4), tip = add(add(p, along, size * 0.6), nn, size * 0.16)
      const l = add(add(p, side, -wide), nn, -size * 0.03), rr = add(add(p, side, wide), nn, -size * 0.03), m = add(p, nn, size * 0.13)
      const v = [foot, rr, tip, l, m].map((x, i) => to.v(x, add(nn, side, i === 1 ? 0.3 : i === 3 ? -0.3 : 0)))
      for (const [x, y, z] of false ? [[v[0], v[1], v[4]], [v[1], v[2], v[4]], [v[2], v[3], v[4]], [v[3], v[0], v[4]]] : [[v[0], v[1], v[2]], [v[0], v[2], v[3]]]) {
        const P = [x, y, z].map((i) => to.pos.slice(i * 3, i * 3 + 3))
        dot(cross(sub(P[1], P[0]), sub(P[2], P[0])), nn) > 0 ? to.tri(x, y, z) : to.tri(x, z, y)
      }
    }
  }
  // To the bare trees' height, all by one measure.
  let top = 0
  for (const b of [leaf, shade, core]) for (let i = 1; i < b.pos.length; i += 3) top = Math.max(top, b.pos[i])
  const subs = { bark, core, leaf, shade }
  // (And no wider than client/TownTrees.REACH, which keeps the boughs off the roads.)
  let out = 0
  for (const b of [leaf, shade]) for (let i = 0; i < b.pos.length; i += 3) out = Math.max(out, Math.hypot(b.pos[i], b.pos[i + 2]))
  const up = 17.6 / top, across = Math.min(up, reach / out)
  for (const b of Object.values(subs)) for (let i = 0; i < b.pos.length; i++) b.pos[i] = r4(b.pos[i] * (i % 3 === 1 ? up : across))
  // Four places for fruit to hang, half out of the leaves on a clump's outer side.
  subs.leaf.fruit = clumps.slice(1, 5).map(([x, y, z, r]) => {
    const q = Math.hypot(x, z), d = [x / q, 0, z / q]
    let far = r * 1.6
    while (far > 0.1 && field(...add([x, y - r * 0.1, z], d, far)) > 0) far -= 0.05
    const p = add([x, y - r * 0.1, z], d, far)
    return [p[0] * across, p[1] * up, p[2] * across].map(r4)
  })
  return subs
}

// ---- Pines: 17.5 studs tall at size 1 --------------------------------------------------------------
// Whorls of drooping boughs up a tapering trunk, each bough its own ragged fan of needles: light at
// its tip, dark toward the trunk and underneath. `snow`: what lies along the boughs in winter.
function pine(seed, { tiers, boughs, wide = 1, fine = true }) {
  const rnd = random(seed), subs = { bark: new Build(), leaf: new Build(), shade: new Build(), snow: new Build() }, TOP = 17.5
  limb(subs.bark, fine ? [[0, -0.9, 0], [0, 0.1, 0], [0, 1, 0], [0, 15, 0]] : [[0, -0.9, 0], [0, 0.6, 0], [0, 15, 0]], fine ? [1.15, 0.85, 0.62, 0.1] : [1, 0.7, 0.1], fine ? 7 : 4)
  const face = (b, pts, n) => {
    const i = pts.map((p) => b.v(p, n)), up = dot(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])), n) > 0
    for (let k = 2; k < i.length; k++) up ? b.tri(i[0], i[k - 1], i[k]) : b.tri(i[0], i[k], i[k - 1])
  }
  for (let t = 0; t < tiers; t++) {
    const f = t / (tiers - 1), y = 4.9 + (TOP - 5.8) * f ** 0.94, reach = wide * (5 * (1 - f) ** 0.86 + 0.75), many = Math.max(5, Math.round(boughs * (1 - 0.45 * f)))
    for (let k = 0; k < many; k++) {
      const a = ((k + (t % 2) * 0.5 + (rnd() - 0.5) * 0.35) / many) * Math.PI * 2, L = reach * (0.84 + rnd() * 0.3), rise = 0.9 - 0.2 * rnd(), drop = L * (0.3 + 0.1 * rnd()) 
      const o = [Math.cos(a), 0, Math.sin(a)], s = [-o[2], 0, o[0]], W = ((Math.PI * reach) / many) * 1.12
      const p = (q, w, lift = 0) => [o[0] * q * L + s[0] * w, y + rise - drop * q * (0.55 + 0.75 * q) + lift, o[2] * q * L + s[2] * w]
      const up = unit(add([0, 1, 0], o, 0.55)), left = unit(add(up, s, -0.55)), right = unit(add(up, s, 0.55))
      // (A ridge down its middle, its edges lower and cut into fingers.)
      const ridge = [0.02, 0.45, 0.78, 1].map((q) => p(q, 0, 0.16)), sag = -0.34 * (L / 6 + 0.3)
      for (const [e, n] of [[-1, left], [1, right]]) {
        const A = p(0.3, e * W * 0.5, sag), B = p(0.62, e * W * 0.86, sag * 1.5), C = p(0.64, e * W * 0.42, sag * 0.7), D = p(0.9, e * W * 0.5, sag * 1.4)
        face(subs.shade, [ridge[0], A, ridge[1]], n)
        face(subs.shade, [ridge[1], A, C], n)
        face(subs.leaf, [A, B, C], n)
        face(subs.leaf, [ridge[1], C, ridge[2]], n)
        face(subs.leaf, [C, D, ridge[2]], n)
        face(subs.leaf, [ridge[2], D, ridge[3]], n)
        // Its dark underside.
        const under = unit(add([0, -1, 0], o, 0.3))
        face(subs.shade, [ridge[0], ridge[1], A], under)
        face(subs.shade, [A, B, ridge[1]], under)
        face(subs.shade, [ridge[1], D, ridge[3]], under)
      }
      // Snow along its back, a soft ridge narrowing to the tip.
      const w = W * 0.44, h = 0.17
      for (const [e, n] of [[-1, left], [1, right]]) {
        const c = [p(0.22, 0, 0.16 + h), p(0.6, 0, 0.16 + h * 1.3), p(0.93, 0, 0.17)], r = [p(0.3, e * w * 0.8, sag * 0.5 + 0.06), p(0.62, e * w, sag * 0.75 + 0.06)]
        face(subs.snow, [c[0], r[0], c[1]], n); face(subs.snow, [c[1], r[0], r[1]], n); face(subs.snow, [c[1], r[1], c[2]], n)
      }
    }
  }
  // The leader at the very top.
  for (let j = 0; j < 5; j++) {
    const q = (k) => [Math.cos((k / 5) * 6.2832) * 0.5 * wide, TOP - 1.9, Math.sin((k / 5) * 6.2832) * 0.5 * wide], n = unit([Math.cos(((j + 0.5) / 5) * 6.2832), 0.5, Math.sin(((j + 0.5) / 5) * 6.2832)])
    face(subs.leaf, [q(j), q(j + 1), [0, TOP, 0]], n)
  }
  return subs
}

// ------------------------------------------------------------------------------------------------
await MeshoptSimplifier.ready
const FULL = { drawn: 4, sides: [7, 5, 3, 3], joints: [5, 3, 2, 1] }, FAR = { drawn: 3, sides: [4, 3, 3], joints: [2, 2, 1] }
const kit = {
  rockA: rock(11, [[[0, 0.12, 0], 0.5], [[0.24, 0, 0.16], 0.36]]),
  rockB: rock(27, [[[-0.1, 0.16, 0], 0.46], [[0.22, 0.02, -0.12], 0.4], [[0.02, 0, 0.3], 0.3]], { tall: 0.9 }),
  rockC: rock(43, [[[0, 0.02, 0], 0.56], [[-0.26, 0.04, 0.12], 0.36]], { tall: 0.55 }),
  rockD: rock(58, [[[0.02, 0.24, 0.02], 0.44], [[-0.2, 0, -0.16], 0.42]], { tall: 1.05 }),
  driftA: drift(3), driftB: drift(8), driftC: drift(21),
  shrubA: shrub(5, [[[0, 0.36, 0], 0.36], [[0.27, 0.24, 0.1], 0.25], [[-0.2, 0.25, 0.2], 0.27], [[-0.08, 0.25, -0.26], 0.25]]),
  shrubB: shrub(17, [[[-0.12, 0.34, 0], 0.33], [[0.2, 0.42, 0.04], 0.28], [[0.05, 0.22, 0.27], 0.25], [[0.16, 0.2, -0.26], 0.24], [[-0.32, 0.2, -0.1], 0.2]]),
  shrubC: shrub(31, [[[0, 0.28, 0], 0.32], [[0.32, 0.22, -0.05], 0.24], [[-0.33, 0.24, 0.05], 0.25], [[0, 0.22, 0.24], 0.23]]),
  tuftA: tuft(2, 17), tuftB: tuft(9, 13, { wild: 1.35 }), tuftC: tuft(14, 21, { spread: 0.2, wild: 1.15 }),
  sprigA: tuft(5, 8, { parts: 2, one: true, thin: 0.055, wild: 1.2 }), sprigB: tuft(23, 7, { parts: 2, one: true, thin: 0.06, wild: 1.45 }),
  fernA: fern(4), fernB: fern(13),
  flowerA: flowers(7, 9), flowerB: flowers(23, 7),
  weedA: weed(3, 9), weedB: weed(12, 7),
  printL: print(-1), printR: print(1),
  wreathA: wreath(12),
  treeA: tree(6, FULL), treeB: tree(19, { ...FULL, reach: 0.85 }), treeC: tree(35, { ...FULL, reach: 1.2 }),
  farA: tree(6, FAR), farB: tree(19, { ...FAR, reach: 0.85 }), farC: tree(35, { ...FAR, reach: 1.2 }),
  ...Object.fromEntries(Object.entries({
    A: [52, [[0, 14, 0, 3.5], [3.9, 11.3, 0.8, 3], [-3.5, 11.6, 1.6, 3.1], [0.6, 11, -3.9, 2.9], [-0.9, 10.6, 3.9, 2.7], [-3, 9.4, -2.7, 2.3]]],
    B: [67, [[0.3, 15.4, 0.2, 3.2], [2.6, 12.2, 1.6, 3.1], [-2.8, 12.6, -0.6, 3.1], [0.4, 11.4, -2.9, 2.8], [-1.2, 9.9, 2.9, 2.6], [2.8, 9.3, -1.6, 2.2]]],
    C: [83, [[-0.8, 12.9, 0.3, 3.5], [4.6, 11, -0.5, 3.1], [-4.7, 10.9, -0.9, 3], [1.5, 10.9, 4.1, 3], [-1.4, 10.7, -4.2, 2.9], [3.2, 9.4, -3.6, 2.2], [-3.4, 9.3, 3.2, 2.4]]],
  }).flatMap(([k, [seed, clumps]]) => [
    [`leafy${k}`, leafy(seed, clumps, { count: 1500, long: 1.02, sides: 8, core: 300 })],
    [`leafyFar${k}`, leafy(seed, clumps, { count: 260, long: 2, sides: 4, core: 120 })],
  ])),
  // (For the sidewalks: taller trunks and slim crowns, over people's heads and clear of the awnings.)
  ...Object.fromEntries(Object.entries({
    A: [101, [[0, 15, 0, 2.6], [1.9, 13.2, 0.7, 2.3], [-1.8, 13.4, 0.8, 2.3], [0.2, 13, -2, 2.2], [-0.3, 12.4, 1.9, 1.9]]],
    B: [118, [[0.2, 15.4, -0.1, 2.4], [1.5, 13.9, 1.3, 2.2], [-1.9, 13.8, -0.4, 2.3], [0.9, 12.7, -1.8, 2.1], [-0.7, 12.3, 1.7, 1.9]]],
  }).flatMap(([k, [seed, clumps]]) => [
    [`street${k}`, leafy(seed, clumps, { count: 1050, long: 0.95, sides: 8, core: 220, fork: 8, reach: 4.4 })],
    [`streetFar${k}`, leafy(seed, clumps, { count: 190, long: 1.8, sides: 4, core: 90, fork: 8, reach: 4.4 })],
  ])),
  pineA: pine(71, { tiers: 14, boughs: 15 }), pineB: pine(94, { tiers: 15, boughs: 13, wide: 0.84 }),
  pineFarA: pine(71, { tiers: 11, boughs: 7, fine: false }), pineFarB: pine(94, { tiers: 11, boughs: 6, wide: 0.84, fine: false }),
}
const list = [], lines = [], fruit = []
for (const [name, subs] of Object.entries(kit)) {
  const meshes = [], boxes = []
  for (const [role, b] of Object.entries(subs)) {
    const lo = [9e9, 9e9, 9e9], hi = [-9e9, -9e9, -9e9]
    for (const v of new Set(b.idx)) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], b.pos[v * 3 + k]); hi[k] = Math.max(hi[k], b.pos[v * 3 + k]) }
    meshes.push({ role, pos: b.pos, nrm: b.nrm, idx: b.idx })
    boxes.push(`${role} = { ${[...lo.map((x, k) => (x + hi[k]) / 2), ...lo.map((x, k) => hi[k] - x)].map(r4).join(', ')} }`)
  }
  list.push({ name, meshes })
  if (subs.leaf?.fruit) fruit.push(`\t${name} = { ${subs.leaf.fruit.map((p) => `{ ${p.join(', ')} }`).join(', ')} },`)
  lines.push(`\t${name} = { ${boxes.join(', ')} },`)
  console.log(name, meshes.map((m) => `${m.role} ${m.idx.length / 3}`).join(', '))
}
writeFileSync(join(HERE, 'nature.json'), JSON.stringify(list))
writeFileSync(join(HERE, '../../../src/shared/NatureShapes.luau'), `-- GENERATED by tools/models/props/nature.mjs. Don't edit by hand.
-- The countryside's rocks, drifts, shrubs, grass, ferns and bare trees (shared/Nature lays them out):
-- each mesh's middle x y z and size w h d at size 1, the ground at y = 0. Each is the Catalog model
-- "nature:<name>:<role>".
return {
${lines.join('\n')}
}
`)
writeFileSync(join(HERE, '../../../src/shared/NatureFruit.luau'), `-- GENERATED by tools/models/props/nature.mjs. Don't edit by hand.
-- Where fruit hangs on each tree in leaf (x y z at size 1, from its foot): shared/FarmProps' orchards.
return {
${fruit.join('\n')}
}
`)
