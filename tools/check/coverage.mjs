// Test coverage of the game's own code: which shared and server modules the tests run, and how
// much of each. Reads coverage.out from `luau --coverage tests/run.luau` (the Test step does this).
//
//   untested  a module in src/shared or src/server (not the converted web game, src/shared/Game)
//             that no test runs at all. A new feature's rules ship with a test: only the modules
//             listed in tools/check/coverage-baseline.json's "untested" (the ones that need Roblox
//             itself: the server's start-up, Instance builders, services) may be left out.
//   dropped   a module whose share of lines run fell more than 5 points below its baseline: a
//             warning (some tests follow the date, so a few lines come and go), worth a look when
//             it's the module a change touched.
//
//   node tools/check/coverage.mjs [coverage.out]      UPDATE=1 writes the baseline
//   LIST=1 prints every module's lines and functions run, the least tested first.

import fs from 'node:fs'
import { join, relative, normalize } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')
const FILE = process.argv[2] || join(ROOT, 'coverage.out')
const BASE = join(import.meta.dirname, 'coverage-baseline.json')
const SLACK = 5 // points of line coverage a module may lose

const ours = (f) => /^src\/(shared|server)\/[^/]+\.luau$/.test(f) && !/init\.server\.luau$/.test(f)

// Every module of ours on disk.
const modules = []
for (const dir of ['src/shared', 'src/server']) {
  for (const f of fs.readdirSync(join(ROOT, dir))) if (f.endsWith('.luau') && ours(`${dir}/${f}`)) modules.push(`${dir}/${f}`)
}

// What the tests ran: lines (DA) and functions (FNDA) per file.
const runs = new Map()
let cur = null
for (const line of fs.readFileSync(FILE, 'utf8').split('\n')) {
  if (line.startsWith('SF:')) {
    const f = relative(ROOT, join(ROOT, normalize(line.slice(3)))).replace(/\\/g, '/')
    cur = runs.get(f) || { lines: new Map(), fns: new Map() }
    runs.set(f, cur)
  } else if (cur && line.startsWith('DA:')) {
    const [n, hits] = line.slice(3).split(',').map(Number)
    cur.lines.set(n, (cur.lines.get(n) || 0) + hits)
  } else if (cur && line.startsWith('FNDA:')) {
    const i = line.indexOf(',')
    const name = line.slice(i + 1)
    cur.fns.set(name, (cur.fns.get(name) || 0) + Number(line.slice(5, i)))
  }
}

const baseline = fs.existsSync(BASE) ? JSON.parse(fs.readFileSync(BASE, 'utf8')) : { untested: [], lines: {} }
const allowed = new Set(baseline.untested || [])
const report = {}
const untested = []
for (const m of modules) {
  const r = runs.get(m)
  const ran = r && [...r.lines.values()].some((h) => h > 0)
  if (!ran) { untested.push(m); continue }
  const lines = [...r.lines.values()]
  const fns = [...r.fns.values()]
  report[m] = {
    lines: +(100 * lines.filter((h) => h > 0).length / Math.max(1, lines.length)).toFixed(1),
    fns: `${fns.filter((h) => h > 0).length}/${fns.length}`,
  }
}

let failed = false
const fresh = untested.filter((m) => !allowed.has(m))
const dropped = Object.entries(report).filter(([m, r]) => baseline.lines?.[m] != null && r.lines < baseline.lines[m] - SLACK)
const tested = modules.length - untested.length
const avg = Object.values(report).reduce((s, r) => s + r.lines, 0) / Math.max(1, tested)
console.log(`${tested} of ${modules.length} game modules run by the tests (${avg.toFixed(1)}% of their lines on average); ${untested.length} on the allowed list (Roblox-only builders and services)`)
if (process.env.LIST) {
  for (const [m, r] of Object.entries(report).sort((a, b) => a[1].lines - b[1].lines)) console.log(`  ${String(r.lines).padStart(5)}%  ${r.fns.padStart(9)} functions  ${m}`)
  for (const m of untested) console.log(`  untested  ${m}`)
}
if (fresh.length) {
  failed = true
  console.log('\nNo test runs these modules. Write a test for each (tests/<name>.luau, listed in tests/run.luau):')
  for (const m of fresh) console.log('  ' + m)
}
if (dropped.length) {
  console.log(`\nWarning: these modules' tests run much less of them than before (more than ${SLACK} points down):`)
  for (const [m, r] of dropped) console.log(`  ${m}: ${r.lines}% (was ${baseline.lines[m]}%)`)
}
const gone = [...allowed].filter((m) => !untested.includes(m))
if (gone.length) console.log(`\nNow tested (drop from the baseline with UPDATE=1): ${gone.join(', ')}`)

if (process.env.UPDATE) {
  const lines = Object.fromEntries(Object.entries(report).map(([m, r]) => [m, r.lines]).sort())
  fs.writeFileSync(BASE, JSON.stringify({ untested: untested.sort(), lines }, null, 2) + '\n')
  console.log('baseline written')
} else if (failed) {
  process.exit(1)
}
