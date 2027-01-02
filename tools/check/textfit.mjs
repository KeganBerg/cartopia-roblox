// Text that touches or crosses the edge of its card, button, pill or chip, sits off the middle of a
// button or pill that holds only it, or runs into other text. Measured with Roblox's own font
// numbers (tools/check/fontmetrics.json), not by eye and without a browser:
//
// - Across: the letters' width from each face's advance widths (TextScaled sizes worked out as
//   Roblox picks them, wrapped lines broken at spaces), plus the text outline.
// - Up and down: where the capitals really stand. Roblox centres a label's line box (the font's
//   ascender to descender), so Luckiest Guy's capitals sit ~15% of the text size above the middle
//   of the label, and Builder Sans's sit on it.
//
//   node tools/check/textfit.mjs --menus   (CI: pictures every menu, tab and pop-up card on a laptop
//                                          and a phone with the emulator, then checks them; ~6 min)
//   node tools/check/textfit.mjs build/shot-m-*-gui.json   (screens already dumped by tools/emulate)
//
// Each label is measured against the nearest drawn box around it (a fill, an outline or a picture;
// see box()). Problems print as TEXT EDGE / TEXT OFF-CENTRE / TEXT OVERLAP and the run exits 1.
// TEXTFIT_PAD=<px> sets the room needed (default 4 across, 2 up and down, as render.mjs TEXT_AUDIT).
// TEXTFIT_DEBUG=1 prints every label it measured.

import { readFileSync } from 'node:fs'
import { dirname, join, basename } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const METRICS = JSON.parse(readFileSync(join(HERE, 'fontmetrics.json'), 'utf8')).faces
const PAD = +(process.env.TEXTFIT_PAD || 4)
const DEBUG = !!process.env.TEXTFIT_DEBUG

// The face a label draws with: Builder Sans by weight (Roblox has Regular, Medium, Bold and Extra
// Bold; others round to the nearest), Luckiest Guy, Fredoka One. Other families: null (skipped).
export function faceOf(font, weight) {
  if (font === 'BuilderSans') {
    const w = [400, 500, 700, 800].reduce((a, b) => (Math.abs(b - (weight || 400)) < Math.abs(a - (weight || 400)) ? b : a))
    return METRICS['BuilderSans-' + w]
  }
  return METRICS[font] || null
}

const EMOJI = /\p{Extended_Pictographic}/u

// Width of one line of text at a size, in px.
function lineWidth(face, text, size) {
  let w = 0
  for (const ch of text) {
    const cp = ch.codePointAt(0)
    if (cp === 0xfe0f || cp === 0x200d || (cp >= 0x1f3fb && cp <= 0x1f3ff)) continue
    const adv = face.widths[ch]
    if (adv != null) w += adv / face.upm
    else if (EMOJI.test(ch)) w += 1.15 // Roblox's emoji are about a text size wide and a bit
    else w += (face.widths.M ?? face.upm * 0.8) / face.upm // an unknown letter: as wide as M
  }
  return w * size
}

// The lines a label shows: \n breaks, and (wrapped) words carried down when they don't fit.
function lines(face, text, size, width, wrapped) {
  const out = []
  for (const para of String(text).split('\n')) {
    if (!wrapped) { out.push(para); continue }
    let cur = ''
    for (const word of para.split(' ')) {
      const next = cur === '' ? word : cur + ' ' + word
      if (cur !== '' && lineWidth(face, next, size) > width) { out.push(cur); cur = word } else cur = next
    }
    out.push(cur)
  }
  return out
}

const lineHeight = (face, size) => ((face.ascender - face.descender) / face.upm) * size

// TextScaled: the biggest whole size up to 100 (or the UITextSizeConstraint's max) whose lines fit
// the label, as Roblox picks it.
function scaledSize(face, n, w, h) {
  const max = Math.floor(Math.min(100, n.textMax ?? 100)), min = Math.max(1, Math.ceil(n.textMin ?? 1))
  for (let s = max; s > min; s--) {
    const ls = lines(face, n.text, s, w, n.wrapped)
    if (ls.length * lineHeight(face, s) <= h + 0.01 && Math.max(...ls.map((l) => lineWidth(face, l, s))) <= w + 0.01) return s
  }
  return min
}

// Where the letters of a text node land: { L, R, T, B } around the drawn letters (capitals, and the
// outline), or null for text that isn't measured (emoji only, an unknown font, blank).
export function letters(n) {
  const text = String(n.text ?? '')
  if (!/[\p{L}\p{N}]/u.test(text)) return null
  const face = faceOf(n.font, n.weight)
  if (!face) return null
  let [x, y, w, h] = n.abs
  if (n.textPad) { x += n.textPad[0]; w -= n.textPad[0] + n.textPad[1]; y += n.textPad[2]; h -= n.textPad[2] + n.textPad[3] }
  const size = n.scaled ? scaledSize(face, n, w, h) : n.textSize
  if (!size) return null
  const ls = lines(face, text, size, w, n.wrapped)
  const widths = ls.map((l) => lineWidth(face, l, size))
  // (A Studio dump, tools/studio/MenuAudit, carries Roblox's own TextBounds: the real width.)
  // (A label that ends in "..." draws no wider than its box.)
  const full = n.tb && !n.scaled ? n.tb[0] : Math.max(...widths)
  const textW = n.trunc && !n.wrapped ? Math.min(full, Math.max(0, n.abs[2])) : full
  const lh = lineHeight(face, size)
  const blockH = ls.length * lh
  // The line boxes, placed as the label's alignment puts them.
  const top = n.yAlign === 'Top' ? y : n.yAlign === 'Bottom' ? y + h - blockH : y + (h - blockH) / 2
  // Capitals of the first line to the baseline of the last.
  const firstBase = top + (face.ascender / face.upm) * size
  const T = firstBase - (face.capHeight / face.upm) * size
  const B = top + (ls.length - 1) * lh + (face.ascender / face.upm) * size
  const L = n.xAlign === 'Left' ? x : n.xAlign === 'Right' ? x + w - textW : x + (w - textW) / 2
  const sw = n.textStroke && n.textStroke[2] < 1 ? n.textStroke[0] : 0
  // capMid: the middle of the first line's capitals (where a small icon beside the words lines up).
  return { L: L - sw, R: L + textW + sw, T: T - sw, B: B + sw, size, lines: ls.length, capMid: (T + firstBase) / 2 }
}

// A box text must keep inside: anything drawn (a fill, an outline, a picture), as render.mjs's
// TEXT_AUDIT counts them.
export const drawn = (n) => ((n.bg != null && (n.bgT ?? 0) < 0.6 && !(n.grad && Math.max(n.grad.t0 ?? 0, n.grad.t1 ?? 0) > 0.5)) || (n.stroke && n.stroke[2] < 0.6) || n.image) && n.abs[2] >= 8 && n.abs[3] >= 8

// (Lune writes an empty list as {}.)
const kids = (n) => (Array.isArray(n.children) ? n.children : [])

const overlaps = (a, b) => a.L < b.R && b.L < a.R && a.T < b.B && b.T < a.B

export function audit(nodes, { pad: basePad = PAD, name = '' } = {}) {
  const found = []
  const texts = []
  // Walk shown things only: hidden branches, see-through text, things clipped wholly out of view.
  const walk = (n, chain, clip) => {
    if (!n || n.visible === false || n.billboard) return
    const [x, y, w, h] = n.abs
    let c = clip
    if (n.clip) c = clip ? { L: Math.max(clip.L, x), T: Math.max(clip.T, y), R: Math.min(clip.R, x + w), B: Math.min(clip.B, y + h), scroll: n.scroll || clip.scroll } : { L: x, T: y, R: x + w, B: y + h, scroll: n.scroll }
    if (c && (c.R <= c.L || c.B <= c.T)) return
    if (n.text && (n.textT ?? 0) < 0.9) {
      const t = letters(n)
      // (Letters a scrolling list cuts are only scrolled part out of view: the player scrolls.)
      const scrolled = t && c && c.scroll && (t.L < c.L - 0.5 || t.R > c.R + 0.5 || t.T < c.T - 0.5 || t.B > c.B + 0.5)
      if (t && !scrolled && (!c || overlaps(t, c))) texts.push({ n, t, chain, clip: c })
    }
    for (const k of kids(n)) walk(k, [...chain, n], c)
  }
  // Paint order, as Roblox draws a ScreenGui with Sibling ZIndex: siblings by ZIndex (ties in
  // order), each thing's children over it. Anything solid painted later over most of a label's
  // letters hides it (a pop-up over a menu): hidden labels aren't measured.
  const solids = []
  let order = 0
  const paint = (n, clip) => {
    if (!n || n.visible === false || n.billboard) return
    const [x, y, w, h] = n.abs
    n._order = order++
    let c = clip
    if (n.clip) c = clip ? { L: Math.max(clip.L, x), T: Math.max(clip.T, y), R: Math.min(clip.R, x + w), B: Math.min(clip.B, y + h) } : { L: x, T: y, R: x + w, B: y + h }
    if ((n.bg != null && (n.bgT ?? 0) < 0.35 && !n.grad) || (n.grad && (n.bgT ?? 0) < 0.35 && Math.max(n.grad.t0 ?? 0, n.grad.t1 ?? 0) < 0.35) || n.viewport) {
      let r = { L: x, T: y, R: x + w, B: y + h }
      if (clip) r = { L: Math.max(r.L, clip.L), T: Math.max(r.T, clip.T), R: Math.min(r.R, clip.R), B: Math.min(r.B, clip.B) }
      if (r.R > r.L && r.B > r.T) solids.push({ n, r })
    }
    const ks = kids(n).map((k, i) => [k, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])
    for (const [k] of ks) paint(k, c)
    n._last = order
  }
  ;[...nodes].map((k, i) => [k, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1]).forEach(([k]) => paint(k, null))
  const hidden = (n, t) => {
    const area = Math.max(1, (t.R - t.L) * (t.B - t.T))
    for (const { n: s, r } of solids) {
      // Painted after the label and not inside it (its own children are its own).
      if (s._order <= n._order || s._order < n._last) continue
      const ix = Math.min(r.R, t.R) - Math.max(r.L, t.L), iy = Math.min(r.B, t.B) - Math.max(r.T, t.T)
      if (ix > 0 && iy > 0 && (ix * iy) / area > 0.5) return true
    }
    return false
  }
  for (const n of nodes) walk(n, [], null)
  for (let i = texts.length - 1; i >= 0; i--) if (hidden(texts[i].n, texts[i].t)) texts.splice(i, 1)

  for (const { n, t, chain, clip } of texts) {
    // The nearest drawn box around the label (itself included).
    let box = null
    for (const a of [...chain, n].reverse()) {
      if (drawn(a)) { box = a; break }
    }
    if (DEBUG) console.log(name, JSON.stringify(n.text), t, box && box.abs)
    if (box) {
      const [bx, by, bw, bh] = box.abs
      // Text only "belongs" to a box it overlaps.
      if (overlaps(t, { L: bx, R: bx + bw, T: by, B: by + bh })) {
        // (The room is in the screen's own units: a phone's HUD is drawn at 0.66, so 4 of its
        // units are 2.6 px there.)
        const pad = basePad * (n.k ?? 1)
        const room = Math.min(t.L - bx, bx + bw - t.R, 2 * (t.T - by), 2 * (by + bh - t.B))
        if (room < pad) found.push({ kind: 'TEXT EDGE', text: n.text, room, t, box: box.abs })
        // Off the middle: a button, pill or chip that holds nothing but this label (and its own
        // shadow copy) should have it centred both ways.
        else if (box !== n || n.xAlign === 'Center') {
          const others = []
          const collect = (k) => {
            if (k === n || k.visible === false) return
            if ((k.text && String(k.text).trim()) || k.image || k.picture || k.viewport || (k !== box && ((k.bg != null && (k.bgT ?? 0) < 0.4) || (k.stroke && k.stroke[2] < 0.4)) && k.abs[2] * k.abs[3] >= 8 * (n.k ?? 1) ** 2)) others.push(k)
            for (const kk of kids(k)) collect(kk)
          }
          for (const k of kids(box)) collect(k)
          // (And things laid over the box from beside it: an icon placed on a pill by its parent.)
          const parent = [...chain, n].reverse().find((a) => kids(a).includes(box))
          for (const k of parent ? kids(parent) : []) {
            if (k === box || k.visible === false) continue
            const [kx, ky, kw, kh] = k.abs
            if (kx < bx + bw && bx < kx + kw && ky < by + bh && by < ky + kh && kw * kh < bw * bh) collect(k)
          }
          // (A shadowed label is the shadow, its letters a child with the same words a few px up:
          // the letters are what's centred.)
          const shadow = kids(n).some((k) => k.text === n.text)
          // (Only boxes about the size of their words: a button, pill or chip. A big card with one
          // label holds a picture the dump can't always see, a car's 3D model.)
          const small = bh <= 3.2 * t.size * (t.lines || 1)
          const lone = small && !shadow && others.every((k) => k.text === n.text) && n.xAlign === 'Center' && n.yAlign !== 'Top' && n.yAlign !== 'Bottom'
          if (lone) {
            const dx = (t.L - bx) - (bx + bw - t.R), dy = (t.T - by) - (by + bh - t.B)
            // (dx, dy: the difference between the two sides' room; off by more than 2px, or 4% of
            // the width / 6% of the height on big boxes.)
            const kk = n.k ?? 1, tolX = 2 * Math.max(2.5 * kk, bw * 0.04), tolY = 2 * Math.max(2.5 * kk, bh * 0.06)
            if (Math.abs(dx) > tolX || Math.abs(dy) > tolY) found.push({ kind: 'TEXT OFF-CENTRE', text: n.text, room: Math.round(Math.max(Math.abs(dx), Math.abs(dy)) / 2 * 10) / 10, dx: Math.round(dx / 2), dy: Math.round(dy / 2), t, box: box.abs })
          }
        }
      }
    }
    // A label that ends in "..." when its words don't fit: say so (measured from the font, since
    // Studio's own TextBounds is the shortened text's).
    if (n.trunc && !n.wrapped && !n.scaled) {
      const pad = n.textPad ? n.textPad[0] + n.textPad[1] : 0
      const need = Math.max(...String(n.text).split('\n').map((l) => lineWidth(faceOf(n.font, n.weight), l, t.size))), have = n.abs[2] - pad
      if (need > have + 0.5) found.push({ kind: 'TEXT SHORTENED', text: n.text, room: Math.round(have - need), t, box: n.abs })
    }
    // Clipped letters (a scrolling list or a card that cuts its contents): cut text is wrong too.
    if (clip && (t.L < clip.L - 0.5 || t.R > clip.R + 0.5 || t.T < clip.T - 0.5 || t.B > clip.B + 0.5)) {
      // (A list's rows scroll out of view on purpose: only flag text cut across, not rows below.)
      if (t.L < clip.L - 0.5 || t.R > clip.R + 0.5) found.push({ kind: 'TEXT CUT', text: n.text, room: Math.round(Math.min(t.L - clip.L, clip.R - t.R)), t, box: [clip.L, clip.T, clip.R - clip.L, clip.B - clip.T] })
    }
  }
  // Text running into other text (a shadow copy of the same words, a few px off, is fine).
  for (let i = 0; i < texts.length; i++) {
    for (let j = i + 1; j < texts.length; j++) {
      const a = texts[i], b = texts[j]
      if (a.n.text === b.n.text) continue
      if (a.chain.includes(b.n) || b.chain.includes(a.n)) continue
      const ta = a.t, tb = b.t
      const ix = Math.min(ta.R, tb.R) - Math.max(ta.L, tb.L), iy = Math.min(ta.B, tb.B) - Math.max(ta.T, tb.T)
      if (ix > 1 && iy > 1) found.push({ kind: 'TEXT OVERLAP', text: `${a.n.text} / ${b.n.text}`, room: -Math.round(Math.min(ix, iy)), t: ta, box: [tb.L, tb.T, tb.R - tb.L, tb.B - tb.T].map(Math.round) })
    }
  }
  return found
}

const r = (v) => Math.round(v)
export function describe(f) {
  const t = [f.t.L, f.t.T, f.t.R - f.t.L, f.t.B - f.t.T].map(r)
  const extra = f.kind === 'TEXT OFF-CENTRE' ? ` (${f.dx > 0 ? 'right' : 'left'} ${Math.abs(f.dx)}px, ${f.dy > 0 ? 'low' : 'high'} ${Math.abs(f.dy)}px)` : ` room ${Math.round(f.room * 10) / 10}px`
  return `${f.kind} ${JSON.stringify(String(f.text).replace(/\n/g, ' '))}${extra} letters ${t} box ${f.box.map(r)}`
}

// Every menu, tab and pop-up the check opens with --menus (MENU_LIST names for
// tools/emulate/clicks.luau: name, name:page, name@Tab).
export const MENUS = [
  'rewards', 'advent', 'arcade', 'bank', 'bank@Gem Shop', 'bank@Boosts', 'bank@Luck', 'bank@Gems', 'bank@Cars',
  'cars', 'cars:shop', 'cars:rivals', 'cars:book', 'cars:cards', 'cars:crates', 'cars:flair',
  'codes', 'crates', 'events', 'events@This Month', 'events@My Trophies', 'flat',
  'friends', 'friends@Crew', 'friends@Meet', 'friends@Top Towns', 'friends@Leaderboards',
  'garage', 'goals', 'goals@Daily', 'goals@Weekly', 'inventory', 'keys', 'login', 'race', 'race:hub', 'race:daily', 'rescue',
  'roll', 'roll@Skins', 'roll@Auras', 'season', 'shop', 'showroom', 'trade', 'welcome',
  'menu', 'menu@Settings', 'menu@Account', 'menu@Help', 'store', 'deals', 'upgrade:pizza', 'mycars',
  'invites', 'gifts', 'carpacks', 'homes', 'homes@VISIT', 'daily', 'business',
  'goals:quests', 'townrank',
]

// A screen with no words showing: something hid the whole menu (on 2026-12-26 the HUD waited for a
// loading screen the emulator never lifts, and every blank menu passed).
export function blank(nodes, name = '') {
  if (name.includes('m-daily-art')) return false // the Daily Spin's wheel pictures, no words by design
  const words = (n) => n && n.visible !== false && (/\S/.test(String(n.text ?? '')) || kids(n).some(words))
  return !(Array.isArray(nodes) && nodes.some(words))
}

// Pop-up cards checked with --menus, by their tools/emulate/<name>.luau preview scripts.
export const POPUPS = ['portraits', 'bought', 'cataprize', 'levelup', 'recapcards', 'racecards', 'packopen', 'secretprize', 'townprize', 'skyprize', 'sewerlog', 'skysafe', 'icekeep', 'covevault', 'citykey', 'bunkercards', 'knockcard', 'lantern', 'starcircle', 'phantomcard', 'breakawayhud', 'keys', 'barncards', 'islandrace', 'islandshells', 'desertnuggets', 'snowglobes', 'desertquests', 'sandglass', 'pastcards', 'labcards', 'fathomcards', 'serpentcards', 'heisthud', 'templealtar', 'bizhud', 'manorcards', 'linezerocards', 'prisoncards', 'prisonstashes', 'ridephoto', 'workshophud', 'social', 'settings', 'huntcards', 'welcomeback', 'taxihud', 'chasehud', 'fishhud', 'valecards', 'stormhud', 'derbyhud', 'townrank']

// --menus: builds the pictures itself (three emulator runs side by side: a laptop at 1280x800, a
// 1440x740 window (a Mac's) and a phone on its side at 844x390; needs build/place.rbxl from rojo and lune on PATH), then checks them.
async function runMenus() {
  const { spawn } = await import('node:child_process')
  const { readdirSync, rmSync, existsSync, writeFileSync } = await import('node:fs')
  const root = join(HERE, '../..')
  for (const f of readdirSync(join(root, 'build'))) if (f.startsWith('shot-tf-')) rmSync(join(root, 'build', f))
  if (!existsSync(join(root, 'build/meshes.json'))) writeFileSync(join(root, 'build/meshes.json'), '{}')
  const run = (tag, env) => new Promise((done) => {
    // (Any PHONE at all, even empty, means a phone to the emulator: the laptop run has none.)
    const e = { ...process.env, ...env, SHOT_TAG: tag, SHOTS_ONLY: 'm-', MENU_SHOTS: '1', MENU_LIST: MENUS.join(','), WALK: '1', DESK_DRIVE: '1', QUESTS: 'museum=4,cove=2,temple=1,cows=1' }
    if (!env.PHONE) delete e.PHONE
    const p = spawn('lune', ['run', 'tools/emulate/clicks.luau', 'build/place.rbxl'], { cwd: root, env: e })
    let log = ''
    p.stdout.on('data', (d) => (log += d))
    p.stderr.on('data', (d) => (log += d))
    p.on('close', (code) => done({ tag, code, log }))
  })
  // The pop-up cards' own preview scripts (each draws its card on a laptop and phones) run beside
  // the two menu runs, a few at a time.
  const popups = POPUPS.slice()
  for (const f of readdirSync(join(root, 'build'))) if (POPUPS.some((p) => f.startsWith(p + '-')) && f.endsWith('-gui.json')) rmSync(join(root, 'build', f))
  const popRuns = []
  const lane = async () => {
    while (popups.length) {
      const name = popups.shift()
      popRuns.push(await new Promise((done) => {
        const p = spawn('lune', ['run', `tools/emulate/${name}.luau`, 'build/place.rbxl'], { cwd: root })
        let log = ''
        p.stdout.on('data', (d) => (log += d))
        p.stderr.on('data', (d) => (log += d))
        p.on('close', (code) => done({ tag: name, code, log }))
      }))
    }
  }
  const [runs] = await Promise.all([Promise.all([run('tf-l-', {}), run('tf-p-', { PHONE: '1' }), run('tf-m-', { PHONE: '1440x740' })]), lane(), lane()])
  let bad = false
  for (const r of popRuns) {
    if (r.code !== 0) {
      console.log(r.log.split('\n').slice(-30).join('\n'))
      console.log(`textfit: ${r.tag}.luau failed`)
      bad = true
    }
  }
  for (const r of runs) {
    const shots = readdirSync(join(root, 'build')).filter((f) => f.startsWith('shot-' + r.tag) && f.endsWith('-gui.json'))
    // Every menu must have been pictured: a run that stopped part-way checks nothing after it.
    if (r.code !== 0 || shots.length < MENUS.length) {
      console.log(r.log.split('\n').slice(-40).join('\n'))
      console.log(`textfit: the ${r.tag === 'tf-l-' ? 'laptop' : r.tag === 'tf-m-' ? '1440x740 window' : 'phone'} run ${r.code !== 0 ? 'failed' : 'stopped early'} (${shots.length} screens)`)
      bad = true
    }
  }
  const all = readdirSync(join(root, 'build')).filter((f) => f.endsWith('-gui.json'))
  const files = all.filter((f) => f.startsWith('shot-tf-'))
  // (The game is held sideways only: the Social screens' upright pictures aren't checked.)
  // (A pack opening's frames move; its last frame, "-4", is the card at rest.)
  for (const f of all) if (POPUPS.some((p) => f.startsWith(p + '-')) && (!f.startsWith('packopen-') || f.endsWith('-4-gui.json')) && !/^social-.*-upright-/.test(f)) files.push(f)
  return { files: files.map((f) => join(root, 'build', f)), bad }
}

if (process.argv[1] && basename(process.argv[1]) === 'textfit.mjs') {
  let files = process.argv.slice(2)
  let failed = false
  if (files[0] === '--menus') {
    const r = await runMenus()
    files = r.files
    failed = r.bad
  }
  if (!files.length) {
    console.error('usage: node tools/check/textfit.mjs <shot-gui.json>...')
    process.exit(2)
  }
  let total = 0
  for (const f of files) {
    const nodes = JSON.parse(readFileSync(f, 'utf8')).nodes
    if (blank(nodes, basename(f))) {
      console.log(`${basename(f)}: BLANK, no words on it: the menu wasn't drawn, so nothing was checked`)
      failed = true
    }
    const found = audit(Array.isArray(nodes) ? nodes : [], { name: basename(f) })
    for (const x of found) console.log(`${basename(f)}: ${describe(x)}`)
    total += found.length
  }
  console.log(`textfit: ${files.length} screens, ${total} problems`)
  if (total || failed) process.exitCode = 1
}
