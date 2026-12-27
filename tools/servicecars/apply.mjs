// Adds the city's service vehicles (cars.mjs, drawn in geo/) to a checkout of the web game, after
// tools/rollcars/apply.mjs (their drawings use its kit), so tools/models/export.test.tsx can
// export them. They are NOT cars in the game's CARS: nobody owns, buys or rolls them. It changes:
//   src/scene/CarModel.tsx  each body's Shape numbers (wheels), and RIDERLESS: motorbikes drawn
//                           without their rider (the city's motorcyclists, "bike:<id>")
//   src/scene/carTrim.ts    the wheels of those with a style of their own (and white tyre bands)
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
import { ROLL_CARS } from '../rollcars/cars.mjs'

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
  // (shape: where the four wheels stand, for the exporter's list of each one's wheel pieces.)
  const list = SERVICE_CARS.map(({ id, body, paint, stripe, shape }) => ({ id, body, paint, stripe, shape: { len: shape.len, wid: shape.wid, wheel: shape.wheel } }))
  write('scene/serviceCars/index.ts', [
    MARK,
    "import type { Kit } from '../CarModel'",
    "import type { ExoticFit, ExoticHelpers } from '../exoticCars'",
    ...SERVICE_CARS.map((c) => `import { ${c.geo} } from './${c.file}'`),
    'export const SERVICE_CARS: Record<string, (k: Kit, fit: ExoticFit, h: ExoticHelpers) => void> = {',
    ...SERVICE_CARS.map((c) => `  ${c.body}: ${c.geo},`),
    '}',
    `export const SERVICE_LIST: { id: string; body: string; paint: string; stripe: string; shape: { len: number; wid: number; wheel: number } }[] = ${JSON.stringify(list)}`,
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

  // The wheels and seats of the ones that ask for their own (whitewalls on 1955's cars).
  let trim = read('scene/carTrim.ts')
  if (!trim.includes(MARK)) {
    const open = 'const STYLES: Record<string, CarStyle> = {\n'
    must(trim, open, 'carTrim.ts')
    const rows = [
      ...SERVICE_CARS.filter((c) => c.wheels).map((c) => `  'svc:${c.id}': ${JSON.stringify(c.wheels)},`),
      ...ROLL_CARS.filter((c) => c.wheels).map((c) => `  ${c.id}: ${JSON.stringify(c.wheels)},`),
    ]
    trim = trim.replace(open, `${open}  ${MARK}\n${rows.join('\n')}\n`)
    // band: a white band on each tyre's outer wall, in its own colour (the web game's own `ww` is
    // only a ridge in the black tyre).
    const type = 'export type CarStyle = { '
    must(trim, type, 'carTrim.ts')
    trim = trim.replace(type, `${type}band?: boolean; `)
    write('scene/carTrim.ts', trim)
  }
  const BANDS = '// servicecars white tyre bands (Roblox only, tools/servicecars/apply.mjs)'
  model = read('scene/CarModel.tsx')
  if (!model.includes(BANDS)) {
    const mesh = '            <mesh geometry={geo.rims[x < 0 ? 0 : 1]} material={rim} />\n'
    must(model, mesh, 'CarModel.tsx')
    model = `${BANDS}\nimport { tyreBand } from './serviceCars/svckit'\n${model}`
      .replace(mesh, `${mesh}            {look.band && <mesh geometry={tyreBand(r, w, x < 0 ? -1 : 1)} material={MAT.cream} />}\n`)
    write('scene/CarModel.tsx', model)
  }

  // The city's motorcyclists ride as separate figures (client/WorldLife), so their bikes come
  // without the rider drawn on: RIDERLESS.on, set while the exporter draws "bike:<id>".
  const BIKES = '// servicecars riderless bikes (Roblox only, tools/servicecars/apply.mjs)'
  model = read('scene/CarModel.tsx')
  if (!model.includes(BIKES)) {
    const fn = 'function bikeGeo(body: BikeBody, fit: Partial<Record<ModSlot, string>>, model?: string): CarGeo {\n'
    const key = "  const key = `${body}|${model ?? ''}|${fit.exhaust ? 1 : 0}`\n"
    const rider = '  // Rider: helmet in the bike\'s paint'
    const end = '  trimBike(k, model, { r, wz: b.wz, head: b.head, seat: b.seat })\n'
    for (const f of [fn, key, rider, end]) must(model, f, 'CarModel.tsx')
    model = model
      .replace(fn, `${BIKES}\nexport const RIDERLESS = { on: false }\n${fn}`)
      .replace(key, "  const key = `${body}|${model ?? ''}|${fit.exhaust ? 1 : 0}${RIDERLESS.on ? '|riderless' : ''}`\n")
      .replace(rider, `  if (!RIDERLESS.on) {\n${rider}`)
      .replace(end, `  }\n${end}`)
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
