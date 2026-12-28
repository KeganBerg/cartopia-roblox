// Five landmark businesses for the late game (Roblox only; Kegan, 2026-12-28), one every few levels
// from 35 to 50 where the web game's shop runs out at 32: Grand Hotel (35), Aquarium (39),
// Planetarium (43), Symphony Hall (47) and Space Center (50, one per town). Adds them to the web
// game before it is converted, as the other Roblox-only pieces are: the shop rows (game/data.ts), what
// they grow into (growth.ts), closing hours, crew help and icons, and their models
// (GrandBuildings.tsx, copied to src/scene).
//
//   node tools/townbuildings/apply.mjs <web repo>   (publish.yml runs it before the conversion)
//
// Safe to run twice. Fails loudly when the web game has moved on from the lines it hooks into.

import { copyFileSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// townbuildings (Roblox only, tools/townbuildings/apply.mjs)'

const ROWS = `  ${MARK}
  { id: 'grandhotel', name: 'Goldleaf Grand Hotel', kind: 'business', w: 2, h: 2, price: 320000, unlockLevel: 35, jobSeconds: 3600, fuelCost: 16, payout: 11600, xp: 740, color: '#efe6d5', roof: '#4f8d7f', sign: 'GRAND HOTEL' },
  { id: 'aquarium', name: 'Blue Reef Aquarium', kind: 'business', w: 3, h: 2, price: 420000, unlockLevel: 39, jobSeconds: 3600, fuelCost: 16, payout: 12300, xp: 780, color: '#f2f7f9', roof: '#1f8fb5', sign: 'AQUARIUM' },
  { id: 'planetarium', name: 'Starfall Planetarium', kind: 'business', w: 2, h: 2, price: 540000, unlockLevel: 43, jobSeconds: 3600, fuelCost: 16, payout: 13000, xp: 820, color: '#efe6d5', roof: '#27307a', sign: 'PLANETARIUM' },
  { id: 'symphony', name: 'Crescendo Symphony Hall', kind: 'business', w: 3, h: 2, price: 680000, unlockLevel: 47, jobSeconds: 3600, fuelCost: 16, payout: 13800, xp: 860, color: '#efe6d5', roof: '#8e1b2d', sign: 'SYMPHONY HALL' },
  { id: 'spacecenter', name: 'Launchpoint Space Center', kind: 'business', w: 3, h: 3, price: 850000, unlockLevel: 50, unique: true, jobSeconds: 3600, fuelCost: 16, payout: 15000, xp: 950, color: '#f6f8fa', roof: '#1c4fa0', sign: 'SPACE CENTER' },
`

const GROWTH = `  ${MARK}
  grandhotel: ['Goldleaf Resort', 'Goldleaf Palace'],
  aquarium: ['Blue Reef Ocean Park', 'Blue Reef Sea Kingdom'],
  planetarium: ['Starfall Observatory', 'Starfall Galaxy Dome'],
  symphony: ['Crescendo Concert Hall', 'Crescendo Opera House'],
  spacecenter: ['Launchpoint Spaceport', 'Launchpoint Deep Space Base'],
`

// file, text to find (once), what goes there
const EDITS = [
  ['src/game/data.ts', /(  \{ id: 'university',[^\n]*\n)/, (all) => all + ROWS],
  ['src/game/growth.ts', /(  haunted: \['Haunted Mansion', 'Haunted Castle'\],\n)/, (all) => all + GROWTH],
  ['src/game/hours.ts', /(  school: 'school', highschool: 'school', university: 'school',\n)/, (all) => `${all}  aquarium: 'shop', planetarium: 'late', symphony: 'late', ${MARK}\n`],
  ['src/game/help.ts', /(  \[\/school\|academy\|university\/, [^\n]*\n)/, (all) => `${all}  [/aquarium/, '🐠', 'fed the fish'], ${MARK}\n  [/planetarium/, '🔭', 'polished the telescope'],\n  [/symphony/, '🎻', 'tuned the violins'],\n  [/spacecenter/, '🚀', 'checked the rocket'],\n`],
  ['src/ui/buildingIcons.ts', /(  minigolf: '⛳',)/, (all) => `  grandhotel: '🛎️', aquarium: '🐠', planetarium: '🪐', symphony: '🎻', spacecenter: '🚀', ${MARK}\n${all}`],
  ['src/scene/Townspeople.tsx', /(  university: \['🎓', 'heading to a lecture'\],\n)/, (all) => `${all}  grandhotel: ['🛎️', 'checking in'], ${MARK}\n  aquarium: ['🐠', 'off to see the fish'],\n  planetarium: ['🪐', 'here for the star show'],\n  symphony: ['🎻', 'off to a concert'],\n  spacecenter: ['🚀', 'hoping to see a launch'],\n`],
  ['src/scene/BuildingModel.tsx', /(import \{ CAMPUS_MODELS, CampusModel \} from '.\/CampusBuildings'\n)/, (all) => `${all}import { GRAND_MODELS, GrandModel } from './GrandBuildings' ${MARK}\n`],
  ['src/scene/BuildingModel.tsx', /(  if \(CAMPUS_MODELS\.has\(def\.id\)\)[^\n]*\n)/, (all) => `${all}  if (GRAND_MODELS.has(def.id)) return <GrandModel def={def} ghost={ghost} m={m} win={win} bulb={bulb} level={lvl} />\n`],
]

const web = resolve(process.argv[2] ?? 'web')
const src = new Map()
for (const [file] of EDITS) if (!src.has(file)) src.set(file, readFileSync(join(web, file), 'utf8'))
const done = new Set([...src].filter(([, text]) => text.includes(MARK)).map(([file]) => file))
let n = 0
for (const [file, find, put] of EDITS) {
  if (done.has(file)) continue
  const text = src.get(file)
  if (!find.test(text)) throw new Error(`townbuildings: ${file} no longer has ${find}`)
  src.set(file, text.replace(find, (all) => put(all)))
  n++
}
for (const [file, text] of src) if (!done.has(file)) writeFileSync(join(web, file), text)
copyFileSync(join(HERE, 'GrandBuildings.tsx'), join(web, 'src/scene/GrandBuildings.tsx'))
console.log(`townbuildings: ${n} edits, 5 landmarks added to ${web}`)
