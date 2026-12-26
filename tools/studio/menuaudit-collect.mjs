// Puts tools/studio/MenuAudit.client.luau's printed chunks back together as screen dumps.
//   node tools/studio/menuaudit-collect.mjs <Studio log or saved Output> <out dir>
// Writes <out dir>/shot-st-<shot>-gui.json, one per screen, for tools/check/alignfit.mjs and
// textfit.mjs. Lines may carry a log prefix ("... [FLog::Output] MENUAUDIT ...").
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'

const [log, out] = process.argv.slice(2)
if (!log || !out) {
  console.error('usage: node tools/studio/menuaudit-collect.mjs <log> <out dir>')
  process.exit(2)
}
mkdirSync(out, { recursive: true })
const shots = new Map()
for (const line of readFileSync(log, 'utf8').split(/\r?\n/)) {
  const m = line.match(/MENUAUDIT (.+?) (\d+)\/(\d+) (.*)$/)
  if (!m) continue
  const [, shot, i, n, chunk] = m
  if (!shots.has(shot) || +i === 1) shots.set(shot, { n: +n, parts: [] })
  shots.get(shot).parts[+i - 1] = chunk
}
let ok = 0
for (const [shot, { n, parts }] of shots) {
  const have = parts.filter((p) => p != null).length
  if (have !== n) {
    console.log(`${shot}: ${have}/${n} chunks, skipped`)
    continue
  }
  try {
    const data = JSON.parse(parts.join(''))
    writeFileSync(join(out, `shot-st-${shot}-gui.json`), JSON.stringify(data))
    ok++
  } catch (e) {
    console.log(`${shot}: bad JSON (${e.message})`)
  }
}
console.log(`menuaudit-collect: ${ok} screens`)
