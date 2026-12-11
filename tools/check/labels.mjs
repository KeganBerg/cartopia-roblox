// Catches a text label or button that is never given its text: Roblox draws a new TextLabel as
// "Label" (and a TextButton as "Button"), which then floats in the game as LABEL (the Stunt Park's
// trick chain, 2026-12-11). For every
//
//   local x = Instance.new("TextLabel")      (or "TextButton")
//
// in a hand-written script, `x.Text = ...` must follow before x's block ends (the lines indented
// at least as far as the `local`). Ui.new and Ui.text start every label empty, so they're safe.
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

if (import.meta.url === `file://${process.argv[1]}`) {
  let n = 0
  for (const p of scripts(join(ROOT, 'src'))) {
    for (const b of unset(readFileSync(p, 'utf8'))) {
      console.error(`${relative(ROOT, p)}:${b.line}: ${b.cls} "${b.name}" is never given its Text, so it would read "${b.cls === 'TextLabel' ? 'Label' : 'Button'}" in the game`)
      n++
    }
  }
  if (n > 0) {
    console.error(`\n${n} label(s) with no text. Set .Text (to "" if it's filled in later).`)
    process.exit(1)
  }
  console.log('Every text label and button gets its text.')
}
