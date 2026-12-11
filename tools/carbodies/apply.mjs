// Gives the web game's everyday cars (the ones drawn from the shared box bodies in CarModel.tsx)
// a lofted body of their own, drawn in geo/, so no two cars read as one box in two colours.
// Roblox only: run it on the web checkout before converting, like tools/rollcars/apply.mjs:
//
//   node tools/carbodies/apply.mjs <web repo>
//
// Safe to run twice. It changes:
//   src/scene/carBodies/   the drawings (copied from geo/) and their index (model id -> drawing)
//   src/scene/CarModel.tsx a model with its own drawing on its own body is drawn from it, the way
//                          exotics and pack cars are; every other car is drawn as before
//   src/scene/carLooks.ts  each redrawn car's proportions (where its bolt-on mods and hats sit),
//                          from geo/<file>.ts `export const SHAPE`
//   carFrame (CarModel)    where bolt-on mods meet a redrawn car (its floor, sides, ends, hood,
//                          deck and roof), measured off the drawing into frames.json by measure.mjs
// Car ids, bodies, sizes and wheels stay as they are, so stats, prices, traffic and saves don't change.

import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { BODIES } from './cars.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// carbodies (Roblox only, tools/carbodies/apply.mjs)'

export function apply(web) {
  const src = join(resolve(web), 'src')
  const read = (f) => readFileSync(join(src, f), 'utf8')
  const write = (f, s) => writeFileSync(join(src, f), s)

  const hasHint = (file) => /^export const FRAME\b/m.test(readFileSync(join(HERE, 'geo', `${file}.ts`), 'utf8'))
  const framesFile = join(HERE, 'frames.json')
  const frames = existsSync(framesFile) ? JSON.parse(readFileSync(framesFile, 'utf8')) : {}
  const dir = join(src, 'scene/carBodies')
  mkdirSync(dir, { recursive: true })
  for (const f of readdirSync(join(HERE, 'geo'))) copyFileSync(join(HERE, 'geo', f), join(dir, f))
  write('scene/carBodies/index.ts', [
    MARK,
    "import type { Body } from '../../game/data'",
    "import type { Kit, ModFrame, Shape } from '../CarModel'",
    "import type { ExoticFit, ExoticHelpers } from '../exoticCars'",
    ...BODIES.map((c) => `import * as ${c.id}_ from './${c.file}'`),
    'type Own = { body: Body; geo: (k: Kit, fit: ExoticFit, h: ExoticHelpers) => void; shape: Partial<Shape>; frame?: Partial<ModFrame> & { noCanards?: number; cowlZ?: number }; hint?: Partial<ModFrame> & { noCanards?: number; cowlZ?: number } }',
    'export const MODEL_BODIES: Record<string, Own> = {',
    ...BODIES.map((c) => `  ${c.id}: { body: '${c.body}', geo: ${c.id}_.geo, shape: ${c.id}_.SHAPE${hasHint(c.file) ? `, hint: ${c.id}_.FRAME` : ''}${frames[c.id] ? `, frame: ${JSON.stringify(frames[c.id])}` : ''} },`),
    '}',
    '',
  ].join('\n'))

  let model = read('scene/CarModel.tsx')
  if (!model.includes(MARK)) {
    const find = '  const exotic = EXOTIC[body] ?? ODDBALL[body] ?? RESTO[body] ?? PACK_CARS[body]\n'
    if (!model.includes(find)) throw new Error("carbodies: can't find where CarModel.tsx picks an exotic's drawing")
    model = model.replace(find, `  ${MARK}\n  const own = model && MODEL_BODIES[model]?.body === body && MODEL_SHAPE[model]?.body === body ? MODEL_BODIES[model].geo : undefined\n  const exotic = own ?? EXOTIC[body] ?? ODDBALL[body] ?? RESTO[body] ?? PACK_CARS[body]\n`)
    const frameAt = 'export function carFrame(body: Body, model?: string): ModFrame {\n'
    if (!model.includes(frameAt)) throw new Error("carbodies: can't find carFrame in CarModel.tsx")
    model = model.replace(frameAt, `${MARK}\nexport function carFrame(body: Body, model?: string): ModFrame {\n  const own = model ? MODEL_BODIES[model] : undefined\n  const f = baseFrame(body, model)\n  return own?.frame && own.body === body && MODEL_SHAPE[model!]?.body === body ? { ...f, ...own.frame, ...own.hint } : f\n}\nexport function baseFrame(body: Body, model?: string): ModFrame {\n`)
    model = model.replace("import { MODEL_SHAPE } from './carLooks'\n", `import { MODEL_SHAPE } from './carLooks'\nimport { MODEL_BODIES } from './carBodies' ${MARK}\n`)
    write('scene/CarModel.tsx', model)
  }

  // A nose too low to hold canards on its corners (the low wedges) opts out of them with
  // `noCanards` in its FRAME, as round noses do.
  let mods = read('scene/CarMods.tsx')
  if (!mods.includes(MARK)) {
    const at = 'if (!ROUND_NOSE.includes(f.body))'
    if (mods.split(at).length !== 3) throw new Error("carbodies: can't find the canards in CarMods.tsx")
    mods = mods.replaceAll(at, 'if (!ROUND_NOSE.includes(f.body) && !(f as { noCanards?: number }).noCanards)')
    // A drawing can say where its windshield's foot is (`cowlZ`), where the web works it out
    // from the hood's middle (a bus's short ledge of a hood is nowhere near len * 0.4).
    const cowl = '2 * f.hoodZ - f.len * 0.4'
    if (!mods.includes(cowl)) throw new Error("carbodies: can't find the windshield's foot in CarMods.tsx")
    mods = mods.replaceAll(cowl, `((f as { cowlZ?: number }).cowlZ ?? ${cowl})`) + `\n${MARK}\n`
    write('scene/CarMods.tsx', mods)
  }

  let looks = read('scene/carLooks.ts')
  if (!looks.includes(MARK)) {
    looks += `\n${MARK}\nimport { MODEL_BODIES } from './carBodies'\nfor (const [id, o] of Object.entries(MODEL_BODIES)) MODEL_SHAPE[id] = { body: o.body, shape: { ...(MODEL_SHAPE[id]?.body === o.body ? MODEL_SHAPE[id].shape : {}), ...o.shape } }\n`
    write('scene/carLooks.ts', looks)
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) {
    console.error('usage: node tools/carbodies/apply.mjs <web repo>')
    process.exit(1)
  }
  apply(process.argv[2])
  console.log(`carbodies: ${BODIES.length} cars redrawn in ${process.argv[2]}`)
}
