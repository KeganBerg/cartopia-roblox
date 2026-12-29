// Shared drawing helpers for the Lucky Roll cars (Roblox only). tools/rollcars/apply.mjs copies
// this folder into the web game's src/scene/rollCars/, so these files import the web game's own
// car parts (exoticCars.ts, loft.ts) and draw the same way its exotics and pack cars do. Every
// shape here is our own drawing.
import { BufferGeometry, CatmullRomCurve3, CylinderGeometry, Euler, Float32BufferAttribute, LatheGeometry, Quaternion, SphereGeometry, TorusGeometry, TubeGeometry, Vector2, Vector3 } from 'three'
import { mergeVertices } from 'three/examples/jsm/utils/BufferGeometryUtils.js'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, box, disc, flatWell } from '../exoticCars'
import { roundedBox } from '../roundedBox'
import type { ExoticHelpers } from '../exoticCars'

export type V3 = [number, number, number]
export const SIDES = [-1, 1] as const

// A rounded box's half ring at z: bottom yb, top yt, half width w, bottom corner radius rb and
// top corner radius rt (each corner drawn with one point between its ends, soft). `pinch` draws
// the top narrower than the bottom (a tumblehome). Always 8 points.
export function rr(z: number, w: number, yb: number, yt: number, rb: number, rt: number, pinch = 0): Section {
  const wt = w - pinch
  const pts: Pt[] = [
    [0, yb], [w - rb, yb], [w - rb * 0.29, yb + rb * 0.29], [w, yb + rb],
    [wt, yt - rt], [wt - rt * 0.29, yt - rt * 0.29], [wt - rt, yt], [0, yt],
  ]
  return { z, pts }
}

// A round (elliptic) half ring at z: centre height yc, half width w, half height h, 8 points.
export function oval(z: number, w: number, yc: number, h: number): Section {
  const pts: Pt[] = []
  for (let i = 0; i < 8; i++) {
    const a = -Math.PI / 2 + (i / 7) * Math.PI
    pts.push([Math.max(0, Math.cos(a) * w), yc + Math.sin(a) * h])
  }
  pts[0][0] = 0
  pts[7][0] = 0
  return { z, pts }
}

// A lofted body (paint by default) with both ends capped, and its Surface for laying parts on.
export function body(k: Kit, keys: Section[], part: Part = 'paint', sideAt = 3, topFrom = 5, steps = 5) {
  // Nose first: a loft drawn tail first comes out inside out, and Roblox hides a face's back.
  const loft = new Loft([...keys].sort((a, b) => b.z - a.z), steps)
  k.add(part, loft.geometry({ capFront: true, capBack: true }))
  return new Surface(k, loft, topFrom, sideAt)
}

// Black wheel wells with a dark lip round all four tyres, square to the car at the body side.
// Returns where each well stands (x at an axle's z), for the brakes behind it.
export function wells(k: Kit, S: Surface, wz: number, r: number, R = r * 1.16) {
  const at = (zz: number) => {
    let x = 0
    for (let i = -10; i <= 10; i++) x = Math.max(x, S.side(zz + (i / 10) * R))
    return x + 0.003
  }
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, at(zz))
  return at
}

// Brakes behind the wheels: tucked just inside the black well (a number: the wheel's x, for a
// car with no wells), so the rotor never lies in the well's plane.
export function brakes(k: Kit, h: ExoticHelpers, x: number | ((z: number) => number), wz: number, r: number) {
  h.brakes(k, typeof x === 'number' ? x - 0.02 : (z) => x(z) - 0.025, wz, r, 0.14)
}

// Two seats, a dash with a lit screen and a steering wheel.
export function cabin(k: Kit, h: ExoticHelpers, o: { seatY: number; seatZ: number; dashZ: number; dashY: number; x?: number; w?: number; back?: number; seats?: 1 | 2 }) {
  const x = o.x ?? 0.13
  const xs = o.seats === 1 ? [0] : [-x, x]
  for (const sx of xs) h.seat(k, sx, o.seatY, o.seatZ, o.w ?? 0.15, o.back ?? 0.15)
  k.add('dash', rbox(o.seats === 1 ? 0.24 : 0.5, 0.05, 0.09, 0.02), [0, o.dashY, o.dashZ])
  k.add('display', box(0.06, 0.035, 0.004), [0, o.dashY + 0.02, o.dashZ - 0.05], [-0.4, 0, 0])
  h.steering(k, o.seats === 1 ? 0 : x, o.dashY + 0.02, o.dashZ - 0.1)
}

// A round lamp facing forward (dir 1) or back (dir -1): a black bucket, a chrome ring and the lens.
export function roundLamp(k: Kit, x: number, y: number, z: number, r: number, dir: 1 | -1, lens: Part = 'lamp') {
  const turn: V3 = [Math.PI / 2, 0, 0]
  k.add('black', new CylinderGeometry(r * 1.12, r * 1.12, 0.012, 16), [x, y, z - dir * 0.004], turn)
  k.add('chrome', new TorusGeometry(r * 1.02, r * 0.14, 5, 16), [x, y, z + dir * 0.004])
  k.add(lens, disc(r * 0.92, 16), [x, y, z + dir * 0.006], [0, dir < 0 ? Math.PI : 0, 0])
}

// A flat lamp (a slab of lens) facing forward or back.
export function slot(k: Kit, part: Part, x: number, y: number, z: number, w: number, h: number, dir: 1 | -1) {
  k.add(part, box(w, h, 0.006), [x, y, z + dir * 0.003])
}

// A pipe tip pointing back at (x, y, z).
export function pipe(k: Kit, x: number, y: number, z: number, r: number, l = 0.05) {
  k.add('chrome', new CylinderGeometry(r, r, l, 14), [x, y, z], [Math.PI / 2, 0, 0])
  k.add('black', disc(r * 0.78, 14), [x, y, z - l / 2 - 0.0005], [0, Math.PI, 0])
}

// A half dome of glass (a bubble canopy) at (x, y, z) with radii sc.
export function dome(k: Kit, p: V3, sc: V3, part: Part = 'glass') {
  k.add(part, new SphereGeometry(1, 18, 9, 0, Math.PI * 2, 0, Math.PI / 2), p, [0, 0, 0], sc)
}

// A plate on the back at height y.
export function plate(k: Kit, y: number, z: number) {
  k.add('black', box(0.12, 0.05, 0.004), [0, y, z - 0.002])
  k.add('chrome', box(0.11, 0.04, 0.004), [0, y, z - 0.004])
}

export { Loft, Surface }

// Racing stripes (drawn only when the player paints them on): two bands lying along the top
// surface from z0 back to z1, `gap` apart, in short pieces so they follow its curve.
export function stripes(k: Kit, S: Surface, z0: number, z1: number, gap = 0.05, w = 0.045, n = 8) {
  const seg = (z0 - z1) / n
  for (let i = 0; i < n; i++) {
    const z = z0 - seg * (i + 0.5)
    for (const sd of SIDES) S.top('stripe', box(w, seg + 0.002, 0.004), sd * gap, z, 0.004)
  }
}

// A sheet through a grid of world points (rows of the same count), each triangle turned so
// it faces out toward dir, shaded smooth.
export function sheet(grid: V3[][], dir: V3) {
  const pos: number[] = []
  const tri = (a: V3, b: V3, c: V3) => {
    const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2]
    const vx = c[0] - a[0], vy = c[1] - a[1], vz = c[2] - a[2]
    const d = (uy * vz - uz * vy) * dir[0] + (uz * vx - ux * vz) * dir[1] + (ux * vy - uy * vx) * dir[2]
    pos.push(...a, ...(d < 0 ? [...c, ...b] : [...b, ...c]))
  }
  for (let i = 0; i + 1 < grid.length; i++) for (let j = 0; j + 1 < grid[i].length; j++) {
    tri(grid[i][j], grid[i][j + 1], grid[i + 1][j + 1])
    tri(grid[i][j], grid[i + 1][j + 1], grid[i + 1][j])
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  const m = mergeVertices(g)
  g.dispose()
  m.computeVertexNormals()
  return m
}

// A patch lying on the body's top, following it: a four-cornered outline in (x, z), sampled
// n by n and lifted `out` above the surface.
export function decal(S: Surface, c: [number, number][], out: number, n = 6) {
  const grid: V3[][] = []
  for (let i = 0; i <= n; i++) {
    const u = i / n
    const row: V3[] = []
    for (let j = 0; j <= n; j++) {
      const v = j / n
      const x = (c[0][0] * (1 - v) + c[1][0] * v) * (1 - u) + (c[3][0] * (1 - v) + c[2][0] * v) * u
      const z = (c[0][1] * (1 - v) + c[1][1] * v) * (1 - u) + (c[3][1] * (1 - v) + c[2][1] * v) * u
      row.push([x, S.y(x, z) + out, z])
    }
    grid.push(row)
  }
  return sheet(grid, [0, 1, 0])
}

// A long band lying along the top from z0 back to z1, centred at x, w wide, in n pieces
// (the racing stripe painted down a car).
export function band(k: Kit, S: Surface, part: Part, x: number, w: number, z0: number, z1: number, n = 6, out = 0.003) {
  for (let i = 0; i < n; i++) {
    const a = z0 + ((z1 - z0) * i) / n, b = z0 + ((z1 - z0) * (i + 1)) / n
    k.add(part, decal(S, [[x - w / 2, a], [x + w / 2, a], [x + w / 2, b], [x - w / 2, b]], out, 3))
  }
}

// A straight member from a to b: a box t by d across.
export function beam(k: Kit, part: Part, a: V3, b: V3, t: number, d = t) {
  const v = new Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2])
  const e = new Euler().setFromQuaternion(new Quaternion().setFromUnitVectors(new Vector3(0, 1, 0), v.clone().normalize()))
  k.add(part, box(t, v.length(), d), [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], [e.x, e.y, e.z])
}

// A bent pipe through the given points.
export function tube(k: Kit, part: Part, pts: V3[], r: number, seg = 16, rad = 8) {
  k.add(part, new TubeGeometry(new CatmullRomCurve3(pts.map((p) => new Vector3(...p))), seg, r, rad, false))
}

// A round lamp in a chrome bucket facing forward (dir 1) or back (dir -1), with a reflector
// ring and a bulb cap behind the lens.
export function lampPod(k: Kit, x: number, y: number, z: number, r: number, dir: 1 | -1, part: Part = 'lamp') {
  const prof = [[0.001, -r * 1.1], [r * 0.45, -r * 1.04], [r * 0.8, -r * 0.77], [r * 0.97, -r * 0.38], [r, -r * 0.1], [r, 0]].map(([a, b]) => new Vector2(a, b))
  const g = new LatheGeometry(prof, 18)
  g.rotateX((dir * Math.PI) / 2)
  k.add('chrome', g, [x, y, z])
  const ry = dir < 0 ? Math.PI : 0
  k.add(part, disc(r * 0.86, 18), [x, y, z + dir * 0.002], [0, ry, 0])
  k.add('chrome', new TorusGeometry(r * 0.48, r * 0.06, 3, 16), [x, y, z + dir * 0.004])
  k.add('black', disc(r * 0.2, 10), [x, y, z + dir * 0.0045], [0, ry, 0])
  k.add('chrome', new TorusGeometry(r * 0.94, r * 0.11, 4, 18), [x, y, z + dir * 0.001])
}

// A painted roof over a glass loft (narrower than the glass, so the side windows show), black
// pillars down the windscreen's sides and a black belt under the side glass: the web game's
// greenhouse() without its door mirrors, for cars that carry their own. Ranges are
// [front z, back z].
export function canopy(k: Kit, h: ExoticHelpers, glass: Loft, o: { roof: [number, number]; pillar: [number, number]; belt: [number, number]; roofPart?: Part; inset?: number }) {
  const roofKeys: Section[] = []
  const n = 8
  const i0 = o.inset ?? 0.012
  for (let i = 0; i <= n; i++) {
    const z = o.roof[0] + ((o.roof[1] - o.roof[0]) * i) / n
    const p = glass.near(z).pts
    const wr = p[2][0]
    const yt = p[4][1]
    // (Its ends stand just clear of the glass's own, or the two flicker.)
    roofKeys.push({ z: z + (i === 0 ? 0.004 : i === n ? -0.004 : 0), pts: [[0, yt - 0.01], [wr - i0, yt - 0.01, true], [wr - i0, yt + 0.002, true], [wr - i0 - 0.016, yt + 0.008, true], [0, yt + 0.009]] })
  }
  k.add(o.roofPart ?? 'paint', new Loft(roofKeys, 4).geometry({ capFront: true, capBack: true }))
  const line = (part: Part, sd: number, [z0, z1]: [number, number], at: (p: Pt[], z: number) => V3, t: number) => {
    let prev: V3 | null = null
    for (let i = 0; i <= 6; i++) {
      const z = z0 + ((z1 - z0) * i) / 6
      const v = at(glass.near(z).pts, z)
      v[0] *= sd
      if (prev) h.bar(k, part, prev, v, t)
      prev = v
    }
  }
  for (const sd of SIDES) {
    line('black', sd, o.pillar, (p, z) => [p[2][0] + 0.002, p[2][1] + 0.004, z], 0.016)
    line('black', sd, o.belt, (p, z) => [p[1][0] + 0.004, p[1][1] + 0.008, z], 0.012)
  }
}

// A cabin's back pillar in the body's paint: the side of the glass house between za and zb, belt to roof.
export function quarter(k: Kit, glass: Loft, za: number, zb: number, part: Part = 'paint') {
  const rows = Array.from({ length: 13 }, (_, i) => {
    const z = za + ((zb - za) * i) / 12, p = glass.near(z).pts
    return [0, 0.5, 1].map((t): V3 => [p[1][0] + (p[2][0] - p[1][0]) * t + 0.005, p[1][1] - 0.004 + (p[2][1] + 0.012 - p[1][1]) * t, z])
  })
  for (const sd of SIDES) {
    const idx: number[] = []
    for (let i = 0; i < 12; i++) for (let j = 0; j < 2; j++) {
      const a = i * 3 + j, b = a + 3, c = b + 1, d = a + 1
      idx.push(...(sd > 0 ? [a, b, c, a, c, d] : [a, c, b, a, d, c]))
    }
    const g = new BufferGeometry()
    g.setAttribute('position', new Float32BufferAttribute(rows.flat().flatMap((v) => [v[0] * sd, v[1], v[2]]), 3))
    g.setAttribute('uv', new Float32BufferAttribute(new Array(rows.length * 6).fill(0), 2))
    g.setIndex(idx)
    g.computeVertexNormals()
    k.add(part, g.toNonIndexed())
  }
}

// A badge lying on a quarter() panel at (y, z), leaning in with it, `out` proud of the glass line.
export function onQuarter(k: Kit, glass: Loft, part: Part, g: BufferGeometry, sd: number, z: number, y: number, out: number) {
  const p = glass.near(z).pts, dx = p[2][0] - p[1][0], dy = p[2][1] - p[1][1]
  g.rotateX(Math.atan2(dx, dy)).rotateY((sd * Math.PI) / 2).translate(sd * (p[1][0] + (dx * (y - p[1][1])) / dy + 0.005 + out), y, z)
  k.add(part, g)
}

// How far out a body's side stands at height y.
export function flankX(body: Loft, z: number, y: number) {
  const p = body.near(z).pts
  let x = 0
  for (let i = 0; i + 1 < p.length; i++) {
    const [a, b] = [p[i], p[i + 1]]
    if ((a[1] - y) * (b[1] - y) > 0 || a[1] === b[1]) continue
    x = Math.max(x, a[0] + ((b[0] - a[0]) * (y - a[1])) / (b[1] - a[1]))
  }
  return x
}

// A plate laid on a body's side, following its curve, `out` proud of it.
export function sidePlate(k: Kit, body: Loft, part: Part, sd: number, z0: number, z1: number, y0: number, y1: number, out: number) {
  const nz = 10, ny = 4, pos: number[] = [], idx: number[] = []
  for (let i = 0; i <= nz; i++) for (let j = 0; j <= ny; j++) {
    const z = z0 + ((z1 - z0) * i) / nz, y = y0 + ((y1 - y0) * j) / ny
    const edge = i === 0 || i === nz || j === 0 || j === ny
    pos.push(sd * (flankX(body, z, y) + (edge ? -0.002 : out)), y, z)
  }
  for (let i = 0; i < nz; i++) for (let j = 0; j < ny; j++) {
    const a = i * (ny + 1) + j, b = a + ny + 1, c = b + 1, d = a + 1
    idx.push(...(sd > 0 === z1 < z0 ? [a, b, c, a, c, d] : [a, c, b, a, d, c]))
  }
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  g.setIndex(idx)
  g.computeVertexNormals()
  k.add(part, g.toNonIndexed())
}

// The black well behind a tyre stands just clear of the widest point of the side round it.
export function wellX(S: Surface, zz: number, R: number) {
  let x = 0
  for (let i = -10; i <= 10; i++) x = Math.max(x, S.side(zz + (i / 10) * R))
  return x + 0.003
}


// A rounded box with one bevel segment: these cars carry hundreds of small trim parts, and the
// web game's two-segment rbox would put them over the phone's triangle budget.
export const rbox = (w: number, h: number, d: number, r: number) => roundedBox(w, h, d, 1, Math.min(r, w / 2 - 0.001, h / 2 - 0.001, d / 2 - 0.001))
