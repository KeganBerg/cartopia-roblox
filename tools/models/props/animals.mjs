// Models the farm animals and the wild ones about the land (Kegan, 2026-12-26, after the dogs: the
// old ones were boxes and balls): shaped as the dogs are (dogs.mjs: distance fields melted
// together, turned into triangles, simplified, each coat colour a mesh of its own).
//
//   node tools/models/props/animals.mjs            (ONLY=cow,pig remakes just those)
//
// Writes tools/models/props/animals.json (build.mjs adds each mesh as a model
// "animals:<kind>:<piece>:<role>", uploaded with the other meshes) and src/shared/AnimalShapes.luau
// (each mesh's box, and the joints it turns on). One unit is one stud, feet on y = 0. They're
// shaped facing +z here and written out facing -z, the way shared/FarmProps' animals face.

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'
import { C, E, S, chain, clamp, cut, grad, len3, meld, meldLight, place, r4, smax, smin, union } from './bones.mjs'
import { add3, both, box, fur, lerp, lineOn, locks, onto, piece, tufts } from './dogs.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../..')
const { MeshoptSimplifier } = createRequire(join(ROOT, 'tools/models/package.json'))('meshoptimizer')

// ---------------------------------------------------------------------------------------------
// Helpers. A kind is { joints, parts: [{ name, bone, at, sides?, ... }] }: a part's meshes are shaped
// about its joint `at`; `mirror` parts are drawn at -x as well (they're the same either side).

const floor = (f, y0, k = 0.03) => (x, y, z) => smax(f(x, y, z), y0 - y, k)
const all = () => -1
// Rounded blotches: ellipsoids with a wandering edge.
const blots = (list, amp = 0.12, k = 2.1) => (x, y, z) => {
  let d = 1e9
  for (const [c, r] of list) d = Math.min(d, E(c, r)(x, y, z))
  return d + amp * Math.sin(x * k + y * 1.3 * k) * Math.sin(z * k * 1.2 + y * k * 0.7) + amp * 0.4 * Math.sin(z * k * 3.1 + x * k * 2.3)
}
const shift = (f, o) => (x, y, z) => f(x - o[0], y - o[1], z - o[2])
// An eye set in the side of a head: a dark ball with a glint, its middle at p pulled to the surface.
function eyes(f, p, r, look = 0.75, tris = 160) {
  const out = []
  for (const e of [-1, 1]) {
    const c = add3(onto(f, [p[0] * e, p[1], p[2]]), [-e * r * 0.45 * look, 0, -r * 0.45 * (1 - look)])
    out.push({ role: 'eye', f: S(c, r), ...box(c, r * 1.4), step: r / 4, tris, err: r * 0.03 })
    const g = add3(c, [e * r * 0.78 * look, r * 0.42, r * (0.35 + 0.5 * (1 - look))])
    out.push({ role: 'glint', f: S(g, r * 0.24), ...box(g, r * 0.5), step: r / 7, tris: 20, err: r * 0.05 })
  }
  return out
}
// A smooth curve through points (a horn, a crest), its thickness running through r, in n lengths.
const curve = (k, pts, r, n = 12) => {
  const at = (list, t) => {
    const i = Math.min(pts.length - 2, Math.floor(t)), u = t - i, [p0, p1, p2, p3] = [-1, 0, 1, 2].map((d) => list[clamp(i + d, 0, list.length - 1)])
    return p1.map((v, j) => v + 0.5 * u * (p2[j] - p0[j] + u * (2 * p0[j] - 5 * v + 4 * p2[j] - p3[j] + u * (3 * (v - p2[j]) + p3[j] - p0[j]))))
  }
  const ts = Array.from({ length: n + 1 }, (_, i) => (i / n) * (pts.length - 1))
  return chain(k, ts.map((t) => at(pts, t)), ts.map((t) => at(r.map((v) => [v]), t)[0]))
}
// A mark lying flush on a shape, as if painted on (a nostril).
const painted = (f, marks, proud = 0.01) => (x, y, z) => smax(marks(x, y, z), Math.max(f(x, y, z) - proud, -0.05 - f(x, y, z)), 0.006)
const extra = (role, f, c, r, tris, step = 0.05) => ({ role, f, ...box(c, r), tris, step, err: step * 0.3 })

// ---------------------------------------------------------------------------------------------
// The four-legged ones, from their proportions.

// A leg in two lengths, the same either side: top (from the shoulder or hip joint) and shin (from
// the knee), ending in a cloven or a round hoof. `hind` legs have the hock's backward joint.
function legs(k) {
  const { top, shin, r, hoof, cloven, hind } = k
  const [r1, r2, r3, r4_] = r
  const upper = hind
    ? union(r1 * 0.5, C([0, 0.1, 0], [0, -top, 0], r1, r2), E([0, -top * 0.25, -r1 * 0.25], [r1 * 0.95, top * 0.5, r1 * 1.22]))
    : union(r1 * 0.4, C([0, 0.1, 0], [0, -top, 0], r1, r2), S([0, -top, 0.02], r2))
  const hock = [0, -shin * 0.36, -r2 * 0.95]
  const cannon = hind ? union(r3 * 0.6, C([0, 0, 0], hock, r2 * 0.96, r3 * 1.2), S(hock, r3 * 1.32), C(hock, [0, -shin + hoof, -r2 * 0.25], r3, r3 * 0.95)) : union(r3 * 0.5, S([0, 0, 0.02], r2), C([0, 0, 0], [0, -shin * 0.35, 0], r2 * 0.92, r3 * 1.12), C([0, -shin * 0.35, 0], [0, -shin + hoof, 0], r3 * 1.12, r3 * 0.95))
  const foot = [0, -shin + hoof * 0.5, hind ? -r2 * 0.05 : r4_ * 0.18]
  let hoofF = union(r3 * 0.35, S([0, -shin + hoof * 1.15, foot[2] - r4_ * 0.15], r4_ * 0.86), (x, y, z) => {
    // Wider at the sole than at the top.
    const t = clamp((y + shin) / hoof, 0, 1.2)
    return smax(len3(x / (r4_ * lerp(1.05, 0.82, t)), (z - foot[2]) / (r4_ * lerp(1.25, 0.85, t)), 0) * r4_ - r4_, Math.abs(y - foot[1]) - hoof * 0.5, hoof * 0.12)
  })
  if (cloven) hoofF = cut(r4_ * 0.12, hoofF, (x, y, z) => smax(Math.abs(x) - r4_ * 0.09, foot[2] - z - r4_ * 0.1, 0.02))
  const lower = floor(union(r3 * 0.5, cannon, hoofF), -shin, hoof * 0.06)
  const w = Math.max(r1 * 1.5, r4_ * 1.5)
  return [
    { f: upper, lo: [-w, -top - r2 * 1.5, -w * 1.25], hi: [w, r1 * 1.4 + 0.1, w * 1.25] },
    { f: lower, lo: [-w * 0.8, -shin - 0.05, -w], hi: [w * 0.8, r2 * 1.4, w], hoofY: -shin + hoof },
  ]
}

function quad(q) {
  const parts = []
  const step = q.step ?? 0.075, fine = q.fine ?? 0.17, err = q.err ?? 0.014
  const add = (name, bone, at, spec, more = {}) => parts.push({ name, bone, at, ...more, ...spec })
  // (The neck grows out of the body in one soft curve, each piece with its half of it, and the legs
  // take the light with the body, so no seam shows where they meet.)
  const melt = q.melt ?? 0.5, [, ny, nz] = q.neck
  const bodyF = q.body.f, headF = q.head.f
  const headOn = (x, y, z) => headF(x, y - ny, z - nz), bodyOn = (x, y, z) => bodyF(x, y + ny, z + nz)
  const [f1, f2] = legs(q.fore), [h1, h2] = legs({ ...q.hind, hind: true })
  const legOn = (leg, at) => (x, y, z) => leg.f(Math.abs(x) - at[0], y - at[1], z - at[2])
  const legsOn = union(0, legOn(f1, q.fore.at), legOn(h1, q.hind.at))
  const knee = 0.16, round = 0.4 // (Only the light: they swing too far for a fillet, whose edge would show.)
  add('body', 'body', [0, 0, 0], { ...q.body, f: meld(melt, bodyF, headOn, 0.006), joins: [headOn, legsOn], light: meldLight(round, bodyF, legsOn, meldLight(melt, bodyF, headOn)), step, fine, err: q.body.err ?? err })
  add('head', 'neck', q.neck, { ...q.head, f: meld(melt, headF, bodyOn), joins: [bodyOn], light: meldLight(melt, headF, bodyOn), step: q.headStep ?? step * 0.62, fine: fine * 0.6, err: err * 0.7 })
  add('tail', 'tail', q.tail.at, { ...q.tail, step: step * 0.6, fine: fine * 0.6, err: err * 0.5 })
  const fk = [0, -q.fore.top, 0], hk = [0, -q.hind.top, 0]
  const joined = (leg, at, shin, top) => ({ joins: [(x, y, z) => bodyF(x + at[0], y + at[1], z + at[2])], light: meldLight(knee, leg.f, (x, y, z) => shin.f(x, y + top, z), meldLight(round, leg.f, (x, y, z) => bodyF(x + at[0], y + at[1], z + at[2]))) })
  const bent = (shin, leg, top) => ({ light: meldLight(knee, shin.f, (x, y, z) => leg.f(x, y - top, z)) })
  const lt = { step: step * 0.6, fine: fine * 0.6, err: err * 0.35 }
  const hoofR = (l) => [['hoof', (x, y, z) => y - l.hoofY + 0.02 * Math.sin(x * 9) - z * 0.12]]
  const legR = q.legRegions ?? (() => [])
  add('foreUpper', 'f1', q.fore.at, { ...f1, ...joined(f1, q.fore.at, f2, q.fore.top), ...lt, tris: q.legTris ?? 420, regions: q.upperRegions?.('fore') ?? [] }, { mirror: true })
  add('foreLower', 'f2', add3(q.fore.at, fk), { ...f2, ...bent(f2, f1, q.fore.top), ...lt, tris: (q.legTris ?? 420) * 1.5, regions: [...hoofR(f2), ...legR('fore')] }, { mirror: true })
  add('hindUpper', 'h1', q.hind.at, { ...h1, ...joined(h1, q.hind.at, h2, q.hind.top), ...lt, tris: q.legTris ?? 420, regions: q.upperRegions?.('hind') ?? [] }, { mirror: true })
  add('hindLower', 'h2', add3(q.hind.at, hk), { ...h2, ...bent(h2, h1, q.hind.top), ...lt, tris: (q.legTris ?? 420) * 1.6, regions: [...hoofR(h2), ...legR('hind')] }, { mirror: true })
  return { parts, joints: { neck: q.neck, tail: q.tail.at, fore: q.fore.at, hind: q.hind.at, foreTop: q.fore.top, hindTop: q.hind.top, foreShin: q.fore.shin, hindShin: q.hind.shin } }
}

// A head's ears: a leaf shape from root to tip, hollowed in front, for both sides (sharp: how pointed).
const leaf = (root, tip, w, thick, sharp = 0) => both((e) => {
  const a = [root[0] * e, root[1], root[2]], b = [tip[0] * e, tip[1], tip[2]]
  const mid = a.map((v, i) => (v + b[i]) / 2)
  const d = b.map((v, i) => v - a[i]), l = len3(...d)
  const u = d.map((v) => v / l)
  // Across the leaf: square to its length and lying as flat as it can.
  const fwd = [0, 0, 1]
  const n0 = [u[1] * fwd[2] - u[2] * fwd[1], u[2] * fwd[0] - u[0] * fwd[2], u[0] * fwd[1] - u[1] * fwd[0]]
  const nl = len3(...n0)
  const side = n0.map((v) => v / nl)
  const face = [u[1] * side[2] - u[2] * side[1], u[2] * side[0] - u[0] * side[2], u[0] * side[1] - u[1] * side[0]]
  const s = face[2] < 0 ? -1 : 1
  const dot = (p, v) => p[0] * v[0] + p[1] * v[1] + p[2] * v[2]
  const at = (x, y, z) => {
    const p = [x - mid[0], y - mid[1], z - mid[2]]
    return [dot(p, side), dot(p, u), dot(p, face) * s]
  }
  const shape = (x, y, z) => {
    const [i, j, k] = at(x, y, z)
    return ellipsoidAt(i / (1 - sharp * clamp(j / l + 0.1, 0, 0.6)), j + 0.06 * l, k, w, l * 0.56, thick)
  }
  const hollow = (x, y, z) => {
    const [i, j, k] = at(x, y, z)
    return ellipsoidAt(i, j + 0.02 * l, k - thick * 1.05, w * 0.7, l * 0.42, thick)
  }
  return { f: cut(thick * 0.25, shape, hollow), hollow }
}).flat()
const ellipsoidAt = (x, y, z, a, b, c) => E([0, 0, 0], [a, b, c])(x, y, z)

// ---- Cow ------------------------------------------------------------------------------------

function cow() {
  const body = union(0.45,
    E([0, 3.5, -0.1], [1.34, 1.36, 2.55]),
    E([0, 3.7, 1.75], [1.02, 1.25, 1.05]),
    E([0, 3.85, -1.95], [1.16, 1.08, 1.0]),
    C([0, 4.42, 2.0], [0, 4.5, -2.3], 0.5, 0.42),
    E([0, 3.0, 2.05], [0.72, 1.0, 0.85]),
    C([0, 4.0, 1.9], [0, 4.16, 2.7], 0.95, 0.74),
    ...both((e) => E([e * 0.62, 4.42, -1.55], [0.35, 0.3, 0.45])),
    ...both((e) => E([e * 0.8, 3.0, 1.75], [0.42, 0.85, 0.6])),
    ...both((e) => E([e * 0.82, 3.1, -1.95], [0.42, 0.95, 0.72])))
  const udder = union(0.12, E([0, 2.12, -1.15], [0.62, 0.46, 0.72]), ...both((e) => C([e * 0.26, 1.8, -0.9], [e * 0.28, 1.5, -0.88], 0.11, 0.08)), ...both((e) => C([e * 0.26, 1.8, -1.42], [e * 0.28, 1.5, -1.44], 0.11, 0.08)))
  const neck = [0, 4.3, 2.35]
  // The head, about the neck's root: the neck, a long face, a broad wet muzzle.
  const o = [0, 0.85, 1.45] // the poll
  const face = union(0.22,
    C([0, 0.05, 0], [0, 0.62, 1.15], 0.82, 0.55),
    C([0, -0.5, 0.35], [0, 0.1, 1.2], 0.32, 0.22),
    E(add3(o, [0, 0, 0.12]), [0.6, 0.52, 0.6]),
    C(add3(o, [0, -0.08, 0.35]), add3(o, [0, -0.62, 1.35]), 0.5, 0.41),
    E(add3(o, [0, -0.35, 0.45]), [0.52, 0.5, 0.6]))
  const snout = E(add3(o, [0, -0.7, 1.5]), [0.52, 0.4, 0.42])
  const head = union(0.16, face, snout)
  const nostrils = painted(head, union(0, ...both((e) => E(add3(o, [e * 0.25, -0.58, 1.86]), [0.1, 0.075, 0.16]))))
  const ears = leaf(add3(o, [0.45, 0.08, 0.02]), add3(o, [1.4, -0.02, -0.08]), 0.3, 0.12)
  const horns = union(0, ...both((e) => curve(0.03, [add3(o, [e * 0.3, 0.36, 0.05]), add3(o, [e * 0.66, 0.56, 0.05]), add3(o, [e * 0.88, 0.88, 0.13]), add3(o, [e * 0.86, 1.24, 0.24])], [0.15, 0.13, 0.095, 0.03])))
  const whole = union(0.1, head, ...ears.map((x) => x.f))
  // A collar round the neck and its brass bell (only on a cow that's given colours for them).
  const ca = [0, 0.4, 0.72], cn = [0, 0.444, 0.896]
  const band = (x, y, z) => Math.abs((y - ca[1]) * cn[1] + (z - ca[2]) * cn[2]) - 0.15
  const strap = (x, y, z) => smax(smax(face(x, y, z) - 0.06, -0.02 - face(x, y, z), 0.02), band(x, y, z), 0.04)
  const hang = onto(face, [0, -0.6, 1.12])
  const bell = union(0.03, C(add3(hang, [0, 0.02, 0]), add3(hang, [0, -0.16, 0]), 0.075, 0.075), C(add3(hang, [0, -0.24, 0]), add3(hang, [0, -0.5, 0]), 0.16, 0.25), (x, y, z) => smax(Math.hypot(x - hang[0], z - hang[2]) - 0.31, Math.abs(y - hang[1] + 0.66) - 0.05, 0.05), S(add3(hang, [0, -0.76, 0]), 0.085))
  // (The one by the neck runs on over it.)
  const marks = blots([[[1.2, 4.0, 1.1], [0.95, 1.1, 0.95]], [[-1.2, 3.4, 0.2], [0.9, 1.15, 1.25]], [[0.9, 3.9, -1.5], [1.0, 1.1, 0.85]], [[-0.8, 4.6, -2.1], [0.95, 0.85, 0.75]], [[-1.0, 4.2, 2.3], [0.6, 0.8, 0.6]], [[1.1, 2.6, -0.3], [0.5, 0.5, 0.5]]])
  return quad({
    body: {
      f: body, lo: [-1.7, 1.2, -3.3], hi: [1.7, 5.4, 3.7], tris: 2000,
      regions: [['mark', marks]],
      extra: [extra('pink', udder, [0, 2.0, -1.15], [0.75, 0.7, 0.85], 200, 0.06)],
    },
    neck,
    head: {
      f: whole, lo: [-1.65, -1.1, -0.95], hi: [1.65, 1.75, 3.5], tris: 1600,
      regions: [
        ['pink', (x, y, z) => Math.max((z - o[2] - 1.28) * -1 + (y - o[1] + 0.6) * 0.35, -1)],
        ['mark', (x, y, z) => Math.min(Math.max(marks(x, y + neck[1], z + neck[2]), z - 0.9), Math.max(0.6 - Math.abs(x), o[2] - 0.4 - z, o[1] - 0.45 - y), Math.max(blots([[add3(o, [0.5, 0.0, 0.45]), [0.5, 0.62, 0.55]], [add3(o, [-0.5, 0.0, 0.45]), [0.5, 0.62, 0.55]]], 0.05, 3)(x, y, z)))],
      ],
      extra: [
        extra('strap', strap, [0, 0.2, 0.75], [1.1, 1.2, 0.85], 420, 0.045),
        extra('bell', bell, add3(hang, [0, -0.42, 0]), [0.4, 0.55, 0.4], 260, 0.035),
        extra('horn', horns, add3(o, [0, 0.75, 0.1]), [1.15, 0.7, 0.35], 420, 0.035),
        ...eyes(head, add3(o, [0.62, -0.02, 0.55]), 0.13),
        extra('eye', nostrils, add3(o, [0, -0.58, 1.82]), [0.45, 0.15, 0.22], 160, 0.018),
      ],
    },
    tail: {
      at: [0, 4.5, -2.75], f: union(0.06, chain(0.05, [[0, 0, 0.1], [0, -0.05, -0.2], [0, -0.7, -0.36], [0, -1.9, -0.32]], [0.16, 0.13, 0.085, 0.07]), fur(E([0, -2.35, -0.32], [0.19, 0.55, 0.19]), 0.03, 14)),
      lo: [-0.35, -3.0, -0.65], hi: [0.35, 0.3, 0.35], tris: 170, regions: [['mark', (x, y) => y + 2.0]],
    },
    fore: { at: [0.72, 2.75, 1.8], top: 1.25, shin: 1.5, r: [0.42, 0.29, 0.2, 0.32], hoof: 0.4, cloven: true },
    hind: { at: [0.74, 2.8, -1.95], top: 1.2, shin: 1.6, r: [0.48, 0.3, 0.21, 0.32], hoof: 0.4, cloven: true },
  })
}

// ---- Horse and deer ---------------------------------------------------------------------------

function horse(kind) {
  const deer = kind === 'stag' || kind === 'doe', stag = kind === 'stag'
  const k = deer ? 0.72 : 1
  // (Deer are the horse's plan slimmed down: a narrower barrel, a shorter face, finer legs.)
  const g = deer ? 0.84 : 1
  const body = union(0.5,
    E([0, 5.05, 0], [1.16 * g, 1.24 * g, 2.5]),
    E([0, 5.15, 1.75], [1.05 * g, 1.3 * g, 1.1]),
    E([0, 5.35, -1.95], [1.18 * g, 1.2 * g, 1.15]),
    C([0, 5.95, 1.7], [0, 5.9, -2.2], 0.48 * g, 0.46 * g),
    E([0, 4.75, 2.5], [0.72 * g, 0.95 * g, 0.6]),
    C([0, 5.3, 1.9], [0, 5.68, 2.42], 1.02 * g, 0.83 * g),
    ...both((e) => E([e * 0.66 * g, 4.4, 1.85], [0.46 * g, 0.95, 0.68])),
    ...both((e) => E([e * 0.68 * g, 4.75, -2.05], [0.52 * g, 1.15, 0.95])))
  const neck = [0, 5.9, 2.35]
  const o = deer ? [0, 2.35, 1.3] : [0, 2.45, 1.75] // the poll, from the neck's root
  const fl = deer ? 0.86 : 1 // the face's length
  const head = union(0.2,
    C([0, -0.1, 0], add3(o, [0, -0.1, -0.05]), 0.95 * g, 0.5 * (deer ? 0.78 : 1)),
    C([0, 0.35, -0.35], add3(o, [0, 0.0, -0.3]), 0.55 * g, 0.36 * g),
    E(add3(o, [0, 0.0, 0.2]), [0.5, 0.52, 0.62]),
    E(add3(o, [0, -0.42, 0.45]), [0.44, 0.58, 0.62]),
    C(add3(o, [0, -0.1, 0.5]), add3(o, [0, -0.95 * fl, 1.75 * fl]), 0.42, deer ? 0.25 : 0.3),
    E(add3(o, [0, -1.06 * fl, 1.86 * fl]), deer ? [0.28, 0.28, 0.32] : [0.37, 0.36, 0.42]))
  const nostrils = painted(head, union(0, ...both((e) => E(add3(o, [e * (deer ? 0.15 : 0.22), -0.96 * fl, 2.14 * fl]), [0.07, 0.085, 0.14]))))
  const ears = deer
    ? leaf(add3(o, [0.32, 0.35, 0.0]), add3(o, [1.12, 0.85, -0.12]), 0.24, 0.11, 0.9)
    : leaf(add3(o, [0.24, 0.38, 0.02]), add3(o, [0.32, 1.14, 0.1]), 0.2, 0.12, 1.1)
  const whole = union(0.08, head, ...ears.map((x) => x.f))
  const pt = (a, b, t) => a.map((v, i) => lerp(v, b[i], t))
  const crest = (t) => add3(pt([0, 0.62, -0.72], add3(o, [0, 0.42, -0.36]), t), [0, 0, 0])
  const more = [{ ...extra('eye', nostrils, add3(o, [0, -0.96 * fl, 2.1 * fl]), [0.4, 0.15, 0.25], 160, 0.016) }]
  if (!deer) {
    // The mane: locks off the crest falling down one side of the neck, and a forelock.
    const locks = Array.from({ length: 9 }, (_, i) => {
      const t = i / 8, a = crest(t), s = 0.75 + 0.35 * Math.sin(t * Math.PI)
      return curve(0.05, [a, add3(a, [0.42, -0.12, 0.05]), add3(a, [0.66 * g, -0.75 * s, 0.24]), add3(a, [0.72 * g - 0.12 * t, -1.35 * s, 0.32])], [0.24, 0.23, 0.18, 0.05])
    })
    const roots = chain(0.08, [0, 0.35, 0.7, 1].map(crest), 0.25)
    const forelock = curve(0.05, [add3(o, [0, 0.5, 0.0]), add3(o, [0.04, 0.42, 0.45]), add3(o, [0.05, 0.02, 0.86])], [0.24, 0.19, 0.05])
    const mane = fur(union(0.09, roots, ...locks, forelock), 0.02, 9)
    more.push({ role: 'mane', f: mane, lo: [-0.5, -1.5, -1.15], hi: [1.25, 3.3, 2.9], tris: 1300, step: 0.05, err: 0.01 })
  }
  if (stag) {
    const antler = both((e) => {
      const beam = [[0.2, 0.42, 0.05], [0.42, 1.0, -0.3], [0.85, 1.65, -0.45], [1.12, 2.35, -0.2], [1.0, 2.95, 0.15]].map((p) => add3(o, [p[0] * e, p[1], p[2]]))
      const tine = (i, d, r) => chain(0.03, [beam[i], add3(beam[i], [d[0] * e * 0.5, d[1] * 0.4, d[2] * 0.6]), add3(beam[i], [d[0] * e, d[1], d[2]])], [r, r * 0.75, 0.03])
      return union(0.05, chain(0.06, beam, [0.13, 0.115, 0.1, 0.085, 0.03]), tine(1, [0.0, 0.62, 0.75], 0.09), tine(2, [0.12, 0.75, 0.72], 0.085), tine(3, [0.5, 0.75, -0.1], 0.075))
    })
    more.push({ role: 'horn', f: union(0, ...antler), lo: add3(o, [-1.9, 0.25, -0.8]), hi: add3(o, [1.9, 3.35, 0.75]), tris: 560, step: 0.055, err: 0.016 })
  }
  if (kind === 'carousel') return { body, head: whole, neck, o, more }
  const q = quad({
    body: {
      f: body, lo: [-1.7, 3.2, -3.5], hi: [1.7, 7.4, 3.8], tris: 2000,
      regions: deer ? [['light', (x, y, z) => Math.min(y - 4.12 + Math.abs(x) * 0.45 + Math.max(0, Math.abs(z) - 0.95) * 1.2, len3(x / 0.62, (y - 5.05) / 0.95, (z + 3.25) / 0.6) * 0.6 - 0.6)]] : [],
    },
    neck,
    head: {
      f: whole, lo: [-1.35, -1.25, -1.5], hi: [1.35, 3.9, 4.3], tris: 1700, headStep: 0.055,
      regions: deer
        ? [
          ['nose', (x, y, z) => o[2] + 1.98 * fl - z + (o[1] - 1.0 - y) * 0.5],
          ['light', (x, y, z) => Math.min(Math.max(y - o[1] + 0.92 - (z - o[2]) * -0.12, o[2] + 0.4 - z), len3(x / 0.44, (y - 1.3) / 0.42, (z - 1.6) / 0.7) * 0.42 - 0.42)],
        ]
        : [
          ['nose', (x, y, z) => o[2] + 1.62 - z + (y - o[1] + 0.9) * 0.55 + 0.03 * Math.sin(x * 9)],
          ['light', (x, y, z) => Math.max(Math.abs(x) - 0.13 - 0.05 * Math.sin((z - o[2]) * 5), o[2] + 0.62 - z, y > o[1] - 1.4 + 0 * z ? -1 : 1, (o[1] - 0.1 - (z - o[2] - 0.5) * 0.68) - y)],
        ],
      extra: [...eyes(head, add3(o, [0.52, -0.06, 0.58]), deer ? 0.15 : 0.135), ...more],
    },
    tail: deer
      ? { at: [0, 5.75, -2.95], f: curve(0.05, [[0, 0.05, 0.05], [0, -0.12, -0.17], [0, -0.5, -0.26], [0, -0.95, -0.2]], [0.13, 0.2, 0.19, 0.04]), lo: [-0.4, -1.15, -0.6], hi: [0.4, 0.4, 0.25], tris: 260, regions: [['light', (x, y, z) => y + 0.5 + z * 0.8]] }
      : { at: [0, 5.95, -2.85], role: 'mane', f: fur(union(0.12, chain(0.12, [[0, 0, 0.12], [0, 0.02, -0.28], [0, -0.7, -0.62], [0, -1.9, -0.72], [0, -3.0, -0.6]], [0.17, 0.24, 0.36, 0.38, 0.1])), 0.035, 8), lo: [-0.6, -3.4, -1.3], hi: [0.6, 0.4, 0.4], tris: 260 },
    fore: { at: [0.62 * g, 4.05, 1.95], top: 1.85, shin: 2.2, r: deer ? [0.34, 0.2, 0.13, 0.2] : [0.42, 0.28, 0.185, 0.31], hoof: 0.4, cloven: deer },
    hind: { at: [0.64 * g, 4.2, -2.1], top: 1.7, shin: 2.5, r: deer ? [0.42, 0.22, 0.135, 0.2] : [0.5, 0.31, 0.195, 0.31], hoof: 0.4, cloven: deer },
    legRegions: deer ? undefined : (w) => (w === 'hind' ? [['light', (x, y) => y + 1.55 + 0.05 * Math.sin(x * 20)]] : []),
  })
  return { ...q, scale: k }
}

// ---- Sheep ------------------------------------------------------------------------------------

// A carousel's horse: the horse in one piece, leaping, in its saddle and bridle. Its middle is its
// barrel's (the pole goes through it), not its feet.
function carousel() {
  const h = horse('carousel'), o = add3(h.neck, h.o)
  const at = (l, p) => shift(l, p)
  // Each leg: hip or shoulder, knee or stifle, (hock,) fetlock, toe.
  const legs = [
    [[0.62, 4.45, 1.95], [0.66, 3.7, 3.25], [0.66, 2.55, 2.75], [0.66, 2.2, 2.35]],
    [[-0.62, 4.45, 1.95], [-0.66, 4.05, 3.55], [-0.66, 2.75, 3.85], [-0.66, 2.35, 4.2]],
    [[0.66, 4.6, -2.1], [0.7, 3.4, -2.2], [0.7, 2.95, -3.35], [0.7, 1.95, -3.7], [0.7, 1.65, -4.05]],
    [[-0.66, 4.6, -2.1], [-0.7, 3.55, -2.6], [-0.7, 3.3, -3.8], [-0.7, 2.5, -4.45], [-0.7, 2.25, -4.85]],
  ]
  const limbs = legs.map((p) => chain(0.12, p.slice(0, -1), p.length === 5 ? [0.6, 0.36, 0.24, 0.2] : [0.5, 0.3, 0.2]))
  const hooves = legs.map((p) => { const a = p[p.length - 2], b = p[p.length - 1]; return C(a.map((v, i) => lerp(v, b[i], 0.45)), b, 0.23, 0.3) })
  const neckF = at(h.head, h.neck)
  const coat = union(0.1, h.body, neckF, ...limbs)
  const g = 0.9 // the saddle's middle, behind the pole's
  // Things worn: the body a little fatter, where they lie on it.
  const worn = (f, t, where, k = 0.05) => (x, y, z) => smax(f(x, y, z) - t, where(x, y, z), k)
  const cloth = worn(h.body, 0.07, (x, y, z) => Math.max(Math.abs(z + g) - 1.3 + 0.1 * Math.cos(y * 7), 4.75 - y + 0.12 * Math.cos((z + g) * 6)))
  const hem = worn(h.body, 0.11, (x, y, z) => Math.max(Math.abs(Math.max(Math.abs(z + g) - 1.3 + 0.1 * Math.cos(y * 7), 4.75 - y + 0.12 * Math.cos((z + g) * 6)) + 0.09) - 0.07))
  const seat = union(0.14, worn(h.body, 0.17, (x, y, z) => Math.max(Math.abs(z + g) - 0.85, 5.25 - y - (z + g) * 0.15), 0.1),
    ...both((e) => C([0, 6.62, -g - 0.88], [e * 0.55, 6.4, -g - 0.8], 0.17, 0.13)), ...both((e) => C([0, 6.62, -g + 0.82], [e * 0.4, 6.42, -g + 0.78], 0.16, 0.12)))
  const band = (f, t, w, d) => worn(f, t, (x, y, z) => Math.abs(d(x, y, z)) - w, 0.03)
  const straps = union(0.02,
    band(h.body, 0.055, 0.13, (x, y, z) => z + g - 0.2),
    // Round the chest, and back under the tail.
    smaxed(band(h.body, 0.06, 0.12, (x, y, z) => y - 4.95 - (2.2 - z) * 0.12), (x, y, z) => 0.6 - z),
    smaxed(band(h.body, 0.06, 0.1, (x, y, z) => y - 5.35), (x, y, z) => z + 1.4),
    // The bridle: over the nose, behind the ears, down the cheeks.
    band(neckF, 0.045, 0.07, (x, y, z) => (z - o[2] - 1.15) * 0.82 - (y - o[1] + 0.6) * 0.57),
    band(neckF, 0.045, 0.065, (x, y, z) => smax(Math.abs((z - o[2] - 0.12) * 0.95 + (y - o[1]) * 0.3), o[1] - 0.95 - y, 0.02)),
    ...both((e) => { const p = [[0.6, -0.55, 0.3], [0.5, -0.6, 0.75], [0.42, -0.72, 1.12]].map((v) => onto(neckF, add3(o, [v[0] * e, v[1], v[2]]))); return chain(0.02, p, 0.055) }),
    // The reins, lying down the neck to the saddle.
    ...both((e) => { const p = [onto(neckF, add3(o, [0.42 * e, -0.72, 1.12])), [0.72 * e, 7.0, 4.5], [0.98 * e, 6.65, 3.4], [0.8 * e, 6.55, 1.7], [0.2 * e, 6.72, 0.0]]; return chain(0.05, p, 0.05) }))
  const spot = (f, p, r) => S(onto(f, p), r)
  const gold = union(0.02, ...both((e) => spot(h.body, [e * 1.05, 5.0, 2.0], 0.17)), ...both((e) => spot(h.body, [e * 1.1, 5.35, -2.0], 0.15)), ...both((e) => spot(neckF, add3(o, [e * 0.6, -0.55, 0.28]), 0.13)), spot(h.body, [0, 4.95, 3.3], 0.2),
    // The stirrups on their leathers.
    ...both((e) => union(0.02, C([e * 1.3, 5.2, -g + 0.15], [e * 1.36, 3.95, -g + 0.2], 0.05, 0.05), (x, y, z) => len3(len3(0, y - 3.72, z + g - 0.2) - 0.24, (x - e * 1.36) * 0.7, 0) - 0.055)))
  const tail = fur(chain(0.12, [[0, 5.95, -2.75], [0, 6.2, -3.35], [0.08, 5.95, -4.1], [0.16, 5.1, -4.7], [0.12, 4.2, -5.0], [0.05, 3.6, -5.3]], [0.17, 0.28, 0.38, 0.38, 0.26, 0.05]), 0.035, 8)
  const box3 = (lo, hi) => ({ lo, hi })
  const parts = [{
    name: 'body', bone: 'body', at: [0, 5.05, 0], f: coat, ...box3([-1.75, 1.8, -4.9], [1.75, 9.9, 6.7]), step: 0.075, fine: 0.15, err: 0.022, tris: 3400,
    regions: [['nose', (x, y, z) => Math.max(o[2] + 1.62 - z + (y - o[1] + 0.9) * 0.55, o[1] - 2 - y)]],
    extra: [
      { role: 'hoof', f: union(0, ...hooves), ...box3([-1.1, 1.3, -5.2], [1.1, 3.3, 4.6]), step: 0.07, err: 0.02, tris: 420 },
      { role: 'cloth', f: cloth, ...box3([-1.6, 4.4, -2.6], [1.6, 6.9, 0.8]), step: 0.065, err: 0.02, tris: 700 },
      { role: 'trim', f: hem, ...box3([-1.6, 4.4, -2.6], [1.6, 6.9, 0.8]), step: 0.045, err: 0.014, tris: 1100 },
      { role: 'saddle', f: seat, ...box3([-1.7, 4.8, -2.2], [1.7, 7, 0.3]), step: 0.06, err: 0.018, tris: 800 },
      { role: 'bridle', f: straps, ...box3([-1.7, 3.4, -3.4], [1.7, 9.6, 6.7]), step: 0.04, err: 0.012, tris: 1900 },
      { role: 'trim', f: gold, ...box3([-1.7, 3.2, -2.5], [1.7, 8.8, 5.2]), step: 0.045, err: 0.012, tris: 900 },
      ...eyes(neckF, add3(o, [0.52, -0.06, 0.58]), 0.135),
      ...h.more.map((m) => ({ ...m, f: at(m.f, h.neck), lo: add3(m.lo, h.neck), hi: add3(m.hi, h.neck), tris: 900 })),
      { role: 'mane', f: tail, ...box3([-0.6, 3.3, -5.7], [0.7, 6.7, -2.4]), step: 0.06, err: 0.02, tris: 420 },
    ].map((e) => ({ ...e, f: at(e.f, [0, -5.05, 0]), lo: add3(e.lo, [0, -5.05, 0]), hi: add3(e.hi, [0, -5.05, 0]) })),
  }]
  parts[0].f = at(coat, [0, -5.05, 0])
  parts[0].regions = parts[0].regions.map(([r, f]) => [r, at(f, [0, -5.05, 0])])
  parts[0].lo = add3(parts[0].lo, [0, -5.05, 0]); parts[0].hi = add3(parts[0].hi, [0, -5.05, 0])
  parts[0].at = [0, 0, 0]
  return { joints: {}, scale: 0.8, parts }
}
const smaxed = (f, g) => (x, y, z) => smax(f(x, y, z), g(x, y, z), 0.03)

function sheep() {
  const core = union(0.4, E([0, 2.6, -0.05], [1.22, 1.12, 1.75]), E([0, 2.85, 1.0], [0.92, 0.95, 0.8]), E([0, 2.7, -1.1], [1.05, 1.0, 0.85]),
    // (Woolly to the elbows and stifles: bare, the legs' tops came out through the fleece as they swung.)
    ...both((e) => E([e * 0.55, 2.05, 1.0], [0.46, 0.5, 0.5])), ...both((e) => E([e * 0.58, 2.05, -1.02], [0.46, 0.55, 0.56])))
  const wool = tufts(core, 230, [0, 2.6, -0.05], [1.1, 1.0, 1.75], 0.235, 0.07)
  const neck = [0, 3.1, 1.35]
  const o = [0, 0.42, 0.75]
  let face = union(0.12, C([0, 0, 0], o, 0.5, 0.42), E(add3(o, [0, 0, 0.12]), [0.42, 0.42, 0.46]), C(add3(o, [0, -0.05, 0.3]), add3(o, [0, -0.45, 0.88]), 0.34, 0.24), E(add3(o, [0, -0.48, 0.92]), [0.25, 0.21, 0.25]))
  const ears = leaf(add3(o, [0.32, 0.12, 0.05]), add3(o, [1.05, -0.08, 0.0]), 0.19, 0.09)
  const whole = union(0.06, face, ...ears.map((x) => x.f))
  const cap = tufts(E(add3(o, [0, 0.33, 0.0]), [0.44, 0.27, 0.42]), 34, add3(o, [0, 0.33, 0]), [0.44, 0.27, 0.42], 0.16, 0.05)
  const ruff = tufts(E([0, 0.05, 0.05], [0.72, 0.75, 0.5]), 44, [0, 0.05, 0.05], [0.7, 0.72, 0.48], 0.2, 0.05)
  // (A sheep's eye: gold, its pupil a dark slot lying across it.)
  const eyeAt = add3(o, [0.42, 0.06, 0.42])
  const slots = union(0, ...both((e) => { const c = add3(onto(whole, [eyeAt[0] * e, eyeAt[1], eyeAt[2]]), [-e * 0.095 * 0.45 * 0.75, 0, -0.095 * 0.45 * 0.25]); return painted(S(c, 0.095), E(add3(c, [e * 0.08, 0, 0.045]), [0.05, 0.026, 0.055]), 0.004) }))
  const mouth = lineOn(whole, [add3(o, [-0.2, -0.58, 0.98]), add3(o, [0, -0.56, 1.2]), add3(o, [0.2, -0.58, 0.98])], 0.018)
  return quad({
    body: { f: wool, lo: [-1.7, 1.1, -2.4], hi: [1.7, 4.3, 2.3], tris: 5200, err: 0.012, role: 'wool' },
    step: 0.06, err: 0.02,
    neck,
    head: {
      f: whole, lo: [-1.25, -0.75, -0.6], hi: [1.25, 1.2, 2.1], tris: 800, headStep: 0.042,
      extra: [extra('wool', union(0.05, cap, ruff), [0, 0.35, 0.35], [1.05, 1.05, 1.0], 2000, 0.04), ...eyes(whole, eyeAt, 0.095), extra('nose', slots, add3(o, [0, 0.06, 0.42]), [0.6, 0.16, 0.24], 120, 0.014), extra('nose', union(0, mouth, painted(whole, union(0, ...both((e) => E(add3(o, [e * 0.1, -0.4, 1.12]), [0.04, 0.032, 0.09]))))), add3(o, [0, -0.5, 1.08]), [0.34, 0.25, 0.25], 260, 0.014)],
    },
    tail: { at: [0, 3.0, -2.0], role: 'wool', f: tufts(E([0, -0.3, -0.12], [0.22, 0.46, 0.2]), 22, [0, -0.3, -0.12], [0.22, 0.46, 0.2], 0.12, 0.05), lo: [-0.5, -1.0, -0.6], hi: [0.5, 0.45, 0.4], tris: 500 },
    fore: { at: [0.58, 1.95, 1.05], top: 0.8, shin: 1.15, r: [0.27, 0.19, 0.135, 0.19], hoof: 0.26, cloven: true },
    hind: { at: [0.6, 2.0, -0.98], top: 0.75, shin: 1.25, r: [0.22, 0.19, 0.14, 0.19], hoof: 0.26, cloven: true },
    legTris: 320,
  })
}

// ---- Pig --------------------------------------------------------------------------------------

function pig() {
  const body = union(0.4, E([0, 1.9, -0.05], [1.14, 1.08, 1.75]), E([0, 1.95, 1.0], [0.98, 1.0, 0.9]), E([0, 1.95, -1.05], [1.06, 1.02, 0.95]), C([0, 2.0, 1.2], [0, 2.1, 1.75], 0.88, 0.72),
    ...both((e) => E([e * 0.6, 1.42, 1.1], [0.38, 0.62, 0.62])), ...both((e) => E([e * 0.66, 1.45, -1.25], [0.42, 0.7, 0.58])))
  const neck = [0, 2.05, 1.5]
  const o = [0, 0.1, 0.55]
  let head = union(0.18, C([0, 0, -0.1], o, 0.8, 0.7), E(add3(o, [0, 0, 0.05]), [0.72, 0.7, 0.6]), ...both((e) => E(add3(o, [e * 0.38, -0.28, 0.15]), [0.36, 0.38, 0.4])), C(add3(o, [0, -0.12, 0.4]), add3(o, [0, -0.19, 0.72]), 0.42, 0.33))
  const disc = (x, y, z) => {
    const p = [x, y - o[1] + 0.19, z - o[2] - 1.05]
    return smax(len3(p[0] / 1.12, p[1], 0) - 0.36, Math.abs(p[2] + p[1] * 0.12) - 0.1, 0.05)
  }
  const nost = both((e) => E(add3(o, [e * 0.14, -0.18, 1.17]), [0.062, 0.1, 0.08]))
  const ears = leaf(add3(o, [0.38, 0.45, 0.0]), add3(o, [0.72, 0.62, 0.78]), 0.3, 0.09)
  const whole = union(0.06, head, ...ears.map((x) => x.f))
  const smile = lineOn(head, [add3(o, [-0.34, -0.42, 0.72]), add3(o, [-0.2, -0.56, 0.86]), add3(o, [0, -0.6, 0.94]), add3(o, [0.2, -0.56, 0.86]), add3(o, [0.34, -0.42, 0.72])], 0.022)
  const curl = Array.from({ length: 16 }, (_, i) => { const t = i / 15, a = t * Math.PI * 3.2; return [0.17 * Math.sin(a), 0.1 + 0.17 * (1 - Math.cos(a)) * 0.9, -0.05 - 0.42 * t] })
  return quad({
    body: { f: body, lo: [-1.5, 0.5, -2.3], hi: [1.5, 3.3, 2.7], tris: 1700 },
    step: 0.06, err: 0.012,
    neck,
    head: {
      f: whole, lo: [-1.2, -1.0, -1.05], hi: [1.2, 1.15, 1.75], tris: 1200, headStep: 0.045,
      regions: [['dark', (x, y, z) => Math.min(...ears.map((e) => e.f(x, y, z))) - 0.03 + Math.max(0, 0.5 - Math.abs(x)) * 0.3]],
      extra: [
        extra('dark', cut(0.03, disc, ...nost), add3(o, [0, -0.19, 1.05]), [0.5, 0.45, 0.25], 700, 0.024),
        extra('nose', union(0, smile, ...both((e) => E(add3(o, [e * 0.14, -0.18, 1.1]), [0.05, 0.085, 0.02]))), add3(o, [0, -0.4, 0.9]), [0.5, 0.4, 0.35], 200, 0.022),
        ...eyes(head, add3(o, [0.38, 0.18, 0.52]), 0.09, 0.35),
      ],
    },
    tail: { at: [0, 2.3, -1.95], role: 'dark', f: chain(0.02, curl, curl.map((_, i) => lerp(0.085, 0.04, i / 15))), lo: [-0.35, -0.1, -0.65], hi: [0.35, 0.6, 0.15], tris: 200 },
    fore: { at: [0.6, 1.25, 1.2], top: 0.5, shin: 0.75, r: [0.32, 0.215, 0.18, 0.21], hoof: 0.24, cloven: true },
    hind: { at: [0.62, 1.3, -1.2], top: 0.5, shin: 0.8, r: [0.36, 0.225, 0.18, 0.21], hoof: 0.24, cloven: true },
    legTris: 320,
  })
}

// ---- Birds ------------------------------------------------------------------------------------

// A feather or a wing's blade: flat, rounded at the end, from a to b, w wide, thick deep, lying in
// the plane that holds a-b and `up`.
const blade = (a, b, w, thick, up) => {
  const d = b.map((v, i) => v - a[i]), l = len3(...d), u = d.map((v) => v / l)
  const c = [u[1] * up[2] - u[2] * up[1], u[2] * up[0] - u[0] * up[2], u[0] * up[1] - u[1] * up[0]]
  const cl = len3(...c)
  const n = c.map((v) => v / cl)
  const s = [n[1] * u[2] - n[2] * u[1], n[2] * u[0] - n[0] * u[2], n[0] * u[1] - n[1] * u[0]]
  const m = a.map((v, i) => (v + b[i]) / 2)
  return (x, y, z) => {
    const p = [x - m[0], y - m[1], z - m[2]]
    return ellipsoidAt(p[0] * s[0] + p[1] * s[1] + p[2] * s[2], p[0] * u[0] + p[1] * u[1] + p[2] * u[2], p[0] * n[0] + p[1] * n[1] + p[2] * n[2], w, l * 0.56, thick)
  }
}
// A bird's leg, from its joint down: shank, three toes ahead and one behind.
const birdLeg = (h, r, toe) => floor(union(r * 0.5, C([0, 0, 0], [0, -h + r * 0.6, 0.02], r, r * 0.8), ...[-0.55, 0, 0.55].map((a) => C([0, -h + r * 0.7, 0], [Math.sin(a) * toe, -h + r * 0.45, Math.cos(a) * toe], r * 0.85, r * 0.45)), C([0, -h + r * 0.7, 0], [0, -h + r * 0.45, -toe * 0.55], r * 0.8, r * 0.4)), -h, r * 0.2)

// A hen or a rooster: a deep-breasted body, folded wings, a tail, a head with its comb.
function fowl(rooster) {
  const plain = union(0.2, E([0, 1.18, 0.05], [0.56, 0.58, 0.78]), E([0, 1.2, 0.42], [0.46, 0.52, 0.42]), C([0, 1.35, 0.4], [0, 1.72, 0.58], 0.38, 0.27), ...both((e) => E([e * 0.24, 0.74, 0.05], [0.2, 0.28, 0.24])))
  // (Breast feathers, lying down and back.)
  const body = locks(plain, 300, [0, 1.15, 0.2], [0.56, 0.6, 0.75], (q) => Math.min((q[2] + 0.45) / 0.3, (1.62 - q[1]) / 0.2, (q[1] - 0.62) / 0.15), (q) => [q[0] * 0.6, -1, -0.7], 0.2, 0.062)
  const wings = both((e) => {
    const w = union(0.05, E([e * 0.5, 1.28, 0.08], [0.13, 0.34, 0.52]), ...[0, 1, 2].map((i) => blade([e * 0.55, 1.3 - i * 0.13, 0.05], [e * 0.5, 1.12 - i * 0.05, -0.72 + i * 0.1], 0.13, 0.055, [0, 1, 0])))
    return w
  })
  const tail = rooster
    ? Array.from({ length: 11 }, (_, i) => {
      // Sickle feathers: up off the rump, over and down behind, each longer than the one under it.
      const a = ((i % 2 ? 1 : -1) * (0.25 + 0.75 * ((i * 0.618) % 1))), L = 0.62 + 0.5 * ((i * 0.38) % 1)
      const p = Array.from({ length: 8 }, (_, j) => { const t = j / 7, th = 2.75 * t; return [a * (0.1 + 0.3 * t), 1.32 + L * 1.05 * Math.sin(th * 0.92), -0.5 - L * 0.72 * (1 - Math.cos(th)) * 0.95] })
      return chain(0.02, p, p.map((_, j) => lerp(0.075, 0.105, Math.sin((j / 7) * Math.PI)) * (j === 7 ? 0.35 : 1)))
    })
    : Array.from({ length: 7 }, (_, i) => { const a = (i - 3) / 3; return blade([a * 0.12, 1.3, -0.5], [a * 0.3, 1.95 - Math.abs(a) * 0.25, -1.08 + Math.abs(a) * 0.08], 0.16, 0.06, [0, 0, 1]) })
  const tailF = union(rooster ? 0.012 : 0.03, ...tail)
  const neck = [0, 1.6, 0.5]
  const o = [0, 0.5, 0.18]
  const hackle = rooster ? 0.09 : 0
  const head = union(0.1, C([0, -0.12, 0], o, 0.34 + hackle, 0.21 + hackle * 0.4), S(o, 0.255), E(add3(o, [0, -0.02, 0.1]), [0.19, 0.19, 0.2]))
  const teeth = rooster ? 5 : 4, cs = rooster ? 1.45 : 1
  const comb = union(0.035, E(add3(o, [0, 0.26, 0.02]), [0.05, 0.09 * cs, 0.24 * cs]), ...Array.from({ length: teeth }, (_, i) => { const t = i / (teeth - 1); return C(add3(o, [0, 0.27, 0.2 - 0.4 * t]), add3(o, [0, (0.36 + 0.09 * Math.sin(t * Math.PI)) * (rooster ? 1.22 : 1), 0.2 - 0.46 * t]), 0.05 * cs, 0.03 * cs) }))
  const wattle = union(0.02, ...both((e) => E(add3(o, [e * 0.055, -0.27 * (rooster ? 1.1 : 1), 0.22]), [0.045, 0.12 * cs, 0.07 * cs])))
  const beak = union(0.02, C(add3(o, [0, -0.01, 0.23]), add3(o, [0, -0.07, 0.46]), 0.085, 0.02), C(add3(o, [0, -0.07, 0.23]), add3(o, [0, -0.1, 0.4]), 0.05, 0.015))
  const legH = 0.62
  const t = { step: 0.034, fine: rooster ? 0.05 : 0.08, err: rooster ? 0.005 : 0.012 } // (the rooster stands by a farm gate 17 studs tall)
  return {
    joints: { neck, tail: [0, 1.3, -0.5], fore: [0.24, legH, 0.05], hind: [0.24, legH, 0.05], foreTop: 0, hindTop: 0, foreShin: legH, hindShin: legH },
    parts: [
      { name: 'body', bone: 'body', at: [0, 0, 0], f: body, lo: [-0.75, 0.35, -0.95], hi: [0.75, 2.1, 1.0], tris: 360, ...t, extra: [{ role: 'mark', f: union(0, ...wings), lo: [-0.8, 0.75, -0.95], hi: [0.8, 1.75, 0.75], step: 0.034, tris: rooster ? 700 : 380, err: t.err }, { role: rooster ? 'tail' : 'mark', f: tailF, lo: [-0.75, 1.0, rooster ? -2.1 : -1.4], hi: [0.75, 2.85, -0.3], step: 0.036, tris: rooster ? 1500 : 300, err: t.err }] },
      { name: 'head', bone: 'neck', at: neck, f: head, lo: [-0.5, -0.6, -0.5], hi: [0.5, 0.85, 0.6], tris: 240, ...t, role: rooster ? 'hackle' : 'coat', extra: [
        extra('red', union(0, comb, wattle, ...both((e) => E(add3(o, [e * 0.17, -0.05, 0.16]), [0.05, 0.09, 0.08]))), add3(o, [0, 0.1, 0.05]), [0.26, 0.58, 0.45], rooster ? 320 : 240, 0.02),
        extra('beak', beak, add3(o, [0, -0.05, 0.34]), [0.14, 0.14, 0.2], 70, 0.018),
        ...eyes(head, add3(o, [0.19, 0.05, 0.13]), 0.04, 0.8, 40),
      ] },
      { name: 'leg', bone: 'f1', at: [0.24, legH, 0.05], mirror: true, role: 'beak', f: birdLeg(legH, 0.05, 0.27), lo: [-0.25, -legH - 0.03, -0.25], hi: [0.25, 0.1, 0.36], step: 0.022, fine: 0.05, err: 0.008, tris: 130 },
    ],
  }
}

// A bird on the wing: a sleek body, a fanned tail, a beak, each wing in two lengths (inner and tip)
// with its flight feathers showing along the back edge. b: k size, neck, headR, beak kind, tail
// [length, spread], tip: whether the wing tips are a colour of their own.
function flyer(b) {
  const h = [0, 0.17 + (b.lift ?? 0), 0.95 + (b.neck ?? 0)], hr = b.headR ?? 0.23
  const body = union(0.14, E([0, 0, 0.05], [0.33, 0.31, 0.82]), C([0, 0.08, 0.5], [0, h[1] - 0.02, h[2] - 0.08], 0.26, hr * 0.88), S(h, hr))
  const [tl, ts] = b.tail ?? [0.9, 0.2]
  const tail = union(0.03, ...[-2, -1, 0, 1, 2].map((i) => blade([i * 0.05, 0.02, -0.6], [i * ts, 0.0, -0.6 - tl + Math.abs(i) * 0.05 * tl], 0.15, 0.045, [1, 0, 0])))
  const f = h[2] + hr
  const beaks = {
    sharp: () => [['beak', C([0, h[1] - 0.03, f - 0.07], [0, h[1] - 0.1, f + 0.28], 0.09, 0.02)]],
    gull: () => [['beak', union(0.02, C([0, h[1] - 0.03, f - 0.08], [0, h[1] - 0.05, f + 0.26], 0.08, 0.055), C([0, h[1] - 0.05, f + 0.24], [0, h[1] - 0.12, f + 0.33], 0.05, 0.02))]],
    hook: () => [['beak', union(0.03, E([0, h[1] - 0.02, f - 0.02], [0.105, 0.14, 0.15]), C([0, h[1] + 0.0, f + 0.08], [0, h[1] - 0.2, f + 0.13], 0.075, 0.018))]],
    toucan: () => [['beak', (x, y, z) => smax(chain(0.04, [[0, h[1] + 0.01, f - 0.1], [0, h[1] + 0.05, f + 0.25], [0, h[1] + 0.0, f + 0.55], [0, h[1] - 0.12, f + 0.72]], [0.15, 0.17, 0.125, 0.05])(x, y, z), Math.abs(x) - 0.095, 0.05)]],
    pelican: () => [['beak', union(0.02, C([0, h[1] - 0.02, f - 0.1], [0, h[1] - 0.12, f + 0.95], 0.085, 0.04), C([0, h[1] - 0.12, f + 0.93], [0, h[1] - 0.19, f + 0.99], 0.035, 0.02))], ['pouch', union(0.03, E([0, h[1] - 0.18, f + 0.26], [0.085, 0.16, 0.54]))]],
  }
  const bk = beaks[b.beak]().map(([role, g]) => ({ role, f: g, lo: [-0.24, h[1] - 0.42, f - 0.35], hi: [0.24, h[1] + 0.28, f + 1.1], step: 0.026, err: 0.008, tris: 90 }))
  const feet = b.feet ? [{ role: 'beak', f: union(0, ...both((e) => C([e * 0.13, -0.25, -0.35], [e * 0.12, -0.2, -0.85], 0.035, 0.055))), lo: [-0.25, -0.4, -1.0], hi: [0.25, -0.05, -0.2], step: 0.03, err: 0.008, tris: 60 }] : []
  const parts = [{ name: 'body', bone: 'body', at: [0, 0, 0], f: union(0.05, body, tail), lo: [-0.95, -0.5, -0.85 - tl], hi: [0.95, h[1] + 0.4, f + 0.15], step: 0.045, fine: 0.1, err: 0.014, tris: 380, regions: b.regions?.(h, hr) ?? [], extra: [...bk, ...feet, ...eyes(body, [hr * 0.8, h[1] + 0.06, h[2] + hr * 0.42], b.eye ?? 0.05, 0.75, 36)] }]
  for (const e of [-1, 1]) {
    const inner = union(0.05, blade([-e * 0.05, 0, 0.12], [e * 1.3, 0.02, 0.2], 0.16, 0.075, [0, 0, 1]), ...[0, 1, 2, 3].map((i) => blade([e * (0.12 + i * 0.32), 0, 0.15], [e * (0.16 + i * 0.36), -0.02, -0.62], 0.21, 0.045, [1, 0, 0])))
    const w = b.tipLen ?? 1
    const outer = union(0.04, blade([-e * 0.08, 0, 0.18], [e * 0.75 * w, 0, 0.1], 0.13, 0.06, [0, 0, 1]), ...[0, 1, 2, 3, 4].map((i) => { const a = i * 0.3; return blade([e * (0.02 + i * 0.14 * w), 0, 0.14], [e * (0.1 + 1.25 * w * Math.sin(a * 1.05)), 0, -0.68 * Math.cos(a * 1.05) + 0.05], 0.125, 0.04, [1, 0, 0.3]) }))
    const side = e < 0 ? 'L' : 'R'
    parts.push({ name: `wing${side}`, bone: `w${side}1`, at: [e * 0.2, 0.12, 0.2], role: 'mark', f: inner, lo: [-1.7, -0.2, -0.95], hi: [1.7, 0.2, 0.5], step: 0.045, fine: 0.1, err: 0.012, tris: 170 })
    parts.push({ name: `tip${side}`, bone: `w${side}2`, at: [e * 1.4, 0.14, 0.36], role: 'mark', f: outer, lo: [-1.95, -0.2, -0.95], hi: [1.95, 0.2, 0.5], step: 0.045, fine: 0.1, err: 0.012, tris: 200, regions: b.tip ? [['tip', (x) => (0.62 - e * x) + 0.04 * Math.sin(x * 9)]] : [] })
  }
  return { joints: { wing: [0.2, 0.12, 0.2], tip: [1.4, 0.14, 0.36] }, parts, scale: b.k ?? 1 }
}

// A bird standing: a body leaning back on its legs, folded wings lying along it, a tail, a head on
// a short or a long neck. Eagle, heron, kingfisher, gull.
function standing(b) {
  const legH = b.leg, y = legH + 0.42
  const tilt = b.tilt ?? 0.4
  const T = (f) => place(f, [0, y, 0], 0, -tilt)
  const o = b.head // the head's middle
  const hr = b.headR ?? 0.25
  const root = [0, y + 0.22, 0.42]
  const neckPts = b.neckPts ?? [root, o]
  // (A long neck's own curve, through its points.)
  const rs = b.neckR ?? [0.3, hr * 0.85]
  const bent = neckPts.length > 2 ? curve(0.03, neckPts, rs, 18) : chain(0.08, neckPts, rs)
  const smoothBody = union(0.14, T(E([0, 0, 0], [0.4, 0.4, 0.78])), T(E([0, 0.0, 0.3], [0.38, 0.4, 0.42])), bent, S(o, hr), ...both((e) => E([e * 0.17, legH + 0.08, 0.02], [0.14, 0.22, 0.16])))
  const wings = union(0, ...both((e) => T(union(0.05, E([e * 0.36, 0.05, 0.05], [0.11, 0.3, 0.55]), ...[0, 1, 2].map((i) => blade([e * 0.37, 0.12 - i * 0.11, 0.1], [e * (0.2 + i * 0.03), 0.1 - i * 0.09, -1.02 + i * 0.16], 0.13, 0.05, [0, 1, 0]))))))
  // (Breast and neck feathers, lying down and back.)
  const body = b.plumes ? locks(smoothBody, 260, [0, y + 0.2, 0.2], [0.42, 0.75, 0.5], (q) => Math.min((q[2] + 0.15) / 0.3, (o[1] - 0.4 - q[1] + (o[2] - q[2]) * 0.3) / 0.2), (q) => [q[0] * 0.8, -1, -0.45], 0.2, 0.062) : smoothBody
  const tail = T(union(0.03, ...[-1, 0, 1].map((i) => blade([i * 0.06, 0.02, -0.5], [i * 0.17, -0.02, -0.75 - (b.tail ?? 0.5)], 0.14, 0.05, [1, 0, 0]))))
  const f = o[2] + hr
  const beaks = {
    hook: () => union(0.03, E([0, o[1] - 0.02, f - 0.02], [0.095, 0.1, 0.15]), C([0, o[1], f + 0.08], [0, o[1] - 0.16, f + 0.16], 0.065, 0.015)),
    dagger: () => C([0, o[1] - 0.02, f - 0.1], [0, o[1] - 0.08, f + b.beakLen], 0.085, 0.018),
    gull: () => union(0.02, C([0, o[1] - 0.03, f - 0.08], [0, o[1] - 0.05, f + 0.24], 0.075, 0.05), C([0, o[1] - 0.05, f + 0.22], [0, o[1] - 0.12, f + 0.3], 0.045, 0.02)),
  }
  const lo = [-0.75, legH - 0.2, -1.9], hi = [0.75, o[1] + 0.55, f + 0.3]
  const t = { step: 0.04, fine: b.fine ?? 0.09, err: 0.013 }
  const crest = b.crest ? [{ role: 'tip', f: union(0.05, ...both((e) => curve(0.02, [[e * 0.15, o[1] + 0.09, o[2] + 0.13], [e * 0.135, o[1] + 0.13, o[2] - 0.06], [e * 0.04, o[1] + 0.1, o[2] - 0.26], [e * 0.02, o[1] - 0.02 - 0.03 * e, o[2] - 0.72 - 0.08 * e]], [0.03, 0.055, 0.05, 0.012]))), lo: [-0.35, o[1] - 0.25, o[2] - 0.95], hi: [0.35, o[1] + 0.4, o[2] + 0.3], step: 0.02, err: 0.005, tris: 300 }] : []
  return {
    joints: {}, scale: b.k ?? 1,
    parts: [
      { name: 'body', bone: 'body', at: [0, 0, 0], f: union(0.05, body, tail), lo, hi, tris: 480, ...t, regions: b.regions?.({ o, hr, y }) ?? [], extra: [
        { role: 'mark', f: wings, lo, hi, step: 0.026, err: 0.009, tris: 440 },
        { role: 'beak', f: beaks[b.beak](), lo: [-0.2, o[1] - 0.35, f - 0.25], hi: [0.2, o[1] + 0.2, f + 0.2 + (b.beakLen ?? 0.2)], step: 0.022, err: 0.007, tris: 80 },
        ...crest,
        ...eyes(smoothBody, [hr * 0.8, o[1] + 0.06, o[2] + hr * 0.45], b.eye ?? 0.052, 0.75, 36)] },
      { name: 'leg', bone: 'body', at: [0.17, legH, 0.03], mirror: true, role: 'leg', f: birdLeg(legH, b.legR ?? 0.05, b.toe ?? 0.26), lo: [-0.35, -legH - 0.03, -0.3], hi: [0.35, 0.12, 0.42], step: 0.022, err: 0.008, tris: 130 },
    ],
  }
}

// A snowy owl: a big round head sunk in a barrel of a body, a face like a dish, yellow eyes ahead.
function owl() {
  const o = [0, 1.75, 0.06]
  const body = union(0.16, E([0, 0.95, 0], [0.56, 0.78, 0.5]), E([0, 0.75, 0.05], [0.5, 0.5, 0.46]), E(o, [0.5, 0.43, 0.44]))
  const face = union(0.03, ...both((e) => E([e * 0.2, o[1] + 0.0, o[2] + 0.36], [0.24, 0.27, 0.09])))
  const f = union(0.05, cut(0.04, body, ...both((e) => E([e * 0.2, o[1] + 0.01, o[2] + 0.5], [0.17, 0.19, 0.1]))), face)
  const wings = union(0, ...both((e) => union(0.12, E([e * 0.5, 0.98, -0.02], [0.13, 0.6, 0.36]), ...[0, 1, 2].map((i) => blade([e * 0.5, 1.0, -0.05 - i * 0.1], [e * 0.36, 0.22 + i * 0.05, -0.2 - i * 0.12], 0.13, 0.055, [0, 0, 1])))))
  const tail = union(0.03, ...[-1, 0, 1].map((i) => blade([i * 0.08, 0.55, -0.35], [i * 0.17, 0.1, -0.62], 0.13, 0.05, [1, 0, 0])))
  // Whether a fleck at p lies wholly on the body or wholly on a wing's broad face.
  const whole = (p) => {
    const on = wings(...p) < f(...p), n = grad(on ? wings : f, ...p)
    return Array.from({ length: 12 }, (_, i) => {
      const a = (i / 6) * Math.PI, d = [Math.cos(a), Math.sin(a) * (i % 2), Math.sin(a) * (1 - (i % 2))].map((v) => v * 0.13), s = d[0] * n[0] + d[1] * n[1] + d[2] * n[2]
      return p.map((v, k) => v + d[k] - n[k] * s)
    }).every((q) => { const w = wings(...q), b = f(...q); return on ? w < 0.03 && b > w + 0.02 : b < 0.03 && w > 0.09 })
  }
  // Flecks: short dark bars across the back, wings and crown (none where a wing meets the body, half on each).
  const flecks = (field, n, c, r) => union(0, ...Array.from({ length: n }, (_, i) => { const v = 1 - (2 * (i + 0.5)) / n, a = i * 2.39996, m = Math.sqrt(1 - v * v); const p = onto(field, [c[0] + r[0] * m * Math.cos(a), c[1] + r[1] * v, c[2] + r[2] * m * Math.sin(a)]); return [p, E(p, [0.07, 0.034, 0.07])] }).filter(([p]) => (p[2] < 0.12 || p[1] < 1.2) && p[1] > 0.4 && whole(p)).map((x) => x[1]))
  const marks = flecks(union(0, f, wings), 90, [0, 1.15, 0], [0.55, 1.0, 0.5])
  const eyeAt = (e) => [e * 0.2, o[1] + 0.03, o[2] + 0.36]
  return {
    joints: {}, scale: 1.1,
    parts: [
      { name: 'body', bone: 'body', at: [0, 0, 0], f: union(0.05, f, tail), lo: [-0.75, 0.05, -0.85], hi: [0.75, 2.35, 0.75], step: 0.032, fine: 0.035, err: 0.006, tris: 900, regions: [['fleck', marks]], extra: [
        { role: 'iris', f: union(0, ...both((e) => E(add3(eyeAt(e), [0, 0, 0.035]), [0.125, 0.125, 0.085]))), lo: [-0.4, o[1] - 0.12, o[2] + 0.2], hi: [0.4, o[1] + 0.2, o[2] + 0.55], step: 0.022, err: 0.004, tris: 260 },
        { role: 'eye', f: union(0, ...both((e) => E(add3(eyeAt(e), [0, 0, 0.092]), [0.066, 0.066, 0.036]))), lo: [-0.4, o[1] - 0.12, o[2] + 0.2], hi: [0.4, o[1] + 0.2, o[2] + 0.55], step: 0.014, err: 0.003, tris: 200 },
        { role: 'glint', f: union(0, ...both((e) => S(add3(eyeAt(e), [0.025, 0.03, 0.122]), 0.017))), lo: [-0.4, o[1] - 0.05, o[2] + 0.3], hi: [0.4, o[1] + 0.2, o[2] + 0.55], step: 0.01, err: 0.003, tris: 40 },
        { role: 'beak', f: union(0.02, E([0, o[1] - 0.06, o[2] + 0.42], [0.06, 0.09, 0.07]), C([0, o[1] - 0.09, o[2] + 0.48], [0, o[1] - 0.2, o[2] + 0.47], 0.04, 0.012)), lo: [-0.15, o[1] - 0.3, o[2] + 0.2], hi: [0.15, o[1] + 0.12, o[2] + 0.65], step: 0.02, err: 0.006, tris: 60 }] },
      { name: 'wings', bone: 'body', at: [0, 0, 0], role: 'mark', f: wings, lo: [-0.8, 0.05, -0.75], hi: [0.8, 1.75, 0.6], step: 0.034, fine: 0.035, err: 0.006, tris: 600, regions: [['fleck', marks]] },
      { name: 'foot', bone: 'body', at: [0.22, 0.16, 0.16], mirror: true, role: 'leg', f: floor(union(0.04, S([0, 0.02, 0], 0.12), ...[-0.5, 0, 0.5].map((a) => C([0, -0.08, 0.04], [Math.sin(a) * 0.25, -0.11, 0.04 + Math.cos(a) * 0.25], 0.055, 0.03))), -0.16, 0.01), lo: [-0.3, -0.2, -0.2], hi: [0.3, 0.2, 0.4], step: 0.024, err: 0.007, tris: 100 },
    ],
  }
}

// A duck on the water (its waterline y = 0), about 2.8 studs long: drake, hen or duckling.
function duck(kind) {
  const chick = kind === 'chick'
  const o = chick ? [0, 1.42, 0.92] : [0, 1.55, 1.05], hr = chick ? 0.47 : 0.41
  const body = union(0.25, E([0, 0.32, 0], [0.82, 0.62, 1.4]), E([0, 0.45, 0.75], [0.66, 0.6, 0.62]), C([0, 0.7, 0.85], [0, o[1] - 0.1, o[2] - 0.05], 0.42, chick ? 0.36 : 0.29), E(o, [hr * 0.92, hr, hr * 1.12]))
  const tail = chick ? C([0, 0.55, -1.2], [0, 0.72, -1.5], 0.2, 0.06) : union(0.12, ...[-1, 0, 1].map((i) => blade([i * 0.1, 0.55, -1.05], [i * 0.24, 0.92, -1.85 + Math.abs(i) * 0.1], 0.2, 0.1, [1, 0, 0])))
  const whole = union(0.08, body, tail)
  const wings = union(0, ...both((e) => union(0.13, E([e * 0.72, 0.6, 0.0], [0.17, 0.4, 0.85]), ...[0, 1, 2].map((i) => blade([e * 0.72, 0.75 - i * 0.16, 0.0], [e * (0.42 + i * 0.05), 0.88 - i * 0.17, -1.42 + i * 0.14], 0.18, 0.1, [0, 1, 0])))))
  const bill = union(0.05, (x, y, z) => smax(C([0, o[1] - 0.1, o[2] + hr * 0.8], [0, o[1] - 0.2, o[2] + hr + 0.52], 0.21, 0.2)(x * 0.92, y, z), Math.abs(y - (o[1] - 0.1 - (z - o[2] - hr * 0.8) * 0.17)) - 0.075, 0.05))
  const neckY = 1.08
  return {
    joints: {},
    parts: [{ name: 'body', bone: 'body', at: [0, 0, 0], f: whole, lo: [-1.0, -0.45, -2.1], hi: [1.0, 2.2, 1.85], step: 0.04, fine: 0.09, err: 0.006, tris: 1500, regions: chick
      ? [['mark', (x, y, z) => smax(o[1] + 0.1 - y, z - o[2] - 0.2, 0.3)], ['mark', (x, y, z) => Math.max(smax(0.72 - y - 0.03 * Math.sin(z * 9), -0.98 - z, 0.25), z - 0.5)]].slice(0, 2)
      : [['head', (x, y, z) => Math.max(neckY - y + (z - 0.9) * -0.15, 0.2 - z)], ...(kind === 'drake' ? [['collar', (x, y, z) => Math.max(neckY - 0.11 - y + (z - 0.9) * -0.15, 0.2 - z)]] : []), ['breast', (x, y, z) => 0.62 - z + (y - 0.3) * 0.25 + 0.04 * Math.sin(y * 9 + x * 6)], ['tail', (x, y, z) => Math.max(z + 1.12, 0.52 - y + (z + 1.12) * -0.15)]],
    extra: [{ role: 'back', f: wings, lo: [-1.05, 0.0, -1.7], hi: [1.05, 1.25, 1.0], step: 0.03, err: 0.005, tris: 1000 }, extra('beak', bill, [0, o[1] - 0.15, o[2] + hr + 0.15], [0.4, 0.35, 0.62], 100, 0.045), ...eyes(body, [hr * 0.75, o[1] + 0.1, o[2] + hr * 0.5], chick ? 0.085 : 0.075, 0.75, 36)] }],
  }
}

// ---- Cats, rats --------------------------------------------------------------------------------

// A stripe painted along a shape through points: thin at both ends, r half as wide in the middle.
const stroke = (f, pts, r) => { const n = 10, fine = Array.from({ length: n + 1 }, (_, i) => { const t = (i / n) * (pts.length - 1), k = Math.min(pts.length - 2, Math.floor(t)); return onto(f, pts[k].map((v, j) => lerp(v, pts[k + 1][j], t - k))) }); return chain(0, fine, fine.map((_, i) => r * (0.3 + 0.7 * Math.sin((i / n) * Math.PI) ** 0.6))) }
// A cat's head about o, s its size: roles for its face.
function catHead(o, s) {
  const P = (x, y, z) => add3(o, [x * s, y * s, z * s])
  const Q = (x, y, z) => [x * s, y * s, z * s]
  let head = union(0.06 * s, E(P(0, 0, 0), Q(0.36, 0.31, 0.32)), ...both((e) => E(P(e * 0.16, -0.07, 0.1), Q(0.19, 0.17, 0.2))), ...both((e) => E(P(e * 0.065, -0.09, 0.29), Q(0.09, 0.075, 0.08))), E(P(0, -0.15, 0.24), Q(0.09, 0.06, 0.08)))
  // Ears: pointed, wide at the foot, hollow in front.
  const ears = both((e) => {
    const cone = (w, y1, dz, deep) => (x, y, z) => {
      const t = clamp((y - o[1] - 0.12 * s) / ((y1 - 0.12) * s), -0.5, 1), r = w * s * (1 - 0.82 * Math.max(0, t) ** 1.15)
      return smax((len3((x - o[0] - e * (0.2 + 0.05 * t) * s) / r, (z - o[2] - dz * s) / (r * deep), 0) - 1) * r * deep, y - o[1] - y1 * s, 0.02 * s)
    }
    const hollow = cone(0.105, 0.44, 0.06, 0.6)
    const low = (x, y, z) => Math.max(cone(0.165, 0.5, 0, 0.5)(x, y, z), o[1] + 0.1 * s - y)
    return { f: cut(0.012 * s, low, (x, y, z) => Math.max(hollow(x, y, z), o[1] + 0.2 * s - y)), hollow }
  })
  const nose = E(P(0, -0.035, 0.36), Q(0.042, 0.028, 0.03))
  const mouth = union(0, lineOn(head, [P(-0.1, -0.13, 0.33), P(-0.05, -0.155, 0.36), P(0, -0.12, 0.37), P(0.05, -0.155, 0.36), P(0.1, -0.13, 0.33)], 0.009 * s))
  const whisk = union(0, ...both((e) => [0, 1, 2].map((i) => C(P(e * 0.12, -0.08 - i * 0.025, 0.32), P(e * 0.46, -0.03 - i * 0.075, 0.26), 0.007 * s, 0.005 * s))).flat())
  const eyeP = (e) => { const c = onto(head, P(e * 0.145, 0.045, 0.27)); return add3(c, Q(-e * 0.012, 0, -0.022)) }
  const iris = union(0, ...both((e) => E(eyeP(e), Q(0.068, 0.07, 0.05))))
  const slit = union(0, ...both((e) => E(add3(eyeP(e), Q(e * 0.012, 0, 0.034)), Q(0.024, 0.052, 0.024))))
  const glint = union(0, ...both((e) => S(add3(eyeP(e), Q(e * 0.01 + 0.02, 0.028, 0.05)), 0.012 * s)))
  const bx = (role, f, c, r, step, tris) => ({ role, f, ...box(P(...c), Q(...r)), step: step * s, err: step * 0.3 * s, tris })
  return {
    f: union(0.03 * s, head, ...ears.map((x) => x.f)), head, ears,
    extra: [bx('iris', iris, [0, 0.05, 0.25], [0.3, 0.12, 0.14], 0.02, 100), bx('eye', union(0, slit), [0, 0.05, 0.28], [0.3, 0.12, 0.14], 0.012, 80), bx('glint', glint, [0, 0.07, 0.3], [0.3, 0.08, 0.12], 0.006, 40), bx('pink', nose, [0, -0.035, 0.36], [0.08, 0.06, 0.06], 0.011, 40), bx('eye', mouth, [0, -0.12, 0.33], [0.16, 0.08, 0.1], 0.008, 90), bx('whisker', whisk, [0, -0.1, 0.29], [0.52, 0.18, 0.12], 0.007, 200)],
    // Tabby: three bars up the brow and over the crown, two along each cheek.
    stripes: union(0, stroke(head, [P(0, 0.17, 0.3), P(0, 0.3, 0.12), P(0, 0.3, -0.12)], 0.03 * s), ...both((e) => union(0,
      stroke(head, [P(e * 0.09, 0.16, 0.29), P(e * 0.105, 0.28, 0.13), P(e * 0.1, 0.3, -0.08)], 0.026 * s),
      stroke(head, [P(e * 0.24, -0.02, 0.21), P(e * 0.34, 0.0, 0.08), P(e * 0.36, 0.03, -0.08)], 0.024 * s),
      stroke(head, [P(e * 0.25, -0.12, 0.18), P(e * 0.33, -0.12, 0.05), P(e * 0.34, -0.09, -0.09)], 0.024 * s)))),
  }
}
function cat(nap) {
  const s = 1.02
  if (nap) {
    // Curled up asleep-ish: a ring of a body, the head on the tail's end.
    const ring = chain(0.16, Array.from({ length: 10 }, (_, i) => { const a = -0.7 + (i / 9) * 4.4; return [0.42 * Math.cos(a), 0.34, 0.42 * Math.sin(a) * 1.05] }), [0.22, 0.27, 0.3, 0.32, 0.33, 0.34, 0.35, 0.36, 0.36, 0.32])
    const tail = chain(0.05, Array.from({ length: 9 }, (_, i) => { const a = 3.6 + (i / 8) * 2.4; return [0.74 * Math.cos(a), 0.15, 0.74 * Math.sin(a)] }), 0.11)
    const H = catHead([0.12, 0.6, 0.72], s * 0.94)
    const f = floor(union(0.08, ring, tail, H.f), 0, 0.02)
    // Bars down its back, from inside the curl over to the flank, and round the tail.
    const bars = Array.from({ length: 8 }, (_, i) => { const a = -0.35 + i * 0.44 + (i > 3 ? 0.12 : 0), at = (q, r) => { const m = 0.42 + r * Math.cos(q); return [m * Math.cos(a), 0.34 + r * Math.sin(q), m * Math.sin(a) * 1.05] }; return stroke(ring, [1.75, 1.2, 0.65, 0.05].map((q) => at(q, 0.34)), 0.042) }).filter((_, i) => i !== 3 && i !== 4)
    return { joints: {}, parts: [{ name: 'body', bone: 'body', at: [0, 0, 0], f, lo: [-1.0, -0.03, -1.0], hi: [1.05, 1.3, 1.25], step: 0.036, fine: 0.06, err: 0.011, tris: 700, regions: [['mark', union(0, H.stripes, ...bars)]], extra: H.extra }] }
  }
  const H = catHead([0, 1.38, 0.3], s)
  const body = union(0.14, E([0, 0.5, -0.18], [0.44, 0.48, 0.52]), E([0, 0.78, 0.05], [0.33, 0.45, 0.32]), C([0, 0.95, 0.1], [0, 1.2, 0.2], 0.27, 0.22), ...both((e) => E([e * 0.3, 0.32, -0.08], [0.2, 0.33, 0.38])), ...both((e) => C([e * 0.16, 0.75, 0.25], [e * 0.15, 0.1, 0.38], 0.14, 0.095)))
  const paws = [...both((e) => E([e * 0.15, 0.075, 0.45], [0.11, 0.085, 0.16])), ...both((e) => E([e * 0.33, 0.08, 0.28], [0.12, 0.09, 0.21]))]
  const tail = chain(0.05, [[0, 0.16, -0.6], [0.3, 0.12, -0.72], [0.62, 0.11, -0.5], [0.72, 0.11, -0.08], [0.6, 0.11, 0.32], [0.46, 0.12, 0.5]], [0.13, 0.115, 0.11, 0.105, 0.1, 0.075])
  const f = floor(union(0.05, body, tail, ...paws, H.f), 0, 0.02)
  // Bars round its back, lower at the flanks, and rings round the tail.
  const bars = [[1.08, 0.34, 1.0], [0.92, 0.42, 1.15], [0.74, 0.5, 1.25], [0.55, 0.56, 1.3], [0.36, 0.6, 1.2]].map(([y, r, w]) => stroke(body, [-1, -0.5, 0, 0.5, 1].map((t) => [r * Math.sin(t * w), y - 0.12 * t * t, -0.1 - r * Math.cos(t * w)]), 0.04))
  const tp = [[0.3, 0.12, -0.72], [0.62, 0.11, -0.5], [0.72, 0.11, -0.08], [0.6, 0.11, 0.32]], td = [[1, 0, 0.1], [0.45, 0, 0.9], [0, 0, 1], [-0.4, 0, 0.92]]
  bars.push(...tp.map((p, i) => (x, y, z) => Math.max(Math.abs((x - p[0]) * td[i][0] + (z - p[2]) * td[i][2]) - 0.036, len3(x - p[0], y - p[1], z - p[2]) - 0.17)))
  return { joints: {}, parts: [{ name: 'body', bone: 'body', at: [0, 0, 0], f, lo: [-0.75, -0.03, -0.95], hi: [0.95, 2.05, 0.85], step: 0.036, fine: 0.06, err: 0.011, tris: 800, regions: [['light', (x, y, z) => Math.min(Math.max(len3(x / 0.2, (y - 0.82) / 0.32, (z - 0.42) / 0.3) * 0.2 - 0.2, -1), Math.max(y - 0.16, 0.22 - z), len3(x / 0.19, (y - 1.26) / 0.13, (z - 0.62) / 0.2) * 0.13 - 0.13)], ['mark', union(0, H.stripes, ...bars)]], extra: H.extra }] }
}

// A rat, 2.3 studs nose to rump; client/Sewer draws its tail and moves its paws.
function rat() {
  const o = [0, 0.48, 0.92]
  const body = union(0.14, E([0, 0.42, -0.1], [0.42, 0.37, 0.72]), E([0, 0.42, -0.45], [0.42, 0.38, 0.42]), C([0, 0.45, 0.4], [0, 0.48, 0.75], 0.3, 0.24))
  const head = union(0.08, C([0, 0, -0.12], [0, -0.02, 0.12], 0.25, 0.23), C([0, -0.03, 0.12], [0, -0.08, 0.48], 0.19, 0.075))
  const ears = leaf([0.13, 0.15, -0.06], [0.27, 0.42, -0.12], 0.125, 0.045)
  const whisk = union(0, ...both((e) => [0, 1, 2].map((i) => C([e * 0.07, -0.08, 0.4], [e * 0.36, -0.02 - i * 0.06, 0.34 - i * 0.03], 0.008, 0.005))).flat())
  const teeth = union(0, ...both((e) => C([e * 0.018, -0.14, 0.45], [e * 0.018, -0.2, 0.46], 0.016, 0.014)))
  const t = { step: 0.028, fine: 0.06, err: 0.008 }
  return {
    joints: { neck: o }, parts: [
      { name: 'body', bone: 'body', at: [0, 0, 0], f: locks(body, 420, [0, 0.42, -0.1], [0.42, 0.4, 0.85], (q) => Math.min((0.72 - q[2]) / 0.2, (q[1] - 0.12) / 0.1), (q) => [q[0] * 0.4, -0.45, -1], 0.16, 0.027), lo: [-0.6, 0, -1.0], hi: [0.6, 0.95, 1.1], tris: 420, ...t, regions: [['light', (x, y) => y - 0.2]] },
      { name: 'head', bone: 'neck', at: o, f: union(0.03, head, ...ears.map((x) => x.f)), lo: [-0.5, -0.35, -0.45], hi: [0.5, 0.5, 0.65], tris: 420, ...t, regions: [['pink', (x, y, z) => Math.min(...ears.map((e) => e.f(x, y, z))) - 0.012 + Math.max(0, 0.2 - y)]], extra: [extra('pink', S([0, -0.065, 0.55], 0.055), [0, -0.065, 0.55], 0.09, 40, 0.02), extra('whisker', union(0, whisk, teeth), [0, -0.08, 0.36], [0.42, 0.18, 0.18], 160, 0.009), ...eyes(head, [0.16, 0.08, 0.2], 0.05, 0.75, 36)] },
      { name: 'paw', bone: 'body', at: [0, 0, 0], role: 'pink', f: floor(union(0.03, E([0, 0.07, 0], [0.085, 0.07, 0.11]), ...[-0.05, 0, 0.05].map((x) => C([x, 0.04, 0.06], [x * 1.4, 0.03, 0.17], 0.028, 0.016))), 0, 0.01), lo: [-0.16, -0.02, -0.16], hi: [0.16, 0.2, 0.24], step: 0.02, err: 0.006, tris: 90 },
    ],
  }
}

// ---- The island's sea creatures ----------------------------------------------------------------

function crab() {
  const shell = union(0.08, E([0, 0.42, 0], [0.68, 0.27, 0.47]), E([0, 0.36, 0.22], [0.5, 0.2, 0.3]), ...[-2, -1, 1, 2].map((i) => S([i * 0.24, 0.42, 0.36 - Math.abs(i) * 0.05], 0.06)))
  const stalks = union(0, ...both((e) => C([e * 0.17, 0.5, 0.36], [e * 0.21, 0.8, 0.45], 0.045, 0.04)))
  const legs = union(0.03, ...both((e) => [0, 1, 2, 3].map((j) => { const z = 0.2 - j * 0.2, s = (1 - j) * 0.16; return chain(0.02, [[e * 0.5, 0.36, z], [e * 0.88, 0.5, z + s * 0.6], [e * 1.12, 0.26, z + s], [e * 1.2, 0.02, z + s * 1.2]], [0.075, 0.065, 0.05, 0.018]) })).flat())
  const claws = union(0.03, ...both((e) => {
    const c = [e * 0.72, 0.42, 0.88]
    return union(0.05, chain(0.03, [[e * 0.5, 0.38, 0.3], [e * 0.9, 0.42, 0.5], c], [0.085, 0.09, 0.1]), E(c, [0.18, 0.15, 0.24]), chain(0.02, [add3(c, [e * 0.07, 0.02, 0.15]), add3(c, [e * 0.08, 0.03, 0.34]), add3(c, [-e * 0.05, 0.02, 0.5])], [0.09, 0.07, 0.015]), chain(0.02, [add3(c, [-e * 0.1, 0.0, 0.15]), add3(c, [-e * 0.16, 0, 0.3]), add3(c, [-e * 0.09, 0.0, 0.42])], [0.065, 0.05, 0.015]))
  }))
  return { joints: {}, parts: [
    { name: 'body', bone: 'body', at: [0, 0, 0], f: union(0.04, shell, stalks), lo: [-0.8, 0.05, -0.6], hi: [0.8, 0.95, 0.65], step: 0.035, fine: 0.035, err: 0.01, tris: 420, regions: [['light', (x, y) => y - 0.3], ['spot', (x, y, z) => { let d = 1; for (const [a, b, r] of [[0.28, -0.1, 0.07], [-0.3, -0.05, 0.075], [0.05, -0.25, 0.06], [-0.1, 0.12, 0.05], [0.45, 0.1, 0.05], [-0.48, -0.18, 0.045]]) d = Math.min(d, len3(x - a, 0, z - b) - r); return y < 0.45 ? 1 : d }]], extra: [extra('eye', union(0, ...both((e) => S([e * 0.215, 0.84, 0.46], 0.08))), [0, 0.84, 0.46], [0.34, 0.12, 0.12], 90, 0.03), extra('glint', union(0, ...both((e) => S([e * 0.215 + 0.02, 0.88, 0.525], 0.02))), [0, 0.88, 0.525], [0.3, 0.04, 0.04], 40, 0.01)] },
    { name: 'claws', bone: 'claws', at: [0, 0, 0], role: 'mark', f: claws, lo: [-1.15, 0.15, 0.1], hi: [1.15, 0.72, 1.5], step: 0.028, err: 0.007, tris: 480, regions: [['light', (x, y, z) => 1.18 - z]] },
    { name: 'legs', bone: 'legs', at: [0, 0, 0], role: 'mark', f: legs, lo: [-1.35, -0.02, -0.9], hi: [1.35, 0.7, 0.6], step: 0.034, err: 0.01, tris: 460 },
  ] }
}

function turtle() {
  const dome = (x, y, z) => smax(E([0, 0.45, 0], [1.5, 1.08, 1.95])(x, y, z), 0.42 - y, 0.12)
  // The scutes: a row down the middle and one each side, a groove between.
  const cells = [[0, 0], [0, 1.05], [0, -1.05], [0.95, 0.52], [-0.95, 0.52], [0.95, -0.52], [-0.95, -0.52], [0.8, 1.4], [-0.8, 1.4], [0.8, -1.4], [-0.8, -1.4], [0, 1.95], [0, -1.95], [1.7, 0], [-1.7, 0], [1.6, 1.1], [-1.6, 1.1], [1.6, -1.1], [-1.6, -1.1]]
  const seam = (x, z) => { let a = 9, b = 9; for (const [p, q] of cells) { const d = len3(x - p, 0, z - q); if (d < a) { b = a; a = d } else if (d < b) b = d } return b - a }
  const shell = (x, y, z) => dome(x, y, z) + 0.05 * Math.exp(-((seam(x, z) / 0.09) ** 2)) * clamp((y - 0.6) / 0.2, 0, 1)
  const rim = (x, y, z) => len3((len3(x / 1.55, 0, z / 2.0) - 1) * 1.55, (y - 0.5) / 1, 0) - 0.13 + 0.03 * Math.cos(Math.atan2(x, z) * 22)
  const plate = E([0, 0.38, 0], [1.35, 0.25, 1.8])
  const o = [0, 0.62, 2.0]
  const head = union(0.12, C([0, 0, -0.35], [0, 0.03, 0.1], 0.3, 0.33), E([0, 0.05, 0.25], [0.35, 0.33, 0.42]), E([0, -0.02, 0.55], [0.22, 0.2, 0.22]))
  const paddle = (e, l, w, back) => { const pts = Array.from({ length: 6 }, (_, i) => { const t = i / 5; return [e * l * t * (1 - 0.12 * t), 0.02 - 0.12 * t, (back ? -0.5 : -0.75) * l * t * t * 0.7 + 0.1 * Math.sin(t * 3)] }); const c = chain(0.06, pts, pts.map((_, i) => w * lerp(0.72, 1, Math.sin((i / 5) * 2.4)) * (i === 5 ? 0.45 : 1))); return (x, y, z) => smax(c(x, y, z), Math.abs(y - 0.02 + 0.12 * clamp((e * x) / l, 0, 1)) - 0.1, 0.07) }
  const t = { step: 0.06, fine: 0.11, err: 0.018 }
  // Pale-edged scales on the skin.
  const scales = (k) => (x, y, z) => Math.abs(Math.sin(x * k + Math.sin(z * k))) + Math.abs(Math.sin(z * k * 0.9)) - 0.42
  return { joints: { flipper: [1.05, 0.42, 1.15], back: [0.95, 0.4, -1.45] }, parts: [
    { name: 'body', bone: 'body', at: [0, 0, 0], f: shell, role: 'coat', lo: [-1.65, 0.25, -2.1], hi: [1.65, 1.65, 2.1], tris: 1500, ...t, regions: [['mark', (x, y, z) => seam(x, z) - 0.11 * clamp((y - 0.55) / 0.35, -0.2, 1)]], extra: [{ role: 'rim', f: rim, lo: [-1.8, 0.25, -2.25], hi: [1.8, 0.75, 2.25], step: 0.055, err: 0.015, tris: 420 }, { role: 'belly', f: plate, lo: [-1.45, 0.08, -1.9], hi: [1.45, 0.7, 1.9], step: 0.08, err: 0.02, tris: 160 }, { role: 'skin', f: C([0, 0.4, -1.9], [0, 0.32, -2.35], 0.14, 0.03), lo: [-0.25, 0.1, -2.5], hi: [0.25, 0.65, -1.7], step: 0.04, err: 0.012, tris: 50 }] },
    { name: 'head', bone: 'neck', at: o, f: head, role: 'skin', lo: [-0.5, -0.45, -0.8], hi: [0.5, 0.5, 0.95], step: 0.042, fine: 0.08, err: 0.012, tris: 300, regions: [['beak', (x, y, z) => 0.6 - z + Math.max(0, y - 0.1)]], extra: eyes(head, [0.28, 0.12, 0.36], 0.075, 0.75, 40) },
    ...[-1, 1].flatMap((e) => { const s = e < 0 ? 'L' : 'R'; return [
      { name: `front${s}`, bone: `front${s}`, at: [e * 1.05, 0.42, 1.15], f: paddle(e, 1.75, 0.42), role: 'skin', lo: [-2.1, -0.32, -1.7], hi: [2.1, 0.32, 0.65], step: 0.05, fine: 0.09, err: 0.014, tris: 220 },
      { name: `back${s}`, bone: `back${s}`, at: [e * 0.95, 0.4, -1.45], f: paddle(e, 0.95, 0.33, true), role: 'skin', lo: [-1.4, -0.32, -1.2], hi: [1.4, 0.32, 0.55], step: 0.05, fine: 0.09, err: 0.014, tris: 140 }] }),
  ] }
}

function dolphin() {
  const spine = Array.from({ length: 11 }, (_, i) => { const t = i / 10; return [0, -0.1 + 0.28 * Math.sin(t * Math.PI), lerp(2.6, -3.0, t)] })
  const rad = [0.42, 0.66, 0.8, 0.86, 0.86, 0.8, 0.68, 0.52, 0.36, 0.24, 0.17]
  const body = union(0.12, chain(0.2, spine, rad), C([0, -0.28, 2.75], [0, -0.33, 3.75], 0.24, 0.13), E([0, 0.02, 2.65], [0.45, 0.45, 0.55]))
  const fin = union(0.12, blade([0, 0.6, 0.1], [0, 1.5, -0.95], 0.3, 0.085, [0, 0, 1]), blade([0, 0.72, 0.35], [0, 0.82, -0.95], 0.2, 0.1, [0, 1, 0]))
  const wing = (e) => blade([e * 0.55, -0.4, 1.25], [e * 1.5, -0.85, 0.55], 0.3, 0.075, [0, 0, 1])
  const mouth = lineOn(body, [[-0.3, -0.32, 2.75], [-0.17, -0.38, 3.3], [0, -0.38, 3.86], [0.17, -0.38, 3.3], [0.3, -0.32, 2.75]], 0.018)
  const fins = union(0, fin, wing(-1), wing(1))
  const whole = union(0.1, body, fins)
  const flukes = union(0.12, ...both((e) => blade([0, 0, 0.1], [e * 1.3, 0, -0.62], 0.32, 0.085, [0, 0, 1])), C([0, 0, 0.12], [0, 0, -0.25], 0.165, 0.11))
  const stern = [0, -0.1, -3.0]
  return { joints: { tail: [0, -0.1, -3.0] }, parts: [
    { name: 'body', bone: 'body', at: [0, 0, 0], f: whole, lo: [-1.75, -1.1, -3.3], hi: [1.75, 1.85, 4.05], light: meldLight(0.2, whole, shift(flukes, stern)), step: 0.065, fine: 0.09, err: 0.013, tris: 1300, regions: [['light', (x, y, z) => smax(y + 0.34 - 0.1 * Math.sin(z * 1.1 + 0.6) + Math.max(0, -1.9 - z) * 0.5, 0.07 - fins(x, y, z), 0.06)]], extra: [extra('eye', mouth, [0, -0.35, 3.3], [0.42, 0.14, 0.68], 120, 0.02), ...eyes(body, [0.42, 0.02, 2.55], 0.075, 0.9, 40)] },
    { name: 'flukes', bone: 'tail', at: stern, f: flukes, light: meldLight(0.2, flukes, shift(whole, stern.map((v) => -v))), lo: [-1.75, -0.3, -1.1], hi: [1.75, 0.3, 0.6], step: 0.045, err: 0.012, tris: 320 },
  ] }
}

// A whale's tail as it sounds: the stock out of the sea, the flukes spread on top.
function whale() {
  const stock = chain(0.6, [[0, -4.6, -0.2], [0, -1.5, 0], [0, 1.8, 0.05], [0, 4.0, 0.0]], [2.0, 1.55, 1.0, 0.62])
  const keel = (x, y, z) => smax(len3(x / 0.35, (z + 0.0) / lerp(2.1, 0.85, clamp((y + 4.5) / 8.5, 0, 1)), 0) * 0.35 - 0.35, Math.abs(y) - 4.4, 0.3)
  const mid = (t) => 4.2 + 1.5 * Math.sin(t * 1.9) - 0.9 * t * t
  const fluke = both((e) => {
    const pts = Array.from({ length: 19 }, (_, i) => { const t = i / 18; return [e * 7.4 * t, mid(t), -0.25 * t] })
    const c = chain(0.1, pts, pts.map((_, i) => lerp(1.25, 0.3, (i / 18) ** 1.3)))
    // (Flat front to back, a swept leading edge.)
    return (x, y, z) => smax(c(x, y, z), Math.abs(z + 0.25 * clamp((e * x) / 7.4, 0, 1)) - lerp(0.45, 0.12, clamp((e * x) / 7.4, 0, 1)), 0.25)
  })
  const f = union(0.4, stock, keel, ...fluke)
  // (The pale patch under each fluke, tapering out along it.)
  const pt = Array.from({ length: 12 }, (_, i) => lerp(0.2, 0.8, i / 11)), pale = chain(0.05, pt.map((t) => [7.4 * t, mid(t) - 0.08, 0]), pt.map((_, i) => 0.18 + 0.36 * Math.sin((0.12 + 0.88 * (i / 11) ** 0.8) * Math.PI)))
  const barn = (p) => S(onto(f, p), 0.24)
  return { joints: {}, parts: [{ name: 'body', bone: 'body', at: [0, 0, 0], f, lo: [-8.2, -4.9, -2.6], hi: [8.2, 6.8, 2.6], step: 0.1, fine: 0.2, err: 0.022, tris: 2600, regions: [['light', (x, y, z) => Math.max(pale(Math.abs(x), y, 0), -z - 0.034 * Math.abs(x))]], extra: [{ role: 'barnacle', f: union(0.05, ...[[1.2, 1.2, 0.8], [1.35, 0.85, 0.6], [1.0, 2.6, 0.7], [-1.3, -0.4, 0.8], [-1.1, -0.1, 1.1], [6.6, 4.9, 0.2], [-6.3, 5.0, 0.2], [-6.0, 5.2, 0.2]].map(barn)), lo: [-7.2, -1.2, -1], hi: [7.2, 6.4, 2.2], step: 0.07, err: 0.02, tris: 500 }] }] }
}

// A little reef fish, 1.6 studs long.
function fish() {
  const flat = (f, w, k) => (x, y, z) => smax(f(x, y, z), Math.abs(x) - w, k)
  const body = E([0, 0, 0.05], [0.2, 0.4, 0.62])
  const tail = flat(cut(0.03, union(0.05, ...both((e) => C([0, 0, -0.5], [0, e * 0.3, -0.92], 0.09, 0.09))), S([0, 0, -1.12], 0.2)), 0.04, 0.03)
  const fins = flat(union(0.05, C([0, 0.32, 0.25], [0, 0.42, -0.35], 0.1, 0.09), C([0, -0.32, 0.0], [0, -0.4, -0.32], 0.09, 0.07)), 0.035, 0.03)
  const side = union(0, ...both((e) => blade([e * 0.17, -0.05, 0.15], [e * 0.34, -0.14, -0.16], 0.09, 0.03, [0, 1, 0])))
  return { joints: {}, parts: [{ name: 'body', bone: 'body', at: [0, 0, 0], f: body, lo: [-0.3, -0.5, -0.7], hi: [0.3, 0.5, 0.75], step: 0.045, fine: 0.09, err: 0.012, tris: 220, regions: [['stripe', (x, y, z) => Math.min(Math.abs(z - 0.27) - 0.075, Math.abs(z + 0.17) - 0.07)]], extra: [{ role: 'fin', f: union(0.02, tail, fins, side), lo: [-0.42, -0.6, -1.15], hi: [0.42, 0.62, 0.5], step: 0.034, err: 0.01, tris: 280 }, ...eyes(body, [0.14, 0.1, 0.42], 0.06, 0.85, 40)] }] }
}

const KINDS = {
  cow,
  horse: () => horse('horse'),
  stag: () => horse('stag'),
  doe: () => horse('doe'),
  carousel,
  sheep,
  pig,
  hen: () => fowl(false),
  rooster: () => fowl(true),
  // Flying: the farmland's crows, the coast's gulls and pelicans, the jungle's parrots and toucans.
  crow: () => flyer({ beak: 'sharp', k: 0.92 }),
  gullfly: () => flyer({ beak: 'gull', tail: [0.55, 0.17], tip: true, tipLen: 1.12, feet: true, k: 0.92, regions: () => [] }),
  pelican: () => flyer({ beak: 'pelican', headR: 0.2, neck: 0.12, lift: 0.12, tail: [0.35, 0.2], tip: true, k: 1.6 }),
  parrot: () => flyer({ beak: 'hook', headR: 0.27, tail: [1.6, 0.09], tip: true, tipLen: 0.85, eye: 0.055, k: 0.8, regions: (h, hr) => [['light', (x, y, z) => len3((Math.abs(x) - 0.2) / 0.14, (y - h[1]) / 0.13, (z - h[2] - 0.1) / 0.14) * 0.13 - 0.13], ['tail', (x, y, z) => z + 1.0]] }),
  toucan: () => flyer({ beak: 'toucan', headR: 0.25, tail: [0.75, 0.12], eye: 0.055, k: 0.8, regions: (h) => [['light', (x, y, z) => len3(x / 0.26, (y - h[1] + 0.17) / 0.2, (z - h[2] - 0.05) / 0.26) * 0.2 - 0.2]] }),
  // Standing: a gull on the quays, the birds Ranger's side quest looks for.
  gull: () => standing({ leg: 0.36, head: [0, 1.3, 0.62], headR: 0.235, beak: 'gull', tilt: 0.12, tail: 0.35, legR: 0.04, toe: 0.2, k: 0.95 }),
  eagle: () => standing({ leg: 0.42, head: [0, 1.62, 0.55], headR: 0.25, neckR: [0.36, 0.24], beak: 'hook', tilt: 0.75, tail: 0.55, legR: 0.075, toe: 0.26, k: 1.6, plumes: true, fine: 0.045, regions: ({ o }) => [['head', (x, y, z) => o[1] - 0.3 - y + (o[2] - z) * 0.35 + 0.02 * Math.sin(Math.atan2(x, z - o[2] + 0.15) * 9)]] }),
  heron: () => standing({ leg: 2.0, head: [0, 3.75, 0.8], headR: 0.2, neckPts: [[0, 2.6, 0.45], [0, 2.85, 0.85], [0, 3.15, 0.8], [0, 3.42, 0.55], [0, 3.72, 0.68]], neckR: [0.26, 0.17, 0.125, 0.12, 0.15], beak: 'dagger', beakLen: 0.75, tilt: 0.45, tail: 0.2, legR: 0.042, toe: 0.32, crest: true, eye: 0.042, k: 1.4, regions: ({ o }) => [['head', (x, y, z) => Math.min(2.75 - y + (z - 0.4) * -0.6, 1) + 0]] }),
  kingfisher: () => standing({ leg: 0.2, head: [0, 1.18, 0.42], headR: 0.33, neckR: [0.36, 0.3], beak: 'dagger', beakLen: 0.6, tilt: 0.7, tail: 0.1, legR: 0.045, toe: 0.17, eye: 0.06, k: 0.8, regions: ({ o, y }) => [['light', (x, yy, z) => len3((Math.abs(x) - 0.27) / 0.1, (yy - o[1] + 0.05) / 0.08, (z - o[2] + 0.12) / 0.14) * 0.08 - 0.08], ['belly', (x, yy, z) => Math.max(yy - o[1] + 0.13, -(z - 0.05 - (0.62 - yy) * -0.5) + Math.abs(x) * 0.6)]] }),
  owl,
  drake: () => duck('drake'),
  duckhen: () => duck('hen'),
  duckling: () => duck('chick'),
  cat: () => cat(false),
  catnap: () => cat(true),
  rat,
  crab,
  turtle,
  dolphin,
  whale,
  fish,
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await MeshoptSimplifier.ready
  const only = process.env.ONLY?.split(',')
  const file = join(HERE, 'animals.json')
  const old = only && existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
  const list = Object.entries(KINDS).map(([name, make]) => {
    const kept = only && !only.includes(name) && old.find((m) => m.name === name)
    if (kept) return kept
    const t0 = Date.now()
    const { joints, parts, scale: k = 1 } = make()
    let tris = 0, n = 0
    const meshes = parts.flatMap((p) => {
      // (Small creatures' outlines, rounder than their parts ask for.)
      const finer = (q) => ({ ...q, err: (q.err ?? 0.0015) * 0.45, tris: Math.round(q.tris * 2.4) })
      const made = piece(p.name, joints.foreTop > 0 || name === 'carousel' ? p : { ...finer(p), extra: (p.extra ?? []).map(finer) })
      const w = p.mirror ? 2 : 1
      tris += made.count * w
      return Object.entries(made.subs).map(([role, s]) => {
        n += w
        // Turned to face -z, and moved so the mesh's middle is its origin.
        const pos = s.pos.map((v, i) => (i % 3 === 1 ? v : -v) * k)
        const nrm = s.nrm.map((v, i) => (i % 3 === 1 ? v : -v || 0))
        const lo = [0, 1, 2].map((a) => pos.reduce((m, v, i) => (i % 3 === a ? Math.min(m, v) : m), 1e9))
        const hi = [0, 1, 2].map((a) => pos.reduce((m, v, i) => (i % 3 === a ? Math.max(m, v) : m), -1e9))
        const c = lo.map((v, a) => (v + hi[a]) / 2)
        const at = [-p.at[0] * k, p.at[1] * k, -p.at[2] * k]
        return { part: p.name, role, bone: p.bone, mirror: !!p.mirror, at: c.map((v, a) => r4(v + at[a])), size: lo.map((v, a) => r4(hi[a] - v)), pos: pos.map((v, i) => r4(v - c[i % 3])), nrm, idx: s.idx, tuck: s.tuck }
      })
    })
    const j = Object.fromEntries(Object.entries(joints).map(([key, v]) => [key, Array.isArray(v) ? [-v[0] * k, v[1] * k, -v[2] * k].map((x) => r4(x) || 0) : r4(v * k)]))
    console.log(`${name}: ${tris} triangles in ${n} parts (${Date.now() - t0} ms)`)
    return { name, joints: j, meshes }
  })
  writeFileSync(file, JSON.stringify(list))
  const v = (a) => (Array.isArray(a) ? `{ ${a.join(', ')} }` : a)
  writeFileSync(join(ROOT, 'src/shared/AnimalShapes.luau'), `-- GENERATED by tools/models/props/animals.mjs. Don't edit by hand.
-- The sculpted animals (shared/Animals lays them out; client/AnimalMeshes draws them): per kind its
-- meshes { part, role (its colour's job), bone, middle x y z, size w h d, both sides? } and the
-- joints its bones turn on. In studs, feet on y = 0, facing -z. Each mesh is the Catalog model
-- "animals:<kind>:<part>:<role>".
local AnimalShapes: { [string]: { joints: { [string]: any }, meshes: { { any } } } } = {
${list.map((d) => `\t${d.name} = {\n\t\tjoints = { ${Object.entries(d.joints).map(([k, x]) => `${k} = ${v(x)}`).join(', ')} },\n\t\tmeshes = {\n${d.meshes.map((m) => `\t\t\t{ "${m.part}", "${m.role}", "${m.bone}", ${m.at.join(', ')}, ${m.size.join(', ')}, ${m.mirror} },`).join('\n')}\n\t\t},\n\t},`).join('\n')}
}

return AnimalShapes
`)
}
