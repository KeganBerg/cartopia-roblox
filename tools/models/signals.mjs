// Where each car's turn signals blink (client/CarSignals): the outer end of its tail lamp and of its
// headlight, on the +x side (the other side is the same, mirrored).
//
//   signals(data) -> { car: { back: [x, y, z, width, height, round], front: [...] } }, in web units from the
//     car's middle on the ground: the middle of the lit patch, flat on the lamp's face. round 1: a round lamp.

import { apply } from './wells.mjs'

const TAIL = '#ff1744' // every car's tail lamps are the one red (shared/Models/Builder's TAIL)
const END = 0.16 // a lamp is this near the car's very front or back (not a side marker, nor a lit button inside)
const LEAST = 0.0004 // and no smaller than this
const LOW = 0.05 // nor reaching this low: the rally car's red mud flaps
const WIDE = 0.075 // a lamp wider than this blinks only at its outer end

// The pieces of one colour come apart where no corner is shared: each lamp on its own.
function lamps(tris) {
  const key = (v) => v.map((x) => Math.round(x * 2000)).join()
  const up = new Map()
  const find = (k) => { while (up.get(k) !== k) k = up.get(k); return k }
  for (const t of tris) {
    const ks = t.map(key)
    for (const k of ks) if (!up.has(k)) up.set(k, k)
    up.set(find(ks[0]), find(ks[1])); up.set(find(ks[1]), find(ks[2]))
  }
  const out = new Map()
  for (const t of tris) {
    const k = find(key(t[0]))
    if (!out.has(k)) out.set(k, { tris: [], lo: [9, 9, 9], hi: [-9, -9, -9] })
    const c = out.get(k)
    c.tris.push(t)
    for (const v of t) v.forEach((x, n) => { c.lo[n] = Math.min(c.lo[n], x); c.hi[n] = Math.max(c.hi[n], x) })
  }
  return [...out.values()]
}

// The outermost lamp on the +x side at one end of the car (way 1: its front), as its lit patch.
function outer(list, end, way) {
  let best = null
  for (const c of list) {
    const z = way > 0 ? c.hi[2] : c.lo[2]
    const w = c.hi[0] - Math.max(c.lo[0], 0), h = c.hi[1] - c.lo[1]
    if (c.hi[0] < 0.08 || c.lo[1] < LOW || (end - z) * way > END || w * h < LEAST || w < 0.012 || h < 0.008) continue
    if (!best || c.hi[0] > best.hi[0] + 0.01 || (c.hi[0] > best.hi[0] - 0.01 && w * h > best.w * best.h)) best = { ...c, w, h }
  }
  if (!best) return null
  // (Seen from behind, a round lamp covers less of its square than a square one.)
  const face = best.tris.reduce((s, [a, b, c]) => s + Math.abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2, 0)
  const even = Math.abs(best.w - best.h) < 0.15 * best.w, cover = face / (best.w * best.h)
  const round = even && Math.min(Math.abs(cover - 0.785), Math.abs(cover - 1.57)) < 0.09 ? 1 : 0
  const w = best.w > WIDE && !round ? Math.max(WIDE * 0.7, best.w * 0.3) : best.w
  const x = best.hi[0] - w / 2
  // Out at the lamp's own face there (one that wraps round the corner falls back).
  let z = null
  for (const t of best.tris) for (const v of t) if (v[0] > best.hi[0] - w - 0.01 && (z == null || (v[2] - z) * way > 0)) z = v[2]
  return [x, (best.lo[1] + best.hi[1]) / 2, z, w, best.h, round]
}

export function signals(data) {
  // (A car without trim of its own, a service vehicle, has its headlights in the same colours as the rest.)
  const glass = new Set()
  for (const m of data.models) for (const n of data.trimOf?.[m.id]?.lights ?? []) if (m.pieces[n]) glass.add(m.pieces[n].look.c)
  const out = {}
  for (const model of data.models) {
    if (model.kind !== 'car' || !data.wheelsOf?.[model.id]) continue
    const heads = data.trimOf?.[model.id]?.lights
    const back = [], front = []
    let lo = 9, hi = -9
    model.pieces.forEach((piece, n) => {
      const g = data.geos[piece.g]
      if (!g?.pos || !g.idx) return
      const red = piece.look.c === TAIL && !(model.paint ?? []).includes(n), lit = heads ? heads.includes(n) : glass.has(piece.look.c)
      const p = []
      for (let i = 0; i < g.pos.length; i += 3) {
        const v = apply(piece.m, g.pos[i], g.pos[i + 1], g.pos[i + 2])
        p.push(v); lo = Math.min(lo, v[2]); hi = Math.max(hi, v[2])
      }
      if (!red && !lit) return
      const group = piece.group != null ? g.groups?.[piece.group] : null
      const from = group ? group.start : 0, to = group ? group.start + group.count : g.idx.length
      for (let t = from; t + 2 < to; t += 3) (red ? back : front).push([p[g.idx[t]], p[g.idx[t + 1]], p[g.idx[t + 2]]])
    })
    const b = outer(lamps(back), lo, -1), f = outer(lamps(front), hi, 1)
    if (b || f) out[model.id] = { ...(b ? { back: b } : {}), ...(f ? { front: f } : {}) }
  }
  return out
}
