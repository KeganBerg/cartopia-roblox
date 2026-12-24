// The BIGGEST SCORE board in 3D with its rows on it (after `lune run tools/emulate/heistboard.luau`):
// draws the rows flat (build/heistboard-rows-gui.json), cuts out the board's canvas and lays it on
// the board's face (render.mjs `picture`), so the board isn't pictured blank.
//
//   node tools/emulate/heistboard.mjs <web> out.png
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { render } from './render.mjs'

const ROOT = join(import.meta.dirname, '../..')
const [web, out] = process.argv.slice(2)
const flat = join(ROOT, 'build/heistboard-rows.png')
await render({ web, scene: { parts: [] }, out: flat, gui: JSON.parse(readFileSync(join(ROOT, 'build/heistboard-rows-gui.json'))), width: 600, height: 376 })
// The canvas sits at (40, 40), 520 x 296 (heistboard.luau): cut it out with the browser's canvas.
const { chromium } = await import(join(web, 'node_modules/playwright/index.mjs')).catch(() => import('playwright'))
const browser = await chromium.launch()
const page = await browser.newPage()
const data = 'data:image/png;base64,' + readFileSync(flat).toString('base64')
const rows = await page.evaluate(async (src) => {
  const img = new Image(); img.src = src; await img.decode()
  const c = document.createElement('canvas'); c.width = 520; c.height = 296
  c.getContext('2d').drawImage(img, 40, 40, 520, 296, 0, 0, 520, 296)
  return c.toDataURL('image/png')
}, data)
await browser.close()
const scene = JSON.parse(readFileSync(join(ROOT, 'build/heistboard.json')))
scene.textures = { rows }
const camera = JSON.parse(readFileSync(join(ROOT, 'build/heistboard-cam.json')))
await render({ web, scene, out, camera, width: Number((process.env.SIZE ?? '1280x800').split('x')[0]), height: Number((process.env.SIZE ?? '1280x800').split('x')[1]) })
console.log('wrote', out)
