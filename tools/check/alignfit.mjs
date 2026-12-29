// Things in a menu, card, button or pill that aren't lined up: a group (a coin and its number, a
// row of cards, an icon and its words) sitting off the middle of the box that holds it, more room
// above than below, cards in one row at different heights, or uneven gaps between them. Reads the
// same emulator screen dumps as tools/check/textfit.mjs (letters measured with Roblox's own font
// numbers), so it runs over every menu, tab and pop-up card on a laptop and a phone.
//
//   node tools/check/alignfit.mjs build/shot-tf-*-gui.json   (after textfit.mjs --menus made them)
//   node tools/check/alignfit.mjs --menus                    (makes them first, as textfit does)
//
// Problems print as GROUP OFF-CENTRE / GROUP HIGH / GROUP LOW / ROW STEP / UNEVEN GAPS, EDGE CUT (a
// list cutting its cards' outlines off) and OUT OF MENU (a row wider than its menu), with the
// path of the box (object names) and the run exits 1. ALIGN_DEBUG=1 prints every box it measured.
//
// What counts as meant to be centred: a box whose things sit with room on both sides, not pushed to
// one side on purpose. Boxes laid out Left/Right by their list, or holding a label aligned to one
// side, are left alone on that axis; so are scrolling lists (rows run past their edges).

import { readFileSync } from 'node:fs'
import { basename } from 'node:path'
import { letters, drawn, blank } from './textfit.mjs'

const DEBUG = !!process.env.ALIGN_DEBUG
const kids = (n) => (Array.isArray(n.children) ? n.children : [])
const R = (a) => ({ L: a[0], T: a[1], R: a[0] + a[2], B: a[1] + a[3] })
const area = (r) => Math.max(0, r.R - r.L) * Math.max(0, r.B - r.T)
const inter = (a, b) => ({ L: Math.max(a.L, b.L), T: Math.max(a.T, b.T), R: Math.min(a.R, b.R), B: Math.min(a.B, b.B) })
const pictured = (n) => n.picture || n.image || n.viewport

// Where Roblox draws an emoji-only label's glyph: about 1.15 of its size square, a little above the
// middle of its box (EMOJI_RISE of its size), moved by the label's padding (Ui.centreText's lift).
const EMOJI_RISE = 0.06
export function emojiBox(n) {
  let [x, y, w, h] = n.abs
  if (n.textPad) { x += n.textPad[0]; w -= n.textPad[0] + n.textPad[1]; y += n.textPad[2]; h -= n.textPad[2] + n.textPad[3] }
  const s = n.textSize * 1.15
  const L = n.xAlign === 'Left' ? x : n.xAlign === 'Right' ? x + w - s : x + (w - s) / 2
  const T = (n.yAlign === 'Top' ? y : n.yAlign === 'Bottom' ? y + h - s : y + (h - s) / 2) - n.textSize * EMOJI_RISE
  return { L, T, R: L + s, B: T + s }
}

// ICON LEVEL (Kegan, 2026-12-26): a small icon just left of some words (a drawn picture or an
// emoji) has its middle level with the middle of the first capital letter, not just its box's
// middle with the label's box: emoji and pictures carry different padding, so box-centred icons
// sit a few pixels off. Returns { icon, text, off } pairs for one screen's nodes.
// A shadowed label's own words are its shadow; the letters read are its child with the same words.
const lettersOf = (n) => (n.text ? kids(n).find((k) => k.name === 'Face' && k.text === n.text && k.visible !== false) : null)

export function iconLevel(nodes) {
  const icons = [], words = []
  const walk = (n, clip, up) => {
    if (!n || n.visible === false || n.billboard || Math.abs(n.rot || 0) > 0.5) return
    const b = R(n.abs)
    let c = clip
    if (n.clip) c = clip ? inter(clip, b) : b
    if (c && (c.R <= c.L || c.B <= c.T)) return
    const seen = !c || area(inter(c, b)) >= area(b) * 0.98
    // (Not the Robux mark: Roblox's own glyph U+E002, whose height in the font isn't measured yet.)
    if (seen && pictured(n) && !n.viewport && n.abs[2] >= 8 && n.abs[2] <= 64 && Math.abs(n.abs[2] - n.abs[3]) <= n.abs[2] * 0.25) icons.push({ n, r: b, up })
    const over = lettersOf(n)
    if (over) return walk(over, c, up)
    if (seen && n.text && (n.textT ?? 0) < 0.9 && n.textSize && !n.scaled) {
      const t = letters(n)
      // (Words that start with their own emoji carry their icon inline.)
      if (t && t.lines === 1 && /^[\p{L}\p{N}]/u.test(String(n.text).trim())) words.push({ n, t, up })
      else if (!t && n.name !== 'Robux' && String(n.text).trim() && [...String(n.text).trim()].length <= 2) icons.push({ n, r: emojiBox(n), emoji: true, up })
    }
    // up: the two boxes above (an icon and its words share one of them: a row, a button, a pill).
    for (const k of kids(n)) walk(k, c, [n, ...(up || []).slice(0, 2)])
  }
  for (const n of nodes) walk(n, null, [])
  const out = []
  for (const w of words) {
    // A label whose own text starts with an emoji ("🏆 Title"): its glyph sits on the line's middle.
    const cap = (w.t.B - w.t.T) // capitals plus outline
    let best = null
    for (const ic of icons) {
      const ih = ic.r.B - ic.r.T, gap = w.t.L - ic.r.R
      if (ih > cap * 2.2 || ih < cap * 0.6) continue // a big picture beside words isn't an inline icon
      if (!ic.up.some((a) => w.up.includes(a))) continue // (a neighbouring card's corner badge isn't)
      if (gap < -2 || gap > Math.max(w.t.size * 0.9, 12)) continue
      // (Level enough to be read as beside the words: its middle within the capitals' height.)
      if (Math.abs((ic.r.T + ic.r.B) / 2 - w.t.capMid) > Math.max(cap, ih) * 0.5) continue
      if (!best || gap < best.gap) best = { ic, gap }
    }
    if (!best) continue
    const mid = (best.ic.r.T + best.ic.r.B) / 2
    const off = mid - w.t.capMid
    const k = w.n.k ?? 1
    if (Math.abs(off) > Math.max(2 * k, w.t.size * 0.1)) out.push({ icon: best.ic, text: w, off: Math.round(off * 10) / 10 })
  }
  return out
}

// EDGE CUT (Kegan, 2026-12-28: the Treasure Hunt clues' left edges): a card's outline is drawn
// outside its box, and a scrolling list cuts whatever passes its frame, so a card as wide as its
// list loses the outline down that side (and the first one its top). The list needs a few units of
// padding there. Not the bottom, nor a side the list scrolls toward: rows run on past those.
export function edgeCuts(nodes) {
  const out = []
  // The list's own child that holds the last thing in a path.
  const n0 = (path, list) => path[path.indexOf(list) + 1]
  const walk = (n, chain, list) => {
    // (A spinning reel's tiles are cut at both ends on purpose.)
    if (!n || n.visible === false || n.billboard || n.name === 'Reel' || Math.abs(n.rot || 0) > 0.5) return
    const k = n.k ?? 1, t = n.stroke && n.stroke[2] < 0.6 ? n.stroke[0] : 0
    const path = [...chain, n]
    if (list && t >= 1.5 * k) {
      const b = R(n.abs), c = R(list.abs)
      const within = b.L >= c.L - 0.5 && b.R <= c.R + 0.5 && b.T >= c.T - 0.5
      // A list that scrolls gives its bar a lane, and in Roblox a card placed by hand (no layout)
      // keeps the width it had without it, so it reaches half a lane past where it's put: Welcome
      // back's cards on Kegan's Mac, 2026-12-28, 3 units each side.
      const lane = !list.lay && kids(list).includes(n0(path, list)) && kids(list).some((x) => x.visible !== false && R(x.abs).B > c.B + k) ? 3 * k : 0
      const cut = { left: c.L - (b.L - t - lane), right: b.R + t - c.R, top: c.T - (b.T - t) }
      if (within) for (const side of ['left', 'right', 'top']) if (cut[side] > 0.75 * k) out.push({ kind: 'EDGE CUT', side, path: `${pathOf(path)} ${side}`, off: Math.round(cut[side] * 10) / 10, of: t, box: n.abs.map(Math.round) })
    }
    for (const c of kids(n)) walk(c, path, n.scroll ? n : list)
  }
  for (const n of nodes) walk(n, [], null)
  return out
}

// OUT OF MENU (Kegan, 2026-12-28: Welcome back's reward pills): something in a menu's body reaching
// past the sides of its sheet. Reported once, for the outermost thing that does.
export function outOfMenu(nodes) {
  const out = []
  const inside = (n, chain, sheet) => {
    if (!n || n.visible === false || n.billboard || Math.abs(n.rot || 0) > 0.5) return
    const k = n.k ?? 1, b = R(n.abs), path = [...chain, n]
    const over = Math.max(sheet.L - b.L, b.R - sheet.R)
    if (over > 1 * k && (drawn(n) || pictured(n))) return void out.push({ kind: 'OUT OF MENU', path: pathOf(path), off: Math.round(over * 10) / 10, box: n.abs.map(Math.round) })
    if (n.clip) return // (what's in a list is cut at its frame, which was just judged)
    for (const c of kids(n)) inside(c, path, sheet)
  }
  const walk = (n, chain) => {
    if (!n || n.visible === false || n.billboard) return
    const path = [...chain, n]
    const head = kids(n).some((c) => c.name === 'Head')
    for (const c of kids(n)) {
      if (head && c.name === 'Body') inside(c, path, R(n.abs))
      else walk(c, path)
    }
  }
  for (const n of nodes) walk(n, [])
  return out
}

// CORNER OUT (Kegan, 2026-12-28: the Duchess's picture): a square picture or strip in a rounded card,
// flush with its edge, so its corners stick out past the card's round ones (Roblox clips a box
// square, unless it's a CanvasGroup). Round it too (Ui.roundTop), move it in, or draw the card's
// frame over it as a ring (client/SceneCard, client/StoryTalk.portrait).
export function cornersOut(nodes) {
  const out = []
  const solid = (n) => {
    if (n.viewport?.scene) return true
    const g = n.grad
    return (n.bgT ?? 1) < 0.5 && !(g && Math.max(g.t0 ?? 0, g.t1 ?? 0, ...(g.ts ?? []).map((x) => x[1])) > 0.5)
  }
  // How far a point is outside a rounded box (0 inside it).
  const outside = (x, y, b, r) => {
    const cx = Math.min(Math.max(x, b.L + r), b.R - r), cy = Math.min(Math.max(y, b.T + r), b.B - r)
    return Math.max(0, Math.hypot(x - cx, y - cy) - r)
  }
  // A ring drawn over the card's edge, or over the picture's.
  const ring = (box, need, r, a) => {
    let found = false
    const look = (n) => {
      if (found || !n || n.visible === false) return
      if (n.stroke && n.stroke[0] >= need && n.stroke[2] < 0.3 && (n.bgT ?? 1) > 0.9 && n.corner && [r, a].some((x) => Math.abs(n.abs[0] - x.L) < 2 && Math.abs(n.abs[1] - x.T) < 2)) found = true
      kids(n).forEach(look)
    }
    look(box)
    return found
  }
  const walk = (n, chain, cards, clip) => {
    if (!n || n.visible === false || n.billboard || n.name === 'CardArt' || Math.abs(n.rot || 0) > 0.5) return
    const k = n.k ?? 1, b = R(n.abs), path = [...chain, n]
    let c = clip
    if (n.clip) c = clip ? inter(clip, b) : b
    if (n.group) cards = []
    else if ((solid(n) || (n.picture && n.name === 'Picture')) && n.abs[2] > 6 * k && n.abs[3] > 6 * k && (!clip || area(inter(clip, b)) >= area(b) * 0.98)) {
      const cr = Math.min(n.corner ?? 0, n.abs[2] / 2, n.abs[3] / 2), d = cr * (1 - Math.SQRT1_2)
      for (const card of cards) {
        const a = R(card.abs), ar = Math.min(card.corner, card.abs[2] / 2, card.abs[3] / 2)
        // (A strip that squares off a rounded bar's foot on purpose: Ui.roundTop's Square, a menu's head, its rail of tabs.)
        if (card === chain[chain.length - 1] && (card.name === 'Head' || card.name === 'Top' || card.name === 'Tabs' || n.name === 'Square' || n.name === 'HeadFoot' || (n.bg === card.bg && !n.grad && !card.grad))) continue
        // (Something hung over the card's edge on purpose isn't in it.)
        if (b.L < a.L - 1 || b.R > a.R + 1 || b.T < a.T - 1 || b.B > a.B + 1) continue
        const over = Math.max(outside(b.L + d, b.T + d, a, ar), outside(b.R - d, b.T + d, a, ar), outside(b.L + d, b.B - d, a, ar), outside(b.R - d, b.B - d, a, ar))
        if (over > 1.5 * k) {
          if (!ring(chain[chain.indexOf(card) - 1] ?? card, over * 0.9, b, a)) out.push({ kind: 'CORNER OUT', path: pathOf(path), off: Math.round(over * 10) / 10, box: n.abs.map(Math.round) })
          break
        }
      }
    }
    if (n.corner && !n.group && (drawn(n) || n.stroke)) cards = [n, ...cards]
    for (const x of kids(n)) walk(x, path, cards, c)
  }
  for (const n of nodes) walk(n, [], [], null)
  return out
}

// The things drawn inside a box, down to the next box: each drawn box, picture and label's letters.
// Something in a scrolling list also carries the list's own frame (list): how far down the rows
// reach depends on how many the player has, so up and down the frame is judged, not the rows (a
// short list at the top of a tall card isn't sitting high).
function items(box) {
  const out = []
  const visit = (n, chain) => {
    if (!n || n.visible === false || n.billboard) return
    if (Math.abs(n.rot || 0) > 0.5) return // tilted stickers and burst rays are decoration
    if (drawn(n) || pictured(n)) {
      out.push({ n, r: R(n.abs), chain })
      return
    }
    if (n.text && (n.textT ?? 0) < 0.9) {
      const t = letters(n)
      if (t) out.push({ n, r: t, text: true, chain })
      // (an emoji-only label still takes room)
      else if (String(n.text).trim() && n.textSize) {
        out.push({ n, r: emojiBox(n), text: true, emoji: true, chain })
      }
    }
    for (const k of kids(n)) visit(k, [...chain, n])
  }
  for (const k of kids(box)) visit(k, [])
  for (const i of out) {
    const list = i.chain.find((n) => n.scroll)
    if (list) i.list = R(list.abs)
  }
  return out
}

// (A generated id in a name, such as a car's uid, reads as # so the path is the same every run.)
const pathOf = (chain) => chain.map((n) => (/^[a-z0-9]{10,}$/.test(n.name || '') && /\d/.test(n.name) ? '#' : n.name) || '?').filter((s) => s !== '?').slice(-4).join('/')

export function audit(nodes, { name = '' } = {}) {
  const found = []
  const walk = (n, chain, clip) => {
    // (Not a spinning reel, whose tiles are random and caught mid-spin, nor a call card's drawn
    // scene, which changes with the card on show and is art, not layout.)
    if (!n || n.visible === false || n.billboard || n.name === 'Reel' || n.name === 'CardArt') return
    const b = R(n.abs)
    let c = clip
    if (n.clip) c = clip ? inter(clip, b) : b
    if (c && (c.R <= c.L || c.B <= c.T)) return
    // Only boxes wholly on screen and not cut by a clip (a scrolled-away card isn't seen).
    const seen = !c || area(inter(c, b)) >= area(b) * 0.98
    if (seen && (drawn(n) || n.lay) && !n.scroll && Math.abs(n.rot || 0) < 0.5) check(n, [...chain, n])
    if (seen) rows(n, [...chain, n])
    for (const k of kids(n)) walk(k, [...chain, n], c)
  }
  const check = (box, chain) => {
    const b = R(box.abs), W = b.R - b.L, H = b.B - b.T
    const k = box.k ?? 1
    if (W < 40 * k || H < 22 * k) return
    // Things inside the box (most of it), not the box's own backdrop layers.
    const its = items(box).filter((i) => {
      const r = i.r, a = area(r)
      if (a < 9 * k * k) return false
      if (area(inter(r, b)) < a * 0.6) return false // a badge poking out of a corner
      return true
    })
    // Tags pinned in a corner (a rarity %, a NEW badge, a count) are placed on purpose, apart from
    // the group: small things hugging two edges.
    const cornered = (r) => {
      const w = r.R - r.L, h = r.B - r.T
      if (w * h > W * H * 0.2) return false
      const nx = Math.min(r.L - b.L, b.R - r.R) <= Math.max(10 * k, W * 0.1), ny = Math.min(r.T - b.T, b.B - r.B) <= Math.max(10 * k, H * 0.12)
      return nx && ny && w < W * 0.25 && h < H * 0.5
    }
    const group = its.filter((i) => !cornered(i.r))
    // One label alone is tools/check/textfit.mjs's to judge (it knows the line box); a group is two
    // or more things, or one picture/box.
    if (!group.length || (group.length === 1 && group[0].text)) return
    its.length = 0
    its.push(...group)
    const p = pathOf(chain)
    const report = (kind, axis, off, m1, m2) => found.push({ kind, path: p, off: Math.round(off * 10) / 10, m1: Math.round(m1), m2: Math.round(m2), box: box.abs.map(Math.round), axis })
    // A segmented picker or tab strip (equal cells side by side across the box, one lit) is
    // centred by its cells, not by the words in them.
    // (Ui.seg's shade along its top edge and the lit cell's side aren't cells.)
    const cells = kids(box).filter((c) => c.visible !== false && !c.billboard && c.abs[2] > 0 && !(box.name === 'Seg' && (c.name === 'Inset' || c.name === 'Side')))
    const strip = cells.length >= 2 && (() => {
      const ws = cells.map((c) => c.abs[2]), tot = ws.reduce((a, v) => a + v, 0)
      const same = cells.filter((c) => Math.abs(c.abs[2] - ws[ws.length - 1]) <= 2).length >= cells.length - 1
      return same && tot >= W * 0.85 && tot <= W * 1.05
    })()
    // Across: things narrower than the box.
    const ax = strip ? [] : its.filter((i) => i.r.R - i.r.L < W * 0.9)
    const sideText = ax.some((i) => i.text && (i.n.xAlign === 'Left' || i.n.xAlign === 'Right'))
    const lay = box.lay
    if (ax.length && !sideText && !(lay && (lay.h === 'Left' || lay.h === 'Right') && lay.kind !== 'Vertical')) {
      const L = Math.min(...ax.map((i) => i.r.L)), Rr = Math.max(...ax.map((i) => i.r.R))
      const mL = L - b.L, mR = b.R - Rr, off = (mL - mR) / 2
      const tol = Math.max(3 * k, W * 0.025)
      if (DEBUG) console.log(name, p, 'x', Math.round(mL), Math.round(mR))
      if (Math.abs(off) > tol && Math.min(mL, mR) >= 2 * k && Math.max(mL, mR) <= W * 0.42) report('GROUP OFF-CENTRE', 'x', off, mL, mR)
    }
    // Up and down: things shorter than the box.
    const tall = (i) => i.list ?? i.r
    const ay = its.filter((i) => tall(i).B - tall(i).T < H * 0.9)
    const edgeText = ay.some((i) => i.text && (i.n.yAlign === 'Top' || i.n.yAlign === 'Bottom'))
    if (ay.length && !edgeText && !(lay && (lay.v === 'Top' || lay.v === 'Bottom') && lay.kind !== 'Horizontal')) {
      const T = Math.min(...ay.map((i) => tall(i).T)), B = Math.max(...ay.map((i) => tall(i).B))
      const mT = T - b.T, mB = b.B - B, off = (mT - mB) / 2
      const tol = Math.max(3 * k, H * 0.04)
      if (DEBUG) console.log(name, p, 'y', Math.round(mT), Math.round(mB))
      if (Math.abs(off) > tol && Math.min(mT, mB) >= 2 * k && Math.max(mT, mB) <= H * 0.42) report(off > 0 ? 'GROUP LOW' : 'GROUP HIGH', 'y', off, mT, mB)
    }
  }
  // Boxes side by side in one row (same parent, about the same height): same middle, even gaps.
  const rows = (parent, chain) => {
    const k = parent.k ?? 1
    const bs = kids(parent).filter((n) => n.visible !== false && !n.billboard && drawn(n) && Math.abs(n.rot || 0) < 0.5).map((n) => ({ n, r: R(n.abs) }))
    if (bs.length < 2) return
    const used = new Set()
    for (const a of bs) {
      if (used.has(a)) continue
      const h = a.r.B - a.r.T
      const row = bs.filter((o) => !used.has(o) && Math.abs((o.r.B - o.r.T) - h) <= Math.max(2 * k, h * 0.08) && Math.abs((o.r.R - o.r.L) - (a.r.R - a.r.L)) <= (a.r.R - a.r.L) * 0.6 && o.r.T < a.r.B && a.r.T < o.r.B)
      if (row.length < 2) continue
      row.forEach((o) => used.add(o))
      row.sort((x, y) => x.r.L - y.r.L)
      // (overlapping ones are stacked layers, not a row)
      if (row.some((o, i) => i && o.r.L < row[i - 1].r.R - 1)) continue
      const mids = row.map((o) => (o.r.T + o.r.B) / 2)
      const step = Math.max(...mids) - Math.min(...mids)
      const p = pathOf(chain)
      if (step > Math.max(2 * k, h * 0.04)) found.push({ kind: 'ROW STEP', path: p + ' [' + row.map((o) => o.n.name).join(',') + ']', off: Math.round(step), box: parent.abs.map(Math.round) })
      if (row.length >= 3) {
        const gaps = row.slice(1).map((o, i) => o.r.L - row[i].r.R)
        const spread = Math.max(...gaps) - Math.min(...gaps)
        if (spread > Math.max(3 * k, Math.max(...gaps) * 0.25)) found.push({ kind: 'UNEVEN GAPS', path: p + ' [' + row.map((o) => o.n.name).join(',') + ']', off: Math.round(spread), gaps: gaps.map(Math.round), box: parent.abs.map(Math.round) })
      }
    }
  }
  for (const n of nodes) walk(n, [], null)
  for (const x of iconLevel(nodes)) {
    const words = String(x.text.n.text).replace(/[0-9][0-9,.]*/g, '#').slice(0, 24)
    found.push({ kind: 'ICON LEVEL', path: `${x.icon.n.name || '?'} beside "${words}"`, off: x.off, box: x.icon.n.abs.map(Math.round) })
  }
  found.push(...edgeCuts(nodes), ...outOfMenu(nodes), ...cornersOut(nodes))
  return found
}

export function describe(f) {
  if (f.kind === 'OUT OF MENU') return `OUT OF MENU ${f.path} reaches ${f.off}px past its menu's side, box ${f.box}`
  if (f.kind === 'CORNER OUT') return `CORNER OUT ${f.path}: its square corner is ${f.off}px past its card's round one, box ${f.box}`
  if (f.kind === 'EDGE CUT') return `EDGE CUT ${f.path}: its list cuts ${f.off}px off a ${f.of}px outline, box ${f.box}`
  if (f.kind === 'ROW STEP') return `ROW STEP ${f.path} middles ${f.off}px apart`
  if (f.kind === 'ICON LEVEL') return `ICON LEVEL ${f.path}: its middle ${Math.abs(f.off)}px ${f.off > 0 ? 'below' : 'above'} the capitals' middle, box ${f.box}`
  if (f.kind === 'UNEVEN GAPS') return `UNEVEN GAPS ${f.path} gaps ${f.gaps.join('/')}`
  const what = f.axis === 'x' ? `left ${f.m1} right ${f.m2}` : `top ${f.m1} bottom ${f.m2}`
  return `${f.kind} ${f.path} by ${Math.abs(f.off)}px (${what}) box ${f.box}`
}

// A finding's key for the baseline: the screen, the kind and the box's path, without the
// measurements (the 1440x740 window's screens share the laptop's list; so a known one stays known when it moves a pixel).
const keyOf = (file, f) => `${basename(file).replace(/^shot-tf-/, '').replace(/^m-m-/, 'l-m-').replace(/-gui\.json$/, '')} ${f.kind} ${f.path}`

if (process.argv[1] && basename(process.argv[1]) === 'alignfit.mjs') {
  let files = process.argv.slice(2)
  // --baseline <file>: only findings not listed there fail (known ones are being worked through;
  // see the file). --write-baseline <file>: list every finding there now.
  let base = null, write = null
  for (const flag of ['--baseline', '--write-baseline']) {
    const i = files.indexOf(flag)
    if (i >= 0) {
      if (flag === '--baseline') base = files[i + 1]
      else write = files[i + 1]
      files.splice(i, 2)
    }
  }
  if (!files.length) {
    console.error('usage: node tools/check/alignfit.mjs [--baseline f.json] <shot-gui.json>...')
    process.exit(2)
  }
  const known = new Set(base ? JSON.parse(readFileSync(base, 'utf8')).known : [])
  const all = new Set()
  // --edges: only EDGE CUT and OUT OF MENU (the pop-up cards' pictures, not in the baseline).
  const edges = files.includes('--edges')
  // --corners: only CORNER OUT (for every pop-up card's picture).
  const corners = files.includes('--corners')
  files = files.filter((f) => f !== '--edges' && f !== '--corners')
  let total = 0, fresh = 0, blanks = 0
  for (const f of files) {
    const nodes = JSON.parse(readFileSync(f, 'utf8')).nodes
    if (!corners && blank(nodes, basename(f))) {
      blanks++
      console.log(`${basename(f)}: BLANK, no words on it: the menu wasn't drawn, so nothing was checked`)
    }
    const found = audit(Array.isArray(nodes) ? nodes : [], { name: basename(f) }).filter((x) => (corners ? x.kind === 'CORNER OUT' : !edges || x.kind === 'EDGE CUT' || x.kind === 'OUT OF MENU'))
    for (const x of found) {
      const key = keyOf(f, x)
      all.add(key)
      const isNew = !known.has(key)
      if (isNew) fresh++
      if (isNew || !base) console.log(`${basename(f)}: ${describe(x)}`)
    }
    total += found.length
  }
  if (write) {
    const { writeFileSync } = await import('node:fs')
    writeFileSync(write, JSON.stringify({ note: 'Known alignfit findings (tools/check/alignfit.mjs). Fix them and remove the lines; never add one to make a check pass without looking at the screen.', known: [...all].sort() }, null, 1) + '\n')
  }
  console.log(`alignfit: ${files.length} screens, ${total} problems${base ? `, ${fresh} new` : ''}`)
  if (blanks || (base ? fresh : total)) process.exitCode = 1
}
