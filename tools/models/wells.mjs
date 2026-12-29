// Tucks every car's wheels in: the black half disc drawn on its side behind each tyre is made smaller than
// the tyre, and the lip or flare round it hugs it, so the paint comes right up to the rubber and nothing dark
// shows round it, standing or moving on its springs (Kegan, 2026-12-28: "I don't like seeing the
// suspension"). The web game draws them a fifth bigger than the tyre.

// How far out a well reaches, of its tyre's radius (behind the rubber, past the rim).
const REACH = 0.84
// And its half below the axle (it goes up and down with the body, so it stops shorter).
const BELOW = 0.72
// And how close round the tyre a lip or a flare over it comes.
const HUG = 1.01
const PAINTED = 0.2 // a well's darker than this (its brightest channel, of 1)

const round = (v) => Math.round(v * 1e5) / 1e5
export const apply = (m, x, y, z) => [m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13], m[2] * x + m[6] * y + m[10] * z + m[14]]
const bright = (c) => { const n = parseInt(String(c ?? '#ffffff').slice(1), 16); return Math.max(n >> 16, (n >> 8) & 255, n & 255) / 255 }

function invert(m) {
  const [a, b, c, , d, e, f, , g, h, i] = m
  const A = e * i - f * h, B = f * g - d * i, C = d * h - e * g, det = a * A + b * B + c * C
  return (x, y, z) => {
    x -= m[12]; y -= m[13]; z -= m[14]
    return [(A * x + B * y + C * z) / det, ((c * h - b * i) * x + (a * i - c * g) * y + (b * g - a * h) * z) / det, ((b * f - c * e) * x + (c * d - a * f) * y + (a * e - b * d) * z) / det]
  }
}

// The axle ends: { side, y, z, r, wide: how far in and out it reaches } of each tyre, from the car's wheel pieces.
export function axles(model, wheels, geos) {
  const at = []
  for (const w of wheels) {
    const piece = model.pieces[w], g = geos[piece?.g]
    if (!g?.pos) continue
    const lo = [9, 9, 9], hi = [-9, -9, -9]
    for (let i = 0; i < g.pos.length; i += 3) apply(piece.m, g.pos[i], g.pos[i + 1], g.pos[i + 2]).forEach((v, k) => { lo[k] = Math.min(lo[k], v); hi[k] = Math.max(hi[k], v) })
    const r = (hi[1] - lo[1]) / 2, x = (lo[0] + hi[0]) / 2
    // (A tyre: round seen from the side, off to one side of the car.)
    if (r < 0.03 || Math.abs((hi[2] - lo[2]) / 2 - r) > r * 0.12 || Math.abs(x) < r * 0.3) continue
    const c = { side: Math.sign(x), y: (lo[1] + hi[1]) / 2, z: (lo[2] + hi[2]) / 2, r, wide: { lo: lo[0], hi: hi[0] } }
    const same = at.find((o) => o.side === c.side && Math.hypot(o.y - c.y, o.z - c.z) < c.r)
    if (!same) at.push(c)
    else if (c.r > same.r) Object.assign(same, c)
  }
  return at
}

// The separate bits of a mesh: lists of its points, joined where triangles share them.
export function bits(pos, idx) {
  const first = new Map(), root = new Int32Array(pos.length / 3)
  for (let i = 0; i < root.length; i++) {
    const key = `${Math.round(pos[i * 3] * 1e4)},${Math.round(pos[i * 3 + 1] * 1e4)},${Math.round(pos[i * 3 + 2] * 1e4)}`
    if (!first.has(key)) first.set(key, i)
    root[i] = first.get(key)
  }
  const find = (i) => { while (root[i] !== i) i = root[i] = root[root[i]]; return i }
  for (let t = 0; t + 2 < idx.length; t += 3) { const a = find(idx[t]); root[find(idx[t + 1])] = a; root[find(idx[t + 2])] = a }
  const out = new Map()
  for (let i = 0; i < root.length; i++) { const r = find(i); if (!out.has(r)) out.set(r, []); out.get(r).push(i) }
  return [...out.values()]
}

// What a bit (its points, where they stand) is to one of the axle ends: its well, or the lip or flare
// arching over its tyre. And how much smaller it's to be.
function wellAt(pts, ends) {
  let lo = 9, hi = -9
  for (const p of pts) { lo = Math.min(lo, p[0]); hi = Math.max(hi, p[0]) }
  for (const e of ends) {
    if (lo * e.side <= 0 || hi * e.side <= 0) continue
    let far = 0, near = 9, back = 9, front = -9, top = -9
    for (const [, y, z] of pts) {
      const d = Math.hypot(y - e.y, z - e.z) / e.r
      far = Math.max(far, d); near = Math.min(near, d)
      back = Math.min(back, (z - e.z) / e.r); front = Math.max(front, (z - e.z) / e.r); top = Math.max(top, (y - e.y) / e.r)
    }
    const deep = (hi - lo) / e.r
    // (One end of a lip on its own: as far off the axle all the way up.)
    if (near > 1 && far < 1.35 && far - near < 0.1 && deep < 0.15 && top > 0.3) {
      const steps = new Map()
      for (const [, y, z] of pts) {
        const n = Math.round(Math.atan2(z - e.z, y - e.y) / 0.12), d = Math.hypot(y - e.y, z - e.z) / e.r
        const [least, most] = steps.get(n) ?? [9, 0]
        steps.set(n, [Math.min(least, d), Math.max(most, d)])
      }
      const mid = [...steps.values()].map(([least, most]) => (least + most) / 2)
      if (mid.length >= 3 && Math.max(...mid) - Math.min(...mid) < 0.025) return { end: e, k: HUG / near, well: false }
    }
    if (back > -0.6 || front < 0.6 || far <= REACH || far > 1.5) continue
    // (The well: from the axle out, over the top.)
    if (near < 0.3 && top > 0.75 && deep < 0.45) return { end: e, k: REACH / far, well: true }
    // (A thin lip or a flare, all the way over.)
    if (near > 0.8 && top > 0.75 && far - near < 0.45 && deep < 0.5) {
      return { end: e, k: near > 1 ? HUG / near : (HUG + 0.08) / far, well: false }
    }
  }
  return null
}

export function tuckWells(data, report) {
  for (const model of data.models) {
    const wheels = data.wheelsOf?.[model.id]
    if (!wheels) continue
    const ends = axles(model, wheels, data.geos), skip = new Set(wheels)
    let wells = 0, lips = 0
    model.pieces.forEach((piece, n) => {
      const g = data.geos[piece.g]
      if (skip.has(n) || !g?.pos || !g.idx || !ends.length) return
      const group = piece.group != null ? g.groups?.[piece.group] : null
      const idx = group ? g.idx.slice(group.start, group.start + group.count) : g.idx
      const used = new Set(idx)
      const at = (i) => apply(piece.m, g.pos[i * 3], g.pos[i * 3 + 1], g.pos[i * 3 + 2])
      let pos = null, back = null
      const under = [] // the wells' points, by number, with the axle they're round
      for (const list of bits(g.pos, idx)) {
        if (!used.has(list[0]) || list.length < 6) continue
        const pts = list.map(at), hit = wellAt(pts, ends)
        if (!hit || hit.k >= 1 || (hit.well && bright(piece.look?.c) > PAINTED)) continue
        const { k } = hit, { y, z } = hit.end
        pos ??= [...g.pos]
        back ??= invert(piece.m)
        list.forEach((i, j) => {
          const p = [pts[j][0], y + (pts[j][1] - y) * k, z + (pts[j][2] - z) * k]
          back(...p).forEach((v, c) => { pos[i * 3 + c] = round(v) })
          if (hit.well) under[i] = [p, hit.end]
        })
        if (hit.well) wells++
        else lips++
      }
      if (!pos) return
      // The well goes on round under the axle, so it's dark behind the spokes all the way (it was half a
      // disc, with the paint of the sill showing through the bottom of the wheel).
      const nrm = [...g.nrm], uv = g.uv ? [...g.uv] : null, all = [...idx], now = new Map()
      for (let t = 0; t + 2 < idx.length; t += 3) {
        if (!under[idx[t]]) continue
        const tri = [idx[t], idx[t + 1], idx[t + 2]].map((i) => {
          if (!now.has(i)) {
            const [p, { y, z }] = under[i], k = -BELOW / REACH
            now.set(i, pos.length / 3)
            pos.push(...back(p[0], y + Math.max(p[1] - y, 0) * k, z - (p[2] - z) * k).map(round))
            nrm.push(g.nrm[i * 3], g.nrm[i * 3 + 1], g.nrm[i * 3 + 2])
            uv?.push(g.uv[i * 2], g.uv[i * 2 + 1])
          }
          return now.get(i)
        })
        all.push(tri[0], tri[2], tri[1])
      }
      // (Shapes are shared between cars: this one gets its own.)
      const { groups, ...own } = g
      data.geos.push({ ...own, pos, nrm, ...(uv ? { uv } : {}), idx: all })
      piece.g = data.geos.length - 1
      delete piece.group
    })
    report?.(model.id, { ends: ends.length, wells, lips })
  }
}
