// node tools/carlooks/apply.mjs <web repo>: writes tools/carlooks/looks.mjs over the web
// checkout's MODEL_SHAPE (src/scene/carLooks.ts) before the models are converted. Roblox only.
import { readFileSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { LOOKS } from './looks.mjs'

const MARK = '// carlooks (Roblox only, tools/carlooks/apply.mjs)'

export function apply(web) {
  const file = join(web, 'src/scene/carLooks.ts')
  let src = readFileSync(file, 'utf8')
  if (src.includes(MARK)) return
  if (!src.includes('export const MODEL_SHAPE')) throw new Error("carlooks: can't find MODEL_SHAPE in carLooks.ts")
  src += `\n${MARK}\nObject.assign(MODEL_SHAPE, ${JSON.stringify(LOOKS, null, 2)} as Record<string, Own>)\n`
  writeFileSync(file, src)
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) {
    console.error('usage: node tools/carlooks/apply.mjs <web repo>')
    process.exit(1)
  }
  apply(process.argv[2])
  console.log(`carlooks: ${Object.keys(LOOKS).length} cars reshaped in ${process.argv[2]}`)
}
