// Runs every test file (tests/run.luau) in several shares at once: node tests/run.mjs [shares].
// Prints each share's failures, or its whole output's end if it stopped short, and the totals.
import { spawn } from 'node:child_process'
import { availableParallelism } from 'node:os'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const n = Number(process.argv[2]) || availableParallelism()
const runs = await Promise.all(Array.from({ length: n }, (_, i) => new Promise((done, fail) => {
  const child = spawn('luau', ['tests/run.luau', '-a', String(i + 1), String(n)], { cwd: ROOT })
  let out = ''
  for (const s of [child.stdout, child.stderr]) s.on('data', (d) => (out += d))
  child.on('error', fail)
  child.on('close', (code) => done({ code, out }))
})))
let passed = 0, failed = 0, bad = false
for (const { code, out } of runs) {
  const total = out.match(/^(\d+) passed, (\d+) failed$/m)
  // (No totals: it never got to the end, whatever it says.)
  if (code !== 0 || !total) bad = true
  if (total) (passed += Number(total[1])), (failed += Number(total[2]))
  else console.log(out.slice(-3000))
  for (const m of out.matchAll(/^ {2}FAIL .*\n.*$/gm)) {
    console.log(m[0])
    // (On the run's own page too, where there's no need to open its log.)
    if (process.env.CI) console.log(`::error title=Test failed::${m[0].replace(/\s+/g, ' ').trim().slice(0, 400)}`)
  }
}
console.log(`${passed} passed, ${failed} failed`)
if (bad || failed) process.exit(1)
