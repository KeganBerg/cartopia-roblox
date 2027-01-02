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
// Climbed into over the side or through the roof: a rail buggy, a gun truck, a digger under a dome.
// Or under a bubble of glass that a door would take a slice out of.
const NO_DOOR = new Set(['dunerunner', 'tusker', 'motherlode', 'tomorrow', 'stratos', 'masquerade'])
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
  const side = cabin.hip[0] > 0 ? 1 : -1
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
  // The belt: where the side glass starts, or an open car's body stops.
  // (The tallest stretch of glass there: a badge or a lamp of the same glass lower down isn't it.)
  let belt = 0, top = 0
  for (let y = hy - 0.04; y < 1 && !round; y += STEP) {
    if (!isGlass.has(view.at(zw, y))) continue
    const from = y
    while (y < 1 && isGlass.has(view.at(zw, y + STEP))) y += STEP
    if (y - from > top - belt) { belt = from; top = y }
  }
  const open = top - belt < 0.03
  if (open) {
    belt = sill + 0.03
    const out = Math.max(...[0.03, 0.06, 0.09, 0.12].map((k) => view.out(zw, sill + k)))
    while (belt < 1 && view.out(zw, belt + STEP) > Math.max(0, out - 0.075)) belt += STEP
    top = belt
  }
  if (belt - sill < 0.05 || belt > hy + 0.3) return null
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
  // (No room for a door between the wheels.)
  if (d0 - d1 < 0.15) return null
  // (Over a side pipe or a step that runs along under it, which stay with the car.)
  sill = Math.max(sill, railTop(view, isPaint, isGlass, wheelSet, d0, d1, sill, belt))
  const lower = [[d0, sill + 0.012], [d1, sill + 0.012], [d1, belt], [d0, belt]]
  let upper = null
  if (!open) {
    const lean = (y) => { let z = zw; while (z < d0 + 0.3 && isGlass.has(view.at(z + STEP, y))) z += STEP; return z }
    // (Its front edge a pillar's width behind the glass's own, straight from the belt to the top.)
    const ya = belt + 0.014, yb = top - 0.012
    const za = Math.min(lean(ya) - 0.016, d0), zb = Math.min(lean(yb) - 0.016, za)
    top -= 0.004
    // (Glass that keeps going forward of the door, a van's, stops at the door's own front edge.)
    upper = [[za, belt], [d1, belt], [d1, top], [Math.max(zb, d1 + 0.04), top]]
  }
  // In as far as the lining: the skin's own line, a door's thickness in, clear of the seat.
  const skin = (y0, y1) => { let least = 9; for (let z = d1 + 0.01; z < d0 - 0.01; z += 0.012) for (let y = y0; y < y1; y += 0.012) { const x = view.out(z, y); if (x > 0) least = Math.min(least, x) } return least }
  const inLow = Math.max(Math.abs(cabin.hip[0]) + 0.075, skin(sill + 0.03, belt - 0.02) - 0.055)
  // (Above the belt, what's seen through an open window, the wheel or the far side, isn't the door's.)
  let glassIn = 9
  if (upper) for (let z = d1 + 0.01; z < d0 - 0.01; z += 0.012) for (let y = belt + 0.01; y < top - 0.01; y += 0.012) { const k = view.at(z, y), x = view.out(z, y); if ((isGlass.has(k) || isPaint.has(k)) && x > Math.abs(cabin.hip[0]) + 0.012) glassIn = Math.min(glassIn, x) }
  const inHigh = upper ? (glassIn < 9 ? glassIn : inLow) - 0.012 : 0
  return { side, view, lower, upper, inLow, inHigh, d0, d1, sill, belt, open }
}

// Where a round badge lies flat on the door (a crew's emblem, shared/Models/Trim): its middle on the
// paint, how the paint leans there (out = x + ny * up + nz * forward) and the badge's half width. As
// big as the door allows, smaller where its side is too curved to lie on.
export function badgeOn(out, d0, d1, sill, belt) {
  const y = (sill + belt) / 2 + (belt - sill) * 0.02, z = (d0 + d1) / 2
  for (let r = Math.min((belt - sill) * 0.4, (d0 - d1) * 0.36, 0.1); r >= 0.045; r -= 0.005) {
    const at = []
    for (let i = -6; i <= 6; i++) for (let j = -6; j <= 6; j++) if (i * i + j * j <= 36) at.push([(i / 6) * r, (j / 6) * r, out(z + (j / 6) * r, y + (i / 6) * r)])
    if (at.some((p) => p[2] < 0)) continue
    // (The spots are even about the middle, so each slope stands alone.)
    const n = at.length, mean = at.reduce((s, p) => s + p[2], 0) / n
    const uu = at.reduce((s, p) => s + p[0] * p[0], 0), vv = at.reduce((s, p) => s + p[1] * p[1], 0)
    const ny = at.reduce((s, p) => s + p[0] * p[2], 0) / uu, nz = at.reduce((s, p) => s + p[1] * p[2], 0) / vv
    const off = at.map((p) => p[2] - mean - ny * p[0] - nz * p[1]), high = Math.max(...off), low = Math.min(...off)
    if (high - low <= 0.013 || r - 0.005 < 0.045) return high - low <= 0.03 ? { x: mean + high + 0.0015, y, z, ny, nz, r } : null
  }
  return null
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

// Cuts every car's door. Adds the models to `data` and says where each hangs in data.doorsOf.
export function cutDoors(data, only) {
  data.doorsOf = {}
  const models = new Map(data.models.map((m) => [m.id, m]))
  for (const [car, cabin] of Object.entries(data.cabins ?? {})) {
    const model = models.get(car)
    // (A town service's car is nobody's to get in.)
    if (!model || cabin.tall || car.includes(':') || NO_DOOR.has(car) || (only && !only.includes(car))) continue
    const wheels = data.wheelsOf?.[car] ?? [], paint = model.paint ?? [], glass = data.trimOf?.[car]?.tint ?? []
    const tris = model.pieces.map((p) => trianglesOf(p, data.geos))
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
    const halve = (list, trim) => {
      const inside = [], left = []
      for (const t of list) {
        let [got, rest] = carve(t, d.lower, side, d.inLow)
        if (d.open && trim) rest = rest.flatMap((r) => { const [more, still] = carve(r, rail, side, d.inLow - 0.05); if (more) inside.push(more); return still })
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
          const frame = y0 > d.belt - 0.05 && y1 - y0 > 0.07 && z1 - z0 > 0.06 && z1 > d.d0 - (d.d0 - d.d1) * 0.45
          if (handle || (line && on < 0.5) || frame) { left.push(...bit); continue }
        }
        // (An ear or a lamp hung over the window from the roof isn't cut in two.)
        if (got.length && rest.length && y0 > d.belt - 0.1 && y1 > d.belt + 0.08 && z1 - z0 < 0.35 && y1 - y0 < 0.4 && x1 > d.view.skin(d.d1 + 0.02, d.belt - 0.03) - 0.02) { left.push(...bit); continue }
        inside.push(...got); left.push(...rest)
      }
      return [inside, left]
    }
    const whole = new Set([...paint, ...glass])
    model.pieces.forEach((piece, i) => {
      if (skip.has(i) || !tris[i]) return
      const [inside, left] = sort(tris[i], !whole.has(i))
      if (!inside.length) return
      cut.push(i)
      add(door, doorFrom, inside, piece.look, i)
      add(shell, shellFrom, left, piece.look, i)
    })
    // The door's edges and lining, and the frame it leaves: from the lining out to just inside the skin.
    const outline = (inset) => d.lower.map(([z, y]) => [z + (z > (d.d0 + d.d1) / 2 ? -inset : inset), y + (y > (d.sill + d.belt) / 2 ? -inset : inset)])
    // (Just inside the skin all about that spot: a side that curves in at a corner had it poking through.)
    const outAt = (z, y) => {
      let least = 9
      for (const dz of [-0.018, 0, 0.018]) for (const dy of [-0.024, -0.012, 0, 0.012, 0.024]) {
        const x = d.view.out(Math.min(d.d0 - 0.008, Math.max(d.d1 + 0.008, z + dz)), Math.min(d.belt - 0.004, Math.max(d.sill + 0.02, y + dy)))
        if (x > 0) least = Math.min(least, x)
      }
      return Math.max(d.inLow + 0.004, (least < 9 ? least : d.inLow) - 0.012)
    }
    // (From `inn` in, on each side of the outline but the ones left out.)
    const rim = (o, inn, not) => o.flatMap((a, i) => {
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
      ...rim(edge, lip, -1),
      ...edge.map((a, i) => { const j = (i + 1) % 4; return [[side * lip, a[1], a[0]], [side * lip, edge[j][1], edge[j][0]], [side * (d.inLow + 0.002), face[j][1], face[j][0]], [side * (d.inLow + 0.002), face[i][1], face[i][0]]] }),
      face.map(([z, y]) => [side * (d.inLow + 0.002), y, z]),
    ]), LINING, -1)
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
    add(shell, shellFrom, both([...rim(outline(-0.001), d.inLow, 2), ...box]), LINING, -1)
    data.models.push({ id: `door:${car}`, kind: 'piece', pieces: door }, { id: `shell:${car}`, kind: 'piece', pieces: shell })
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
    data.doorsOf[car] = { badge: badgeOn(d.view.skin, d.d0, d.d1, d.sill, d.belt), open: d.open, height: (d.upper ? d.upper[2][1] : d.belt) - d.sill, panels: pdoor.length ? panels : null, side, hinge: [side * (Math.max(d.inLow + 0.03, d.view.out(d.d0 - 0.012, (d.sill + d.belt) / 2)) - 0.012), d.sill, d.d0], back: d.d1, cut, door: doorFrom, shell: shellFrom }
  }
  return data
}
