// Catches words that sit off the middle of a sign (Kegan, 2026-12-18: "Words on signs on streets
// always need to be center"). Velora's street-name blades had their names hugging the blade's
// top edge: Roblox centres a line by its font's line box, and Luckiest Guy's capitals ride 15% of
// the line above its middle. shared/SignText moves each sign's words by its font's measured shift.
// This check fails when:
//
//   metrics   a font's capitals would still sit more than TOL of the line off the middle after
//             SignText's shift (worked out here from the raw metrics, not from SignText's sum).
//   fonts     a piece of lettering in Velora, Highvale, the outskirts, the shops, towers, farms
//             or rim camps (every `text` piece client/Farmland draws, from signtext.luau) uses a
//             font SignText has no metrics for.
//   margins   laid out as TextScaled does (biggest size that fits, wrapping at spaces, at most
//             100 px), that piece's letters (outline included) come nearer an edge of their board
//             than MARGIN of its shorter side: the Old Granite Quarry's name ran into its sign's edges
//             (Kegan, 2026-12-18: "scale text correctly on all signage"). Under Velora too (the
//             sewer, Gus's pipes, Rat Joe, the Catacombs): the sewer lift's GOING DOWN wrapped onto
//             two lines touching its board's edges (Kegan, 2026-12-21).
//   blank     a sign-shaped piece (named ...Sign, ...Plaque, ...Nameplate, ...Name) has no words
//             on it, or a piece or builder letters in one of Roblox's default-looking fonts
//             (Legacy, Arial, Source Sans, Roboto): Kegan, 2026-12-24, "I can still see default
//             signage" (a lettered face that faces into its own wall or plinth fails too; the Diamond Exchange's DANGER LASERS and the Reserve's PRIVATE were lettered
//             on their boards' thin edges, so the boards showed blank).
//   builders  a sign label in the sign builders (client/Farmland, shared/HubPlaza,
//             server/Signposts) is pushed to one side (TextXAlignment Left/Right), or uses a font
//             that needs a shift without going through SignText.centre / SignText.mark.
//
//   node tools/check/signtext.mjs        (runs tools/check/signtext.luau with luau)

import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { NEW_EMOJI } from './labels.mjs'

const ROOT = join(import.meta.dirname, '../..')
const TOL = 0.01 // of the line's height: under a pixel on a street-name blade
const SHIFT_NEEDED = 0.02 // fonts whose capitals sit further off than this must be shifted
const DEFAULT_FONT = 'LuckiestGuy' // client/Farmland's lettering when a piece names no font
const MARGIN = 0.1 // of the board's shorter side, clear round the letters and their outline
const MAX_SIZE = 100 // TextScaled's biggest text

const luau = (file, ...args) => execFileSync('luau', [join(ROOT, file), ...(args.length ? ['-a', ...args] : [])], { cwd: ROOT, maxBuffer: 1 << 30 }).toString()

const problems = []
const dump = JSON.parse(luau('tools/check/signtext.luau', 'winter'))
const metrics = dump.metrics

// ---- metrics: after the shift, the capitals' middle is the line's middle ------------------------
for (const [name, m] of Object.entries(metrics)) {
  if (m.plain) {
    if (Math.abs(m.shift) > 1e-9) problems.push(`SignText ${name}: listed plain but shifted by ${m.shift}`)
    continue
  }
  const line = m.asc + m.desc + m.gap
  // From the line box's top, in font units: the baseline is half the line gap plus the ascent down.
  const capsTop = m.gap / 2 + m.asc - m.capTop
  const capsFoot = m.gap / 2 + m.asc - m.capFoot
  const mid = (capsTop + capsFoot) / 2 + m.shift * line
  const off = mid / line - 0.5
  if (Math.abs(off) > TOL) problems.push(`SignText ${name}: capitals sit ${(off * 100).toFixed(1)}% of the line ${off > 0 ? 'low' : 'high'} after the shift`)
}
const shiftOf = (font) => metrics[font]?.shift
const needsShift = (font) => {
  const m = metrics[font]
  if (!m || m.plain) return false
  const line = m.asc + m.desc + m.gap
  const mid = (m.gap / 2 + m.asc - (m.capTop + m.capFoot) / 2) / line
  return Math.abs(mid - 0.5) > SHIFT_NEEDED
}

// ---- fonts and margins: every lettering piece Farmland draws ----------------------------------
// Fonts SignText lists "plain" (Roblox's own, unpublished) are laid out with typical text-face
// numbers: line 1.2 em, capitals 0.7 em in its middle.
const PLAIN = { upm: 1000, asc: 950, desc: 250, gap: 0, capTop: 700, capFoot: 0, upper: 0.64, lower: 0.52, space: 0.26 }
const fontOf = (name) => (metrics[name] && !metrics[name].plain ? metrics[name] : PLAIN)
const advance = (m, ch) => (ch === ' ' ? m.space : /[a-z]/.test(ch) ? m.lower : /[A-Z0-9]/.test(ch) ? m.upper : m.upper * 0.6)
const width = (m, text, size) => [...text].reduce((t, ch) => t + advance(m, ch), 0) * size

// TextScaled: the biggest size whose wrapped lines fit the padded box.
function layout(m, text, W, H) {
  const lineEm = (m.asc + m.desc + m.gap) / m.upm
  const paragraphs = text.split('\n').map((t) => t.split(/ +/))
  for (let size = MAX_SIZE; size >= 1; size -= 0.25) {
    const L = size * lineEm
    const lines = []
    for (const words of paragraphs) {
      let cur = ''
      for (const w of words) {
        const next = cur === '' ? w : `${cur} ${w}`
        if (cur !== '' && width(m, next, size) > W) {
          lines.push(cur)
          cur = w
        } else cur = next
      }
      lines.push(cur)
    }
    const wide = Math.max(...lines.map((l) => width(m, l, size)))
    if (lines.length * L <= H && wide <= W) return { size, L, lines, wide }
  }
  return null
}

const seen = new Map()
let laidOut = 0
for (const p of dump.pieces) {
  const font = p.font ?? DEFAULT_FONT
  if (!seen.has(font)) seen.set(font, `${p.where} ${p.n} "${p.text}"`)
  if (shiftOf(font) === undefined) continue
  if (p.ticker || p.rich) continue // (a ticker runs its words by; rich text carries its own markup)
  const m = fontOf(font)
  const text = p.text
  const W = p.w - 2 * p.px
  const H = p.h - 2 * p.py
  const fit = layout(m, text, W, H)
  laidOut++
  const name = `${p.where} ${p.n} "${p.text}" (${(p.w / (p.ppu ?? 20)).toFixed(1)} x ${(p.h / (p.ppu ?? 20)).toFixed(1)})`
  if (!fit) {
    problems.push(`${name}: no room for its words`)
    continue
  }
  // The letters: capitals of the first line's top to the last line's foot, in the box's middle
  // (SignText.centre), the outline round them.
  const capEm = (m.capTop - m.capFoot) / m.upm
  const ink = (fit.lines.length - 1) * fit.L + capEm * fit.size
  const across = (p.w - fit.wide) / 2 - p.outline
  const upDown = (p.h - ink) / 2 - p.outline
  const need = MARGIN * Math.min(p.w, p.h)
  if (across < need || upDown < need) {
    const which = across < upDown ? `${across.toFixed(1)} px from its sides` : `${upDown.toFixed(1)} px from its top and bottom`
    problems.push(`${name}: letters ${which} (needs ${need.toFixed(1)} px: ${MARGIN * 100}% of its shorter side)`)
  }
}
for (const [font, example] of seen) {
  if (shiftOf(font) === undefined) problems.push(`${example}: font ${font} has no metrics in shared/SignText (measure its hhea ascent/descent and H E I T, or list it "plain")`)
}

// ---- blank: sign-shaped boards with no words, default-looking fonts -----------------------------
// (Boards their own threads still owe words, by where + name.)
const BLANK_OK = new Set(['Velora CruzOpenSign'])
const DEFAULT_LOOK = /^(Legacy|Arial|ArialBold|SourceSans\w*|Roboto\w*)$/
for (const b of dump.blank ?? []) {
  if (!BLANK_OK.has(`${b.where} ${b.n}`)) problems.push(`${b.where} ${b.n}: a sign-shaped board with no words (letter it, or rename it if it's not a sign)`)
}
for (const f of dump.facing ?? []) problems.push(`${f.where} ${f.n} "${f.text}": its words face into the ${f.into} it's fixed to (players see a blank back): turn it round`)
for (const p of dump.pieces) {
  if (DEFAULT_LOOK.test(p.font ?? DEFAULT_FONT)) problems.push(`${p.where} ${p.n} "${p.text}": lettered in ${p.font}, one of Roblox's default-looking fonts`)
}

// ---- builders: sign labels centred across, and shifted when their font needs it ----------------
// Every script that letters a face in the world: a SurfaceGui and a TextLabel in one file. (It was a
// hand-kept list, and client/Metro, which draws Velora's highway signs, was never on it: SUBURBS
// EXIT rode up over its board's top edge. Kegan, 2026-12-28.)
const BUILDERS = execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard', 'src'], { cwd: ROOT, maxBuffer: 1 << 28 })
  .toString().split('\n').filter((f) => f.endsWith('.luau') && !f.startsWith('src/shared/Game/'))
  .filter((f) => { const t = readFileSync(join(ROOT, f), 'utf8'); return t.includes('SurfaceGui') && t.includes('"TextLabel"') })
// The ones whose signs are all a word or a name on a board: those never push words to one side
// (the others also draw score tables, whose names and numbers line up in columns).
const BOARDS = new Set(['src/client/Metro.luau', 'src/client/Farmland.luau', 'src/shared/HubPlaza.luau', 'src/server/Signposts.luau', 'src/client/SignKit.luau', 'src/client/Arena.luau', 'src/server/Landscape.luau', 'src/server/HeistProps.luau'])
const UI = readFileSync(join(ROOT, 'src/client/Ui.luau'), 'utf8')
// The font a name stands for: `local BOLD = Font.new(...)` in the file, or `Ui.TITLE = ...` in client/Ui.
const namedFont = (text, name) => {
  const [src, id] = name.startsWith('Ui.') ? [UI, name] : [text, `local ${name}`]
  const def = src.split('\n').find((l) => l.trim().replace(/:\s*\w+\s*=/, ' =').startsWith(`${id} =`))
  if (!def) return null
  if (/\bBUILDER\b/.test(def)) return 'BuilderSans'
  return (def.match(/Enum\.Font\.(\w+)/) || def.match(/families\/(\w+)\.json/) || [])[1] ?? null
}
const indent = (line) => line.match(/^\s*/)[0].replace(/ {4}/g, '\t').length
for (const file of BUILDERS) {
  const whole = readFileSync(join(ROOT, file), 'utf8')
  const lines = whole.split('\n')
  lines.forEach((line, i) => {
    // Emoji newer than Roblox's emoji font draw as nothing, leaving a gap that pushes the words over
    // (the car wash's bubbles, seen missing in Studio 2026-12-28). Menus swap theirs in client/Lang.
    if (file.startsWith('src/shared/') && line.replace(/--.*$/, '').search(NEW_EMOJI) >= 0) {
      problems.push(`${file}:${i + 1}: this sign's emoji doesn't draw on Roblox; use an older one (💧, ⚙️, 💰)`)
    }
    if (BOARDS.has(file) && /TextXAlignment\s*=\s*Enum\.TextXAlignment\.(Left|Right)/.test(line) && !/signtext:/.test(line)) {
      problems.push(`${file}:${i + 1}: sign words pushed to one side (TextXAlignment ${line.match(/\.(Left|Right)/)[1]}); signs centre their words`)
    }
    // A label: `local x = Instance.new("TextLabel")` or `local x = ui("TextLabel", {...})`.
    const m = line.match(/^\s*local\s+(\w+)\s*(?::[^=]+)?=\s*(?:Instance\.new|ui)\(\s*"TextLabel"/)
    // (`signtext:` on that line says why it isn't a word on a board: a name floating over a head, a picture.)
    if (!m || /signtext:/.test(line)) return
    const name = m[1]
    const depth = indent(line)
    let font = null
    let centred = false
    for (let j = i; j < lines.length; j++) {
      const l = lines[j]
      if (j > i && l.trim() !== '' && !l.trim().startsWith('--') && indent(l) < depth) break
      let f = l.match(/Enum\.Font\.(\w+)/) || l.match(/fonts\/families\/(\w+)\.json/)
      if (!f && font === null) {
        const id = l.match(/\.FontFace\s*=\s*((?:Ui\.)?\w+)\s*$/)
        const known = id && namedFont(whole, id[1])
        if (known) f = [id[0], known]
      }
      if (f && font === null) font = f[1]
      if (f && DEFAULT_LOOK.test(f[1])) problems.push(`${file}:${j + 1}: sign label "${name}" in ${f[1]}, one of Roblox's default-looking fonts`)
      if (new RegExp(`SignText\\.(centre|mark)(\\(|,)\\s*${name}\\b`).test(l)) centred = true
    }
    if (font === null) {
      // client/Farmland's lettering takes the piece's font (p.font) or Luckiest Guy.
      if (!centred) problems.push(`${file}:${i + 1}: sign label "${name}" picks its font at run time but never goes through SignText.centre`)
      return
    }
    if (shiftOf(font) === undefined) problems.push(`${file}:${i + 1}: sign label "${name}" uses ${font}, which has no metrics in shared/SignText`)
    else if (needsShift(font) && !centred) problems.push(`${file}:${i + 1}: sign label "${name}" in ${font} sits off the middle; pass it to SignText.centre (client) or SignText.mark (server)`)
  })
}

if (problems.length > 0) {
  for (const p of problems) console.error(p)
  console.error(`\n${problems.length} sign(s) with words off the middle.`)
  process.exit(1)
}
console.log(`Sign words sit in the middle with room round them: ${Object.keys(metrics).length} fonts measured, ${laidOut} signs laid out, ${BUILDERS.length} builders checked.`)
