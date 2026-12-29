// rollcars-style patch (Roblox only, tools/interiors/apply.mjs): every car's cabin, furnished.
//
// The web draws a car's inside as a few blocks seen through tinted glass: two seats, a slab of a
// dash, a ring for a wheel. Close up in Roblox (driving your own car, the camera a few studs
// off) that read as an empty box, and the cabin floor was the body's own painted top, so a skin
// ran across it under the glass. This draws a proper inside into every car, whatever drew its
// body: carpet over the floor, door cards with armrests, handles and speakers, bucket seats with
// bolsters and headrests on posts, a dash with a gauge binnacle, vents and a centre stack, a
// steering wheel with spokes and a column, a console with a gear lever, handbrake and cup
// holders, and pedals in the footwell.
//
// It works from where each car's own drawing put its seats and wheel (seat() and steering(),
// which every car calls) and finds the cabin's floor, sides and dash by casting rays at the
// car's own paint and glass, so it fits the boxy everyday cars and the lofted exotics alike.
// Everything goes into the car's existing interior parts ('cabin', 'dash', 'display', 'chrome',
// 'black', 'tail') plus one new one, 'floor' (carpet), so a car gains one part, not dozens.
//
// It also measures where a driver sits (CABIN), so the game can seat the player's avatar in the
// driver's seat at a size that fits under the roof with its hands on the wheel.

import { BoxGeometry, BufferGeometry, CircleGeometry, ConeGeometry, CylinderGeometry, DoubleSide, Float32BufferAttribute, Mesh, MeshBasicMaterial, SphereGeometry, TorusGeometry } from 'three'
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js'
import { roundedBox } from './roundedBox'

type V3 = [number, number, number]
// The Kit, as far as this file needs it (CarModel's Kit: its parts and add()).
type Kit = {
  parts: Map<string, BufferGeometry[]>
  add(part: string, geo: BufferGeometry, p?: V3, r?: V3, s?: V3): void
}
// own: drawn by the car itself (an open car's bucket seats and wheel), so only measured here.
type SeatAt = { x: number; y: number; z: number; w: number; back: number; own?: boolean }
type WheelAt = { x: number; y: number; z: number; tilt?: number; rim?: number; own?: boolean }
type Marks = { seats: SeatAt[]; wheels: WheelAt[]; axles: { z: number; r: number }[]; cab?: Cabin; half?: number; front?: number }

// Where a driver sits in each car (model id), in the car's own units (the web's; Roblox's are 10
// to one): the seat's hip point, the steering wheel's middle and how far the rim reaches, where
// the pedals are, and the roof over the driver's head. The exporter writes it to the catalogue.
export type Cabin = {
  hip: V3 // the middle of the seat cushion's top, where the driver's hips go
  back: number // the seat back's lean (radians back from upright)
  wheel: V3 // the steering wheel's middle
  tilt: number // the wheel's tilt (radians, about x)
  rim: number // the wheel's radius
  pedals: V3 // the middle of the pedals' faces
  roof: number // how high the roof (or the top of the windshield, on open cars) is over the hips
}
export const CABIN: Record<string, Cabin> = {}
// Cars that draw their own driver (a helmeted pilot under a dome): no avatar is seated in them.
export const DRAWN_DRIVER = new Set(['sunskate', 'comet'])

const marks = new WeakMap<object, Marks>()
const marksOf = (k: object) => {
  let m = marks.get(k)
  if (!m) marks.set(k, (m = { seats: [], wheels: [], axles: [] }))
  return m
}

const rb = (w: number, h: number, d: number, r: number, seg = 1) =>
  roundedBox(w, h, d, seg, Math.max(0.0005, Math.min(r, w / 2 - 0.0005, h / 2 - 0.0005, d / 2 - 0.0005)))
const box = (w: number, h: number, d: number) => new BoxGeometry(w, h, d)
const cyl = (rt: number, rb2: number, h: number, seg = 10) => new CylinderGeometry(rt, rb2, h, seg)
const disc = (r: number, seg = 16) => new CircleGeometry(r, seg)

const WHEEL_R = 0.038
// The room over the seat an open car's driver is sized to.
const OPEN = 0.225
const BACK_RAKE = 0.18

// A bucket seat: a cushion with raised side bolsters and a stitched middle, a raked back with
// bolsters, a headrest on two posts, and the rails it slides on. (x, y, z): the floor under the
// middle of the seat; w its width; back the height of its back.
export function seat(k: Kit, x: number, y: number, z: number, w: number, back: number) {
  marksOf(k).seats.push({ x, y, z, w, back })
}

// For a car that draws its own seats and wheel (the open cars): where they are, so its cabin is
// finished round them and its driver seated. Seats as seat() takes them (y: the floor under the
// cushion, which is 0.045 under the hips); the wheel's middle, tilt and radius.
export function markCabin(k: Kit, seats: SeatAt[], wheel?: WheelAt) {
  const m = marksOf(k)
  for (const st of seats) m.seats.push({ ...st, own: true })
  if (wheel) m.wheels.push({ ...wheel, own: true })
}

// A car that draws its whole cockpit itself, steering wheel and all: only its driver's place.
export function markDriver(k: Kit, cab: Cabin) {
  marksOf(k).cab = cab
}

// A car with a body far narrower than its fenders (the old open ones): its half width at the
// cockpit, so nothing inside is laid out past its sides. Such a car has no room for a rear bench.
// front: where its cockpit ends under the dash, for one with no screen or wall there to find.
export function markBody(k: Kit, half: number, front?: number) {
  marksOf(k).half = half
  marksOf(k).front = front
}

// Where the car's wheels are (brakes() marks them): axles at z and -z, wheels of radius r.
export function markAxles(k: Kit, z: number, r: number) {
  marksOf(k).axles.push({ z, r }, { z: -z, r })
}

// The kit seen through a uniform scale by f about `at` (every piece's place and size).
function scaled(k: Kit, at: V3, f: number): Kit {
  return {
    ...k,
    add: (part: string, geo: BufferGeometry, p: V3 = [0, 0, 0], r: V3 = [0, 0, 0], sc: V3 = [1, 1, 1]) =>
      k.add(part, geo, [at[0] + (p[0] - at[0]) * f, at[1] + (p[1] - at[1]) * f, at[2] + (p[2] - at[2]) * f], r, [sc[0] * f, sc[1] * f, sc[2] * f]),
  } as Kit
}

function drawSeat(k: Kit, x: number, y: number, z: number, w: number, back: number) {
  const cy = y + 0.025
  // Rails and the frame under the cushion.
  for (const sd of [-1, 1]) k.add('black', box(0.008, 0.008, 0.12), [x + sd * w * 0.3, y + 0.004, z + 0.04])
  k.add('dash', rb(w * 0.86, 0.02, 0.1, 0.006), [x, y + 0.012, z + 0.045])
  // Cushion: the middle panel a touch lower than the bolsters either side, and a raised front lip.
  k.add('cabin', rb(w * 0.6, 0.034, 0.104, 0.012, 2), [x, cy, z + 0.045])
  for (const sd of [-1, 1]) k.add('cabin', rb(w * 0.22, 0.046, 0.11, 0.014, 2), [x + sd * w * 0.39, cy + 0.006, z + 0.045])
  k.add('cabin', rb(w * 0.6, 0.04, 0.02, 0.009, 2), [x, cy + 0.004, z + 0.094])
  // Stitch lines across the middle panel.
  for (const dz of [-0.02, 0.012, 0.044]) k.add('dash', box(w * 0.56, 0.002, 0.003), [x, cy + 0.0175, z + 0.045 + dz])
  // Back: raked, about its foot at the back of the cushion.
  const foot: V3 = [x, cy + 0.01, z - 0.008]
  const rake = -BACK_RAKE
  const up = (t: number): V3 => [x, foot[1] + Math.cos(BACK_RAKE) * t, foot[2] - Math.sin(BACK_RAKE) * t]
  const mid = up(back / 2)
  k.add('cabin', rb(w * 0.62, back, 0.036, 0.012, 2), [x, mid[1], mid[2]], [rake, 0, 0])
  for (const sd of [-1, 1]) {
    const b = up(back * 0.44)
    k.add('cabin', rb(w * 0.2, back * 0.86, 0.05, 0.014, 2), [x + sd * w * 0.4, b[1], b[2] + 0.006], [rake, sd * 0.25, 0])
  }
  for (const t of [0.3, 0.55, 0.8]) {
    const p = up(back * t)
    k.add('dash', box(w * 0.58, 0.003, 0.002), [x, p[1], p[2] + 0.0185], [rake, 0, 0])
  }
  // Headrest on two posts.
  const hr = up(back + 0.035)
  for (const sd of [-1, 1]) {
    const p = up(back + 0.012)
    k.add('chrome', cyl(0.003, 0.003, 0.03, 6), [x + sd * w * 0.13, p[1], p[2]], [rake, 0, 0])
  }
  k.add('cabin', rb(w * 0.5, 0.042, 0.034, 0.014, 2), [x, hr[1], hr[2]], [rake, 0, 0])
}

// A steering wheel: a padded rim, three spokes, the hub with its badge, and the column with its
// shroud and stalks running into the dash. (x, y, z): the wheel's middle.
export function steering(k: Kit, x: number, y: number, z: number) {
  marksOf(k).wheels.push({ x, y, z })
}

// The wheel itself, drawn once the dash round it has been measured (its column would get in the way).
function drawWheel(k: Kit, x: number, y: number, z: number, dashZ?: number) {
  const tilt = -0.5
  // Points on the wheel's own plane (u across, v up the face), into the car.
  const c = Math.cos(tilt), s = Math.sin(tilt)
  const at = (u: number, v: number, w = 0): V3 => [x + u, y + v * c - w * s, z + v * s + w * c]
  k.add('helm', new TorusGeometry(WHEEL_R, 0.0075, 8, 28), [x, y, z], [tilt, 0, 0])
  // Grips: thicker leather at ten and two.
  for (const sd of [-1, 1]) {
    const a = Math.PI / 2 - sd * 1.0
    k.add('helm', new TorusGeometry(WHEEL_R, 0.0092, 6, 6, 0.5), [x, y, z], [tilt, 0, a - 0.25], [1, 1, 1])
  }
  // Spokes: left, right and down, meeting at the hub.
  for (const a of [0, Math.PI, -Math.PI / 2]) {
    const len = WHEEL_R - 0.012
    const m = at((Math.cos(a) * len) / 2, (Math.sin(a) * len) / 2 + (a === -Math.PI / 2 ? 0 : -0.004))
    k.add('helm', rb(a === -Math.PI / 2 ? 0.012 : len, a === -Math.PI / 2 ? len : 0.012, 0.006, 0.003), m, [tilt, 0, 0])
  }
  k.add('helm', cyl(0.016, 0.018, 0.014, 14), at(0, -0.002, 0.004), [tilt + Math.PI / 2, 0, 0])
  k.add('chrome', cyl(0.007, 0.007, 0.003, 12), at(0, -0.002, -0.0045), [tilt + Math.PI / 2, 0, 0])
  // Column: from the hub forward and down into the dash, with a shroud and two stalks.
  const col0 = at(0, 0, 0.012)
  const len = 0.085
  // The web's column: a cylinder turned 1.0 rad about x, centred 0.04 ahead of the wheel.
  if (dashZ !== undefined && dashZ > col0[2] + 0.02) {
    // On into the dash's face, however far ahead it stands.
    const end: V3 = [x, col0[1] - 0.035, dashZ + 0.01]
    const dy = end[1] - col0[1], dz = end[2] - col0[2]
    const l = Math.hypot(dy, dz)
    k.add('helm', cyl(0.009, 0.011, l, 8), [x, (col0[1] + end[1]) / 2, (col0[2] + end[2]) / 2], [Math.atan2(dz, dy), 0, 0])
  } else k.add('helm', cyl(0.009, 0.011, len, 8), [x, y - 0.02, z + 0.04], [1.0, 0, 0])
  k.add('helm', rb(0.034, 0.026, 0.04, 0.008), [x, col0[1] - 0.012, col0[2] + 0.024], [tilt + 0.5, 0, 0])
  for (const sd of [-1, 1]) k.add('black', rb(0.03, 0.005, 0.005, 0.002), [x + sd * 0.026, col0[1] - 0.008, col0[2] + 0.024], [0, 0, sd * 0.15])
}

// ---------------------------------------------------------------------------------------------

// The car's shell (paint, glass and dark trim) to cast rays at.
function shellOf(k: Kit, parts: string[]) {
  const list: BufferGeometry[] = []
  for (const p of parts) for (const g of k.parts.get(p) ?? []) {
    const c = new BufferGeometry()
    c.setAttribute('position', g.getAttribute('position'))
    if (g.index) c.setIndex(g.index)
    list.push(c)
  }
  if (!list.length) return null
  const mesh = new Mesh(mergeGeometries(list)!, new MeshBasicMaterial({ side: DoubleSide }))
  mesh.updateMatrixWorld(true)
  return mesh
}

// How far these parts reach: the lowest and highest z (the car's tail and nose, for paint) and
// the widest x either side.
function shellBox(k: Kit, parts: string[]): [number, number, number] {
  let lo = Infinity, hi = -Infinity, wide = 0
  for (const p of parts) for (const g of k.parts.get(p) ?? []) {
    g.computeBoundingBox()
    lo = Math.min(lo, g.boundingBox!.min.z)
    hi = Math.max(hi, g.boundingBox!.max.z)
    wide = Math.max(wide, -g.boundingBox!.min.x, g.boundingBox!.max.x)
  }
  return [lo, hi, wide]
}

function caster(mesh: Mesh | null) {
  const g = mesh?.geometry as BufferGeometry | undefined
  const at = g?.getAttribute('position'), idx = g?.index
  const n = g && at ? (idx ? idx.count : at.count) / 3 : 0
  // Each triangle's first corner, its two edges, and the box round it: hundreds of rays are cast at
  // the same few thousand triangles, and nearly all of those are nowhere near the ray.
  const T = new Float64Array(n * 9), B = new Float64Array(n * 6)
  for (let t = 0; t < n; t++) {
    const c = [0, 1, 2].map((k) => { const i = idx ? idx.getX(t * 3 + k) : t * 3 + k; return [at!.getX(i), at!.getY(i), at!.getZ(i)] })
    for (let k = 0; k < 3; k++) {
      T[t * 9 + k] = c[0][k]
      T[t * 9 + 3 + k] = c[1][k] - c[0][k]
      T[t * 9 + 6 + k] = c[2][k] - c[0][k]
      B[t * 6 + k] = Math.min(c[0][k], c[1][k], c[2][k]) - 1e-9
      B[t * 6 + 3 + k] = Math.max(c[0][k], c[1][k], c[2][k]) + 1e-9
    }
  }
  // Distance to the first surface from p along d (Infinity if none within far).
  return (p: V3, d: V3, far = 3): number => {
    const l = Math.hypot(d[0], d[1], d[2]) || 1
    const dx = d[0] / l, dy = d[1] / l, dz = d[2] / l
    const reach = Math.min(far, 1e3)
    const x0 = Math.min(p[0], p[0] + dx * reach), x1 = Math.max(p[0], p[0] + dx * reach)
    const y0 = Math.min(p[1], p[1] + dy * reach), y1 = Math.max(p[1], p[1] + dy * reach)
    const z0 = Math.min(p[2], p[2] + dz * reach), z1 = Math.max(p[2], p[2] + dz * reach)
    let best = Infinity
    for (let t = 0, b = 0, i = 0; t < n; t++, b += 6, i += 9) {
      if (B[b] > x1 || B[b + 3] < x0 || B[b + 1] > y1 || B[b + 4] < y0 || B[b + 2] > z1 || B[b + 5] < z0) continue
      const ax = T[i + 3], ay = T[i + 4], az = T[i + 5], bx = T[i + 6], by = T[i + 7], bz = T[i + 8]
      const hx = dy * bz - dz * by, hy = dz * bx - dx * bz, hz = dx * by - dy * bx
      const det = ax * hx + ay * hy + az * hz
      if (det === 0) continue
      const sx = p[0] - T[i], sy = p[1] - T[i + 1], sz = p[2] - T[i + 2]
      const u = (sx * hx + sy * hy + sz * hz) / det
      if (u < 0 || u > 1) continue
      const qx = sy * az - sz * ay, qy = sz * ax - sx * az, qz = sx * ay - sy * ax
      const v = (dx * qx + dy * qy + dz * qz) / det
      if (v < 0 || u + v > 1) continue
      const w = (bx * qx + by * qy + bz * qz) / det
      if (w >= 0 && w <= far && w < best) best = w
    }
    return best
  }
}

// A sheet following the floor: a grid of points cast down onto it, each raised `lift`, kept only
// where the floor is within `band` of y0 (so it doesn't climb the tunnel or the seat bases).
function floorSheet(hit: (p: V3, d: V3, far?: number) => number, x0: number, x1: number, z0: number, z1: number, y0: number, lift: number, band: number) {
  const nx = 10, nz = Math.max(6, Math.round((z1 - z0) / 0.05))
  const ys: number[][] = []
  for (let i = 0; i <= nx; i++) {
    ys.push([])
    for (let j = 0; j <= nz; j++) {
      const x = x0 + ((x1 - x0) * i) / nx, z = z0 + ((z1 - z0) * j) / nz
      const d = hit([x, y0 + 0.06, z], [0, -1, 0], 0.2)
      const y = y0 + 0.06 - d
      ys[i].push(Number.isFinite(d) && Math.abs(y - y0) < band ? y + lift : NaN)
    }
  }
  const pos: number[] = []
  for (let i = 0; i < nx; i++) for (let j = 0; j < nz; j++) {
    const q = [ys[i][j], ys[i + 1][j], ys[i + 1][j + 1], ys[i][j + 1]]
    if (q.some((v) => Number.isNaN(v))) continue
    const X = (a: number) => x0 + ((x1 - x0) * a) / nx, Z = (b: number) => z0 + ((z1 - z0) * b) / nz
    const A = [X(i), q[0], Z(j)], B = [X(i + 1), q[1], Z(j)], C = [X(i + 1), q[2], Z(j + 1)], D = [X(i), q[3], Z(j + 1)]
    pos.push(...A, ...C, ...B, ...A, ...D, ...C)
  }
  if (!pos.length) return null
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.computeVertexNormals()
  return g
}

// A round gauge: dark face, lit ring of marks, a red needle and a chrome bezel, facing -z then
// turned by r. p: its middle.
function gauge(k: Kit, p: V3, r: number, rot: V3, needle: number) {
  k.add('black', disc(r, 18), p, rot)
  k.add('display', new TorusGeometry(r * 0.78, r * 0.06, 3, 18, Math.PI * 1.5), [p[0], p[1], p[2] - 0.0006], [rot[0], rot[1], -Math.PI * 0.25])
  k.add('chrome', new TorusGeometry(r, r * 0.09, 4, 18), [p[0], p[1], p[2] - 0.0004], rot)
  k.add('tail', box(r * 0.07, r * 0.75, 0.0012), [p[0] + Math.sin(needle) * r * 0.35, p[1] + Math.cos(needle) * r * 0.35, p[2] - 0.0012], [rot[0], rot[1], -needle])
}

// Cuts the hole for the cabin's tub out of a body's top: every upward-facing triangle between
// heights y0 and y1 loses the part of it inside the box x0..x1, z0..z1 (the parts outside are
// kept, cut along the box's edges, their normals and texture coordinates carried along).
type Vert = number[] // the vertex's attributes, laid end to end: position first
function clip(poly: Vert[], axis: 0 | 2, at: number, keepBelow: boolean): Vert[] {
  const out: Vert[] = []
  const inside = (v: Vert) => (keepBelow ? v[axis] <= at : v[axis] >= at)
  for (let i = 0; i < poly.length; i++) {
    const a = poly[i], b = poly[(i + 1) % poly.length]
    const ia = inside(a), ib = inside(b)
    if (ia) out.push(a)
    if (ia !== ib) {
      const t = (at - a[axis]) / (b[axis] - a[axis])
      out.push(a.map((x, k) => x + (b[k] - x) * t))
    }
  }
  return out
}
// skirt: close what the cut opens. Every edge the cut leaves open (the body's paint, cut along the
// box or taken out a whole triangle at a time where the body rises behind the seats) gets a
// curtain dropped from it down to skirt.y in skirt.part, so no gap between the body and the tub's
// walls lets you see into the hollow body (or out through it to the sky).
function cutLid(k: Kit, parts: string[], x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, both = false, any = false, minUp = 0.45, skirt?: { y: number; part: string }) {
  const curtain: number[] = []
  for (const part of parts) {
    const list = k.parts.get(part)
    if (!list) continue
    k.parts.set(part, list.map((g) => {
      const src = g.index ? g.toNonIndexed() : g
      const names = Object.keys(src.attributes).sort((p, q) => (p === 'position' ? -1 : q === 'position' ? 1 : 0))
      const attrs = names.map((n) => src.getAttribute(n))
      const pos = src.getAttribute('position')
      // (Most pieces are nowhere near the box: seen from their corners alone, before any is taken apart.)
      const P = pos.array
      let touches = false
      for (let t = 0; t < pos.count && !touches; t += 3) {
        const i = t * 3
        touches = !(Math.max(P[i + 1], P[i + 4], P[i + 7]) < y0 || Math.min(P[i + 1], P[i + 4], P[i + 7]) > y1 || Math.max(P[i], P[i + 3], P[i + 6]) <= x0 || Math.min(P[i], P[i + 3], P[i + 6]) >= x1
          || Math.max(P[i + 2], P[i + 5], P[i + 8]) <= z0 || Math.min(P[i + 2], P[i + 5], P[i + 8]) >= z1)
      }
      if (!touches) return g
      const vert = (i: number): Vert => {
        const v: Vert = []
        for (const at of attrs) for (let c = 0, n = at.itemSize; c < n; c++) v.push(at.array[i * n + c])
        return v
      }
      const tris: Vert[][] = []
      let changed = false
      for (let t = 0; t < pos.count; t += 3) {
        const tri = [vert(t), vert(t + 1), vert(t + 2)]
        const [a, b, c] = tri
        const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], vx = c[0] - a[0], vy = c[1] - a[1], vz = c[2] - a[2]
        const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx
        const up = (both ? Math.abs(ny) : ny) / (Math.hypot(nx, ny, nz) || 1)
        const lo = Math.min(a[1], b[1], c[1]), hi = Math.max(a[1], b[1], c[1])
        const minX = Math.min(a[0], b[0], c[0]), maxX = Math.max(a[0], b[0], c[0]), minZ = Math.min(a[2], b[2], c[2]), maxZ = Math.max(a[2], b[2], c[2])
        if ((!any && up < minUp) || hi < y0 || lo > y1 || maxX <= x0 || minX >= x1 || maxZ <= z0 || minZ >= z1) {
          tris.push(tri)
          continue
        }
        changed = true
        // The pieces outside the box: left of it, right of it, and in front and behind between.
        const mid = clip(clip(tri, 0, x0, false), 0, x1, true)
        for (const piece of [clip(tri, 0, x0, true), clip(tri, 0, x1, false), clip(mid, 2, z0, true), clip(mid, 2, z1, false)]) {
          for (let i = 1; i + 1 < piece.length; i++) tris.push([piece[0], piece[i], piece[i + 1]])
        }
      }
      if (!changed) return g
      if (skirt) {
        const key = (v: Vert) => `${v[0].toFixed(4)},${v[1].toFixed(4)},${v[2].toFixed(4)}`
        const edges = (list: Vert[][]) => {
          const n = new Map<string, number>()
          for (const tri of list) for (let i = 0; i < 3; i++) {
            const a = key(tri[i]), b = key(tri[(i + 1) % 3])
            const e = a < b ? `${a}|${b}` : `${b}|${a}`
            n.set(e, (n.get(e) ?? 0) + 1)
          }
          return n
        }
        const was = edges(Array.from({ length: pos.count / 3 }, (_, t) => [vert(3 * t), vert(3 * t + 1), vert(3 * t + 2)]))
        const now = edges(tris)
        const near = (v: Vert) => v[0] >= x0 - 1e-3 && v[0] <= x1 + 1e-3 && v[2] >= z0 - 1e-3 && v[2] <= z1 + 1e-3 && v[1] >= y0 && v[1] <= y1 + 0.08
        for (const tri of tris) for (let i = 0; i < 3; i++) {
          const a = tri[i], b = tri[(i + 1) % 3]
          const ka = key(a), kb = key(b)
          const e = ka < kb ? `${ka}|${kb}` : `${kb}|${ka}`
          if (now.get(e) !== 1 || was.get(e) === 1 || !near(a) || !near(b)) continue
          if (Math.min(a[1], b[1]) < skirt.y + 0.002) continue
          const A = [a[0], a[1], a[2]], B = [b[0], b[1], b[2]], Bd = [b[0], skirt.y, b[2]], Ad = [a[0], skirt.y, a[2]]
          // Both faces: seen from the cabin and from inside the body.
          curtain.push(...A, ...B, ...Bd, ...A, ...Bd, ...Ad, ...A, ...Bd, ...B, ...A, ...Ad, ...Bd)
        }
      }
      const out = new BufferGeometry()
      let off = 0
      for (const at of attrs) {
        const n = at.itemSize
        const arr: number[] = []
        for (const tri of tris) for (const v of tri) for (let c = 0; c < n; c++) arr.push(v[off + c])
        out.setAttribute(names[attrs.indexOf(at)], new Float32BufferAttribute(arr, n))
        off += n
      }
      return out
    }))
  }
  if (skirt && curtain.length) {
    const g = new BufferGeometry()
    g.setAttribute('position', new Float32BufferAttribute(curtain, 3))
    g.computeVertexNormals()
    k.add(skirt.part, g)
  }
}

// Every piece of a part must have the same attributes to be merged into one mesh; one without texture
// coordinates among others with them, and the whole part is dropped without a word. The tub's walls
// are such pieces, and took the dash, its dials and the seats' trim with them out of every everyday
// car. Called once the inside is finished, before it's merged.
export function evenParts(k: Kit) {
  for (const list of k.parts.values()) {
    if (!list.some((g) => g.getAttribute('uv'))) continue
    for (const g of list) {
      const n = g.getAttribute('position').count
      if (!g.getAttribute('uv')) g.setAttribute('uv', new Float32BufferAttribute(new Float32Array(n * 2), 2))
      if (!g.getAttribute('normal')) g.computeVertexNormals()
    }
  }
}

// A dash drawn a little wider or longer than the glass over it came out through the screen or a side
// window: each of its points past the glass, seen from the driver's eyes, comes back to just inside.
// (No more than 0.08: anything further out is the car's own trim, meant to be there.)
function tuckDash(k: Kit, eye: V3) {
  const glass = caster(shellOf(k, ['glass'])), paint = caster(shellOf(k, ['paint']))
  for (const g of k.parts.get('dash') ?? []) {
    const at = g.getAttribute('position')
    let moved = false
    for (let i = 0; i < at.count; i++) {
      const d: V3 = [at.getX(i) - eye[0], at.getY(i) - eye[1], at.getZ(i) - eye[2]]
      const far = Math.hypot(...d)
      if (d[2] < 0.03 || far < 0.05) continue
      const h = glass(eye, d, far + 0.004)
      if (h > far + 0.004 || far - h > 0.08 || paint(eye, d, h) < h) continue
      const f = (h - 0.005) / far
      at.setXYZ(i, eye[0] + d[0] * f, eye[1] + d[1] * f, eye[2] + d[2] * f)
      moved = true
    }
    if (moved) g.computeVertexNormals()
  }
}

// An open-topped tub: its floor (bottom box b at y0) and its four walls up to the top box t at y1,
// all facing in.
function tub(k: Kit, b: number[], t: number[], y0: number, y1: number) {
  const [bx0, bx1, bz0, bz1] = b, [tx0, tx1, tz0, tz1] = t
  const P = [
    [bx0, y0, bz0], [bx1, y0, bz0], [bx1, y0, bz1], [bx0, y0, bz1],
    [tx0, y1, tz0], [tx1, y1, tz0], [tx1, y1, tz1], [tx0, y1, tz1],
  ]
  const quad = (a: number, b2: number, c: number, d: number) => [...P[a], ...P[b2], ...P[c], ...P[a], ...P[c], ...P[d]]
  const mk = (pos: number[]) => {
    const g = new BufferGeometry()
    g.setAttribute('position', new Float32BufferAttribute(pos, 3))
    g.computeVertexNormals()
    return g
  }
  k.add('floor', mk(quad(0, 3, 2, 1)))
  // Sides, front and back (the front, under the dash, in carpet too).
  k.add('dash', mk([...quad(0, 4, 7, 3), ...quad(1, 2, 6, 5), ...quad(0, 1, 5, 4)]))
  k.add('floor', mk(quad(3, 7, 6, 2)))
}

// After a car's own drawing: the rest of its inside, fitted to it. Returns where its driver sits.
export function furnish(k: Kit): Cabin | null {
  const m = marks.get(k)
  if (!m) return null
  if (!m.seats.length) {
    for (const w of m.wheels) if (!w.own) drawWheel(k, w.x, w.y, w.z)
    return null
  }
  let hit = caster(shellOf(k, ['paint', 'glass']))
  let paintHit = caster(shellOf(k, ['paint']))
  // The body's own half width: no ray that runs off an open cabin's side (nothing there to hit)
  // may put the cabin's sides, carpet or door cards out past it, in the air beside the car.
  const half = m.half ?? Math.min(0.6, shellBox(k, ['paint'])[2] - 0.03)
  const wheel = m.wheels[0] as WheelAt | undefined
  // Rays look down from just under the wheel (or the seat backs, in a car without one).
  let lookFrom = wheel ? wheel.y - 0.005 : Math.max(...m.seats.map((s) => s.y + s.back * 0.6))
  const frontZ = Math.max(...m.seats.map((s) => s.z))
  const front = m.seats.filter((s) => Math.abs(s.z - frontZ) < 0.03)
  const driver = wheel ? front.reduce((a, b) => (Math.abs(b.x - wheel.x) < Math.abs(a.x - wheel.x) ? b : a)) : front[0]
  // A front row sat far back from its wheel (vans, buses, wagons) slides up to it, so whoever
  // drives reaches the wheel and pedals.
  if (wheel && !driver.own && wheel.z - driver.z > 0.17) {
    const shift = wheel.z - driver.z - 0.14
    for (const st of front) st.z += shift
  }
  // The front of the cabin is sunk into the body: its top over the front seats and footwells is
  // cut away and a carpeted tub set in, so the front seats sit low behind the doors as in a real
  // car, with the room over them a driver needs. On a lofted body whose top already ran over
  // the seats (only their backs showing) the tub goes down to the floor its drawing sat them on.
  //
  // (Some bodies run a deck of paint right across at the foot of the windows, with the drawing's own
  // seats and wheel under it: nothing of them, or of the driver, could be seen. That deck is the
  // lid, so it's looked for from over it: paint above the wheel with the windows' glass or posts
  // round it, not the open air there is over a roof.)
  if (wheel && !driver.own) {
    const z = driver.z + 0.05
    const up = paintHit([driver.x, lookFrom, z], [0, 1, 0], 0.4)
    const y = lookFrom + up
    const walled = (yy: number) => [-1, 1].every((s) => hit([driver.x, yy, z], [s, 0, 0], 1) < 1) && Number.isFinite(hit([driver.x, yy, z], [0, 1, 0], 0.6))
    if (Number.isFinite(up) && walled(y + 0.05) && walled(y + 0.09)) { lookFrom = y + 0.03 }
  }
  let tubFloor = NaN
  let lid = NaN
  let tubBack = NaN
  let tubRect: number[] | null = null
  let pods = false
  if (wheel && !driver.own) {
    const dl = paintHit([driver.x, lookFrom, driver.z + 0.05], [0, -1, 0], 0.4)
    lid = lookFrom - dl
    if (Number.isFinite(dl)) {
      const mz = driver.z + 0.05
      const rect = (y: number, c: typeof hit) => [
        -Math.min(c([0, y, mz], [-1, 0, 0], 1), half) + 0.012,
        Math.min(c([0, y, mz], [1, 0, 0], 1), half) - 0.012,
        mz - Math.min(c([driver.x * 0.5, y, mz], [0, 0, -1], 2), 1.5) + 0.012,
        mz + Math.min(c([driver.x * 0.5, y, mz], [0, 0, 1], 1.5), 1) - 0.012,
      ]
      const t = rect(lid + 0.02, hit)
      // (Each seat under a bubble of its own: a tub in each, not one across the middle.)
      pods = t[1] - t[0] < 0.1 && front.length === 2
      if (pods) {
        const at: V3 = [driver.x, lid + 0.02, mz]
        t[0] = driver.x - Math.min(hit(at, [-1, 0, 0], 1), half) + 0.008
        t[1] = driver.x + Math.min(hit(at, [1, 0, 0], 1), half) - 0.008
        t[2] = mz - Math.min(hit(at, [0, 0, -1], 1), 0.5) + 0.012
        t[3] = mz + Math.min(hit(at, [0, 0, 1], 1), 0.5) - 0.012
      }
      // (Open doors have no glass to stop at: the tub stays inside their rounded tops, which it cut
      // off, leaving its own black wall showing where the door's paint belongs.)
      for (const [i, sd] of [[0, -1], [1, 1]]) if (!pods && !(hit([0, lid + 0.02, mz], [sd, 0, 0], 1) < 1)) t[i] = sd * Math.min(Math.abs(t[i]), Math.max(half - 0.065, Math.abs(driver.x) + driver.w / 2 + 0.01))
      if (m.front !== undefined) t[3] = Math.min(t[3], m.front)
      // Only the front row's part of the cabin: rear rows keep their seats up on the body.
      // (And never further back than just behind the front seats: past them the body's own top
      // stays, a bulkhead behind the seats, where cutting on back to the far wall left a dark,
      // stepped opening under the rear glass that read as a hole in the car.)
      // (Short cabins keep the length a tub needs.)
      t[2] = Math.max(t[2], Math.min(driver.z - 0.1, t[3] - 0.21))
      // As deep as the body allows, at most 0.14 under its top and clear of the underside: the
      // cushion comes out about a stud under the windows, with the room over it a driver needs
      // under a low roof. (A drawing that buried its seats deeper still keeps its own floor.)
      const under = paintHit([driver.x, lid - 0.004, mz], [0, -1, 0], 0.6)
      const bottom = lid - 0.004 - (Number.isFinite(under) ? under : 0.06)
      let f = Math.max(lid - 0.14, bottom + 0.035)
      if (lid > driver.y + 0.035) f = Math.min(f, driver.y)
      // A hollow body (its top over the cabin is glass, the paint under the seats only the
      // underside): the floor goes where the drawing sat the seats, the tub's walls up to the glass.
      const hollow = lid < driver.y - 0.02
      if (hollow) {
        const dg = hit([driver.x, lookFrom, mz], [0, -1, 0], 0.4)
        lid = Math.min(driver.y + 0.12, Math.max(driver.y + 0.06, lookFrom - dg))
        // The floor sinks to just over the underside, for the room a driver needs under the roof.
        const ub = paintHit([driver.x, driver.y, mz], [0, -1, 0], 0.4)
        f = Number.isFinite(ub) ? Math.max(driver.y - ub + 0.035, driver.y - 0.1) : driver.y
        // (The wheel comes down part of the way with the seat, still clear of the driver's knees.)
        wheel.y = Math.max(f + 0.11, wheel.y - (driver.y - f) * 0.5)
        const tt = rect(f + 0.03, hit)
        for (let i = 0; i < 4; i++) t[i] = i % 2 ? Math.min(t[i], tt[i]) : Math.max(t[i], tt[i])
      }
      // Never down into a wheel: the tub stops short of each axle whose tyre top is over its floor.
      for (const ax of m.axles) {
        const cy = ax.r, cz = ax.z
        if (2 * cy + 0.012 < f) continue
        const reach = cy * 1.18 + 0.01
        if (cz > mz && cz - reach < t[3]) t[3] = Math.max(cz - reach, driver.z + 0.2)
        if (cz < mz && cz + reach > t[2]) t[2] = Math.min(cz + reach, driver.z - 0.1)
        if (cz > mz && cz - reach < driver.z + 0.2) f = Math.max(f, 2 * cy + 0.012)
      }
      if (f < lid - 0.025 && t[1] - t[0] > (pods ? 0.17 : 0.2) && t[3] - t[2] > 0.2) {
        const own = t.slice()
        for (const side of pods ? [-1, 1] : [1]) {
        if (side < 0) { t[0] = -own[1]; t[1] = -own[0] } else { t[0] = own[0]; t[1] = own[1] }
        if (!hollow) cutLid(k, ['paint', 'stripe'], t[0], t[1], t[2], t[3], f - 0.02, lid + 0.03, true, false, 0.45, { y: f, part: 'dash' })
        // (And anything else of the body's own running through it low down, like a glowing spine.)
        cutLid(k, ['display', 'dark', 'black'], t[0], t[1], t[2], t[3], f - 0.02, lid - 0.015, true, true)
        // (And a flat dark panel lying on top of it, over the seats: it hid the driver's legs.)
        cutLid(k, ['display', 'dark', 'black'], t[0], t[1], t[2], t[3], lid - 0.015, lid + 0.02, true, false, 0.97)
        // (A glass house drawn as a closed box sunk into the body has a floor of glass, too. Only
        // that flat floor goes: a canopy's side windows lean in over the tub, and cutting them
        // left a hole in the side of the cabin you could see the sky through.)
        if (!hollow) cutLid(k, ['glass'], t[0] - 0.01, t[1] + 0.01, t[2] - 0.01, t[3] + 0.01, f - 0.01, lid + 0.04, true, false, 0.97)
        // (In a hollow body only its flat glass floor goes, low over the seats; a raked screen stays.)
        else cutLid(k, ['glass'], t[0] - 0.01, t[1] + 0.01, t[2] - 0.01, t[3] + 0.01, f - 0.01, f + 0.1, true, false, 0.97)
        hit = caster(shellOf(k, ['paint', 'glass']))
        paintHit = caster(shellOf(k, ['paint']))
        const r = pods ? t : rect(f + 0.012, hit)
        const b = [Math.max(t[0], r[0]), Math.min(t[1], r[1]), Math.max(t[2], r[2]), Math.min(t[3], r[3])]
        tub(k, b, t, f, lid + 0.001)
        }
        tubFloor = f
        tubBack = t[2]
        tubRect = t
        for (const st of front) st.y = f
      } else if (lid > driver.y + 0.035) {
        // (No room for a tub, a tyre right under the seat: the front row sits on the body's top.)
        const rise = lid - 0.004 - driver.y
        wheel.y = Math.max(wheel.y, lid + 0.1)
        for (const st of front) st.y += rise
      }
    }
  }
  // The room over a seat. A real roof is never within 0.08 of the cushion: what a ray meets there
  // is a scrap of the body or its glass running through the cabin (four cars had one, and their
  // drivers came out the smallest there is, heads through it), so the ray goes on past it to
  // whatever is over it, if anything is.
  const over = (p: V3, far: number) => {
    const first = hit(p, [0, 1, 0], far)
    for (let up = first, n = 0; n < 6 && up < 0.08; n++) {
      const d = hit([p[0], p[1] + up + 0.002, p[2]], [0, 1, 0], far)
      if (!Number.isFinite(d)) break
      up += d + 0.002
      if (up >= 0.08) return up
    }
    return first
  }
  // Each seat stands on the floor you see from above, its back no taller than the roof over it
  // allows (headrest and all).
  const sizeOf = new Map<SeatAt, number>()
  for (const st of m.seats) {
    if (st.own) continue
    if (Number.isNaN(tubFloor) || !front.includes(st)) {
      const d = paintHit([st.x, lookFrom, st.z + 0.05], [0, -1, 0], 0.4)
      const fy = lookFrom - d
      if (Number.isFinite(d) && fy > st.y - 0.05 && fy < st.y + 0.08) st.y = fy - 0.004
    }
    const room = over([st.x, st.y + 0.04, st.z - 0.02], 1)
    // Under a low roof the seat is drawn smaller (all round), in step with the smaller driver
    // that fits there (server/Driver), so neither looks out of scale with the other.
    const f = Number.isFinite(room) ? Math.min(1, Math.max(0.62, room / 0.2)) : 1
    sizeOf.set(st, f)
    if (Number.isFinite(room)) st.back = Math.max(0.05, Math.min(st.back, (room - 0.075 * f) / f))
    drawSeat(f < 1 ? scaled(k, [st.x, st.y, st.z], f) : k, st.x, st.y, st.z, st.w, st.back)
  }
  if (!wheel) return m.cab ?? null
  // Where the driver sits (the cushion's top in the seat's middle) and the room over it.
  const fs = sizeOf.get(driver) ?? 1
  const hip: V3 = [driver.x, driver.y + 0.045 * fs, driver.z + 0.035 * fs]
  const head = over([hip[0], hip[1] + 0.01, hip[2] - 0.02], 1.5)
  // (No roof: they sit as tall as in a coupe with OPEN of room, or as it takes for their shoulders to
  // clear the side of a deep cockpit. Sized to the open sky they towered over the windscreen.)
  const sill = [0.15, 0.12, 0.09, 0.06, 0.03].find((y) => paintHit([hip[0], hip[1] + y, hip[2]], [Math.sign(hip[0]) || 1, 0, 0], 0.25) < 0.25) ?? 0
  const roof = Number.isFinite(head) ? head + 0.01 : Math.max(OPEN, Math.min(0.3, (sill / 0.58 + 0.012) / 0.9))
  // The driver (an avatar sized to that room, server/Driver) reaches the wheel: one too far up
  // or ahead comes back towards the shoulders on a longer column.
  const wheelZ0 = wheel.z
  if (!wheel.own) {
    const room = Math.min(roof, 0.3) - 0.013 // (Driver.CLEAR)
    // (Never up in front of the face: a seat sunk into the body left some wheels at eye height.)
    wheel.y = Math.min(wheel.y, hip[1] + 0.5 * room)
    const reach = 0.46 * room * 0.85
    const sy = hip[1] + 0.58 * room
    // (Under a low roof the driver leans well back, and the shoulders with them.)
    const sz = hip[2] - (roof < 0.19 ? 0.036 : 0.02)
    const dy = wheel.y - sy, dz = wheel.z - sz
    const d = Math.hypot(dy, dz)
    if (d > reach) {
      wheel.y = Math.max(hip[1] + 0.35 * room, sy + (dy / d) * reach)
      wheel.z = sz + (dz / d) * reach
    }
  } else {
    // (A wheel the drawing set itself stays put: the driver sits a little forward to it instead.)
    const room = Math.min(roof, 0.3) - 0.013
    const far = Math.hypot(wheel.y - (hip[1] + 0.58 * room), wheel.z - (hip[2] - 0.02)) - 0.46 * room * 0.85
    if (far > 0) hip[2] += Math.min(far, 0.045)
  }
  // (Every wheel the drawing asked for is drawn at the end, after the dash is measured.)
  const wheelsLeft = () => { for (const w of m.wheels) if (!w.own) drawWheel(k, w.x, w.y, w.z, w === wheel && atWheel ? atWheel.face : undefined) }
  const side = Math.sign(wheel.x) || 1
  // What's already inside (the car's own dash and console), to stand things on.
  const inside = caster(shellOf(k, ['dash', 'paint']))

  // Floor: straight down from in front of the driver's seat.
  const df = paintHit([driver.x, lookFrom, driver.z + 0.12], [0, -1, 0], 0.4)
  const floorY = Number.isFinite(tubFloor) ? tubFloor : Number.isFinite(df) ? lookFrom - df : driver.y
  // The cabin's sides and ends, a little above the floor.
  const tubbed = Number.isFinite(tubFloor)
  // (Over a sunk floor, measured at the body's top: below it the rays would run off inside the body.)
  const sy = (tubbed ? lid : floorY) + 0.03
  const midZ = driver.z + 0.05
  const wallR = Math.min(hit([0, sy, midZ], [1, 0, 0], 1), half)
  const wallL = Math.min(hit([0, sy, midZ], [-1, 0, 0], 1), half)
  const fwd = Math.min(hit([driver.x * 0.5, sy, midZ], [0, 0, 1], 1.5), 1.2)
  // Back: the first wall behind the seats. An open cabin with nothing behind it at that height
  // (a ray running off the car) stops at the body's own tail instead: the cabin's floor, carpet
  // and rear bench were laid out two car lengths behind, floating in the open.
  const aftRay = hit([driver.x * 0.5, sy, midZ], [0, 0, -1], 2.5)
  const tail = midZ - shellBox(k, ['paint'])[0] - 0.03
  const backWall = Number.isFinite(aftRay) && aftRay <= tail + 0.03
  const aft = Math.max(0.05, Math.min(aftRay, tail, 2))
  // The front of the footwell can be far under the dash: keep the carpet to the cabin itself.
  const z1 = Math.min(midZ + fwd - 0.01, wheel.z + 0.14, (m.front ?? 9) - 0.012)
  const z0 = midZ - aft + 0.01
  const full = !driver.own
  // A rear bench across the back of a cabin long enough for one (the drawing gave it no rear
  // seats), with room over it for a passenger's head.
  let bench = false
  if (full && backWall && m.half === undefined && m.seats.every((st) => front.includes(st) || st.own)) {
    const by = tubbed ? lid : floorY
    // From the back wall up to the front seats' backs (or the sunk tub's back edge).
    const avail = Math.min(tubbed ? tubBack : Infinity, driver.z - 0.12) - z0
    const D = Math.min(0.12, avail - 0.01)
    const bz = z0 + 0.005 + D / 2
    const room = hit([0, by + 0.04, bz], [0, 1, 0], 1)
    const bw = Math.min(wallL, wallR) * 2 - 0.05
    if (D >= 0.09 && room > 0.15 && bw > 0.25) {
      bench = true
      const backH = Math.min(0.13, room - 0.07)
      k.add('dash', rb(bw, 0.024, D, 0.006), [0, by + 0.012, bz])
      k.add('cabin', rb(bw * 0.96, 0.034, D * 0.93, 0.012, 2), [0, by + 0.04, bz + 0.003])
      for (const sx of [-1 / 6, 1 / 6]) k.add('dash', box(0.003, 0.002, D * 0.8), [sx * bw, by + 0.0575, bz + 0.003])
      const backZ = z0 + 0.025
      k.add('cabin', rb(bw * 0.96, backH, 0.035, 0.012, 2), [0, by + 0.05 + backH / 2, backZ], [-BACK_RAKE, 0, 0])
      if (room > 0.2) for (const sd of [-1, 1]) {
        k.add('chrome', cyl(0.0025, 0.0025, 0.03, 6), [sd * bw * 0.3, by + 0.05 + backH + 0.008, backZ - 0.012])
        k.add('cabin', rb(0.07, 0.035, 0.03, 0.01), [sd * bw * 0.3, by + 0.05 + backH + 0.03, backZ - 0.014], [-BACK_RAKE, 0, 0])
      }
    }
  }
  // Carpet over the rest of the floor: the whole cabin's, or (behind a sunk tub) only under rear
  // seats. A two-seater's body behind its seats stays its own paint: carpet laid there, under the
  // rear glass of a mid-engined car, read as a dark hole in the body.
  const rear = bench || m.seats.some((st) => !front.includes(st) && !st.own)
  const sheet = !Number.isFinite(tubFloor) ? floorSheet(hit, -wallL + 0.008, wallR - 0.008, z0, z1, floorY, 0.004, 0.035)
    : rear && tubBack - z0 > 0.04 ? floorSheet(hit, -wallL + 0.008, wallR - 0.008, z0, tubBack, lid, 0.004, 0.035) : null
  if (sheet && full) k.add('floor', sheet)
  // Floor mats in each front footwell.
  if (full) for (const s of front) {
    const mz = s.z + 0.16
    if (mz + 0.05 > z1) continue
    const d = hit([s.x, floorY + 0.05, mz], [0, -1, 0], 0.2)
    if (!Number.isFinite(d)) continue
    k.add('black', rb(s.w * 0.85, 0.004, 0.1, 0.0015), [s.x, floorY + 0.05 - d + 0.0065, mz])
  }

  // Door cards: up each side from the floor, with an armrest, a pull handle, a speaker and a
  // window switch, standing just inside the glass (the lower of the two heights decides how far in).
  const hDoor = tubbed ? lid - floorY + (Number.isFinite(head) ? 0.018 : 0.003) : Math.max(0.04, Math.min(0.085, (driver.back + 0.06) * 0.45))
  const cz0 = Math.max(z0 + 0.02, driver.z - 0.1), cz1 = Math.min(z1 - 0.02, driver.z + 0.3)
  const cardLen = cz1 - cz0
  if (full && !pods && cardLen > 0.12) for (const sd of [-1, 1]) {
    // (Only against a real side: a ray that meets nothing leaves Infinity, and no door card.)
    const wallAt = (y: number, z: number) => { const d = hit([0, y, z], [sd, 0, 0], 1); return d <= half ? d : Infinity }
    let inner = tubRect ? (sd > 0 ? tubRect[1] : -tubRect[0]) + 0.003 : Infinity
    if (!tubRect) for (const y of tubbed ? [sy] : [sy, floorY + hDoor]) for (const z of [cz0 + 0.02, (cz0 + cz1) / 2, cz1 - 0.02]) inner = Math.min(inner, wallAt(y, z))
    if (!Number.isFinite(inner) || inner < 0.15) continue
    const x = sd * (inner - 0.009)
    const cz = (cz0 + cz1) / 2
    k.add('dash', rb(0.012, hDoor, cardLen, 0.004), [x, floorY + hDoor / 2, cz])
    // An upholstered insert in the seats' colour, and the armrest along it.
    k.add('cabin', rb(0.006, hDoor * 0.42, cardLen * 0.62, 0.0025), [x - sd * 0.0075, floorY + hDoor * 0.62, cz - cardLen * 0.08])
    k.add('cabin', rb(0.022, 0.012, cardLen * 0.42, 0.005), [x - sd * 0.016, floorY + hDoor * 0.48, cz - cardLen * 0.02])
    k.add('chrome', rb(0.004, 0.01, 0.03, 0.0018), [x - sd * 0.0075, floorY + hDoor * 0.78, cz + cardLen * 0.27])
    k.add('black', rb(0.004, 0.008, 0.018, 0.002), [x - sd * 0.02, floorY + hDoor * 0.48 + 0.0065, cz + cardLen * 0.08])
    // Speaker low down at the front.
    const sp: V3 = [x - sd * 0.0065, floorY + Math.min(0.022, hDoor * 0.3), cz + cardLen * 0.33]
    k.add('black', disc(Math.min(0.016, hDoor * 0.22), 14), sp, [0, (sd * -Math.PI) / 2, 0])
    k.add('chrome', new TorusGeometry(Math.min(0.016, hDoor * 0.22), 0.0016, 3, 14), [sp[0] - sd * 0.0004, sp[1], sp[2]], [0, (sd * -Math.PI) / 2, 0])
  }

  // Dash: the car's own dash (its top and the face toward the driver), found by casting forward
  // at falling heights until a ray meets it, in front of the wheel and across the middle.
  const dashOnly = caster(shellOf(k, ['dash']))
  const scan = (x: number, z0: number) => {
    for (let y = wheel.y + 0.04; y > floorY + 0.04; y -= 0.005) {
      const d = dashOnly([x, y, z0], [0, 0, 1], 0.35)
      if (Number.isFinite(d)) {
        const lower = dashOnly([x, y - 0.025, z0], [0, 0, 1], 0.35)
        return { top: y, face: z0 + Math.min(d, Number.isFinite(lower) ? lower : d) }
      }
    }
    return null
  }
  const atWheel = scan(wheel.x, Math.max(wheel.z, wheelZ0) + 0.012)
  const dashZ = atWheel ? atWheel.face : wheel.z + 0.07
  // Gauge binnacle: a hooded pod standing on the dash behind the wheel, two dials and a screen
  // facing the driver over the rim.
  if (full && atWheel) {
    const by = Math.max(atWheel.top + 0.018, wheel.y + 0.012)
    // (Where all it found was a wall far below, it isn't a tower up from there, or out past the
    // screen, but a small pod on the steering column.)
    const high = by + 0.022 - atWheel.top
    const pod = high > 0.075
    const bz = pod ? Math.min(atWheel.face + 0.01, wheel.z + 0.075) : atWheel.face + 0.01
    // Room for it under the screen and body, measured up from the wheel (never from inside the body).
    const roomUp = hit([wheel.x, wheel.y, bz], [0, 1, 0], 0.4) - (by - wheel.y)
    if (roomUp > 0.035) {
      const h = pod ? 0.058 : high
      k.add('dash', rb(0.11, h, 0.04, 0.008), [wheel.x, by + 0.018 - h / 2, bz + 0.012])
      k.add('dash', rb(0.12, 0.007, 0.05, 0.003), [wheel.x, by + 0.022, bz + 0.004], [0.12, 0, 0])
      k.add('black', box(0.1, 0.034, 0.002), [wheel.x, by, bz - 0.0085])
      for (const [dx, nd] of [[-0.026, 0.9], [0.026, -0.4]] as const) gauge(k, [wheel.x + dx, by, bz - 0.0098], 0.0145, [0, Math.PI, 0], nd)
      k.add('display', box(0.014, 0.018, 0.001), [wheel.x, by, bz - 0.0098])
    }
  }
  // Centre stack on the dash's face: a screen over a row of climate knobs, a vent either side.
  const mid = full ? scan(0, driver.z + 0.1) : null
  if (mid) {
    const fz = mid.face - 0.002
    const sy2 = mid.top - 0.032
    k.add('dash', rb(0.1, 0.07, 0.02, 0.006), [0, sy2, fz + 0.006])
    k.add('black', box(0.07, 0.036, 0.002), [0, sy2 + 0.01, fz - 0.0045])
    k.add('display', box(0.064, 0.031, 0.001), [0, sy2 + 0.01, fz - 0.006])
    for (const dx of [-0.024, 0, 0.024]) k.add('chrome', cyl(0.0065, 0.0065, 0.006, 12), [dx, sy2 - 0.023, fz - 0.005], [Math.PI / 2, 0, 0])
    for (const sd of [-1, 1]) {
      k.add('chrome', rb(0.026, 0.014, 0.004, 0.002), [sd * 0.068, mid.top - 0.016, mid.face - 0.002])
      k.add('black', box(0.022, 0.01, 0.002), [sd * 0.068, mid.top - 0.016, mid.face - 0.0045])
      for (const dy of [-0.003, 0.0, 0.003]) k.add('dash', box(0.02, 0.0012, 0.002), [sd * 0.068, mid.top - 0.016 + dy, mid.face - 0.0058])
    }
    // Round vents at each end of the dash, out past each front seat.
    for (const st of front) {
      const vx = st.x + Math.sign(st.x || 1) * st.w * 0.42
      const at = scan(vx, driver.z + 0.1)
      if (!at) continue
      const vy = at.top - 0.018, vz = at.face - 0.002
      k.add('chrome', cyl(0.012, 0.012, 0.004, 14), [vx, vy, vz], [Math.PI / 2, 0, 0])
      k.add('black', cyl(0.0095, 0.0095, 0.004, 14), [vx, vy, vz - 0.0015], [Math.PI / 2, 0, 0])
      for (const dy of [-0.004, 0, 0.004]) k.add('dash', box(0.017, 0.0012, 0.002), [vx, vy + dy, vz - 0.0036])
    }
  }

  // Pedals: clutch, brake and throttle hanging in the driver's footwell under the dash.
  const pz = Math.min(z1 - 0.025, wheel.z + 0.1)
  const pd = hit([wheel.x, floorY + 0.06, pz], [0, -1, 0], 0.2)
  const pFloor = Number.isFinite(pd) ? Math.max(floorY + 0.06 - pd, tubbed ? floorY : -Infinity) : floorY
  const pedalY = pFloor + 0.035
  for (const [dx, wide] of [[-side * 0.033, 0.018], [0, 0.022], [side * 0.032, 0.013]] as const) {
    const px = wheel.x + dx
    const tall = dx === side * 0.032 ? 0.036 : 0.024
    k.add('black', rb(wide, tall, 0.005, 0.002), [px, pedalY, pz], [-0.55, 0, 0])
    k.add('chrome', box(wide * 0.8, tall * 0.8, 0.0015), [px, pedalY, pz - 0.0028], [-0.55, 0, 0])
    if (dx !== side * 0.032) k.add('dash', box(0.005, 0.045, 0.005), [px, pedalY + 0.03, pz + 0.018], [0.4, 0, 0])
  }
  // A foot rest left of the clutch.
  k.add('black', rb(0.018, 0.04, 0.004, 0.002), [wheel.x - side * 0.068, pFloor + 0.025, pz + 0.01], [-0.7, 0, 0])

  // Console between the front seats: one of the car's own, or a new one up to the dash.
  // (Not where each seat's under a bubble of its own, with the open air between: The Tomorrow.)
  const topAt = (x: number) => 2 - hit([x, 2, driver.z], [0, -1, 0], 3)
  const bubbles = front.length >= 2 && front.every((s) => topAt(s.x) > topAt(0) + 0.06)
  if (!bubbles && (front.length >= 2 || Math.abs(driver.x) > 0.08)) {
    const gz = driver.z + 0.11
    const top0 = driver.y + 0.2
    const dc = inside([0, top0, gz], [0, -1, 0], 0.3)
    let ctop = Number.isFinite(dc) ? top0 - dc : NaN
    if (!(ctop > floorY + 0.02 && ctop < driver.y + 0.11)) {
      ctop = driver.y + 0.06
      const cz0c = driver.z - 0.06
      const cz1c = Math.min(dashZ, z1) - 0.01
      if (cz1c > cz0c + 0.05) {
        k.add('dash', rb(0.064, ctop - floorY, cz1c - cz0c, 0.01), [0, (ctop + floorY) / 2, (cz0c + cz1c) / 2])
        // Trimmed like the seats along its top, a bright line down each side.
        k.add('cabin', rb(0.05, 0.006, cz1c - cz0c - 0.02, 0.003), [0, ctop + 0.001, (cz0c + cz1c) / 2])
        for (const sd of [-1, 1]) k.add('chrome', box(0.002, 0.003, cz1c - cz0c - 0.03), [sd * 0.0325, ctop - 0.012, (cz0c + cz1c) / 2])
      }
    }
    // Gear lever: a leather boot in a trim ring, the shaft and a round knob.
    k.add('chrome', new TorusGeometry(0.016, 0.0025, 4, 16), [0, ctop + 0.002, gz], [Math.PI / 2, 0, 0])
    k.add('cabin', new ConeGeometry(0.016, 0.024, 10), [0, ctop + 0.013, gz])
    k.add('chrome', cyl(0.0035, 0.0035, 0.032, 6), [0, ctop + 0.038, gz - 0.004], [-0.15, 0, 0])
    k.add('black', new SphereGeometry(0.01, 10, 8), [0, ctop + 0.056, gz - 0.007])
    k.add('chrome', disc(0.006, 10), [0, ctop + 0.0661, gz - 0.007], [-Math.PI / 2, 0, 0])
    // Handbrake behind it, cup holders beside, and a padded armrest lid at the back.
    k.add('dash', rb(0.012, 0.012, 0.07, 0.005), [0, ctop + 0.012, gz - 0.07], [0.22, 0, 0])
    k.add('chrome', box(0.006, 0.004, 0.006), [0, ctop + 0.024, gz - 0.1])
    for (const sd of [-1, 1]) k.add('black', disc(0.0085, 12), [sd * 0.017, ctop + 0.0015, gz - 0.03], [-Math.PI / 2, 0, 0])
    k.add('cabin', rb(0.06, 0.018, 0.08, 0.007), [0, ctop + 0.014, driver.z - 0.04])
  }

  wheelsLeft()
  if (Number.isFinite(head)) tuckDash(k, [hip[0], hip[1] + Math.min(0.15, roof * 0.55), hip[2] + 0.02])
  const cab: Cabin = {
    hip,
    back: BACK_RAKE,
    wheel: [wheel.x, wheel.y, wheel.z],
    tilt: wheel.tilt ?? -0.5,
    rim: wheel.rim ?? WHEEL_R,
    pedals: [wheel.x, pedalY, pz],
    roof,
  }
  return cab
}
