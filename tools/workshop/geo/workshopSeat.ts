// Garage mods on the lofted bodies (Roblox only; tools/workshop/apply.mjs copies this file to the web
// game's src/scene/workshopSeat.ts and has CarMods.tsx call seatMods). The game's mods are drawn for a
// box car's flat hood; these hoods fall away to the nose and the sides, so each hood mod is brought down
// onto the hood and leant with it.
import type { BufferGeometry } from 'three'

type Top = { y: (x: number, z: number) => number }

// The top of each lofted body, by car, as it was last drawn.
export const TOPS: Record<string, Top> = {}

// Slats lie on the hood one by one; anything taller stays in one piece.
const LAID = ['vented', 'louvres']

export function seatMods(model: string | undefined, id: string, slot: string | undefined, hoodTop: number, parts: Record<string, BufferGeometry[]>) {
  const S = model ? TOPS[model] : undefined
  if (!S || slot !== 'hood') return
  const all = Object.values(parts).flat()
  for (const list of LAID.includes(id) ? all.map((g) => [g]) : [all]) {
    if (!list.length) continue
    const lo = [Infinity, Infinity], hi = [-Infinity, -Infinity]
    for (const g of list) {
      g.computeBoundingBox()
      const b = g.boundingBox!
      lo[0] = Math.min(lo[0], b.min.x), lo[1] = Math.min(lo[1], b.min.z)
      hi[0] = Math.max(hi[0], b.max.x), hi[1] = Math.max(hi[1], b.max.z)
    }
    const x = (lo[0] + hi[0]) / 2, z = (lo[1] + hi[1]) / 2
    // How the hood leans under it, front to back and side to side.
    const pitch = Math.atan2(S.y(x, hi[1]) - S.y(x, lo[1]), hi[1] - lo[1])
    const roll = Math.atan2(S.y(hi[0], z) - S.y(lo[0], z), hi[0] - lo[0])
    // (A wide one sits as low as the hood under its sides, so no gap opens there.)
    const y = Math.min(S.y(x, z), (S.y(lo[0], z) + S.y(hi[0], z)) / 2)
    for (const g of list) g.translate(-x, -hoodTop, -z).rotateX(-pitch).rotateZ(roll).translate(x, y, z)
  }
}
