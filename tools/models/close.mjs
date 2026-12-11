// Close-up pictures: node close.mjs <web> <json> <out-prefix> <view x,y,z> <model>...
import { preview } from './preview.mjs'
import { loadModels } from './build.mjs'
const [web, json, out, v, ...names] = process.argv.slice(2)
await preview({ web, data: loadModels(json), out, names, cols: Math.min(names.length, 2), size: 560, view: v.split(',').map(Number), far: Number(process.env.FAR ?? 1.5) })
console.log(`wrote ${out}`)
