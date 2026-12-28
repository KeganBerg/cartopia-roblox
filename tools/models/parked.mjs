// Town buildings, better than the web draws them (Roblox only): run on the export before it's
// converted (build.mjs loadModels).
//
// 1. Cars, buses and fire engines parked at town buildings. The web parks a car made of plain boxes on the
//    parking decks, showroom floors and lots of a dozen buildings (BlockCar), and a box bus at the
//    schools (SchoolBus) and box engines at the fire station, so it needn't draw forty real cars
//    in a tower. Here each becomes one of
//    the game's own cars, joined into one light mesh per material: detailed, and fewer parts than
//    the boxes were.
// 2. Fences. The web draws the sports courts' fences and nets, and the garden centre's fence, as a
//    thin solid sheet. Here they're woven wire you can see through.
// 3. Every vehicle's pieces are marked (`vehicle`: which of the model's it is), the web's own detailed
//    cars' too: they stay together, and server/TownView stands them on a raised yard as one.

import { MeshoptSimplifier } from 'meshoptimizer'

await MeshoptSimplifier.ready

// ---------------------------------------------------------------------------------------------
// Parked cars

// Everyday cars for lots and garages; low, sporty ones for the tuner shop's floors; ones with a roof
// where a car stands half out of a door (an open one looked cut in two).
const EVERYDAY = ['civic', 'trail', 'pip', 'hotshot', 'woodie', 'miata']
const SPORTY = ['gtr', 'rally', 'miata', 'charger', 'lambo', 'hotshot']
const ROOFED = ['civic', 'hotshot', 'pip', 'woodie']
// A one-car workshop's car stood so far inside its shut wall that only its bumper showed: it noses
// out of the bay, down on the apron. The market's, noses through a wall, stand along their decks
// instead, whole (walk.mjs mendBuilding widens those). How far out and down (web units; a merged block is that much
// bigger all round, its cars car-sized).
const NOSED = { out: 0.42, down: 0.1, cars: ROOFED }
const SPOTS = {
  carwash: NOSED, tires: NOSED, lube: NOSED, bodyshop: NOSED, parts: NOSED,
  market: { out: 0.21, past: 0.22, down: 0, along: true },
  tuner: { out: 0, down: 0, cars: SPORTY },
}

// What stands in for what: the box that starts it, how many pieces it was, its middle's height and
// place along the car, and how wide and long its stand-in may be (web units).
const VEHICLES = [
  { box: [0.36, 0.11, 0.66], pieces: 13, y: 0.105, z: 0, fit: [0.39, 0.7], cars: EVERYDAY },
  { box: [0.44, 0.4, 1.12], pieces: 15, y: 0.3, z: -0.06, fit: [0.56, 1.24], cars: ['schoolbus'], keep: true },
  { box: [0.72, 0.5, 1.2], pieces: 12, y: 0.42, z: 0, fit: [0.8, 1.35], cars: ['fireline'], keep: true },
  // (Set back a little: its nose stays where the box's was, on the lot the city keeps for it.)
  { box: [0.6, 0.42, 0.95], pieces: 6, y: 0.34, z: 0.11, fit: [0.72, 1.2], cars: ['fireline'], keep: true },
  // The vet's and the post office's vans, and the bus depot's buses: the city's own.
  { box: [0.38, 0.36, 0.6], pieces: 11, y: 0.26, z: -0.09, fit: [0.42, 0.86], cars: ['svc:boxtruck'], trim: { '#ef6c00': { vet: '#43a047', postoffice: '#1565c0' } } },
  { box: [0.44, 0.24, 1.3], pieces: 12, y: 0.2, z: 0, fit: [0.5, 1.36], cars: ['svc:bus'], trim: { '#fbc02d': { busdepot: '#fafafa' } } },
]
// The tuner's round tower has cars on its topmost floor, right under the roof, which they stuck
// up through: that floor stands empty.
const underRoof = (model, geos) => {
  if (model.id !== 'tuner' || (model.level ?? 1) < 7) return Infinity
  return Math.max(...model.pieces.filter((p) => isBox(geos[p.g], VEHICLES[0].box)).map((p) => p.m[13])) - 0.01
}

// Looks a parked car doesn't need apart: every dark rubber and trim one black, every bright metal
// one chrome.
const DARK = { c: '#1c1c1e', o: 1, met: 0, rough: 0.9 }
const CHROME = { c: '#d5dbde', o: 1, met: 0.5, rough: 0.3 }
const DULL = new Set(['#161616', '#1c1c1e', '#26282b', '#3a3733', '#4a4d52', '#546e7a'])
const BRIGHT = new Set(['#cfd8dc', '#e6e8ea'])

// Triangles a whole parked car may have, how many the smallest piece keeps, and how far a
// simplified surface may stray (share of the mesh's size).
const CAR_TRIS = 2600
// (A bus or fire engine more, or its mirrors lose their arms and its ladder its rungs.)
const BIG_TRIS = 7000
const LEAST_TRIS = 60
const STRAY = 0.03

const point = (e, x, y, z) => [0, 1, 2].map((k) => e[k] * x + e[4 + k] * y + e[8 + k] * z + e[12 + k])
const turn = (e, x, y, z) => {
  const n = [0, 1, 2].map((k) => e[k] * x + e[4 + k] * y + e[8 + k] * z)
  const l = Math.hypot(...n) || 1
  return n.map((v) => v / l)
}
const flipped = (e) => e[0] * (e[5] * e[10] - e[6] * e[9]) - e[4] * (e[1] * e[10] - e[2] * e[9]) + e[8] * (e[1] * e[6] - e[2] * e[5]) < 0
const boxOf = (geo) => (geo.type === 'BoxGeometry' ? [geo.params.width, geo.params.height, geo.params.depth] : null)
const isBox = (geo, size) => boxOf(geo)?.every((x, k) => Math.abs(x - size[k]) < 1e-3) ?? false
// A colour, darker (by: how much of it is left).
const shade = (c, by) => '#' + [1, 3, 5].map((i) => Math.round(parseInt(c.slice(i, i + 2), 16) * by).toString(16).padStart(2, '0')).join('')
// The body's paint, and the shadowed panels under it.
const UNDER = 0.8

// A car as a few meshes, one per material, standing on y = 0 about its own middle and turned like
// the web's (nose to +z): { size, subs: [{ tone, look, geo }] }. tone: how much of the paint's
// colour it wears (null: a colour of its own); geo: its place among the shapes.
function parkedCar(data, id, trianglesOf, mul) {
  const tris = id === 'fireline' || id === 'schoolbus' || id.startsWith('svc:') ? BIG_TRIS : CAR_TRIS
  const model = data.models.find((m) => m.kind === 'car' && m.id === id)
  if (!model) throw new Error(`parked: no car ${id} in the export`)
  const groups = new Map()
  model.pieces.forEach((piece, i) => {
    const geo = data.geos[piece.g]
    const e = piece.m
    const flip = flipped(e)
    for (const sub of trianglesOf(geo, piece.group)) {
      let look = sub.color ? { ...piece.look, c: mul(piece.look.c, sub.color) } : piece.look
      if (look.o === 1 && DULL.has(look.c)) look = DARK
      else if (look.o === 1 && BRIGHT.has(look.c)) look = CHROME
      const coat = model.paint?.indexOf(i) ?? -1
      const tone = coat < 0 ? null : coat === 0 ? 1 : UNDER
      const key = `${tone}|${JSON.stringify(look)}`
      if (!groups.has(key)) groups.set(key, { tone, look, pos: [], nrm: [], idx: [] })
      const g = groups.get(key)
      const at = new Map()
      for (let k = 0; k < sub.idx.length; k += 3) {
        for (const c of flip ? [0, 2, 1] : [0, 1, 2]) {
          const v = sub.idx[k + c]
          if (!at.has(v)) {
            at.set(v, g.pos.length / 3)
            g.pos.push(...point(e, geo.pos[v * 3], geo.pos[v * 3 + 1], geo.pos[v * 3 + 2]))
            g.nrm.push(...(geo.nrm ? turn(e, geo.nrm[v * 3], geo.nrm[v * 3 + 1], geo.nrm[v * 3 + 2]) : [0, 1, 0]))
          }
          g.idx.push(at.get(v))
        }
      }
    }
  })
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
  for (const g of groups.values()) {
    for (let v = 0; v < g.pos.length; v++) {
      lo[v % 3] = Math.min(lo[v % 3], g.pos[v])
      hi[v % 3] = Math.max(hi[v % 3], g.pos[v])
    }
  }
  const mid = [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]
  const total = [...groups.values()].reduce((n, g) => n + g.idx.length / 3, 0)
  const subs = [...groups.values()].map((g) => {
    for (let v = 0; v < g.pos.length; v++) g.pos[v] -= mid[v % 3]
    const want = Math.max(LEAST_TRIS, Math.round((tris * g.idx.length) / 3 / total)) * 3
    const idx = g.idx.length > want ? simplify(g, want) : g.idx
    data.geos.push({ type: 'BufferGeometry', params: {}, pos: g.pos, nrm: g.nrm, idx, simple: true })
    return { tone: g.tone, look: g.look, geo: data.geos.length - 1 }
  })
  return { size: hi.map((x, k) => x - lo[k]), subs }
}

// Neighbouring corners at one place count as one while simplifying, so no seam opens between them.
function simplify(g, want) {
  const at = new Map(), pos = [], to = [], from = []
  for (let v = 0; v < g.pos.length; v += 3) {
    const k = `${Math.round(g.pos[v] * 1e4)},${Math.round(g.pos[v + 1] * 1e4)},${Math.round(g.pos[v + 2] * 1e4)}`
    if (!at.has(k)) {
      at.set(k, pos.length / 3)
      from.push(v / 3)
      pos.push(g.pos[v], g.pos[v + 1], g.pos[v + 2])
    }
    to.push(at.get(k))
  }
  const [idx] = MeshoptSimplifier.simplify(new Uint32Array(g.idx.map((v) => to[v])), new Float32Array(pos), 3, want, STRAY, [])
  return Array.from(idx, (v) => from[v])
}

// ---------------------------------------------------------------------------------------------
// Woven wire

// A diamond of the mesh, corner to corner, and a wire's width (web units).
const DIAMOND = 0.075
const WIRE = 0.009
// A net's are finer.
const NET = { diamond: 0.045, wire: 0.007 }

// A w by h panel of wire standing on the x and y axes about its own middle, seen from both sides.
export function wirePanel(w, h, { diamond = DIAMOND, wire = WIRE } = {}) {
  const pos = [], nrm = [], idx = []
  const half = [w / 2, h / 2]
  const lift = wire / 4
  // One wire, from a to b, on the side facing `s`.
  const strip = (a, b, side, z) => {
    const l = Math.hypot(b[0] - a[0], b[1] - a[1])
    if (l < wire * 2) return
    const across = [(-(b[1] - a[1]) / l) * (wire / 2), ((b[0] - a[0]) / l) * (wire / 2)]
    const base = pos.length / 3
    for (const [p, s] of [[a, -1], [b, -1], [b, 1], [a, 1]]) {
      pos.push(Math.max(-half[0], Math.min(half[0], p[0] + across[0] * s)), Math.max(-half[1], Math.min(half[1], p[1] + across[1] * s)), z)
      nrm.push(0, 0, side)
    }
    const quad = side > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]
    idx.push(...quad.map((v) => v + base))
  }
  // Whole diamonds along the panel, so its two ends match.
  const step = w / Math.max(1, Math.round(w / diamond))
  for (const way of [1, -1]) {
    for (let x0 = -half[0] - Math.ceil(h / step) * step; x0 < half[0]; x0 += step) {
      // y runs up from the bottom as x runs along, cut where the panel ends.
      const t0 = Math.max(0, -half[0] - x0), t1 = Math.min(h, half[0] - x0)
      if (t1 - t0 < 1e-6) continue
      const a = [way * (x0 + t0), -half[1] + t0], b = [way * (x0 + t1), -half[1] + t1]
      for (const side of [1, -1]) strip(a, b, side, side * lift + way * (lift / 2))
    }
  }
  return { type: 'BufferGeometry', params: {}, pos, nrm, idx }
}

const STEEL_WIRE = { c: '#b0bec5', o: 1, met: 0, rough: 0.6 }
const GREEN_WIRE = { c: '#2e7d32', o: 1, met: 0, rough: 0.7 }
const WHITE_NET = { c: '#eceff1', o: 1, met: 0, rough: 0.9 }

// The solid sheets each building's fences are drawn as (their colour, and thinner than this), and
// the wire each becomes.
const THIN = 0.012
const SHEETS = {
  court: [{ c: '#b0bec5', look: STEEL_WIRE }],
  tennis: [{ c: '#1b5e20', look: GREEN_WIRE, y: 0.323, h: 0.55 }, { c: '#37474f', look: WHITE_NET, wire: NET }],
  market: [{ c: '#a5d6a7', look: GREEN_WIRE }],
}

// The basketball court's side fences were two bare rails that stopped half way, with a post standing
// on its own past them: the rails run on to that post, with wire between them.
const SIDE_RAIL = [0.012, 0.012, 0.6]
const SIDE = { h: 0.5, long: 2, out: 0.025 }

// ---------------------------------------------------------------------------------------------

// The web's own detailed cars in a model: a body's pieces all share one place, and four tyres with
// their rims follow it. What rides on the roof (a light bar, a taxi sign) goes with them.
const isTyre = (p) => p.look.c === '#1c1c1e' && p.look.rough > 0.9
const RIDERS = 8
function markCars(model, data, n) {
  const list = model.pieces
  for (let i = 1; i < list.length; i++) {
    if (!isTyre(list[i]) || list[i].vehicle || isTyre(list[i - 1])) continue
    const body = list[i - 1].m
    let from = i - 1
    while (from > 0 && !list[from - 1].vehicle && list[from - 1].m.every((x, k) => Math.abs(x - body[k]) < 1e-6)) from--
    let to = i, tyres = 0
    for (; to < list.length && tyres < 4; to++) if (isTyre(list[to])) tyres++
    if (i - from < 8 || tyres < 4 || to - i > 10) continue
    // (The last tyre's rim.)
    to++
    const at = body.slice(12, 15)
    const size = Math.hypot(body[0], body[1], body[2])
    for (let k = to; k < Math.min(list.length, to + RIDERS); k++) {
      const m = list[k].m
      const box = boxOf(data.geos[list[k].g])
      if (!box || Math.max(...box) > 0.5 || Math.hypot(m[12] - at[0], m[14] - at[2]) > 0.35 * size || m[13] - at[1] < 0.3 * size || m[13] - at[1] > 1.1 * size) break
      to = k + 1
    }
    n++
    const fit = FITTED[model.id]
    const t = fit && !model.block && (model.level ?? 1) >= (fit.from ?? 1) ? fit : null
    for (let k = from; k < to; k++) {
      const m = t ? list[k].m.map((x, j) => (j < 12 ? x * t.s : j < 15 ? at[j - 12] + (x - at[j - 12]) * t.s + t.move[j - 12] : x)) : list[k].m
      list[k] = { ...list[k], m, vehicle: n }
    }
    i = to - 1
  }
}
// Cars too big for where the web parks them (single buildings; a block has the room): the police
// car hung over the edge of the lot, the villa's stood against its cypress and off its gravel.
const FITTED = {
  police: { s: 0.84, move: [0, 0, -0.03] },
  villa: { from: 7, s: 0.8, move: [0, 0, 0] },
  // (The dyno's nose hung over the pavement; the drive-in's stood in each other.)
  dynolab: { s: 0.86, move: [0, 0, -0.05] },
  cinema: { s: 0.82, move: [-0.06, 0, 0] },
}

// Single pieces the web draws that didn't come over well, seen up close in Studio (2026-12-28).
const TURF = { c: '#5fa04a', o: 1, met: 0, rough: 1 }
const OPEN_BAY = { c: '#263238', o: 1, met: 0, rough: 1 }
function mend(model, data, piece) {
  // The sports field turned to snow with the yard round it, and its white lines were lost.
  if (model.id === 'highschool' && piece.m[13] > 0.07 && (piece.look.tex === 'grassTex' || piece.look.c === data.grass)) return { ...piece, look: TURF }
  // From level 7 a second engine stands in the other bay, which was drawn shut.
  if (model.id === 'firehouse' && (model.level ?? 1) >= 7 && piece.look.tex === 'shutterTex') return { ...piece, look: OPEN_BAY }
  // The umpire's chair stood in the fence.
  if (model.id === 'tennis') {
    const box = boxOf(data.geos[piece.g])
    if (box && ((piece.look.c === '#2e7d32' && Math.max(...box) < 0.5) || isBox(data.geos[piece.g], [0.16, 0.02, 0.02]))) return { ...piece, m: piece.m.map((x, k) => (k === 12 ? x - 0.13 : x)) }
  }
  return piece
}

export function parkCars(data, trianglesOf, mul) {
  const cars = new Map()
  const carOf = (id) => {
    if (!cars.has(id)) cars.set(id, parkedCar(data, id, trianglesOf, mul))
    return cars.get(id)
  }
  const wires = new Map()
  const wireGeo = (w, h, opt) => {
    const k = `${w.toFixed(3)}|${h.toFixed(3)}|${opt ? 'net' : ''}`
    if (!wires.has(k)) wires.set(k, data.geos.push(wirePanel(w, h, opt)) - 1)
    return wires.get(k)
  }
  for (const model of data.models) {
    if (model.kind !== 'building') continue
    // This model's vehicles so far (each one's number).
    let parked = 0
    const out = []
    const sheets = SHEETS[model.id]
    const roof = underRoof(model, data.geos)
    const [, tall, deep] = model.block ? model.block.split('x').map(Number) : [1, 1, 1]
    let n = 0
    for (let i = 0; i < model.pieces.length; i++) {
      const piece = model.pieces[i]
      const geo = data.geos[piece.g]
      const v = VEHICLES.find((q) => isBox(geo, q.box))
      if (v) {
        i += v.pieces - 1
        const spot = SPOTS[model.id]
        if (piece.m[13] > roof) continue
        const list = spot?.cars ?? v.cars
        const car = carOf(list[(n++ + model.id.length) % list.length])
        const s = Math.min(v.fit[0] / car.size[0], v.fit[1] / car.size[2])
        // (The box's own turn and place, taken down to the ground under the middle of the car.)
        // A merged block stretches some boxes: a vehicle keeps its shape.
        const e = piece.m
        const grown = [0, 4, 8].map((c) => Math.hypot(e[c], e[c + 1], e[c + 2]))
        const even = Math.min(...grown)
        const m = e.map((x, k) => (k < 12 ? (x * s * even) / grown[k >> 2] : x))
        for (let k = 0; k < 3; k++) m[12 + k] = e[12 + k] - e[4 + k] * (v.y + (spot?.down ?? 0) * tall) - e[8 + k] * (v.z - (spot?.out ?? 0) * deep - (spot?.past ?? 0))
        if (spot?.along) for (let k = 0; k < 3; k++) [m[k], m[8 + k]] = [-m[8 + k], m[k]]
        parked++
        const lookFor = (sub) => {
          if (sub.tone && !v.keep) return { ...sub.look, c: shade(piece.look.c, sub.tone) }
          const c = v.trim?.[sub.look.c]?.[model.id]
          return c ? { ...sub.look, c } : sub.look
        }
        for (const sub of car.subs) out.push({ g: sub.geo, m, look: lookFor(sub), vehicle: parked })
        continue
      }
      const size = sheets && !piece.look.text && boxOf(geo)
      const sheet = size && sheets.find((q) => q.c === piece.look.c && Math.min(size[0], size[2]) < THIN)
      if (sheet) {
        // The panel at its true size (a merged block stretches its sheets), its long side along x.
        const e = piece.m
        const s = [0, 4, 8].map((c) => Math.hypot(e[c], e[c + 1], e[c + 2]))
        const alongZ = size[2] > size[0]
        const w = alongZ ? size[2] * s[2] : size[0] * s[0]
        const h = sheet.h ?? size[1] * s[1]
        const axis = (c, by) => [e[c] / by, e[c + 1] / by, e[c + 2] / by]
        const X = axis(alongZ ? 8 : 0, alongZ ? s[2] : s[0]), Y = axis(4, s[1]), Z = axis(alongZ ? 0 : 8, alongZ ? -s[0] : s[2])
        const wire = (sx, sz) => {
          out.push({ g: wireGeo(w, h, sheet.wire), m: [...X, 0, ...Y, 0, ...Z, 0, e[12] * sx, sheet.y ?? e[13], e[14] * sz, 1], look: sheet.look })
        }
        wire(1, 1)
        // (The tennis club's front and right had bare rails: the same wire, across from the back's and left's.)
        if (sheet.y) wire(alongZ ? -1 : 1, alongZ ? 1 : -1)
        continue
      }
      if (model.id === 'court' && isBox(geo, SIDE_RAIL)) {
        const e = [...piece.m]
        for (let k = 0; k < 3; k++) {
          e[12 + k] += (e[8 + k] * SIDE_RAIL[2] * (SIDE.long - 1)) / 2
          e[8 + k] *= SIDE.long
        }
        out.push({ ...piece, m: e })
        // (Once a side, from its lower rail.)
        const low = !out.some((q) => q !== out[out.length - 1] && q.g === piece.g && q.m[12] === e[12] && q.m[14] === e[14])
        if (low) {
          const deep = Math.hypot(e[8], e[9], e[10])
          const w = SIDE_RAIL[2] * deep
          out.push({ g: wireGeo(w, SIDE.h), m: [0, 0, 1, 0, 0, 1, 0, 0, -1, 0, 0, 0, e[12] + Math.sign(e[12]) * SIDE.out, e[13] + SIDE.h / 2, e[14], 1], look: STEEL_WIRE })
        }
        continue
      }
      out.push(piece)
    }
    model.pieces = out.map((p) => mend(model, data, p))
    markCars(model, data, parked)
  }
}
