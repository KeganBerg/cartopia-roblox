// Models the Catacombs' bones as real 3D meshes (Kegan, 2026-12-21: "They need to be 3-D"): a
// skull, a long bone, a slab of bone ends stacked the ossuary's way (in two cuts), and two whole
// skeletons, standing and slumped. Each is a signed distance field (spheres, ellipsoids and
// capsules melted together, sockets and holes cut out), turned into triangles with surface nets,
// simplified with meshoptimizer and shaded smooth from the field itself. The deep insides (eye
// sockets, the nose, marrow holes) come out as a second, dark mesh, as Roblox draws a mesh in one
// colour.
//
//   node tools/models/props/bones.mjs
//
// Writes tools/models/props/bones.json (build.mjs adds each as a model "bones:<name>", uploaded
// with the other meshes) and src/shared/BoneShapes.luau (each model's box: what shared/Catacombs
// and shared/Sewer size and place their pieces by). One unit is one stud. Every model faces +z
// with y up, as a piece does in its frame.

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../..')
const { MeshoptSimplifier } = createRequire(join(ROOT, 'tools/models/package.json'))('meshoptimizer')

// ---------------------------------------------------------------------------------------------
// Distance fields

export const len3 = (x, y, z) => Math.sqrt(x * x + y * y + z * z)
export const clamp = (x, a, b) => Math.min(b, Math.max(a, x))
// Smooth union / intersection (k: how wide the blend, in studs).
export function smin(a, b, k) {
  if (k <= 0) return Math.min(a, b)
  const h = clamp(0.5 + (0.5 * (b - a)) / k, 0, 1)
  return b + (a - b) * h - k * h * (1 - h)
}
export const smax = (a, b, k) => -smin(-a, -b, k)

export function ellipsoid(px, py, pz, c, r) {
  const x = (px - c[0]) / r[0], y = (py - c[1]) / r[1], z = (pz - c[2]) / r[2]
  const k0 = len3(x, y, z)
  const k1 = len3(x / r[0], y / r[1], z / r[2])
  return k1 < 1e-9 ? -Math.min(...r) : (k0 * (k0 - 1)) / k1
}
// A capsule from a to b, radius ra at a and rb at b (a round cone, near enough).
export function capsule(px, py, pz, a, b, ra, rb = ra) {
  const bx = b[0] - a[0], by = b[1] - a[1], bz = b[2] - a[2]
  const qx = px - a[0], qy = py - a[1], qz = pz - a[2]
  const t = clamp((qx * bx + qy * by + qz * bz) / (bx * bx + by * by + bz * bz), 0, 1)
  return len3(qx - bx * t, qy - by * t, qz - bz * t) - (ra + (rb - ra) * t)
}
// A box of half-size h with its edges rounded by r.
export function roundBox(px, py, pz, h, r) {
  const qx = Math.abs(px) - h[0] + r, qy = Math.abs(py) - h[1] + r, qz = Math.abs(pz) - h[2] + r
  return len3(Math.max(qx, 0), Math.max(qy, 0), Math.max(qz, 0)) + Math.min(Math.max(qx, qy, qz), 0) - r
}
// Shapes as functions of a point, so they can be combined.
export const E = (c, r) => (x, y, z) => ellipsoid(x, y, z, c, r)
export const S = (c, r) => (x, y, z) => len3(x - c[0], y - c[1], z - c[2]) - r
export const C = (a, b, ra, rb) => (x, y, z) => capsule(x, y, z, a, b, ra, rb)
export const union = (k, ...fs) => (x, y, z) => {
  let d = fs[0](x, y, z)
  for (let i = 1; i < fs.length; i++) d = smin(d, fs[i](x, y, z), k)
  return d
}
export const cut = (k, f, ...gs) => (x, y, z) => {
  let d = f(x, y, z)
  for (const g of gs) d = smax(d, -g(x, y, z), k)
  return d
}
// f with the soft fillet it makes where it meets g (both in f's own space): each of two shapes that
// turn on each other gets its half, so together they look like one skin, and either still ends
// tidily inside the other. sink: this one lies that far under where the two halves overlap, so they
// don't fight over the same spot.
export const meld = (k, f, g, sink = 0) => (x, y, z) => {
  const a = f(x, y, z), b = g(x, y, z)
  if (b > k) return a
  return smax(smin(a, b, k) + sink * clamp(2 - (2 * b) / k, 0, 1), a - k * 0.3, k * 0.04)
}
// Which way f faces for the light, taken together with g so no seam shows where they meet; well
// inside g (seen only once they've turned) it's f's own way. own: f's, if not simply its slope.
export const meldLight = (k, f, g, own = (x, y, z) => grad(f, x, y, z, 0.006)) => {
  const both = union(k, f, g)
  return (x, y, z) => {
    const b = g(x, y, z)
    const n = own(x, y, z)
    if (b > k) return n
    const w = clamp(-b / k, 0, 1) ** 0.5, m = grad(both, x, y, z, 0.006).map((v, i) => v * (1 - w) + n[i] * w)
    const l = len3(...m) || 1
    return m.map((v) => v / l)
  }
}
// A shape moved and turned: f drawn with its origin at o, turned yaw about y, then pitch about x,
// then roll about z (radians).
export function place(f, o, yaw = 0, pitch = 0, roll = 0) {
  const cy = Math.cos(yaw), sy = Math.sin(yaw), cp = Math.cos(pitch), sp = Math.sin(pitch), cr = Math.cos(roll), sr = Math.sin(roll)
  return (x, y, z) => {
    let px = x - o[0], py = y - o[1], pz = z - o[2]
    // (world = yaw * pitch * roll * local: undo the yaw first)
    ;[px, pz] = [px * cy - pz * sy, px * sy + pz * cy]
    ;[py, pz] = [py * cp + pz * sp, -py * sp + pz * cp]
    ;[px, py] = [px * cr + py * sr, -px * sr + py * cr]
    return f(px, py, pz)
  }
}
// A chain of capsules through points (ribs, a jawbone), radius r.
export const chain = (k, pts, r) => union(k, ...pts.slice(1).map((p, i) => C(pts[i], p, Array.isArray(r) ? r[i] : r, Array.isArray(r) ? r[i + 1] : r)))

let seed = 11
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

// ---------------------------------------------------------------------------------------------
// The skull: about a stud tall, facing +z, its middle where the old skull's was (its frame origin).

function skullField() {
  // The cranium, a little long front to back and flat at the temples.
  const cranium = (x, y, z) => smax(ellipsoid(x, y, z, [0, 0.17, -0.1], [0.42, 0.43, 0.52]), Math.abs(x) - 0.4, 0.12)
  // The face: brow ridge, the bone round the eyes and nose, the cheekbones and their arches back
  // to the ears, the upper jaw holding the teeth.
  const brow = union(0.05, E([0, 0.07, 0.32], [0.36, 0.09, 0.13]), ...[-1, 1].map((e) => E([e * 0.17, 0.09, 0.36], [0.14, 0.06, 0.08])))
  const midface = E([0, -0.08, 0.23], [0.3, 0.22, 0.24])
  const maxilla = E([0, -0.28, 0.26], [0.2, 0.1, 0.15])
  // The skull's base behind the jaw (the ears' bone), so the cranium doesn't sit on air.
  const base = E([0, -0.1, -0.17], [0.35, 0.2, 0.36])
  const cheeks = [-1, 1].map((e) => union(0.04, E([e * 0.27, -0.15, 0.27], [0.11, 0.08, 0.12]), C([e * 0.31, -0.15, 0.22], [e * 0.4, -0.12, -0.08], 0.045, 0.04)))
  // Teeth on an arc, each its own rounded block with a groove between: the upper row hanging from
  // the maxilla, the lower standing in the jaw, meeting at the bite.
  const teeth = []
  for (const [y, R] of [[-0.388, 0.19], [-0.478, 0.178]]) {
    for (let i = -4; i <= 4; i++) {
      const t = i * 0.21
      const w = Math.abs(i) <= 1 ? 0.024 : Math.abs(i) <= 3 ? 0.027 : 0.034
      teeth.push(place(E([0, 0, 0], [w, 0.046, 0.03]), [R * Math.sin(t) * 1.12, y, 0.21 + R * Math.cos(t)], t))
    }
  }
  // The jaw: a U of bone under the teeth, the chin, a ramus up each side to the cheekbone's arch.
  const jawPts = []
  for (let i = -6; i <= 6; i++) {
    const t = i * 0.215
    jawPts.push([0.2 * Math.sin(t) * 1.3, -0.545 + Math.abs(i) * 0.008, 0.18 + 0.2 * Math.cos(t)])
  }
  const jaw = union(
    0.04,
    chain(0.03, jawPts, 0.058),
    E([0, -0.56, 0.37], [0.09, 0.06, 0.05]),
    // Back from the U's ends to the jaw's angles, then up as a flat ramus into the cheekbone's arch.
    ...[-1, 1].map((e) => union(0.07, C([e * 0.25, -0.475, 0.24], [e * 0.3, -0.5, 0.0], 0.055, 0.05), E([e * 0.305, -0.33, -0.0], [0.032, 0.18, 0.11]), C([e * 0.31, -0.26, -0.03], [e * 0.34, -0.13, -0.06], 0.045, 0.04))),
  )
  const solid = union(0.07, cranium, base, brow, midface, maxilla, ...cheeks)
  const eye = (e) => union(0.02, E([e * 0.165, -0.01, 0.42], [0.11, 0.105, 0.16]), E([e * 0.15, -0.02, 0.28], [0.085, 0.08, 0.13]))
  const nose = union(0.01, E([-0.03, -0.215, 0.45], [0.036, 0.072, 0.13]), E([0.03, -0.215, 0.45], [0.036, 0.072, 0.13]), E([0, -0.17, 0.43], [0.026, 0.045, 0.12]))
  // The temples hollow a little in front of the ears.
  const temple = (e) => E([e * 0.46, 0.0, 0.08], [0.08, 0.13, 0.16])
  const face = cut(0.025, solid, eye(-1), eye(1), nose, temple(-1), temple(1))
  const f = union(0.008, face, ...teeth, jaw)
  // Dark: the back of each socket and of the nose, a shell just inside the hollow and cut off
  // behind its rim, so the rim stays bone and the hollow reads deep.
  const inner = (g, rim) => (x, y, z) => smax(g(x, y, z) + 0.014, z - rim, 0.01)
  // And the bite: a dark slit behind the line where the rows of teeth meet.
  const bite = E([0, -0.433, 0.34], [0.13, 0.009, 0.065])
  const darkField = union(0, inner(eye(-1), 0.4), inner(eye(1), 0.4), inner(nose, 0.42), bite)
  return { f, darkField, dark: () => false, lo: [-0.5, -0.66, -0.66], hi: [0.5, 0.64, 0.6], step: 0.01, tris: 1300, darkTris: 160 }
}

// ---------------------------------------------------------------------------------------------
// A long bone (a femur): 2.5 studs along x, the round head and its neck at one end, two knuckles
// (condyles) at the other.

function femurField() {
  const L = 1.25
  const shaft = (x, y, z) => capsule(x, y, z, [-L + 0.25, 0, 0], [L - 0.25, 0, 0], 0.1, 0.095) - 0.012 * Math.cos((x / L) * Math.PI)
  const head = union(0.05, S([-L + 0.12, 0.06, 0], 0.15), C([-L + 0.12, 0.06, 0], [-L + 0.42, -0.02, 0], 0.085, 0.1), E([-L + 0.4, -0.08, 0], [0.09, 0.09, 0.08]))
  const knees = union(0.05, E([L - 0.15, -0.02, 0.085], [0.13, 0.13, 0.1]), E([L - 0.15, -0.02, -0.085], [0.13, 0.13, 0.1]), E([L - 0.3, 0, 0], [0.13, 0.11, 0.13]))
  const groove = E([L - 0.06, -0.02, 0], [0.12, 0.08, 0.03])
  const f = cut(0.02, union(0.06, shaft, head, knees), groove)
  return { f, dark: () => false, lo: [-1.45, -0.25, -0.25], hi: [1.45, 0.25, 0.25], step: 0.012, tris: 500 }
}

// ---------------------------------------------------------------------------------------------
// A slab of bone ends stacked the Paris way, w x h studs, standing proud of a wall (back at z 0,
// the ends up to `deep` in front). Round femur heads, double knuckles, shafts broken through to the
// marrow, packed in courses with a little give, none crossing the slab's edges so slabs side by
// side don't cut a bone in half.

function bankField(w, h, deep, s0) {
  seed = s0
  const ends = []
  const rows = Math.round(h / 0.34)
  const pitchY = h / rows
  for (let r = 0; r < rows; r++) {
    const cols = Math.round(w / 0.38)
    const pitchX = w / cols
    const shift = r % 2 ? pitchX / 2 : 0
    for (let c = 0; c < cols; c++) {
      const cx = -w / 2 + pitchX * (c + 0.5) + shift - (r % 2 && c === cols - 1 ? pitchX / 2 : 0) + (rnd() - 0.5) * 0.06
      const cy = -h / 2 + pitchY * (r + 0.5) + (rnd() - 0.5) * 0.05
      const kind = rnd()
      const size = 0.88 + rnd() * 0.24
      const front = deep - 0.02 - rnd() * 0.12
      const roll = rnd() * Math.PI * 2
      ends.push({ cx, cy, kind, size, front, roll })
    }
  }
  const pieces = ends.map((e) => {
    const s = e.size
    const rad = Math.min(0.19 * s, 0.2)
    let shape, hole = null
    if (e.kind < 0.42) {
      // A femur's ball, on its neck.
      shape = union(0.04, S([0, 0, e.front - rad], rad), C([0, 0, 0], [0, 0, e.front - rad], 0.11 * s))
    } else if (e.kind < 0.82) {
      // Two knuckles side by side, the bone's end seen from the knee.
      const k = 0.12 * s
      shape = union(0.05, S([-0.085 * s, 0, e.front - k], k), S([0.085 * s, 0, e.front - k], k), C([0, 0, 0], [0, 0, e.front - 0.15], 0.13 * s))
    } else {
      // A shaft snapped off, hollow.
      const r = 0.14 * s
      shape = union(0.02, C([0, 0, 0], [0, 0, e.front - 0.02], r), S([0, 0, e.front - 0.05], r * 0.98))
      hole = place(C([0, 0, e.front - 0.09], [0, 0, e.front + 0.2], 0.05 * s), [e.cx, e.cy, 0], 0, 0, e.roll)
      shape = cut(0.015, shape, C([0, 0, e.front - 0.09], [0, 0, e.front + 0.2], 0.05 * s))
    }
    return { f: place(shape, [e.cx, e.cy, 0], 0, 0, e.roll), hole, cx: e.cx, cy: e.cy }
  })
  // Each point looks only at the ends near it (a grid of buckets).
  const B = 0.5
  const buckets = new Map()
  for (const p of pieces) {
    for (let bx = Math.floor((p.cx - 0.3) / B); bx <= Math.floor((p.cx + 0.3) / B); bx++)
      for (let by = Math.floor((p.cy - 0.3) / B); by <= Math.floor((p.cy + 0.3) / B); by++) {
        const k = bx * 1000 + by
        if (!buckets.has(k)) buckets.set(k, [])
        buckets.get(k).push(p)
      }
  }
  const f = (x, y, z) => {
    const list = buckets.get(Math.floor(x / B) * 1000 + Math.floor(y / B))
    let d = 1
    if (list) for (const p of list) d = smin(d, p.f(x, y, z), 0.025)
    // Flat at the back (it stands against the wall), never past the slab's edges.
    d = smax(d, 0.03 - z, 0.01)
    d = smax(d, Math.abs(x) - w / 2, 0.01)
    return smax(d, Math.abs(y) - h / 2, 0.01)
  }
  const dark = (x, y, z) => {
    const list = buckets.get(Math.floor(x / B) * 1000 + Math.floor(y / B))
    if (list) for (const p of list) if (p.hole && p.hole(x, y, z) < 0.012) return true
    return false
  }
  return { f, dark, lo: [-w / 2 - 0.03, -h / 2 - 0.03, -0.02], hi: [w / 2 + 0.03, h / 2 + 0.03, deep + 0.03], step: 0.016, tris: Math.round(w * h * 380), err: 0.013 }
}

// ---------------------------------------------------------------------------------------------
// Skeletons. The standing one is about avatar height (feet at y 0, the skull's middle at 4.75,
// as the old guard), facing +z; the slumped one sits against a wall behind it (-z), its skull at
// 3.4 tilted, legs out in front, arms resting on its knees.

function skullAt(o, k, yaw = 0, pitch = 0, roll = 0) {
  const s = skullField()
  const f = place((x, y, z) => s.f(x / k, y / k, z / k) * k, o, yaw, pitch, roll)
  const darkField = place((x, y, z) => s.darkField(x / k, y / k, z / k) * k, o, yaw, pitch, roll)
  return { f, darkField }
}

// A long limb bone from a to b: a shaft that flares to a knob at each end.
function limb(a, b, r, knob) {
  return union(0.05, C(a, b, r, r * 0.92), S(a, knob), S(b, knob * 0.95))
}

function ribcage(top, k = 1) {
  const parts = []
  // The spine down the back and the breastbone in front.
  for (let i = 0; i < 5; i++) {
    const y = top - 0.05 - i * 0.28 * k
    parts.push(E([0, y, -0.24 * k], [0.13 * k, 0.09 * k, 0.12 * k]))
    parts.push(E([0, y, -0.35 * k], [0.04 * k, 0.07 * k, 0.07 * k]))
  }
  parts.push(C([0, top - 0.1, 0.3 * k], [0, top - 0.95 * k, 0.38 * k], 0.07 * k, 0.05 * k))
  // Ribs: each side an arc from the spine round to the breastbone, lower ones wider and dropping.
  for (let i = 0; i < 6; i++) {
    const y0 = top - 0.12 - i * 0.2 * k
    const half = (0.42 + Math.min(i, 3) * 0.05 - Math.max(0, i - 3) * 0.04) * k
    const depth = (0.33 + Math.min(i, 3) * 0.02) * k
    for (const e of [-1, 1]) {
      const pts = []
      for (let j = 0; j <= 6; j++) {
        const t = (j / 6) * Math.PI * (i < 5 ? 0.92 : 0.7)
        pts.push([e * half * Math.sin(t), y0 - Math.sin(t / 1.7) * 0.18 * k, -0.24 * k + depth - depth * Math.cos(t) * 1.05 + (j === 0 ? 0 : 0.0)])
      }
      parts.push(chain(0.02, pts, 0.042 * k))
    }
  }
  // Collarbones and shoulder blades.
  for (const e of [-1, 1]) {
    parts.push(chain(0.02, [[0, top + 0.02, 0.32 * k], [e * 0.3 * k, top + 0.08, 0.2 * k], [e * 0.62 * k, top + 0.1, 0]], 0.045 * k))
    parts.push(E([e * 0.38 * k, top - 0.35 * k, -0.33 * k], [0.22 * k, 0.28 * k, 0.04 * k]))
  }
  return union(0.03, ...parts)
}

function pelvisAt(c, k = 1) {
  const wing = (e) => cut(0.03, E([c[0] + e * 0.3 * k, c[1] + 0.06, c[2] - 0.02], [0.27 * k, 0.24 * k, 0.12 * k]), E([c[0] + e * 0.28 * k, c[1] + 0.12, c[2] + 0.1 * k], [0.18 * k, 0.17 * k, 0.1 * k]))
  return union(0.05, wing(-1), wing(1), E([c[0], c[1], c[2] - 0.12 * k], [0.13 * k, 0.2 * k, 0.09 * k]), C([c[0] - 0.24 * k, c[1] - 0.22, c[2] + 0.12 * k], [c[0] + 0.24 * k, c[1] - 0.22, c[2] + 0.12 * k], 0.05 * k))
}

function hand(wrist, dir, k = 1) {
  const fs = [E(wrist, [0.07 * k, 0.07 * k, 0.07 * k])]
  for (let i = -2; i <= 2; i++) {
    const sx = i * 0.035 * k
    const a = [wrist[0] + sx, wrist[1], wrist[2]]
    const b = [a[0] + dir[0] * 0.16 * k + sx * 0.4, a[1] + dir[1] * 0.16 * k, a[2] + dir[2] * 0.16 * k]
    const c = [b[0] + dir[0] * 0.12 * k + sx * 0.3, b[1] + dir[1] * 0.12 * k - 0.02, b[2] + dir[2] * 0.12 * k]
    fs.push(chain(0.01, [a, b, c], 0.018 * k))
  }
  return union(0.015, ...fs)
}

function foot(heel, k = 1) {
  const fs = [E([heel[0], heel[1] + 0.06, heel[2]], [0.08, 0.08, 0.1])]
  for (let i = -2; i <= 2; i++) {
    const x = heel[0] + i * 0.045
    fs.push(chain(0.01, [[heel[0] + i * 0.02, heel[1] + 0.08, heel[2] + 0.08], [x, heel[1] + 0.05, heel[2] + 0.34], [x, heel[1] + 0.03, heel[2] + 0.46]], [0.026, 0.022, 0.018]))
  }
  return union(0.02, ...fs)
}

function standingField() {
  const sk = skullAt([0, 4.75, 0.05], 1.05)
  const neck = []
  for (let i = 0; i < 4; i++) neck.push(E([0, 4.17 - i * 0.12, -0.08], [0.08, 0.05, 0.08]))
  const chest = ribcage(3.95)
  const lumbar = []
  for (let i = 0; i < 4; i++) lumbar.push(E([0, 2.62 - i * 0.14, -0.2], [0.1, 0.06, 0.09]))
  const pelvis = pelvisAt([0, 2.05, 0])
  const limbs = []
  for (const e of [-1, 1]) {
    // Arms hanging, a little out and forward; the forearm's two bones.
    const sh = [e * 0.72, 3.88, 0.02], el = [e * 0.86, 2.82, 0.06], wr = [e * 0.9, 1.9, 0.2]
    limbs.push(S(sh, 0.13), limb(sh, el, 0.07, 0.085))
    limbs.push(C(el, [wr[0] - e * 0.04, wr[1], wr[2]], 0.045, 0.04), C([el[0] + e * 0.03, el[1], el[2] - 0.02], [wr[0] + e * 0.04, wr[1], wr[2] - 0.02], 0.04, 0.045))
    limbs.push(hand(wr, [0.05 * e, -1, 0.05]))
    // Legs.
    const hip = [e * 0.36, 1.86, 0.05], kn = [e * 0.37, 0.98, 0.1], an = [e * 0.39, 0.16, 0.02]
    limbs.push(limb(hip, kn, 0.08, 0.1), E([kn[0], kn[1] + 0.02, kn[2] + 0.07], [0.07, 0.08, 0.04]))
    limbs.push(limb(kn, an, 0.065, 0.085), C([kn[0] + e * 0.08, kn[1] - 0.05, kn[2] - 0.03], [an[0] + e * 0.07, an[1] + 0.05, an[2]], 0.025))
    limbs.push(foot([e * 0.4, 0, -0.05]))
  }
  const f = union(0.03, sk.f, ...neck, chest, ...lumbar, pelvis, ...limbs)
  return { f, darkField: sk.darkField, darkTris: 300, dark: () => false, lo: [-1.12, -0.03, -0.7], hi: [1.12, 5.4, 0.7], step: 0.016, tris: 3600 }
}

function sittingField() {
  // Slumped against the wall behind (-z): the skull lolls forward and to one side.
  const sk = skullAt([0.05, 3.42, 0.05], 1, 0.3, 0.35, 0.12)
  const neck = []
  for (let i = 0; i < 3; i++) neck.push(E([0.02, 2.95 - i * 0.12, -0.06 - i * 0.02], [0.08, 0.05, 0.08]))
  const chest = place(ribcage(0), [0, 2.75, 0], 0, 0.22, 0)
  const lumbar = []
  for (let i = 0; i < 4; i++) lumbar.push(E([0, 1.62 - i * 0.13, -0.3 + i * 0.03], [0.1, 0.06, 0.09]))
  const pelvis = pelvisAt([0, 1.1, -0.05])
  const limbs = []
  for (const e of [-1, 1]) {
    // Knees up, feet flat out front.
    const hip = [e * 0.36, 0.92, 0.0], kn = [e * 0.44, 1.35, 0.95], an = [e * 0.46, 0.16, 1.6]
    limbs.push(limb(hip, kn, 0.08, 0.1), limb(kn, an, 0.065, 0.085))
    limbs.push(foot([e * 0.47, 0, 1.55]))
    // Arms: upper arm hanging, forearm across the knee, hand dangling past it.
    const sh = [e * 0.68, 2.72, -0.08], el = [e * 0.78, 1.72, 0.05], wr = [e * 0.55, 1.5, 0.92]
    limbs.push(S(sh, 0.12), limb(sh, el, 0.065, 0.08))
    limbs.push(C(el, wr, 0.045, 0.04), C([el[0] + e * 0.04, el[1] - 0.02, el[2]], [wr[0] + e * 0.05, wr[1] - 0.02, wr[2]], 0.04))
    limbs.push(hand(wr, [-0.1 * e, -0.7, 0.7]))
  }
  const f = union(0.03, sk.f, ...neck, chest, ...lumbar, pelvis, ...limbs)
  return { f, darkField: sk.darkField, darkTris: 300, dark: () => false, lo: [-1.05, -0.03, -0.75], hi: [1.05, 4.0, 2.15], step: 0.016, tris: 3400 }
}

// ---------------------------------------------------------------------------------------------
// Surface nets

export function mesh(shape) {
  const { f, lo, hi, step } = shape
  const nx = Math.ceil((hi[0] - lo[0]) / step) + 1, ny = Math.ceil((hi[1] - lo[1]) / step) + 1, nz = Math.ceil((hi[2] - lo[2]) / step) + 1
  const V = new Float32Array(nx * ny * nz)
  const at = (i, j, k) => (k * ny + j) * nx + i
  for (let k = 0; k < nz; k++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const i0 = at(i, j, k)
    // Outside the box is outside the shape (closes anything cut by it).
    V[i0] = i === 0 || j === 0 || k === 0 || i === nx - 1 || j === ny - 1 || k === nz - 1 ? Math.max(step, f(lo[0] + i * step, lo[1] + j * step, lo[2] + k * step)) : f(lo[0] + i * step, lo[1] + j * step, lo[2] + k * step)
  }
  const vid = new Int32Array((nx - 1) * (ny - 1) * (nz - 1)).fill(-1)
  const cell = (i, j, k) => (k * (ny - 1) + j) * (nx - 1) + i
  const pos = []
  const corners = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]]
  const edges = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    const v = corners.map(([a, b, c]) => V[at(i + a, j + b, k + c)])
    let neg = 0
    for (const x of v) if (x < 0) neg++
    if (neg === 0 || neg === 8) continue
    let sx = 0, sy = 0, sz = 0, n = 0
    for (const [a, b] of edges) {
      if (v[a] < 0 === v[b] < 0) continue
      const t = v[a] / (v[a] - v[b])
      sx += corners[a][0] + (corners[b][0] - corners[a][0]) * t
      sy += corners[a][1] + (corners[b][1] - corners[a][1]) * t
      sz += corners[a][2] + (corners[b][2] - corners[a][2]) * t
      n++
    }
    vid[cell(i, j, k)] = pos.length / 3
    pos.push(lo[0] + (i + sx / n) * step, lo[1] + (j + sy / n) * step, lo[2] + (k + sz / n) * step)
  }
  const idx = []
  const quad = (a, b, c, d, flip) => {
    if (a < 0 || b < 0 || c < 0 || d < 0) return
    if (flip) idx.push(a, c, b, a, d, c)
    else idx.push(a, b, c, a, c, d)
  }
  // (From the box's own first corner, so a shape it cuts is closed on that side too.)
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    const inside = V[at(i, j, k)] < 0
    if (j && k && inside !== V[at(i + 1, j, k)] < 0) quad(vid[cell(i, j - 1, k - 1)], vid[cell(i, j, k - 1)], vid[cell(i, j, k)], vid[cell(i, j - 1, k)], !inside)
    if (i && k && inside !== V[at(i, j + 1, k)] < 0) quad(vid[cell(i - 1, j, k - 1)], vid[cell(i - 1, j, k)], vid[cell(i, j, k)], vid[cell(i, j, k - 1)], !inside)
    if (i && j && inside !== V[at(i, j, k + 1)] < 0) quad(vid[cell(i - 1, j - 1, k)], vid[cell(i, j - 1, k)], vid[cell(i, j, k)], vid[cell(i - 1, j, k)], !inside)
  }
  return { pos, idx }
}

export const grad = (f, x, y, z, h = 0.003) => {
  const gx = f(x + h, y, z) - f(x - h, y, z), gy = f(x, y + h, z) - f(x, y - h, z), gz = f(x, y, z + h) - f(x, y, z - h)
  const l = len3(gx, gy, gz) || 1
  return [gx / l, gy / l, gz / l]
}

export const r4 = (x) => Math.round(x * 1e4) / 1e4

// A field's surface as triangles facing out (along the field's gradient), simplified to about
// `tris` triangles: positions, and indices.
export function surface(f, shape, tris) {
  const extent = Math.max(...shape.hi.map((x, k) => x - shape.lo[k]))
  const raw = mesh({ ...shape, f })
  // (Its triangles already face out, all of them. Turning each by the field's slope at its middle, as
  // this once did, turned some over in the creases between curls and feathers: holes, in Roblox.)
  const target = Math.min(raw.idx.length, tris * 3)
  const [simple] = MeshoptSimplifier.simplify(new Uint32Array(raw.idx), new Float32Array(raw.pos), 3, target, (shape.err ?? 0.02 * extent) / extent, [])
  return { pos: raw.pos, idx: Array.from(simple), before: raw.idx.length / 3 }
}

function build(name, shape) {
  const t0 = Date.now()
  const main = surface(shape.f, shape, shape.tris)
  // Split into the bone and its dark insides, by each triangle's middle (or the dark insides are a
  // field of their own, darkField).
  const subs = { bone: { from: main, f: shape.f, list: [] }, dark: { from: main, f: shape.f, list: [] } }
  for (let i = 0; i < main.idx.length; i += 3) {
    const tri = [main.idx[i], main.idx[i + 1], main.idx[i + 2]]
    const m = [0, 1, 2].map((k) => (main.pos[tri[0] * 3 + k] + main.pos[tri[1] * 3 + k] + main.pos[tri[2] * 3 + k]) / 3)
    subs[shape.dark(...m) ? 'dark' : 'bone'].list.push(...tri)
  }
  if (shape.darkField) {
    const d = surface(shape.darkField, shape, shape.darkTris ?? 200)
    subs.dark = { from: d, f: shape.darkField, list: d.idx }
  }
  const out = {}
  let lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
  for (const [key, { from, f, list }] of Object.entries(subs)) {
    if (!list.length) continue
    const remap = new Map()
    const pos = [], nrm = [], idx = []
    for (const v of list) {
      let id = remap.get(v)
      if (id === undefined) {
        id = pos.length / 3
        remap.set(v, id)
        const p = from.pos.slice(v * 3, v * 3 + 3)
        pos.push(...p.map(r4))
        nrm.push(...grad(f, ...p).map((x) => Math.round(x * 1000) / 1000))
        for (let k = 0; k < 3; k++) {
          lo[k] = Math.min(lo[k], p[k])
          hi[k] = Math.max(hi[k], p[k])
        }
      }
      idx.push(id)
    }
    out[key] = { pos, nrm, idx }
  }
  const size = hi.map((x, k) => r4(x - lo[k]))
  const centre = hi.map((x, k) => r4((x + lo[k]) / 2))
  console.log(`${name}: ${main.before} -> ${(out.bone?.idx.length ?? 0) / 3} triangles + ${(out.dark?.idx.length ?? 0) / 3} dark, size ${size.join(' x ')} (${Date.now() - t0} ms)`)
  return { name, size, centre, subs: out }
}

// ---------------------------------------------------------------------------------------------

const BANK_W = 4, BANK_H = 2, BANK_DEEP = 0.34
const BANK_N_W = 1.2, BANK_N_H = 2.2

const MODELS = {
  skull: () => skullField(),
  femur: () => femurField(),
  bankA: () => bankField(BANK_W, BANK_H, BANK_DEEP, 21),
  bankB: () => bankField(BANK_W, BANK_H, BANK_DEEP, 77),
  // A narrow cut, for a column of bones (the sewer's ossuary gate's jambs).
  bankN: () => bankField(BANK_N_W, BANK_N_H, BANK_DEEP, 5),
  standing: () => standingField(),
  sitting: () => sittingField(),
}

// (Shared with the other sculpted models, tools/models/props/avatar.mjs.)
export { build, MeshoptSimplifier }

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await MeshoptSimplifier.ready
  // ONLY=skull,femur remakes just those, keeping the others as they were.
  const only = process.env.ONLY?.split(',')
  const file = join(HERE, 'bones.json')
  const old = only && existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
  const models = Object.entries(MODELS).map(([name, make]) => (only && !only.includes(name) && old.find((m) => m.name === name)) || build(name, make()))
  writeFileSync(join(HERE, 'bones.json'), JSON.stringify(models))
  const v = (a) => `{ x = ${a[0]}, y = ${a[1]}, z = ${a[2]} }`
  const lua = `-- GENERATED by tools/models/props/bones.mjs. Don't edit by hand.
-- The Catacombs' bone meshes (Catalog model "bones:<name>"): each one's box in studs as it was
-- modelled (size) and where the box's middle sits from the model's origin (centre). A piece drawing
-- one scales it from these (shared/Catacombs bone pieces, client/BoneMeshes).
local BoneShapes = {}

BoneShapes.SHAPES = {
${models.map((m) => `\t${m.name} = { size = ${v(m.size)}, centre = ${v(m.centre)} },`).join('\n')}
}

-- The bank slab's own size before it's stretched to a bank (studs across, up, and out of the wall).
BoneShapes.BANK = { w = ${BANK_W}, h = ${BANK_H}, deep = ${BANK_DEEP} }
-- The narrow cut (bankN), for a column of bones.
BoneShapes.NARROW = { w = ${BANK_N_W}, h = ${BANK_N_H}, deep = ${BANK_DEEP} }

return BoneShapes
`
  writeFileSync(join(ROOT, 'src/shared/BoneShapes.luau'), lua)
}
