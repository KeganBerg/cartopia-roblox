// Catches words that sit off the middle of a sign (Kegan, 2026-12-18: "Words on signs on streets
// always need to be center"). Meridian's street-name blades had their names hugging the blade's
// top edge: Roblox centres a line by its font's line box, and Luckiest Guy's capitals ride 15% of
// the line above its middle. shared/SignText moves each sign's words by its font's measured shift.
// This check fails when:
//
//   metrics   a font's capitals would still sit more than TOL of the line off the middle after
//             SignText's shift (worked out here from the raw metrics, not from SignText's sum).
//   fonts     a piece of lettering in Meridian, Highvale, the outskirts, the shops, towers or farms
//             (every `text` piece client/Farmland draws, from tools/check/citydump.luau) uses a
//             font SignText has no metrics for.
//   builders  a sign label in the sign builders (client/Farmland, shared/HubPlaza,
//             server/Signposts) is pushed to one side (TextXAlignment Left/Right), or uses a font
//             that needs a shift without going through SignText.centre / SignText.mark.
//
//   node tools/check/signtext.mjs        (runs tools/check/signtext.luau and citydump.luau with luau)

import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')
const TOL = 0.01 // of the line's height: under a pixel on a street-name blade
const SHIFT_NEEDED = 0.02 // fonts whose capitals sit further off than this must be shifted
const DEFAULT_FONT = 'LuckiestGuy' // client/Farmland's lettering when a piece names no font

const luau = (file, ...args) => execFileSync('luau', [join(ROOT, file), ...(args.length ? ['-a', ...args] : [])], { cwd: ROOT, maxBuffer: 1 << 30 }).toString()

const problems = []
const metrics = JSON.parse(luau('tools/check/signtext.luau'))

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

// ---- fonts: every lettering piece of the city, towns' outskirts, shops, towers and farms --------
const city = JSON.parse(luau('tools/check/citydump.luau', 'winter'))
const seen = new Map()
const walk = (v, where) => {
  if (Array.isArray(v)) return v.forEach((x) => walk(x, where))
  if (!v || typeof v !== 'object') return
  if (typeof v.text === 'string' && v.text !== '') {
    const font = v.font ?? DEFAULT_FONT
    if (!seen.has(font)) seen.set(font, `${where} ${v.n ?? '?'} "${v.text}"`)
  }
  for (const k in v) if (v[k] && typeof v[k] === 'object') walk(v[k], where === '' ? k : where)
}
walk(city, '')
for (const [font, example] of seen) {
  if (shiftOf(font) === undefined) problems.push(`${example}: font ${font} has no metrics in shared/SignText (measure its hhea ascent/descent and H E I T, or list it "plain")`)
}

// ---- builders: sign labels centred across, and shifted when their font needs it ----------------
const BUILDERS = ['src/client/Farmland.luau', 'src/shared/HubPlaza.luau', 'src/server/Signposts.luau']
const indent = (line) => line.match(/^\s*/)[0].replace(/ {4}/g, '\t').length
for (const file of BUILDERS) {
  const lines = readFileSync(join(ROOT, file), 'utf8').split('\n')
  lines.forEach((line, i) => {
    if (/TextXAlignment\s*=\s*Enum\.TextXAlignment\.(Left|Right)/.test(line) && !/signtext:/.test(line)) {
      problems.push(`${file}:${i + 1}: sign words pushed to one side (TextXAlignment ${line.match(/\.(Left|Right)/)[1]}); signs centre their words`)
    }
    // A label: `local x = Instance.new("TextLabel")` or `local x = ui("TextLabel", {...})`.
    const m = line.match(/^\s*local\s+(\w+)\s*(?::[^=]+)?=\s*(?:Instance\.new|ui)\(\s*"TextLabel"/)
    if (!m) return
    const name = m[1]
    const depth = indent(line)
    let font = null
    let centred = false
    for (let j = i; j < lines.length; j++) {
      const l = lines[j]
      if (j > i && l.trim() !== '' && !l.trim().startsWith('--') && indent(l) < depth) break
      const f = l.match(/Enum\.Font\.(\w+)/) || l.match(/fonts\/families\/(\w+)\.json/)
      if (f && font === null) font = f[1]
      if (new RegExp(`SignText\\.(centre|mark)\\(\\s*${name}\\b`).test(l)) centred = true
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
console.log(`Sign words sit in the middle: ${Object.keys(metrics).length} fonts measured, ${seen.size} used across ${BUILDERS.length} builders and the city.`)
