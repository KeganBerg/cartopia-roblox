// The driver's door of every car people can get in, cut out of its own drawing so it can swing
// open (client/CarDoor): "door:<car>" is the door (its paint, trim, glass, handle and the lining
// inside it) and "shell:<car>" what the car's parts leave when it's out of them. Neither is drawn
// until someone gets in or out, so a car standing or driving costs what it always has.
//
// Where the door goes is read off the car seen square from the driver's side: behind the front
// wheel's arch, ahead of the pillar behind the driver, up from the sill to the top of the side
// glass, its front edge leaning with the windscreen's. An open car's stops at the top of its body.

const STEP = 0.004
const Z0 = -1.2
const COLS = 600, ROWS = 260
// Doors a side view can't find by itself (a cab over its own front wheel, a door above a tank's tracks, one
// lower than the driver's seat), put where the car's own drawing has its lines: its front and back edge, its
// foot, the belt and the top of its window (none: an open car), and a spot in the window ahead of its pillar. Where
// the window's own front edge isn't a clear stretch of glass, that too, at the belt and at the top (za, zb), and its back
// edge where the pillar behind it stays with the car (zr). `proud`: trim that lies too close on what's under it, which
// came through it once cut (the white of a race number's disc): stood out a hair.
const AT = {
  tomahawk: { d0: 0.045, d1: -0.184, sill: 0.404, belt: 0.486, top: 0.602, zw: -0.12 },
  firebolt: { d0: 0.033, d1: -0.248, sill: 0.222 },
  keibox: { d0: 0.45, d1: 0.115, sill: 0.256, belt: 0.352, top: 0.618, zw: 0.25 },
  fireline: { d0: 0.62, d1: 0.272, sill: 0.35, belt: 0.418, top: 0.672, zw: 0.52, za: 0.612, zb: 0.59 },
  parcelrocket: { d0: 0.474, d1: 0.149, sill: 0.284, belt: 0.412, top: 0.64, zw: 0.25, za: 0.455, zb: 0.275, zr: 0.2 },
  hayloft: { d0: 0.12, d1: -0.2, sill: 0.236 },
  doppler: { d0: 0.21, d1: -0.13, sill: 0.156, belt: 0.36, top: 0.522, zw: 0.02, za: 0.19, zb: 0.095, zr: -0.07 },
  phantasm: { d0: 0.2, d1: -0.058, sill: 0.125, zr: -0.008 },
  masquerade: { d0: 0.185, d1: -0.17, sill: 0.118, belt: 0.298, top: 0.488, zw: 0, proud: '#fff3d6' },
  'svc:police': { d0: 0.236, d1: -0.118, sill: 0.16, belt: 0.432, top: 0.664, zw: 0.05, za: 0.215, zb: 0.1, zr: -0.06 },
}
// A glass dome over the driver, that lifts up and back instead: from where up it's the dome's, and where it ends.
const LID = {
  stratos: { from: 0.25, front: 0.33, back: -0.175 },
  tomorrow: { from: 0.325, front: 0.06, back: -0.345 },
  motherlode: { from: 0.498, front: 0.065, back: -0.285 },
}
// Climbed into over the side: a rail buggy, a gun truck, a racer, a boat, a longship.
const OVER = ['dunerunner', 'tusker', 'pontone', 'paddle', 'tidebreaker', ...Object.keys(LID)]
// An open car whose windscreen comes round its corners and back over the driver, so from the side it
// looks like a window: its door stops at the top of its body, as any open car's.
const ROUND_SCREEN = new Set(['marshal'])
const CARD = { c: '#3d4047', o: 1, met: 0, rough: 0.7 }, PULL = { c: '#c9ced6', o: 1, met: 0.6, rough: 0.35 }
const LINING = { c: '#2b2d31', o: 1, met: 0, rough: 0.85 }

const apply = (m, x, y, z) => [m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13], m[2] * x + m[6] * y + m[10] * z + m[14]]

// How a piece's normals turn (its matrix's inverse, transposed).
function turnOf(m) {
  const [a, b, c, , d, e, f, , g, h, i] = m
  const k = [e * i - f * h, f * g - d * i, d * h - e * g, c * h - b * i, a * i - c * g, b * g - a * h, b * f - c * e, c * d - a * f, a * e - b * d]
  const s = Math.sign(a * k[0] + b * k[1] + c * k[2]) || 1
  return (x, y, z) => {
    const n = [(k[0] * x + k[3] * y + k[6] * z) * s, (k[1] * x + k[4] * y + k[7] * z) * s, (k[2] * x + k[5] * y + k[8] * z) * s], l = Math.hypot(...n)
    return l > 1e-12 ? n.map((v) => v / l) : [0, 0, 0]
  }
}

// A car's pieces as triangles where they stand, each corner with its normal after it, so a cut piece is
// shaded as smoothly as the whole one it stands in for. (A piece drawn as one of three's plain shapes has none.)
function trianglesOf(piece, geos) {
  const g = geos[piece.g]
  if (!g?.pos || !g.idx) return null
  const group = piece.group != null ? g.groups?.[piece.group] : null
  const from = group ? group.start : 0, to = group ? group.start + group.count : g.idx.length
  const out = [], turn = g.nrm ? turnOf(piece.m) : null
  for (let t = from; t + 2 < to; t += 3) {
    const tri = []
    for (let k = 0; k < 3; k++) { const i = g.idx[t + k] * 3, at = apply(piece.m, g.pos[i], g.pos[i + 1], g.pos[i + 2]); tri.push(turn ? [...at, ...turn(g.nrm[i], g.nrm[i + 1], g.nrm[i + 2])] : at) }
    out.push(tri)
  }
  return out
}

// The car seen from the driver's side: which piece each spot shows, and how far out it stands.
function sideView(tris, side) {
  const what = new Int16Array(COLS * ROWS).fill(-1), far = new Float32Array(COLS * ROWS).fill(-9)
  tris.forEach((list, piece) => {
    for (const [a, b, c] of list ?? []) {
      const den = (b[1] - c[1]) * (a[2] - c[2]) + (c[2] - b[2]) * (a[1] - c[1])
      if (Math.abs(den) < 1e-9) continue
      const i0 = Math.max(0, Math.floor((Math.min(a[2], b[2], c[2]) - Z0) / STEP)), i1 = Math.min(COLS - 1, Math.ceil((Math.max(a[2], b[2], c[2]) - Z0) / STEP))
      const j0 = Math.max(0, Math.floor(Math.min(a[1], b[1], c[1]) / STEP)), j1 = Math.min(ROWS - 1, Math.ceil(Math.max(a[1], b[1], c[1]) / STEP))
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const z = Z0 + i * STEP, y = j * STEP
        const u = ((b[1] - c[1]) * (z - c[2]) + (c[2] - b[2]) * (y - c[1])) / den, v = ((c[1] - a[1]) * (z - c[2]) + (a[2] - c[2]) * (y - c[1])) / den, w = 1 - u - v
        if (u < -1e-6 || v < -1e-6 || w < -1e-6) continue
        const x = (u * a[0] + v * b[0] + w * c[0]) * side, at = j * COLS + i
        if (x > far[at]) { far[at] = x; what[at] = piece }
      }
    }
  })
  const col = (z) => Math.round((z - Z0) / STEP), row = (y) => Math.round(y / STEP)
  return { at: (z, y) => what[row(y) * COLS + col(z)] ?? -1, out: (z, y) => far[row(y) * COLS + col(z)] ?? -9 }
}

// The top of a pipe or a rail standing out from the paint all along the foot of the door (0 for none).
function railTop(view, isPaint, isGlass, wheels, d0, d1, sill, belt) {
  let all = 0, some = 0, top = 0
  for (let z = d1 + 0.01; z < d0 - 0.01; z += STEP) {
    all++
    let high = 0
    for (let y = sill; y < sill + (belt - sill) * 0.45; y += STEP) {
      const k = view.at(z, y)
      if (k >= 0 && !isPaint.has(k) && !isGlass.has(k) && !wheels.has(k) && view.out(z, y) > view.skin(z, y) + 0.012) high = y
      // (The lowest one: a chrome spear halfway up the door goes with it.)
      else if (high || y > sill + (belt - sill) * 0.2) break
    }
    if (high) { some++; top = Math.max(top, high) }
  }
  return some > all * 0.8 ? top + STEP : 0
}

// Where the door goes: its outline (z, y) below the belt and above it, and how far in it's cut.
function placeDoor(car, pieces, tris, cabin, wheels, paint, glass) {
  const side = cabin.hip[0] > 0 ? 1 : -1, own = AT[car]
  const view = sideView(tris, side)
  // (The paint's own side, without what stands out from it.)
  const skinView = sideView(tris.map((t, i) => (paint.includes(i) ? t : null)), side)
  view.skin = skinView.out
  // (Paint and glass: what's well inside it is the car's inside.)
  view.cover = sideView(tris.map((t, i) => (paint.includes(i) || glass.includes(i) ? t : null)), side).out
  const wheelSet = new Set(wheels), isPaint = new Set(paint), isGlass = new Set(glass)
  let front = 9, rear = -9
  for (const w of wheels) for (const t of tris[w] ?? []) for (const p of t) {
    if (p[0] * side < 0) continue
    if (p[2] > cabin.hip[2]) front = Math.min(front, p[2])
    else rear = Math.max(rear, p[2])
  }
  const [, hy, hz] = cabin.hip
  // The sill: the lowest paint under the driver.
  let sill = 0
  while (sill < hy && view.at(hz + 0.06, sill) < 0) sill += STEP
  // (At the middle of the driver's own window: of the stretches of side glass between its pillars,
  // the one most of the driver's room is behind.)
  const round = ROUND_SCREEN.has(car)
  let zw = (hz + cabin.wheel[2]) / 2, pillar = null, most = 0.03
  for (let y = hy; y < hy + 0.3 && !round; y += 0.02) {
    for (let z = hz + 0.45; z > hz - 0.25; z -= STEP) {
      if (!isGlass.has(view.at(z, y))) continue
      const to = z
      while (z > hz - 0.6 && isGlass.has(view.at(z, y))) z -= STEP
      const room = Math.min(to, hz + 0.26) - Math.max(z, hz)
      if (room > most + 0.01) { most = room; pillar = z + STEP; zw = (Math.min(to, hz + 0.26) + Math.max(z, hz)) / 2 }
    }
  }
  if (own?.zw !== undefined) zw = own.zw
  if (own) sill = own.sill
  // The belt: where the side glass starts, or an open car's body stops.
  // (The tallest stretch of glass there: a badge or a lamp of the same glass lower down isn't it.)
  let belt = 0, top = 0
  for (let y = hy - 0.04; y < 1 && !round; y += STEP) {
    if (!isGlass.has(view.at(zw, y))) continue
    const from = y
    while (y < 1 && isGlass.has(view.at(zw, y + STEP))) y += STEP
    if (y - from > top - belt) { belt = from; top = y }
  }
  if (own) { belt = own.belt ?? 0; top = own.top ?? 0 }
  const open = top - belt < 0.03
  if (open) {
    belt = sill + 0.03
    const out = Math.max(...[0.03, 0.06, 0.09, 0.12].map((k) => view.out(zw, sill + k)))
    while (belt < 1 && view.out(zw, belt + STEP) > Math.max(0, out - 0.075)) belt += STEP
    top = belt
  }
  if (!own && (belt - sill < 0.05 || belt > hy + 0.3)) return null
  // Forward to the arch (the first upright of plain body behind it).
  const solid = (z) => {
    let good = 0, all = 0
    for (let y = sill + 0.03; y < belt - 0.03; y += STEP) { all++; const k = view.at(z, y); if (k >= 0 && !wheelSet.has(k) && view.out(z, y) > view.out(zw, y) - 0.045 && (isPaint.has(k) || view.at(z - 0.03, y) === k)) good++ }
    return good >= all * 0.97
  }
  let d0 = Math.min(front - 0.012, cabin.pedals[2] + 0.12)
  while (d0 > cabin.wheel[2] && !solid(d0)) d0 -= STEP
  d0 -= 0.006
  // Back to the pillar behind the driver, if there's one near.
  let d1 = Math.max(hz - 0.085, rear + 0.035)
  if (!open && pillar !== null && pillar > hz - 0.2) d1 = Math.max(pillar, rear + 0.02)
  if (own) { d0 = own.d0; d1 = own.d1 }
  // (No room for a door between the wheels.)
  if (d0 - d1 < 0.15) return null
  // (Over a side pipe or a step that runs along under it, which stay with the car.)
  if (!own) sill = Math.max(sill, railTop(view, isPaint, isGlass, wheelSet, d0, d1, sill, belt))
  const lower = [[d0, sill + 0.012], [d1, sill + 0.012], [d1, belt], [d0, belt]]
  let upper = null
  if (!open) {
    const lean = (y) => { let z = zw; while (z < d0 + 0.3 && isGlass.has(view.at(z + STEP, y))) z += STEP; return z }
    // (Its front edge a pillar's width behind the glass's own, straight from the belt to the top.)
    const ya = belt + 0.014, yb = top - 0.012
    const za = own?.za ?? Math.min(lean(ya) - 0.016, d0), zb = own?.zb ?? Math.min(lean(yb) - 0.016, za)
    top -= 0.004
    // (Glass that keeps going forward of the door, a van's, stops at the door's own front edge.)
    const zr = own?.zr ?? d1
    upper = [[za, belt], [zr, belt], [zr, top], [Math.max(zb, d1 + 0.04), top]]
  }
  // In as far as the lining: the skin's own line, a door's thickness in, clear of the seat.
  const skin = (y0, y1) => { let least = 9; for (let z = d1 + 0.01; z < d0 - 0.01; z += 0.012) for (let y = y0; y < y1; y += 0.012) { const x = view.out(z, y); if (x > 0) least = Math.min(least, x) } return least }
  const inLow = Math.max(Math.abs(cabin.hip[0]) + 0.075, skin(sill + 0.03, belt - 0.02) - 0.055)
  // (Above the belt, what's seen through an open window, the wheel or the far side, isn't the door's.)
  let glassIn = 9
  if (upper) for (let z = d1 + 0.01; z < d0 - 0.01; z += 0.012) for (let y = belt + 0.01; y < top - 0.01; y += 0.012) { const k = view.at(z, y), x = view.out(z, y); if ((isGlass.has(k) || isPaint.has(k)) && x > Math.abs(cabin.hip[0]) + 0.012) glassIn = Math.min(glassIn, x) }
  const inHigh = upper ? (glassIn < 9 ? glassIn : inLow) - 0.012 : 0
  // (And at the foot of the window, how far in its glass stands there.)
  let inFoot = 9
  if (upper) for (let z = upper[1][0] + 0.01; z < upper[0][0] - 0.01; z += 0.012) { const y = belt + 0.014; if (isGlass.has(view.at(z, y))) inFoot = Math.min(inFoot, view.out(z, y) - 0.02) }
  return { side, view, lower, upper, inLow, inHigh, inFoot, d0, d1, sill, belt, open }
}

// A polygon parted by a line: what lies on the wanted side, and the rest.
function part(poly, dist) {
  const d = poly.map(dist), yes = [], no = []
  poly.forEach((p, i) => {
    const j = (i + 1) % poly.length, q = poly[j]
    if (d[i] >= 0) yes.push(p)
    if (d[i] <= 0) no.push(p)
    if (d[i] * d[j] < 0) { const t = d[i] / (d[i] - d[j]), c = p.map((v, k) => v + (q[k] - v) * t); yes.push(c); no.push(c) }
  })
  return [yes, no]
}

// Everything of `poly` in the outline (z, y; its corners in turn, each edge's inside on one side) and
// further out than `x`, and what's left.
function carve(poly, outline, side, x) {
  const [mz, my] = outline.reduce((s, p) => [s[0] + p[0] / outline.length, s[1] + p[1] / outline.length], [0, 0])
  const cuts = outline.map(([z, y], i) => {
    const [z2, y2] = outline[(i + 1) % outline.length], nz = y2 - y, ny = z - z2, s = (mz - z) * nz + (my - y) * ny > 0 ? 1 : -1
    return (p) => ((p[2] - z) * nz + (p[1] - y) * ny) * s
  })
  cuts.push((p) => p[0] * side - x)
  let now = poly
  const rest = []
  for (const cut of cuts) {
    const [yes, no] = part(now, cut)
    if (no.length > 2) rest.push(no)
    now = yes
    if (now.length < 3) return [null, [poly]]
  }
  return [now, rest]
}

// The separate bits of a piece's triangles: a handle, a badge, one of its lines.
function bitsOf(list) {
  const root = list.map((_, i) => i), first = new Map()
  const find = (i) => { while (root[i] !== i) i = root[i] = root[root[i]]; return i }
  list.forEach((tri, i) => {
    for (const p of tri) {
      const key = `${Math.round(p[0] * 1e4)},${Math.round(p[1] * 1e4)},${Math.round(p[2] * 1e4)}`
      if (first.has(key)) root[find(i)] = find(first.get(key))
      else first.set(key, i)
    }
  })
  const out = new Map()
  list.forEach((tri, i) => { const k = find(i); if (!out.has(k)) out.set(k, []); out.get(k).push(tri) })
  return [...out.values()]
}

const areaOf = (polys) => polys.reduce((sum, p) => {
  for (let k = 1; k + 1 < p.length; k++) {
    const u = [0, 1, 2].map((i) => p[k][i] - p[0][i]), w = [0, 1, 2].map((i) => p[k + 1][i] - p[0][i])
    sum += Math.hypot(u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]) / 2
  }
  return sum
}, 0)

const normal = ([a, b, c]) => {
  const u = b.map((v, i) => v - a[i]), w = c.map((v, i) => v - a[i])
  const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...n)
  return l > 1e-12 ? n.map((v) => v / l) : null
}

// Getting in over the side: which side, how far out the car reaches there and how high over it they go.
function climbOver(cabin, tris, wheels, glass) {
  const side = cabin.hip[0] < 0 ? -1 : 1, [hx, hy, hz] = cabin.hip, skip = new Set([...wheels, ...glass])
  const room = [[hz + 0.05, 0], [hz - 0.05, 0], [hz - 0.05, hy + 0.17], [hz + 0.05, hy + 0.17]]
  let out = 0, up = 0
  tris.forEach((list, i) => {
    if (skip.has(i)) return
    for (const t of list ?? []) {
      const [got] = carve(t, room, side, Math.abs(hx) + 0.09)
      for (const p of got ?? []) { out = Math.max(out, p[0] * side); up = Math.max(up, p[1]) }
    }
  })
  return { side, out, up }
}

// The back of a skin: turned round, and a hair in from it (drawn in the same place the two shade each other).
function backOf(poly) {
  const n = normal(poly) ?? [0, 0, 0]
  // (Each corner by its own normal, which the next piece along shares: by the piece's own, a curved window came
  // apart in slats.)
  return [...poly].reverse().map((p) => {
    const l = p.length > 5 ? Math.hypot(p[3], p[4], p[5]) : 0, s = l > 1e-3 ? Math.sign(p[3] * n[0] + p[4] * n[1] + p[5] * n[2]) || 1 : 0
    const own = s ? [p[3], p[4], p[5]].map((v) => (v * s) / l) : n
    return [...[0, 1, 2].map((i) => p[i] - own[i] * 0.003), ...own.map((v) => -v)]
  })
}

// A dome lifts: its glass, and the hoops that stand on it.
function liftLid(data, car, model, tris, glass, cabin, lid) {
  const isGlass = new Set(glass), paint = new Set(model.paint ?? []), near = new Set()
  const within = (tri) => tri.every((p) => p[1] > lid.from - 0.02 && p[2] < lid.front + 0.02 && p[2] > lid.back - 0.02)
  const key = (x, y, z) => `${Math.round(x * 50)},${Math.round(y * 50)},${Math.round(z * 50)}`
  // (Every spot on the glass: its corners, and points between them.)
  for (const i of glass) for (const [a, b, c] of (tris[i] ?? []).filter(within)) for (let u = 0; u <= 6; u++) for (let v = 0; u + v <= 6; v++) {
    const p = [0, 1, 2].map((n) => a[n] + ((b[n] - a[n]) * u + (c[n] - a[n]) * v) / 6)
    for (const dx of [-0.012, 0, 0.012]) for (const dy of [-0.012, 0, 0.012]) for (const dz of [-0.012, 0, 0.012]) near.add(key(p[0] + dx, p[1] + dy, p[2] + dz))
  }
  const door = [], shell = [], doorFrom = [], shellFrom = [], cut = []
  const add = (list, from, some, look, i) => {
    if (!some.length) return
    const pos = [], nrm = [], idx = []
    for (const tri of some) { const n = normal(tri); if (!n) continue; const at = pos.length / 3; for (const p of tri) { pos.push(p[0], p[1], p[2]); nrm.push(...(p.length > 5 ? p.slice(3, 6) : n)) } for (let k = 1; k + 1 < tri.length; k++) idx.push(at, at + k, at + k + 1) }
    data.geos.push({ type: 'BufferGeometry', params: {}, pos: pos.map((v) => Math.round(v * 1e5) / 1e5), nrm: nrm.map((v) => Math.round(v * 1e3) / 1e3), idx })
    list.push({ g: data.geos.length - 1, m: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], look })
    from.push(i)
  }
  model.pieces.forEach((piece, i) => {
    if (!tris[i] || paint.has(i)) return
    const up = [], left = []
    if (isGlass.has(i)) for (const t of tris[i]) {
      // (Cut clean at the belt and at either end.)
      let now = t
      for (const edge of [(p) => p[1] - lid.from + 0.004, (p) => p[2] - lid.back, (p) => lid.front - p[2]]) {
        const [yes, no] = now.length > 2 ? part(now, edge) : [[], []]
        if (no.length > 2) left.push(no)
        now = yes
      }
      if (now.length > 2) up.push(now, backOf(now)) // (seen from inside too)
    }
    else for (const bit of bitsOf(tris[i])) {
      const all = bit.flat(), on = all.filter((p) => near.has(key(p[0], p[1], p[2]))).length
      ;(on > all.length * 0.6 && Math.max(...all.map((p) => p[1])) > lid.from + 0.04 ? up : left).push(...bit)
    }
    if (!up.length) return
    cut.push(i)
    add(door, doorFrom, up, piece.look, i)
    add(shell, shellFrom, left, piece.look, i)
  })
  data.models.push({ id: `door:${car}`, kind: 'piece', pieces: door }, { id: `shell:${car}`, kind: 'piece', pieces: shell })
  data.doorsOf[car] = { lid: true, open: false, panels: { cut: [], door: [], shell: [] }, side: cabin.hip[0] < 0 ? -1 : 1, hinge: [0, lid.from, lid.back], back: lid.front, cut, door: doorFrom, shell: shellFrom }
}

// The ambulance's two back doors, swung out either way, and the room behind them: a stretcher down one side,
// cupboards down the other. (In the car's own units: its back's at z -0.75, drawn by tools/servicecars/geo/ambulance.)
const BACK = { z: -0.75, in: 0.05, half: 0.292, foot: 0.33, top: 0.952, far: 0.04, wall: 0.372, roof: 0.972 }
function cutBack(data, model) {
  const car = model.id, B = BACK, wheels = new Set(data.wheelsOf?.[car] ?? []), out = -B.z
  // (Turned so its back faces the way a door does: what cuts a side then cuts this.)
  const turn = (p) => [-p[2], p[1], p[0], ...(p.length > 5 ? [-p[5], p[4], p[3]] : [])]
  const back = (p) => [p[2], p[1], -p[0], ...(p.length > 5 ? [p[5], p[4], -p[3]] : [])]
  const door = [], shell = [], doorFrom = [], shellFrom = [], cut = [], leaves = []
  const add = (list, from, polys, look, i, leaf) => {
    const pos = [], nrm = [], idx = []
    for (const poly of polys) {
      const n = normal(poly)
      if (!n) continue
      const at = pos.length / 3
      for (const p of poly) { pos.push(p[0], p[1], p[2]); const l = p.length > 5 ? Math.hypot(p[3], p[4], p[5]) : 0; nrm.push(...(l > 1e-3 ? [p[3] / l, p[4] / l, p[5] / l] : n)) }
      for (let k = 1; k + 1 < poly.length; k++) idx.push(at, at + k, at + k + 1)
    }
    if (!idx.length) return
    data.geos.push({ type: 'BufferGeometry', params: {}, pos: pos.map((v) => Math.round(v * 1e5) / 1e5), nrm: nrm.map((v) => Math.round(v * 1e3) / 1e3), idx })
    list.push({ g: data.geos.length - 1, m: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], look })
    from.push(i)
    if (leaf) leaves.push(leaf)
  }
  const box = (x0, x1, y0, y1, z0, z1) => {
    const c = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]]
    return [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [3, 7, 6, 2], [0, 4, 7, 3], [1, 2, 6, 5]].map((f) => f.map((i) => c[i]))
  }
  const outline = (s) => [[0, B.foot], [s * B.half, B.foot], [s * B.half, B.top], [0, B.top]]
  model.pieces.forEach((piece, i) => {
    const tris = wheels.has(i) ? null : trianglesOf(piece, data.geos)?.map((t) => t.map(turn))
    if (!tris) return
    const on = { 1: [], [-1]: [] }, left = []
    for (const bit of bitsOf(tris)) {
      // (A handle or a window belongs to the one door it's on.)
      const all = bit.flat(), xs = all.map((p) => p[2]), ys = all.map((p) => p[1]), far = Math.min(...all.map((p) => p[0]))
      const x = (Math.min(...xs) + Math.max(...xs)) / 2, y = (Math.min(...ys) + Math.max(...ys)) / 2
      if (far > out - B.in && Math.max(...xs) - Math.min(...xs) < 0.25 && Math.max(...ys) - Math.min(...ys) < 0.25 && Math.abs(x) > 0.004 && Math.abs(x) < B.half && y > B.foot && y < B.top) { on[x > 0 ? 1 : -1].push(...bit); continue }
      for (const t of bit) {
        let rest = [t]
        for (const s of [1, -1]) rest = rest.flatMap((r) => { const [got, still] = carve(r, outline(s), 1, out - B.in); if (got) on[s].push(got); return still })
        // (A face right on the line the two meet at goes to both, and is left over as well.)
        const on0 = (p) => p[0] > out - B.in && Math.abs(p[2]) < 1e-4 && p[1] > B.foot - 1e-4 && p[1] < B.top + 1e-4
        left.push(...rest.filter((r) => !r.every(on0)))
      }
    }
    if (!on[1].length && !on[-1].length) return
    cut.push(i)
    for (const s of [1, -1]) add(door, doorFrom, on[s].map((t) => t.map(back)), piece.look, i, s)
    add(shell, shellFrom, left.map((t) => t.map(back)), piece.look, i)
  })
  const look = (c, met = 0, rough = 0.7) => ({ c, o: 1, met, rough })
  const WHITE = look('#e6ebee'), GREY = look('#9aa4ab'), DARK = LINING, GREEN = look('#2e7d5b', 0, 0.8), RED = look('#d32f2f'), LIGHT = { ...look('#fff7e6'), e: '#fff7e6' }, STEEL = look('#c9ced6', 0.6, 0.35), BLUE = look('#4f8fb8')
  // Each door: as thick as a door is, white inside, a window with a black frame, a rail to pull it by.
  for (const s of [1, -1]) {
    const part = (x0, x1, y0, y1, z0, z1, l) => add(door, doorFrom, box(Math.min(s * x0, s * x1), Math.max(s * x0, s * x1), y0, y1, z0, z1), l, -1, s)
    part(0.003, B.half - 0.003, B.foot + 0.003, B.top - 0.003, B.z + 0.0015, B.z + 0.03, WHITE)
    part(0.06, 0.26, 0.67, 0.85, B.z + 0.03, B.z + 0.034, DARK)
    part(0.07, 0.25, 0.68, 0.84, B.z + 0.034, B.z + 0.036, BLUE)
    part(0.05, B.half - 0.04, 0.38, 0.6, B.z + 0.03, B.z + 0.034, GREY)
    part(0.03, 0.042, 0.5, 0.64, B.z + 0.036, B.z + 0.048, STEEL)
  }
  const put = (l, ...boxes) => add(shell, shellFrom, boxes.flatMap((b) => box(...b)), l, -1)
  const inside = (l, ...quads) => add(shell, shellFrom, quads.flatMap((q) => [q, [...q].reverse()]), l, -1)
  const { half: H, foot: F, top: T, far: Z, wall: W, roof: R } = B, e = B.z + 0.004
  // The room: walls, roof and the wall to the cab, a floor with a rubber mat, and the frame the doors shut in.
  inside(WHITE,
    [[-W, F, e], [-W, R, e], [-W, R, Z], [-W, F, Z]], [[W, F, e], [W, R, e], [W, R, Z], [W, F, Z]],
    [[-W, R, e], [W, R, e], [W, R, Z], [-W, R, Z]], [[-W, F, Z], [W, F, Z], [W, R, Z], [-W, R, Z]],
    [[-W, F, e], [-H, F, e], [-H, R, e], [-W, R, e]], [[W, F, e], [H, F, e], [H, R, e], [W, R, e]], [[-H, T, e], [H, T, e], [H, R, e], [-H, R, e]])
  inside(GREY, [[-W, F, B.z + 0.001], [W, F, B.z + 0.001], [W, F, Z], [-W, F, Z]])
  put(DARK, [-0.07, 0.07, F, F + 0.003, e + 0.01, Z - 0.02], [-H, H, F, F + 0.006, B.z + 0.001, B.z + 0.02])
  // A stretcher: its legs and rails, the mattress, a pillow, a folded blanket and two straps.
  put(STEEL, [-0.31, -0.3, F, F + 0.1, -0.66, -0.65], [-0.13, -0.12, F, F + 0.1, -0.66, -0.65], [-0.31, -0.3, F, F + 0.1, -0.12, -0.11], [-0.13, -0.12, F, F + 0.1, -0.12, -0.11], [-0.325, -0.105, F + 0.1, F + 0.112, -0.69, -0.06], [-0.108, -0.1, F + 0.17, F + 0.18, -0.55, -0.2], [-0.108, -0.1, F + 0.112, F + 0.17, -0.55, -0.542], [-0.108, -0.1, F + 0.112, F + 0.17, -0.208, -0.2])
  put(look('#f4f7f8'), [-0.315, -0.115, F + 0.112, F + 0.15, -0.68, -0.07], [-0.29, -0.14, F + 0.15, F + 0.175, -0.17, -0.085])
  put(GREEN, [-0.318, -0.112, F + 0.15, F + 0.162, -0.67, -0.4])
  put(look('#e68a1f'), [-0.32, -0.11, F + 0.162, F + 0.166, -0.5, -0.47], [-0.32, -0.11, F + 0.15, F + 0.154, -0.32, -0.29])
  // Cupboards down the other side: a bench over drawers, a shelf of kit, doors above.
  put(look('#cfd7db'), [0.16, W - 0.001, F, F + 0.17, -0.62, Z - 0.002], [0.24, W - 0.001, 0.8, 0.95, -0.66, Z - 0.002])
  put(GREEN, [0.155, W - 0.001, F + 0.17, F + 0.19, -0.625, Z - 0.002])
  for (const z of [-0.6, -0.39, -0.18]) {
    put(WHITE, [0.155, 0.16, F + 0.02, F + 0.085, z, z + 0.19], [0.155, 0.16, F + 0.095, F + 0.16, z, z + 0.19], [0.235, 0.24, 0.81, 0.94, z - 0.02, z + 0.175])
    put(STEEL, [0.148, 0.155, F + 0.05, F + 0.056, z + 0.06, z + 0.13], [0.148, 0.155, F + 0.125, F + 0.131, z + 0.06, z + 0.13], [0.228, 0.235, 0.83, 0.836, z + 0.04, z + 0.11])
  }
  put(RED, [0.27, 0.36, F + 0.19, F + 0.26, -0.56, -0.42], [0.27, 0.36, F + 0.19, F + 0.25, -0.2, -0.1])
  put(look('#ffffff'), [0.266, 0.27, F + 0.205, F + 0.245, -0.496, -0.484], [0.266, 0.27, F + 0.219, F + 0.231, -0.51, -0.47])
  put(BLUE, [0.28, 0.36, F + 0.19, F + 0.3, -0.38, -0.25])
  put(DARK, [0.276, 0.28, F + 0.215, F + 0.285, -0.365, -0.265])
  // The wall to the cab: a window and a red cross beside it. Lights along the roof.
  put(DARK, [-0.2, 0.02, 0.72, 0.88, Z - 0.006, Z - 0.002])
  put(BLUE, [-0.19, 0.01, 0.73, 0.87, Z - 0.008, Z - 0.006])
  put(RED, [0.1, 0.13, 0.55, 0.67, Z - 0.006, Z - 0.002], [0.055, 0.175, 0.595, 0.625, Z - 0.0062, Z - 0.002])
  add(shell, shellFrom, [...box(-0.1, -0.06, R - 0.012, R - 0.002, -0.64, -0.04), ...box(0.06, 0.1, R - 0.012, R - 0.002, -0.64, -0.04)], LIGHT, -1)
  data.models.push({ id: `door:${car}`, kind: 'piece', pieces: door }, { id: `shell:${car}`, kind: 'piece', pieces: shell })
  data.doorsOf[car] = { car, open: true, panels: null, side: 1, hinge: [H, F, B.z], back: B.z, cut, door: doorFrom, shell: shellFrom, leaves }
}

// Cuts every car's door. Adds the models to `data` and says where each hangs in data.doorsOf.
export function cutDoors(data, only) {
  data.doorsOf = {}
  data.climbsOf = {}
  const models = new Map(data.models.map((m) => [m.id, m]))
  // (A town service's car is nobody's to get in, but the officer's out of the police car on whichever side the
  // player is: both its front doors, the far one's as "svc:police-r".)
  const mirror = (v) => [-v[0], v[1], v[2]]
  const all = Object.entries(data.cabins ?? {}).flatMap(([car, cabin]) => car !== 'svc:police' ? [[car, car, cabin]]
    : [[car, car, cabin], [`${car}-r`, car, { ...cabin, hip: mirror(cabin.hip), wheel: mirror(cabin.wheel), pedals: mirror(cabin.pedals) }]])
  for (const [key, car, cabin] of all) {
    const model = models.get(car)
    if (!model || cabin.tall || (car.includes(':') && car !== 'svc:police') || (only && !only.includes(car))) continue
    const wheels = data.wheelsOf?.[car] ?? [], paint = model.paint ?? [], glass = data.trimOf?.[car]?.tint ?? []
    const tris = model.pieces.map((p) => trianglesOf(p, data.geos))
    if (OVER.includes(car)) {
      data.climbsOf[car] = climbOver(cabin, tris, wheels, glass)
      // (Under a dome, over what it stands on; a buggy's is in between the bars of its cage.)
      if (LID[car]) data.climbsOf[car].up = LID[car].from
      if (car === 'dunerunner') data.climbsOf[car].up = 0.32
      if (LID[car]) liftLid(data, car, model, tris, glass, cabin, LID[car])
      continue
    }
    const d = placeDoor(car, model.pieces, tris, cabin, wheels, paint, glass)
    if (!d) continue
    const { side } = d, skip = new Set(wheels)
    const door = [], shell = [], doorFrom = [], shellFrom = [], cut = []
    const add = (list, from, polys, look, i) => {
      const pos = [], nrm = [], idx = []
      for (const poly of polys) {
        const n = normal(poly)
        if (!n) continue
        const at = pos.length / 3
        for (const p of poly) { pos.push(p[0], p[1], p[2]); const own = p.length > 5 ? Math.hypot(p[3], p[4], p[5]) : 0; nrm.push(...(own > 1e-3 ? [p[3] / own, p[4] / own, p[5] / own] : n)) }
        for (let k = 1; k + 1 < poly.length; k++) idx.push(at, at + k, at + k + 1)
      }
      if (!idx.length) return
      data.geos.push({ type: 'BufferGeometry', params: {}, pos: pos.map((v) => Math.round(v * 1e5) / 1e5), nrm: nrm.map((v) => Math.round(v * 1e3) / 1e3), idx })
      list.push({ g: data.geos.length - 1, m: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], look })
      from.push(i)
    }
    // Cuts one piece: what of it goes with the door, and what stays.
    // (An open car's rail along the top of the door goes with it to its full width.)
    const rail = [[d.d0, d.belt - 0.045], [d.d1, d.belt - 0.045], [d.d1, d.belt + 0.03], [d.d0, d.belt + 0.03]]
    // (By hand: what's above the belt only as far back as the window goes.)
    const back = AT[car]?.zr ?? d.d1, low = d.belt - (d.open ? 0.045 : 0.06)
    const foots = [[[d.d0, low], [d.d1, low], [d.d1, d.belt], [d.d0, d.belt]], [[d.d0, d.belt], [back, d.belt], [back, d.belt + 0.03], [d.d0, d.belt + 0.03]]]
    const halve = (list, trim) => {
      const inside = [], left = []
      for (const t of list) {
        let [got, rest] = carve(t, d.lower, side, d.inLow)
        // (By hand, the lip along the top of an open one's skin too, and the trim at the foot of a window set well in.)
        if (AT[car]) for (const foot of foots) rest = rest.flatMap((r) => { const [more, still] = carve(r, foot, side, d.open ? d.inLow - 0.05 : d.inFoot); if (more) inside.push(more); return still })
        else if (d.open && trim) rest = rest.flatMap((r) => { const [more, still] = carve(r, rail, side, d.inLow - 0.05); if (more) inside.push(more); return still })
        if (got) inside.push(got)
        if (d.upper) for (const r of rest) {
          // (The wheel, the dash and the seat behind a window that leans in aren't the door's.)
          const [x, y, z] = [0, 1, 2].map((n) => r.reduce((sum, p) => sum + p[n], 0) / r.length)
          if (trim && d.view.cover(z, y) - x * side > 0.022) { left.push(r); continue }
          const [more, still] = carve(r, d.upper, side, d.inHigh); if (more) inside.push(more); left.push(...still)
        } else left.push(...rest)
      }
      return [inside, left]
    }
    // A small bit goes one way or the other whole: a handle over the door's edge and a mirror on the door
    // with the door, an upright line only just over the edge with the car.
    const sort = (list, trim) => {
      const inside = [], left = []
      for (const bit of bitsOf(list)) {
        let x0 = 9, x1 = -9, y0 = 9, y1 = -9, z0 = 9, z1 = -9
        for (const tri of bit) for (const p of tri) { x0 = Math.min(x0, p[0] * side); x1 = Math.max(x1, p[0] * side); y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); z0 = Math.min(z0, p[2]); z1 = Math.max(z1, p[2]) }
        const y = (y0 + y1) / 2, z = (z0 + z1) / 2, over = Math.max(d.d1 - z0, z1 - d.d0)
        // (A mirror: small, at the belt, out past the side.)
        if (x1 - x0 < 0.25 && z1 - z0 < 0.14 && y1 - y0 < 0.14 && over < 0.03 && y > d.belt - 0.11 && y < d.belt + (d.open ? 0.2 : 0.11) && x1 > Math.max(d.inLow, d.view.skin(z, d.belt - 0.03)) + 0.03) { inside.push(...bit); continue }
        const [got, rest] = halve(bit, trim)
        if (trim && got.length && rest.length) {
          const on = areaOf(got) / Math.max(1e-9, areaOf(bit))
          const handle = x1 - x0 < 0.1 && z1 - z0 < 0.1 && y1 - y0 < 0.05 && over < 0.06, line = z1 - z0 < 0.05 && y1 < d.belt + 0.02
          if (handle && on >= 0.1) { inside.push(...bit); continue }
          // (The windscreen's frame, leaning back over the door's window, is the car's too.)
          // (Put by hand, the whole window's the door's: its divider, the bars and the trim round it too.)
          const frame = !AT[car] && y0 > d.belt - 0.05 && y1 - y0 > 0.07 && z1 - z0 > 0.06 && z1 > d.d0 - (d.d0 - d.d1) * 0.45
          if (handle || (line && on < 0.5) || frame) { left.push(...bit); continue }
        }
        // (An ear or a lamp hung over the window from the roof isn't cut in two.)
        if (!AT[car] && got.length && rest.length && y0 > d.belt - 0.1 && y1 > d.belt + 0.08 && z1 - z0 < 0.35 && y1 - y0 < 0.4 && x1 > d.view.skin(d.d1 + 0.02, d.belt - 0.03) - 0.02) { left.push(...bit); continue }
        inside.push(...got); left.push(...rest)
      }
      return [inside, left]
    }
    const whole = new Set([...paint, ...glass]), backs = { paint: [], glass: [] }
    model.pieces.forEach((piece, i) => {
      if (skip.has(i) || !tris[i]) return
      const [inside, left] = sort(tris[i], !whole.has(i))
      if (!inside.length) return
      if (AT[car]?.proud && piece.look.c === AT[car].proud) for (const poly of inside) for (const p of poly) p[0] += side * 0.0014
      cut.push(i)
      add(door, doorFrom, inside, piece.look, i)
      // (These doors' skins stand well out from the lining: their backs are seen, down behind the window.)
      if (AT[car] && whole.has(i)) backs[glass.includes(i) ? 'glass' : 'paint'].push([i, inside.map(backOf)])
      add(shell, shellFrom, left, piece.look, i)
    })
    for (const [, polys] of backs.paint) add(door, doorFrom, polys, LINING, -1)
    for (const [i, polys] of backs.glass) add(door, doorFrom, polys, model.pieces[i].look, i)
    // The door's edges and lining, and the frame it leaves: from the lining out to just inside the skin.
    const outline = (inset) => d.lower.map(([z, y]) => [z + (z > (d.d0 + d.d1) / 2 ? -inset : inset), y + (y > (d.sill + d.belt) / 2 ? -inset : inset)])
    // (Just inside the skin all about that spot: a side that curves in at a corner had it poking through.)
    const rimAt = (z, y) => {
      let least = 9
      for (const dz of [-0.018, 0, 0.018]) for (const dy of [-0.024, -0.012, 0, 0.012, 0.024]) {
        const x = d.view.out(Math.min(d.d0 - 0.008, Math.max(d.d1 + 0.008, z + dz)), Math.min(d.belt - 0.004, Math.max(d.sill + 0.02, y + dy)))
        if (x > 0) least = Math.min(least, x)
      }
      return Math.max(d.inLow + 0.004, (least < 9 ? least : d.inLow) - 0.012)
    }
    // (From `inn` in, on each side of the outline but the ones left out.)
    // (`foot`: out to the skin itself under the door, or the road shows through between them.)
    const footAt = (z) => Math.max(d.inLow + 0.004, d.view.skin(Math.min(d.d0 - 0.004, Math.max(d.d1 + 0.004, z)), d.sill + 0.004) - 0.002)
    // (`foot` "skin": right out to it all round. A door put by hand has a skin that curls under at its back corner.)
    // (Where there's none just there, at a shut line or a rounded corner, the nearest there is towards the middle.)
    const skinAt = (z, y) => {
      const mz = (d.d0 + d.d1) / 2, my = (d.sill + d.belt) / 2
      let z1 = Math.min(d.d0 - 0.006, Math.max(d.d1 + 0.006, z)), y1 = Math.min(d.belt - 0.006, Math.max(d.sill + 0.006, y))
      for (let k = 0; k < 8 && d.view.skin(z1, y1) < d.inLow; k++) { z1 += Math.sign(mz - z1) * 0.004; y1 += Math.sign(my - y1) * 0.004 }
      return Math.max(d.inLow + 0.004, d.view.skin(z1, y1) - 0.003)
    }
    const rim = (o, inn, not, foot) => o.flatMap((a, i) => {
      const outAt = foot && i === 0 ? footAt : foot === 'skin' ? skinAt : rimAt
      const b = o[(i + 1) % 4]
      return i === not ? [] : Array.from({ length: 8 }, (_, k) => {
        const p = a.map((v, n) => v + ((b[n] - v) * k) / 8), q = a.map((v, n) => v + ((b[n] - v) * (k + 1)) / 8)
        return [[side * inn, p[1], p[0]], [side * outAt(...p), p[1], p[0]], [side * outAt(...q), q[1], q[0]], [side * inn, q[1], q[0]]]
      })
    })
    const both = (quads) => quads.flatMap((q) => [q, [...q].reverse()])
    const block = (x0, x1, y0, y1, z0, z1) => {
      const c = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]].map(([x, y, z]) => [side * x, y, z])
      return both([[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]].map((f) => f.map((i) => c[i])))
    }
    // The door's inside: its edge, falling away to a panel set into it, an armrest and a handle.
    const edge = outline(0.003), high = d.belt - d.sill, long = d.d0 - d.d1, fall = Math.min(0.03, high * 0.15), lip = d.inLow + 0.02
    const face = outline(0.003 + fall)
    add(door, doorFrom, both([
      ...rim(edge, lip, -1, AT[car] && 'skin'),
      ...edge.map((a, i) => { const j = (i + 1) % 4; return [[side * lip, a[1], a[0]], [side * lip, edge[j][1], edge[j][0]], [side * (d.inLow + 0.002), face[j][1], face[j][0]], [side * (d.inLow + 0.002), face[i][1], face[i][0]]] }),
      face.map(([z, y]) => [side * (d.inLow + 0.002), y, z]),
    ]), LINING, -1)
    // (By hand: the window stands in from a skin that curls over at the top. What it runs down into.)
    if (AT[car] && d.upper) {
      const n = 12, z1 = d.upper[1][0] + 0.002, z0 = d.upper[0][0] - 0.002, y0 = d.belt - 0.03, y1 = d.belt + 0.008
      const at = Array.from({ length: n + 1 }, (_, k) => { const z = z1 + ((z0 - z1) * k) / n; return [z, d.view.out(z, d.belt + 0.014) - 0.004] }), waist = []
      for (let k = 0; k < n; k++) {
        const [[za, xa], [zb, xb]] = [at[k], at[k + 1]]
        if (Math.min(xa, xb) < d.inFoot || Math.abs(xa - xb) > 0.02) continue
        waist.push(
          [[side * xa, y0, za], [side * xa, y1, za], [side * xb, y1, zb], [side * xb, y0, zb]],
          [[side * lip, d.belt - 0.003, za], [side * xa, d.belt - 0.003, za], [side * xb, d.belt - 0.003, zb], [side * lip, d.belt - 0.003, zb]])
      }
      add(door, doorFrom, both(waist), LINING, -1)
    }
    const rest = d.sill + high * 0.62
    add(door, doorFrom, block(d.inLow - 0.02, d.inLow + 0.004, rest, rest + 0.024, d.d1 + long * 0.2, d.d1 + long * 0.62), CARD, -1)
    add(door, doorFrom, block(d.inLow - 0.007, d.inLow + 0.004, rest + high * 0.16, rest + high * 0.16 + 0.011, d.d1 + long * 0.56, d.d1 + long * 0.7), PULL, -1)
    // The frame: open at the top, where the window above it goes with the door. A floor in under the
    // driver's feet, up from it to the seat, and closed off ahead and behind below that, so the road
    // doesn't show in between the frame and the carpet.
    const sill = d.sill + 0.0125, deep = side * Math.max(0.02, Math.abs(cabin.hip[0]) - 0.02), inn = side * (d.inLow + 0.004)
    const under = Math.max(sill, cabin.hip[1] - 0.04)
    const box = [
      [[deep, sill, d.d0], [inn, sill, d.d0], [inn, sill, d.d1], [deep, sill, d.d1]],
      [[deep, sill, d.d0], [deep, sill, d.d1], [deep, under, d.d1], [deep, under, d.d0]],
      ...[d.d0, d.d1].map((z) => [[deep, sill, z], [inn, sill, z], [inn, under, z], [deep, under, z]]),
      // (Ahead, on up behind the dash.)
      [[deep, under, d.d0], [inn, under, d.d0], [inn, d.belt - 0.02, d.d0], [deep, d.belt - 0.02, d.d0]],
    ]
    add(shell, shellFrom, both([...rim(outline(-0.001), d.inLow, 2, !!AT[car]), ...box]), LINING, -1)
    data.models.push({ id: `door:${key}`, kind: 'piece', pieces: door }, { id: `shell:${key}`, kind: 'piece', pieces: shell })
    // Custom paint draws the paint as panels instead (panel:<car>:<hood|doors|roof|body>): the same door
    // cut out of those, "door:<car>:panels" and "shell:<car>:panels", each part a piece of one of them.
    const panels = { door: [], shell: [], cut: [] }, pdoor = [], pshell = []
    for (const zone of ['body', 'hood', 'doors', 'roof']) {
      models.get(`panel:${car}:${zone}`)?.pieces.forEach((piece, k) => {
        const list = trianglesOf(piece, data.geos)
        if (!list) return
        const [inside, left] = sort(list, false)
        if (!inside.length) return
        panels.cut.push([zone, k])
        add(pdoor, panels.door, inside, piece.look, [zone, k])
        add(pshell, panels.shell, left, piece.look, [zone, k])
      })
    }
    if (pdoor.length) data.models.push({ id: `door:${car}:panels`, kind: 'piece', pieces: pdoor, paint: pdoor.map((_, k) => k) }, { id: `shell:${car}:panels`, kind: 'piece', pieces: pshell, paint: pshell.map((_, k) => k) })
    data.doorsOf[key] = { car, open: d.open, height: (d.upper ? d.upper[2][1] : d.belt) - d.sill, panels: pdoor.length ? panels : null, side, hinge: [side * (Math.max(d.inLow + 0.03, d.view.out(d.d0 - 0.012, (d.sill + d.belt) / 2)) - 0.012), d.sill, d.d0], back: d.d1, cut, door: doorFrom, shell: shellFrom }
  }
  if (models.has('svc:ambulance') && (!only || only.includes('svc:ambulance'))) cutBack(data, models.get('svc:ambulance'))
  return data
}
