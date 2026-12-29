// Keeps every car's brakes with its wheels. The web game draws the discs and calipers with the car's body, a
// hair behind the spokes: in Roblox the body rides on springs (shared/Suspension), and each dip pushed them
// out through the wheel as dark rings (Studio, 2026-12-29). So whatever's drawn right inside a wheel is told
// apart from the body here, and shared/Models/Wheels puts it where the wheels stand, whatever the body does.
//
//   data.brakesOf[car] = the car's pieces that are nothing but brakes

import { axles, apply, bits } from './wells.mjs'

const INSIDE = 0.72 // of the tyre's radius: brakes reach no further out

// Just these triangles of a shape, as a shape of its own.
function part(g, idx) {
  const now = new Map(), pos = [], nrm = [], uv = g.uv ? [] : null, col = g.col ? [] : null
  const step = g.col ? g.col.length / (g.pos.length / 3) : 0
  const all = idx.map((i) => {
    if (!now.has(i)) {
      now.set(i, now.size)
      pos.push(...g.pos.slice(i * 3, i * 3 + 3))
      nrm.push(...g.nrm.slice(i * 3, i * 3 + 3))
      uv?.push(...g.uv.slice(i * 2, i * 2 + 2))
      col?.push(...g.col.slice(i * step, (i + 1) * step))
    }
    return now.get(i)
  })
  return { type: 'BufferGeometry', params: {}, pos, nrm, ...(uv ? { uv } : {}), ...(col ? { col } : {}), idx: all }
}

export function freeBrakes(data, report) {
  data.brakesOf = {}
  const byId = new Map(data.models.map((m) => [m.id, m]))
  for (const model of data.models) {
    // (A car's mods too: one that draws a piece of the car again draws the brakes in it again.)
    const mod = /^(?:mod|panel):([^:]+):/.exec(model.id)
    const car = byId.get(mod ? mod[1] : model.id), wheels = data.wheelsOf?.[car?.id]
    if (!wheels || model.id.startsWith('bike:')) continue
    const ends = axles(car, wheels, data.geos).map((e) => ({ ...e, ...e.wide }))
    if (!ends.length) continue
    const skip = new Set(mod ? [] : wheels), brakes = []
    let freed = 0
    for (const [n, piece] of [...model.pieces.entries()]) {
      const g = data.geos[piece.g]
      if (skip.has(n) || g?.type !== 'BufferGeometry' || !g.pos || !g.idx) continue
      const group = piece.group != null ? g.groups?.[piece.group] : null
      const idx = group ? g.idx.slice(group.start, group.start + group.count) : g.idx
      const used = new Set(idx), brake = new Set()
      for (const list of bits(g.pos, idx)) {
        if (!used.has(list[0])) continue
        const pts = list.map((i) => apply(piece.m, g.pos[i * 3], g.pos[i * 3 + 1], g.pos[i * 3 + 2]))
        if (ends.some((e) => pts.every(([x, y, z]) => x > e.lo && x < e.hi && Math.hypot(y - e.y, z - e.z) < e.r * INSIDE))) list.forEach((i) => brake.add(i))
      }
      if (!brake.size) continue
      const theirs = [], rest = []
      for (let t = 0; t + 2 < idx.length; t += 3) (brake.has(idx[t]) ? theirs : rest).push(idx[t], idx[t + 1], idx[t + 2])
      // (A mod that's all inside the wheel is a set of rims: its own business.)
      if (!theirs.length || (mod && !rest.length)) continue
      freed++
      if (!rest.length) {
        brakes.push(n)
        continue
      }
      data.geos.push(part(g, rest))
      const { group: _, ...own } = piece
      model.pieces[n] = { ...own, g: data.geos.length - 1 }
      // (The car's own are still there under its mods.)
      if (mod) continue
      data.geos.push(part(g, theirs))
      model.pieces.push({ ...own, g: data.geos.length - 1 })
      brakes.push(model.pieces.length - 1)
    }
    if (brakes.length) data.brakesOf[model.id] = brakes
    report?.(model.id, { freed, brakes })
  }
}
