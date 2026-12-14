// Pictures of cars dumped by tools/wheelfit/dump.mjs, in a grid (one cell per file and view).
//   WEB=<web checkout> node tools/wheelfit/shot.mjs <file,file,...> <views: front3q,front,side,top,rear3q,wheel> <out.png> ["&cols=4&w=240&h=180"]
import { createRequire } from 'node:module'
import { execSync } from 'node:child_process'
import http from 'node:http'
import fs from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const req = createRequire(join(execSync('npm root -g').toString().trim(), 'x'))
const { chromium } = req('playwright')
const three = join(resolve(process.env.WEB ?? 'web'), 'node_modules/three/build')
const [, , files, views, out, extra = ''] = process.argv
const srv = http.createServer((q, s) => {
  const u = decodeURIComponent(q.url.split('?')[0])
  const p = u.startsWith('/file/') ? u.slice(5) : u.startsWith('/three/') ? join(three, u.slice(7)) : join(HERE, u)
  try {
    const b = fs.readFileSync(p)
    s.setHeader('content-type', p.endsWith('.js') ? 'text/javascript' : p.endsWith('.html') ? 'text/html' : 'application/json')
    s.end(b)
  } catch {
    s.statusCode = 404
    s.end()
  }
}).listen(8765)
const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] })
const pg = await b.newPage({ viewport: { width: 4000, height: 4000 } })
pg.on('pageerror', (e) => console.log(e.message))
await pg.goto(`http://localhost:8765/view.html?f=${files}&v=${views}${extra}`)
await pg.waitForFunction(() => document.title === 'done', null, { timeout: 120000 })
await (await pg.$('canvas')).screenshot({ path: out })
await b.close()
srv.close()
