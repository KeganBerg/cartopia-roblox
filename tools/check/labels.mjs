// Catches a text label or button that is never given its text: Roblox draws a new TextLabel as
// "Label" (and a TextButton as "Button"), which then floats in the game as LABEL (the Stunt Park's
// trick chain, 2026-12-11). For every
//
//   local x = Instance.new("TextLabel")      (or "TextButton")
//
// in a hand-written script, `x.Text = ...` must follow before x's block ends (the lines indented
// at least as far as the `local`). Ui.new and Ui.text start every label empty, so they're safe.
//
// Also catches an emoji newer than Roblox's emoji font (Emoji 13 and on), which draws as nothing,
// unless shared/Translate.EMOJI says what to draw instead.
//
//   node tools/check/labels.mjs

import { readdirSync, readFileSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')

function scripts(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name)
    if (statSync(p).isDirectory()) {
      if (relative(ROOT, p) !== join('src', 'shared', 'Game')) scripts(p, out)
    } else if (name.endsWith('.luau')) out.push(p)
  }
  return out
}

const indent = (line) => line.match(/^\s*/)[0].replace(/ {4}/g, '\t').length
const DECL = /^(\s*)local\s+(\w+)\s*(?::\s*[\w.?]+\s*)?=\s*Instance\.new\(\s*"(TextLabel|TextButton)"\s*\)/

export function unset(src) {
  const lines = src.split('\n')
  const bad = []
  lines.forEach((line, i) => {
    const m = line.match(DECL)
    if (!m) return
    const [, , name, cls] = m
    const depth = indent(line)
    const set = new RegExp(`\\b${name}\\.Text\\s*=[^=]`)
    for (let j = i + 1; j < lines.length; j++) {
      const l = lines[j]
      if (l.trim() === '' || l.trim().startsWith('--')) continue
      if (indent(l) < depth) break
      if (set.test(l)) return
    }
    bad.push({ line: i + 1, name, cls })
  })
  return bad
}

// Emoji 13.0 (2020) and newer; Roblox's font is Twemoji 0.5.1, which ends with Emoji 12.
export const NEW_EMOJI = /[\u{1F6D6}\u{1F6D7}\u{1F6DC}-\u{1F6DF}\u{1F6FB}\u{1F6FC}\u{1F7F0}\u{1F90C}\u{1F972}\u{1F977}-\u{1F979}\u{1F9A3}\u{1F9A4}\u{1F9AB}-\u{1F9AD}\u{1F9CB}\u{1F9CC}\u{1FA74}-\u{1FA77}\u{1FA7B}\u{1FA7C}\u{1FA83}-\u{1FA8F}\u{1FA96}-\u{1FAFF}]/gu

if (import.meta.url === `file://${process.argv[1]}`) {
  let n = 0
  for (const p of scripts(join(ROOT, 'src'))) {
    for (const b of unset(readFileSync(p, 'utf8'))) {
      console.error(`${relative(ROOT, p)}:${b.line}: ${b.cls} "${b.name}" is never given its Text, so it would read "${b.cls === 'TextLabel' ? 'Label' : 'Button'}" in the game`)
      n++
    }
  }
  const swaps = readFileSync(join(ROOT, 'src/shared/Translate.luau'), 'utf8').match(/Translate\.EMOJI = \{([\s\S]*?)\n\}/)[1]
  let blank = 0
  for (const p of [...scripts(join(ROOT, 'src')), ...scripts(join(ROOT, 'src/shared/Game'))]) {
    readFileSync(p, 'utf8').split('\n').forEach((line, i) => {
      for (const [e] of line.replace(/--.*$/, '').matchAll(NEW_EMOJI)) {
        if (swaps.includes(`["${e}"]`)) continue
        console.error(`${relative(ROOT, p)}:${i + 1}: Roblox can't draw ${e} (newer than its emoji font); use an older one, or add it to shared/Translate.EMOJI`)
        blank++
      }
    })
  }
  if (blank > 0) process.exit(1)
  if (n > 0) {
    console.error(`\n${n} label(s) with no text. Set .Text (to "" if it's filled in later).`)
    process.exit(1)
  }
  console.log('Every text label and button gets its text.')
}
