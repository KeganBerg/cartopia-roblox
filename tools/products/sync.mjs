// Makes what the Bank sells on Roblox (server/Purchases), each named exactly like its pack: a
// Developer Product per gem pack, and a Game Pass per car pack (with its round badge,
// store/badges/<pack id>.png, as the icon) so car packs show in the game page's Store row. The Robux price comes from the web game's dollar price, turned
// into Robux at Roblox's own Robux store rates (tools/products/prices.json "match-dollars"), so a
// price change on the web carries over; prices.json overrides can fix a pack's price, or null stops
// selling it (taken off sale if it was). Existing products and passes are found by name and
// only changed when their price or sale state differs. The server finds the products by name too;
// a pass can't be looked up that way in game, so the passes' ids are written to
// src/shared/GamePasses.luau, which the "Bank products" workflow commits. A car pack's old
// Developer Product, if it has one, is taken off sale.
//
// Icons: a product or pass made here gets store/icons/<pack id>.png (drawn by tools/store/icons.mjs;
// a car pack without one uses its round badge). With --icons it also uploads every store/icons
// picture onto the product or pass that already exists, which the workflow does when they change.
//
//   API_KEY=<key> UNIVERSE=<id> node tools/products/sync.mjs [--check] [--icons]
//
// The key needs the "developer-product:read", "developer-product:write", "game-pass:read" and
// "game-pass:write" permissions. With --check it only prints what it would do.

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { boostItems } from './boosts.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const KEY = process.env.API_KEY
const GAME = process.env.UNIVERSE || '10771588518'
const CHECK = process.argv.includes('--check')
const ICONS = process.argv.includes('--icons')
const API = `https://apis.roblox.com/developer-products/v2/universes/${GAME}/developer-products`
const PASSES = `https://apis.roblox.com/game-passes/v1/universes/${GAME}/game-passes`
if (!KEY) throw new Error('API_KEY is not set')
const headers = { 'x-api-key': KEY }

const prices = JSON.parse(readFileSync(resolve(HERE, 'prices.json'), 'utf8'))
// The packs, read from the converted web module's Luau so this needs no TypeScript.
const luau = readFileSync(resolve(HERE, '../../src/shared/Game/bucksPacks.luau'), 'utf8')
const field = (block, k) => new RegExp(`\\b${k} = "?([^",\\n]+)"?`).exec(block)?.[1]
const PACKS = [...luau.matchAll(/\{([^{}]*)\}/g)].map((m) => m[1]).filter((b) => field(b, 'id') && field(b, 'bucks')).map((b) => ({
  id: field(b, 'id'), name: field(b, 'name'), usd: +field(b, 'price'), bucks: +field(b, 'bucks'), bonus: +field(b, 'bonus'), car: field(b, 'car'),
}))
// Every pack still sold (ALL_PACKS: the first copy of each id; RETIRED_PACKS come after and stay unsold).
const retired = luau.slice(luau.indexOf('RETIRED_PACKS'))
// Roblox-only renames (src/shared/PackNames.luau): `["id"] = { "New name", "Old name" },`.
const renames = Object.fromEntries([...readFileSync(resolve(HERE, '../../src/shared/PackNames.luau'), 'utf8').matchAll(/\["([^"]+)"\] = \{ "([^"]+)", "([^"]+)" \}/g)].map((m) => [m[1], { name: m[2], old: m[3] }]))
for (const p of PACKS) if (renames[p.id]) Object.assign(p, renames[p.id])
const sold = PACKS.filter((p, i, all) => all.findIndex((q) => q.id === p.id) === i && !new RegExp(`id = "${p.id}"`).test(retired))
if (prices.rule !== 'match-dollars') throw new Error(`prices.json: unknown rule ${prices.rule}`)
const unknown = Object.keys(prices.overrides ?? {}).filter((id) => !sold.some((p) => p.id === id))
if (unknown.length) throw new Error(`prices.json overrides name packs the game doesn't sell: ${unknown.join(', ')}`)

// Roblox's Robux store: what a player pays for that many Robux. Between two bundles the rate runs
// straight from one to the next; below the smallest it's the $4.99 rate. Rounded to 10 Robux.
const BUNDLES = [[0, 0], [4.99, 400], [9.99, 800], [19.99, 1700], [49.99, 4500], [99.99, 10000]]
export function robuxFor(usd) {
  let i = 1
  while (i < BUNDLES.length - 1 && usd > BUNDLES[i][0]) i++
  const [x0, y0] = BUNDLES[i - 1], [x1, y1] = BUNDLES[i]
  return Math.max(10, Math.round((y0 + ((usd - x0) * (y1 - y0)) / (x1 - x0)) / 10) * 10)
}
const priceOf = (p) => (p.id in (prices.overrides ?? {}) ? prices.overrides[p.id] : robuxFor(p.usd))

// A pack's square icon (store/icons), or for a car pack its round badge (store/badges).
const iconPath = (id) => [resolve(HERE, `../../store/icons/${id}.png`), resolve(HERE, `../../store/badges/${id}.png`)].find((f) => existsSync(f))
const newIcon = (id) => existsSync(resolve(HERE, `../../store/icons/${id}.png`))
const addIcon = (form, id) => {
  const f = iconPath(id)
  if (f) form.append('imageFile', new Blob([readFileSync(f)], { type: 'image/png' }), `${id}.png`)
}

const oneLine = (text) => text.replace(/\s+/g, ' ').trim().slice(0, 400)
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
async function call(method, url, form, what) {
  for (let attempt = 1; ; attempt++) {
    const res = await fetch(url, { method, headers, body: form })
    const text = await res.text()
    if (res.status === 403 && /game-pass/.test(url)) throw new Error(`${what}: HTTP 403 ${oneLine(text)}. The key needs "game-pass:read" and "game-pass:write".`)
    if (res.ok) return text ? JSON.parse(text) : {}
    if ((res.status === 429 || res.status >= 500) && attempt < 5) {
      await sleep(attempt * 5000)
      continue
    }
    throw new Error(`${what}: HTTP ${res.status} ${oneLine(text)}`)
  }
}

const describe = (p) => (p.car ? `A pack-only car and ${p.bucks.toLocaleString('en-US')} gems. One per account.` : `${(p.bucks + p.bonus).toLocaleString('en-US')} gems, with coins and parts for your level.`)
const robuxOf = (d) => d.priceInformation?.defaultPriceInRobux ?? d.priceInformation?.priceInRobux ?? d.priceInformation?.price ?? null

async function list(url, key, what) {
  const all = new Map()
  let token = ''
  do {
    const page = await call('GET', `${url}/creator?pageSize=50${token ? `&pageToken=${encodeURIComponent(token)}` : ''}`, undefined, what)
    for (const d of page[key] ?? []) all.set(d.name, d)
    token = page.nextPageToken
  } while (token)
  return all
}
const have = await list(API, 'developerProducts', 'listing products')
console.log(`${have.size} products on Roblox now`)
const passes = await list(PASSES, 'gamePasses', 'listing game passes')
console.log(`${passes.size} game passes on Roblox now`)

let changed = 0
// Renamed packs: a product or pass still under the old name gets the new one (same id, so owners and
// receipts carry over; the server matches either name meanwhile).
for (const p of sold.filter((q) => q.old)) {
  for (const [map, url, idKey, what] of [[have, API, 'productId', 'product'], [passes, PASSES, 'gamePassId', 'pass']]) {
    const d = map.get(p.old)
    if (!d || map.has(p.name)) continue
    console.log(`${p.old}: renaming to ${p.name} (${what} ${d[idKey]})`)
    const form = new FormData()
    form.append('name', p.name)
    form.append('description', describe(p))
    if (!CHECK) await call('PATCH', `${url}/${d[idKey]}`, form, p.name)
    map.delete(p.old)
    map.set(p.name, { ...d, name: p.name })
    changed++
  }
}
// Car packs: Game Passes, and their old Developer Product (if any) off sale.
const ids = {}
for (const p of sold.filter((q) => q.car)) {
  const old = have.get(p.name)
  if (old?.isForSale) {
    console.log(`${p.name}: a Game Pass now, taking its Developer Product off sale (product ${old.productId})`)
    const form = new FormData()
    form.append('isForSale', 'false')
    if (!CHECK) await call('PATCH', `${API}/${old.productId}`, form, p.name)
    changed++
  }
  const price = priceOf(p)
  const d = passes.get(p.name)
  if (d) ids[p.id] = d.gamePassId
  const form = new FormData()
  if (price == null) {
    if (d?.isForSale) {
      console.log(`${p.name}: no price, taking its pass off sale`)
      form.append('isForSale', 'false')
      if (!CHECK) await call('PATCH', `${PASSES}/${d.gamePassId}`, form, p.name)
      changed++
    } else console.log(`${p.name}: no price yet, skipped`)
    continue
  }
  if (!Number.isInteger(price) || price < 1) throw new Error(`${p.id}: price ${price} isn't a whole number of Robux`)
  if (!d) {
    console.log(`${p.name}: making its Game Pass at R$ ${price}`)
    form.append('name', p.name)
    form.append('description', describe(p))
    form.append('price', String(price))
    form.append('isForSale', 'true')
    addIcon(form, p.id)
    if (!CHECK) {
      const made = await call('POST', PASSES, form, p.name)
      console.log(`  pass ${made.gamePassId}`)
      ids[p.id] = made.gamePassId
    }
    changed++
    continue
  }
  const now = robuxOf(d)
  const icon = ICONS && newIcon(p.id)
  if (now === price && d.isForSale && !icon) {
    console.log(`${p.name}: R$ ${price}, up to date (pass ${d.gamePassId})`)
    continue
  }
  if (now !== price || !d.isForSale) console.log(`${p.name}: R$ ${now ?? '?'} -> R$ ${price}${d.isForSale ? '' : ', putting it on sale'} (pass ${d.gamePassId})`)
  if (icon) console.log(`${p.name}: new icon (pass ${d.gamePassId})`)
  form.append('price', String(price))
  form.append('isForSale', 'true')
  if (icon) addIcon(form, p.id)
  if (!CHECK) await call('PATCH', `${PASSES}/${d.gamePassId}`, form, p.name)
  changed++
}
// The Store's boosts (src/shared/BoostShop.luau): forever ones are Game Passes (ids into
// GamePasses.luau with the car packs'), timed ones Developer Products, at their listed price. An
// icon at store/icons/<boost id>.png goes with a new one.
const BOOSTS = boostItems()
for (const b of BOOSTS) {
  if (!Number.isInteger(b.robux) || b.robux < 1) throw new Error(`${b.id}: price ${b.robux} isn't a whole number of Robux`)
  const pass = b.kind === 'pass'
  const d = pass ? passes.get(b.name) : have.get(b.name)
  const url = pass ? PASSES : API
  const key = pass ? d?.gamePassId : d?.productId
  if (pass && d) ids[b.id] = d.gamePassId
  const form = new FormData()
  if (!d) {
    console.log(`${b.name}: making its ${pass ? 'Game Pass' : 'Developer Product'} at R$ ${b.robux}`)
    form.append('name', b.name)
    form.append('description', b.description)
    form.append('price', String(b.robux))
    form.append('isForSale', 'true')
    addIcon(form, b.id)
    if (!CHECK) {
      const made = await call('POST', url, form, b.name)
      console.log(`  ${pass ? `pass ${made.gamePassId}` : `product ${made.productId}`}`)
      if (pass) ids[b.id] = made.gamePassId
    }
    changed++
    continue
  }
  const now = robuxOf(d)
  const icon = ICONS && newIcon(b.id)
  if (now === b.robux && d.isForSale && !icon) {
    console.log(`${b.name}: R$ ${b.robux}, up to date (${pass ? 'pass' : 'product'} ${key})`)
    continue
  }
  if (now !== b.robux || !d.isForSale) console.log(`${b.name}: R$ ${now ?? '?'} -> R$ ${b.robux}${d.isForSale ? '' : ', putting it on sale'} (${pass ? 'pass' : 'product'} ${key})`)
  if (icon) console.log(`${b.name}: new icon (${pass ? 'pass' : 'product'} ${key})`)
  form.append('price', String(b.robux))
  form.append('isForSale', 'true')
  if (icon) addIcon(form, b.id)
  if (!CHECK) await call('PATCH', `${url}/${key}`, form, b.name)
  changed++
}

if (!CHECK) {
  const rows = Object.keys(ids).sort().map((id) => `\t["${id}"] = ${ids[id]},`)
  writeFileSync(
    resolve(HERE, '../../src/shared/GamePasses.luau'),
    `--!strict\n-- Made by tools/products/sync.mjs (the "Bank products" workflow): each car pack's and forever\n-- boost's Game Pass id, by pack / boost id. Empty until the passes are made.\nreturn {\n${rows.join('\n')}\n} :: { [string]: number }\n`,
  )
}

// Gem packs: Developer Products.
for (const p of sold.filter((q) => !q.car)) {
  const price = priceOf(p)
  const d = have.get(p.name)
  const form = new FormData()
  if (price == null) {
    if (d?.isForSale) {
      console.log(`${p.name}: no price, taking it off sale`)
      form.append('isForSale', 'false')
      if (!CHECK) await call('PATCH', `${API}/${d.productId}`, form, p.name)
      changed++
    } else console.log(`${p.name}: no price yet, skipped`)
    continue
  }
  if (!Number.isInteger(price) || price < 1) throw new Error(`${p.id}: price ${price} isn't a whole number of Robux`)
  if (!d) {
    console.log(`${p.name}: making it at R$ ${price}`)
    form.append('name', p.name)
    form.append('description', describe(p))
    form.append('price', String(price))
    form.append('isForSale', 'true')
    addIcon(form, p.id)
    if (!CHECK) {
      const made = await call('POST', API, form, p.name)
      console.log(`  product ${made.productId}`)
    }
    changed++
    continue
  }
  const now = robuxOf(d)
  const icon = ICONS && newIcon(p.id)
  if (now === price && d.isForSale && !icon) {
    console.log(`${p.name}: R$ ${price}, up to date (product ${d.productId})`)
    continue
  }
  if (now !== price || !d.isForSale) console.log(`${p.name}: R$ ${now ?? '?'} -> R$ ${price}${d.isForSale ? '' : ', putting it on sale'} (product ${d.productId})`)
  if (icon) console.log(`${p.name}: new icon (product ${d.productId})`)
  form.append('price', String(price))
  form.append('isForSale', 'true')
  if (icon) addIcon(form, p.id)
  if (!CHECK) await call('PATCH', `${API}/${d.productId}`, form, p.name)
  changed++
}
if (!have.size) console.log('(Price details Roblox returns, for reference: none yet)')
else console.log(`Price details Roblox returns, for reference: ${JSON.stringify([...have.values()][0].priceInformation ?? null)}`)
console.log(CHECK ? `${changed} products would change` : `${changed} products changed`)
