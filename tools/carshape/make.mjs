// Measures cars (shape.mjs) without a whole conversion, from exports already made:
//
//   node tools/carshape/make.mjs <export.json> [export.json...]
//
// The exports come from tools/models/export.test.tsx (RBX_ONLY=cars RBX_CARS=<ids>).
import { MeshoptSimplifier } from '../models/node_modules/meshoptimizer/index.js'
import { convert, loadModels } from '../models/build.mjs'
import { pictured, writeCarShapes } from './shape.mjs'

await MeshoptSimplifier.ready
for (const file of process.argv.slice(2)) {
  const data = loadModels(file)
  console.log(`${writeCarShapes(convert(data), pictured(data))} cars`)
}
