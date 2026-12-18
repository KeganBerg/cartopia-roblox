// Wider wheel-arch kits (Roblox only). The Box Flares and Widebody kits' arches stand only just
// past the tyre, so a front wheel turned to the game's 12 degree lock swings the trailing corner
// of its tyre out through the arch's leg, and with the Lift Kit's bigger tyres even more (Kegan,
// 2026-12-18: "the chamfer is clipping his tires", a Kestrel with Box Flares). Measured on every
// car with tools/wheelfit (steered 12 degrees, stock and lifted), the worst tyre stood 0.027 web
// units past its arch; each kit's arches now reach WIDER further out (the room other mods leave
// for them too), so every car's tyres stay inside, turned or lifted.
//
//   node tools/kitfit/apply.mjs <web repo>     (publish.yml runs it before the model build)
//
// Safe to run twice.

import { readFileSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'

export const WIDER = 0.03
const MARK = '// kitfit (Roblox only, tools/kitfit/apply.mjs)'

const EDITS = [
  // Box flares on a curved body: the faceted arches.
  ['const ax = Math.max(f.wx + 0.05, sillX(f) + 0.03) + 0.01\n', `const ax = Math.max(f.wx + 0.05, sillX(f) + 0.03) + ${0.01 + WIDER} ${MARK}\n`],
  // Box flares on a square body.
  ['const x1 = Math.max(f.wx + 0.05, f.side + 0.03) + 0.045\n', `const x1 = Math.max(f.wx + 0.05, f.side + 0.03) + ${0.045 + WIDER} ${MARK}\n`],
  // Widebody's bolt-on arches (the monster truck's and the Tusker's giant tyres need more).
  ['const ax = Math.max(f.wx + 0.055, sillX(f) + 0.035)\n', `const ax = Math.max(f.wx + 0.055, sillX(f) + 0.035) + ${WIDER} + (BIG_TYRES[f.body] ?? 0) ${MARK}\n`],
  // The room the other mods leave for the arches.
  [
    "const out = all.includes('boxflares') ? Math.max(g.wx + 0.05, sillX(g) + 0.03) + 0.045 : all.includes('widebody') ? Math.max(g.wx + 0.055, sillX(g) + 0.035) + 0.052 : 0\n",
    `const out = all.includes('boxflares') ? Math.max(g.wx + 0.05, sillX(g) + 0.03) + ${0.045 + WIDER} : all.includes('widebody') ? Math.max(g.wx + 0.055, sillX(g) + 0.035) + ${0.052 + WIDER} + (BIG_TYRES[g.body] ?? 0) : 0 ${MARK}\n`,
  ],
  // (Declared where the kits' room is worked out, above both uses.)
  ['function withRoom(', `const BIG_TYRES: Record<string, number> = { monster: 0.07, tusker: 0.01 } ${MARK}\nfunction withRoom(`],
]

export function apply(web) {
  const file = join(resolve(web), 'src/scene/CarMods.tsx')
  let s = readFileSync(file, 'utf8')
  if (s.includes(MARK)) return 0
  for (const [find, put] of EDITS) {
    if (s.split(find).length !== 2) throw new Error(`kitfit: expected one ${JSON.stringify(find.trim())} in CarMods.tsx`)
    s = s.replace(find, put)
  }
  writeFileSync(file, s)
  return EDITS.length
}

if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith('apply.mjs')) {
  const n = apply(process.argv[2] ?? 'web')
  console.log(`kitfit: ${n ? `widened the arch kits by ${WIDER}` : 'already applied'} in ${process.argv[2] ?? 'web'}`)
}
