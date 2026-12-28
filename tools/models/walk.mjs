// Touch-ups for buildings seen at a player's eye height. The web game only shows its buildings from
// its high town camera, where nobody sees a prop half sunk into a wall or the bare back of a shop;
// in Roblox players walk right up to them. Runs on each building's converted parts (studs, as
// build.mjs writes them: [kind, x, y, z, qx, qy, qz, qw, sx, sy, sz, look, mesh?]).
//
// 1. Props standing on the ground that are sunk deep into a wall (the garage's tyre stack sat
//    inside its side wall, so only three black slivers showed) move out to the nearest free spot.
// 2. Big bare walls get a few windows, in the stretches no other piece covers.
// 3. Two pieces whose faces lie in the same plane, in different colours, flicker through each other
//    as the camera moves: the smaller one (a trim, a panel, a door) stands a hair proud.

// A wall: an upright block at least this tall (studs), this wide and deep, standing on the ground.
const WALL_HIGH = 10
const WALL_WIDE = 8
// A prop: a piece no longer than this, whose bottom is this close to the ground.
const PROP = 8
const GROUND = 2.5
// Props sunk at least this far into a wall (studs, and this share of their own size) move out.
const SUNK = 1
const SUNK_SHARE = 0.3
// Gap left between a moved prop and the wall.
const GAP = 0.2
// Windows: size (studs), the most a face takes, the least room round each, and how bare a face
// must be (share of its area other pieces cover) to get them.
const WIN_W = 4.4
const WIN_H = 5.2
const WIN_MAX = 4
const WIN_ROOM = 2.2
const BARE = 0.25
// Faces narrower than this get no windows.
const FACE_MIN = 12

const EPS = 1e-3

// A part's unit axes (columns of its rotation).
function axesOf(p) {
  const [qx, qy, qz, qw] = p.slice(4, 8)
  return [
    [1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy + qz * qw), 2 * (qx * qz - qy * qw)],
    [2 * (qx * qy - qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz + qx * qw)],
    [2 * (qx * qz + qy * qw), 2 * (qy * qz - qx * qw), 1 - 2 * (qx * qx + qy * qy)],
  ]
}
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

// A part's extent along each of the frame's axes: [lo, hi] for each, round its middle.
function extent(p, frame) {
  const ax = axesOf(p)
  const c = [p[1], p[2], p[3]]
  return frame.map((f) => {
    const mid = dot(c, f)
    let half = 0
    for (let i = 0; i < 3; i++) half += Math.abs(dot(ax[i], f)) * p[8 + i] / 2
    return [mid - half, mid + half]
  })
}

// Walls: upright blocks turned only about the vertical, with their own level frame.
function wallsOf(parts, looks) {
  const walls = []
  for (const p of parts) {
    if (p[0] !== 'b') continue
    const look = looks[p[11] - 1]
    if (look.transparency > 0.05 || look.material === 'Glass' || look.material === 'Neon' || look.glass) continue
    const [qx, qy, qz, qw] = p.slice(4, 8)
    if (Math.abs(qx) > EPS || Math.abs(qz) > EPS) continue
    if (p[9] < WALL_HIGH || p[8] < WALL_WIDE || p[10] < WALL_WIDE) continue
    if (p[2] - p[9] / 2 > GROUND) continue
    const t = 2 * Math.atan2(qy, qw)
    const frame = [[Math.cos(t), 0, -Math.sin(t)], [0, 1, 0], [Math.sin(t), 0, Math.cos(t)]]
    walls.push({ p, frame, box: extent(p, frame) })
  }
  return walls
}

const overlaps = (a, b, pad = 0) => a.every(([lo, hi], k) => lo < b[k][1] - pad && hi > b[k][0] + pad)

// The ground the building stands on: its lot, from every piece lying low.
function lotOf(parts) {
  const lot = [[Infinity, -Infinity], [Infinity, -Infinity]]
  const world = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  for (const p of parts) {
    const e = extent(p, world)
    if (e[1][0] > GROUND) continue
    lot[0] = [Math.min(lot[0][0], e[0][0]), Math.max(lot[0][1], e[0][1])]
    lot[1] = [Math.min(lot[1][0], e[2][0]), Math.max(lot[1][1], e[2][1])]
  }
  return lot
}

// The union of several extents.
const union = (list) => list[0].map((_, k) => [Math.min(...list.map((e) => e[k][0])), Math.max(...list.map((e) => e[k][1]))])

function moveProps(parts, walls, size, fixed) {
  // On its own tiles, or failing that the ground its pieces cover.
  const lot = size ? [[-size[0] / 2, size[0] / 2], [-size[1] / 2, size[1] / 2]] : lotOf(parts)
  const world = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  const isWall = new Set(walls.map((w) => w.p))
  // Props, with the ones stacked on the same spot (a pile of tyres) moving together.
  const stacks = new Map()
  for (const p of parts) {
    if (isWall.has(p) || fixed.has(p) || Math.max(p[8], p[9], p[10]) > PROP) continue
    const k = `${Math.round(p[1] * 10)},${Math.round(p[3] * 10)}`
    if (!stacks.has(k)) stacks.set(k, [])
    stacks.get(k).push(p)
  }
  let moved = 0
  for (const stack of stacks.values()) {
    const mine = new Set(stack)
    const solid = (o) => o[9] > 1 && !isWall.has(o) && !mine.has(o)
    for (const w of walls) {
      const e = union(stack.map((p) => extent(p, w.frame)))
      if (e[1][0] > GROUND || !overlaps(e, w.box)) continue
      // How far it is sunk, and the moves that bring it out, along the wall's level axes.
      const tries = []
      for (const k of [0, 2]) {
        const out = [w.box[k][1] - e[k][0], e[k][1] - w.box[k][0]]
        const sunk = Math.min(...out)
        if (sunk < SUNK || sunk < SUNK_SHARE * (e[k][1] - e[k][0])) {
          tries.length = 0
          break
        }
        tries.push({ k, d: out[0] + GAP }, { k, d: -(out[1] + GAP) })
      }
      // Whole inside the wall (hidden) or barely touching it: leave it.
      if (!tries.length || e.every(([lo, hi], k) => k === 1 || (lo >= w.box[k][0] && hi <= w.box[k][1]))) continue
      tries.sort((a, b) => Math.abs(a.d) - Math.abs(b.d))
      // Further along each way out too, in half studs, past anything already standing there.
      const ways = tries.flatMap((t) => Array.from({ length: 41 }, (_, i) => ({ k: t.k, d: t.d + Math.sign(t.d) * i * 0.5 })))
      for (const t of ways) {
        const shift = w.frame[t.k].map((x) => x * t.d)
        const qs = stack.map((p) => {
          const q = [...p]
          for (let i = 0; i < 3; i++) q[1 + i] += shift[i]
          return q
        })
        const at = union(qs.map((q) => extent(q, world)))
        if (at[0][0] < lot[0][0] - EPS || at[0][1] > lot[0][1] + EPS || at[2][0] < lot[1][0] - EPS || at[2][1] > lot[1][1] + EPS) continue
        // Not into a wall or another solid piece.
        if (parts.some((o) => solid(o) && overlaps(extent(o, world), at, 0.05))) continue
        if (walls.some((o) => qs.some((q) => overlaps(o.box, extent(q, o.frame), 0.05)))) continue
        stack.forEach((p, j) => {
          for (let i = 0; i < 3; i++) p[1 + i] = qs[j][1 + i]
        })
        moved += stack.length
        break
      }
      break
    }
  }
  return moved
}

// Free stretches of [lo, hi] once the taken intervals are cut out.
function freeSpans(lo, hi, taken) {
  const spans = []
  let at = lo
  for (const [a, b] of [...taken].sort((x, y) => x[0] - y[0])) {
    if (a > at) spans.push([at, Math.min(a, hi)])
    at = Math.max(at, b)
  }
  if (at < hi) spans.push([at, hi])
  return spans.filter(([a, b]) => b > a)
}

function addWindows(parts, walls, frameLook, glassLook) {
  const added = []
  const others = parts.slice()
  for (const w of walls) {
    const [bx, by, bz] = w.box
    const height = by[1] - Math.max(by[0], 0)
    for (const [k, side] of [[0, 1], [0, -1], [2, 1], [2, -1]]) {
      const across = k === 0 ? 2 : 0
      const span = w.box[across]
      if (span[1] - span[0] < FACE_MIN) continue
      const plane = side > 0 ? w.box[k][1] : w.box[k][0]
      const rows = height >= 28 ? 2 : 1
      let ys = rows === 2 ? [height * 0.3, height * 0.68] : [Math.min(height * 0.5, 8.5)]
      const base = Math.max(by[0], 0)
      // What lies against this face (within a stud and a half of it) or in front of it.
      let taken = []
      const against = []
      let covered = 0
      for (const o of others) {
        if (o === w.p) continue
        const e = extent(o, w.frame)
        const near = side > 0 ? e[k][1] > plane - 0.3 && e[k][0] < plane + 1.5 : e[k][0] < plane + 0.3 && e[k][1] > plane - 1.5
        if (!near) continue
        const a = Math.max(e[across][0], span[0]), b = Math.min(e[across][1], span[1])
        const y0 = Math.max(e[1][0], by[0]), y1 = Math.min(e[1][1], by[1])
        if (b <= a || y1 <= y0) continue
        covered += (b - a) * (y1 - y0)
        against.push({ a, b, y: e[1] })
      }
      if (covered > BARE * (span[1] - span[0]) * height) continue
      // Anything at window height keeps the windows clear of it.
      const inWay = (y) => against.filter((o) => o.y[1] > base + y - WIN_H / 2 - 1 && o.y[0] < base + y + WIN_H / 2 + 1).map((o) => [o.a - 1, o.b + 1])
      taken = ys.flatMap(inWay)
      // A band right across the wall at that height left it bare (the library's back): the windows go
      // above and below it.
      if (!freeSpans(span[0] + WIN_ROOM, span[1] - WIN_ROOM, taken).some(([a, b]) => b - a >= WIN_W)) {
        const clear = []
        for (let y = WIN_H / 2 + 2.5; y < height - WIN_H / 2 - 1.5; y += 0.5) {
          if (clear.length && y - clear.at(-1) < WIN_H + 3) continue
          if (freeSpans(span[0] + WIN_ROOM, span[1] - WIN_ROOM, inWay(y)).some(([a, b]) => b - a >= (span[1] - span[0]) / 2)) clear.push(y)
        }
        ys = clear.length > 2 ? [clear[0], clear[Math.floor(clear.length / 2)]] : clear
        taken = ys.flatMap(inWay)
      }
      let n = 0
      for (const [a, b] of freeSpans(span[0] + WIN_ROOM, span[1] - WIN_ROOM, taken)) {
        const fit = Math.min(WIN_MAX - n, Math.floor((b - a + WIN_ROOM) / (WIN_W + WIN_ROOM * 1.6)))
        if (fit < 1) continue
        const step = (b - a) / fit
        for (let i = 0; i < fit; i++) {
          const u = a + step * (i + 0.5)
          for (const y of ys) {
            const at = (depth) => {
              const pos = [0, 0, 0]
              const local = []
              local[k] = plane + side * depth
              local[1] = base + y
              local[across] = u
              for (let c = 0; c < 3; c++) pos[c] = w.frame[0][c] * local[0] + w.frame[1][c] * local[1] + w.frame[2][c] * local[2]
              return pos
            }
            // The face's own frame: the window's thin side points out of the wall.
            const size = (wide, high, thick) => (k === 0 ? [thick, high, wide] : [wide, high, thick])
            const q = w.p.slice(4, 8)
            parts.push(['b', ...at(0.12), ...q, ...size(WIN_W + 0.8, WIN_H + 0.8, 0.24), frameLook])
            parts.push(['b', ...at(0.18), ...q, ...size(WIN_W, WIN_H, 0.24), glassLook])
            added.push(2)
          }
        }
        n += fit
      }
    }
  }
  return added.length
}

// Faces closer than this (studs) count as one plane; how far proud a piece is made to stand; the
// least overlap (square studs) worth it.
const SAME_PLANE = 0.06
const PROUD = 0.08
const OVERLAP = 0.3

// The world axis a part's own axis runs along (0, 1, 2), or -1 when it's slanted.
const alongOf = (v) => v.findIndex((x) => Math.abs(x) > 0.9995)

export function settleFaces(parts, looks) {
  const seen = (p) => (p[0] === 'b' || p[0] === 'c') && looks[p[11] - 1].transparency <= 0.95
  const kind = (p) => { const l = looks[p[11] - 1]; return `${l.color}/${l.material}` }
  const world = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  const raised = new Set()
  // (A part made longer one way changes what its other faces overlap: a second round catches those.)
  for (let round = 0; round < 3; round++) {
    const faces = new Map()
    parts.forEach((p, i) => {
      if (!seen(p)) return
      const e = extent(p, world)
      axesOf(p).forEach((v, own) => {
        // (A cylinder's flat ends are across its own X.)
        if (p[0] === 'c' && own !== 0) return
        const k = alongOf(v)
        if (k < 0) return
        const [a, b] = [0, 1, 2].filter((x) => x !== k)
        for (const side of [1, -1]) {
          if (k === 1 && side < 0) continue // (undersides)
          const key = `${k}${side}`
          if (!faces.has(key)) faces.set(key, [])
          faces.get(key).push({ i, own, k, side, out: side * (side > 0 ? e[k][1] : e[k][0]), box: [e[a], e[b]], area: (e[a][1] - e[a][0]) * (e[b][1] - e[b][0]) })
        }
      })
    })
    const before = raised.size
    let moved = 0
    for (const list of faces.values()) {
      // From the biggest face (the wall) to the smallest (the detail), of two alike the later drawn
      // last: each steps out until it's clear of every face already settled that it lies over.
      list.sort((x, y) => (Math.abs(x.area - y.area) > 0.02 * x.area ? y.area - x.area : x.i - y.i))
      const settled = []
      for (const f of list) {
        const near = settled.filter((g) => {
          if (g.i === f.i || g.out < f.out - SAME_PLANE || g.out > f.out + 1 || kind(parts[f.i]) === kind(parts[g.i])) return false
          const w = Math.min(f.box[0][1], g.box[0][1]) - Math.max(f.box[0][0], g.box[0][0])
          const h = Math.min(f.box[1][1], g.box[1][1]) - Math.max(f.box[1][0], g.box[1][0])
          return w >= 0.1 && h >= 0.1 && w * h >= OVERLAP
        }).sort((x, y) => x.out - y.out)
        let out = f.out
        for (const g of near) if (Math.abs(g.out - out) < SAME_PLANE - 1e-6) out = g.out + PROUD
        if (out > f.out) {
          const p = parts[f.i], step = out - f.out
          p[8 + f.own] += step
          p[1 + f.k] += (f.side * step) / 2
          // Curved paint and lettering lying on a top goes up with it, or it's buried.
          if (f.k === 1) {
            for (const q of parts) {
              if (q[0] !== 'm') continue
              const e = extent(q, world)
              if (e[1][1] - e[1][0] > 0.1 || e[1][1] < f.out - 0.05 || e[1][1] > out + 0.04) continue
              if (e[0][0] >= f.box[0][1] || e[0][1] <= f.box[0][0] || e[2][0] >= f.box[1][1] || e[2][1] <= f.box[1][0]) continue
              q[2] += out + 0.05 - e[1][1]
            }
          }
          f.out = out
          raised.add(f.i)
          moved++
        }
        settled.push(f)
      }
    }
    if (!moved && raised.size === before) break
  }
  return raised.size
}

// A pool's water or a mat drawn a hair under the top of the solid slab it's set in can't be seen:
// it comes up to lie on it.
export function liftSheets(parts, looks) {
  const world = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  const seen = (p) => (p[0] === 'b' || p[0] === 'c') && looks[p[11] - 1].transparency <= 0.05
  const all = parts.filter(seen).map((p) => ({ p, e: extent(p, world) }))
  let n = 0
  for (const s of all) {
    if (s.e[1][1] - s.e[1][0] > 0.1 || s.e[0][1] - s.e[0][0] < 2 || s.e[2][1] - s.e[2][0] < 2) continue
    let top = s.e[1][1]
    for (const o of all) {
      const under = o.e[1][1] - s.e[1][1]
      if (o.p[0] !== 'b' || under < 0 || under > 0.3 || o.e[1][0] >= s.e[1][0] || looks[o.p[11] - 1].color === looks[s.p[11] - 1].color) continue
      if (![0, 2].every((k) => o.e[k][0] < s.e[k][0] - 0.05 && o.e[k][1] > s.e[k][1] + 0.05)) continue
      top = Math.max(top, o.e[1][1] + 0.08)
    }
    if (top > s.e[1][1]) {
      s.p[2] += top - s.e[1][1]
      n++
      if (process.env.WALK_LOG) console.log('  sheet', looks[s.p[11] - 1].color, s.p.slice(1, 4), s.p.slice(8, 11))
    }
  }
  return n
}

// A merged block's long signboard whose lettering panel kept its single width: the panel fills it.
export function widenSigns(parts, looks) {
  for (const s of parts) {
    if (s[0] !== 'b' || !looks[s[11] - 1].text || s[10] > 1) continue
    const frame = axesOf(s)
    const at = extent(s, frame)
    const mid = (at[0][0] + at[0][1]) / 2
    for (const p of parts) {
      if (p === s || p[0] !== 'b' || looks[p[11] - 1].text) continue
      const e = extent(p, frame)
      const wide = e[0][1] - e[0][0], high = e[1][1] - e[1][0]
      if (wide < 1.3 * s[8] || wide > 4 * s[8] || high < 0.95 * s[9] || high > 1.6 * s[9] || e[2][1] - e[2][0] > 1.5) continue
      if (Math.abs((e[0][0] + e[0][1]) / 2 - mid) > 0.6 || e[1][0] > at[1][0] + 0.1 || e[1][1] < at[1][1] - 0.1) continue
      if (e[2][1] > at[2][1] + 0.05 || e[2][1] < at[2][0] - 0.4) continue
      s[8] = wide - Math.max(0.6, high - s[9])
      break
    }
  }
}

// A helipad's white H (the web paints it in the pad's texture). `pads`: the pad pieces.
export function markPads(parts, pads, white) {
  const world = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  for (const p of pads) {
    const e = extent(p, world)
    const across = Math.min(e[0][1] - e[0][0], e[2][1] - e[2][0])
    const [long, wide, bar] = [0.44, 0.34, 0.1].map((k) => k * across)
    const x = (e[0][0] + e[0][1]) / 2, z = (e[2][0] + e[2][1]) / 2, y = e[1][1] + 0.04
    for (const [dx, w, d] of [[-(wide - bar) / 2, bar, long], [(wide - bar) / 2, bar, long], [0, wide - 2 * bar, bar]]) parts.push(['b', x + dx, y, z, 0, 0, 0, 1, w, 0.08, d, white])
  }
}

// Signs whose lettering something pokes through (a window on the wall behind, the posts that hold it
// up): the sign comes forward until its face is clear, its back staying where it was. `curved`: how
// far it may come to clear a curved piece too (the car wash's tunnel).
const SIGN_REACH = 1
export function clearSigns(parts, looks, curved = 0, panels = []) {
  let n = 0
  for (const s of parts) {
    if (s[0] !== 'b' || !(looks[s[11] - 1].text || panels.includes(s)) || s[10] > 1) continue
    const frame = axesOf(s)
    const at = extent(s, frame)
    const front = at[2][1]
    let out = front
    for (const p of parts) {
      const reach = p[0] === 'm' ? curved : SIGN_REACH
      if (p === s || !reach || looks[p[11] - 1].text || looks[p[11] - 1].transparency > 0.9) continue
      const e = extent(p, frame)
      const w = Math.min(e[0][1], at[0][1]) - Math.max(e[0][0], at[0][0])
      const h = Math.min(e[1][1], at[1][1]) - Math.max(e[1][0], at[1][0])
      if (w < 0.1 || h < 0.25 || w * h < 0.008 * s[8] * s[9]) continue
      if (e[2][1] > front - 0.03 && e[2][1] < front + reach && e[2][0] < front) out = Math.max(out, e[2][1] + 0.08)
    }
    // (Unless that puts it inside something else, a hedge say.)
    const buried = parts.some((p) => {
      if (p === s || p[0] !== 'b') return false
      const e = extent(p, frame)
      const w = Math.min(e[0][1], at[0][1]) - Math.max(e[0][0], at[0][0])
      const h = Math.min(e[1][1], at[1][1]) - Math.max(e[1][0], at[1][0])
      return w > 0 && h > 0 && w * h > 0.3 * s[8] * s[9] && e[2][1] > out && e[2][0] < out
    })
    if (out > front && !buried) {
      const step = out - front
      s[10] += step
      for (let c = 0; c < 3; c++) s[1 + c] += (frame[2][c] * step) / 2
      n++
    }
  }
  return n
}

// A chequered panel (the web's checkerTex, which Roblox would draw plain white): its black squares,
// in one row on a narrow strip and two on a banner.
export function chequer(parts, panels, black) {
  for (const p of panels) {
    const [, , front] = axesOf(p)
    const [across, up] = axesOf(p)
    const rows = p[9] >= 2 ? 2 : 1
    const high = p[9] / rows
    const cols = Math.round(p[8] / high)
    const wide = p[8] / cols
    for (let r = 0; r < rows; r++) {
      for (let c = r % 2; c < cols; c += 2) {
        const u = (c + 0.5) * wide - p[8] / 2, v = p[9] / 2 - (r + 0.5) * high, d = p[10] / 2 + 0.04
        parts.push(['b', ...[0, 1, 2].map((k) => p[1 + k] + across[k] * u + up[k] * v + front[k] * d), ...p.slice(4, 8), wide, high, 0.08, black])
      }
    }
  }
}

// A fuel pump's face (the web's pumpTex, whose words alone made it across: pale green numbers on a
// bare white pump): its colour band, the dark price screen behind the numbers and the hose's holster.
export function pumpFaces(parts, faces, { white, band, screen, holster }) {
  for (const p of faces) {
    const [across, up, front] = axesOf(p)
    const [w, h] = [p[8], p[9]]
    const at = (y, out) => [0, 1, 2].map((k) => p[1 + k] + up[k] * y * h + front[k] * out)
    const piece = (y, out, wide, high, look) => ['b', ...at(y, out), ...p.slice(4, 8), wide * w, high * h, 0.08, look]
    const added = [[...p.slice(0, 11), white], piece(0.39, 0.03, 1, 0.22, band), piece(-0.25, 0.03, 0.4, 0.26, holster)]
    p.splice(0, p.length, ...piece(0.09, 0.05, 0.74, 0.24, screen))
    parts.push(...added)
  }
}

// A sign that is only a bare board (the Showroom's): a frame round it, standing just behind its face.
export function frameSign(parts, s, look) {
  const front = axesOf(s)[2]
  parts.push(['b', ...[0, 1, 2].map((k) => s[1 + k] + front[k] * (s[10] / 2 - 0.2)), ...s.slice(4, 8), s[8] + 0.9, s[9] + 0.9, 0.24, look])
}

// lot: the building's footprint in studs, [width, depth], round the origin (when the export gave it).
// (fixed: parts that stay where they are, one car in several pieces.)
export function polishBuilding(parts, lot, looks, frameLook, glassLook, curved, panels, fixed = new Set()) {
  liftSheets(parts, looks)
  const walls = wallsOf(parts, looks)
  if (!walls.length) return { moved: 0, windows: 0, settled: settleFaces(parts, looks), signs: clearSigns(parts, looks, curved, panels) }
  const moved = moveProps(parts, walls, lot, fixed)
  const windows = addWindows(parts, walls, frameLook, glassLook)
  return { moved, windows, settled: settleFaces(parts, looks), signs: clearSigns(parts, looks, curved, panels) }
}

// Takes the bulbs (and the wire between them) that `gone` picks out of the strings on a roof's edge.
function dropBulbs(parts, looks, gone) {
  for (let i = parts.length - 1; i >= 0; i--) {
    const p = parts[i], [thin, mid, long] = p.slice(8, 11).sort((a, b) => a - b)
    const wire = looks[p[11] - 1].color === '#263238' && mid < 0.15 && long < 3.5
    const bulb = thin > 0.4 && long < 0.9 && looks[p[11] - 1].material === 'Neon'
    if ((wire || bulb) && gone(p)) parts.splice(i, 1)
  }
}

// Turned by `angle` about its own z.
function rolled(p, angle) {
  const [x, y, z, w] = p.slice(4, 8), s = Math.sin(angle / 2), c = Math.cos(angle / 2)
  p.splice(4, 4, x * c + y * s, y * c - x * s, z * c + w * s, w * c - z * s)
}

// Small pieces many buildings share, found by what they are at any size (a merged block's are bigger).
function mendSmall(parts, looks) {
  const color = (p) => looks[p[11] - 1].color
  const alike = (a, b, by = 0.05) => Math.abs(a - b) < by * Math.max(Math.abs(a), Math.abs(b), 0.2)
  const shape = (p, x, y, z) => alike(p[9] / p[8], y / x) && alike(p[10] / p[8], z / x)
  const added = []
  for (const p of parts) {
    if (looks[p[11] - 1].text) continue
    const [across, up, front] = axesOf(p)
    // A shop tower's balcony front hung over its slab, open at both ends: it reaches the slab, with a side at each end.
    if (p[0] === 'b' && shape(p, 3.6, 1, 0.12)) {
      const k = p[8] / 3.6
      const slab = parts.find((q) => q[0] === 'b' && shape(q, 3.6, 0.3, 1.8) && alike(q[8], p[8]) && Math.hypot(q[1] - p[1], q[2] - p[2], q[3] - p[3]) < 1.5 * k)
      if (!slab) continue
      const low = slab[2] + slab[9] / 2 - 0.02
      const top = p[2] + p[9] / 2
      ;[p[2], p[9]] = [(low + top) / 2, top - low]
      const deep = slab[10] - p[10]
      for (const s of [-1, 1]) {
        const at = [0, 1, 2].map((j) => p[1 + j] + across[j] * s * (p[8] - p[10]) / 2 - front[j] * (deep + p[10]) / 2)
        added.push(['b', ...at, ...p.slice(4, 8), p[10], p[9], deep, p[11]])
      }
      continue
    }
    // A bench's back floated over its seat.
    if (p[0] === 'b' && p[9] > p[10] * 3 && p[8] > p[9] * 3 && p[8] > 3 && p[8] < 10 && p[9] < 2.6 && p[2] < 9) {
      const seat = parts.find((q) => q !== p && q[0] === 'b' && q[11] === p[11] && alike(q[8], p[8]) && q[9] < q[10] / 2 && q[2] < p[2] && Math.hypot(q[1] - p[1], q[3] - p[3]) < 0.8 * p[9] + 0.5 && p[2] - q[2] < 1.6 * p[9])
      const gap = seat && p[2] - p[9] / 2 - (seat[2] - seat[9] / 2)
      if (seat && up[1] > 0.99 && gap > 0) [p[2], p[9]] = [p[2] - gap / 2, p[9] + gap]
      continue
    }
    // The sky bridge's struts leaned the wrong way, their feet in mid-air: from the towers up to it.
    if (p[0] === 'b' && color(p) === '#263238' && shape(p, 0.5, 5, 0.5) && Math.abs(up[1] - Math.cos(0.7)) < 0.01) {
      rolled(p, across[1] > 0 ? -1.4 : 1.4)
      p[2] += 0.3 * (p[9] / 5)
      continue
    }
    // A street planter's tree in winter was a bare pole: a few branches.
    if (p[0] !== 'b' && color(p) === '#5d4037' && up[1] > 0.99 && shape(p, 0.52, 5, 0.6)) {
      const k = p[9]
      ;[[0.74, 0.55, 0.36], [0.86, -0.6, 0.32], [0.64, -0.5, 0.26], [0.98, 0.18, 0.24]].forEach(([at, lean, long], i) => {
        const turn = i * 1.3
        const dir = [Math.sin(lean) * Math.cos(turn), Math.cos(lean), Math.sin(lean) * Math.sin(turn)]
        // (From straight up to dir: about the level axis square to it.)
        const s = Math.sin(lean / 2)
        const q = [Math.sin(turn) * s, 0, -Math.cos(turn) * s, Math.cos(lean / 2)]
        const base = [p[1], p[2] - k / 2 + k * at, p[3]]
        const twig = [...p]
        for (let j = 0; j < 3; j++) twig[1 + j] = base[j] + dir[j] * (k * long) / 2
        twig.splice(4, 4, ...q)
        twig.splice(8, 3, p[8] * 0.6, k * long, p[10] * 0.6)
        added.push(twig)
      })
    }
  }
  parts.push(...added)
}

// Where someone in the street looks up from: how far before the roof's edge, how high, and how much
// further off a tall building is seen from.
const LOOK_FROM = { far: 34, high: 5, tall: 1.3 }
// The letters' share of a sign's height, and the most a sign is raised (one
// that needs more stands behind something else).
const LETTERS = 0.74
const MOST_RAISED = 4.2
// (TownView lifts a roof's thin top layer about this much off the block under it.)
const LAYER = 0.45

// A sign standing on a roof, whose words the roof's own edge cut off from the street below: raised
// clear of it, frame, posts and all.
function liftRoofSigns(parts, looks) {
  const textOf = (p) => looks[p[11] - 1].text?.text
  const level = (p) => Math.abs(p[4]) < EPS && Math.abs(p[6]) < EPS
  const moved = new Set()
  for (const t of parts.filter((p) => p[0] === 'b' && textOf(p) && level(p) && p[9] > 2 && p[8] > p[9] * 1.5 && p[2] > 8)) {
    if (moved.has(t)) continue
    const frame = axesOf(t)
    const box = extent(t, frame)
    const [u, v, f] = box
    // The edge in front of it: whatever tops out near the words' foot, across a good part of them.
    let need = 0
    const foot = t[2] - (t[9] * LETTERS) / 2
    for (const p of parts) {
      if (p === t || p[0] !== 'b' || looks[p[11] - 1].transparency > 0.5) continue
      const e = extent(p, frame)
      const out = e[2][1] - f[1]
      const wide = Math.min(e[0][1], u[1]) - Math.max(e[0][0], u[0])
      if (out < 0.3 || out > 14 || wide < (u[1] - u[0]) * 0.6 || e[1][1] > t[2] || e[1][1] < v[0] - 9) continue
      const top = e[1][1] + (e[1][1] - e[1][0] < 0.1 ? LAYER : 0)
      need = Math.max(need, top + ((top - LOOK_FROM.high) * out) / Math.max(LOOK_FROM.far, top * LOOK_FROM.tall) - foot)
    }
    if (need < 0.25 || need > MOST_RAISED) continue
    const by = need + 0.3
    // What goes up with it: its board, frame and lamps, and the posts under it, which only grow.
    const group = [], posts = []
    let wall = false
    for (const p of parts) {
      const e = extent(p, frame)
      const beside = e[0][0] > u[0] - 1 && e[0][1] < u[1] + 1 && e[2][1] < f[1] + 0.6 && e[2][0] > f[0] - 2.4
      if (beside && level(p) && p[9] > 3 * Math.max(p[8], p[10]) && e[1][1] > v[0] && e[1][1] < v[1] + 1 && p[2] < t[2]) posts.push(p)
      else if (beside && e[1][0] > v[0] - 1 && e[1][1] < v[1] + 1.2) group.push(p)
      // (On a wall, not a roof: it stays.)
      else if (p !== t && e[0][0] < u[0] && e[0][1] > u[1] && e[1][0] < t[2] - t[9] * 0.2 && e[1][1] > t[2] + t[9] * 0.2 && e[2][1] > f[0] - 1.6 && e[2][1] <= f[1]) wall = true
    }
    if (wall) continue
    for (const p of group) {
      p[2] += by
      moved.add(p)
    }
    for (const p of posts) [p[2], p[9]] = [p[2] + by / 2, p[9] + by]
    if (process.env.WALK_LOG) console.log(`sign ${textOf(t)} up ${by.toFixed(1)}, ${posts.length} posts`)
    // Nothing under it: two posts of its frame's colour.
    if (!posts.length) {
      const board = group.find((p) => p !== t && p[8] >= t[8]) ?? t
      const frameLook = board[11]
      for (const s of [-0.36, 0.36]) {
        const at = [0, 1, 2].map((k) => t[1 + k] + frame[0][k] * s * t[8] - frame[2][k] * 0.5)
        parts.push(['b', at[0], v[0] + by / 2 - 0.2, at[2], ...t.slice(4, 8), 0.45, by + 1, 0.45, frameLook])
      }
    }
  }
}

// Single flaws in the web's own models, seen up close in Studio (2026-12-28). `look(colour, text)`
// gives a flat look's id. Pieces are found by what they are, so a model the web redraws is left alone.
export function mendBuilding(model, parts, looks, look) {
  const near = (a, b, by = 0.06) => Math.abs(a - b) < by
  const sized = (p, x, y, z) => near(p[8], x) && near(p[9], y) && near(p[10], z)
  const lookOf = (p) => looks[p[11] - 1]
  const reads = (p, text) => lookOf(p).text?.text === text
  const reword = (p, words, bg, fg) => { p[11] = look(bg, { ...lookOf(p).text, text: words, bg, fg }) }
  const id = model.id.split('@')[0]
  mendSmall(parts, looks)
  liftRoofSigns(parts, looks)

  // The shopfront said MOTEL under a tower that says HOTEL.
  if (id === 'motel' && parts.some((p) => reads(p, 'HOTEL'))) {
    for (const p of parts) if (reads(p, 'MOTEL')) reword(p, 'HOTEL', lookOf(p).text.bg, lookOf(p).text.fg)
  }
  // The Speedway's big screen showed the cinema's film countdown, and its back, which the street
  // sees, was a blank black board.
  if (id === 'stadium') {
    for (const p of parts.filter((q) => reads(q, '3'))) {
      const front = axesOf(p)[2]
      const [qx, qy, qz, qw] = p.slice(4, 8)
      const board = parts.find((q) => q !== p && q[0] === 'b' && near(q[10], 0.8) && Math.hypot(q[1] - p[1], q[2] - p[2], q[3] - p[3]) < 1)
      if (!board) continue
      // (Turned half round about its own upright.)
      const name = [...p]
      for (let k = 0; k < 3; k++) name[1 + k] = board[1 + k] - front[k] * (board[10] / 2 + 0.03)
      name.splice(4, 4, -qz, qw, qx, -qy)
      name[9] = Math.min(p[9], p[8] / 4)
      reword(name, 'SPEEDWAY', '#c62828', '#ffffff')
      reword(p, 'LAP 3', '#102027', '#ffca28')
      parts.push(name)
    }
  }
  // The parking floors' cars hung on the wall in front: a deck for them to stand along (parked.mjs),
  // with a kerb.
  if (id === 'market') {
    const [wide, tall, deep] = model.block ? model.block.split('x').map(Number) : [1, 1, 1]
    const w = 36.2 * wide, front = 6.6 * deep
    for (const p of parts.filter((q) => sized(q, w, 3.6 * tall, 0.2 * deep) && lookOf(q).color === '#424242')) {
      const y = p[2] - 0.6 * tall - 0.2
      parts.push(['b', 0, y, front + 2.3, 0, 0, 0, 1, w, 0.3, 4.6, look('#9e9e9e')])
      parts.push(['b', 0, y + 0.35, front + 4.5, 0, 0, 0, 1, w, 0.4, 0.2, look('#fafafa')])
    }
  }
  if (model.block) return
  // The flagpole stood in front of the end of POLICE HQ: out past it, its flag flying back over.
  if (id === 'police' && parts.some((p) => reads(p, 'POLICE HQ'))) {
    for (const p of parts) {
      if (!near(p[3], 7.5)) continue
      if (near(p[1], 14.5)) p[1] = 18.2
      else if (near(p[1], 16.2) && sized(p, 3.2, 2, 0.15)) p[1] = 16.5
    }
  }
  // A string of bulbs crossed the PARKING sign's letters: it goes behind the sign now.
  const sign = id === 'parkade' && parts.find((p) => reads(p, 'PARKING'))
  if (sign) dropBulbs(parts, looks, (p) => p[3] > 15.5 && Math.abs(p[1] - sign[1]) < sign[8] / 2 + 0.3)
  // The Speedway's highest roof is round, and the string along a square one's front hung over it.
  // Its flagpoles ran on down through that roof, to end in mid-air under it.
  if (id === 'stadium') {
    dropBulbs(parts, looks, (p) => near(p[3], 14.5) && p[2] > 20)
    for (const p of parts) if (near(p[9], 9) && p[8] < 0.6 && p[10] < 0.6 && p[2] > 20) [p[2], p[9]] = [p[2] + 2.5, 4]
  }
  // The first floors' chimney stuck out of the side of the bell tower built over it: it stands at
  // the roof's other end instead.
  if (id === 'villa' && parts.some((p) => sized(p, 6.6, 0.6, 6.6) && near(p[1], -14.5))) {
    for (const p of parts) if (near(p[1], -12) && near(p[3], -15.5) && p[8] <= 3.05) p[1] = -1
  }
  // Its bunting hung across the name: the string goes up over it, on taller poles.
  if (id === 'tacos' && parts.some((p) => reads(p, 'TAQUERIA'))) {
    const up = 4.2
    for (const p of parts) {
      if (near(p[3], 8.8) && p[2] > 10) p[2] += up
      else if (near(p[3], 8.8) && near(p[9], 12)) [p[2], p[9]] = [p[2] + up / 2, p[9] + up]
    }
  }
  // The back windows ran the whole height of the house in one strip: one to a floor.
  if (id === 'townhouse') {
    for (const p of parts.filter((q) => sized(q, 4.4, 20, q[10]) && q[10] < 0.4)) {
      const [y, at] = [p[2], [-8.4, -2.9, 2.6, 8.1]]
      p[2] = y + at[0]
      p[9] = 3.4
      for (const dy of at.slice(1)) parts.push([...p.slice(0, 2), y + dy, ...p.slice(3)])
    }
  }
  // The control tower's radar hung in the air over the roof: it stands on a mast.
  if (id === 'helipad') {
    const bar = parts.find((p) => sized(p, 2.4, 0.5, 0.3) && lookOf(p).color === '#cfd8dc')
    if (bar) parts.push(['b', bar[1], bar[2] - 0.5, bar[3], 0, 0, 0, 1, 0.3, 0.9, 0.3, bar[11]])
  }
  // The string lights' poles grew out of the bushes.
  if (id === 'bungalow' && parts.some((p) => near(p[9], 9.7) && near(p[3], 9.22))) {
    for (const p of parts) if (near(p[8], 1.53) && near(Math.abs(p[1]), 3) && near(p[3], 8.6)) p[1] = Math.sign(p[1]) * 4.6
  }
  if (id === 'dogpark') {
    for (const p of parts) {
      // Flowers grew through the entrance path.
      if (p[0] === 's' && near(p[8], 1.8) && Math.abs(p[1]) < 5.4 && p[3] > 14) p[1] = Math.sign(p[1]) * 5.45
      // The side hedges stopped short of the corners.
      if (sized(p, 1.6, p[9], 38) && near(Math.abs(p[1]), 19)) p[10] = 39.6
    }
  }
}
