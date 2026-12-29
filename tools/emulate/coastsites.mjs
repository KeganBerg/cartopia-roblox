// The pictures of tools/emulate/coastsites.luau's scenes, with every sign's words on it:
//   node tools/emulate/coastsites.mjs <web repo> <out folder> [start-grid pit-box ...]
import { mkdirSync, readFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { render } from './render.mjs'

const [web, out, ...only] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
const read = (f) => JSON.parse(readFileSync(join(import.meta.dirname, '../../build', f), 'utf8'))
const textures = {}
for (const [k, gui] of read('coastsites-faces.json').entries()) {
  const file = join(resolve(out), `face${k + 1}.png`)
  await render({ web, scene: { parts: [] }, out: file, gui, width: Math.round(gui.size[0]), height: Math.round(gui.size[1]) })
  textures[`face${k + 1}`] = 'data:image/png;base64,' + readFileSync(file).toString('base64')
}
for (const place of ['start', 'finish', 'pit']) {
  const { parts, cams } = read(`coastsites-${place}.json`)
  for (const [view, camera] of Object.entries(cams)) {
    const name = `${place}-${view}`
    if (only.length && !only.includes(name)) continue
    await render({ web, scene: { parts, textures }, out: join(resolve(out), `${name}.png`), camera, width: 1280, height: 720 })
  }
}
