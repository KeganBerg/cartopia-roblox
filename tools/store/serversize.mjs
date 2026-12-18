// Keeps the start place's server size (most players in one server) at SIZE, to match the 20
// plots in the shared world (server/World: one town per player). Reads the place with Open
// Cloud, says what it was, and sets it if it differs. Run after every publish (publish.yml).
//
//   API_KEY=<key> UNIVERSE=<id> PLACE=<id> node tools/store/serversize.mjs
//
// The key needs "universe.place:read" and "universe.place:write" for this experience. Roblox
// allows 1 to 100 (and only up to 50 on some devices' servers); new servers pick it up, running
// ones keep their old size until they close.

const SIZE = 20
const KEY = process.env.API_KEY
const GAME = process.env.UNIVERSE || '10771588518'
const PLACE = process.env.PLACE || '82604390904451'
if (!KEY) throw new Error('API_KEY is not set')
const url = `https://apis.roblox.com/cloud/v2/universes/${GAME}/places/${PLACE}`

function fail(what, res, text) {
  console.log(`::warning title=Server size not checked::${what}: HTTP ${res.status} ${text.replace(/\s+/g, ' ').slice(0, 300)}`)
  if (res.status === 401 || res.status === 403) {
    console.log('::warning title=Server size needs a key permission::The ROBLOX_API_KEY needs "universe.place:read" and "universe.place:write" for this experience.')
  }
  process.exit(0) // never block a publish over this
}

const got = await fetch(url, { headers: { 'x-api-key': KEY } })
const gotText = await got.text()
if (!got.ok) fail('reading the place', got, gotText)
const before = JSON.parse(gotText).serverSize
if (before === SIZE) {
  console.log(`::notice title=Server size::${SIZE} players (already)`)
  process.exit(0)
}
const set = await fetch(`${url}?updateMask=serverSize`, {
  method: 'PATCH',
  headers: { 'x-api-key': KEY, 'content-type': 'application/json' },
  body: JSON.stringify({ serverSize: SIZE }),
})
const setText = await set.text()
if (!set.ok) fail(`setting it to ${SIZE} (it is ${before})`, set, setText)
console.log(`::notice title=Server size::was ${before} players, now ${JSON.parse(setText).serverSize}`)
