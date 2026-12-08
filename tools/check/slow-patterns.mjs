// Flags old, slow Roblox patterns in the game's own scripts. WARNINGS ONLY: it never fails the build.
// Each line it prints says what to use instead. Skips the converted web game (src/shared/Game).
//
//   wait() / spawn() / delay()  -> task.wait / task.spawn / task.delay (the old ones throttle and can stall)
//   tick() / elapsedTime()      -> os.clock() for timing, os.time() / DateTime for dates
//   :connect( (lowercase)        -> :Connect(
//   Instance.new("X", parent)    -> set properties first, then .Parent last (one replication, not many)
//   game.Workspace / game.Players.X -> workspace / game:GetService("Players")
//
//   node tools/check/slow-patterns.mjs   (prints GitHub ::warning lines when run in Actions)

import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')
const GH = !!process.env.GITHUB_ACTIONS

const RULES = [
  [/(?<![\w.:])(wait|spawn|delay)\s*\(/g, (m) => `${m[1]}() is deprecated; use task.${m[1]}()`],
  [/(?<![\w.:])tick\s*\(\s*\)/g, () => 'tick() is deprecated; use os.clock() (timing) or os.time() (dates)'],
  [/(?<![\w.:])elapsedTime\s*\(/g, () => 'elapsedTime() is deprecated; use os.clock()'],
  [/:connect\s*\(/g, () => ':connect() is deprecated; use :Connect()'],
  [/Instance\.new\s*\(\s*["'][^"']+["']\s*,/g, () => 'Instance.new with a parent argument is slow; set properties, then .Parent last'],
  [/\bgame\.Workspace\b/g, () => 'use workspace instead of game.Workspace'],
  [/\bgame\.Players\./g, () => 'use game:GetService("Players")'],
]

function scripts(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name)
    if (statSync(p).isDirectory()) {
      if (relative(ROOT, p) !== join('src', 'shared', 'Game')) scripts(p, out)
    } else if (name.endsWith('.luau') || name.endsWith('.lua')) {
      out.push(p)
    }
  }
  return out
}

// Blank out comments and strings so text inside them isn't flagged (keeps columns the same).
function code(line, state) {
  let out = ''
  for (let i = 0; i < line.length; i++) {
    if (state.block) {
      const end = line.indexOf(state.block, i)
      if (end < 0) return out + ' '.repeat(line.length - i)
      out += ' '.repeat(end + state.block.length - i)
      i = end + state.block.length - 1
      state.block = null
      continue
    }
    const c = line[i]
    if (c === '-' && line[i + 1] === '-') {
      const long = line.slice(i + 2).match(/^\[(=*)\[/)
      if (long) { state.block = `]${long[1]}]`; out += '  '; i += 1; continue }
      return out + ' '.repeat(line.length - i)
    }
    if (c === '[' && /^\[=*\[/.test(line.slice(i))) {
      const eq = line.slice(i).match(/^\[(=*)\[/)[1]
      state.block = `]${eq}]`
      out += 'x'.repeat(eq.length + 2); i += eq.length + 1; continue
    }
    if (c === '"' || c === "'" || c === '`') {
      let j = i + 1
      while (j < line.length && line[j] !== c) j += line[j] === '\\' ? 2 : 1
      // Keep the quotes and the first word, so Instance.new("Part", p) can still be matched.
      const body = line.slice(i, Math.min(j + 1, line.length))
      out += c === '`' ? ' '.repeat(body.length) : body.replace(/[^\w"']/g, ' ')
      i = j
      continue
    }
    out += c
  }
  return out
}

const files = scripts(join(ROOT, 'src'))
let count = 0
for (const f of files) {
  const rel = relative(ROOT, f)
  const state = { block: null }
  readFileSync(f, 'utf8').split('\n').forEach((raw, n) => {
    const line = code(raw, state)
    for (const [re, msg] of RULES) {
      for (const m of line.matchAll(re)) {
        count++
        const text = msg(m)
        console.log(GH ? `::warning file=${rel},line=${n + 1},col=${m.index + 1}::${text}` : `${rel}:${n + 1}:${m.index + 1}: ${text}`)
      }
    }
  })
}
console.log(`slow-patterns: ${files.length} scripts, ${count} warnings (warnings only, nothing fails)`)
process.exit(0)
