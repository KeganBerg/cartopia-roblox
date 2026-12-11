// Re-measures where mods meet each redrawn car and writes frames.json (see measure.test.ts).
// Run after changing a drawing in geo/, on a web checkout (needs its node_modules):
//
//   node tools/carbodies/measure.mjs <web repo>
import { execFileSync } from 'node:child_process'
import { copyFileSync, rmSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { apply } from './apply.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const web = resolve(process.argv[2] ?? '')
if (!process.argv[2]) {
  console.error('usage: node tools/carbodies/measure.mjs <web repo>')
  process.exit(1)
}
apply(web)
const test = join(web, 'src/scene/carBodiesMeasure.test.ts')
copyFileSync(join(HERE, 'measure.test.ts'), test)
try {
  execFileSync('npx', ['vitest', 'run', 'src/scene/carBodiesMeasure.test.ts'], { cwd: web, stdio: 'inherit', env: { ...process.env, FRAMES_OUT: join(HERE, 'frames.json') } })
} finally {
  rmSync(test, { force: true })
}
console.log('carbodies: wrote frames.json')
