// Draws every car with its front wheels turned, for checking tyres against arches and fenders
// (Kegan, 2026-12-14: tyres poking through the Grandview Stretch's fenders at full lock).
//
//   node tools/rollcars/apply.mjs <web>            (once: the Lucky Roll cars too)
//   WF_ANGLES=0,0.209 [WF_CARS=a,b] [WF_MODS=lifted] [WF_PAINT=#e0e0e0] [WF_OUT=dir] \
//     node tools/wheelfit/dump.mjs <web>
//   node tools/wheelfit/shot.mjs "<dir>/stretch@0.json,<dir>/stretch@0.209.json" wheel out.png "&cols=2"
//
// The test is export.test.tsx's mocks and fake canvas (everything above its `it`) plus body.tsx,
// so the cars are drawn exactly as the Roblox conversion draws them.
import { execFileSync } from 'node:child_process'
import { readFileSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const web = resolve(process.argv[2] ?? 'web')
const exp = readFileSync(join(HERE, '../models/export.test.tsx'), 'utf8')
const cut = exp.indexOf('\nit(')
if (cut < 0) throw new Error("wheelfit: can't find export.test.tsx's `it`")
const test = join(web, 'src/__wheelfit__.test.tsx')
writeFileSync(test, exp.slice(0, cut) + '\n' + readFileSync(join(HERE, 'body.tsx'), 'utf8'))
try {
  execFileSync('npx', ['vitest', 'run', 'src/__wheelfit__.test.tsx'], { cwd: web, stdio: 'inherit' })
} finally {
  rmSync(test, { force: true })
}
