// The web's own vite setup, for street.mjs, with no cars parked in Main Street: drawn side on, the
// ones at the drive-in, the police station and Rusty's hung over the ground (Kegan, 2026-12-26:
// "floating car assets ... so out of place"). The web game itself keeps them.
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

const EDITS = {
  'BuildingDetail.tsx': [
    ["{[[-0.45, '#1e88e5'], [0.45, '#fdd835']].map(", '{[].map('],
    // (Nor their speaker posts, which stood on nothing without them.)
    ['{[[-0.9, -0.2], [0, -0.2], [0.9, -0.2], [-0.9, 0.9], [0, 0.9]].map(', '{[].map('],
  ],
  'NewBuildings.tsx': [['{!ghost && (\n            <group position={[-1.37, LAYER.lot, 0.72]}>', '{false && (\n            <group position={[-1.37, LAYER.lot, 0.72]}>']],
  'RustysYard.tsx': [
    ["{stage === 3 ? <CarModel body=\"classic\" color=\"#c62828\" finish=\"gloss\" /> : <CarModel body=\"classic\" color=\"#5d8aa8\" rusty />}", ''], // up on the lift
    ['{!ghost && (\n        <group position={[1.16, 0.05, 0.6]}', '{false && (\n        <group position={[1.16, 0.05, 0.6]}'],
    ['{stage === 1 && (\n            <group position={[0.74, 0.05, -0.5]}', '{false && (\n            <group position={[0.74, 0.05, -0.5]}'],
  ],
}
const noParkedCars = {
  name: 'no-parked-cars',
  enforce: 'pre',
  transform(code, id) {
    const edits = EDITS[id.split('?')[0].split('/').pop()]
    if (!edits) return
    for (const [from, to] of edits) {
      if (!code.includes(from)) throw new Error(`${id}: the web's parked car has moved: ${from}`)
      code = code.replace(from, to)
    }
    return code
  },
}
export default defineConfig({ plugins: [noParkedCars, react()], define: { __BUILD_ID__: '"art"', __RAVE_HALCYON__: 'false' }, server: { port: 5174, strictPort: true } })
