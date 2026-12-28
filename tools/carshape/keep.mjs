// Puts back the cars another CarShape.luau has and ours hasn't:
//
//   node tools/carshape/keep.mjs <their CarShape.luau>
//
// The publish writes the file from the main it began with, up to an hour before it commits it: a car
// merged in between lost its outline, and with it main's tests (2026-12-28, The Motherlode).
import { readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const FILE = join(dirname(fileURLToPath(import.meta.url)), '../../src/shared/CarShape.luau')
const LINE = /^\t(\w+) = \{.*\},$/
const cars = (text) => new Map(text.split('\n').flatMap((l) => (LINE.test(l) ? [[LINE.exec(l)[1], l]] : [])))

const text = readFileSync(FILE, 'utf8')
const ours = cars(text)
const all = new Map([...cars(readFileSync(process.argv[2], 'utf8')), ...ours])
if (ours.size && all.size > ours.size) {
  const rows = text.split('\n')
  const from = rows.findIndex((l) => LINE.test(l))
  rows.splice(from, ours.size, ...[...all.keys()].sort().map((k) => all.get(k)))
  writeFileSync(FILE, rows.join('\n'))
}
console.log(`${all.size - ours.size} cars kept`)
