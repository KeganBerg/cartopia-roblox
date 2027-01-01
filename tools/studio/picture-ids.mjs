// Writes src/shared/PictureIds.luau from what tools/studio/PictureIds.luau printed: lines with
// "PICID <decal>=<image>" (a Studio log file is fine, other lines are skipped). Pairs already in the
// file are kept while the game still shows that picture.
//
//   node tools/studio/picture-ids.mjs <file>

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const OUT = join(ROOT, 'src/shared/PictureIds.luau')
const pairs = new Map()
if (existsSync(OUT)) for (const [, d, i] of readFileSync(OUT, 'utf8').matchAll(/\[(\d+)\] = (\d+)/g)) pairs.set(d, i)
let read = 0
for (const [, d, i] of readFileSync(process.argv[2], 'utf8').matchAll(/PICID (\d+)=(\d+)/g)) {
  pairs.set(d, i)
  read++
}
if (!read) throw new Error('no PICID lines in that file')
const shown = ['AuraTextures', 'CityTextures', 'WallArt', 'AvatarFaces', 'IconImages', 'WorldMapArt', 'PlotMapArt', 'CallCardLooks', 'TrophyArt', 'Models/Catalog']
  .map((f) => readFileSync(join(ROOT, `src/shared/${f}.luau`), 'utf8')).join('\n')
const live = new Set(shown.match(/\b\d{12,}\b/g))
const kept = [...pairs].filter(([d]) => live.has(d)).sort(([a], [b]) => (BigInt(a) < BigInt(b) ? -1 : 1))
writeFileSync(OUT, `--!strict
-- Written by tools/studio/picture-ids.mjs (see tools/studio/PictureIds.luau); do not edit.
-- [an uploaded picture's id] = the id of the image inside it, which is what Roblox draws. A picture
-- that isn't here is looked up by the server after it starts (server/Pictures).

return {
${kept.map(([d, i]) => `\t[${d}] = ${i},`).join('\n')}
} :: { [number]: number }
`)
console.log(`${read} read, ${kept.length} kept`)
