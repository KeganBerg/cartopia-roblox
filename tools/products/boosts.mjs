// The Store's boosts (src/shared/BoostShop.luau), read from the Luau so there's one list: each
// { id, name, kind: 'product' | 'pass', robux, description }. sync.mjs makes them: timed boosts as
// Developer Products, forever boosts as Game Passes, at their listed Robux price.
import { readFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))

export function boostItems(file = resolve(HERE, '../../src/shared/BoostShop.luau')) {
  const luau = readFileSync(file, 'utf8')
  const list = luau.slice(luau.indexOf('local ITEMS'), luau.indexOf('BoostShop.ITEMS = ITEMS'))
  const str = (row, k) => new RegExp(`\\b${k} = "([^"]*)"`).exec(row)?.[1]
  const num = (row, k) => Number(new RegExp(`\\b${k} = (\\d+)`).exec(row)?.[1])
  return list
    .split('\n')
    .filter((row) => /^\s*\{ id = "/.test(row))
    .map((row) => ({ id: str(row, 'id'), name: str(row, 'name'), kind: str(row, 'kind'), robux: num(row, 'robux'), description: str(row, 'description') }))
}

if (process.argv[1] === fileURLToPath(import.meta.url)) console.log(boostItems())
