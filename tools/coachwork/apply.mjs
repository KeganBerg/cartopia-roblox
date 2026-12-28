// Puts every car's wheels inside its body, and gives the everyday cars real bodies, in a checkout of
// the web game before it is converted (Roblox only; the web game keeps its own cars). Run it last of
// the tools that change cars (rollcars, workshop, servicecars, interiors, kitfit):
//
//   node tools/coachwork/apply.mjs <web repo>
//
// Safe to run twice.
import { copyFileSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// coachwork (Roblox only, tools/coachwork/apply.mjs)'

export function apply(web) {
  const src = join(resolve(web), 'src')
  for (const f of readdirSync(join(HERE, 'geo'))) copyFileSync(join(HERE, 'geo', f), join(src, 'scene', f))
  const file = join(src, 'scene/CarModel.tsx')
  let s = readFileSync(file, 'utf8')
  if (s.includes(MARK)) return
  const swap = (find, to, all = false) => {
    if (!s.includes(find)) throw new Error(`coachwork: can't find ${JSON.stringify(find)} in CarModel.tsx`)
    s = all ? s.replaceAll(find, to) : s.replace(find, to)
  }
  swap("import { MODEL_SHAPE } from './carLooks'\n", `import { MODEL_SHAPE } from './carLooks'\n${MARK}\nimport { COACH } from './coach'\nimport { coachCar } from './coachCars'\nimport { extras } from './extras'\n`)
  swap('  brakes(k, tx, wz, s.wheel, 0.16)\n', "  extras(k, 'monoposto')\n  brakes(k, tx, wz, s.wheel, 0.16)\n")
  // Before a car's cabin is furnished: its wheels go into its body, and the brakes with them.
  swap('function furnished(k: Kit, id: string) {\n', `function furnished(k: Kit, id: string, s?: Shape) {\n  if (s && !s.tracks) {\n    const c = coachCar(k as never, id, { wz: s.len * 0.33, r: s.wheel, tyre: s.tyre ?? (s.track ? 0.16 : 0.14) }) ${MARK}\n    if (c) for (const n of [0, 1]) brakesAt(k, c.track[n], c.wz[n], c.r, c.tyre)\n  }\n`)
  swap('furnished(k, model ?? body)', 'furnished(k, model ?? body, s)', true)
  swap('// Stock parts that a fitted mod replaces are left out of the merged body.\n', `${MARK}: the brakes of one axle.\nfunction brakesAt(k: Kit, x: number, z: number, r: number, w: number) {\n  for (const sd of [-1, 1]) {\n    const b = brakeGeo(r, w, sd)\n    k.add('dash', b.rotor, [sd * x, r, z])\n    k.add('caliper', b.caliper, [sd * x, r, z])\n  }\n}\n\n// Stock parts that a fitted mod replaces are left out of the merged body.\n`)
  // (As it stands without mods first: that's where its wheels go.)
  swap("  if (body === 'formula') return formulaGeo(key, fit)\n", "  if (body === 'formula') return formulaGeo(key, fit)\n  if (!COACH[model ?? body] && Object.keys(fit).length) carGeo(body, {}, model)\n")
  swap('function carGeo(', 'export function carGeo(')
  // Its wheels, where they ended up.
  swap('  const wr = s.wheel * tyre\n', `  const own = COACH[model ?? body] ${MARK}\n  const wheel = own?.r ?? s.wheel\n  const wr = wheel * tyre\n`)
  swap('const ww = (s.tyre ?? (s.track ? 0.16 : 0.14)) * tyre', 'const ww = (own?.tyre ?? s.tyre ?? (s.track ? 0.16 : 0.14)) * tyre')
  swap('-(s.wheel * (1 - tyre) + 0.004', '-(wheel * (1 - tyre) + 0.004')
  swap('const rise = drop + wr - s.wheel\n', 'const rise = drop + wr - wheel\n')
  swap('at={[[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]}', 'at={own ? own.wz.flatMap((z, n) => [[-own.track[n], z], [own.track[n], z]]) : [[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]}')
  writeFileSync(file, s)
  // The garage's parts follow them.
  const mods = join(src, 'scene/CarMods.tsx')
  s = readFileSync(mods, 'utf8').replaceAll('withRoom(carFrame(body, model), all)', 'withRoom(seen(body, model), all)')
  if (!s.includes('seen(body, model)')) throw new Error("coachwork: can't find the mods' frame in CarMods.tsx")
  s += `\n${MARK}\nimport { carGeo } from './CarModel'\nimport { coached } from './coach'\nimport { isBike } from '../game/data'\nfunction seen(body: Body, model?: string) {\n  if (!isBike(body)) carGeo(body, {}, model)\n  return coached(carFrame(body, model), model ?? body)\n}\n`
  writeFileSync(mods, s)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const web = process.argv[2]
  if (!web) throw new Error('usage: node tools/coachwork/apply.mjs <web repo>')
  apply(web)
  console.log(`coachwork: every car's wheels are inside its body in ${web}`)
}
