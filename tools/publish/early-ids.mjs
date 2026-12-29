// The Roblox ids of 3D models and pictures uploaded before their pull request was merged, in a file of
// their own (ids.json on the branch "asset-ids"), so the publish after the merge doesn't upload them
// again and the first live build already has them:
//
//   node tools/publish/early-ids.mjs give   adds what tools/models/assets.json has gained since the last commit
//   node tools/publish/early-ids.mjs take   puts the ones assets.json hasn't got into it
//
// A name holds a hash of what was uploaded, so an id is right for its name wherever it was made.
// (take adds every early id; upload.mjs then drops the ones this build doesn't use.)
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const FILE = 'tools/models/assets.json'
const BRANCH = 'asset-ids'
const run = (args, opt = {}) => execFileSync('git', args, { cwd: ROOT, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['pipe', 'pipe', 'pipe'], ...opt }).trim()
const text = (o) => JSON.stringify(Object.fromEntries(Object.entries(o).sort()), null, 1) + '\n'

// What's on the branch now, and its commit (none before the first upload).
function early() {
  if (!run(['ls-remote', 'origin', `refs/heads/${BRANCH}`])) return { ids: {}, at: null }
  run(['fetch', '-q', '--depth=1', 'origin', BRANCH])
  const at = run(['rev-parse', 'FETCH_HEAD'])
  return { at, ids: JSON.parse(run(['show', `${at}:ids.json`])) }
}

const what = process.argv[2]
const assets = JSON.parse(readFileSync(join(ROOT, FILE), 'utf8'))
if (what === 'take') {
  const more = Object.entries(early().ids).filter(([name]) => !assets[name])
  writeFileSync(join(ROOT, FILE), text({ ...assets, ...Object.fromEntries(more) }))
  console.log(`${more.length} early ids`)
} else if (what === 'give') {
  const before = JSON.parse(run(['show', `HEAD:${FILE}`]))
  const mine = Object.fromEntries(Object.entries(assets).filter(([name, id]) => id && before[name] !== id))
  if (!Object.keys(mine).length) console.log('nothing new was uploaded')
  // (Another pull request may give its own at the same moment: then read again and add to those.)
  else for (let i = 1; ; i++) {
    const { ids, at } = early()
    const blob = run(['hash-object', '-w', '--stdin'], { input: text({ ...mine, ...ids }) })
    const tree = run(['mktree'], { input: `100644 blob ${blob}\tids.json\n` })
    const commit = run(['commit-tree', tree, ...(at ? ['-p', at] : []), '-m', 'Ids of models and pictures uploaded before their merge'])
    try {
      run(['push', '-q', 'origin', `${commit}:refs/heads/${BRANCH}`])
      console.log(`${Object.keys(mine).length} early ids given`)
      break
    } catch (e) {
      if (i === 5) throw e
    }
  }
} else {
  console.error('usage: node tools/publish/early-ids.mjs give|take')
  process.exit(1)
}
