// Every connecting road in the shared world must be clear to drive: nothing standing in its lanes, no
// ledge across the asphalt, no hole to fall through (Kegan, 2026-12-28: "Polish cross POI roads
// between cities, towns and spots on the map for blockages or bugs"):
//
//   rojo build -o build/place.rbxl && node tools/check/roadblocks.mjs
//
// tools/check/roadblocks.luau puts the world together in the emulator and drives a car's outline
// along every road (four parts side by side, about a minute), tools/check/roadfloors.luau then drives
// the ground under it. A new road: add it to shared/WorldRoute's net (or the list in
// roadblocks.luau). Something meant to be in or over a road goes in MEANT below, with why.
import { execFile } from 'node:child_process'
import { mkdirSync, readFileSync, rmSync } from 'node:fs'
import { promisify } from 'node:util'

const run = promisify(execFile)
const OUT = 'build/roadblocks'
const PARTS = {
  land: 'farms highvale cells world serverLandscape serverFunSpots',
  city: 'velora cityprops trees',
  far: 'fixed IslandTown IslandCoast IslandSpots IslandEmber IslandJungle IslandCover IslandSites IslandRaces IslandRentals IslandTemple DesertTown DesertSites DesertPlaces DesertRally DesertSpeed DesertHQ DesertQuests SnowTown SnowPlaces SnowLifts SnowSlopes IceRaces SnowLake SnowLeapSite ValePlaces SnowWoods ValleyPlaces PrisonPlaces Route55 OldTown FathomGate FathomExit islandroad trialgates coastsites oldroad signposts EruptionKit',
  near: 'DesertCover scatter',
}
// What stands in a road on purpose: [road, source, piece, why].
const MEANT = [
  [/^pit stop$/, /^coastsites$/, /./, "a pit stop's own canopy, rig, tyres and cones, round its box"],
  [/^beyond$/, /^SnowPlaces:fountain$/, /^Basin/, 'Hollowmere Lodge: its forecourt turns round the fountain'],
  [/^beyond$/, /^DesertSites:bridge$/, /^BridgeRail$/, "the Hoodoo bridge's rail, at the deck's very edge"],
  [/^highway$/, /^metro fixed$/, /^(Edge|GantryLeg)$/, "the city wall's cut and the sign gantry, at the deck's edge"],
  [/^highvale$/, /^cityprops$/, /^parked car$/, 'cars parked along the kerb, past the lanes'],
  [/^grid$/, /^world$/, /^RacewayGate\.Portal$/, "the Raceway's glowing gate: you drive through it"],
  [/^blackgull road$/, /^PrisonPlaces:drownedvan$/, /./, 'the drowned prison van, on one side of the tide road: there is room past it'],
  [/^track /, /^camppost /, /^PostSign$/, "a camp's name board, hung over its track"],
  [/^ember$/, /^EruptionKit:embertongue$/, /^Lava(Tongue|Lobe|Roll)$/, "the old lava's ends, level with the road at its edge: the Lava Run's ways past a bend"],
  [/^breakaway$/, /^DesertSites:rail$/, /^Rail$/, "the old mine's rails, laid on the ground it crosses"],
  [/^spur$/, /^scatter WorldWilds$/, /./, "meadow meshes measured as whole boxes; the game clears them off the towns' roads (TownLink.clearWilds)"],
]

rmSync(OUT, { recursive: true, force: true })
mkdirSync(OUT, { recursive: true })
const lune = (args, env) => run('lune', ['run', ...args], { env: { ...process.env, ...env }, maxBuffer: 1 << 26 })
const problems = []
const names = Object.keys(PARTS)
await Promise.all(
  names.map(async (name) => {
    const { stdout } = await lune(['tools/check/roadblocks.luau', 'build/place.rbxl'], {
      ONLY: PARTS[name],
      JSON: `${OUT}/${name}.json`,
      SEGS: name === names[0] ? `${OUT}/segs.json` : '',
    })
    // (A source that broke, or put nothing down, was never checked.)
    for (const line of stdout.split('\n')) {
      if (/ FAILED /.test(line)) problems.push(`couldn't check ${line.trim()}`)
      else if (/ 0 pieces /.test(line)) problems.push(`nothing to check: ${line.trim()}`)
    }
  }),
)
const read = (file) => JSON.parse(readFileSync(`${OUT}/${file}`, 'utf8'))
const at = (x, z) => `at ${Math.round(x)}, ${Math.round(z)}`
const seen = new Set()
let meant = 0
// (An empty Lua list is written as {}.)
const list = (l) => (Array.isArray(l) ? l : [])
for (const hit of names.flatMap((n) => list(read(`${n}.json`)))) {
  if (MEANT.some(([road, src, name]) => road.test(hit.road) && src.test(hit.src) && name.test(hit.name))) {
    meant++
    continue
  }
  const line = `${hit.road}: ${hit.src} "${hit.name}"${hit.solid ? ' (solid)' : ''} ${at(hit.x, hit.z)}, ${Math.abs(hit.off).toFixed(1)} from the road's middle, ${hit.up} up`
  if (!seen.has(line)) problems.push(line)
  seen.add(line)
}
const { stdout } = await lune(['tools/check/roadfloors.luau', `${OUT}/segs.json`, `${OUT}/ledges.json`, ...names.map((n) => `${OUT}/${n}.json.floors`)])
// (The Breakaway takes the canyon rally's own jumps: their far sides drop about a stud a step.)
for (const l of list(read('ledges.json'))) if (l.road !== 'breakaway' || Math.abs(l.by) > 1.5) problems.push(`${l.road}: a ${l.kind} of ${l.by.toFixed(1)} studs ${at(l.x, l.z)}`)

console.log(stdout.trim())
if (problems.length) {
  console.log(`\n${problems.length} problems on the roads:`)
  for (const p of problems) console.log(`  ${p}`)
  process.exit(1)
}
console.log(`Every road clear (${meant} things meant to be there).`)
