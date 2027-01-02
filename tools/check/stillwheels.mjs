// Catches a car that slides along on still wheels (every kart race, 2026-12-28). A scene that moves
// its own car model has to turn its wheels too: Wheels.roll, rollAt or follow, Kit.roll or CarDetail.wheels,
// straight after the move. For every client script that draws a car,
//
//   thing:PivotTo(...)
//
// must have one of those within the next few lines, or be listed in STILL_FOR below with the reason
// that thing's wheels don't turn (it isn't a car, or it's parked).
//
//   node tools/check/stillwheels.mjs

import { readdirSync, readFileSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const ROOT = join(import.meta.dirname, '../..')
const CLIENT = join(ROOT, 'src/client')

// How a script gets a car to draw.
const DRAWS = /\bKit\.car\(|KartWorld\.kart\(|\b(?:make|build|kings|traffic|player|car|place)(?:Car|Model)\(|ModelShelf\.find\("Cars"|library\("Cars"|cruiser\(/
const TURNS = /Wheels\.(?:roll|rollAt|follow|into)\(|\bKit\.roll\(|CarDetail\.(?:wheels|place)\b/
const REACH = 12 // lines after the move

// The moves with no wheels to turn: why, then each script and what it moves.
const STILL_FOR = {
  'not a car (trees, shops, people, props, scenery)': {
    'ArcadeGames/Chase.luau': 'b can canParts[i]',
    'ArcadeGames/Delivery.luau': 'b tree',
    'ArcadeGames/Park.luau': 'b t',
    'ArcadeGames/Pit.luau': 'guns[i] j',
    'ArcadeGames/Stunt.luau': 'target',
    'ArcadeKit.luau': 't',
    'Bunker.luau': 'tree character',
    // (Its set and the cars parked in it; the prize car's wheels turn in CardFilm.pose.)
    'CardFilm.luau': 'm',
    'Catacombs.luau': 'tree character',
    'Cove.luau': 'character',
    'DerbyLife.luau': 'm',
    'DragStrip.luau': 'b tree scene far',
    'DragwayLife.luau': 'm',
    'IceCave.luau': 'character',
    'IslandTemple.luau': 'mm.model',
    'KartWorld.luau': 'b tree gantry stand art',
    'Museum.luau': 'character',
    // (The strip its films are shot on; the cars' wheels turn in CardFilm.pose.)
    'RaceFilm.luau': 'far',
    'WorldLife.luau': 'piece tree m',
  },
  'parked, or turning on a show stand': {
    'ArcadeGames/Park.luau': 'm',
    'ArcadeGames/Stunt.luau': 'm',
    'BizDealer.luau': 'fresh tt.model',
    'BizGarage.luau': 'm', // (up on the lift)
    'Bunker.luau': 'm car',
    'Catacombs.luau': 'm',
    'Cove.luau': 'm',
    'Centres/Kit.luau': 'm', // (put away until it's called)
    'CrewRow.luau': 'model', // (show cars on their spaces in a headquarters)
    'CrateScene.luau': 'm s.prize', // (going down with the turntable; the one that drives off is CrateShow's)
    'CrateShow.luau': 'm c.model', // (on their plinths; the one that drives off turns its wheels through Wheels.into)
    'DerbyLife.luau': 'cm',
    'DragwayLife.luau': 'cm',
    'FathomEscape.luau': 'model t.car.model',
    'GusPipes.luau': 'm',
    'IceCave.luau': 'm',
    'IslandTemple.luau': 'm',
    'Mansion.luau': 'm car',
    'Museum.luau': 'car',
    'OldTown.luau': 'car',
    'PassStreet.luau': 'm',
    'Past.luau': 'm',
    'PastLife.luau': 'm s.model',
    'Phantom.luau': 'm',
    'RacePages/Daily.luau': 'm car',
    'RatJoe.luau': 'm',
    'StationTraps.luau': 'm',
  },
  'stood on its spot as the scene is built, and driven from there under another name': {
    'ArcadeGames/Chase.luau': 'm', // (trafficModels, moved as g)
    'DragStrip.luau': 'm', // (meModel and themModel)
    'LapRun.luau': 'model', // (a.model, moved as m, and mg.model)
  },
  'knocked over, tumbling': {
    'WorldLife.luau': 'old',
  },
}
const STILL = {}
for (const [why, scripts] of Object.entries(STILL_FOR)) {
  for (const [name, list] of Object.entries(scripts)) {
    STILL[name] ??= {}
    for (const what of list.split(' ')) STILL[name][what] = why
  }
}

function scripts(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name)
    if (statSync(p).isDirectory()) scripts(p, out)
    else if (name.endsWith('.luau')) out.push(p)
  }
  return out
}

// Each move in a script whose wheels aren't turned: { line, what }.
export function still(src) {
  const lines = src.split('\n').map((l) => l.replace(/^\s*--.*$/, ''))
  if (!lines.some((l) => DRAWS.test(l))) return []
  const out = []
  const turned = new Set()
  lines.forEach((line, i) => {
    for (const m of line.matchAll(/([\w.[\]():\s]*?[\w\])]):PivotTo\(([^\n]*)/g)) {
      const what = m[1].trim().split(/\s+/).pop()
      // Put away out of sight.
      if (/^HIDDEN\)|^CFrame\.new\(0, -1000, 0\)\)|^CFrame\.new\(\)\)/.test(m[2])) continue
      if (TURNS.test(lines.slice(i, i + REACH + 1).join('\n'))) turned.add(what)
      else out.push({ line: i + 1, what })
    }
  })
  // (A car whose wheels turn as it drives may be stood on its starting spot without.)
  return out.filter((m) => !turned.has(m.what))
}

if (import.meta.url === `file://${process.argv[1]}`) {
  let bad = 0
  const used = new Set()
  for (const p of scripts(CLIENT)) {
    const name = relative(CLIENT, p)
    for (const { line, what } of still(readFileSync(p, 'utf8'))) {
      if (STILL[name]?.[what]) {
        used.add(`${name} ${what}`)
        continue
      }
      console.error(`src/client/${name}:${line}: moves ${what} without turning its wheels`)
      bad++
    }
  }
  for (const [name, list] of Object.entries(STILL)) {
    for (const what of Object.keys(list)) {
      if (!used.has(`${name} ${what}`)) {
        console.error(`tools/check/stillwheels.mjs: ${name} no longer moves ${what} on still wheels: take it off the list`)
        bad++
      }
    }
  }
  if (bad > 0) {
    console.error(`\n${bad} problem(s). Call Wheels.roll(model, carId, at, dt) right after the move, or list it in STILL_FOR under why its wheels don't turn.`)
    process.exit(1)
  }
  console.log('Every car a scene moves turns its wheels.')
}
