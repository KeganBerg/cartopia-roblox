import { BufferGeometry, ConeGeometry, CylinderGeometry, ExtrudeGeometry, Float32BufferAttribute, Shape, TorusGeometry, Vector2 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft, type Pt, type Section } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, decal, flankX, sheet, tube, wellX, type V3 } from './kit'
import { arch, swell, type Swell } from './basilisk'

// Caldera: the prize cast in Iggy Vance's forge under Mount Ember on Mango Key (Roblox only, Kegan's
// approved plan 2026-12-29). A very low wedge of a supercar poured in one piece and quenched in the
// sea: volcanic glass, knapped into facets, still molten in the cracks between them. The engine sits
// in a crater of its own behind the cabin with a lake of lava in it, the headlamps are lava tubes,
// blades of glass stand up for tail fins and hang down for a diffuser, and one long crack runs right
// across the tail. Our own drawing; a caldera is the bowl left when a volcano falls in on itself.

export const CALDERA = { len: 1.56, wid: 0.88, wheel: 0.152 }

// Molten rock: 'ember' is a fixed lit orange (tools/rollcars/apply.mjs), 'amber' the hotter heart of it.
const HOT = 'ember' as Part
const WHITE = 'amber' as const

const hash = (a: number, b: number) => {
  const s = Math.sin(a * 127.1 + b * 311.7) * 43758.5453
  return s - Math.floor(s)
}

type P2 = [number, number]
// The part of polygon p on the near side of the line halfway to another seed, `gap` short of it.
function clip(p: P2[], a: P2, b: P2, gap: number): P2[] {
  const nx = b[0] - a[0], ny = b[1] - a[1], l = Math.hypot(nx, ny) || 1
  const c = ((a[0] + b[0]) / 2) * (nx / l) + ((a[1] + b[1]) / 2) * (ny / l) - gap
  const d = (q: P2) => q[0] * (nx / l) + q[1] * (ny / l) - c
  const out: P2[] = []
  p.forEach((q, i) => {
    const r = p[(i + 1) % p.length], dq = d(q), dr = d(r)
    if (dq <= 0) out.push(q)
    if (dq * dr < 0) { const t = dq / (dq - dr); out.push([q[0] + (r[0] - q[0]) * t, q[1] + (r[1] - q[1]) * t]) }
  })
  return out
}

// Plates of knapped glass over a patch: the outline (in the patch's own two directions) broken into
// cells round jittered seeds, each a low many-sided point with its peak off centre, cracks between.
// at(a, b, out): where that is on the car; dir: which way it faces.
function plates(pos: number[], line: P2[], nu: number, nv: number, seed: number, gap: number, rise: number, at: (a: number, b: number, out: number) => V3, dir: V3) {
  const xs = line.map((q) => q[0]), ys = line.map((q) => q[1])
  const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys)
  const du = (x1 - x0) / nu, dv = (y1 - y0) / nv
  const seeds: P2[] = []
  for (let i = -1; i <= nu; i++) for (let j = -1; j <= nv; j++) seeds.push([x0 + (i + 0.5 + (hash(i + seed, j) - 0.5) * 0.85 + (j % 2 ? 0.25 : -0.25)) * du, y0 + (j + 0.5 + (hash(j, i + seed + 40) - 0.5) * 0.8) * dv])
  const tri = (a: V3, b: V3, c: V3) => {
    const u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], v = [c[0] - a[0], c[1] - a[1], c[2] - a[2]]
    const d = (u[1] * v[2] - u[2] * v[1]) * dir[0] + (u[2] * v[0] - u[0] * v[2]) * dir[1] + (u[0] * v[1] - u[1] * v[0]) * dir[2]
    pos.push(...a, ...(d < 0 ? [...c, ...b] : [...b, ...c]))
  }
  seeds.forEach((s, n) => {
    let cell = line
    for (const o of seeds) if (o !== s && Math.hypot(o[0] - s[0], o[1] - s[1]) < 3 * Math.max(du, dv)) cell = clip(cell, s, o, gap)
    if (cell.length < 3) return
    let area = 0
    cell.forEach((q, i) => { const r = cell[(i + 1) % cell.length]; area += q[0] * r[1] - r[0] * q[1] })
    if (Math.abs(area) < du * dv * 0.12) return
    const cx = cell.reduce((t, q) => t + q[0], 0) / cell.length, cy = cell.reduce((t, q) => t + q[1], 0) / cell.length
    // (A flat inside its bevel, tipped a little: a flake struck off.)
    const tx = (hash(n, seed) - 0.5) * 0.9, ty = (hash(seed, n) - 0.5) * 0.9
    const inner = cell.map(([x, y]) => [cx + (x - cx) * 0.66, cy + (y - cy) * 0.66] as P2)
    const up = ([x, y]: P2) => rise * (1 + tx * ((x - cx) / du) + ty * ((y - cy) / dv))
    const I = inner.map((q) => at(q[0], q[1], up(q))), O = cell.map((q) => at(q[0], q[1], 0.0012))
    const mid = at(cx, cy, rise * 1.12)
    cell.forEach((_, i) => {
      const j = (i + 1) % cell.length
      tri(O[i], O[j], I[j]); tri(O[i], I[j], I[i]); tri(I[i], I[j], mid)
    })
  })
}
function glassOf(k: Kit, draw: (pos: number[]) => void) {
  const pos: number[] = []
  draw(pos)
  const g = new BufferGeometry()
  g.setAttribute('position', new Float32BufferAttribute(pos, 3))
  g.setAttribute('uv', new Float32BufferAttribute(new Array((pos.length / 3) * 2).fill(0), 2))
  g.computeVertexNormals()
  k.add('paint', g)
}

// A blade of glass: its outline (z, y) cut from a plate t thick, ground to an edge both sides.
function blade(k: Kit, part: Part, line: P2[], t: number, p: V3, lean: V3 = [0, 0, 0]) {
  const g = new ExtrudeGeometry(new Shape(line.map(([z, y]) => new Vector2(z, y))), { depth: t * 0.2, bevelEnabled: true, bevelThickness: t * 0.4, bevelSize: t * 0.9, bevelOffset: -t * 0.9, bevelSegments: 1, steps: 1 })
  k.add(part, g.translate(0, 0, -t * 0.1).rotateY(-Math.PI / 2), p, lean)
}

// bodyRing with its top in shorter steps, so the hood and haunches keep their line where the fenders
// are raised to clear the tyres (tools/coachwork).
function ring(z: number, W: number, yb: number, ysh: number, yd: number, wc: number, yc: number): Section {
  const s = bodyRing(z, W, yb, ysh, yd, wc, yc)
  const p = s.pts, a = p[5], b = p[6], c = p[7]
  const mix = (u: Pt, v: Pt, t: number): Pt => [u[0] + (v[0] - u[0]) * t, u[1] + (v[1] - u[1]) * t]
  return { z, pts: [...p.slice(0, 6), mix(a, b, 0.5), b, mix(b, c, 0.25), mix(b, c, 0.5), mix(b, c, 0.75), c] }
}

export function calderaGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = CALDERA.wheel
  const wz = CALDERA.len * 0.33
  const fz = 0.77
  const tz = -0.765

  // Body: a wedge. A thin wide nose, a hard shoulder rising all the way back, a pinched waist and
  // broad haunches.
  const body = new Loft([
    ring(fz, 0.24, 0.088, 0.116, 0.126, 0.16, 0.128),
    ring(0.72, 0.33, 0.08, 0.142, 0.158, 0.19, 0.152),
    ring(0.63, 0.41, 0.074, 0.206, 0.23, 0.22, 0.18),
    ring(0.5, 0.43, 0.07, 0.268, 0.3, 0.24, 0.212),
    ring(0.36, 0.415, 0.07, 0.262, 0.292, 0.25, 0.236),
    ring(0.18, 0.378, 0.07, 0.24, 0.264, 0.27, 0.252),
    ring(0.0, 0.366, 0.07, 0.246, 0.272, 0.28, 0.262),
    ring(-0.16, 0.386, 0.07, 0.266, 0.296, 0.28, 0.274),
    ring(-0.34, 0.43, 0.07, 0.292, 0.326, 0.28, 0.288),
    ring(-0.5, 0.444, 0.074, 0.306, 0.34, 0.27, 0.294),
    ring(-0.64, 0.42, 0.088, 0.302, 0.332, 0.26, 0.292),
    ring(tz, 0.375, 0.122, 0.288, 0.312, 0.24, 0.284),
  ], 6)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)
  const top = (a: number, b: number, out: number): V3 => [a, S.y(a, b) + out, b]
  const side = (sd: number) => (a: number, b: number, out: number): V3 => [sd * (flankX(body, a, b) + out), b, a]

  // Cabin: a low visor of glass under a faceted roof.
  const glass = new Loft([
    glassRing(0.36, 0.2, 0.232, 0.16, 0.242),
    glassRing(0.22, 0.262, 0.244, 0.196, 0.33),
    glassRing(0.08, 0.28, 0.25, 0.196, 0.384),
    glassRing(-0.06, 0.282, 0.256, 0.19, 0.396),
    glassRing(-0.2, 0.262, 0.268, 0.17, 0.376),
    glassRing(-0.3, 0.226, 0.276, 0.14, 0.334),
  ], 4)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.075, -0.29], pillar: [0.34, 0.06], belt: [0.33, -0.28], mirror: [0.215, 0.285, 0.262] })
  interior(k, h, -0.1, 0.17)
  const roofY = (z: number) => glass.near(z).pts[4][1] + 0.009
  // (Its roof flaked like the rest, with a crack down it.)
  {
    const a = 0.055, b = -0.27
    const wide = (z: number) => glass.near(z).pts[2][0] - 0.03
    k.add(HOT, sheet(Array.from({ length: 9 }, (_, i) => { const z = a + ((b - a) * i) / 8; return [-1, 0, 1].map((q) => [q * wide(z) * 0.96, roofY(z) + 0.0016, z] as V3) }), [0, 1, 0]))
    glassOf(k, (pos) => plates(pos, [[-wide(a), a], [wide(a), a], [wide(b), b], [-wide(b), b]], 3, 3, 5, 0.0026, 0.008, (x, z, out) => [x, roofY(z) + 0.0018 + out, z], [0, 1, 0]))
  }

  // Wheels: wells, the body swelling over each tyre, a line of heat round the lip.
  const R = 0.178
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R), 'black', 0.01)
  for (const sd of SIDES) for (const zz of [wz, -wz]) {
    const w: Swell = { sd, zz, cy: r, R, x0: 0.33, x1: 0.456, fore: zz > 0 ? 0.05 : 0.08, aft: zz > 0 ? 0.1 : 0.05 }
    swell(k, w)
    k.add('black', disc(r * 0.97, 32), [sd * (wellX(S, zz, R) + 0.004), r, zz], [0, (sd * Math.PI) / 2, 0])
    arch(k, HOT, sd, zz, r, 0.1675, 0.4535, 0.4585, 0, 0.012)
  }

  if (!fit.hood) {
    // The hood: plates of glass with the melt showing between them.
    const line: P2[] = [[-0.155, 0.735], [0.155, 0.735], [0.235, 0.62], [0.232, 0.41], [-0.232, 0.41], [-0.235, 0.62]]
    k.add(HOT, decal(S, [[-0.15, 0.73], [0.15, 0.73], [0.23, 0.615], [-0.23, 0.615]], 0.0022, 16))
    k.add(HOT, decal(S, [[-0.23, 0.617], [0.23, 0.617], [0.228, 0.414], [-0.228, 0.414]], 0.0022, 20))
    glassOf(k, (pos) => plates(pos, line, 5, 4, 11, 0.0036, 0.0115, (a, b, out) => top(a, b, out + 0.0024), [0, 1, 0]))
  }

  for (const sd of SIDES) {
    // The flank between the wheels, cracked right along.
    const f: P2[] = [[0.285, 0.112], [0.3, 0.226], [0.1, 0.228], [-0.12, 0.244], [-0.285, 0.262], [-0.285, 0.112]]
    const back: V3[][] = []
    for (let i = 0; i <= 14; i++) {
      const z = 0.286 - (i / 14) * 0.566
      const hi = z > 0 ? 0.226 : 0.226 - z * 0.12
      back.push([0.114, 0.15, 0.19, hi - 0.002].map((y) => side(sd)(z, y, 0.0008)))
    }
    k.add(HOT, sheet(back, [sd, 0, 0]))
    glassOf(k, (pos) => plates(pos, f, 7, 2, sd > 0 ? 33 : 38, 0.0034, 0.011, (a, b, out) => side(sd)(a, b, out + 0.001), [sd, 0, 0]))
    // The door's shut lines, and a handle knapped out of the glass.
    k.add('chrome', rbox(0.009, 0.009, 0.046, 0.003), [sd * (S.side(-0.075) + 0.013), 0.226, -0.075])

    // An intake behind the door: a mouth of rock with heat at the back of it.
    const iz = -0.262, iy = 0.2
    k.add('black', poly([[-0.05, -0.05], [0.045, -0.032], [0.052, 0.046], [-0.03, 0.036]]), [sd * (flankX(body, iz, iy) + 0.0135), iy, iz], [0, (sd * Math.PI) / 2, 0])
    k.add(HOT, poly([[-0.034, -0.03], [0.03, -0.018], [0.034, 0.026], [-0.018, 0.02]]), [sd * (flankX(body, iz, iy) + 0.0142), iy, iz], [0, (sd * Math.PI) / 2, 0])
    for (let i = 0; i < 4; i++) k.add('paint', box(0.013, 0.082 - i * 0.004, 0.008), [sd * (flankX(body, iz, iy) + 0.017), iy, iz + 0.036 - i * 0.024], [0, 0, 0])

    if (!fit.kit) {
      // The sill: a long shard lying on its edge.
      k.add('black', rbox(0.04, 0.026, 0.58, 0.008), [sd * (S.side(0) + 0.002), 0.08, 0])
      const edge: V3[] = [], lip: V3[] = [], foot: V3[] = []
      for (let i = 0; i <= 8; i++) {
        const z = 0.29 - (i / 8) * 0.58
        const out = 0.017 + (i % 2 ? 0.005 : 0) + 0.004 * (i / 8)
        edge.push([sd * (S.side(z) + 0.001), 0.106, z]); lip.push([sd * (S.side(z) + out), 0.082, z]); foot.push([sd * (S.side(z) + 0.006), 0.066, z])
      }
      k.add('black', sheet([edge, lip], [sd, 1, 0]).toNonIndexed())
      k.add('black', sheet([lip, foot], [sd, -1, 0]))
      tube(k, HOT, edge.map(([x, y, z]) => [x + sd * 0.002, y + 0.0015, z] as V3), 0.0036, 20, 5)
    }

    // Headlamps: a lava tube each side, a deep slot with three white-hot drops in it, under a brow.
    const hx = 0.262, hz = 0.655, turn = sd * -0.52
    S.top('black', poly([[-0.052, -0.082], [0.036, -0.09], [0.05, 0.03], [0.004, 0.088], [-0.036, 0.074]]), sd * hx, hz, 0.0035, turn)
    S.top(HOT, poly([[-0.042, -0.07], [0.027, -0.077], [0.039, 0.025], [0.001, 0.074], [-0.029, 0.062]]), sd * hx, hz, 0.0048, turn)
    S.top('black', poly([[-0.036, -0.063], [0.021, -0.069], [0.032, 0.022], [0, 0.066], [-0.024, 0.055]]), sd * hx, hz, 0.0062, turn)
    for (const [dx, dz, rad] of [[0.006, 0.034, 0.0165], [0.001, -0.004, 0.0145], [-0.008, -0.038, 0.012]]) {
      const c = Math.cos(turn), s = Math.sin(turn)
      const x = sd * hx + dx * c + dz * s, z = hz - dx * s + dz * c
      S.top('chrome', disc(rad * 1.25, 16), x, z, 0.0078, 0)
      S.top('lamp', disc(rad, 16), x, z, 0.0092, 0)
    }
    const brow: P2[] = [[0.168, 0.742], [0.198, 0.692], [0.226, 0.64], [0.262, 0.592], [0.312, 0.553]]
    k.add('paint', sheet(brow.map(([x, z], i) => {
      const up = 0.006 + 0.02 * Math.sin((Math.PI * (i + 0.6)) / 5)
      return [[-0.02, -0.001], [0, up], [0.021, -0.001]].map(([q, y]) => [sd * (x + q * 0.8), S.y(x + q * 0.8, z + q * 0.6) + y, z + q * 0.6] as V3)
    }), [0, 1, 0]).toNonIndexed())

    // Two fangs of glass in the nose, a hot seam behind them.
    blade(k, 'paint', [[0.095, 0.006], [0.02, 0.036], [-0.09, 0.034], [-0.09, -0.02], [0.03, -0.016]], 0.02, [sd * 0.262, 0.098, 0.742], [0, sd * -0.2, 0])
    k.add('black', poly([[0.05, 0.086], [0.2, 0.086], [0.222, 0.112], [0.058, 0.118]].map(([x, y]) => [sd * x, y] as P2)), [0, 0, fz + 0.0025], sd > 0 ? [0, 0, 0] : [0, 0, 0])
    tube(k, HOT, ([[0.054, 0.0885], [0.12, 0.094], [0.16, 0.0885], [0.208, 0.094]] as P2[]).map(([x, y]) => [sd * x, y, fz + 0.004] as V3), 0.0042, 12, 5)
  }
  // The keel between them, coming to a point, and a splitter struck from one flake.
  blade(k, 'paint', [[0.055, 0.004], [-0.03, 0.05], [-0.12, 0.052], [-0.1, -0.02], [0.01, -0.02]], 0.036, [0, 0.096, 0.768])
  if (!fit.kit) {
    const edge: P2[] = [[0, 0.842], [0.07, 0.808], [0.15, 0.826], [0.225, 0.796], [0.3, 0.8], [0.352, 0.742], [0.385, 0.68]]
    const whole = [...edge.slice(1).reverse().map(([x, z]) => [-x, z] as P2), ...edge]
    k.add('black', new ExtrudeGeometry(new Shape([...whole, [0.36, 0.62] as P2, [-0.36, 0.62] as P2].map(([x, z]) => new Vector2(x, z))), { depth: 0.012, bevelEnabled: false }).rotateX(Math.PI / 2), [0, 0.079, 0])
    for (let i = 0; i + 1 < whole.length; i++) {
      const [a, b] = [whole[i], whole[i + 1]]
      tube(k, HOT, [[a[0], 0.0735, a[1] + 0.001], [(a[0] + b[0]) / 2, 0.0735, (a[1] + b[1]) / 2 + 0.001], [b[0], 0.0735, b[1] + 0.001]], 0.0034, 3, 5)
    }
  }

  // The mountain: the engine deck heaped up into a broken cone right behind the cabin, a lake of lava in
  // its crater, spilling over the rim and down toward the tail.
  const cz = -0.525, cr = 0.108, up = 0.098
  const cy = S.y(0, cz)
  // Round it by angle, t from its rim (0) down to its foot (1).
  const cone = (a: number, t: number, out: number): V3 => {
    const jag = 0.014 * (hash(Math.round(a * 4), 3) - 0.5) * Math.max(0, 1 - t)
    const rx = cr * 1.06 + (0.292 - cr * 1.06) * t, rz = cr * 1.2 + (0.222 - cr * 1.2) * t
    const x = Math.cos(a) * (rx + out), z = cz + Math.sin(a) * (rz + out)
    const base = S.y(x, z)
    return [x, Math.max(base + 0.0005, base + (cy + up - base) * Math.pow(Math.max(0, 1 - t), 1.45) + jag + out * 0.8), z]
  }
  const N = 44
  k.add('black', sheet(Array.from({ length: N + 1 }, (_, i) => Array.from({ length: 9 }, (_, j) => cone((i / N) * Math.PI * 2, j / 8, -0.004))), [0, 1, 0]))
  k.add(HOT, sheet(Array.from({ length: N + 1 }, (_, i) => Array.from({ length: 9 }, (_, j) => cone((i / N) * Math.PI * 2, 0.04 + (j / 8) * 0.9, 0.001))), [0, 1, 0]))
  glassOf(k, (pos) => {
    // (A side at a time, so every plate faces out of the slope it's on.)
    for (let q = 0; q < 6; q++) {
      const a0 = (q / 6) * Math.PI * 2, a1 = a0 + Math.PI / 3, m = (a0 + a1) / 2
      plates(pos, [[a0, 0], [a1, 0], [a1, 1], [a0, 1]], 3, 3, 60 + q * 7, 0.021, 0.0125, (a, t, out) => cone(a, t, out + 0.0025), [Math.cos(m), 1.1, Math.sin(m)])
    }
  })
  k.add('black', new CylinderGeometry(cr * 1.02, cr * 0.9, 0.05, 26, 1, true).scale(-1, 1, 1), [0, cy + up - 0.024, cz], [0, 0, 0], [1, 1, 1.14])
  const ly = cy + up - 0.03
  k.add(HOT, disc(cr * 0.98, 30), [0, ly, cz], [-Math.PI / 2, 0, 0], [1, 1.14, 1])
  // (Brighter where it's welling up, with plates of crust adrift on it.)
  for (const [x, z, s] of [[0.012, 0.012, 0.045], [-0.052, -0.055, 0.026], [0.05, -0.062, 0.022], [-0.045, 0.066, 0.024]]) k.add(WHITE, disc(s, 14), [x, ly + 0.0012, cz + z], [-Math.PI / 2, 0, 0.4], [1.15, 0.85, 1])
  for (let i = 0; i < 9; i++) {
    const a = i * 2.4, d = cr * (0.42 + 0.44 * hash(i, 3))
    k.add('black', new CylinderGeometry(0.009 + 0.011 * hash(i, 5), 0.012 + 0.011 * hash(i, 5), 0.007, 5), [Math.cos(a) * d, ly + 0.0025, cz + Math.sin(a) * d * 1.14], [0, a, 0])
  }
  // Four throttle stacks standing up out of it.
  for (const x of SIDES) for (const z of [0.04, -0.042]) {
    k.add('chrome', new CylinderGeometry(0.0195, 0.0135, 0.062, 16, 1, true), [x * 0.038, ly + 0.03, cz + z])
    k.add('black', new CylinderGeometry(0.018, 0.0125, 0.061, 16, 1, true).scale(-1, 1, 1), [x * 0.038, ly + 0.03, cz + z])
    k.add('chrome', new TorusGeometry(0.0197, 0.0026, 6, 18), [x * 0.038, ly + 0.061, cz + z], [Math.PI / 2, 0, 0])
    k.add(HOT, disc(0.0155, 14), [x * 0.038, ly + 0.046, cz + z], [-Math.PI / 2, 0, 0])
  }
  // Broken glass standing along the rim, gone where it spills.
  const spills = [Math.PI * 1.5 - 0.42, Math.PI * 1.5 + 0.5, 0.16, Math.PI - 0.12]
  for (let i = 0; i < 19; i++) {
    const a = (i / 19) * Math.PI * 2 + 0.1
    if (spills.some((q) => Math.abs(((a - q + Math.PI * 3) % (Math.PI * 2)) - Math.PI) < 0.17)) continue
    const c = Math.cos(a), s = Math.sin(a), tall = 0.034 + 0.022 * hash(i, 8)
    const g = new ConeGeometry(0.025 + 0.008 * hash(i, 9), tall, 5, 1).toNonIndexed()
    g.computeVertexNormals()
    const p = cone(a, 0.02, 0)
    k.add('paint', g, [p[0], p[1] + tall * 0.26, p[2]], [s * 0.3, a, -c * 0.3], [1, 1, 0.75])
  }
  // The spills: thick runs of lava over the rim and down the cone, hotter along the middle.
  spills.forEach((a, n) => {
    const far = n < 2 ? 1.12 : 0.86
    const run = (part: Part, wide: number, lift: number) => {
      const grid: V3[][] = []
      for (let i = 0; i <= 16; i++) {
        const t = -0.04 + (i / 16) * far
        const w = wide * (0.85 + 0.35 * Math.sin(i * 1.7 + n)) * (i === 16 ? 0.35 : 1)
        const m = a + 0.07 * Math.sin(i * 0.55 + n * 2)
        grid.push([-1, -0.5, 0, 0.5, 1].map((q) => { const p = cone(m + q * w * (1 - 0.4 * Math.max(0, t)), Math.max(0, t), 0.002 + lift * (1 - q * q)); return t < 0 ? [p[0] * 0.86, p[1] - 0.008, cz + (p[2] - cz) * 0.86] as V3 : p }))
      }
      k.add(part, sheet(grid, [Math.cos(a) * 0.6, 1, Math.sin(a) * 0.6]))
    }
    run(HOT, 0.135, 0.0165)
    run(WHITE, 0.05, 0.0195)
  })

  if (!fit.spoiler) {
    // Along the tail's edge: a row of broken glass laid back like a wing, taller toward the corners.
    for (let i = 0; i < 13; i++) {
      const x = (i - 6) * 0.0565, a = Math.abs(i - 6) / 6
      const tall = 0.062 + 0.03 * a + 0.022 * (i % 2)
      const g = new ConeGeometry(0.036, tall, 5, 1).toNonIndexed()
      g.computeVertexNormals()
      k.add('paint', g.rotateY(i * 1.3), [x, S.y(x, tz + 0.034) + tall * 0.25, tz + 0.026], [-0.72, 0, x * -0.5], [1, 1, 0.62])
    }
    tube(k, HOT, Array.from({ length: 9 }, (_, i) => { const x = (i - 4) * 0.085; return [x, S.y(x, tz + 0.075) + 0.003, tz + 0.066 + (i % 2) * 0.008] as V3 }), 0.0042, 32, 5)
  }

  // The tail: a black face, one long crack across it for a light, breaking into branches.
  k.add('black', poly([[0.35, 0.15], [-0.35, 0.15], [-0.362, 0.28], [0.362, 0.28]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  const bolt: P2[] = [[-0.352, 0.262], [-0.27, 0.238], [-0.225, 0.252], [-0.14, 0.222], [-0.075, 0.236], [0, 0.212], [0.06, 0.234], [0.13, 0.22], [0.205, 0.252], [0.275, 0.236], [0.352, 0.262]]
  const jag = (part: Part, pts: P2[], w: number, out: number) => {
    // (A flat jagged band, thick in the middle of each stretch.)
    k.add(part, sheet(pts.map(([x, y], i) => { const t = w * (i === 0 || i === pts.length - 1 ? 0.25 : 0.8 + 0.5 * hash(i, 17)); return [[x, y - t, tz - out], [x, y + t, tz - out]] as V3[] }), [0, 0, -1]))
  }
  jag(HOT, bolt, 0.0125, 0.003)
  jag('tail', bolt, 0.0078, 0.0045)
  for (const [x, y, dx, dy] of [[-0.225, 0.25, 0.05, -0.062], [0.205, 0.25, -0.045, -0.066], [-0.075, 0.234, -0.03, 0.036], [0.06, 0.232, 0.035, 0.036], [0, 0.212, 0.018, -0.05]]) {
    jag(HOT, [[x, y], [x + dx * 0.45, y + dy * 0.5], [x + dx * 0.6, y + dy * 0.62], [x + dx, y + dy]], 0.0048, 0.0032)
  }
  // Shards of glass laid over the face above and below it.
  const faceAt = (a: number, b: number, out: number): V3 => [a, b, tz - 0.002 - out]
  for (const sd of SIDES) {
    glassOf(k, (pos) => plates(pos, [[sd * 0.345, 0.156], [sd * 0.352, 0.218], [sd * 0.268, 0.208], [sd * 0.13, 0.2], [sd * 0.125, 0.156]], 4, 1, sd > 0 ? 51 : 57, 0.003, 0.012, faceAt, [0, 0, -1]))
  }
  k.add('black', rbox(0.2, 0.04, 0.008, 0.003), [0, 0.176, tz - 0.006])
  k.add('chrome', plane(0.11, 0.026), [0, 0.176, tz - 0.0105], [0, Math.PI, 0])

  if (!fit.exhaust) for (const sd of SIDES) {
    // Pipes: two short lava tubes, rough outside, molten inside.
    const g = new CylinderGeometry(0.034, 0.04, 0.075, 9, 1, true).toNonIndexed()
    g.computeVertexNormals()
    k.add('black', g.rotateX(Math.PI / 2), [sd * 0.245, 0.122, tz - 0.012])
    k.add('black', new CylinderGeometry(0.031, 0.031, 0.075, 14, 1, true).scale(-1, 1, 1).rotateX(Math.PI / 2), [sd * 0.245, 0.122, tz - 0.012])
    k.add(HOT, disc(0.031, 14), [sd * 0.245, 0.122, tz - 0.026], [0, Math.PI, 0])
    k.add(WHITE, disc(0.017, 12), [sd * 0.245, 0.122, tz - 0.0275], [0, Math.PI, 0])
  }
  if (!fit.kit) {
    // The diffuser: a dark floor sweeping up, with blades of glass hung in it.
    k.add('black', box(0.68, 0.012, 0.2), [0, 0.094, tz + 0.08], [0.2, 0, 0])
    k.add('black', box(0.66, 0.036, 0.02), [0, 0.128, tz + 0.012])
    ;[-0.33, -0.165, -0.085, 0, 0.085, 0.165, 0.33].forEach((x, i) => blade(k, 'paint', [[0.12, 0.012], [-0.03, 0.058], [-0.062, 0.028 + 0.012 * (i % 2)], [-0.024, -0.012], [0.09, -0.016]], 0.014, [x, 0.068, tz]))
    k.add(HOT, box(0.5, 0.004, 0.006), [0, 0.111, tz - 0.001])
  }
  // Stripes (only when painted on): two bands down the hood and the tail's sides.
  for (const sd of SIDES) for (let z = 0.7; z > 0.42; z -= 0.045) S.top('stripe', box(0.034, 0.046, 0.004), sd * 0.1, z, 0.015)
  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
