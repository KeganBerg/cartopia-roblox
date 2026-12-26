// Main Street for the loading screen, side on, with no cars in it (vite.street.mjs), one strip per
// season. In the web repo, with this folder copied to scripts/side/:
//   npx vite --config scripts/side/vite.street.mjs &
//   node scripts/side/street.mjs <out folder> [season]
import { chromium } from 'playwright'
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'

const [, , out, only] = process.argv
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
for (const season of only ? [only] : ['spring', 'summer', 'fall', 'winter']) {
  const p = await b.newPage({ viewport: { width: 4400, height: 800 } })
  p.on('pageerror', (e) => console.log('error', e.message))
  await p.goto(`http://localhost:5174/scripts/splash/render.html?what=street&y=3&season=${season}&night=0&time=0.08&weather=clear&q=0.92`)
  const r = await (await p.waitForFunction(() => window.__out, null, { timeout: 180000 })).jsonValue()
  writeFileSync(join(out, `street-${season}.webp`), Buffer.from(r.data.split(',')[1], 'base64'))
  console.log(season, r.w, r.h)
  await p.close()
}
await b.close()
