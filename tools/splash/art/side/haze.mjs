// Hazes a skyline render towards the sky's horizon colour (half way), so it sits in the distance
// behind Main Street. node tools/splash/art/side/haze.mjs <in> <out.webp>
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../../../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const [, , src, out] = process.argv
const HAZE = [196, 222, 246]
const { data, info } = await sharp(src).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
for (let i = 0; i < data.length; i += 4) for (let c = 0; c < 3; c++) data[i + c] = Math.round(data[i + c] * 0.5 + HAZE[c] * 0.5)
await sharp(data, { raw: { width: info.width, height: info.height, channels: 4 } }).webp({ quality: 92, alphaQuality: 100 }).toFile(out)
