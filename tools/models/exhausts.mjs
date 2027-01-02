// Finds where each car's exhaust pipes open, so fire can come out of the real ones (client/Exhaust): the
// stock car's, and those of every exhaust mod on it.
//
//   data.exhaustsOf[car] = { stock: [[x, y, z, dx, dy, dz, radius], ...], <exhaust mod>: [...], ... }
//
// in the web game's units, nose along +z: the middle of the opening, the way it points, its radius.
//
// The stock car's pipes are what every exhaust mod takes off it; the hole in each is a small flat disc
// lying across it. The mods' pipes are what they add, plain tubes. The few cars that draw theirs another way
// are in HAND, each looked at in a picture.

import { apply, bits } from './wells.mjs'

// The exhaust mods with pipes that burn, and which end of each tube is open: "back", or "up" (the end higher up).
export const TIPS = { twintips: 'back', sidepipes: 'back', flamepipes: 'back', quadtips: 'back', titan: 'back', zoomies: 'up', stacks: 'up' }
// The mods in the exhaust's place that aren't one: the car has no pipe with them on (only the sound).
export const NONE = ['smoke', 'bubbles', 'snorkel']

// (Each side alike: [x, y, z, dx, dy, dz, radius], and the same mirrored. tube: the open back end of the tube
// that stands there, whichever way it leans.)
const both = (...l) => l.flatMap((a) => [a, [-a[0], a[1], a[2], -a[3], a[4], a[5], a[6]]])
const HAND = {
  courier: [[-0.22, 0.15, -0.74, 0, 0, -1, 0.016]],
  dunerunner: both([0.1, 0.53, -0.64, 0, 1, 0, 0.017]),
  parcelrocket: both([0.411, 0.12, -0.177, 0, 0, -1, 0.014]),
  pdcruiser: both([0.24, 0.13, -0.689, 0, 0, -1, 0.016]),
  highrise: both([0.12, 0.11, -0.757, 0, 0, -1, 0.012], [0.18, 0.11, -0.757, 0, 0, -1, 0.012]),
  upside: [[0, 0.136, -0.785, 0, 0, -1, 0.046], ...both([0.2, 0.128, -0.784, 0, 0, -1, 0.016])],
  orbita: [[0, 0.3, -0.75, 0, 0, -1, 0.065], ...both([0.17, 0.16, -0.7, 0, 0, -1, 0.028])],
  orafo: both([0.017, 0.242, -0.754, 0, 0, -1, 0.012], [0.017, 0.208, -0.754, 0, 0, -1, 0.012]),
  vanta: both([0.07, 0.14, -0.878, 0, 0, -1, 0.02]),
  silvercomet: both([0.1, 0.1, -0.761, 0, 0, -1, 0.013]),
  spindrift: [[0.2, 0.1, -0.646, 0, 0, -1, 0.018]],
  pontone: both([0.3458, 0.076, -0.309, 0, 0, -1, 0.01], [0.3458, 0.104, -0.309, 0, 0, -1, 0.01]),
  ironjaw: both([0.2, 0.609, 0.53, 0, 1, 0, 0.017]),
  scoops: [[-0.24, 0.17, -0.761, 0, 0, -1, 0.018]],
  sunscale: both([0.14, 0.11, -0.757, 0, 0, -1, 0.015]),
  glacier: both([0.08, 0.105, -0.743, 0, 0, -1, 0.018]),
  meridiancab: [[0.24, 0.13, -0.71, 0, 0, -1, 0.016]],
  marshal: both([0.19, 0.145, -0.989, 0, 0, -1, 0.012]),
  masquerade: both([0.16, 0.108, -0.809, 0, 0, -1, 0.017]),
  shinden: [[0.11, 0.31, -0.428, 0, 0.6, -0.8, 0.018]],
  zippy: [{ tube: [0.1, 0.16, -0.29] }],
  baron: [{ tube: [0.1, 0.2, -0.4] }, { tube: [0.118, 0.238, -0.38] }],
  monoposto: [{ tube: [0, 0.24, -0.6] }],
  fireline: [[0.322, 0.1, -0.742, 0, 0, -1, 0.013]],
  // Their pipes don't show: the snorkel up the front corner is an intake, and the rest have none drawn.
  reelrover: [], goldrush: [], tusker: [], doppler: [], tomorrow: [], paddle: [], sunskate: [],
}

const r4 = (v) => Math.round(v * 1e4)
// A triangle's own number, whichever corner it's written from (as text it took minutes over every mod).
const spot = (p) => { const h = Math.imul(r4(p[0]), 73856093) ^ Math.imul(r4(p[1]), 19349663) ^ Math.imul(r4(p[2]), 83492791); return Math.imul(h ^ (h >>> 15), 0x2c1b3c6d) >>> 0 }
const keyOf = (t) => { const [a, b, c] = t.v.map(spot); return (a + b + c) * 4096 + (((a ^ b ^ c) >>> 0) % 4096) }

function trisOf(data, piece) {
  const g = data.geos[piece.g]
  if (!g?.pos) return []
  const group = piece.group != null ? g.groups?.[piece.group] : null
  const all = g.idx ?? Array.from({ length: g.pos.length / 3 }, (_, i) => i)
  const idx = group ? all.slice(group.start, group.start + group.count) : all
  const seen = []
  const at = (i) => (seen[i] ??= apply(piece.m, g.pos[i * 3], g.pos[i * 3 + 1], g.pos[i * 3 + 2]))
  const out = []
  for (let t = 0; t + 2 < idx.length; t += 3) out.push({ v: [at(idx[t]), at(idx[t + 1]), at(idx[t + 2])], c: piece.look.c })
  return out
}

// The separate bits of some triangles: { tris, lo, hi, mid, size }.
function shapes(tris) {
  const pos = [], idx = []
  for (const t of tris) for (const p of t.v) { idx.push(pos.length / 3); pos.push(...p) }
  return bits(pos, idx).map((list) => {
    const mine = [...new Set(list.map((i) => Math.floor(i / 3)))].map((i) => tris[i])
    const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
    for (const t of mine) for (const p of t.v) p.forEach((v, k) => { lo[k] = Math.min(lo[k], v); hi[k] = Math.max(hi[k], v) })
    return { tris: mine, lo, hi, mid: lo.map((v, k) => (v + hi[k]) / 2), size: lo.map((v, k) => hi[k] - v) }
  })
}

const cross = (a, b, c) => { const u = b.map((v, i) => v - a[i]), w = c.map((v, i) => v - a[i]); return [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]] }
const unit = (v) => { const l = Math.hypot(...v) || 1; return v.map((x) => x / l) }

// A pipe's hole: a flat disc, small, and not lying along the car's side (a wheel's well is one of those).
function hole(s) {
  const n = [0, 0, 0]
  let area = 0
  for (const t of s.tris) { const c = cross(...t.v); c.forEach((v, k) => { n[k] += v }); area += Math.hypot(...c) }
  const flat = Math.hypot(...n)
  if (flat < area * 0.98 || s.tris.length < 6) return null
  const d = n.map((v) => v / flat), wide = Math.max(...s.size)
  if (Math.abs(d[0]) > 0.6 || wide < 0.015 || wide > 0.12) return null
  // Round: it fills the circle it's as wide as (however it leans).
  if (area / 2 < (Math.PI * wide * wide) / 4 * 0.7) return null
  // (Pointing out of the car: back, or up.)
  const out = d[2] > 0.3 && d[1] < 0.6 ? d.map((v) => -v) : d
  return [...s.mid, ...out, wide / 2]
}

// A tube's open end: the middle of the points at that end of it, along its own length.
function mouth(s, end) {
  const pts = s.tris.flatMap((t) => t.v)
  const k = end === 'up' ? 1 : 2, sign = end === 'up' ? 1 : -1
  if (end === 'back') {
    if (s.size[2] < s.size[0] * 0.9 || Math.abs(s.size[0] - s.size[1]) > s.size[0] * 0.15) return null
    return [s.mid[0], s.mid[1], s.lo[2], 0, 0, -1, s.size[0] / 2]
  }
  // Leaning: its two end rings are the points nearest each end along the line between them.
  const far = [...pts].sort((a, b) => sign * (b[k] - a[k]))
  const mean = (l) => l.reduce((m, p) => m.map((v, i) => v + p[i] / l.length), [0, 0, 0])
  const n = Math.max(3, Math.floor(far.length / 4))
  let dir = unit(mean(far.slice(0, n)).map((v, i) => v - mean(far.slice(-n))[i]))
  let top, r
  for (let pass = 0; pass < 3; pass++) {
    const along = (p) => p[0] * dir[0] + p[1] * dir[1] + p[2] * dir[2]
    const hi = Math.max(...pts.map(along)), lo = Math.min(...pts.map(along))
    const ring = (at) => { const u = new Map(pts.filter((p) => Math.abs(along(p) - at) < (hi - lo) * 0.12).map((p) => [p.map(r4).join(), p])); return mean([...u.values()]) }
    top = ring(hi)
    const foot = ring(lo)
    dir = unit(top.map((v, i) => v - foot[i]))
    r = Math.max(...pts.filter((p) => Math.abs(along(p) - hi) < (hi - lo) * 0.12).map((p) => Math.hypot(...p.map((v, i) => v - top[i]))))
  }
  return [...top, ...dir, r]
}

export function findExhausts(data, report) {
  data.exhaustsOf = {}
  const byId = new Map(data.models.map((m) => [m.id, m]))
  const names = [...Object.keys(TIPS), ...NONE]
  const round = (h) => h.map((v) => Math.round(v * 1e4) / 1e4)
  for (const car of data.models) {
    if (car.id.includes(':')) continue
    const mods = names.filter((id) => byId.has(`mod:${car.id}:${id}`))
    // (A tank has no wheels listed.)
    if (!mods.length && !data.wheelsOf?.[car.id]) continue
    const own = car.pieces.map((p) => trisOf(data, p))
    const keys = new Set(own.flat().map(keyOf))
    let gone = null
    const all = (data.exhaustsOf[car.id] = { stock: [] })
    for (const id of mods) if (!TIPS[id]) all[id] = []
    for (const id of mods) {
      const theirs = byId.get(`mod:${car.id}:${id}`).pieces.flatMap((p) => trisOf(data, p))
      const kept = new Set(theirs.map(keyOf))
      const off = new Map((data.modDrops?.[car.id]?.[id] ?? []).flatMap((i) => own[i] ?? []).map((t) => [keyOf(t), t]).filter(([k]) => !kept.has(k)))
      gone = gone ? new Map([...gone].filter(([k]) => off.has(k))) : off
      if (!TIPS[id]) continue
      const added = shapes(theirs.filter((t) => !keys.has(keyOf(t))))
      const tubes = added.map((s) => ({ s, at: mouth(s, TIPS[id]) }))
      // (A hot rod's engine and air horns are drawn again with the mod on: side pipes are the outermost, the
      // rest come out behind the middle of the car.)
      const outer = Math.max(...tubes.filter(({ s, at: m }) => m && isTube(id, s)).map(({ at: m }) => Math.abs(m[0])))
      const placed = (m) => (id === 'sidepipes' ? Math.abs(m[0]) > outer - 0.02 : TIPS[id] !== 'back' || m[2] < 0)
      const at = tubes.filter(({ s, at: m }) => m && s.tris.length >= (TIPS[id] === 'up' ? 30 : 40) && isTube(id, s) && placed(m)).map(({ at: m }) => m)
      // (A lining or a lens inside a pipe opens where the pipe does.)
      const tips = []
      for (const m of at.sort((a, b) => b[6] - a[6])) if (!tips.some((o) => Math.hypot(o[0] - m[0], o[1] - m[1], o[2] - m[2]) < o[6] + 0.03 && TIPS[id] === 'back') && !tips.some((o) => Math.hypot(o[0] - m[0], o[1] - m[1], o[2] - m[2]) < 0.01)) tips.push(m)
      if (id === 'quadtips' && !tips.length && added.length) {
        // (On a motorbike the four stand two by two, cut into each other.)
        const ends = theirs.filter((t) => !keys.has(keyOf(t))).flatMap((t) => t.v)
        const back = Math.min(...ends.map((p) => p[2])), rear = ends.filter((p) => p[2] < back + 0.002)
        const lo = Math.min(...rear.map((p) => p[1])) + 0.023, hi = Math.max(...rear.map((p) => p[1])) - 0.023
        for (const x of [-0.045, 0.045]) for (const y of [lo, hi]) tips.push([x, y, back, 0, 0, -1, 0.023])
      }
      all[id] = tips.sort((a, b) => a[0] - b[0] || b[2] - a[2]).map(round)
    }
    const stock = shapes([...(gone ?? new Map()).values()])
    const found = HAND[car.id]?.map((h) => {
      if (!h.tube) return h
      const away = (s) => Math.hypot(...s.mid.map((v, k) => v - h.tube[k]))
      return mouth(stock.reduce((a, b) => (away(b) < away(a) ? b : a)), 'leaning')
    }) ?? stock.map(hole).filter(Boolean)
    // (A bigger pipe drawn round a smaller one is one pipe.)
    const holes = []
    for (const h of found.sort((a, b) => b[6] - a[6])) if (!holes.some((o) => Math.hypot(o[0] - h[0], o[1] - h[1], o[2] - h[2]) < o[6] * 0.9)) holes.push(h)
    all.stock = holes.sort((a, b) => a[0] - b[0]).map(round)
    report?.(car.id, { mods, holes })
  }
}

// Which of a mod's pieces are its pipes.
function isTube(id, s) {
  if (id === 'sidepipes') return s.size[2] > s.size[0] * 2.5
  if (id === 'zoomies' || id === 'stacks') return s.size[1] > 0.07 && Math.max(s.size[0], s.size[1]) < 0.12 === (id === 'zoomies')
  return s.size[2] > 0.05
}

// A car's pipes as the game reads them (shared/ExhaustPops.tips), in studs: "x,y,z,radius" each, with
// ",dx,dy,dz" after it where it doesn't point straight back; semicolons between.
export function exhaustText(tips, scale) {
  const n = (v) => String(Math.round(v * 100) / 100 || 0)
  return tips.map(([x, y, z, dx, dy, dz, r]) => [x * scale, y * scale, z * scale, r * scale, ...(dz < -0.999 ? [] : [dx, dy, dz])].map(n).join(',')).join(';')
}
