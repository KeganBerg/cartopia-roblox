// Catches furniture turned the wrong way in the shops (shared/Interiors) and tower floors
// (shared/Floors): Kegan, 2026-12-18, inside a city shop, the trading desks' monitors faced away
// from the people sitting at them, so all you saw were their black backs.
//
// Every room is placed as client/Interiors builds it, with its people (client/InsidePeople) where
// the room's spots put them, and checked:
//
//   screens   a screen (a thin Neon panel on a darker housing: a monitor, a TV, a till) shows on
//             the side away from its housing. It must face into the room, not into a wall or a
//             shelf, and a screen in front of someone sitting must face them.
//   chairs    a seated person's chair back is behind them, never in front.
//   seats     someone sitting faces something: a table, a desk, a counter, a screen, a game.
//   signs     lettering (a menu board, a poster, a name board) faces into the room, and nothing
//             solid stands right in front of it hiding it.
//   people    nobody sits or stands inside a solid piece of furniture.
//
//   node tools/check/facing.mjs        (runs tools/check/roomdump.luau with luau)

import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { place, box, depth, I } from './cityfit.mjs'

const ROOT = join(import.meta.dirname, '../..')

const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k]
const len = (a) => Math.hypot(a[0], a[1], a[2])

// Where a ray from o along d (unit) first enters box B, or Infinity.
function hit(B, o, d, far) {
  const r = sub(o, B.c)
  let t0 = 0, t1 = far
  for (let i = 0; i < 3; i++) {
    const oo = dot(r, B.ax[i]), dd = dot(d, B.ax[i]), e = B.e[i]
    if (Math.abs(dd) < 1e-9) {
      if (oo < -e || oo > e) return Infinity
    } else {
      let a = (-e - oo) / dd, b = (e - oo) / dd
      if (a > b) [a, b] = [b, a]
      t0 = Math.max(t0, a); t1 = Math.min(t1, b)
      if (t0 > t1) return Infinity
    }
  }
  return t0
}

// Seats that face the room rather than a table.
const LOUNGE = /Sofa|Bench|Treadmill|Belt|Bike|Beanbag|Couch|Lounge|Pew|Banquette/
const SCREEN = /Screen|Glow|Chart|Display|Tv/
// Light strips along a sign's or shelf's edge glow too, but nobody reads them like a screen.
const STRIP = /^Sign(Glow|Light)$|Strip$|EdgeGlow$/
const READ = /Board|Poster|Canvas|Sign|Menu|Title|Ticker|Banner|Card|Plaque|Notice|Chalk/
// Parts that never hide or hold anything: see-through, hanging cords, light itself.
const AIRY = /^(Cord|Chain|Wire|Rope|Floor|Ceiling|CeilingLight|Rug|InsideMat|Mat|Light|Glass)$/

function opaque(p) {
  return p.m !== 'Glass' && !(p.t >= 0.45) && p.m !== 'ForceField'
}

export function checkRoom(room) {
  const items = []
  for (const p of room.pieces) {
    if (!p.w || p.t >= 0.99) continue
    const b = box(place({ p: [0, 0, 0], R: I }, p), p)
    b.p = p
    items.push(b)
  }
  const [a0, a1, b0, b1, top] = room.box
  const inside = (q) => q[0] > a0 && q[0] < a1 && q[2] > b0 && q[2] < b1 && q[1] > 0 && q[1] < top
  const problems = []
  const say = (rule, text) => problems.push({ rule, text: `${room.name}: ${text}` })
  const at = (q) => `(${q[0].toFixed(1)}, ${q[1].toFixed(1)}, ${q[2].toFixed(1)})`

  // How much of a face (centre c, its two half-extents along u and v, facing n) is hidden by
  // something opaque within `far` studs in front of it.
  function hidden(self, c, u, eu, v, ev, n, far, skip, start = 0.03) {
    let blocked = 0, total = 0
    const by = new Set()
    const G = [-0.85, -0.64, -0.43, -0.21, 0, 0.21, 0.43, 0.64, 0.85]
    for (const fu of G) for (const fv of G) {
      const o = add(add(add(c, u, fu * eu), v, fv * ev), n, start)
      total++
      for (const B of items) {
        if (B === self || skip.has(B) || !opaque(B.p) || AIRY.test(B.p.n)) continue
        if (hit(B, o, n, far) < far) { blocked++; by.add(B.p.n); break }
      }
    }
    hidden.by = [...by].join(', ')
    return blocked / total
  }

  // ---- screens ----
  const screens = []
  for (const S of items) {
    const p = S.p
    if (p.m !== 'Neon' || !SCREEN.test(p.n) || STRIP.test(p.n)) continue
    const thin = [0, 1, 2].reduce((a, i) => (S.e[i] < S.e[a] ? i : a), 0)
    if (S.e[thin] > 0.1) continue
    const axis = S.ax[thin]
    // Its housing: the opaque, non-glowing piece it lies flat against.
    let best = null
    for (const H of items) {
      if (H === S || H.p.m === 'Neon' || !opaque(H.p)) continue
      const k = [0, 1, 2].find((i) => Math.abs(dot(H.ax[i], axis)) > 0.95)
      if (k === undefined) continue
      const off = dot(sub(S.c, H.c), H.ax[k])
      // (Flat against it: the screen's back within a hair of one of its faces.)
      if (Math.abs(Math.abs(off) - H.e[k] - S.e[thin]) > 0.12) continue
      // (And over it: the screen's middle within the housing's face.)
      const rel = sub(S.c, H.c)
      if ([0, 1, 2].some((i) => i !== k && Math.abs(dot(rel, H.ax[i])) > H.e[i] + 0.05)) continue
      const area = [0, 1, 2].filter((i) => i !== k).reduce((a, i) => a * H.e[i], 1)
      if (!best || area > best.area) best = { H, n: H.ax[k].map((x) => x * Math.sign(off)), area }
    }
    if (!best) continue
    const n = best.n
    const others = [0, 1, 2].filter((i) => i !== thin)
    screens.push({ S, n })
    const front = add(S.c, n, 0.4)
    if (!inside(front)) say('screens', `${p.n} at ${at(S.c)} faces into a wall`)
    else {
      // (What's on the TV, shared/HomeFurniture's raceOnTv, lies on the screen: it hides nothing.)
      const f = hidden(S, S.c, S.ax[others[0]], S.e[others[0]], S.ax[others[1]], S.e[others[1]], n, 1.2, new Set([best.H, ...items.filter((x) => /^TvShow/.test(x.p.n))]))
      if (f > 0.5) say('screens', `${p.n} at ${at(S.c)} is hidden behind ${hidden.by} right in front of it`)
    }
  }

  // ---- people ----
  for (const sp of room.spots || []) {
    const f = [Math.sin(sp.turn), 0, Math.cos(sp.turn)]
    const side = [f[2], 0, -f[0]]
    const y0 = sp.seat ?? 0
    const eye = [sp.a, y0 + (sp.seat ? 2.4 : 4.4), sp.b]
    const who = sp.seat ? `someone sitting at ${at([sp.a, y0, sp.b])}` : `someone (${sp.role}) standing at ${at([sp.a, 0, sp.b])}`
    // Screens in front of someone sitting or serving, within reach, turn towards them. (A shopper
    // standing about just faces whatever is nearest.)
    for (const { S, n } of sp.seat || sp.role === 'staff' ? screens : []) {
      const to = sub(S.c, eye)
      const d = len(to)
      if (d > 4.5) continue
      const flat = [to[0], 0, to[2]]
      if (dot(flat, f) < 0.5 * len(flat)) continue
      if (dot(n, to) > 0) say('screens', `${S.p.n} at ${at(S.c)} has its back to ${who}`)
    }
    if (sp.seat) {
      // The chair's back is behind them.
      for (const B of items) {
        if (!/Back$/.test(B.p.n) || /^(Cabinet|Shelf|Booth)?Back$/.test(B.p.n) && B.p.n !== 'BoothBack') continue
        const rel = sub(B.c, [sp.a, y0, sp.b])
        if (Math.hypot(rel[0], rel[2]) > 1.6 || B.max[1] < y0 || B.min[1] > y0 + 2.5) continue
        if (Math.abs(dot(rel, side)) > 0.9) continue
        if (dot(rel, f) > 0.1) say('chairs', `${who} faces the back of their own seat (${B.p.n})`)
      }
      // Something to face: a table, desk, counter, screen or game within 5 studs, about chest high.
      // (Not on a sofa, a bench or a treadmill: those face the room.)
      // (The seat itself: everything under them, cushion and frame, which a low ray must not count.)
      const under = new Set(items.filter((B) => B.min[1] < y0 + 0.15 && B.max[1] > y0 - 1.5 && Math.abs(dot(sub([sp.a, B.c[1], sp.b], B.c), B.ax[0])) <= B.e[0] + 0.1 && Math.abs(dot(sub([sp.a, B.c[1], sp.b], B.c), B.ax[2])) <= B.e[2] + 0.1))
      let faces = [...under].some((B) => LOUNGE.test(B.p.n))
      // (From just under seat height, for the low coffee table in front of a sofa, up to chest high.)
      for (const dy of [-0.5, 0.3, 0.9, 1.6]) for (const s of [-0.5, 0, 0.5]) {
        const o = add([sp.a, y0 + dy, sp.b], side, s)
        for (const B of items) {
          if (under.has(B) || AIRY.test(B.p.n) || B.p.n === 'SideWall' || B.p.n === 'BackWall' || B.p.n === 'Glass') continue
          const t = hit(B, add(o, f, 0.9), f, 4.6)
          if (t < 4.6) { faces = true; break }
        }
        if (faces) break
      }
      if (!faces) say('seats', `${who} faces nothing (no table, desk or counter in front)`)
    }
    // Not inside anything solid (their seat aside).
    const body = box({ p: [sp.a, y0 + 1.6, sp.b], R: [Math.cos(sp.turn), 0, Math.sin(sp.turn), 0, 1, 0, -Math.sin(sp.turn), 0, Math.cos(sp.turn)] }, { w: 1.4, h: sp.seat ? 2.6 : 3.2, d: 0.8 })
    for (const B of items) {
      if (!B.p.solid || B.max[1] <= y0 + 0.4) continue
      if (/Back$/.test(B.p.n)) continue
      // (A round table or pot is round: by how far its rim reaches, not its square box.)
      const round = B.p.s === 'Ball' || (B.p.s === 'Cylinder' && Math.abs(B.ax[0][1]) > 0.95)
      const g = round ? Math.min(B.e[1], B.e[2]) + 0.5 - Math.hypot(sp.a - B.c[0], sp.b - B.c[2]) : depth(body, B, 0.25)
      if (g > 0.25) { say('people', `${who} stands inside ${B.p.n} at ${at(B.c)} (${g.toFixed(2)} deep)`); break }
    }
  }

  // ---- signs ----
  for (const T of items) {
    const p = T.p
    if (!p.text || !READ.test(p.n)) continue
    // A part's lettering is on its front, its -Z face.
    const n = T.ax[2].map((x) => -x)
    const sides = p.both ? [n, n.map((x) => -x)] : [n]
    for (const m of sides) {
      const front = add(T.c, m, T.e[2] + 0.3)
      if (!inside(front) && !(p.n === 'OpenSign' || p.n === 'NameSign')) {
        say('signs', `${p.n} "${p.text}" at ${at(T.c)} faces into a wall`)
        continue
      }
      const f = hidden(T, add(T.c, m, T.e[2]), T.ax[0], T.e[0], T.ax[1], T.e[1], m, 2.5, new Set(), -0.04)
      if (f > 0.06) say('signs', `${p.n} "${p.text}" at ${at(T.c)} is ${Math.round(f * 100)}% hidden behind ${hidden.by} right in front of it`)
    }
  }
  return problems
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const json = execFileSync('luau', [join(ROOT, 'tools/check/roomdump.luau')], { cwd: ROOT, maxBuffer: 1 << 30 }).toString()
  const rooms = JSON.parse(json)
  const byRule = new Map()
  let n = 0
  for (const room of rooms) {
    for (const pr of checkRoom(room)) {
      n++
      // One line per kind of problem (the room's kind and the message's shape), so a bad helper
      // used in forty rooms prints once.
      const key = pr.rule + ' ' + room.name.split(/ shop| floor/)[0] + ' ' + pr.text.split(': ')[1].replace(/-?\d+\.\d+/g, '#')
      if (!byRule.has(key)) byRule.set(key, { pr, count: 0 })
      byRule.get(key).count++
    }
  }
  for (const { pr, count } of byRule.values()) console.error(`${pr.rule}: ${pr.text}${count > 1 ? ` (and ${count - 1} more like it)` : ''}`)
  console.log(`${rooms.length} rooms checked, ${n} problem(s)`)
  if (n > 0) {
    console.error('\nFurniture must face the people using it: screens towards their seats, seats towards their tables, lettering into the room and not hidden.')
    process.exit(1)
  }
}
