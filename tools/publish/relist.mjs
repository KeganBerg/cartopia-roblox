// Writes the lists of sounds and pictures again when their sources reached main during a publish:
//
//   node tools/publish/relist.mjs <the main the run began from> <the main it commits onto>
//
// A publish makes its files from the main it began with, up to an hour before it commits them, and
// then puts them back over whatever main has by then. A sound merged in between was in audio/ but
// gone from AudioAssets, so the game couldn't play it and main's tests failed (2026-12-28, the
// softer everyday sounds). The picture lists are made the same way, so they're written again too.
//
// Only what changed is made again, from what's in the repo and the ids in tools/models/assets.json
// (merge those first). What it writes is staged. A list that can't be made again is left as it was,
// with a warning: the next publish makes them all from the start, so it's no reason to hold one up.
import { execFileSync } from 'node:child_process'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const LISTS = [
  { from: ['audio', 'tools/audio'], run: ['tools/audio/build.mjs', '--ids'], out: ['src/shared/AudioAssets.luau'] },
  { from: ['tools/icons'], run: ['tools/icons/build.mjs'], out: ['src/shared/IconImages.luau'] },
  { from: ['tools/auratex'], run: ['tools/auratex/build.mjs'], out: ['src/shared/AuraTextures.luau'] },
  { from: ['tools/citytex', 'src/shared/Facades.luau'], run: ['tools/citytex/build.mjs'], out: ['src/shared/CityTextures.luau', 'src/shared/WallArt.luau'] },
  { from: ['tools/avatarfaces'], run: ['tools/avatarfaces/build.mjs'], out: ['src/shared/AvatarFaces.luau'] },
  { from: ['tools/trophies'], run: ['tools/trophies/build.mjs'], out: ['src/shared/TrophyArt.luau'] },
  { from: ['tools/paintflake'], run: ['tools/paintflake/build.mjs'], out: ['src/shared/Models/PaintCoat.luau', 'src/materials'] },
  { from: ['tools/surfaces'], run: ['tools/surfaces/build.mjs'], out: ['src/materials'] },
]

const git = (...args) => execFileSync('git', args, { cwd: ROOT, encoding: 'utf8' })
const [before, now] = process.argv.slice(2)
if (!before || !now) {
  console.error('usage: node tools/publish/relist.mjs <commit> <commit>')
  process.exit(1)
}
for (const { from, run, out } of LISTS) {
  if (!git('diff', '--name-only', before, now, '--', ...from).trim()) continue
  // (Staged first, so a list that fails goes back to what this run made, not to main's.)
  git('add', '--', ...out)
  try {
    execFileSync('node', run, { cwd: ROOT, stdio: 'inherit', timeout: 240000 })
    git('add', '--', ...out)
    console.log(`${out[0]}: made again, its sources changed during this run`)
  } catch (err) {
    git('checkout', '--', ...out)
    console.log(`::warning title=A list wasn't made again::${run[0]}: ${String(err.message).split('\n')[0]}`)
  }
}
