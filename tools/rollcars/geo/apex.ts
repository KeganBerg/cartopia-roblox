import { BufferGeometry, CatmullRomCurve3, ExtrudeGeometry, Float32BufferAttribute, Path, Shape, TorusGeometry, Vector2, Vector3 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, bodyRing, disc, flatWell, greenhouse, interior, type ExoticHelpers } from '../exoticCars'
import { SIDES, sheet, wellX, type V3 } from './kit'
import { arch, swell, swellAt, type Swell } from './basilisk'

// What the five cars past the Zenon Paradox share (Kegan, 2027-01-02: "more cars", up to 1 in a
// quintillion): the running gear under each, and the tools their own pieces are cut with. Nothing
// here is a look: each car's body, glass and everything on it is its own.

export type P2 = [number, number]

// bodyRing with its top in shorter steps, so the hood and haunches keep their line where the fenders
// are raised to clear the tyres (tools/coachwork).
export function ring(z: number, W: number, yb: number, ysh: number, yd: number, wc: number, yc: number, soft = false): Section {
  const p = bodyRing(z, W, yb, ysh, yd, wc, yc, soft).pts, a = p[5], b = p[6], c = p[7]
  const mix = (u: Pt, v: Pt, t: number): Pt => [u[0] + (v[0] - u[0]) * t, u[1] + (v[1] - u[1]) * t]
  return { z, pts: [...p.slice(0, 6), mix(a, b, 0.5), b, mix(b, c, 0.25), mix(b, c, 0.5), mix(b, c, 0.75), c] }
}

// Body, glass house, cabin, wheel wells with the body swelling over each tyre, and a lip round each.
export function chassis(k: Kit, h: ExoticHelpers, o: {
  body: Section[]; glass: Section[]; r: number; wz: number; lip: Part
  roof: [number, number]; pillar: [number, number]; belt: [number, number]; mirror: [number, number, number]
  roofPart?: Part; seat?: [number, number]; x1?: number
  fine?: boolean // a thin round lip on the swells' edges (for cars coach leaves the fenders of as drawn)
}) {
  const { r, wz } = o, R = r + 0.026, x1 = o.x1 ?? 0.456
  const body = new Loft(o.body, 6)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)
  const glass = new Loft(o.glass, 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: o.roof, pillar: o.pillar, belt: o.belt, mirror: o.mirror, roofPart: o.roofPart })
  interior(k, h, ...(o.seat ?? [-0.1, 0.17]))
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), 'black', 0.01)
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const w: Swell = { sd, zz, cy: r, R, x0: x1 - 0.126, x1, fore: zz > 0 ? 0.05 : 0.08, aft: zz > 0 ? 0.1 : 0.05 }
    swell(k, w, o.fine)
    k.add('black', disc(r * 0.97, 32), [sd * (wellX(S, zz, R) + 0.004), r, zz], [0, (sd * Math.PI) / 2, 0])
    if (o.fine) k.add(o.lip, new TorusGeometry(R + 0.014, 0.0055, 6, 30, Math.PI * 1.04).rotateZ(-Math.PI * 0.02).rotateY(-Math.PI / 2), [sd * x1, r, zz])
    else arch(k, o.lip, sd, zz, r, r + 0.0155, x1 - 0.0025, x1 + 0.0025, 0, 0.012)
  }
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
  return { S, body, glass, R, roofY: (z: number) => glass.near(z).pts[4][1] + 0.009 }
}

// A place on the body's swell over a wheel (chassis's own, at its usual width): u how far along it from the
// front, over the top and down behind, v how far out from the body, both in the car's own measure.
export const onSwell = (sd: number, zz: number, r: number) => {
  const R = r + 0.026, w: Swell = { sd, zz, cy: r, R, x0: 0.33, x1: 0.456, fore: zz > 0 ? 0.05 : 0.08, aft: zz > 0 ? 0.1 : 0.05 }
  return (u: number, v: number, out: number): V3 => {
    const a = u / (R + 0.02), t = Math.min(1, Math.max(0, v / 0.126)), p = swellAt(w, a, t), q = 0.25 + 0.5 * t, l = Math.hypot(q, 1)
    return [p[0] + (sd * q * out) / l, p[1] + (Math.sin(a) * out) / l, p[2] + (Math.cos(a) * out) / l]
  }
}

const geoOf = (pos: number[]) => {
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  return g
}

// A point on the bend from a to c, pulled toward b.
export const bend = (a: V3, b: V3, c: V3) => (t: number): V3 => [0, 1, 2].map((i) => a[i] * (1 - t) ** 2 + 2 * b[i] * t * (1 - t) + c[i] * t * t) as V3

// A feather, blade or fin standing in the air: along `at`, as wide as w(t) toward `side`, a ridge
// down the middle of both faces. Closed all round, so it has no wrong side.
export function vane(k: Kit, part: Part, at: (t: number) => V3, side: V3, w: (t: number) => number, thick: number, n = 9) {
  const rows: V3[][] = []
  for (let i = 0; i <= n; i++) {
    const t = i / n, p = new Vector3(...at(t))
    const T = new Vector3(...at(Math.min(1, t + 0.02))).sub(new Vector3(...at(Math.max(0, t - 0.02)))).normalize()
    const s = new Vector3(...side).addScaledVector(T, -T.dot(new Vector3(...side))).normalize()
    const u = new Vector3().crossVectors(T, s), ww = Math.max(0.0006, w(t)), th = thick * Math.min(1, ww / 0.012)
    rows.push([p.clone().addScaledVector(s, -ww), p.clone().addScaledVector(u, th), p.clone().addScaledVector(s, ww), p.clone().addScaledVector(u, -th)].map((v) => v.toArray() as V3))
  }
  // (Each of its four faces is smooth along it, with a crease at the ridge and the edges.)
  for (let j = 0; j < 4; j++) {
    const pos: number[] = [], idx: number[] = []
    for (const r of rows) pos.push(...r[j], ...r[(j + 1) % 4])
    for (let i = 0; i < n; i++) idx.push(i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3)
    const g = geoOf(pos)
    g.setIndex(idx)
    g.computeVertexNormals()
    k.add(part, g.toNonIndexed())
  }
}

// A leaf or feather lying on the car: from p (in the patch's own two directions) `len` along `ang`,
// wid across, its edge down on the skin and its tip lifted. at(a, b, out): where that is on the car.
export function leaf(k: Kit, part: Part, at: (a: number, b: number, out: number) => V3, p: P2, ang: number, len: number, wid: number, out: number, lift: number, dir: V3, blunt = 0.55) {
  const c = Math.cos(ang), s = Math.sin(ang), grid: V3[][] = []
  for (let i = 0; i <= 7; i++) {
    const t = i / 7, w = wid * Math.max(0.02, Math.pow(Math.sin(Math.PI * Math.min(1, 0.12 + 0.88 * Math.pow(t, 1.25))), blunt))
    grid.push([-1, -0.74, 0, 0.74, 1].map((v) => at(p[0] + c * t * len - s * v * w, p[1] + s * t * len + c * v * w, Math.abs(v) === 1 || i === 7 ? -0.002 : (out + lift * t) * (v === 0 ? 1 : 0.72) + (v === 0 ? 0.002 : 0))))
  }
  k.add(part, sheet(grid, dir))
}

// A toothed wheel in its own x/y plane, facing +z: n teeth, `arms` spokes (0: solid).
export function cog(R: number, n: number, depth: number, arms = 5, hub = 0.26, tooth = 0.13) {
  const pts: Vector2[] = []
  for (let i = 0; i < n; i++) for (const [f, q] of [[0, 1 - tooth], [0.34, 1 - tooth], [0.46, 1], [0.84, 1]]) {
    const a = ((i + f) / n) * Math.PI * 2
    pts.push(new Vector2(Math.cos(a) * R * q, Math.sin(a) * R * q))
  }
  const sh = new Shape(pts)
  const r1 = R * (1 - tooth - 0.16), r0 = R * hub
  for (let i = 0; i < arms; i++) {
    const a0 = (i / arms) * Math.PI * 2, half = (Math.PI / arms), g1 = half - 0.055 / (r1 / R) , g0 = half - 0.055 / hub
    const hole = new Path(), q: Vector2[] = []
    for (let j = 0; j <= 5; j++) { const a = a0 - g1 + (j / 5) * 2 * g1; q.push(new Vector2(Math.cos(a) * r1, Math.sin(a) * r1)) }
    for (let j = 2; j >= 0; j--) { const a = a0 - g0 + (j / 2) * 2 * g0; q.push(new Vector2(Math.cos(a) * r0, Math.sin(a) * r0)) }
    hole.setFromPoints(q)
    sh.holes.push(hole)
  }
  return new ExtrudeGeometry(sh, { depth, bevelEnabled: false, curveSegments: 4 }).translate(0, 0, -depth / 2)
}

// A pointed gothic arch w wide and hgt tall, standing on y = 0.
export function lancet(w: number, hgt: number): P2[] {
  const s = Math.max(0.0001, hgt - w * 0.866), out: P2[] = [[-w / 2, 0], [w / 2, 0]]
  for (let i = 0; i <= 5; i++) { const a = ((i / 5) * Math.PI) / 3; out.push([-w / 2 + Math.cos(a) * w, s + Math.sin(a) * w]) }
  for (let i = 4; i >= 0; i--) { const a = ((i / 5) * Math.PI) / 3; out.push([w / 2 - Math.cos(a) * w, s + Math.sin(a) * w]) }
  return out
}

export const hoop = (r: number, t: number, seg = 40, rad = 6) => new TorusGeometry(r, t, rad, seg)
export const flip = (p: P2[], sd: number): P2[] => p.map(([x, y]) => [x * sd, y])

// A horn, tusk, rib or tentacle: round, along `at`, as thick as rad(t). Its ends are closed by going to a point
// or by being buried in the car.
export function horn(k: Kit, part: Part, at: (t: number) => V3, rad: (t: number) => number, n = 14, m = 8, squash = 1) {
  const pos: number[] = [], idx: number[] = []
  let N = new Vector3(0, 1, 0)
  for (let i = 0; i <= n; i++) {
    const t = i / n, p = new Vector3(...at(t))
    const T = new Vector3(...at(Math.min(1, t + 0.015))).sub(new Vector3(...at(Math.max(0, t - 0.015)))).normalize()
    // (Carried along from ring to ring, so it never twists.)
    if (i === 0 && Math.abs(T.y) > 0.9) N = new Vector3(0, 0, 1)
    N = N.clone().addScaledVector(T, -T.dot(N)).normalize()
    const B = new Vector3().crossVectors(T, N), r = Math.max(0.0006, rad(t))
    for (let j = 0; j <= m; j++) { const a = (j / m) * Math.PI * 2; pos.push(...p.clone().addScaledVector(N, Math.cos(a) * r * squash).addScaledVector(B, Math.sin(a) * r).toArray()) }
  }
  for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) { const a = i * (m + 1) + j, b = a + m + 1; idx.push(a, b, a + 1, a + 1, b, b + 1) }
  const g = geoOf(pos)
  g.setIndex(idx)
  g.computeVertexNormals()
  // (Whichever way round it was wound, it faces out.)
  const nr = g.getAttribute('normal'), q = Math.round(n / 2) * (m + 1)
  const c0 = new Vector3(...at(Math.round(n / 2) / n))
  if (new Vector3(nr.getX(q), nr.getY(q), nr.getZ(q)).dot(new Vector3(pos[q * 3], pos[q * 3 + 1], pos[q * 3 + 2]).sub(c0)) < 0) {
    for (let i = 0; i < idx.length; i += 3) { const w = idx[i + 1]; idx[i + 1] = idx[i + 2]; idx[i + 2] = w }
    g.setIndex(idx)
    g.computeVertexNormals()
  }
  k.add(part, g.toNonIndexed())
}

// A smooth way through any number of points.
export function through(pts: V3[]) {
  const c = new CatmullRomCurve3(pts.map((p) => new Vector3(...p)))
  return (t: number): V3 => c.getPoint(Math.min(1, Math.max(0, t))).toArray() as V3
}
