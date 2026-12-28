// Runs one of the samplers here (dump.luau, regions.luau) and keeps what it said in build/worldmap,
// so the second run of a publish (after the uploads, for their ids) and a redraw after changing
// only the drawing don't sample the whole world again. Kept by what the samplers read: every shared
// module but the generated lists of uploaded ids.

import { execFile } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT = join(ROOT, 'build/worldmap')
const IDS = /(Art|Images|Assets|Textures|Looks|Faces)\.luau$/

let base = null
function key(script, args) {
  if (!base) {
    const h = createHash('sha1')
    const dir = join(ROOT, 'src/shared')
    for (const f of readdirSync(dir).sort()) {
      if (f.endsWith('.luau') && !IDS.test(f)) h.update(f).update(readFileSync(join(dir, f)))
    }
    base = h.digest('hex')
  }
  return createHash('sha1').update(base).update(readFileSync(join(HERE, script))).update(args.join(' ')).digest('hex').slice(0, 12)
}

export function sample(script, args) {
  mkdirSync(OUT, { recursive: true })
  const kept = join(OUT, `sample-${key(script, args)}.json`)
  if (existsSync(kept)) return Promise.resolve(readFileSync(kept, 'utf8'))
  return new Promise((done, fail) => {
    execFile('luau', [join(HERE, script), '-a', ...args], { cwd: ROOT, maxBuffer: 1 << 30 }, (err, out) => {
      if (err) return fail(err)
      writeFileSync(kept, out)
      done(out)
    })
  })
}
