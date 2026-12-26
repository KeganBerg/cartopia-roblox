// Meridian's skyline for the loading screen, side on (the web's own scripts/splash/render.html
// street mode with a row of towers), then hazed towards the sky colour so it sits in the distance.
//   node scripts/side/skyline.mjs <out.webp> 4000 1400 "what=street&y=6&pitch=6&season=<s>&row=<towers>&props=tree,...&gap=0.05"
// (copy this folder to the web repo at scripts/side/, run `npx vite --port 5173` there); then
// haze.mjs. tools/splash/art/side/README holds the exact rows used.
import { chromium } from 'playwright'
import { writeFileSync } from 'node:fs'
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const [, , name, W, H, query] = process.argv
const p = await b.newPage({ viewport: { width: +W, height: +H } })
p.on('pageerror', (e) => console.log('error', e.message))
await p.goto(`http://localhost:5173/scripts/splash/render.html?${query}&time=0.08&weather=clear&q=0.95`)
const r = await (await p.waitForFunction(() => window.__out, null, { timeout: 180000 })).jsonValue()
writeFileSync(name, Buffer.from(r.data.split(',')[1], 'base64'))
console.log(r.w, r.h)
await b.close()
