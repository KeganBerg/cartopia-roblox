// Cream, ivory and beige in the menus: not allowed (Kegan, 2026-12-28: "Remove cream color from any
// menu"). Panels, cards and rows are white, soft blue or a clear gold (Ui.WHITE, Ui.PICK, Ui.GILT).
//
//   node tools/check/cream.mjs
//
// Reads every colour written in the menus' source, and in the rest of the client the lines that
// colour a fill, a gradient or words. Drawings of real things keep their own colours (an old map, a
// photo, a bone key, a wax candle, a character's skin, a scene's sky): they're listed in ART below.

import { readFileSync, readdirSync, statSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

const CLIENT = join(dirname(fileURLToPath(import.meta.url)), '../../src/client')

// Light, warm and washed out. A gold (Ui.GILT, #ffe07a) is far stronger, a grey or white has no tint.
function isCream(r, g, b) {
  const max = Math.max(r, g, b), min = Math.min(r, g, b)
  if (max < 0.8 * 255 || max === min) return false
  const s = (max - min) / max
  if (s < 0.03 || s > 0.4 || r !== max || b !== min) return false
  const hue = (60 * (g - b)) / (max - min)
  return hue >= 22 && hue <= 64
}
const rgb = (hex) => [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16))

// Folders and files that are all menu: every colour in them counts.
const MENUS = /^(Popups|Panels|RacePages|Social)\/|^(Arcade|Bank|CallCards|Cars|Collection|Crates|CustomShop|DragStrip|FindsPanel|GarageKit|Goals|Hud|KartRun|LapRun|LicenceRun|Mastery|Menu|ModShop|Notices|PlaceBanner|RaceMenu|RaceUnlockUi|Rescue|RescueBadge|Shop|Ui|Upgrade)\.luau$/
const DRAWS = /BackgroundColor3|TextColor3|Ui\.(gradient|seq|text)\(/

// file: the colours of the real things drawn in it.
const ART = {
  'Popups/CataPrize.luau': '#fbf3dc #f3e2b8 #d9bf86', // the bone key, the old sewer map
  'Popups/Claim.luau': '#fff3b0 #fff4df', // a sparkle, the little houses' walls
  'Popups/DepthsCards.luau': '#efe3c6', // the bone lettering on the board down in the Depths
  'Popups/FathomCards.luau': '#ffe9a8 #ffe3a0 #ffe2a0 #fff0c4', // an amber lamp, brass
  'Popups/Mansion.luau': '#fff2b8 #cdb48e #e2cfa8 #d8c6a0 #ecdcb8 #efe3c4 #e4cca4 #e8d0aa #e8dcc4 #f4ecd8 #f0dab6', // a candle flame, the family's sepia photo
  'Popups/MineCards.luau': '#ffe9a8', // a gem's glint
  'Popups/RankUp.luau': '#fff4c2 #ffd9a0', // the light behind the shield
  'Popups/Sandglass.luau': '#ffeaa8', // Dusty Mae's old map
  'Popups/SecretPrize.luau': '#fff4dc #ffe2a0 #fff3c4 #fff3d0', // aura pictures: a black hole's rim, owl eyes, a spark, a clock hand
  'Popups/StarCircle.luau': '#fff3c4 #fff8dc', // stars
  'Popups/Taxi.luau': '#f7d9a6 #fff8ec', // a cardboard parcel
  'Popups/TempleAltar.luau': '#d9be8a', // the gold masks
  'RacePages/Track.luau': '#fff1cf', // the desert track's sun
  'Social/Postcards.luau': '#ffe0a3', // the beach on a postcard
  'CliffLab.luau': '#ffe9a8', // the lit lamps on the lab's lock
  'DragStrip.luau': '#eadfc8', // paving beside the strip
  'IceCave.luau': '#e6d8b4', // the explorers' pages on the cave wall
  'LineZeroArt.luau': '#fffbe0 #fff3b0', // a lit bulb
  'PassStreet.luau': '#fff4cf', // the moon
  'PastCards.luau': '#fff1c9', // a 1955 postage stamp
  'PrisonBlock.luau': '#fbf6e6', // chalk on a cell wall
  'RatJoe.luau': '#e6d8b4', // Gus's page on the vault wall
  'Rescue.luau': '#fff3c4 #fff8e1', // the garage lamp and its beam
  'StationTraps.luau': '#f7efd6 #f1e6c8 #ffdf9f', // the train's enamel gauge
}

// Brown words on white, or a gold edge round a white pop-up, read as cream as well (Kegan, 2027-01-02:
// "no more cream cards"). Words on a card are Ui.INK, its edge is Ui.LINE or Ui.EDGE.
function isBrown(r, g, b) {
  const max = Math.max(r, g, b), min = Math.min(r, g, b)
  if (max > 0.68 * 255 || max < 0.12 * 255 || r !== max || b !== min || max === min) return false
  const hue = (60 * (g - b)) / (max - min)
  return (max - min) / max > 0.3 && hue >= 5 && hue <= 52
}
const WORDS = /TextColor3 = |^local (INK|INKY|BROWN|SEPIA|TEXT|WORDS) = /
// file: brown words that stand on a clear gold or a drawn thing, not on a white card.
const BROWN_OK = {
  'Panels/Roll.luau': '#5a3a00',
  'PlaceBanner.luau': '#3a2300',
  'Popups/Claim.luau': '#4a2f00 #5c3d00', // BEST on gold
  'Popups/FathomCards.luau': '#6b4a1c', // stamped in the brass token
  'Popups/Heist.luau': '#5a3d00', // the money bag's patch
  'Popups/LavaCards.luau': '#4a2f1b', // being redrawn with Mount Ember's own work: take this line out after
  'Popups/LineZero.luau': '#3a2a10', // brass number wheels
  'Popups/RankUp.luau': '#2a1600 #7a4700',
  'Popups/Sandglass.luau': '#6d4526', // the trail on the old map
  'Popups/ValeClock.luau': '#2a1c10', // brass pins
  'Popups/Warp.luau': '#7a4a00',
  'Social/Crew.luau': '#8a5a00', // a gold star's edge
  'Social/Towns.luau': '#6d4c00', // changing with the Crews and Social screens: take this line out after
  'Upgrade.luau': '#4e342e', // the merge bonus on gold
}

const walk = (d) => readdirSync(d).flatMap((f) => (statSync(join(d, f)).isDirectory() ? walk(join(d, f)) : join(d, f)))
const files = walk(CLIENT).filter((f) => f.endsWith('.luau'))
let total = 0
for (const f of files) {
  const name = relative(CLIENT, f)
  const menu = MENUS.test(name)
  const art = new Set((ART[name] ?? '').split(' '))
  const lines = readFileSync(f, 'utf8').split('\n')
  lines.forEach((line, i) => {
    if (/LightColor|^\s*--/.test(line)) return // a lamp on a 3D picture; a comment
    if (!menu && !DRAWS.test(line)) return
    const colours = [...line.matchAll(/["']#([0-9a-fA-F]{6})["']/g)].map((m) => m[1].toLowerCase())
    for (const m of line.matchAll(/fromRGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)/g)) colours.push(m.slice(1).map((v) => (+v).toString(16).padStart(2, '0')).join(''))
    if (menu && /color = Kit\.PANEL/.test(line) && /strokeColor = Kit\.GOLD/.test(lines.slice(i, i + 3).join(' '))) {
      console.log(`CREAM src/client/${name}:${i + 1}: a gold edge round a white card`)
      total++
    }
    const okBrown = (BROWN_OK[name] ?? '').split(' ')
    for (const c of menu && WORDS.test(line) ? new Set(colours) : []) {
      if (!isBrown(...rgb(c)) || okBrown.includes('#' + c)) continue
      console.log(`CREAM src/client/${name}:${i + 1}: brown words #${c}`)
      total++
    }
    for (const c of new Set(colours)) {
      if (!isCream(...rgb(c)) || art.has('#' + c)) continue
      console.log(`CREAM src/client/${name}:${i + 1}: #${c}`)
      total++
    }
  })
}
console.log(`cream: ${files.length} files, ${total} problems`)
if (total) {
  console.log('Use Ui.WHITE, Ui.PICK (yours, picked) or Ui.GILT (won, ready); list a drawing of a real thing in ART (tools/check/cream.mjs).')
  process.exitCode = 1
}
