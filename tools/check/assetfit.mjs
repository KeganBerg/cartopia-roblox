// Whole-place asset audit: finds pieces that float, flicker or hide, in every place
// tools/check/areadump.luau builds (the secret places, the Rooftop Run, the Skyframe...):
//
//   floating  a group of touching pieces that reaches neither the ground (the hills' height under
//             it) nor the place's main build: a lamp hanging in the air, a sign off its post, a
//             crate a stud over the floor.
//   zfight    two faces in the same plane, facing the same way, overlapping, in different colours
//             or materials: they flicker as the camera moves (tools/emulate/zfight.mjs's test).
//   hidden    a piece wholly inside another solid piece, or wholly under the ground: drawn for
//             nothing (costs the phone budget) and often a piece put in the wrong place.
//
// Each place's counts may not go up from tools/check/assetfit-baseline.json (so the fixes stay
// fixed and new places start clean); a count that went down is written back with UPDATE=1.
//
//   node tools/check/assetfit.mjs [area ...]        (dumps with lune first unless NO_DUMP=1)
//   LIST=<kind> lists every finding of that kind; AREA_JSON=dir reads the dumps from there.

import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { place, Ry, I } from './cityfit.mjs'

const ROOT = join(import.meta.dirname, '../..')
const AREAS = ['world', 'town', 'merged', 'raceway', 'icecave', 'deepfreeze', 'funland', 'cove', 'skyframe', 'rooftop', 'sewer', 'catacombs', 'city', 'rooms', 'windows', 'bunker', 'museum', 'motormuseum', 'motornight', 'phantom', 'breakaway', 'country', 'guspipes', 'depths', 'island', 'desert', 'reserve', 'exchange', 'stormcenter', 'manor', 'snow', 'valley', 'serpent', 'clifflab', 'past', 'fathom', 'fathomgate', 'fathomrooms', 'blackgull', 'prison', 'mine', 'minegate', 'mineclimb', 'oldtown', 'oldtownbefore', 'linezero', 'station13', 'suburbs']
// Velora, Highvale, the furnished rooms and the windows built up close come from tools/check/citydump.luau's pieces (placed
// as client/Farmland places them); tools/check/cityfit.mjs already holds them to "nothing
// floating", so only flickering faces are counted for them here (cityfit's overlap rule covers the rest).
const FROM_CITY = new Set(['city', 'rooms', 'windows'])
let cityJson = null
function cityParts(which) {
  if (!cityJson) cityJson = JSON.parse(execFileSync('luau', [join(ROOT, 'tools/check/citydump.luau'), '-a', 'summer'], { cwd: ROOT, maxBuffer: 1 << 30 }).toString())
  const parts = []
  const add = (cf, p, name, ground) => {
    if (!p.w || !p.h || !p.d || (p.t !== undefined && p.t >= 0.98)) return
    const R = cf.R
    parts.push({
      name, shape: p.s === 'Egg' ? 'Ball' : p.s || 'Block', size: [p.w, p.h, p.d],
      cf: [cf.p[0], cf.p[1], cf.p[2], R[0], R[1], R[2], R[3], R[4], R[5], R[6], R[7], R[8]],
      color: String(p.c || '#999999').replace('#', '').toUpperCase(), material: p.m || 'SmoothPlastic', transparency: p.t || 0, ground,
      lod: p.lod,
    })
  }
  if (which === 'city') {
    for (const [src, list, yawed] of [['Velora', cityJson.metro, true], ['Highvale', cityJson.downtown, false]]) {
      list.forEach((sp, si) => {
        const frame = { p: [sp.x, sp.y - 0.6, sp.z], R: yawed ? Ry(sp.yaw) : I }
        for (const p of sp.pieces) if (!p.who) add(place(frame, p), p, `${src}.${si}.${p.n}`, sp.y - 0.6)
      })
    }
    for (const list of [cityJson.metroFixed, cityJson.edgeFixed, cityJson.streetFixed]) {
      for (const p of list) if (!p.hidden) add(place({ p: [0, 0, 0], R: I }, { u: p.x, y: p.y, v: p.z, ry: p.ry, rx: p.rx }), p, `Fixed.${p.n}`, null)
    }
  } else if (which === 'windows') {
    // Whole buildings with the windows client/Facades builds up close, spread out along x.
    cityJson.glazing.forEach((b, k) => {
      for (const p of b.pieces) if (p.lod !== 'mid') add(place({ p: [k * 1000, 0, 0], R: I }, p), p, `${b.name}.${p.n}`, b.ground)
    })
  } else {
    // Each room on its own, spread out along x so rooms don't meet.
    cityJson.rooms.forEach((room, k) => {
      for (const p of room.pieces) add(place({ p: [k * 400, 0, 0], R: I }, p), p, `${room.name}.${p.n}`, room.ground - 0.01)
    })
  }
  return parts
}
const DIR = process.env.AREA_JSON || join(ROOT, 'build/areas')
const BASE = join(import.meta.dirname, 'assetfit-baseline.json')
const TOUCH = 0.3 // studs: pieces closer than this count as touching
const GROUND_TOL = 1.2 // studs over the hills' height that still counts as standing on them
// Pieces that are meant to hang in the air: light, flames, mist, water, sky, glows and beams,
// ghosts and things that fly or are carried.
const AIRY = /Glow|Beam|Light(?!house)|Flame|Fire(?!place|Escape)|Spark|Mist|Fog|Ray|Shaft(?!Wall)|Halo|Sky(?!frame)|Star(?!t)|Moon|Cloud|Firefl|Dust|Ember|Bubble|Drip|Smoke|Steam|Ghost|Wisp|Bird|Bat|Moth|Fly|Flies|Rain|Snow|Flake|Aura|Orb|Sparkle|Shine|Gleam|Twinkle|Banner|Bunting|Flag|Pennant|Rope|Wire|Cable|Chain|Swing|Mover|Hoist|Sway|Cloth|Web/i

const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

// ---- Boxes -------------------------------------------------------------------------------------
// A piece of one of the web game's models (drawn as a mesh in the game; here as its box) or a
// mesh: its box isn't its shape, so it's only used to hold things up.
const meshy = (p) => p.model != null || p.mesh != null || p.shape === 'mesh'
function boxOf(p, i) {
  const [x, y, z, a, b, c, d, e, f, g, h, k] = p.cf
  const ax = [[a, d, g], [b, e, h], [c, f, k]] // the part's x, y, z axes in the world
  let [w, hh, dd] = p.size
  if (p.shape === 'Cylinder') { hh = dd = Math.min(hh, dd) }
  if (p.shape === 'Ball') { w = hh = dd = Math.min(w, hh, dd) }
  const ext = [w / 2, hh / 2, dd / 2]
  const span = [0, 1, 2].map((j) => Math.abs(ax[0][j]) * ext[0] + Math.abs(ax[1][j]) * ext[1] + Math.abs(ax[2][j]) * ext[2])
  return { i, c: [x, y, z], ax, ext, lo: [x - span[0], y - span[1], z - span[2]], hi: [x + span[0], y + span[1], z + span[2]] }
}
// Separating-axis test: do two boxes come within `gap` of each other?
function near(A, B, gap) {
  const t = [B.c[0] - A.c[0], B.c[1] - A.c[1], B.c[2] - A.c[2]]
  const axes = [...A.ax, ...B.ax]
  for (const u of A.ax) for (const v of B.ax) {
    const cr = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    const l = Math.hypot(...cr)
    if (l > 1e-4) axes.push(cr.map((q) => q / l))
  }
  for (const L of axes) {
    const ra = A.ext[0] * Math.abs(dot(A.ax[0], L)) + A.ext[1] * Math.abs(dot(A.ax[1], L)) + A.ext[2] * Math.abs(dot(A.ax[2], L))
    const rb = B.ext[0] * Math.abs(dot(B.ax[0], L)) + B.ext[1] * Math.abs(dot(B.ax[1], L)) + B.ext[2] * Math.abs(dot(B.ax[2], L))
    if (Math.abs(dot(t, L)) > ra + rb + gap) return false
  }
  return true
}
function inside(B, pt, shrink = 0) {
  const r = [pt[0] - B.c[0], pt[1] - B.c[1], pt[2] - B.c[2]]
  for (let j = 0; j < 3; j++) if (Math.abs(dot(r, B.ax[j])) > B.ext[j] - shrink) return false
  return true
}
// Inside a cylinder (its axis the part's x): within its length and its round, not its box's corners.
function insideRound(B, pt, shrink = 0) {
  const r = [pt[0] - B.c[0], pt[1] - B.c[1], pt[2] - B.c[2]]
  if (Math.abs(dot(r, B.ax[0])) > B.ext[0] - shrink) return false
  const a = dot(r, B.ax[1]), b = dot(r, B.ax[2])
  return Math.sqrt(a * a + b * b) <= B.ext[1] - shrink
}
const corners = (B) => {
  const out = []
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) {
    out.push([0, 1, 2].map((j) => B.c[j] + B.ax[0][j] * B.ext[0] * sx + B.ax[1][j] * B.ext[1] * sy + B.ax[2][j] * B.ext[2] * sz))
  }
  return out
}

// A grid of the boxes (by their world bounds), for finding neighbours fast.
function grid(boxes, cell) {
  const map = new Map()
  for (const B of boxes) {
    const x0 = Math.floor(B.lo[0] / cell), x1 = Math.floor(B.hi[0] / cell)
    const z0 = Math.floor(B.lo[2] / cell), z1 = Math.floor(B.hi[2] / cell)
    if ((x1 - x0 + 1) * (z1 - z0 + 1) > 4000) { (map.get('big') || map.set('big', []).get('big')).push(B); continue }
    for (let gx = x0; gx <= x1; gx++) for (let gz = z0; gz <= z1; gz++) {
      const k = gx + ',' + gz
      if (!map.has(k)) map.set(k, [])
      map.get(k).push(B)
    }
  }
  return {
    around(B, pad) {
      const seen = new Set(), out = []
      const x0 = Math.floor((B.lo[0] - pad) / cell), x1 = Math.floor((B.hi[0] + pad) / cell)
      const z0 = Math.floor((B.lo[2] - pad) / cell), z1 = Math.floor((B.hi[2] + pad) / cell)
      const add = (list) => { for (const C of list || []) if (C !== B && !seen.has(C.i)) { seen.add(C.i); out.push(C) } }
      if ((x1 - x0 + 1) * (z1 - z0 + 1) > 4000) { for (const list of map.values()) add(list); return out }
      for (let gx = x0; gx <= x1; gx++) for (let gz = z0; gz <= z1; gz++) add(map.get(gx + ',' + gz))
      add(map.get('big'))
      return out
    },
  }
}
const overlapY = (A, B, pad) => A.lo[1] <= B.hi[1] + pad && B.lo[1] <= A.hi[1] + pad

// A short name for a piece, for grouping findings: its own name without numbers, and its parent's.
const label = (p) => (p.name || '?').split('.').slice(-2).join('.').replace(/[#_ -]?\d+(\.\d+)?/g, '').replace(/,/g, '')

// ---- Floating ----------------------------------------------------------------------------------
function floating(parts, boxes, G) {
  const parent = boxes.map((_, i) => i)
  const find = (i) => { while (parent[i] !== i) { parent[i] = parent[parent[i]]; i = parent[i] } return i }
  for (const B of boxes) {
    for (const C of G.around(B, TOUCH)) {
      if (C.i < B.i || !overlapY(B, C, TOUCH)) continue
      if (find(B.i) === find(C.i)) continue
      if (near(B, C, TOUCH)) parent[find(B.i)] = find(C.i)
    }
  }
  const groups = new Map()
  for (const B of boxes) {
    const r = find(B.i)
    if (!groups.has(r)) groups.set(r, [])
    groups.get(r).push(B)
  }
  // The place's main build: the biggest group, and any group much like it in size.
  const sizes = [...groups.values()].map((g) => g.length).sort((a, b) => b - a)
  const main = Math.max(40, Math.floor((sizes[0] || 0) * 0.05))
  const found = []
  for (const g of groups.values()) {
    if (g.length >= main) continue
    let grounded = false, airy = true
    for (const B of g) {
      const p = parts[B.i]
      if (!AIRY.test(p.name || '') && !(p.material === 'Neon' && Math.min(...p.size) < 0.6)) airy = false
      if (p.ground != null && B.lo[1] <= p.ground + GROUND_TOL) grounded = true
    }
    if (grounded || airy) continue
    const lo = Math.min(...g.map((B) => B.lo[1]))
    const B0 = g.find((B) => B.lo[1] === lo)
    // What's under it, and how far down.
    let gap = Infinity
    for (const C of G.around(B0, 0)) {
      if (g.includes(C) || C.hi[1] > lo + 0.01) continue
      if (C.hi[0] < B0.lo[0] || C.lo[0] > B0.hi[0] || C.hi[2] < B0.lo[2] || C.lo[2] > B0.hi[2]) continue
      gap = Math.min(gap, lo - C.hi[1])
    }
    const p0 = parts[B0.i]
    if (p0.ground != null && lo > p0.ground) gap = Math.min(gap, lo - p0.ground)
    found.push({ what: [...new Set(g.map((B) => label(parts[B.i])))].slice(0, 4).join(' + '), n: g.length, at: B0.c.map((v) => +v.toFixed(1)), gap: gap === Infinity ? null : +gap.toFixed(2) })
  }
  return found
}

// ---- Hidden ------------------------------------------------------------------------------------
function hidden(parts, boxes, G) {
  const found = []
  for (const B of boxes) {
    const p = parts[B.i]
    if (meshy(p)) continue
    const cs = corners(B)
    for (const C of G.around(B, 0)) {
      const q = parts[C.i]
      if (q.transparency > 0.05 || meshy(q) || q.shape === 'Ball' || q.shape === 'Wedge' || q.shape === 'CornerWedge' || q.shape === 'mesh' || q.shape === 'ellipsoid') continue
      if (C.ext[0] * C.ext[1] * C.ext[2] <= B.ext[0] * B.ext[1] * B.ext[2]) continue
      const within = q.shape === 'Cylinder' ? insideRound : inside
      if (cs.every((pt) => within(C, pt, -0.01))) { found.push({ what: label(p) + ' in ' + label(q), at: B.c.map((v) => +v.toFixed(1)) }); break }
    }
  }
  return found
}

// ---- Z-fighting (as tools/emulate/zfight.mjs) --------------------------------------------------
// Two colours this close (summed over red, green and blue, 0-255 each) can flicker unseen: a wall's
// bricks tinted a shade apart. Overlaps smaller than MIN_AREA square studs are slivers nobody sees.
const close = (a, b) => {
  const x = parseInt(a, 16), y = parseInt(b, 16)
  return Math.abs((x >> 16) - (y >> 16)) + Math.abs(((x >> 8) & 255) - ((y >> 8) & 255)) + Math.abs((x & 255) - (y & 255)) <= 24
}
const MIN_AREA = 0.1
const apart = (a, b) => (a === 'mid' && (b === 'near' || b === 'fine')) || (b === 'mid' && (a === 'near' || a === 'fine'))
function zfight(parts, boxes, G) {
  const EPS = 0.004
  const faces = []
  parts.forEach((p, i) => {
    if (p.transparency >= 0.98 || meshy(p) || !(p.shape === 'Block' || p.shape === 'Cylinder')) return
    const B = boxes[i]
    for (let ax = 0; ax < 3; ax++) {
      if (p.shape === 'Cylinder' && ax !== 0) continue
      for (const sg of [-1, 1]) {
        const n = B.ax[ax].map((v) => v * sg)
        const s = p.size[ax] / 2
        const o = [B.c[0] + n[0] * s, B.c[1] + n[1] * s, B.c[2] + n[2] * s]
        const u = (ax + 1) % 3, w = (ax + 2) % 3
        faces.push({ i, n, o, U: B.ax[u], V: B.ax[w], hu: p.size[u] / 2, hw: p.size[w] / 2, round: p.shape === 'Cylinder' })
      }
    }
  })
  const key = (n, off) => [Math.round(n[0] * 50), Math.round(n[1] * 50), Math.round(n[2] * 50), Math.round(off / 0.05)].join(',')
  const buckets = new Map()
  for (const f of faces) {
    const k = key(f.n, dot(f.n, f.o))
    if (!buckets.has(k)) buckets.set(k, [])
    buckets.get(k).push(f)
  }
  // (A cylinder's end is a disc as wide as its narrower side: a 16-sided polygon here.)
  const DISC = Array.from({ length: 16 }, (_, k) => [Math.cos(k * Math.PI / 8), Math.sin(k * Math.PI / 8)])
  const poly = (f, B1, B2) => (f.round ? DISC.map(([c, d]) => [c * Math.min(f.hu, f.hw) / f.hu, d * Math.min(f.hu, f.hw) / f.hw]) : [[-1, -1], [1, -1], [1, 1], [-1, 1]]).map(([su, sw]) => {
    const q = [0, 1, 2].map((j) => f.o[j] + f.U[j] * f.hu * su + f.V[j] * f.hw * sw)
    return [dot(q, B1), dot(q, B2)]
  })
  const area = (P) => { let s = 0; for (let i = 0; i < P.length; i++) { const a = P[i], b = P[(i + 1) % P.length]; s += a[0] * b[1] - b[0] * a[1] } return s / 2 }
  const ccw = (P) => (area(P) < 0 ? P.slice().reverse() : P)
  function clip(subject, clipPoly) {
    let out = subject
    for (let i = 0; i < clipPoly.length && out.length; i++) {
      const A = clipPoly[i], B = clipPoly[(i + 1) % clipPoly.length]
      const inS = (p) => (B[0] - A[0]) * (p[1] - A[1]) - (B[1] - A[1]) * (p[0] - A[0]) >= 0
      const cut = (p, q) => {
        const a1 = B[1] - A[1], b1 = A[0] - B[0], c1 = a1 * A[0] + b1 * A[1]
        const a2 = q[1] - p[1], b2 = p[0] - q[0], c2 = a2 * p[0] + b2 * p[1]
        const det = a1 * b2 - a2 * b1
        // (Edges all but parallel, as where two faces only touch along an edge: no real crossing,
        // and dividing by ~0 would throw the point far off and make a sliver look huge.)
        if (Math.abs(det) < 1e-9) return q
        return [(b2 * c1 - b1 * c2) / det, (a1 * c2 - a2 * c1) / det]
      }
      const input = out
      out = []
      for (let j = 0; j < input.length; j++) {
        const P = input[j], Q = input[(j + 1) % input.length]
        if (inS(Q)) { if (!inS(P)) out.push(cut(P, Q)); out.push(Q) } else if (inS(P)) out.push(cut(P, Q))
      }
    }
    return out
  }
  const buriedAt = (pt, skip) => {
    const probe = { lo: pt, hi: pt }
    for (const C of G.around(probe, 0)) {
      if (skip.includes(C.i) || parts[C.i].transparency > 0.05) continue
      if (inside(C, pt)) return true
    }
    return false
  }
  // Does a ray from pt along dir meet another piece within `far` studs?
  const rayHits = (pt, dir, skip, far = 400) => {
    const start = pt.map((v, j) => v + dir[j] * 0.05)
    const checked = new Set(skip)
    for (let t = 0; t < far; t += 12) {
      const a = start.map((v, j) => v + dir[j] * t), b = start.map((v, j) => v + dir[j] * (t + 12))
      const probe = { lo: a.map((v, j) => Math.min(v, b[j])), hi: a.map((v, j) => Math.max(v, b[j])) }
      for (const C of G.around(probe, 0)) {
        if (checked.has(C.i)) continue
        checked.add(C.i)
        if (parts[C.i].transparency > 0.5) continue
        // The ray against the box (slabs in its own axes).
        let t0 = 0, t1 = far
        const r = [start[0] - C.c[0], start[1] - C.c[1], start[2] - C.c[2]]
        let miss = false
        for (let j = 0; j < 3 && !miss; j++) {
          const o = dot(r, C.ax[j]), d = dot(dir, C.ax[j])
          if (Math.abs(d) < 1e-9) { if (Math.abs(o) > C.ext[j]) miss = true; continue }
          let ta = (-C.ext[j] - o) / d, tb = (C.ext[j] - o) / d
          if (ta > tb) [ta, tb] = [tb, ta]
          t0 = Math.max(t0, ta); t1 = Math.min(t1, tb)
          if (t0 > t1) miss = true
        }
        if (!miss) return true
      }
    }
    return false
  }
  const bounds = (f) => {
    const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
    for (const su of [-1, 1]) for (const sw of [-1, 1]) for (let j = 0; j < 3; j++) {
      const v = f.o[j] + f.U[j] * f.hu * su + f.V[j] * f.hw * sw
      lo[j] = Math.min(lo[j], v); hi[j] = Math.max(hi[j], v)
    }
    return [lo, hi]
  }
  const faceGrid = (list) => {
    const C = 16, map = new Map(), big = []
    const cells = (lo, hi, fn) => {
      const r = [0, 1, 2].map((j) => [Math.floor(lo[j] / C), Math.floor(hi[j] / C)])
      if ((r[0][1] - r[0][0] + 1) * (r[1][1] - r[1][0] + 1) * (r[2][1] - r[2][0] + 1) > 400) return false
      for (let x = r[0][0]; x <= r[0][1]; x++) for (let y = r[1][0]; y <= r[1][1]; y++) for (let z = r[2][0]; z <= r[2][1]; z++) fn(x + ',' + y + ',' + z)
      return true
    }
    for (const f of list) {
      f.b = f.b || bounds(f)
      if (!cells(f.b[0], f.b[1], (k) => { if (!map.has(k)) map.set(k, []); map.get(k).push(f) })) big.push(f)
    }
    return (F) => {
      F.b = F.b || bounds(F)
      const out = new Set(big)
      if (!cells(F.b[0], F.b[1], (k) => { for (const f of map.get(k) || []) out.add(f) })) return list
      return out
    }
  }
  const found = []
  const seen = new Set()
  for (const [k, list] of buckets) {
    const [a, b, c, off] = k.split(',').map(Number)
    const all = list.concat(buckets.get([a, b, c, off + 1].join(',')) || [])
    if (all.length < 2) continue
    // (A plane shared by thousands of faces, such as every floor's top: pair only faces whose
    // bounds meet, by a 16-stud grid.)
    const near = all.length > 64 ? faceGrid(all) : null
    for (const F of list) for (const H of near ? near(F) : all) {
      if (F.i === H.i) continue
      const pk = F.i < H.i ? F.i + ':' + H.i : H.i + ':' + F.i
      if (seen.has(pk)) continue
      if (dot(F.n, H.n) < 0.9995) continue
      if (Math.abs(dot(F.n, [H.o[0] - F.o[0], H.o[1] - F.o[1], H.o[2] - F.o[2]])) > EPS) continue
      const P = parts[F.i], Q = parts[H.i]
      if (P.material === Q.material && close(P.color, Q.color)) continue
      // A city block's far shape ("mid") is never drawn with its close-up pieces ("near", "fine"):
      // client/Farmland swaps one for the other.
      if (apart(P.lod, Q.lod)) continue
      const n = F.n
      const B1 = Math.abs(n[0]) < 0.9 ? [0, n[2], -n[1]] : [-n[2], 0, n[0]]
      const l = Math.hypot(...B1); for (let j = 0; j < 3; j++) B1[j] /= l
      const B2 = [n[1] * B1[2] - n[2] * B1[1], n[2] * B1[0] - n[0] * B1[2], n[0] * B1[1] - n[1] * B1[0]]
      const ov = clip(ccw(poly(F, B1, B2)), ccw(poly(H, B1, B2)))
      if (ov.length < 3 || Math.abs(area(ov)) < MIN_AREA) continue
      seen.add(pk)
      const cx = ov.reduce((t, q) => t + q[0], 0) / ov.length, cy = ov.reduce((t, q) => t + q[1], 0) / ov.length
      const o = dot(n, F.o)
      const pts = [[cx, cy], ...ov.map((q) => [cx * 0.3 + q[0] * 0.7, cy * 0.3 + q[1] * 0.7])]
      const open = pts.some(([u, v]) => !buriedAt([0, 1, 2].map((j) => B1[j] * u + B2[j] * v + n[j] * (o + 0.06)), [F.i, H.i]))
      if (!open) continue
      // (A floor face down onto the ground, or onto the city's raised sidewalks and shop floors a
      // stud over it, can't be seen; nor, under the ground, the outside of a tunnel's or room's
      // shell: a face looking out into the rock, with nothing in front of it for 40 studs.)
      const mid = [0, 1, 2].map((j) => B1[j] * cx + B2[j] * cy + n[j] * o)
      if (n[1] < -0.9 && P.ground != null && mid[1] < P.ground + 1.2) continue
      if (P.ground != null && mid[1] < P.ground - 4 && !rayHits(mid, n, [F.i, H.i], 40)) continue
      // (Nor the top of an underground room's ceiling: above it is the rock, or the void under the
      // level above, where nobody goes.)
      if (P.ground != null && mid[1] < P.ground - 4 && n[1] > 0.9 && /Ceiling|Roof|Crown|Vault/.test(label(P) + label(Q))) continue
      // (Nor the top of any room's ceiling: the floor above or the roof covers it.)
      if (n[1] > 0.9 && /Ceiling/.test(label(P) + label(Q))) continue
      // (Two undersides of one colour: nothing to see flicker. Nor that of a building's own body,
      // which stands on its shops' roofs; only what hangs over the sidewalk shows from below.)
      if (n[1] < -0.9 && (P.color === Q.color || /\.Upper$/.test(label(P)) || /\.Upper$/.test(label(Q)))) continue
      found.push({ what: [label(P), label(Q)].sort().join(' x '), area: +Math.abs(area(ov)).toFixed(2), at: mid.map((v) => +v.toFixed(1)), n: n.map((v) => +v.toFixed(2)), cols: [P.color, Q.color], src: (P.name || '').split('.')[0], ...(process.env.DETAIL ? { names: [P.name, Q.name], sizes: [P.size, Q.size] } : {}) })
    }
  }
  return found
}

// The pieces' boxes and the place's dumps, for tools/check/assetdetail.mjs.
export { AREAS, FROM_CITY, cityParts, DIR, AIRY, boxOf, near, grid, overlapY, label, meshy }

// ---- Run ---------------------------------------------------------------------------------------
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) run()
function run() {
const wanted = process.argv.slice(2).length ? process.argv.slice(2) : AREAS
if (!process.env.NO_DUMP) {
  fs.mkdirSync(DIR, { recursive: true })
  execFileSync('rojo', ['build', '-o', join(ROOT, 'build/place.rbxl')], { cwd: ROOT, stdio: 'inherit' })
  for (const a of wanted) {
    if (FROM_CITY.has(a)) continue
    execFileSync('lune', ['run', 'tools/check/areadump.luau', 'build/place.rbxl', a, join(DIR, a + '.json')], { cwd: ROOT, stdio: ['ignore', 'inherit', 'inherit'], maxBuffer: 1 << 28 })
  }
}
const baseline = fs.existsSync(BASE) ? JSON.parse(fs.readFileSync(BASE, 'utf8')) : {}
const KINDS = ['floating', 'zfight', 'hidden']
let failed = false
const report = {}
for (const a of wanted) {
  const parts = FROM_CITY.has(a) ? cityParts(a) : JSON.parse(fs.readFileSync(join(DIR, a + '.json'), 'utf8')).parts
  const boxes = parts.map(boxOf)
  const G = grid(boxes, 24)
  const res = { floating: FROM_CITY.has(a) ? [] : floating(parts, boxes, G), zfight: zfight(parts, boxes, G), hidden: FROM_CITY.has(a) ? [] : hidden(parts, boxes, G) }
  report[a] = res
  const was = baseline[a] || {}
  const line = KINDS.map((k) => {
    const n = res[k].length, b = was[k]
    if (b != null && n > b) failed = true
    return `${k} ${n}${b != null && n !== b ? ` (was ${b})` : ''}`
  }).join(', ')
  console.log(`${a.padEnd(10)} ${String(parts.length).padStart(6)} parts: ${line}`)
  for (const k of KINDS) {
    const groups = new Map()
    for (const f of res[k]) groups.set(f.what, (groups.get(f.what) || 0) + 1)
    const top = [...groups].sort((p, q) => q[1] - p[1]).slice(0, Number(process.env.TOP || 6))
    if (top.length) console.log(`   ${k}: ` + top.map(([w, n]) => `${n}x ${w}`).join(' | '))
    if (process.env.LIST === k) for (const f of res[k]) console.log('     ', JSON.stringify(f))
  }
}
if (process.env.OUT) fs.writeFileSync(process.env.OUT, JSON.stringify(report, null, 1))
if (process.env.UPDATE) {
  for (const a of wanted) baseline[a] = Object.fromEntries(KINDS.map((k) => [k, report[a][k].length]))
  fs.writeFileSync(BASE, JSON.stringify(baseline, null, 2) + '\n')
  console.log('baseline written')
} else if (failed) {
  console.log('\nA place has more floating, flickering or hidden pieces than tools/check/assetfit-baseline.json allows.')
  console.log('Fix them (LIST=<kind> lists where), or if a count went down on purpose, run with UPDATE=1.')
  process.exit(1)
}
}
