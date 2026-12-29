// Adds Sparkplug Customs' base cars (cars.mjs) to a checkout of the web game, so converting it
// draws them (and their mods, panels and trims) like any other car. They stay out of CARS: no
// shop, roll, crate or list ever offers one (src/shared/CustomCars.luau makes each player's build
// a car of its own). Run it on the web checkout before converting:
//
//   node tools/workshop/apply.mjs <web repo>
//
// Safe to run twice. It changes:
//   src/scene/carLooks.ts     each base car's MODEL_SHAPE (its roof, a clean back)
//   src/scene/workshopKit.ts  (new) the fronts, backs, hoods and two-tones, for tools/models/export.test.tsx
//   src/scene/workshopGeo.ts  (new) the lofted bodies (geo/workshop.ts, with workshopParts.ts and
//                             workshopHotrod.ts beside it), and CarModel.tsx draws
//                             each base car with its own (by model) instead of the box body
//   src/scene/workshopRares.ts (new) the showroom's rare cars redrawn on those bodies (rares.mjs,
//                             geo/rares.ts): their old MODEL_SHAPE rows make way for new ones
//   src/scene/workshopEveryday.ts (new) every car that had the plain box body, drawn the same way
//                             (everyday.mjs, geo/everyday.ts)
//   src/scene/workshopSeat.ts (new) and CarMods.tsx: hood mods lie on those bodies' falling hoods
// (after tools/rollcars/apply.mjs: the bodies use its drawing helpers, src/scene/rollCars/kit.ts)

import { copyFileSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { BACKS, FRONTS, HOODS, TONES, WORKSHOP_CARS } from './cars.mjs'
import { RARE_CARS } from './rares.mjs'
import { EVERYDAY_CARS } from './everyday.mjs'

const MARK = '// workshop (Roblox only, tools/workshop/apply.mjs)'
const HERE = dirname(fileURLToPath(import.meta.url))

// Each body's paint as it's drawn for the conversion (a build is painted like any car).
const COLORS = {
  hatch: ['#ff7a1a', '#1e88e5', '#fafafa'],
  pickup: ['#e53935', '#2e7d32', '#212121'],
  coupe: ['#00b8d4', '#ff3d71', '#fafafa'],
  roadster: ['#2e7d32', '#c62828', '#f5f5f5'],
  muscle: ['#7b2ff7', '#ffb300', '#212121'],
  rally: ['#1565c0', '#fdd835', '#fafafa'],
  wedge: ['#ffd600', '#d50000', '#212121'],
  super: ['#fafafa', '#00e5ff', '#ffd600'],
  van: ['#00b8a9', '#ff8f00', '#fafafa'],
  offroad: ['#c0a050', '#2e7d32', '#e53935'],
  hotrod: ['#d50000', '#ff6d00', '#212121'],
}

const lit = (o) => JSON.stringify(o).replace(/"(\w+)":/g, '$1: ').replaceAll('"', "'")

export function apply(web) {
  const src = join(resolve(web), 'src')
  const read = (f) => readFileSync(join(src, f), 'utf8')
  const write = (f, s) => writeFileSync(join(src, f), s)

  let looks = read('scene/carLooks.ts')
  if (!looks.includes(MARK)) {
    const open = 'export const MODEL_SHAPE: Record<string, Own> = {\n'
    if (!looks.includes(open)) throw new Error("workshop: can't find MODEL_SHAPE in carLooks.ts")
    // (A rare car's own row, if it has one, goes: its new proportions stand in its place.)
    for (const c of [...RARE_CARS, ...EVERYDAY_CARS]) looks = looks.replace(new RegExp(`^  ${c.id}: \\{ body: '\\w+', shape: \\{.*\\n`, 'm'), '')
    const rows = [...WORKSHOP_CARS, ...RARE_CARS, ...EVERYDAY_CARS].map((c) => `  ${c.id}: { body: '${c.body}', shape: ${lit(c.shape)} },`)
    looks = looks.replace(open, `${open}  ${MARK}\n${rows.join('\n')}\n`)
    write('scene/carLooks.ts', looks)
  }

  for (const [from, to] of [['workshop', 'workshopGeo'], ['workshopParts', 'workshopParts'], ['workshopHotrod', 'workshopHotrod'], ['rares', 'workshopRares'], ['everyday', 'workshopEveryday'], ['workshopSeat', 'workshopSeat']]) copyFileSync(join(HERE, 'geo', `${from}.ts`), join(src, `scene/${to}.ts`))
  let model = read('scene/CarModel.tsx')
  if (!model.includes(MARK)) {
    const find = 'const exotic = EXOTIC[body] ?? ODDBALL[body] ?? RESTO[body] ?? PACK_CARS[body]'
    if (!model.includes(find)) throw new Error("workshop: can't find the exotic lookup in CarModel.tsx")
    model = model.replace(find, `${MARK}\n  const exotic = (model ? WORKSHOP_GEO[model] : undefined) ?? EXOTIC[body] ?? ODDBALL[body] ?? RESTO[body] ?? PACK_CARS[body]`)
    const rows = [...WORKSHOP_CARS.map((c) => `  ${c.id}: workshopGeo('${c.id}', '${c.key}'),`), ...RARE_CARS.map((c) => `  ${c.id}: rareGeo('${c.id}'),`), ...EVERYDAY_CARS.map((c) => `  ${c.id}: everydayGeo('${c.id}', '${c.key}', '${c.base}', ${JSON.stringify(c.style ?? {})}),`)]
    // A garage wing stands on the tail, where these cars always wore it, however far back the glass runs.
    const roof = 'const spoilerOnRoof = (s: Shape) => !s.open &&'
    if (!model.includes(roof)) throw new Error("workshop: can't find spoilerOnRoof in CarModel.tsx")
    model = model.replace(roof, 'const spoilerOnRoof = (s: Shape) => !(s as { tailWing?: boolean }).tailWing && !s.open &&')
    model += `\n${MARK}\nimport { workshopGeo } from './workshopGeo'\nimport { rareGeo } from './workshopRares'\nimport { everydayGeo } from './workshopEveryday'\nconst WORKSHOP_GEO: Record<string, ReturnType<typeof workshopGeo>> = {\n${rows.join('\n')}\n}\n`
    write('scene/CarModel.tsx', model)
  }

  let mods = read('scene/CarMods.tsx')
  if (!mods.includes(MARK)) {
    const own = '    const own = modParts(f, id)\n'
    if (!mods.includes(own)) throw new Error("workshop: can't find modGeo's parts in CarMods.tsx")
    mods = mods.replace(own, `${own}    seatMods(model, id, modDef(id)?.slot, f.hoodTop, own) ${MARK}\n`)
    mods += `\n${MARK}\nimport { seatMods } from './workshopSeat'\n`
    write('scene/CarMods.tsx', mods)
  }

  write('scene/workshopKit.ts', [
    MARK,
    '// Sparkplug Customs: each base car with its fronts, backs, hoods and two-tones (shape flags over its own shape).',
    `export const WORKSHOP_FRONTS: Record<string, Record<string, unknown>> = ${lit(FRONTS)}`,
    `export const WORKSHOP_BACKS: Record<string, Record<string, unknown>> = ${lit(BACKS)}`,
    `export const WORKSHOP_HOODS: Record<string, Record<string, unknown>> = ${lit(HOODS)}`,
    `export const WORKSHOP_TONES: Record<string, Record<string, unknown>> = ${lit(TONES)}`,
    `export const WORKSHOP_CARS: { id: string; body: string; colors: string[]; shape: Record<string, unknown>; fronts: string[]; backs: string[]; hoods: string[]; bonnet: string; tones: string[] }[] = ${lit(WORKSHOP_CARS.map((c) => ({ id: c.id, body: c.body, colors: COLORS[c.key], shape: c.shape, fronts: c.fronts, backs: c.backs, hoods: c.hoods, bonnet: c.bonnet, tones: c.tones })))}`,
    '',
  ].join('\n'))
}

if (process.argv[1] && resolve(process.argv[1]) === resolve(new URL(import.meta.url).pathname)) {
  const web = process.argv[2]
  if (!web) throw new Error('usage: node tools/workshop/apply.mjs <web repo>')
  apply(web)
}
