// node scripts/promo/shoot.mjs <spec.json> <out.png> <W> <H>
import { chromium } from 'playwright'
import { readFileSync, writeFileSync } from 'node:fs'
const [, , specFile, out, W = 1920, H = 1080] = process.argv
const spec = readFileSync(specFile, 'utf8')
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const p = await b.newPage({ viewport: { width: +W, height: +H } })
p.on('pageerror', (e) => console.log('error', e.message))
p.on('console', (m) => m.type() === 'error' && console.log('console', m.text().slice(0, 200)))
await p.addInitScript((t) => { window.__spec = JSON.parse(t) }, spec)
await p.goto('http://localhost:5173/scripts/promo/scene.html')
const d = await (await p.waitForFunction(() => window.__out, null, { timeout: 180000 })).jsonValue()
writeFileSync(out, Buffer.from(d.split(',')[1], 'base64'))
await b.close()
console.log('wrote', out)
