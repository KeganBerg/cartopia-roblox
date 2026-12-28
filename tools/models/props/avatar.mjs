// Models the townspeople's bodies, hair and clothes as real 3D meshes (Kegan, 2026-12-26: "different
// styles of characters, blocky and more humanoid"): the human style's shaped body (head, chest,
// hips, tapered arms and legs, hands, shoes), haircuts for both styles' heads (short, long, curly,
// ponytail, braids, bun, spiky, buzz), and what goes over the clothes (short sleeves, a hood, an
// open jacket, a skirt, a beanie, a cap). Each is a signed distance field turned into triangles as
// tools/models/props/bones.mjs does (surface nets, meshoptimizer).
//
//   node tools/models/props/avatar.mjs          (ONLY=hChest,bHairLong remakes just those)
//
// Writes tools/models/props/avatar.json (build.mjs adds each as a model "avatar:<name>", uploaded
// with the other meshes) and src/shared/AvatarShapes.luau (each piece's box: size, and where its
// middle sits from the joint it hangs on), which client/TownLife places the pieces by.
//
// Everything is drawn in the figure's own units (client/TownLife: a blocky avatar is 0.69 tall),
// with each piece's joint at the origin and the figure facing +z, then written out in studs.

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { E, S, C, union, cut, place, chain, smax, roundBox, build, MeshoptSimplifier } from './bones.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../..')
export const K = 5.3 / 0.69 // studs per figure unit

const inter = (k, ...fs) => (x, y, z) => fs.slice(1).reduce((d, f) => smax(d, f(x, y, z), k), fs[0](x, y, z))
const both = (k, f) => union(k, f, (x, y, z) => f(-x, y, z)) // a shape and its mirror image across x
const grow = (f, t) => (x, y, z) => f(x, y, z) - t
const above = (y0, slope = 0) => (x, y, z) => (y0 + slope * z - y) / Math.hypot(1, slope) // keeps y > y0 + slope*z
const below = (y0) => (x, y, z) => y - y0
const RB = (c, h, r) => (x, y, z) => roundBox(x - c[0], y - c[1], z - c[2], h, r)

// ── The human body (joints: head = the neck's top; chest, hips = the hips' middle; arms = the
// shoulder; thigh = the hip joint; shin = the knee; shoe = the ankle). ─────────────────────────────

const HEAD_C = [0, 0.066, 0.004]
const skull = union(0.02, E([0, 0.074, -0.004], [0.056, 0.058, 0.062]), E([0, 0.036, 0.012], [0.04, 0.036, 0.044]))
function headField() {
  const nose = E([0, 0.052, 0.0535], [0.0085, 0.011, 0.0085])
  const ears = both(0, E([0.056, 0.06, -0.004], [0.008, 0.016, 0.011]))
  const neck = C([0, -0.02, -0.006], [0, 0.03, -0.004], 0.026, 0.025)
  return union(0.012, skull, neck, nose, ears)
}

// The trunk above the belt: ribcage, shoulders, a waist narrower than both.
// Its shoulders reach out over the arms' joints (reach), so a sleeve runs on from them.
function chestField(woman, reach = 0.09) {
  const w = woman ? 0.92 : 1
  const ribs = E([0, 0.172, 0.002], [0.078 * w, 0.072, 0.05])
  const waist = E([0, 0.105, 0], [(woman ? 0.055 : 0.064), 0.05, 0.042])
  const belly = E([0, 0.075, 0], [(woman ? 0.064 : 0.067), 0.03, 0.045])
  const shoulders = both(0.02, union(0.02, E([0.055 * w, 0.218, -0.002], [0.036, 0.027, 0.037]), C([0.05, 0.2235, -0.001], [reach, 0.2125, 0], 0.0255, 0.0245)))
  const traps = C([-0.04, 0.24, -0.004], [0.04, 0.24, -0.004], 0.016, 0.016)
  const parts = [ribs, waist, belly, shoulders, traps]
  if (woman) parts.push(both(0.01, E([0.03, 0.182, 0.036], [0.03, 0.03, 0.022])))
  return union(0.025, ...parts)
}
// The hips: trousers' seat, with a ball round each leg joint that the thigh's own ball turns in.
function hipsField(woman) {
  const w = woman ? 1.08 : 1
  return union(0.02, E([0, 0.05, 0], [0.069 * w, 0.04, 0.0455]), E([0, 0.014, -0.004], [0.05, 0.036, 0.038]), both(0, S([0.038, 0, 0], 0.0412)))
}
// One arm, shoulder to wrist: the shoulder slopes into the chest's instead of standing up from it.
const arm = () => inter(0.002, union(0.012, S([0, -0.013, 0], 0.0255), C([0, -0.02, 0], [0, -0.1, 0], 0.0245, 0.0212), C([0, -0.1, 0], [0, -0.187, 0.002], 0.0212, 0.0178)), above(-0.19))
// The same arm in two pieces, for one that bends: they meet in a ball at the elbow, ELBOW under the
// shoulder (client/TownLife's), so there's no gap on the outside of the bend. Both keep the
// shoulder as their joint: straight, they lie exactly where the whole arm does.
export const ELBOW = 0.1
const upperArm = () => union(0.012, S([0, -0.013, 0], 0.0255), C([0, -0.02, 0], [0, -ELBOW, 0], 0.0245, 0.0212))
const forearm = () => inter(0.002, C([0, -ELBOW, 0], [0, -0.187, 0.002], 0.0212, 0.0178), above(-0.19))
function handField() {
  // A mitten hand: palm and fingers slightly curled, a thumb forward.
  const palm = E([0, -0.207, 0.002], [0.0175, 0.0175, 0.0142])
  const fingers = union(0.006, ...[-1, 0, 1].map((i) => C([i * 0.008, -0.215, 0.002], [i * 0.008, -0.238, 0.008], 0.0085, 0.0075)))
  const thumb = C([0.012, -0.197, 0.008], [0.016, -0.216, 0.018], 0.0075, 0.0065)
  return union(0.008, palm, fingers, thumb, C([0, -0.186, 0.002], [0, -0.196, 0.001], 0.0125, 0.0145))
}
export const THIGH_H = 0.15, SHIN_H = 0.135, ANKLE = 0.034
// The thigh ends in a clean hem at the knee (shorts stop there) and the shin starts inside it.
const thigh = () => inter(0.003, C([0, 0, 0], [0, -THIGH_H, 0], 0.0405, 0.0305), above(-THIGH_H - 0.012))
const shin = () => union(0.012, C([0, 0, 0], [0, -SHIN_H, 0], 0.027, 0.0215), E([0, -0.045, -0.006], [0.0265, 0.036, 0.0265]))
// A sneaker: a low rounded toe rising to a flat-topped ankle, on a rubber sole with a crisp edge.
const shoeUpper = union(0.022, E([0, -0.02, 0.034], [0.0255, 0.0185, 0.034]), C([0, 0.02, -0.003], [0, -0.022, -0.004], 0.0245, 0.0265))
const shoeField = () => inter(0.003, shoeUpper, below(0.013), above(-0.03))
function soleField() {
  const slab = (x, y, z) => {
    const t = Math.min(1, Math.max(0, (z + 0.005) / 0.041))
    const out = Math.hypot(x, z + 0.005 - 0.041 * t) - (0.0318 + 0.0012 * t)
    return smax(out, Math.abs(y + 0.0285) - 0.0058, 0.002)
  }
  return slab
}

// ── Clothes ──────────────────────────────────────────────────────────────────────────────────────
const sleeveShort = () => inter(0.004, union(0.012, S([0, -0.0135, 0], 0.0275), C([0, -0.02, 0], [0, -0.08, 0], 0.0272, 0.0285)), above(-0.062))
// Solid (the chest fills it), with the front cut open in a V down to the top underneath, a lapel
// each side, a collar standing round the neck and a hem band.
function jacketField(woman) {
  const chest = chestField(woman, 0.086)
  const body = inter(0.004, grow(chest, 0.0095), above(0.056), below(0.262))
  const half = (y) => 0.016 + Math.max(0, y - 0.12) * 0.2
  const opening = (x, y, z) => Math.max(Math.abs(x) - half(y), 0.01 - z)
  const lapels = both(0, inter(0.003, grow(chest, 0.0145), (x, y, z) => Math.abs(x - half(y) - 0.011) - 0.011 * Math.min(1, Math.max(0, (y - 0.13) / 0.05)), above(0.135), below(0.245), (x, y, z) => 0.005 - z))
  const hem = inter(0.003, grow(chest, 0.013), above(0.056), below(0.074))
  const collar = (x, y, z) => smax(Math.hypot(Math.hypot(x, z + 0.006) - 0.033, (y - 0.25) * 0.6) - 0.007, z - 0.018, 0.004)
  return union(0.003, cut(0.003, union(0.002, body, hem), opening), lapels, collar)
}
const stripesField = (woman) => inter(0.001, grow(chestField(woman), 0.0046), (x, y, z) => Math.min(Math.abs(y - 0.12) - 0.011, Math.abs(y - 0.168) - 0.011))
// A polo's collar: two points folded down at the throat.
const collarField = () => {
  const shell = grow(chestField(false), 0.006)
  const points = both(0, inter(0.0015, shell, (x, y, z) => (0.216 + (x > 0.017 ? (x - 0.017) * 2.2 : (0.017 - x) * 1.7) - y) * 0.45, below(0.252), (x, y, z) => 0.0025 - x, (x, y, z) => 0.004 - z))
  const band = (x, y, z) => smax(Math.hypot(Math.hypot(x, z + 0.004) - 0.03, (y - 0.253) * 0.6) - 0.0055, z - 0.024, 0.003)
  return union(0.003, points, band)
}

// ── The human face: eyes, brows and mouth raised a hair off the skull, so they follow its curve. ──
const onFace = (t, f2) => inter(0.0004, grow(union(0.012, skull, E([0, 0.052, 0.0535], [0.0085, 0.011, 0.0085])), t), (x, y, z) => f2(x, y), (x, y, z) => 0.012 - z)
const oval = (cx, cy, rx, ry) => (x, y) => (Math.hypot((x - cx) / rx, (y - cy) / ry) - 1) * Math.min(rx, ry)
const stroke = (pts, w) => (x, y) => Math.min(...pts.slice(1).map((p, i) => { const q = pts[i], dx = p[0] - q[0], dy = p[1] - q[1]; const t = Math.min(1, Math.max(0, ((x - q[0]) * dx + (y - q[1]) * dy) / (dx * dx + dy * dy))); return Math.hypot(x - q[0] - dx * t, y - q[1] - dy * t) - w }))
const pair = (f) => (x, y) => Math.min(f(x, y), f(-x, y))
const arc = (w, y, d, tilt = 0) => Array.from({ length: 9 }, (_, i) => { const u = i / 4 - 1; return [u * w, y - d * (1 - u * u) + tilt * u] })
const EYE_X = 0.0215, EYE_Y = 0.071
const eyesField = () => onFace(0.0012, pair(oval(EYE_X, EYE_Y, 0.0098, 0.0072)))
const pupils = pair(oval(EYE_X - 0.0004, EYE_Y, 0.0048, 0.0064))
const lashes = pair(stroke([[EYE_X - 0.0098, EYE_Y + 0.001], [EYE_X - 0.004, EYE_Y + 0.0072], [EYE_X + 0.004, EYE_Y + 0.0074], [EYE_X + 0.011, EYE_Y + 0.0018]], 0.0013))
const brows = (lift, slope) => pair(stroke([[EYE_X - 0.0095, EYE_Y + 0.0145 + lift - slope], [EYE_X + 0.002, EYE_Y + 0.0175 + lift], [EYE_X + 0.012, EYE_Y + 0.0135 + lift + slope]], 0.0019))
const faceField = (mouth, lift = 0, slope = 0) => onFace(0.0024, (x, y) => Math.min(pupils(x, y), lashes(x, y), brows(lift, slope)(x, y), mouth(x, y)))
const MOUTHS = {
  Smile: [stroke(arc(0.0145, 0.0325, 0.0055), 0.0015), 0, 0],
  Calm: [stroke(arc(0.0115, 0.031, 0.002), 0.0015), 0, 0.0005],
  Smirk: [stroke(arc(0.0125, 0.031, 0.0035, 0.0025), 0.0015), 0.001, -0.001],
  Happy: [stroke(arc(0.0185, 0.035, 0.0095), 0.0018), 0.002, 0],
}

function hoodField() {
  // A hood lying down behind the neck, open towards the front.
  const ring = (x, y, z) => { const r = Math.hypot(x / 1.15, z + 0.012); return Math.hypot(r - 0.036, (y - 0.247) * 0.9) - 0.013 }
  const bag = E([0, 0.225, -0.052], [0.045, 0.034, 0.02])
  return cut(0.005, union(0.012, ring, bag), (x, y, z) => 0.03 - z)
}
const pocketField = () => { const slab = RB([0, 0.098, 0.05], [0.046, 0.024, 0.004], 0.004); return cut(0.004, slab, both(0, (x, y, z) => { const c = Math.cos(0.9), s = Math.sin(0.9); return -(c * (x - 0.05) + s * (y - 0.112)) })) }
function skirtField() {
  // A flared skirt from the waist to the knee, with soft folds deepening to the hem.
  const wall = (x, y, z) => {
    const t = Math.min(1, Math.max(0, (0.085 - y) / 0.215))
    const a = Math.atan2(z, x)
    const r = Math.hypot(x, z * 1.3)
    return (r - (0.066 + 0.018 * Math.min(1, t * 4) + 0.022 * t + 0.0045 * t * t * Math.sin(a * 9))) * 0.75
  }
  return inter(0.004, wall, above(-0.13), below(0.088))
}

// ── The same clothes cut for the blocky avatar (chest 0.2 x 0.13, from the belt at 0.072 to 0.28) ──
const bChest = (g) => RB([0, 0.176, 0], [0.1 + g, 0.104 + g * 0.6, 0.065 + g], 0.006 + g)
function bJacketField() {
  const half = (y) => 0.026 + Math.max(0, y - 0.13) * 0.18
  const body = cut(0.003, bChest(0.007), (x, y, z) => Math.max(Math.abs(x) - half(y), 0.02 - z))
  const lapels = both(0, inter(0.003, bChest(0.013), (x, y, z) => Math.abs(x - half(y) - 0.015) - 0.015 * Math.min(1, Math.max(0, (y - 0.14) / 0.05)), above(0.145), (x, y, z) => 0.04 - z))
  const collar = inter(0.003, RB([0, 0.282, -0.002], [0.068, 0.014, 0.066], 0.008), (x, y, z) => z - 0.03)
  return union(0.002, body, lapels, collar)
}
const bHoodField = () => cut(0.006, union(0.012, RB([0, 0.27, -0.062], [0.07, 0.036, 0.026], 0.02), both(0, C([0.074, 0.279, -0.056], [0.074, 0.279, 0.03], 0.013, 0.011))), RB([0, 0.305, -0.058], [0.046, 0.02, 0.012], 0.008))
const bPocketField = () => inter(0.003, RB([0, 0.112, 0.066], [0.062, 0.03, 0.005], 0.004), (x, y, z) => (Math.abs(x) - 0.062 + Math.max(0, y - 0.115) * 0.9) * 0.75)
function bSkirtField() {
  const wall = (x, y, z) => {
    const t = Math.min(1, Math.max(0, (0.08 - y) / 0.175))
    const a = Math.atan2(z / 0.07, x / 0.105)
    const g = 0.004 + 0.026 * t + 0.004 * t * Math.sin(a * 10)
    return roundBox(x, 0, z, [0.1 + g, 1, 0.065 + g], 0.008 + 0.012 * t) * 0.85 // (square at the waist, over the top's corners)
  }
  return inter(0.004, wall, above(-0.095), below(0.08))
}

// A skirt on someone sitting: one piece of cloth over both thighs, from the seat out over the knees,
// its hem hanging a little way down the shins with a few soft folds. In the sitting body's own
// directions (hips' middle, y up, z forward); w and h its half width and height over the hip
// joints, knee how far out the knees reach, hang how far under the joints the hem is, back how far
// behind them the seat goes (the blocky hips are square, and would show behind it).
function lapField(w, h, knee, hang, r, back) {
  const over = (x, y, z) => {
    const t = Math.min(1, Math.max(0, z / knee))
    const wide = w + 0.007 * t * t
    const top = h - 0.004 * t * t + 0.0022 * t * Math.cos((x / w) * 9)
    return roundBox(x, y - (top - h * 0.96) / 2, z - (knee - back) / 2, [wide, (top + h * 0.96) / 2, (knee + back) / 2], r) * 0.85
  }
  const drape = (x, y, z) => {
    const u = Math.min(1, Math.max(0, -y / hang))
    const g = 0.005 * u + 0.0022 * u * Math.cos((x / w) * 9)
    return roundBox(x, y - (h - hang) / 2, z - knee + 0.03, [w + 0.007 + g, (h + hang) / 2 - 0.004, 0.03 + g], r) * 0.85
  }
  return union(0.006, over, drape)
}

// ── Hair and hats ───────────────────────────────────────────────────────────────────────────────
// Each haircut is made for one of two heads: the human one (HUMAN) and the blocky avatar's
// rounded one (BLOCKY, 0.155 across, its middle at the head joint).
const HUMAN = {
  // hair as a shell this thick round the skull; the hairline: above a plane rising to the brow.
  c: [0, 0.07, -0.002], rx: 0.06, ry: 0.062, rz: 0.066, brow: 0.092, nape: 0.02, front: 0.06, side: 0.058, top: 0.133,
  skull: grow(skull, 0.002),
}
const BLOCKY = {
  c: [0, 0.0, 0], rx: 0.08, ry: 0.082, rz: 0.08, brow: 0.034, nape: -0.05, front: 0.078, side: 0.078, top: 0.079,
  skull: (x, y, z) => { // (Roblox's classic head: a cylinder with rounded top and bottom edges)
    const r = Math.hypot(x, z) - 0.0775 + 0.022, h = Math.abs(y) - 0.075 + 0.022
    return Math.min(Math.max(r, h), 0) + Math.hypot(Math.max(r, 0), Math.max(h, 0)) - 0.022
  },
}
// The hair region: over the skull, above a hairline that runs from the brow (front) down behind the
// ears to the nape.
function region(H, drop = 0) {
  return (x, y, z) => {
    const t = Math.min(1, Math.max(0, (H.front * 0.55 - z) / (H.front * 0.9)))
    const line = H.brow + (H.nape - drop - H.brow) * t * t * (3 - 2 * t)
    return (line - y) * 0.75
  }
}
const cap = (H, thick, drop = 0) => inter(0.006, grow(H.skull, thick), region(H, drop))
const lerp = (a, b, t) => a + (b - a) * t
// The point on the head `a` round from the front and `e` up from level, `out` off the skin.
function onHead(H, a, e, out = 0) {
  const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)]
  let t = 0.02
  for (let i = 0; i < 40; i++) t += (out - H.skull(H.c[0] + d[0] * t, H.c[1] + d[1] * t, H.c[2] + d[2] * t)) * 0.8
  return H.c.map((c, i) => c + d[i] * t)
}
// A lock lying on the head from one [round, up] to another, thick at the root, thin at the tip.
function lock(H, [a0, e0], [a1, e1], r = 0.012, tip = 0.005, out = 0.006) {
  const pts = [], rs = []
  for (let i = 0; i <= 4; i++) {
    const t = i / 4
    pts.push(onHead(H, lerp(a0, a1, t * t * (3 - 2 * t) * 0.6 + t * 0.4), lerp(e0, e1, t), out + 0.004 * Math.sin(t * Math.PI)))
    rs.push(lerp(r, tip, t ** 1.6))
  }
  return chain(0.004, pts, rs)
}
// A fringe swept across the brow from a parting on one side.
const fringe = (H, side = 1) => union(0.004, ...[0, 1, 2, 3, 4].map((i) => lock(H, [side * lerp(0.75, 0.2, i / 4), 1.05], [side * lerp(0.95, -1.05, i / 4), 0.36 - 0.05 * Math.sin((i / 4) * Math.PI)], 0.0145, 0.006)))
// Locks from the crown down the sides and back.
const locks = (H, low = -0.3, n = 10) => union(0.004, ...Array.from({ length: n }, (_, i) => {
  const a = lerp(1.15, 2 * Math.PI - 1.15, i / (n - 1)), back = Math.max(0, -Math.cos(a))
  return lock(H, [a, 1.25], [a + 0.18 * Math.sin(i * 2.4), lerp(0.1, low, back)], 0.0135, 0.006, 0.004)
}))
// Two braids from behind the ears, over the shoulders and down the front of the chest (they lie on it:
// straight down they'd go into the shoulders and their tips come out through the top). The blocky
// avatar's hang from its chest, not its head: its head is as wide as it is deep, so it turns inside
// them, where braids turning with it cut into the shirt on one side.
function braids(H) {
  const way = H === HUMAN
    ? [[0.056, 0.072, -0.012], [0.058, 0.03, 0.004], [0.054, -0.012, 0.036], [0.05, -0.05, 0.062], [0.046, -0.1, 0.071]]
    : [[0.079, 0.016, -0.01], [0.086, -0.026, 0.02], [0.079, -0.055, 0.06], [0.069, -0.08, 0.083], [0.063, -0.16, 0.0835]]
  // (Beads evenly along its length, or a long stretch would come apart into a string of balls.)
  const legs = way.slice(1).map((q, i) => Math.hypot(...q.map((v, j) => v - way[i][j])))
  const long = legs.reduce((x, y) => x + y)
  const n = Math.round(long / 0.0175)
  const at = (u) => {
    let left = u * long, k = 0
    while (k < legs.length - 1 && left > legs[k]) left -= legs[k++]
    return way[k].map((v, j) => lerp(v, way[k + 1][j], left / legs[k]))
  }
  const braid = (e) => union(0.003, ...Array.from({ length: n + 1 }, (_, i) => {
    const u = i / n, p = at(u)
    return E([e * p[0], p[1], p[2]], [0.0155 - u * 0.0045, 0.0135, 0.0155 - u * 0.0045])
  }))
  return union(0, braid(-1), braid(1))
}
function hair(kind, H) {
  const t = H === HUMAN ? 0.009 : 0.011
  const back = H.c[2] - H.rz
  switch (kind) {
    case 'Short':
      return union(0.005, cap(H, t), locks(H), fringe(H))
    case 'Long': {
      const y0 = H === HUMAN ? -0.055 : -0.15
      const curtain = both(0.01, chain(0.02, [[H.side * 0.92, H.brow + 0.01, H.c[2] - 0.01], [H.side * 1.05, lerp(H.brow, y0, 0.5), H.c[2] - 0.02], [H.side * 0.95, y0, H.c[2] - 0.022]], [0.016, 0.018, 0.013]))
      // (Seven locks down the back, close to the neck and each its own, so it isn't one slab.)
      const fall = union(0.005, ...[-3, -2, -1, 0, 1, 2, 3].map((i) => { const u = i / 3, z = back + 0.012 + 0.016 * u * u; return chain(0.012, [[u * H.side * 0.72, H.brow + 0.012, z], [u * H.side * 0.86, lerp(H.brow, y0, 0.55), z - 0.008 + (i % 2) * 0.003], [u * H.side * 0.74, y0 - 0.012 + Math.abs(i % 2) * 0.012, z + 0.004]], [0.017, 0.0195, 0.011]) }))
      return union(0.007, cap(H, t), curtain, fall, fringe(H, -1))
    }
    case 'Curly': {
      let seed = 7
      const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
      const blobs = []
      for (let i = 0; i < 46; i++) {
        const a = i * 2.39996, u = 1 - (i / 46) * 1.35
        const s = Math.sqrt(Math.max(0, 1 - u * u))
        const R = 1.12 + rnd() * 0.08
        const p = [H.c[0] + Math.cos(a) * s * H.rx * R, H.c[1] + (H === HUMAN ? 0.012 : 0.01) + u * H.ry * R, H.c[2] - 0.006 + Math.sin(a) * s * H.rz * R]
        if (p[2] > H.front * 0.5 && p[1] < H.brow + 0.022) continue
        blobs.push(S(p, 0.02 + rnd() * 0.008))
      }
      return union(0.006, cap(H, t), ...blobs)
    }
    case 'Pony': {
      const tail = chain(0.012, [[0, H.top - 0.02, back + 0.01], [0, H.top - 0.01, back - 0.03], [0, H.brow - 0.01, back - 0.05], [0, H.nape - 0.03, back - 0.035]], [0.016, 0.022, 0.022, 0.008])
      const band = E([0, H.top - 0.012, back - 0.008], [0.013, 0.013, 0.013])
      return union(0.008, cap(H, t), fringe(H), tail, band)
    }
    case 'Braids': {
      // (The blocky avatar's braids are a piece of their own, bBraids: see braids.)
      const parting = (x, y, z) => Math.max(Math.abs(x) - 0.003, H.top + t - 0.005 - y)
      const crown = cut(0.004, cap(H, t), parting)
      return H === HUMAN ? union(0.004, crown, braids(H)) : crown
    }
    case 'Bun':
      return union(0.006, cap(H, t), fringe(H), S([0, H.top + 0.02, H.c[2] - H.rz * 0.45], 0.03), (x, y, z) => Math.hypot(Math.hypot(x, z - (H.c[2] - H.rz * 0.45)) - 0.02, y - H.top - 0.002) - 0.007)
    case 'Spiky': {
      const spikes = []
      for (const [a, u, l] of [[0, 0.2, 0.055], [0.5, 0.45, 0.06], [-0.5, 0.45, 0.06], [1.2, 0.7, 0.055], [-1.2, 0.7, 0.055], [2.2, 0.75, 0.05], [-2.2, 0.75, 0.05], [3.14, 0.6, 0.055], [0, 0.75, 0.05]]) {
        const s = Math.sin(u * 1.4)
        const p = [H.c[0] + Math.sin(a) * s * H.rx * 0.9, H.top - 0.02 + (1 - s) * 0.02, H.c[2] + Math.cos(a) * s * H.rz * 0.9]
        spikes.push(C(p, [p[0] + Math.sin(a) * s * l * 0.9, p[1] + l * (1 - s * 0.4), p[2] + Math.cos(a) * s * l * 0.7 - 0.006], 0.021, 0.003))
      }
      return union(0.01, cap(H, t), ...spikes)
    }
    case 'Buzz':
      return cap(H, 0.0045)
  }
}
const higher = (f, up) => (x, y, z) => f(x, y - up, z)
const beanie = (H) => {
  // A knit beanie pulled down to the brow: a tall soft ribbed crown, a turned-up cuff, a pom.
  const up = H === HUMAN ? 0.026 : 0.02
  const rib = (x, z) => 0.0011 * Math.sin(Math.atan2(z - H.c[2], x) * 18)
  const shell = union(0.02, grow(H.skull, 0.011), higher(grow(H.skull, 0.006), up))
  const crown = inter(0.004, (x, y, z) => shell(x, y, z) + rib(x, z), above(H.brow + 0.006))
  const cuff = inter(0.005, (x, y, z) => shell(x, y, z) - 0.006 + rib(x, z), (x, y) => Math.abs(y - H.brow - 0.014) - 0.0135)
  return union(0.002, crown, cuff, S([0, H.top + up + 0.018, H.c[2]], 0.017))
}
const ballCap = (H) => {
  // A baseball cap: a round crown with its button, a curved peak out in front.
  const crown = inter(0.004, union(0.015, grow(H.skull, 0.0095), higher(grow(H.skull, 0.005), H === HUMAN ? 0.014 : 0.012)), above(H.brow + 0.004))
  const w = H.rx + 0.004
  const peak = inter(0.002, (x, y, z) => Math.abs(y - (H.brow + 0.009 - (x * x * 1.7 + Math.max(0, z - H.front) * 0.22))) * 0.85 - 0.0042, (x, y, z) => (Math.hypot(x / w, (z - H.front + 0.03) / 0.088) - 1) * w, (x, y, z) => H.front - 0.03 - z)
  return union(0.003, crown, peak, S([0, H.top + (H === HUMAN ? 0.019 : 0.017), H.c[2]], 0.007))
}

// ── Everything, with the box its field lives in (figure units) ────────────────────────────────
const H1 = { lo: [-0.13, -0.13, -0.17], hi: [0.13, 0.2, 0.13] }
const B1 = { lo: [-0.13, -0.2, -0.19], hi: [0.13, 0.15, 0.15] }
const PIECES = {
  hHead: { f: headField(), lo: [-0.075, -0.05, -0.075], hi: [0.075, 0.145, 0.085], step: 0.0028, tris: 800 },
  hChest: { f: chestField(false), lo: [-0.12, 0.03, -0.07], hi: [0.12, 0.27, 0.07], step: 0.0028, tris: 460, err: 0.001 },
  hChestF: { f: chestField(true), lo: [-0.12, 0.03, -0.07], hi: [0.12, 0.27, 0.08], step: 0.0028, tris: 500, err: 0.001 },
  hHips: { f: hipsField(false), lo: [-0.1, -0.04, -0.08], hi: [0.1, 0.11, 0.07], step: 0.0028, tris: 260, err: 0.0008 },
  hHipsF: { f: hipsField(true), lo: [-0.1, -0.04, -0.08], hi: [0.1, 0.11, 0.07], step: 0.0028, tris: 260, err: 0.0008 },
  hArm: { f: arm(), lo: [-0.045, -0.22, -0.045], hi: [0.045, 0.045, 0.045], step: 0.002, tris: 300, err: 0.0007 },
  hUpperArm: { f: upperArm(), lo: [-0.045, -0.14, -0.045], hi: [0.045, 0.045, 0.045], step: 0.002, tris: 190, err: 0.0007 },
  hForearm: { f: forearm(), lo: [-0.045, -0.22, -0.045], hi: [0.045, -0.06, 0.045], step: 0.002, tris: 170, err: 0.0007 },
  hHand: { f: handField(), lo: [-0.04, -0.26, -0.03], hi: [0.04, -0.16, 0.04], step: 0.0018, tris: 220 },
  hThigh: { f: thigh(), lo: [-0.06, -0.2, -0.06], hi: [0.06, 0.06, 0.06], step: 0.0024, tris: 260, err: 0.001 },
  hShin: { f: shin(), lo: [-0.045, -0.17, -0.05], hi: [0.045, 0.04, 0.045], step: 0.0025, tris: 170 },
  hShoe: { f: shoeField(), lo: [-0.045, -0.05, -0.05], hi: [0.045, 0.04, 0.08], step: 0.0018, tris: 320, err: 0.0008 },
  hSole: { f: soleField(), lo: [-0.045, -0.05, -0.05], hi: [0.045, 0.0, 0.08], step: 0.0014, tris: 160, err: 0.0006 },
  hSleeve: { f: sleeveShort(), lo: [-0.05, -0.08, -0.05], hi: [0.05, 0.05, 0.05], step: 0.0022, tris: 170 },
  hJacket: { f: jacketField(false), lo: [-0.13, 0.04, -0.08], hi: [0.13, 0.28, 0.08], step: 0.0026, tris: 800 },
  hJacketF: { f: jacketField(true), lo: [-0.13, 0.04, -0.08], hi: [0.13, 0.28, 0.09], step: 0.0026, tris: 800 },
  hHood: { f: hoodField(), lo: [-0.08, 0.17, -0.09], hi: [0.08, 0.28, 0.05], step: 0.0025, tris: 350 },
  hPocket: { f: pocketField(), lo: [-0.06, 0.06, 0.035], hi: [0.06, 0.13, 0.065], step: 0.0015, tris: 100 },
  hSkirt: { f: skirtField(), lo: [-0.13, -0.14, -0.1], hi: [0.13, 0.1, 0.1], step: 0.0028, tris: 500 },
}
const F1 = { lo: [-0.05, 0.005, 0.0], hi: [0.05, 0.11, 0.08], step: 0.0011, err: 0.0004 }
PIECES.hEyes = { f: eyesField(), ...F1, tris: 160 }
for (const [name, [mouth, lift, slope]] of Object.entries(MOUTHS)) PIECES[`hFace${name}`] = { f: faceField(mouth, lift, slope), ...F1, tris: 700 }
PIECES.hStripes = { f: stripesField(false), lo: [-0.12, 0.08, -0.08], hi: [0.12, 0.2, 0.08], step: 0.0022, tris: 480, err: 0.0006 }
PIECES.hStripesF = { f: stripesField(true), lo: [-0.12, 0.08, -0.08], hi: [0.12, 0.2, 0.09], step: 0.0022, tris: 480, err: 0.0006 }
PIECES.hCollar = { f: collarField(), lo: [-0.06, 0.2, -0.06], hi: [0.06, 0.28, 0.06], step: 0.0014, tris: 340, err: 0.0006 }
PIECES.bJacket = { f: bJacketField(), lo: [-0.13, 0.04, -0.1], hi: [0.13, 0.32, 0.1], step: 0.003, tris: 600 }
PIECES.bHood = { f: bHoodField(), lo: [-0.11, 0.21, -0.12], hi: [0.11, 0.33, 0.1], step: 0.0028, tris: 400 }
PIECES.bPocket = { f: bPocketField(), lo: [-0.08, 0.07, 0.05], hi: [0.08, 0.16, 0.08], step: 0.002, tris: 100 }
PIECES.hLap = { f: lapField(0.078, 0.0445, 0.184, 0.054, 0.034, 0.03), lo: [-0.12, -0.09, -0.06], hi: [0.12, 0.07, 0.22], step: 0.003, tris: 420, err: 0.0008 }
PIECES.bLap = { f: lapField(0.105, 0.0545, 0.17, 0.066, 0.014, 0.067), lo: [-0.14, -0.1, -0.09], hi: [0.14, 0.08, 0.21], step: 0.003, tris: 420, err: 0.0008 }
PIECES.bBraids = { f: braids(BLOCKY), ...B1, step: 0.0028, err: 0.003, tris: 700 }
PIECES.bSkirt = { f: bSkirtField(), lo: [-0.16, -0.12, -0.13], hi: [0.16, 0.1, 0.13], step: 0.0032, tris: 500 }
for (const kind of ['Short', 'Long', 'Curly', 'Pony', 'Braids', 'Bun', 'Spiky', 'Buzz']) {
  PIECES[`hHair${kind}`] = { f: hair(kind, HUMAN), ...H1, step: 0.0026, err: kind === 'Long' ? 0.0012 : 0.0018, tris: kind === 'Buzz' ? 300 : 1000 }
  PIECES[`bHair${kind}`] = { f: hair(kind, BLOCKY), ...B1, step: 0.0028, err: kind === 'Long' ? 0.0012 : 0.0018, tris: kind === 'Buzz' ? 300 : 1000 }
}
for (const [k, H, box] of [['h', HUMAN, H1], ['b', BLOCKY, B1]]) {
  PIECES[`${k}Beanie`] = { f: beanie(H), ...box, step: 0.0024, err: 0.0014, tris: 800 }
  PIECES[`${k}Cap`] = { f: ballCap(H), ...box, step: 0.0022, err: 0.0008, tris: 650 }
}

export function buildAll(only) {
  const file = join(HERE, 'avatar.json')
  const old = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
  return Object.entries(PIECES).map(([name, p]) => {
    const kept = only && !only.includes(name) && old.find((m) => m.name === name)
    if (kept) return kept
    // (To studs: positions and the box scaled up together.)
    const s = K
    const f = (x, y, z) => p.f(x / s, y / s, z / s) * s
    return build(name, { f, dark: () => false, lo: p.lo.map((v) => v * s), hi: p.hi.map((v) => v * s), step: p.step * s, tris: p.tris, err: (p.err ?? 0.0022) * s })
  })
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await MeshoptSimplifier.ready
  const models = buildAll(process.env.ONLY?.split(','))
  writeFileSync(join(HERE, 'avatar.json'), JSON.stringify(models))
  const v = (a) => `{ ${a.join(', ')} }`
  const lua = `--!strict
-- GENERATED by tools/models/props/avatar.mjs. Don't edit by hand.
-- The townspeople's meshes (Catalog models "avatar:<name>"): each one's box in studs for a figure
-- ${K.toFixed(3)} studs to the unit (size), and where the box's middle sits from the joint it hangs on
-- (centre), each { x, y, z }. h: the human style; b: haircuts and hats for the blocky avatar's head.
local AvatarShapes = {}

AvatarShapes.K = ${K}
-- The human style's leg lengths, hip to knee, knee to ankle, ankle to the ground (figure units).
AvatarShapes.THIGH = ${THIGH_H}
AvatarShapes.SHIN = ${SHIN_H}
AvatarShapes.ANKLE = ${ANKLE}

AvatarShapes.SHAPES = {
${models.map((m) => `\t${m.name} = { size = ${v(m.size)}, centre = ${v(m.centre)} },`).join('\n')}
} :: { [string]: { size: { number }, centre: { number } } }

return AvatarShapes
`
  writeFileSync(join(ROOT, 'src/shared/AvatarShapes.luau'), lua)
  // For tools/emulate/render.mjs, which draws them from build/meshes.json by the key "avatar:<name>".
  const mfile = join(ROOT, 'build/meshes.json')
  const meshes = existsSync(mfile) ? JSON.parse(readFileSync(mfile, 'utf8')) : {}
  for (const m of models) {
    const c = m.centre
    const pos = m.subs.bone.pos.map((x, i) => x - c[i % 3])
    meshes[`avatar:${m.name}`] = { pos, idx: m.subs.bone.idx, size: m.size, smooth: true }
  }
  writeFileSync(mfile, JSON.stringify(meshes))
}
