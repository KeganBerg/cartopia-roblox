// Writes props/karttracks.json: the kart circuits' centre lines (the web game's src/game/kart.ts
// buildTrack, both ways round) for props/kartart.mjs. Run it again when the circuits change:
//
//   node tools/models/props/karttracks.mjs <web repo>
import { execFileSync } from 'node:child_process'
import { mkdtempSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const web = resolve(process.argv[2] ?? 'web')
const out = join(mkdtempSync(join(tmpdir(), 'kart-')), 'kart.mjs')
execFileSync(join(web, 'node_modules/.bin/esbuild'), [join(web, 'src/game/kart.ts'), '--bundle', '--format=esm', '--platform=node', `--outfile=${out}`], { stdio: 'inherit' })
const K = await import(pathToFileURL(out).href)
const r = (a) => Array.from(a, (x) => Math.round(x * 1e4) / 1e4)
const one = (def, back) => {
  const t = K.buildTrack(def, back)
  return { n: t.n, x: r(t.x), z: r(t.z), nx: r(t.nx), nz: r(t.nz), curve: r(t.curve), line: r(K.racingLine(t).off), ramps: t.ramps.map((p) => ({ x: p.x, z: p.z, h: p.h, w: p.w, l: p.l })) }
}
const tracks = K.TRACKS.map((def) => ({ id: def.id, theme: def.theme, half: def.half, wall: K.buildTrack(def).wall, there: one(def, false), back: one(def, true) }))
writeFileSync(join(dirname(fileURLToPath(import.meta.url)), 'karttracks.json'), JSON.stringify(tracks) + '\n')
console.log(tracks.map((t) => `${t.id} ${t.there.n} points`).join(', '))
