// Adds the Lucky Roll's own cars (cars.mjs, drawn in geo/) to a checkout of the web game, so
// converting it (tools/transpile, tools/models, the golden data) brings them into the Roblox game
// like any other car. Run it on the web checkout before converting:
//
//   node tools/rollcars/apply.mjs <web repo>
//
// Safe to run twice: a checkout it has already changed is left as it is. It changes:
//   src/game/data.ts       the Body type, CarDef's `roll` flag and the cars in CARS (as pack cars,
//                          so no Showroom, crate, Rusty's or Car pack ever offers them)
//   src/game/classes.ts    each body's car class
//   src/scene/CarModel.tsx each body's Shape numbers, and our own fixed colours (violet, orange, signal, brass, salt, ember, scarlet, cobalt)
//   src/scene/carTrim.ts   the wheels of the cars that have their own (cars.mjs `wheels`)
//   src/scene/packCars.ts  the drawings, from src/scene/rollCars/ (copied from geo/)

import { copyFileSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { ROLL_CARS } from './cars.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// rollcars (Roblox only, tools/rollcars/apply.mjs)'

// (One with no `geo` is drawn by the workshop instead: tools/workshop/everyday.mjs.)
const DRAWN = ROLL_CARS.filter((c) => c.geo)

export function apply(web) {
  const src = join(resolve(web), 'src')
  const read = (f) => readFileSync(join(src, f), 'utf8')
  const write = (f, s) => writeFileSync(join(src, f), s)
  const must = (s, find, f) => {
    if (!s.includes(find)) throw new Error(`rollcars: can't find ${JSON.stringify(find)} in ${f}`)
  }

  // The drawings and their registry.
  const dir = join(src, 'scene/rollCars')
  mkdirSync(dir, { recursive: true })
  for (const f of readdirSync(join(HERE, 'geo'))) copyFileSync(join(HERE, 'geo', f), join(dir, f))
  write('scene/rollCars/index.ts', [
    MARK,
    "import type { Kit } from '../CarModel'",
    "import type { ExoticFit, ExoticHelpers } from '../exoticCars'",
    ...DRAWN.map((c) => `import { ${c.geo} } from './${c.body}'`),
    'export const ROLL_CARS: Record<string, (k: Kit, fit: ExoticFit, h: ExoticHelpers) => void> = {',
    ...DRAWN.map((c) => `  ${c.body}: ${c.geo},`),
    '}',
    '',
  ].join('\n'))

  let data = read('game/data.ts')
  if (!data.includes(MARK)) {
    const bodyAt = data.indexOf('export type Body =')
    if (bodyAt < 0) throw new Error("rollcars: can't find the Body type in data.ts")
    const end = data.indexOf('\n', bodyAt)
    // The union runs on over lines starting "  |": put ours after its last line.
    let at = end
    while (data.startsWith('\n  |', at)) at = data.indexOf('\n', at + 1)
    data = data.slice(0, at) + `\n  ${MARK}\n  | ${ROLL_CARS.map((c) => `'${c.body}'`).join(' | ')}` + data.slice(at)
    const packFlag = '  pack?: boolean\n'
    must(data, packFlag, 'data.ts')
    data = data.replace(packFlag, `${packFlag}  ${MARK}: only ever pulled from the Lucky Roll.\n  roll?: boolean\n  // An event's prize (roll is set too, so nothing sells it).\n  event?: boolean\n`)
    const carsAt = data.indexOf('export const CARS')
    if (carsAt < 0) throw new Error("rollcars: can't find CARS in data.ts")
    const close = data.indexOf('\n]\n', carsAt)
    if (close < 0) throw new Error("rollcars: can't find the end of CARS in data.ts")
    const rows = ROLL_CARS.map((c) => `  { id: '${c.id}', name: ${JSON.stringify(c.name)}, body: '${c.body}', price: ${c.price}, unlockLevel: ${c.unlockLevel}, pack: true, roll: true,${c.event ? ' event: true,' : ''} power: ${c.power}, grip: ${c.grip}, weight: ${c.weight}, skill: '${c.skill}', likes: ${JSON.stringify(c.likes).replaceAll('"', "'")}, colors: ${JSON.stringify(c.colors).replaceAll('"', "'")} },`)
    data = data.slice(0, close) + `\n  ${MARK}\n${rows.join('\n')}` + data.slice(close)
    write('game/data.ts', data)
  }

  let classes = read('game/classes.ts')
  if (!classes.includes(MARK)) {
    const open = 'const CLASS_OF_BODY: Partial<Record<Body, CarClassId>> = {\n'
    must(classes, open, 'classes.ts')
    const rows = ROLL_CARS.filter((c) => c.cls).map((c) => `${c.body}: '${c.cls}'`).join(', ')
    classes = classes.replace(open, `${open}  ${MARK}\n  ${rows},\n`)
    write('game/classes.ts', classes)
  }

  let model = read('scene/CarModel.tsx')
  if (!model.includes(MARK)) {
    const open = 'const SHAPES: Record<Body, Shape> = {\n'
    must(model, open, 'CarModel.tsx')
    const rows = ROLL_CARS.map((c) => `  ${c.body}: ${JSON.stringify(c.shape).replace(/"(\w+)":/g, '$1: ')},`)
    model = model.replace(open, `${open}  ${MARK}\n${rows.join('\n')}\n`)
    // Nine colours of our own for the drawings: 'violet' glows (the lab's magnets; lit, so it converts to Neon), 'orange' is
    // flat safety paint, 'signal' is Line Zero's lit green,
    // 'brass' is polished brass, metal like the wheels' rims; 'salt' the greyish white of road salt, 'ember' molten rock (lit), 'scarlet' parade cloth, 'cobalt' the blue of painted porcelain. Each goes wherever the web game lists its fixed colours.
    for (const [find, put] of [
      ["export type Part = 'paint'", "export type Part = 'violet' | 'orange' | 'signal' | 'brass' | 'salt' | 'ember' | 'scarlet' | 'cobalt' | 'paint'"],
      ['  waffle: new MeshStandardMaterial(', "  violet: new MeshStandardMaterial({ color: '#8b45ff', emissive: '#8b45ff' }),\n  orange: new MeshStandardMaterial({ color: '#ff6a1a', roughness: 0.55 }),\n  signal: new MeshStandardMaterial({ color: '#1fd873', emissive: '#1fd873' }),\n  brass: new MeshStandardMaterial({ color: '#d39b55', metalness: 0.75, roughness: 0.28 }),\n  salt: new MeshStandardMaterial({ color: '#dde1e4', roughness: 0.95 }),\n  ember: new MeshStandardMaterial({ color: '#ff5a14', emissive: '#ff5a14' }),\n  scarlet: new MeshStandardMaterial({ color: '#c4152b', roughness: 0.7 }),\n  cobalt: new MeshStandardMaterial({ color: '#1f4fb8', roughness: 0.4 }),\n  waffle: new MeshStandardMaterial("],
['{shared.map((k) => <mesh key={k} geometry={p[k]} material={MAT[k]} />)}', "{shared.map((k) => <mesh key={k} geometry={p[k]} material={MAT[k]} />)}\n        {(['violet', 'orange', 'signal', 'brass', 'salt', 'ember', 'scarlet', 'cobalt'] as const).map((k) => p[k] && <mesh key={k} geometry={p[k]} material={MAT[k]} />)}"],
      ['waffle: finishOf(MAT.waffle),', 'waffle: finishOf(MAT.waffle), violet: finishOf(MAT.violet), orange: finishOf(MAT.orange), signal: finishOf(MAT.signal), brass: finishOf(MAT.brass), salt: finishOf(MAT.salt), ember: finishOf(MAT.ember), scarlet: finishOf(MAT.scarlet), cobalt: finishOf(MAT.cobalt),'],
      // A car whose own rims are lit violet (CarStyle.glow), until its player fits or paints others.
      [": matOf('rim', look.rimColor ?? '#d5d9de', 0.75, 0.28)\n  return (", ": look.glow ? MAT.violet : matOf('rim', look.rimColor ?? '#d5d9de', 0.75, 0.28)\n  return ("],
    ]) {
      must(model, find, 'CarModel.tsx')
      model = model.replace(find, put)
    }
    write('scene/CarModel.tsx', model)
  }

  let trim = read('scene/carTrim.ts')
  if (!trim.includes(MARK)) {
    const open = 'const STYLES: Record<string, CarStyle> = {\n'
    must(trim, open, 'carTrim.ts')
    must(trim, 'ww?: boolean }', 'carTrim.ts')
    const rows = ROLL_CARS.filter((c) => c.wheels).map((c) => `  ${c.id}: ${JSON.stringify(c.wheels)},`)
    trim = trim.replace(open, `${open}  ${MARK}\n${rows.join('\n')}\n`).replace('ww?: boolean }', 'ww?: boolean; glow?: boolean }')
    write('scene/carTrim.ts', trim)
  }

  let pack = read('scene/packCars.ts')
  if (!pack.includes(MARK)) {
    must(pack, 'export const PACK_CARS', 'packCars.ts')
    pack += `\n${MARK}\nimport { ROLL_CARS } from './rollCars'\nObject.assign(PACK_CARS, ROLL_CARS)\n`
    write('scene/packCars.ts', pack)
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) {
    console.error('usage: node tools/rollcars/apply.mjs <web repo>')
    process.exit(1)
  }
  apply(process.argv[2])
  console.log(`rollcars: ${ROLL_CARS.length} Lucky Roll cars added to ${process.argv[2]}`)
}
