// Adds the city's service vehicles (cars.mjs, drawn in geo/) to a checkout of the web game, after
// tools/rollcars/apply.mjs (their drawings use its kit), so tools/models/export.test.tsx can
// export them. They are NOT cars in the game's CARS: nobody owns, buys or rolls them. It changes:
//   src/scene/CarModel.tsx  each body's Shape numbers (wheels)
//   src/scene/packCars.ts   the drawings, from src/scene/serviceCars/ (copied from geo/)
// and writes src/scene/serviceCars/index.ts, whose SERVICE_LIST the exporter reads.
//
//   node tools/servicecars/apply.mjs <web repo>
//
// Safe to run twice.

import { copyFileSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { SERVICE_CARS } from './cars.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// servicecars (Roblox only, tools/servicecars/apply.mjs)'

export function apply(web) {
  const src = join(resolve(web), 'src')
  const read = (f) => readFileSync(join(src, f), 'utf8')
  const write = (f, s) => writeFileSync(join(src, f), s)
  const must = (s, find, f) => {
    if (!s.includes(find)) throw new Error(`servicecars: can't find ${JSON.stringify(find)} in ${f}`)
  }

  const dir = join(src, 'scene/serviceCars')
  mkdirSync(dir, { recursive: true })
  for (const f of readdirSync(join(HERE, 'geo'))) copyFileSync(join(HERE, 'geo', f), join(dir, f))
  const list = SERVICE_CARS.map(({ id, body, paint, stripe }) => ({ id, body, paint, stripe }))
  write('scene/serviceCars/index.ts', [
    MARK,
    "import type { Kit } from '../CarModel'",
    "import type { ExoticFit, ExoticHelpers } from '../exoticCars'",
    ...SERVICE_CARS.map((c) => `import { ${c.geo} } from './${c.file}'`),
    'export const SERVICE_CARS: Record<string, (k: Kit, fit: ExoticFit, h: ExoticHelpers) => void> = {',
    ...SERVICE_CARS.map((c) => `  ${c.body}: ${c.geo},`),
    '}',
    `export const SERVICE_LIST: { id: string; body: string; paint: string; stripe: string }[] = ${JSON.stringify(list)}`,
    '',
  ].join('\n'))

  let model = read('scene/CarModel.tsx')
  if (!model.includes(MARK)) {
    const open = 'const SHAPES: Record<Body, Shape> = {\n'
    must(model, open, 'CarModel.tsx')
    const rows = SERVICE_CARS.map((c) => `  ${c.body}: ${JSON.stringify(c.shape).replace(/"(\w+)":/g, '$1: ')},`)
    model = model.replace(open, `${open}  ${MARK}\n${rows.join('\n')}\n`)
    write('scene/CarModel.tsx', model)
  }

  let pack = read('scene/packCars.ts')
  if (!pack.includes(MARK)) {
    must(pack, 'export const PACK_CARS', 'packCars.ts')
    pack += `\n${MARK}\nimport { SERVICE_CARS } from './serviceCars'\nObject.assign(PACK_CARS, SERVICE_CARS)\n`
    write('scene/packCars.ts', pack)
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) {
    console.error('usage: node tools/servicecars/apply.mjs <web repo>')
    process.exit(1)
  }
  apply(process.argv[2])
  console.log(`servicecars: ${SERVICE_CARS.length} service vehicles added to ${process.argv[2]}`)
}
