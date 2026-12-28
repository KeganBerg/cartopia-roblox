// The pictures of tools/emulate/ferrysigns.luau's scenes, each sign's face drawn on its panel:
//   node tools/emulate/ferrysigns.mjs <folder with node_modules/three> <out folder> [sign numbers]
import { readFileSync, existsSync, mkdirSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { render } from './render.mjs'

const [web, out, ...only] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
const B = join(import.meta.dirname, '../../build')
const read = (f) => JSON.parse(readFileSync(join(B, f), 'utf8'))
// One at a time: every render writes the same scene file.
for (let k = 1; existsSync(join(B, `ferrysign-${k}.json`)); k++) {
  if (only.length && !only.includes(String(k))) continue
  const gui = read(`ferrysign-${k}-face-gui.json`)
  const face = join(resolve(out), `face-${k}.png`)
  await render({ web, scene: { parts: [] }, out: face, gui, width: Math.round(gui.size[0]), height: Math.round(gui.size[1]) })
  const scene = read(`ferrysign-${k}.json`)
  scene.decals = { face: 'data:image/png;base64,' + readFileSync(face).toString('base64') }
  await render({ web, scene, out: join(resolve(out), `sign-${k}.png`), camera: scene.camera, width: 1280, height: 720 })
}
