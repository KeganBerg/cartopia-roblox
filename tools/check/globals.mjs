// Catches the mistakes in the game's own scripts that only show up as errors in the live game:
// a name used before its `local` line, or misspelt, reads as an unknown global (nil there), and a
// syntax error stops the whole script. So does one name given to two things in a module (two merges
// each adding a CarDrive.carry stopped every car on 2026-12-27): the second wipes out the first. Runs luau-analyze over every hand-written script (not the
// converted src/shared/Game) and fails on either; Roblox's own globals are allowed.
//
//   node tools/check/globals.mjs        (luau-analyze on PATH, as publish.yml installs it)

import { execFileSync } from 'node:child_process'
import { readdirSync, readFileSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')

const ROBLOX = new Set([
  'game', 'workspace', 'script', 'plugin', 'shared', 'Enum', 'Instance', 'Vector3', 'Vector2',
  'Vector3int16', 'Vector2int16', 'CFrame', 'Color3', 'BrickColor', 'UDim', 'UDim2', 'Rect',
  'Ray', 'Region3', 'Region3int16', 'NumberSequence', 'NumberSequenceKeypoint', 'ColorSequence',
  'ColorSequenceKeypoint', 'NumberRange', 'TweenInfo', 'DateTime', 'Random', 'Font', 'Faces',
  'Axes', 'PhysicalProperties', 'RaycastParams', 'OverlapParams', 'PathWaypoint', 'SharedTable',
  'Content', 'CatalogSearchParams', 'DockWidgetPluginGuiInfo', 'task', 'warn', 'tick', 'time',
  'wait', 'delay', 'spawn', 'elapsedTime', 'settings', 'UserSettings', 'stats', 'version',
  // `_, x = f()` assigns the throwaway global, which Roblox allows.
  '_',
])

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

const files = scripts(join(ROOT, 'src'))
let text
try {
  text = execFileSync('luau-analyze', files, { encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'pipe'] })
} catch (e) {
  // It exits non-zero whenever it finds anything (the Roblox types it can't see, mostly).
  text = `${e.stdout ?? ''}${e.stderr ?? ''}`
}

const bad = []
for (const line of text.split('\n')) {
  const unknown = line.match(/^(.*?\(\d+,\d+\)): TypeError: Unknown global '([^']+)'/)
  if (unknown && !ROBLOX.has(unknown[2])) bad.push(`${unknown[1]}: unknown global '${unknown[2]}' (used before its local line, or misspelt?)`)
  else if (/: SyntaxError: /.test(line)) bad.push(line)
}
// `function M.name(` at the top of a script where M.name was already given something.
for (const file of files) {
  const first = new Map()
  const kept = new Map()
  const source = readFileSync(file, 'utf8')
  source.split('\n').forEach((line, i) => {
    // Two `local pulled` at the top of one script, each meant for its own functions: a function under both
    // uses the second, whichever it meant (the car stopped being drawn, Studio 2026-12-28). Only names that
    // are given new values later: a constant said twice does no harm.
    const own = line.match(/^local (\w+)\b/)?.[1]
    if (own && own !== 'function') {
      if (kept.has(own) && new RegExp(`^\\s+${own} [-+*/.]*= `, 'm').test(source)) bad.push(`${file}(${i + 1}): local ${own} is already another one on line ${kept.get(own)} (rename one)`)
      if (!kept.has(own)) kept.set(own, i + 1)
    }
    // (Roblox refuses this one from a game's script, and what follows it never runs: it left a room
    // empty and dropped players out of the world, Studio 2026-12-28.)
    if (/^[^-]*\.DevCameraOcclusionMode\s*=[^=]/.test(line)) bad.push(`${file}(${i + 1}): a script may not set DevCameraOcclusionMode`)
    const fn = line.match(/^function (\w+[.:]\w+)\(/)
    const name = (fn ?? line.match(/^(\w+\.\w+) = /))?.[1].replace(':', '.')
    if (!name) return
    if (fn && first.has(name)) bad.push(`${file}(${i + 1}): ${name} is already something else on line ${first.get(name)} (rename one)`)
    if (!first.has(name)) first.set(name, i + 1)
  })
}
// A Builder function that isn't there (its file went back to an older copy: races stopped, 2026-12-29).
const builder = readFileSync(join(ROOT, 'src/shared/Models/Builder.luau'), 'utf8')
const has = new Set([...builder.matchAll(/^(?:function )?Builder[.:](\w+)/gm)].map((m) => m[1]))
for (const file of files) {
  const source = readFileSync(file, 'utf8')
  if (!/^\s*local Builder = .*Models\.Builder\b/m.test(source)) continue
  source.split('\n').forEach((line, i) => {
    for (const m of line.replace(/--.*/, '').matchAll(/\bBuilder[.:](\w+)\(/g)) if (!has.has(m[1])) bad.push(`${file}(${i + 1}): Builder.${m[1]} isn't in Models/Builder.luau`)
  })
}
for (const b of bad) console.log(b.replace(ROOT + '/', ''))
console.log(`globals: ${files.length} scripts, ${bad.length} problems`)
process.exit(bad.length ? 1 : 0)
