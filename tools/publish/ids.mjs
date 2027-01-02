// Puts the ids of everything uploaded (tools/models/assets.json) into the game's files, after an
// upload: node tools/publish/ids.mjs. The publish and the check before a merge (ready.yml) run it.
import { execFileSync } from 'node:child_process'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
for (const args of [
  ['tools/models/build.mjs', '--ids'],
  ['tools/splash/build.mjs', 'web'],
  ['tools/sky/build.mjs', '--ids'],
  ['tools/callcards/build.mjs', '--ids'],
  ['tools/icons/build.mjs'],
  ['tools/auratex/build.mjs'],
  ['tools/citytex/build.mjs'],
  ['tools/avatarfaces/build.mjs'],
  ['tools/trophies/build.mjs'],
  ['tools/worldmap/build.mjs'],
  ['tools/paintflake/build.mjs'],
  // The game's own building surfaces (MaterialVariant pictures).
  ['tools/surfaces/build.mjs'],
  // The music and sounds (audio/, built by tools/audio/build.mjs).
  ['tools/audio/build.mjs', '--ids'],
]) execFileSync(process.execPath, args, { cwd: ROOT, stdio: 'inherit' })
