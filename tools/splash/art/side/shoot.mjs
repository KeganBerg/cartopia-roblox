// node scripts/side/shoot.mjs <outdir> [only]  (vite on :5173)
import { chromium } from 'playwright'
import { mkdirSync, writeFileSync } from 'node:fs'
const [, , outDir, only] = process.argv
mkdirSync(outDir, { recursive: true })
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const base = 'http://localhost:5173/scripts/side/render.html'
const lp = await b.newPage()
await lp.goto(`${base}?what=list`)
const models = (await (await lp.waitForFunction(() => window.__out, null, { timeout: 120000 })).jsonValue()).filter((m) => !only || only.split(',').includes(m))
await lp.close()
const meta = {}
for (const id of models) {
  let box = ''
  meta[id] = {}
  // the whole car first: its box crops the other three, so they all line up
  for (const part of ['full', 'body', 'mask', 'wheels']) {
    const p = await b.newPage({ viewport: { width: 1200, height: 560 } })
    p.on('pageerror', (e) => console.log('error', e.message))
    await p.goto(`${base}?model=${id}&part=${part}${box ? `&crop=${box}` : ''}&season=summer&time=0.08&weather=clear`)
    const r = await (await p.waitForFunction(() => window.__out, null, { timeout: 120000 })).jsonValue()
    if (part === 'full') { box = r.box; await p.close(); continue }
    writeFileSync(`${outDir}/${id}-${part}.png`, Buffer.from(r.data.split(',')[1], 'base64'))
    if (part === 'wheels') Object.assign(meta[id], { w: r.w, h: r.h, wheels: r.wheels, radius: r.radius })
    await p.close()
  }
  console.log(id, JSON.stringify(meta[id]))
}
writeFileSync(`${outDir}/meta.json`, JSON.stringify(meta, null, 1))
await b.close()
